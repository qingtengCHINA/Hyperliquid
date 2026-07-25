import XCTest
@testable import HyperExchange

final class WalletConnectApprovalRequestTests: XCTestCase {
    func testConfigurationRejectsEmptyProjectID() {
        XCTAssertThrowsError(try WalletConnectConfiguration(projectID: "  "))
        XCTAssertNil(WalletConnectConfiguration.fromInfoDictionary([:]))
        XCTAssertEqual(
            WalletConnectConfiguration.fromInfoDictionary([
                WalletConnectConfiguration.infoPlistProjectIDKey: "abc123"
            ])?.projectID,
            "abc123"
        )
    }

    func testReadinessRequiresProjectIDAndLinkedSDK() throws {
        XCTAssertEqual(WalletConnectReadiness.evaluate(configuration: nil), .missingProjectID)

        let configuration = try WalletConnectConfiguration(projectID: "project-id")
        #if canImport(WalletConnectSign)
        XCTAssertEqual(WalletConnectReadiness.evaluate(configuration: configuration), .ready(projectID: "project-id"))
        XCTAssertEqual(WalletConnectReadiness.evaluate(configuration: configuration).title, "SDK 就绪")
        #else
        XCTAssertEqual(WalletConnectReadiness.evaluate(configuration: configuration), .sdkNotLinked(projectID: "project-id"))
        #endif
    }

    func testApproveAgentWalletConnectRequestUsesEthSignTypedDataV4() throws {
        let draft = try ApproveAgentDraft(
            agentAddress: "0x1111111111111111111111111111111111111111",
            agentName: "Hyper iOS valid_until 1786086400000",
            nonce: 1_786_000_000_000,
            environment: .testnet
        )

        let request = try WalletConnectApprovalRequest(
            accountAddress: "0x2222222222222222222222222222222222222222",
            draft: draft
        )

        XCTAssertEqual(request.accountAddress, "0x2222222222222222222222222222222222222222")
        XCTAssertEqual(request.chainID, "eip155:421614")
        XCTAssertEqual(request.method, "eth_signTypedData_v4")
        XCTAssertEqual(request.params.count, 2)
        XCTAssertEqual(request.params[0], "0x2222222222222222222222222222222222222222")
        XCTAssertTrue(request.params[1].contains(#""primaryType" : "HyperliquidTransaction:ApproveAgent""#))
        XCTAssertTrue(request.params[1].contains(#""agentAddress" : "0x1111111111111111111111111111111111111111""#))

        let object = request.jsonObject
        XCTAssertEqual(object["chainId"] as? String, "eip155:421614")
        XCTAssertEqual(object["method"] as? String, "eth_signTypedData_v4")
        XCTAssertEqual(object["params"] as? [String], request.params)
        XCTAssertTrue(request.jsonString.contains(#""method" : "eth_signTypedData_v4""#))
    }

    func testApproveAgentWalletConnectRequestRejectsInvalidAccountAddress() throws {
        let draft = try ApproveAgentDraft(
            agentAddress: "0x1111111111111111111111111111111111111111",
            agentName: nil,
            nonce: 1_786_000_000_000,
            environment: .testnet
        )

        XCTAssertThrowsError(
            try WalletConnectApprovalRequest(accountAddress: "not an address", draft: draft)
        )
    }

    func testSessionSummarySupportsOnlyMatchingApproveAgentRequest() throws {
        let draft = try ApproveAgentDraft(
            agentAddress: "0x1111111111111111111111111111111111111111",
            agentName: nil,
            nonce: 1_786_000_000_000,
            environment: .testnet
        )
        let request = try WalletConnectApprovalRequest(
            accountAddress: "0x2222222222222222222222222222222222222222",
            draft: draft
        )

        let matching = WalletConnectSessionSummary(
            id: "topic",
            topic: "topic",
            peerName: "Wallet",
            accountAddress: "0x2222222222222222222222222222222222222222",
            chainID: "eip155:421614",
            methods: ["eth_signTypedData_v4"],
            expiryDate: Date(timeIntervalSince1970: 1_800_000_000)
        )
        XCTAssertTrue(matching.supports(request))

        let wrongAddress = WalletConnectSessionSummary(
            id: "topic",
            topic: "topic",
            peerName: "Wallet",
            accountAddress: "0x3333333333333333333333333333333333333333",
            chainID: "eip155:421614",
            methods: ["eth_signTypedData_v4"],
            expiryDate: Date(timeIntervalSince1970: 1_800_000_000)
        )
        XCTAssertFalse(wrongAddress.supports(request))

        let wrongChain = WalletConnectSessionSummary(
            id: "topic",
            topic: "topic",
            peerName: "Wallet",
            accountAddress: "0x2222222222222222222222222222222222222222",
            chainID: "eip155:42161",
            methods: ["eth_signTypedData_v4"],
            expiryDate: Date(timeIntervalSince1970: 1_800_000_000)
        )
        XCTAssertFalse(wrongChain.supports(request))

        let wrongMethod = WalletConnectSessionSummary(
            id: "topic",
            topic: "topic",
            peerName: "Wallet",
            accountAddress: "0x2222222222222222222222222222222222222222",
            chainID: "eip155:421614",
            methods: ["personal_sign"],
            expiryDate: Date(timeIntervalSince1970: 1_800_000_000)
        )
        XCTAssertFalse(wrongMethod.supports(request))
    }

    func testWalletConnectConnectionStateCopiesUserFacingDetail() {
        let summary = WalletConnectSessionSummary(
            id: "topic",
            topic: "topic",
            peerName: "Rabby",
            accountAddress: "0x2222222222222222222222222222222222222222",
            chainID: "eip155:421614",
            methods: ["eth_signTypedData_v4"],
            expiryDate: Date(timeIntervalSince1970: 1_800_000_000)
        )

        XCTAssertEqual(WalletConnectConnectionState.connected(summary).title, "已连接")
        XCTAssertTrue(WalletConnectConnectionState.connected(summary).detail.contains("Rabby"))
        XCTAssertTrue(WalletConnectConnectionState.connected(summary).isConnected)
        XCTAssertFalse(WalletConnectConnectionState.idle.isConnected)
    }
}
