//
//  WalletConnectSessionCoordinator.swift
//  Hyperliquid
//
//  Owns the app-side Reown WalletConnect Sign client lifecycle for
//  approveAgent signing. Visible UI should only expose actions backed by this
//  coordinator's real readiness/session state.
//

import Foundation
import Combine

#if canImport(WalletConnectSign)
import UIKit
import WalletConnectSign
#endif

nonisolated struct WalletConnectSessionSummary: Equatable, Identifiable {
    let id: String
    let topic: String
    let peerName: String
    let accountAddress: String
    let chainID: String
    let methods: Set<String>
    let expiryDate: Date

    var shortAccount: String {
        guard accountAddress.count > 12 else { return accountAddress }
        return "\(accountAddress.prefix(6))...\(accountAddress.suffix(4))"
    }

    func supports(_ request: WalletConnectApprovalRequest) -> Bool {
        chainID == request.chainID &&
        methods.contains(request.method) &&
        accountAddress.lowercased() == request.accountAddress.lowercased()
    }
}

nonisolated enum WalletConnectConnectionState: Equatable {
    case idle
    case configuring
    case connecting
    case pairing(uri: String)
    case connected(WalletConnectSessionSummary)
    case signing
    case unavailable(String)
    case failed(String)

    var title: String {
        switch self {
        case .idle: return "未连接"
        case .configuring: return "初始化"
        case .connecting: return "连接中"
        case .pairing: return "等待钱包"
        case .connected: return "已连接"
        case .signing: return "签名中"
        case .unavailable: return "不可用"
        case .failed: return "失败"
        }
    }

    var detail: String {
        switch self {
        case .idle:
            return "尚未建立 WalletConnect session。"
        case .configuring:
            return "正在初始化 Reown WalletConnect Sign client。"
        case .connecting:
            return "正在创建 WalletConnect pairing URI。"
        case .pairing(let uri):
            return "请用主钱包扫描或打开 pairing URI。\(uri)"
        case .connected(let summary):
            return "\(summary.peerName) · \(summary.shortAccount) · \(summary.chainID)"
        case .signing:
            return "已向主钱包发送 EIP-712 签名请求，等待钱包返回签名。"
        case .unavailable(let message), .failed(let message):
            return message
        }
    }

    var isConnected: Bool {
        if case .connected = self { return true }
        return false
    }
}

@MainActor
final class WalletConnectSessionCoordinator: ObservableObject {
    @Published private(set) var state: WalletConnectConnectionState = .idle
    @Published private(set) var pairingURI: String?

    private let metadataURL = "https://app.hyperliquid.xyz"
    // Reown uses this value for both UserDefaults suite storage and Keychain
    // access group. Use the app's default keychain access-group shape instead
    // of an App Group identifier, so real-device signing does not require a
    // separate App Groups entitlement.
    private let groupIdentifier = "2UYA2Z7QQP.QingTengSTUDIO.Hyperliquid"
    private var configuredProjectID: String?
    private var cancellables = Set<AnyCancellable>()

    #if canImport(WalletConnectSign)
    private var pendingSignatureContinuation: CheckedContinuation<String, Error>?
    private var pendingRequestID: String?
    #endif

    func configureIfPossible(_ configuration: WalletConnectConfiguration?) {
        guard let configuration else {
            state = .unavailable("缺少 \(WalletConnectConfiguration.infoPlistProjectIDKey)，无法初始化 WalletConnect。")
            return
        }

        #if canImport(WalletConnectSign)
        if configuredProjectID == configuration.projectID {
            refreshSessions()
            return
        }

        state = .configuring
        configuredProjectID = configuration.projectID
        WalletConnectRuntime.configure(
            projectID: configuration.projectID,
            groupIdentifier: groupIdentifier,
            metadataURL: metadataURL
        )
        bindSignClient()
        refreshSessions()
        #else
        state = .unavailable("工程尚未链接 Reown WalletConnect SDK 产品。")
        #endif
    }

    func connect(configuration: WalletConnectConfiguration?) {
        guard let configuration else {
            state = .unavailable("缺少 \(WalletConnectConfiguration.infoPlistProjectIDKey)，无法创建 pairing。")
            return
        }

        #if canImport(WalletConnectSign)
        configureIfPossible(configuration)
        state = .connecting

        Task {
            do {
                let uri = try await WalletConnectRuntime.connect()
                pairingURI = uri
                state = .pairing(uri: uri)
                UIPasteboard.general.string = uri
            } catch {
                state = .failed(error.localizedDescription)
            }
        }
        #else
        state = .unavailable("工程尚未链接 Reown WalletConnect SDK 产品。")
        #endif
    }

