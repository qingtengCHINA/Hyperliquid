import XCTest
@testable import HyperExchange

final class ExchangeServiceTests: XCTestCase {
    override func tearDown() {
        ExchangeURLProtocol.handler = nil
        super.tearDown()
    }

    func testParsesOrderStatuses() throws {
        let response = try ExchangeResponse.parse([
            "status": "ok",
            "response": [
                "type": "order",
                "data": [
                    "statuses": [
                        ["resting": ["oid": 12345]],
                        ["filled": ["totalSz": "0.25", "avgPx": "4321.5", "oid": 12346]],
                        ["error": "Insufficient margin"]
                    ]
                ]
            ]
        ])

        XCTAssertEqual(response.type, "order")
        XCTAssertEqual(response.statuses, [
            .resting(oid: 12345),
            .filled(totalSize: 0.25, averagePrice: 4321.5, oid: 12346),
            .error("Insufficient margin")
        ])
        XCTAssertTrue(response.userSummary.contains("挂单成功"))
        XCTAssertTrue(response.userSummary.contains("已成交"))
        XCTAssertTrue(response.userSummary.contains("保证金不足"))
        XCTAssertTrue(response.userSummary.contains("降低数量"))
        XCTAssertTrue(response.userSummary.contains("原始返回: Insufficient margin"))
    }

    func testExchangeErrorSummariesClassifyCommonOfficialRejections() throws {
        let response = try ExchangeResponse.parse([
            "status": "ok",
            "response": [
                "type": "order",
                "data": [
                    "statuses": [
                        ["error": "Price must be divisible by tick size."],
                        ["error": "Order must have minimum value of $10."],
                        ["error": "Post only order would have immediately matched."],
                        ["error": "Order was never placed, already canceled, or filled."]
                    ]
                ]
            ]
        ])

        let summary = response.userSummary
        XCTAssertTrue(summary.contains("价格精度不合法"))
        XCTAssertTrue(summary.contains("订单价值过小"))
        XCTAssertTrue(summary.contains("Post Only 会立即成交"))
        XCTAssertTrue(summary.contains("订单已不存在"))
    }

    func testExchangeErrorSummaryClassifiesNonceAndExpiredActions() {
        let nonce = HyperliquidError.exchange("Nonce too old.").localizedDescription
        let expired = HyperliquidError.exchange("Action expiresAfter is stale.").localizedDescription

        XCTAssertTrue(nonce.contains("Nonce 无效"))
        XCTAssertTrue(nonce.contains("检查设备时间"))
        XCTAssertTrue(expired.contains("签名动作已过期"))
        XCTAssertTrue(expired.contains("重新确认并提交"))
    }

    func testParsesDefaultExchangeResponseAsSuccess() throws {
        let response = try ExchangeResponse.parse([
            "status": "ok",
            "response": [
                "type": "default"
            ]
        ])

        XCTAssertEqual(response.type, "default")
        XCTAssertEqual(response.statuses, [.success])
        XCTAssertEqual(response.userSummary, "操作成功")
    }

