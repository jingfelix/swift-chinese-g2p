import ChineseLexicon
import ChineseSegmenter

/// Pinyin readings, like pypinyin 0.55's
/// `lazy_pinyin(words, style=TONE3, tone_sandhi=True, neutral_tone_with_five=True)`.
///
/// Unlike pypinyin, a word outside the pinyin dictionary is read by way of the words
/// inside it rather than character by character: 重庆市 starts with 重庆, `chong2 qing4`.
///
/// A reading is the syllable with its tone as a digit, such as `zhong1` or `lv4`;
/// 5 is the neutral tone. Text that is not Chinese passes through unchanged.
public struct PinyinConverter: Sendable {
    private let lexicon = Lexicon.shared
    private let segmenter = Segmenter()

    public init() {}

    /// Readings of unsegmented text, which is first cut into words by `Segmenter`.
    public func convert(_ text: String) -> [String] {
        convert(segmenter.cut(Array(text.unicodeScalars))).map { String(scalars: $0) }
    }

    /// Readings of text that is already cut into words. Words decide the reading of
    /// characters that have several, and tones only affect each other within a word.
    public func convert(words: [String]) -> [String] {
        convert(words.map { Array($0.unicodeScalars)[...] }).map { String(scalars: $0) }
    }

    private func convert(_ words: [ArraySlice<Unicode.Scalar>]) -> [[Unicode.Scalar]] {
        var result: [[Unicode.Scalar]] = []
        for word in words {
            if word.allSatisfy(\.isHan) {
                appendReadings(of: word, to: &result)
                continue
            }
            for (run, isHan) in word.runs(where: \.isHan) {
                guard isHan else {
                    result.append(Array(run))
                    continue
                }
                var start = run.startIndex
                while start < run.endIndex {
                    let end = start + lexicon.longestPhrase(in: run, at: start)
                    appendReadings(of: run[start..<end], to: &result)
                    start = end
                }
            }
        }
        return result
    }

    private func appendReadings(of word: ArraySlice<Unicode.Scalar>, to result: inout [[Unicode.Scalar]]) {
        var syllables = self.syllables(of: word)
        Self.applyThirdToneSandhi(&syllables)
        Self.applySandhi(to: "不", finalTone: 4, in: Array(word), &syllables)
        Self.applySandhi(to: "一", finalTone: 1, in: Array(word), &syllables)
        for syllable in syllables {
            let tone = syllable.tone == 0 ? 5 : syllable.tone
            result.append(syllable.base + [Unicode.Scalar(UInt8(ascii: "0") + tone)])
        }
    }

    /// The dictionary reading of a word or, when it has none, of the words it consists of.
    private func syllables(of word: ArraySlice<Unicode.Scalar>) -> [Lexicon.Syllable] {
        if let phrase = lexicon.phraseReading(word) { return phrase }
        if word.count > 1 { return segmenter.divide(word).flatMap { syllables(of: $0) } }
        return word.map { lexicon.reading(of: $0) ?? Lexicon.Syllable(base: [$0], tone: 0) }
    }

    /// Of consecutive third tones, all but the last become second tones.
    ///
    /// This follows pypinyin literally: the run is counted at the end of the word,
    /// but the change starts from the word's first third tone.
    private static func applyThirdToneSandhi(_ syllables: inout [Lexicon.Syllable]) {
        let run = syllables.reversed().prefix { $0.tone == 3 }.count
        guard run >= 2 else { return }
        var remaining = run - 1
        for index in syllables.indices where syllables[index].tone == 3 && remaining > 0 {
            syllables[index].tone = 2
            remaining -= 1
        }
    }

    /// 不 and 一 take the second tone before a fourth tone and the fourth tone elsewhere.
    private static func applySandhi(
        to character: Unicode.Scalar, finalTone: UInt8, in word: [Unicode.Scalar],
        _ syllables: inout [Lexicon.Syllable]
    ) {
        for index in word.indices where word[index] == character && syllables[index].tone != 0 {
            if index == word.count - 1 {
                syllables[index].tone = finalTone
            } else if syllables[index + 1].tone != 4 {
                syllables[index].tone = 4
            } else if syllables[index].tone == 4 {
                syllables[index].tone = 2
            }
        }
    }
}
