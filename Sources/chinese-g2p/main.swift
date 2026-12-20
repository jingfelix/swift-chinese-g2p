import ChineseNumbers
import ChineseSegmenter
import Foundation
import Pinyin

/// One JSON string per input line; one JSON object with the result of each stage per
/// output line. Numbers are not replaced before segmentation here.
func dump() throws {
    struct Result: Encodable {
        let numbers: String
        let words: [String]
        let pinyin: [String]
    }
    let (normalizer, segmenter, converter) = (ChineseNumberNormalizer(), Segmenter(), PinyinConverter())
    while let line = readLine() {
        // Foundation's JSON and regular expressions leave temporary objects behind.
        try autoreleasepool {
            let text = try JSONDecoder().decode(String.self, from: Data(line.utf8))
            let result = Result(
                numbers: normalizer.normalize(text), words: segmenter.cut(text), pinyin: converter.convert(text))
            print(String(decoding: try JSONEncoder().encode(result), as: UTF8.self))
        }
    }
}

let arguments = CommandLine.arguments.dropFirst().map { $0 }
do {
    switch arguments.first {
    case "dump" where arguments.count == 1: try dump()
    case "build-lexicon" where arguments.count == 6:
        let files = arguments.dropFirst().map { URL(fileURLWithPath: $0) }
        try LexiconBuilder.build(
            jiebaWords: files[0], jiebaModel: files[1], phrases: files[2], characters: files[3], to: files[4])
    default:
        throw BuildError("usage: chinese-g2p dump | build-lexicon dict.txt prob_emit.py phrases_dict.json pinyin_dict.json OUTPUT")
    }
} catch {
    FileHandle.standardError.write(Data("chinese-g2p: \(error)\n".utf8))
    exit(1)
}