    func testPlaceOrdersUsesMonotonicNonces() async throws {
        let signer = RecordingSigner()
        var requestNonces: [Int] = []
        var requestExpirations: [Int] = []
        var encodedOrders: [[String: Any]] = []

        ExchangeURLProtocol.handler = { request in
            let body = try XCTUnwrap(Self.bodyData(from: request))
            let object = try XCTUnwrap(JSONSerialization.jsonObject(with: body) as? [String: Any])
            requestNonces.append(try XCTUnwrap(object["nonce"] as? Int))
            requestExpirations.append(try XCTUnwrap(object["expiresAfter"] as? Int))
            let action = try XCTUnwrap(object["action"] as? [String: Any])
            encodedOrders.append(contentsOf: try XCTUnwrap(action["orders"] as? [[String: Any]]))

            let response = HTTPURLResponse(
                url: request.url!,
                statusCode: 200,
                httpVersion: nil,
                headerFields: ["Content-Type": "application/json"]
            )!
            let payload = """
            {"status":"ok","response":{"type":"order","data":{"statuses":[{"resting":{"oid":1}}]}}}
            """.data(using: .utf8)!
            return (response, payload)
        }

        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [ExchangeURLProtocol.self]
        let service = ExchangeService(
            environment: .testnet,
            signer: signer,
            session: URLSession(configuration: configuration)
        )
        let order = OrderRequest(
            coin: "BTC",
            assetID: 3,
            isBuy: true,
            price: 100,
            size: 0.01,
            reduceOnly: false,
            tif: .gtc
        )

        _ = try await service.placeOrders([order])
        _ = try await service.placeOrders([order])

        let signedNonces = await signer.nonces
        let signedExpirations = await signer.expiresAfters
        XCTAssertEqual(requestNonces.count, 2)
        XCTAssertEqual(signedNonces, requestNonces)
        XCTAssertGreaterThan(requestNonces[1], requestNonces[0])
        XCTAssertEqual(signedExpirations, requestExpirations.map(Optional.some))
        XCTAssertEqual(requestExpirations, requestNonces.map { $0 + 30_000 })

        let firstOrder = try XCTUnwrap(encodedOrders.first)
        XCTAssertEqual(firstOrder["a"] as? Int, 3)
        XCTAssertEqual(firstOrder["b"] as? Bool, true)
        XCTAssertEqual(firstOrder["p"] as? String, "100")
        XCTAssertEqual(firstOrder["s"] as? String, "0.01")
        XCTAssertEqual(firstOrder["r"] as? Bool, false)
        let orderType = try XCTUnwrap(firstOrder["t"] as? [String: Any])
        let limitType = try XCTUnwrap(orderType["limit"] as? [String: Any])
        XCTAssertEqual(limitType["tif"] as? String, "Gtc")
    }

    func testSigningFailurePreventsExchangePost() async throws {
        let signer = FailingSigner()
        var didPost = false

        ExchangeURLProtocol.handler = { _ in
            didPost = true
            XCTFail("ExchangeService must not POST an unsigned action when signing fails.")
            throw HyperliquidError.signing("Unexpected post")
        }

        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [ExchangeURLProtocol.self]
        let service = ExchangeService(
            environment: .testnet,
            signer: signer,
            session: URLSession(configuration: configuration)
        )
        let order = OrderRequest(
            coin: "BTC",
            assetID: 3,
            isBuy: true,
            price: 100,
            size: 0.01,
            reduceOnly: false,
            tif: .gtc
        )

        do {
            _ = try await service.placeOrders([order])
            XCTFail("Expected signing failure")
        } catch let error as HyperliquidError {
            XCTAssertEqual(error.localizedDescription, HyperliquidError.signing("Injected signing failure").localizedDescription)
        }

        let attempts = await signer.attempts
        XCTAssertEqual(attempts, 1)
        XCTAssertFalse(didPost)
    }

