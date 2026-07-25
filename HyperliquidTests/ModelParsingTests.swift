import XCTest
@testable import HyperExchange

final class ModelParsingTests: XCTestCase {
    func testParsesMarketDetailJSONModels() throws {
        let book = try XCTUnwrap(OrderBook(json: [
            "coin": "BTC",
            "levels": [
                [
                    ["px": "100.1", "sz": "0.5", "n": 2]
                ],
                [
                    ["px": "100.2", "sz": "0.7", "n": 3]
                ]
            ]
        ]))

        XCTAssertEqual(book.coin, "BTC")
        XCTAssertEqual(book.bids.first?.price, 100.1)
        XCTAssertEqual(book.asks.first?.size, 0.7)
        XCTAssertEqual(try XCTUnwrap(book.spread), 0.10000000000000853, accuracy: 0.0000000001)

        let candle = try XCTUnwrap(Candle(json: [
            "t": 1_000,
            "T": 61_000,
            "s": "BTC",
            "i": "1m",
            "o": "100",
            "c": "101",
            "h": "102",
            "l": "99",
            "v": "12.5",
            "n": 4
        ]))

        XCTAssertEqual(candle.interval, .oneMinute)
        XCTAssertEqual(candle.close, 101)
        XCTAssertTrue(candle.isUp)
    }

    func testParsesAccountJSONModels() throws {
        let account = try XCTUnwrap(AccountState(address: "0xabc", json: [
            "marginSummary": [
                "accountValue": "1000.5",
                "totalNtlPos": "250",
                "totalRawUsd": "900",
                "totalMarginUsed": "50"
            ],
            "crossMarginSummary": [
                "accountValue": "1000.5",
                "totalNtlPos": "250",
                "totalRawUsd": "900",
                "totalMarginUsed": "50"
            ],
            "crossMaintenanceMarginUsed": "12.3",
            "withdrawable": "800",
            "time": 1_700_000_000_000,
            "assetPositions": [
                [
                    "position": [
                        "coin": "ETH",
                        "szi": "-1.5",
                        "entryPx": "2000",
                        "positionValue": "3000",
                        "unrealizedPnl": "-15.25",
                        "returnOnEquity": "-0.05",
                        "liquidationPx": "2500",
                        "marginUsed": "300",
                        "leverage": ["type": "cross", "value": 10],
                        "maxLeverage": 50
                    ]
                ]
            ]
        ]))

        XCTAssertEqual(account.marginSummary.accountValue, 1000.5)
        XCTAssertEqual(account.activePositions.count, 1)
        XCTAssertEqual(account.activePositions.first?.coin, "ETH")
        XCTAssertEqual(account.activePositions.first?.direction, .short)
        XCTAssertEqual(account.activePositions.first?.leverage?.title, "10x Cross")

        let order = try XCTUnwrap(OpenOrder(json: [
            "coin": "ETH",
            "side": "A",
            "limitPx": "2100",
            "sz": "0.4",
            "origSz": "0.5",
            "reduceOnly": true,
            "oid": 42,
            "timestamp": 1_700_000_001_000
        ]))

        XCTAssertEqual(order.side, .sell)
        XCTAssertEqual(order.orderID, 42)
        XCTAssertEqual(order.limitPrice, 2100)
        XCTAssertEqual(order.reduceOnly, true)

        let fill = try XCTUnwrap(UserFill(json: [
            "coin": "ETH",
            "px": "2050",
            "sz": "0.2",
            "side": "B",
            "time": 1_700_000_002_000,
            "dir": "Open Long",
            "closedPnl": "0",
            "oid": 43,
            "tid": 99,
            "fee": "0.01",
            "feeToken": "USDC",
            "crossed": true
        ]))

        XCTAssertEqual(fill.side, .buy)
        XCTAssertEqual(fill.price, 2050)
        XCTAssertEqual(fill.crossed, true)
    }

    func testParsesWebSocketConnectionEvents() {
        let connected = WSMessage(channel: "connection", data: ["event": "connected"])
        XCTAssertEqual(connected.connectionEvent, .connected)
        XCTAssertFalse(connected.needsRESTSnapshotRefresh)

        let reconnected = WSMessage(channel: "connection", data: ["event": "reconnected"])
        XCTAssertEqual(reconnected.connectionEvent, .reconnected)
        XCTAssertTrue(reconnected.needsRESTSnapshotRefresh)

        let failed = WSMessage(channel: "connection", data: ["event": "failed", "message": "domain=NSURLErrorDomain code=-1009"])
        XCTAssertEqual(failed.connectionEvent, .failed)
        XCTAssertFalse(failed.needsRESTSnapshotRefresh)

        let marketMessage = WSMessage(channel: "allMids", data: ["mids": ["BTC": "100"]])
        XCTAssertNil(marketMessage.connectionEvent)
        XCTAssertFalse(marketMessage.needsRESTSnapshotRefresh)
    }
}
