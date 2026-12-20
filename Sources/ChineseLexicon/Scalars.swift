// jieba and pypinyin work on code points rather than grapheme clusters. Using
// Unicode scalars keeps indices and lengths identical.

extension Unicode.Scalar {
    package var isASCIILetter: Bool { ("a"..."z").contains(self) || ("A"..."Z").contains(self) }

    package var isDecimalDigit: Bool { properties.generalCategory == .decimalNumber }

    /// Characters pypinyin treats as Han.
    package var isHan: Bool {
        switch value {
        case 0x3007, 0xE815...0xE864, 0x3400...0x4DBF, 0x4E00...0x9FFF, 0xF900...0xFAFF,
            0x20000...0x2A6DF, 0x2A703...0x2B73F, 0x2B740...0x2B81D, 0x2B825...0x2BF6E,
            0x2C029...0x2CE93, 0x2D016, 0x2D11B...0x2EBD9, 0x2F80A...0x2FA1F,
            0x30000...0x3134A, 0x31350...0x32389:
            return true
        default:
            return false
        }
    }
}

extension String {
    package init(scalars: some Sequence<Unicode.Scalar>) {
        var view = String.UnicodeScalarView()
        view.append(contentsOf: scalars)
        self.init(view)
    }
}

extension ArraySlice {
    /// Split into maximal runs of elements with the same predicate result.
    package func runs(where predicate: (Element) -> Bool) -> [(ArraySlice<Element>, Bool)] {
        var result: [(ArraySlice<Element>, Bool)] = []
        var start = startIndex
        while start < endIndex {
            let kind = predicate(self[start])
            var end = start + 1
            while end < endIndex, predicate(self[end]) == kind { end += 1 }
            result.append((self[start..<end], kind))
            start = end
        }
        return result
    }
}