    func testApproveAgentPostsUserSignedActionWithoutAgentSigner() async throws {
        let signer = RecordingSigner()
        var capturedEnvelope: [String: Any]?

        ExchangeURLProtocol.handler = { request in
            let body = try XCTUnwrap(Self.bodyData(from: request))
            capturedEnvelope = try XCTUnwrap(JSONSerialization.jsonObject(with: body) as? [String: Any])

            let response = HTTPURLResponse(
                url: request.url!,
                statusCode: 200,
                httpVersion: nil,
                headerFields: ["Content-Type": "application/json"]
            )!
            let payload = #"{"status":"ok","response":{"type":"default"}}"#.data(using: .utf8)!
            return (response, payload)
        }

        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [ExchangeURLProtocol.self]
        let service = ExchangeService(
            environment: .testnet,
            signer: signer,
            session: URLSession(configuration: configuration)
        )
        let draft = try ApproveAgentDraft(
            agentAddress: "0x1111111111111111111111111111111111111111",
            agentName: nil,
            nonce: 1_786_000_000_000,
            environment: .testnet
        )
        let signature = EIP712Signature(
            r: "0x0000000000000000000000000000000000000000000000000000000000000001",
            s: "0x0000000000000000000000000000000000000000000000000000000000000002",
            v: 27
        )

        let response = try await service.approveAgent(draft, signature: signature)

        XCTAssertEqual(response.statuses, [.success])
        let signedNonces = await signer.nonces
        XCTAssertEqual(signedNonces, [])

        let envelope = try XCTUnwrap(capturedEnvelope)
        XCTAssertEqual(envelope["nonce"] as? Int, 1_786_000_000_000)
        XCTAssertNil(envelope["expiresAfter"])
        let action = try XCTUnwrap(envelope["action"] as? [String: Any])
        XCTAssertEqual(action["type"] as? String, "approveAgent")
        XCTAssertEqual(action["agentAddress"] as? String, "0x1111111111111111111111111111111111111111")
        XCTAssertEqual(action["hyperliquidChain"] as? String, "Testnet")
        XCTAssertEqual(action["signatureChainId"] as? String, "0x66eee")
        XCTAssertNil(action["agentName"])
        let postedSignature = try XCTUnwrap(envelope["signature"] as? [String: Any])
        XCTAssertEqual(postedSignature["v"] as? Int, 27)

        let typedMessage = try XCTUnwrap(draft.typedDataJSON["message"] as? [String: Any])
        XCTAssertEqual(typedMessage["agentName"] as? String, "")
        XCTAssertEqual(typedMessage["hyperliquidChain"] as? String, "Testnet")
    }

    func testApproveAgentDraftExpirationUsesNonceAge() throws {
        let createdAt = Date(timeIntervalSince1970: 1_786_000_000)
        let draft = try ApproveAgentDraft(
            agentAddress: "0x1111111111111111111111111111111111111111",
            agentName: "Hyper iOS",
            nonce: Int(createdAt.timeIntervalSince1970 * 1000),
            environment: .testnet
        )

        XCTAssertFalse(draft.isExpired(now: createdAt.addingTimeInterval(599)))
        XCTAssertTrue(draft.isExpired(now: createdAt.addingTimeInterval(601)))
        XCTAssertEqual(draft.expirationSummary, "10分钟")
    }

    func testApproveAgentDraftSupportsAgentNameValidUntilSuffix() throws {
        let validUntil = Date(timeIntervalSince1970: 1_786_086_400)
        let expiringName = try ApproveAgentDraft.agentNameWithExpiration(
            baseName: "Hyper iOS",
            validUntil: validUntil
        )
        let draft = try ApproveAgentDraft(
            agentAddress: "0x1111111111111111111111111111111111111111",
            agentName: expiringName,
            nonce: 1_786_000_000_000,
            environment: .testnet
        )

        XCTAssertEqual(expiringName, "Hyper iOS valid_until 1786086400000")
        let action = draft.actionJSON
        XCTAssertEqual(action["agentName"] as? String, expiringName)
        let typedMessage = try XCTUnwrap(draft.typedDataJSON["message"] as? [String: Any])
        XCTAssertEqual(typedMessage["agentName"] as? String, expiringName)
    }

    func testApproveAgentDraftRejectsLongBaseAgentName() throws {
        XCTAssertThrowsError(
            try ApproveAgentDraft.agentNameWithExpiration(
                baseName: "This agent name is too long",
                validUntil: Date(timeIntervalSince1970: 1_786_086_400)
            )
        )
        XCTAssertThrowsError(
            try ApproveAgentDraft(
                agentAddress: "0x1111111111111111111111111111111111111111",
                agentName: "This agent name is too long valid_until 1786086400000",
                nonce: 1_786_000_000_000,
                environment: .testnet
            )
        )
    }

