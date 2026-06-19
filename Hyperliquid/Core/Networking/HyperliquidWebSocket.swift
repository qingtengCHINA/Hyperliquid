//
//  HyperliquidWebSocket.swift
//  Hyperliquid
//
//  Live subscription transport over URLSessionWebSocketTask.
//  Uses a dedicated URLSession with a delegate to avoid the
//  URLSession.shared WebSocket crash on real devices.
//
//  Docs: https://hyperliquid.gitbook.io/hyperliquid-docs/for-developers/api/websocket
//

import Foundation

/// A decoded server message envelope.
struct WSMessage {
    let channel: String
    let data: Any
}

nonisolated enum WSConnectionEvent: String {
    case connected
    case reconnected
    case failed
}

/// Subscription kinds used by live market screens.
nonisolated enum WSSubscription: Hashable {
    case allMids
    case l2Book(coin: String)
    case trades(coin: String)
    case candle(coin: String, interval: CandleInterval)
    case clearinghouseState(address: String)
    case openOrders(address: String)
    case userFills(address: String)
    case userEvents(address: String)

    var id: String {
        switch self {
        case .allMids:
            return "allMids"
        case .l2Book(let coin):
            return "l2Book:\(coin)"
        case .trades(let coin):
            return "trades:\(coin)"
        case .candle(let coin, let interval):
            return "candle:\(coin):\(interval.rawValue)"
        case .clearinghouseState(let address):
            return "clearinghouseState:\(address.lowercased())"
        case .openOrders(let address):
            return "openOrders:\(address.lowercased())"
        case .userFills(let address):
            return "userFills:\(address.lowercased())"
        case .userEvents(let address):
            return "userEvents:\(address)"
        }
    }

    var payload: [String: Any] {
        switch self {
        case .allMids:
            return ["type": "allMids"]
        case .l2Book(let coin):
            return ["type": "l2Book", "coin": coin]
        case .trades(let coin):
            return ["type": "trades", "coin": coin]
        case .candle(let coin, let interval):
            return ["type": "candle", "coin": coin, "interval": interval.rawValue]
        case .clearinghouseState(let address):
            return ["type": "clearinghouseState", "user": address]
        case .openOrders(let address):
            return ["type": "openOrders", "user": address]
        case .userFills(let address):
            return ["type": "userFills", "user": address]
        case .userEvents(let address):
            return ["type": "userEvents", "user": address]
        }
    }
}

final class HyperliquidWebSocket: NSObject, HyperliquidWebSocketProviding, URLSessionWebSocketDelegate, @unchecked Sendable {
    private let environment: HyperliquidEnvironment
    private let queue = DispatchQueue(label: "app.hyperliquid.websocket", qos: .userInitiated)

    private lazy var session: URLSession = {
        let config = URLSessionConfiguration.default
        config.waitsForConnectivity = true
        config.timeoutIntervalForRequest = 60
        config.timeoutIntervalForResource = 300
        return URLSession(configuration: config, delegate: self, delegateQueue: nil)
    }()

    private var task: URLSessionWebSocketTask?
    private var continuation: AsyncStream<WSMessage>.Continuation?
    private var subscriptions: [String: WSSubscription] = [:]
    private var reconnectAttempt = 0
    private var manuallyDisconnected = false
    private var isConnected = false
    private var pingTimer: DispatchSourceTimer?
    private var pendingConnectionEvent: WSConnectionEvent?

    init(environment: HyperliquidEnvironment = .mainnet) {
        self.environment = environment
        super.init()
    }

    deinit {
        disconnect()
        session.invalidateAndCancel()
    }

    /// Open the connection and return a stream of incoming messages.
    func connect() -> AsyncStream<WSMessage> {
        AsyncStream { continuation in
            queue.async {
                self.continuation = continuation
                self.manuallyDisconnected = false
                self.openLocked()
            }
            continuation.onTermination = { [weak self] _ in
                self?.disconnect()
            }
        }
    }

    func subscribe(_ subscription: WSSubscription) {
        queue.async {
            self.subscriptions[subscription.id] = subscription
            self.sendLocked(["method": "subscribe", "subscription": subscription.payload])
        }
    }