    func disconnect() {
        #if canImport(WalletConnectSign)
        guard case .connected(let session) = state else { return }
        Task {
            do {
                try await Sign.instance.disconnect(topic: session.topic)
                state = .idle
                pairingURI = nil
            } catch {
                state = .failed(error.localizedDescription)
            }
        }
        #else
        state = .unavailable("工程尚未链接 Reown WalletConnect SDK 产品。")
        #endif
    }

    func requestApproveAgentSignature(_ request: WalletConnectApprovalRequest) async throws -> String {
        #if canImport(WalletConnectSign)
        guard case .connected(let session) = state else {
            throw HyperliquidError.signing("请先建立 WalletConnect session。")
        }
        guard session.supports(request) else {
            throw HyperliquidError.signing("当前 WalletConnect session 不支持 \(request.chainID) / \(request.method)，或连接的钱包地址不是当前主账户。")
        }

        state = .signing
        let signature = try await withCheckedThrowingContinuation { continuation in
            pendingSignatureContinuation = continuation
            Task {
                do {
                    let wcRequest = try WalletConnectRuntime.makeRequest(
                        request,
                        topic: session.topic
                    )
                    pendingRequestID = wcRequest.id.string
                    try await Sign.instance.request(params: wcRequest)
                    WalletConnectRuntime.openWallet(for: session.topic)
                } catch {
                    pendingSignatureContinuation = nil
                    pendingRequestID = nil
                    continuation.resume(throwing: error)
                }
            }
        }
        refreshSessions()
        return signature
        #else
        throw HyperliquidError.signing("工程尚未链接 Reown WalletConnect SDK 产品。")
        #endif
    }

    func copyPairingURIToPasteboard() {
        #if canImport(WalletConnectSign)
        if let pairingURI {
            UIPasteboard.general.string = pairingURI
        }
        #endif
    }

    private func refreshSessions() {
        #if canImport(WalletConnectSign)
        if let summary = WalletConnectRuntime.firstHyperliquidSession() {
            state = .connected(summary)
        } else if pairingURI != nil {
            state = .pairing(uri: pairingURI ?? "")
        } else if configuredProjectID != nil {
            state = .idle
        }
        #endif
    }

    #if canImport(WalletConnectSign)
    private func bindSignClient() {
        cancellables.removeAll()

        Sign.instance.sessionsPublisher
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in
                self?.refreshSessions()
            }
            .store(in: &cancellables)

        Sign.instance.sessionSettlePublisher
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _, _ in
                self?.pairingURI = nil
                self?.refreshSessions()
            }
            .store(in: &cancellables)

        Sign.instance.sessionDeletePublisher
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _, _ in
                self?.pairingURI = nil
                self?.state = .idle
            }
            .store(in: &cancellables)

        Sign.instance.sessionResponsePublisher
            .receive(on: DispatchQueue.main)
            .sink { [weak self] response in
                self?.handle(response)
            }
            .store(in: &cancellables)

        Sign.instance.requestExpirationPublisher
            .receive(on: DispatchQueue.main)
            .sink { [weak self] requestID in
                guard self?.pendingRequestID == requestID.string else { return }
                self?.resumePendingSignature(
                    with: .failure(HyperliquidError.signing("WalletConnect 签名请求已过期。"))
                )
            }
            .store(in: &cancellables)
    }

    private func handle(_ response: Response) {
        guard response.id.string == pendingRequestID else { return }

        switch response.result {
        case .response(let value):
            do {
                let signature = try value.get(String.self)
                resumePendingSignature(with: .success(signature))
            } catch {
                resumePendingSignature(with: .failure(HyperliquidError.signing("WalletConnect 返回了无法解析的签名。")))
            }
        case .error(let error):
            resumePendingSignature(with: .failure(HyperliquidError.signing("WalletConnect 拒绝签名: \(error.message)")))
        }
    }

    private func resumePendingSignature(with result: Result<String, Error>) {
        guard let continuation = pendingSignatureContinuation else { return }
        pendingSignatureContinuation = nil
        pendingRequestID = nil

        switch result {
        case .success(let signature):
            continuation.resume(returning: signature)
        case .failure(let error):
            continuation.resume(throwing: error)
        }
    }
    #endif
}

#if canImport(WalletConnectSign)
private enum WalletConnectRuntime {
    nonisolated private static let hyperliquidMethod = WalletConnectApprovalRequest.method
    nonisolated private static let hyperliquidChainID = "eip155:421614"

