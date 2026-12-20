// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "swift-chinese-g2p",
    platforms: [.macOS(.v12), .iOS(.v15)],
    products: [
        .library(name: "ChineseSegmenter", targets: ["ChineseSegmenter"]),
        .library(name: "Pinyin", targets: ["Pinyin"]),
        .library(name: "ChineseNumbers", targets: ["ChineseNumbers"]),
    ],
    targets: [
        // lexicon.c includes lexicon.bin in the library through the header search path.
        .target(name: "CLexicon", exclude: ["lexicon.bin"], cSettings: [.headerSearchPath(".")]),
        .target(name: "ChineseLexicon", dependencies: ["CLexicon"]),
        .target(name: "ChineseSegmenter", dependencies: ["ChineseLexicon"]),
        .target(name: "Pinyin", dependencies: ["ChineseLexicon", "ChineseSegmenter"]),
        .target(name: "ChineseNumbers"),
        // Development tool: compiles the lexicon and prints results for scripts/compare_with_python.py.
        .executableTarget(
            name: "chinese-g2p",
            dependencies: ["ChineseLexicon", "ChineseSegmenter", "Pinyin", "ChineseNumbers"]),
        .testTarget(
            name: "ChineseG2PTests", dependencies: ["ChineseSegmenter", "Pinyin", "ChineseNumbers"]),
    ]
)
