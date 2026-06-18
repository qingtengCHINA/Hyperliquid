// swift-tools-version: 6.1

import PackageDescription

let package = Package(
    name: "HLsecp256k1",
    platforms: [
        .iOS(.v18),
        .macOS(.v15)
    ],
    products: [
        .library(name: "HLsecp256k1", targets: ["HLsecp256k1"])
    ],
    targets: [
        .target(
            name: "HLsecp256k1",
            dependencies: ["libsecp256k1"]
        ),
        .target(
            name: "libsecp256k1",
            path: "Sources/libsecp256k1",
            publicHeadersPath: "include",
            cSettings: [
                .define("ECMULT_GEN_PREC_BITS", to: "4"),
                .define("ECMULT_WINDOW_SIZE", to: "15"),
                .define("ENABLE_MODULE_EXTRAKEYS"),
                .define("ENABLE_MODULE_RECOVERY"),
                .headerSearchPath("src")
            ]
        ),
        .testTarget(
            name: "HLsecp256k1Tests",
            dependencies: ["HLsecp256k1"]
        )
    ],
    swiftLanguageModes: [.v6],
    cLanguageStandard: .c89
)