    func testAgentSignedActionsCanDisableExpiresAfterForCompatibility() async throws {
        let signer = RecordingSigner()
        var capturedEnvelope: [String: Any]?

        ExchangeURLProtocol.handler = { request in
            let body = try XCTUnwrap(Self.bodyData(from: request))
            capturedEnvelope = try XCTUnwrap(JSONSerialization.jsonObject(with: body) as? [String: Any])

            let response = HTTPURLResponse(
                url: request.url!,
                statusCode: 200,
                httpVersion: nil,
                headerFields: ["Content-Type": "application/json"]
            )!
            let payload = """
            {"status":"ok","response":{"type":"order","data":{"statuses":[{"resting":{"oid":1}}]}}}
            """.data(using: .utf8)!
            return (response, payload)
        }

        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [ExchangeURLProtocol.self]
        let service = ExchangeService(
            environment: .testnet,
            signer: signer,
            session: URLSession(configuration: configuration),
            agentActionExpiryMilliseconds: nil
        )
        let order = OrderRequest(
            coin: "BTC",
            assetID: 3,
            isBuy: true,
            price: 100,
            size: 0.01,
            reduceOnly: false,
            tif: .gtc
        )

        _ = try await service.placeOrders([order])

        let envelope = try XCTUnwrap(capturedEnvelope)
        XCTAssertNil(envelope["expiresAfter"])
        let signedExpirations = await signer.expiresAfters
        XCTAssertEqual(signedExpirations, [nil])
    }

    func testModifyOrdersEncodesBatchModifyAction() async throws {
        let signer = RecordingSigner()
        var capturedAction: [String: Any]?

        ExchangeURLProtocol.handler = { request in
            let body = try XCTUnwrap(Self.bodyData(from: request))
            let object = try XCTUnwrap(JSONSerialization.jsonObject(with: body) as? [String: Any])
            capturedAction = try XCTUnwrap(object["action"] as? [String: Any])

            let response = HTTPURLResponse(
                url: request.url!,
                statusCode: 200,
                httpVersion: nil,
                headerFields: ["Content-Type": "application/json"]
            )!
            let payload = #"{"status":"ok","response":{"type":"default"}}"#.data(using: .utf8)!
            return (response, payload)
        }

        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [ExchangeURLProtocol.self]
        let service = ExchangeService(
            environment: .testnet,
            signer: signer,
            session: URLSession(configuration: configuration)
        )
        let order = OrderRequest(
            coin: "BTC",
            assetID: 3,
            isBuy: false,
            price: 101.25,
            size: 0.2,
            reduceOnly: true,
            tif: .alo
        )

        let response = try await service.modifyOrders([
            ModifyOrderRequest(oid: 42, order: order)
        ])

        XCTAssertEqual(response.statuses, [.success])
        let signedNonces = await signer.nonces
        XCTAssertEqual(signedNonces.count, 1)

        let action = try XCTUnwrap(capturedAction)
        XCTAssertEqual(action["type"] as? String, "batchModify")
        XCTAssertNil(action["a"])
        let modifies = try XCTUnwrap(action["modifies"] as? [[String: Any]])
        XCTAssertEqual(modifies.count, 1)
        XCTAssertEqual(modifies.first?["oid"] as? Int, 42)
        let encodedOrder = try XCTUnwrap(modifies.first?["order"] as? [String: Any])
        XCTAssertEqual(encodedOrder["a"] as? Int, 3)
        XCTAssertEqual(encodedOrder["b"] as? Bool, false)
        XCTAssertEqual(encodedOrder["p"] as? String, "101.25")
        XCTAssertEqual(encodedOrder["s"] as? String, "0.2")
        XCTAssertEqual(encodedOrder["r"] as? Bool, true)
        let orderType = try XCTUnwrap(encodedOrder["t"] as? [String: Any])
        let limitType = try XCTUnwrap(orderType["limit"] as? [String: Any])
        XCTAssertEqual(limitType["tif"] as? String, "Alo")
    }