    func unsubscribe(_ subscription: WSSubscription) {
        queue.async {
            self.subscriptions.removeValue(forKey: subscription.id)
            self.sendLocked(["method": "unsubscribe", "subscription": subscription.payload])
        }
    }

    func disconnect() {
        queue.async {
            self.manuallyDisconnected = true
            self.isConnected = false
            self.stopPingLocked()
            self.task?.cancel(with: .goingAway, reason: nil)
            self.task = nil
            self.continuation?.finish()
            self.continuation = nil
        }
    }

    // MARK: - URLSessionWebSocketDelegate

    nonisolated func urlSession(_ session: URLSession, webSocketTask: URLSessionWebSocketTask, didOpenWithProtocol protocol: String?) {
        queue.async {
            guard webSocketTask === self.task else { return }
            self.isConnected = true
            let didReconnect = self.reconnectAttempt > 0
            self.pendingConnectionEvent = didReconnect ? .reconnected : .connected
            self.reconnectAttempt = 0

            self.startPingLocked()
            self.subscriptions.values.forEach { subscription in
                self.sendLocked(["method": "subscribe", "subscription": subscription.payload])
            }
            self.receiveLoop(task: webSocketTask)
            self.markConnectionReadyLocked()
        }
    }

    nonisolated func urlSession(_ session: URLSession, webSocketTask: URLSessionWebSocketTask, didCloseWith closeCode: URLSessionWebSocketTask.CloseCode, reason: Data?) {
        queue.async {
            guard webSocketTask === self.task else { return }
            self.isConnected = false
            self.handleDisconnectLocked(error: nil)
        }
    }

    // MARK: - Private

    private func openLocked() {
        task?.cancel(with: .goingAway, reason: nil)
        isConnected = false

        let webSocketTask = session.webSocketTask(with: environment.webSocketURL)
        task = webSocketTask
        webSocketTask.resume()

        // If the delegate doesn't fire within 8s, attempt a receive to bootstrap the connection
        queue.asyncAfter(deadline: .now() + 8) { [weak self] in
            guard let self, !self.manuallyDisconnected, self.task === webSocketTask, !self.isConnected else { return }
            self.receiveLoop(task: webSocketTask)
        }
    }

    private func sendLocked(_ object: [String: Any]) {
        guard let activeTask = task,
              let data = try? JSONSerialization.data(withJSONObject: object),
              let text = String(data: data, encoding: .utf8)
        else { return }

        activeTask.send(.string(text)) { [weak self, weak activeTask] error in
            guard let self else { return }
            self.queue.async {
                guard let activeTask, activeTask === self.task else { return }
                if let error {
                    self.logLocked("send failed", error: error)
                    self.handleDisconnectLocked(error: error)
                }
            }
        }
    }

    private func receiveLoop(task observedTask: URLSessionWebSocketTask) {
        observedTask.receive { [weak self] result in
            guard let self else { return }
            self.queue.async {
                guard observedTask === self.task else { return }

                switch result {
                case .success(let message):
                    if !self.isConnected {
                        self.isConnected = true
                        self.markConnectionReadyLocked()
                    }
                    self.handleLocked(message)
                    self.receiveLoop(task: observedTask)
                case .failure(let error):
                    self.logLocked("receive failed", error: error)
                    self.handleDisconnectLocked(error: error)
                }
            }
        }
    }

    private func handleLocked(_ message: URLSessionWebSocketTask.Message) {
        let text: String?
        switch message {
        case .string(let s): text = s
        case .data(let d): text = String(data: d, encoding: .utf8)
        @unknown default: text = nil
        }
        guard let text,
              let data = text.data(using: .utf8),
              let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let channel = obj["channel"] as? String
        else { return }

        // Skip subscriptionResponse messages - just ack
        if channel == "subscriptionResponse" { return }

        continuation?.yield(WSMessage(channel: channel, data: obj["data"] ?? [:]))
    }

    private func handleDisconnectLocked(error: Error? = nil) {
        stopPingLocked()
        isConnected = false
        task = nil
        pendingConnectionEvent = nil
        guard !manuallyDisconnected, continuation != nil else { return }

        if let error {
            continuation?.yield(WSMessage(
                channel: "connection",
                data: [
                    "event": WSConnectionEvent.failed.rawValue,
                    "url": environment.webSocketURL.absoluteString,
                    "message": diagnosticMessage(for: error)
                ]
            ))
        }

        reconnectAttempt += 1
        let delay = min(pow(2.0, Double(reconnectAttempt)), 30.0)
        print("[WS] reconnecting in \(delay)s attempt=\(reconnectAttempt) url=\(environment.webSocketURL.absoluteString)")
        queue.asyncAfter(deadline: .now() + delay) {
            guard !self.manuallyDisconnected, self.continuation != nil else { return }
            self.openLocked()
        }
    }

