import Foundation
import XCTest
@testable import HLsecp256k1

final class HLsecp256k1Tests: XCTestCase {
    func testSignsKnownHyperliquidDigest() throws {
        let digest = try XCTUnwrap(Data(hex: "e0aabfac88a47d3e7028b6ba6a94b30c8afcfffac26cbce788cf362b1312eafa"))
        let privateKey = try XCTUnwrap(Data(hex: "0123456789012345678901234567890123456789012345678901234567890123"))

        let signature = try HLsecp256k1.signRecoverable(digest: digest, privateKey: privateKey)

        XCTAssertEqual(signature.compactSignature.hexString, "053749d5b30552aeb2fca34b530185976545bb22d0b3ce6f62e31be961a59298755c40ba9bf05223521753995abb2f73ab3229be8ec921f350cb447e384d8ed8")
        XCTAssertEqual(signature.recoveryID, 0)
    }
}

private extension Data {
    init?(hex: String) {
        guard hex.count.isMultiple(of: 2) else { return nil }

        var bytes: [UInt8] = []
        bytes.reserveCapacity(hex.count / 2)

        var index = hex.startIndex
        while index < hex.endIndex {
            let next = hex.index(index, offsetBy: 2)
            guard let byte = UInt8(hex[index..<next], radix: 16) else { return nil }
            bytes.append(byte)
            index = next
        }

        self = Data(bytes)
    }

    var hexString: String {
        map { String(format: "%02x", $0) }.joined()
    }
}