    func testPlaceOrdersEncodesTriggerTPSLAction() async throws {
        let signer = RecordingSigner()
        var capturedAction: [String: Any]?

        ExchangeURLProtocol.handler = { request in
            let body = try XCTUnwrap(Self.bodyData(from: request))
            let object = try XCTUnwrap(JSONSerialization.jsonObject(with: body) as? [String: Any])
            capturedAction = try XCTUnwrap(object["action"] as? [String: Any])

            let response = HTTPURLResponse(
                url: request.url!,
                statusCode: 200,
                httpVersion: nil,
                headerFields: ["Content-Type": "application/json"]
            )!
            let payload = """
            {"status":"ok","response":{"type":"order","data":{"statuses":[{"resting":{"oid":7}}]}}}
            """.data(using: .utf8)!
            return (response, payload)
        }

        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [ExchangeURLProtocol.self]
        let service = ExchangeService(
            environment: .testnet,
            signer: signer,
            session: URLSession(configuration: configuration)
        )
        let order = OrderRequest(
            coin: "ETH",
            assetID: 4,
            isBuy: false,
            price: 1960,
            size: 1.5,
            reduceOnly: true,
            tif: .ioc,
            trigger: TriggerOrderRequest(
                triggerPrice: 2000,
                isMarket: true,
                tpsl: .takeProfit
            )
        )

        let response = try await service.placeOrders([order], grouping: "positionTpsl")

        XCTAssertEqual(response.statuses, [.resting(oid: 7)])
        let action = try XCTUnwrap(capturedAction)
        XCTAssertEqual(action["type"] as? String, "order")
        XCTAssertEqual(action["grouping"] as? String, "positionTpsl")
        let orders = try XCTUnwrap(action["orders"] as? [[String: Any]])
        let encodedOrder = try XCTUnwrap(orders.first)
        XCTAssertEqual(encodedOrder["a"] as? Int, 4)
        XCTAssertEqual(encodedOrder["b"] as? Bool, false)
        XCTAssertEqual(encodedOrder["p"] as? String, "1960")
        XCTAssertEqual(encodedOrder["s"] as? String, "1.5")
        XCTAssertEqual(encodedOrder["r"] as? Bool, true)
        let orderType = try XCTUnwrap(encodedOrder["t"] as? [String: Any])
        let triggerType = try XCTUnwrap(orderType["trigger"] as? [String: Any])
        XCTAssertEqual(triggerType["triggerPx"] as? String, "2000")
        XCTAssertEqual(triggerType["isMarket"] as? Bool, true)
        XCTAssertEqual(triggerType["tpsl"] as? String, "tp")
    }

    func testUpdateLeverageEncodesSignedAction() async throws {
        let signer = RecordingSigner()
        var capturedAction: [String: Any]?

        ExchangeURLProtocol.handler = { request in
            let body = try XCTUnwrap(Self.bodyData(from: request))
            let object = try XCTUnwrap(JSONSerialization.jsonObject(with: body) as? [String: Any])
            capturedAction = try XCTUnwrap(object["action"] as? [String: Any])

            let response = HTTPURLResponse(
                url: request.url!,
                statusCode: 200,
                httpVersion: nil,
                headerFields: ["Content-Type": "application/json"]
            )!
            let payload = """
            {"status":"ok","response":{"type":"default"}}
            """.data(using: .utf8)!
            return (response, payload)
        }

        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [ExchangeURLProtocol.self]
        let service = ExchangeService(
            environment: .testnet,
            signer: signer,
            session: URLSession(configuration: configuration)
        )

        let response = try await service.updateLeverage(assetID: 4, isCross: false, leverage: 7)

        XCTAssertEqual(response.statuses, [.success])
        let signedNonces = await signer.nonces
        XCTAssertEqual(signedNonces.count, 1)

        let action = try XCTUnwrap(capturedAction)
        XCTAssertEqual(action["type"] as? String, "updateLeverage")
        XCTAssertEqual(action["asset"] as? Int, 4)
        XCTAssertEqual(action["isCross"] as? Bool, false)
        XCTAssertEqual(action["leverage"] as? Int, 7)
    }