    static func configure(projectID: String, groupIdentifier: String, metadataURL: String) {
        Networking.configure(
            groupIdentifier: groupIdentifier,
            projectId: projectID,
            socketFactory: URLSessionWebSocketFactory()
        )

        let metadata = AppMetadata(
            name: "Hyper iOS",
            description: "Native Hyperliquid trading client",
            url: metadataURL,
            icons: ["https://app.hyperliquid.xyz/favicon.ico"],
            redirect: try! AppMetadata.Redirect(native: "hyperliquid://", universal: metadataURL)
        )
        Pair.configure(metadata: metadata)
        Sign.configure(crypto: HyperliquidWalletConnectCryptoProvider())
    }

    static func connect() async throws -> String {
        guard let chain = Blockchain(hyperliquidChainID) else {
            throw HyperliquidError.signing("Invalid WalletConnect chain id \(hyperliquidChainID).")
        }

        let namespace = ProposalNamespace(
            chains: [chain],
            methods: [hyperliquidMethod],
            events: []
        )
        let uri = try await Sign.instance.connect(namespaces: ["eip155": namespace])
        return uri.absoluteString
    }

    static func makeRequest(_ request: WalletConnectApprovalRequest, topic: String) throws -> Request {
        guard let chain = Blockchain(request.chainID) else {
            throw HyperliquidError.signing("Invalid WalletConnect chain id \(request.chainID).")
        }
        return try Request(
            topic: topic,
            method: request.method,
            params: AnyCodable(request.params),
            chainId: chain,
            ttl: 300
        )
    }

    static func firstHyperliquidSession() -> WalletConnectSessionSummary? {
        Sign.instance.getSessions()
            .compactMap(summary(from:))
            .first
    }

    static func openWallet(for topic: String) {
        guard let session = Sign.instance.getSessions().first(where: { $0.topic == topic }) else { return }
        let redirect = session.peer.redirect?.native ?? session.peer.redirect?.universal
        guard let redirect, let url = URL(string: redirect) else { return }
        UIApplication.shared.open(url)
    }

    nonisolated private static func summary(from session: Session) -> WalletConnectSessionSummary? {
        for namespace in session.namespaces.values {
            guard namespace.methods.contains(hyperliquidMethod) else { continue }
            for account in namespace.accounts where account.blockchainIdentifier == hyperliquidChainID {
                return WalletConnectSessionSummary(
                    id: session.topic,
                    topic: session.topic,
                    peerName: session.peer.name,
                    accountAddress: account.address,
                    chainID: account.blockchainIdentifier,
                    methods: namespace.methods,
                    expiryDate: session.expiryDate
                )
            }
        }
        return nil
    }
}

private struct HyperliquidWalletConnectCryptoProvider: CryptoProvider {
    func recoverPubKey(signature: EthereumSignature, message: Data) throws -> Data {
        throw HyperliquidError.signing("WalletConnect signature recovery is not implemented in this client.")
    }

    func keccak256(_ data: Data) -> Data {
        HyperliquidL1Signing.keccak256(data)
    }
}

private final class URLSessionWebSocketFactory: WebSocketFactory {
    func create(with url: URL) -> WebSocketConnecting {
        URLSessionWebSocketConnection(url: url)
    }
}

private final class URLSessionWebSocketConnection: WebSocketConnecting {
    var onConnect: (() -> Void)?
    var onDisconnect: ((Error?) -> Void)?
    var onText: ((String) -> Void)?
    var request: URLRequest

    private var task: URLSessionWebSocketTask?
    private var connected = false

    var isConnected: Bool { connected }

    init(url: URL) {
        self.request = URLRequest(url: url)
    }

    func connect() {
        task = URLSession.shared.webSocketTask(with: request)
        connected = true
        task?.resume()
        onConnect?()
        receiveNext()
    }

    func disconnect() {
        connected = false
        task?.cancel(with: .goingAway, reason: nil)
        onDisconnect?(nil)
    }

    func write(string: String, completion: (() -> Void)?) {
        task?.send(.string(string)) { error in
            if let error {
                DispatchQueue.main.async { [weak self] in
                    self?.connected = false
                    self?.onDisconnect?(error)
                }
            }
            completion?()
        }
    }

    private func receiveNext() {
        task?.receive { [weak self] result in
            guard let self else { return }

            switch result {
            case .success(let message):
                switch message {
                case .string(let string):
                    self.onText?(string)
                case .data(let data):
                    if let string = String(data: data, encoding: .utf8) {
                        self.onText?(string)
                    }
                @unknown default:
                    break
                }
                if self.connected {
                    self.receiveNext()
                }
            case .failure(let error):
                self.connected = false
                self.onDisconnect?(error)
            }
        }
    }
}
#endif
