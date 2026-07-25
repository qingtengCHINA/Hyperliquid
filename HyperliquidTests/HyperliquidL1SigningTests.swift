import XCTest
@testable import HyperExchange

final class HyperliquidL1SigningTests: XCTestCase {
    func testActionHashMatchesOfficialPythonSDKVector() throws {
        let action = HyperliquidWireValue.map([
            ("type", .string("order")),
            ("orders", .array([
                .map([
                    ("a", .int(4)),
                    ("b", .bool(true)),
                    ("p", .string("1670.1")),
                    ("s", .string("0.0147")),
                    ("r", .bool(false)),
                    ("t", .map([
                        ("limit", .map([
                            ("tif", .string("Ioc"))
                        ]))
                    ]))
                ])
            ])),
            ("grouping", .string("na"))
        ])

        let hash = try HyperliquidL1Signing.actionHash(
            action: action,
            vaultAddress: nil,
            nonce: 1_677_777_606_040,
            expiresAfter: nil
        )

        XCTAssertEqual(hash.hlHexString, "0fcbeda5ae3c4950a548021552a4fea2226858c4453571bf3f24ba017eac2908")
    }

    func testFloatToWireRejectsOverPreciseValues() throws {
        XCTAssertEqual(try HyperliquidL1Signing.floatToWire(1670.10000000), "1670.1")
        XCTAssertEqual(try HyperliquidL1Signing.floatToWire(0.0147), "0.0147")
        XCTAssertThrowsError(try HyperliquidL1Signing.floatToWire(0.000000001))
    }

    func testSecp256k1EthereumAddressMatchesKnownPrivateKey() throws {
        let privateKey = try Data(hlHex: "0123456789012345678901234567890123456789012345678901234567890123")

        let address = try Secp256k1Signer.ethereumAddress(privateKeyData: privateKey)

        XCTAssertEqual(address, "0x14791697260e4c9a71f18484c9f997b308e59325")
    }
}