    func testUpdateIsolatedMarginEncodesSignedAction() async throws {
        let signer = RecordingSigner()
        var capturedAction: [String: Any]?

        ExchangeURLProtocol.handler = { request in
            let body = try XCTUnwrap(Self.bodyData(from: request))
            let object = try XCTUnwrap(JSONSerialization.jsonObject(with: body) as? [String: Any])
            capturedAction = try XCTUnwrap(object["action"] as? [String: Any])

            let response = HTTPURLResponse(
                url: request.url!,
                statusCode: 200,
                httpVersion: nil,
                headerFields: ["Content-Type": "application/json"]
            )!
            let payload = """
            {"status":"ok","response":{"type":"default"}}
            """.data(using: .utf8)!
            return (response, payload)
        }

        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [ExchangeURLProtocol.self]
        let service = ExchangeService(
            environment: .testnet,
            signer: signer,
            session: URLSession(configuration: configuration)
        )

        let response = try await service.updateIsolatedMargin(assetID: 4, amountUSDC: -12.345678)

        XCTAssertEqual(response.statuses, [.success])
        let signedNonces = await signer.nonces
        XCTAssertEqual(signedNonces.count, 1)

        let action = try XCTUnwrap(capturedAction)
        XCTAssertEqual(action["type"] as? String, "updateIsolatedMargin")
        XCTAssertEqual(action["asset"] as? Int, 4)
        XCTAssertEqual(action["isBuy"] as? Bool, true)
        XCTAssertEqual(action["ntli"] as? Int, -12_345_678)
    }

    func testUpdateIsolatedMarginRejectsZeroAndOverPreciseAmounts() async throws {
        let signer = RecordingSigner()
        let service = ExchangeService(environment: .testnet, signer: signer)

        do {
            _ = try await service.updateIsolatedMargin(assetID: 4, amountUSDC: 0)
            XCTFail("Expected zero margin update to be rejected")
        } catch let error as HyperliquidError {
            XCTAssertTrue(error.localizedDescription.contains("must not be 0"))
        }

        do {
            _ = try await service.updateIsolatedMargin(assetID: 4, amountUSDC: 0.0000001)
            XCTFail("Expected over-precise margin update to be rejected")
        } catch let error as HyperliquidError {
            XCTAssertTrue(error.localizedDescription.contains("more than 6 decimals"))
        }

        let signedNonces = await signer.nonces
        XCTAssertEqual(signedNonces, [])
    }

    func testScheduleCancelEncodesSignedActionWithTime() async throws {
        let signer = RecordingSigner()
        var capturedAction: [String: Any]?

        ExchangeURLProtocol.handler = { request in
            let body = try XCTUnwrap(Self.bodyData(from: request))
            let object = try XCTUnwrap(JSONSerialization.jsonObject(with: body) as? [String: Any])
            capturedAction = try XCTUnwrap(object["action"] as? [String: Any])

            let response = HTTPURLResponse(
                url: request.url!,
                statusCode: 200,
                httpVersion: nil,
                headerFields: ["Content-Type": "application/json"]
            )!
            let payload = #"{"status":"ok","response":{"type":"default"}}"#.data(using: .utf8)!
            return (response, payload)
        }

        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [ExchangeURLProtocol.self]
        let service = ExchangeService(
            environment: .testnet,
            signer: signer,
            session: URLSession(configuration: configuration)
        )

        let response = try await service.scheduleCancel(time: 1_786_000_060_000)

        XCTAssertEqual(response.statuses, [.success])
        let signedNonces = await signer.nonces
        XCTAssertEqual(signedNonces.count, 1)

        let action = try XCTUnwrap(capturedAction)
        XCTAssertEqual(action["type"] as? String, "scheduleCancel")
        XCTAssertEqual(action["time"] as? Int, 1_786_000_060_000)
    }

