import ChineseNumbers
import ChineseSegmenter
import Pinyin
import XCTest

// Except for words outside its dictionary, expected values come from jieba 0.42.1,
// pypinyin 0.55.0 and cn2an 0.5.24.
// scripts/compare_with_python.py covers far more text.

final class SegmenterTests: XCTestCase {
    private let segmenter = Segmenter()

    func testDictionaryWords() {
        XCTAssertEqual(segmenter.cut("我来到北京清华大学"), ["我", "来到", "北京", "清华大学"])
    }

    func testUnknownWords() {
        XCTAssertEqual(segmenter.cut("他来到了网易杭研大厦"), ["他", "来到", "了", "网易", "杭研", "大厦"])
    }

    func testMixedTextIsPreserved() {
        let text = "用 PyTorch 2.8 跑了12.5%，\r\n很快😀𠮷e\u{301}！"
        XCTAssertEqual(segmenter.cut(text).map { Array($0.unicodeScalars) }.joined().map { $0 }, Array(text.unicodeScalars))
        XCTAssertEqual(segmenter.cut("跑了12.5%，"), ["跑", "了", "12.5%", "，"])
        XCTAssertEqual(segmenter.cut(""), [])
    }
}

final class PinyinTests: XCTestCase {
    private let converter = PinyinConverter()

    func testPolyphonicCharacters() {
        XCTAssertEqual(
            converter.convert("重庆银行的行长"), ["chong2", "qing4", "yin2", "hang2", "de5", "hang2", "zhang3"])
        XCTAssertEqual(converter.convert("很重要"), ["hen3", "zhong4", "yao4"])
    }

    func testWordsOutsideTheDictionaryUseTheirParts() {
        XCTAssertEqual(converter.convert(words: ["重庆市"]), ["chong2", "qing4", "shi4"])
        XCTAssertEqual(converter.convert(words: ["本行政区域"]), ["ben3", "xing2", "zheng4", "qu1", "yu4"])
        XCTAssertEqual(converter.convert(words: ["中国人民银行"]), ["zhong1", "guo2", "ren2", "min2", "yin2", "hang2"])
    }

    func testToneSandhi() {
        XCTAssertEqual(converter.convert(words: ["你好"]), ["ni2", "hao3"])
        XCTAssertEqual(converter.convert(words: ["不对"]), ["bu2", "dui4"])
        XCTAssertEqual(converter.convert(words: ["一起"]), ["yi4", "qi3"])
    }

    func testNeutralToneAndUmlaut() {
        XCTAssertEqual(converter.convert("绿的"), ["lv4", "de5"])
    }

    func testOtherTextPassesThrough() {
        XCTAssertEqual(converter.convert("用GPU，好"), ["yong4", "GPU", "，", "hao3"])
        XCTAssertEqual(converter.convert(""), [])
    }
}

final class ChineseNumberTests: XCTestCase {
    func testNormalization() {
        let normalizer = ChineseNumberNormalizer()
        for (text, expected) in [
            "今天是2026年10月14日": "今天是二零二六年十月十四日", "涨了12.5%": "涨了百分之十二点五",
            "3/4": "四分之三", "-5℃": "-五摄氏度", "10010": "一万零一十", "3-5个": "三到五个",
            "没有数字": "没有数字", "12345678901234567890": "12345678901234567890",
        ] {
            XCTAssertEqual(normalizer.normalize(text), expected)
        }
    }
}