    private func markConnectionReadyLocked() {
        guard let event = pendingConnectionEvent else { return }
        pendingConnectionEvent = nil
        continuation?.yield(WSMessage(
            channel: "connection",
            data: [
                "event": event.rawValue,
                "url": environment.webSocketURL.absoluteString
            ]
        ))
    }

    private func logLocked(_ prefix: String, error: Error) {
        print("[WS] \(prefix) url=\(environment.webSocketURL.absoluteString) \(diagnosticMessage(for: error))")
    }

    private func diagnosticMessage(for error: Error) -> String {
        let nsError = error as NSError
        var parts = [
            "domain=\(nsError.domain)",
            "code=\(nsError.code)",
            "description=\(nsError.localizedDescription)"
        ]
        if let failingURL = nsError.userInfo[NSURLErrorFailingURLErrorKey] as? URL {
            parts.append("failingURL=\(failingURL.absoluteString)")
        }
        if let underlying = nsError.userInfo[NSUnderlyingErrorKey] as? NSError {
            parts.append("underlyingDomain=\(underlying.domain)")
            parts.append("underlyingCode=\(underlying.code)")
            parts.append("underlyingDescription=\(underlying.localizedDescription)")
        }
        return parts.joined(separator: " ")
    }

    private func startPingLocked() {
        stopPingLocked()
        let timer = DispatchSource.makeTimerSource(queue: queue)
        timer.schedule(deadline: .now() + 20, repeating: 20)
        timer.setEventHandler { [weak self] in
            self?.sendLocked(["method": "ping"])
        }
        timer.resume()
        pingTimer = timer
    }

    private func stopPingLocked() {
        pingTimer?.cancel()
        pingTimer = nil
    }
}

extension WSMessage {
    var connectionEvent: WSConnectionEvent? {
        guard channel == "connection",
              let dict = data as? [String: Any],
              let rawValue = dict["event"] as? String
        else { return nil }
        return WSConnectionEvent(rawValue: rawValue)
    }

    var needsRESTSnapshotRefresh: Bool {
        connectionEvent == .reconnected
    }

    func allMids() -> [String: Double]? {
        guard channel == "allMids",
              let dict = data as? [String: Any],
              let mids = dict["mids"] as? [String: Any]
        else { return nil }

        return mids.compactMapValues { value in
            if let double = value as? Double { return double }
            if let string = value as? String { return Double(string) }
            return nil
        }
    }

    func orderBook() -> OrderBook? {
        guard channel == "l2Book",
              let dict = data as? [String: Any]
        else { return nil }
        return OrderBook(json: dict)
    }

    func trades() -> [RecentTrade]? {
        guard channel == "trades",
              let rawTrades = data as? [[String: Any]]
        else { return nil }
        return rawTrades.compactMap(RecentTrade.init(json:))
    }

    func candle() -> Candle? {
        guard channel == "candle",
              let dict = data as? [String: Any]
        else { return nil }
        return Candle(json: dict)
    }

    func accountState(address: String) -> AccountState? {
        guard channel == "clearinghouseState",
              let dict = data as? [String: Any]
        else { return nil }
        return AccountState(address: address, json: dict)
    }

    func openOrders() -> [OpenOrder]? {
        guard channel == "openOrders",
              let dict = data as? [String: Any],
              let rawOrders = dict["orders"] as? [[String: Any]]
        else { return nil }
        return rawOrders.compactMap(OpenOrder.init(json:))
    }

    func userFills() -> UserFillsUpdate? {
        guard channel == "userFills",
              let dict = data as? [String: Any],
              let rawFills = dict["fills"] as? [[String: Any]]
        else { return nil }
        return UserFillsUpdate(
            fills: rawFills.compactMap(UserFill.init(json:)),
            isSnapshot: dict["isSnapshot"] as? Bool ?? false
        )
    }
}