    func testScheduleCancelEncodesSignedActionWithoutTimeWhenClearing() async throws {
        let signer = RecordingSigner()
        var capturedAction: [String: Any]?

        ExchangeURLProtocol.handler = { request in
            let body = try XCTUnwrap(Self.bodyData(from: request))
            let object = try XCTUnwrap(JSONSerialization.jsonObject(with: body) as? [String: Any])
            capturedAction = try XCTUnwrap(object["action"] as? [String: Any])

            let response = HTTPURLResponse(
                url: request.url!,
                statusCode: 200,
                httpVersion: nil,
                headerFields: ["Content-Type": "application/json"]
            )!
            let payload = #"{"status":"ok","response":{"type":"default"}}"#.data(using: .utf8)!
            return (response, payload)
        }

        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [ExchangeURLProtocol.self]
        let service = ExchangeService(
            environment: .testnet,
            signer: signer,
            session: URLSession(configuration: configuration)
        )

        let response = try await service.scheduleCancel(time: nil)

        XCTAssertEqual(response.statuses, [.success])
        let signedNonces = await signer.nonces
        XCTAssertEqual(signedNonces.count, 1)

        let action = try XCTUnwrap(capturedAction)
        XCTAssertEqual(action["type"] as? String, "scheduleCancel")
        XCTAssertNil(action["time"])
    }

    func testParsesSignatureJSONAndCompactHex() throws {
        let jsonSignature = try EIP712Signature.parse("""
        {"r":"0xaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa","s":"0xbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb","v":"0x1c"}
        """)
        XCTAssertEqual(jsonSignature.r, "0xaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa")
        XCTAssertEqual(jsonSignature.s, "0xbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb")
        XCTAssertEqual(jsonSignature.v, 28)

        let compact = "0x" +
            String(repeating: "1", count: 64) +
            String(repeating: "2", count: 64) +
            "00"
        let compactSignature = try EIP712Signature.parse(compact)
        XCTAssertEqual(compactSignature.r, "0x\(String(repeating: "1", count: 64))")
        XCTAssertEqual(compactSignature.s, "0x\(String(repeating: "2", count: 64))")
        XCTAssertEqual(compactSignature.v, 27)
    }

    private static func bodyData(from request: URLRequest) -> Data? {
        if let body = request.httpBody { return body }
        guard let stream = request.httpBodyStream else { return nil }

        stream.open()
        defer { stream.close() }

        var data = Data()
        var buffer = [UInt8](repeating: 0, count: 1024)
        while stream.hasBytesAvailable {
            let count = stream.read(&buffer, maxLength: buffer.count)
            guard count >= 0 else { return nil }
            if count == 0 { break }
            data.append(buffer, count: count)
        }
        return data
    }
}

private actor RecordingSigner: ActionSigning {
    nonisolated let vaultAddress: String? = nil
    private(set) var nonces: [Int] = []
    private(set) var expiresAfters: [Int?] = []

    func sign(
        action: HyperliquidWireValue,
        nonce: Int,
        isMainnet: Bool,
        expiresAfter: Int?
    ) async throws -> EIP712Signature {
        nonces.append(nonce)
        expiresAfters.append(expiresAfter)
        return EIP712Signature(
            r: "0x0000000000000000000000000000000000000000000000000000000000000001",
            s: "0x0000000000000000000000000000000000000000000000000000000000000002",
            v: 27
        )
    }
}

private actor FailingSigner: ActionSigning {
    nonisolated let vaultAddress: String? = nil
    private(set) var attempts = 0

    func sign(
        action: HyperliquidWireValue,
        nonce: Int,
        isMainnet: Bool,
        expiresAfter: Int?
    ) async throws -> EIP712Signature {
        attempts += 1
        throw HyperliquidError.signing("Injected signing failure")
    }
}

private final class ExchangeURLProtocol: URLProtocol {
    typealias Handler = (URLRequest) throws -> (HTTPURLResponse, Data)

    static var handler: Handler?

    override class func canInit(with request: URLRequest) -> Bool {
        true
    }

    override class func canonicalRequest(for request: URLRequest) -> URLRequest {
        request
    }

    override func startLoading() {
        guard let handler = Self.handler else {
            client?.urlProtocol(self, didFailWithError: URLError(.badServerResponse))
            return
        }

        do {
            let (response, data) = try handler(request)
            client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
            client?.urlProtocol(self, didLoad: data)
            client?.urlProtocolDidFinishLoading(self)
        } catch {
            client?.urlProtocol(self, didFailWithError: error)
        }
    }

    override func stopLoading() {}
}
