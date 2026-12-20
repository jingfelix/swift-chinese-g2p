#!/bin/sh
# Rebuild Sources/CLexicon/lexicon.bin from the original jieba and pypinyin data.
set -eu
cd "$(dirname "$0")/.."
WORK=$(mktemp -d "${TMPDIR:-/tmp}/chinese-g2p.XXXXXX")
trap 'rm -rf "$WORK"' EXIT

fetch() { # url sha256 name
    curl -fsSL --retry 3 -o "$WORK/$3" "$1"
    echo "$2  $WORK/$3" | shasum -a 256 -c - >/dev/null
}
JIEBA=https://raw.githubusercontent.com/fxsjy/jieba/v0.42.1/jieba
PYPINYIN=https://raw.githubusercontent.com/mozillazg/python-pinyin/v0.55.0/pypinyin
fetch $JIEBA/dict.txt 7197c3211ddd98962b036cdf40324d1ea2bfaa12bd028e68faa70111a88e12a8 dict.txt
fetch $JIEBA/finalseg/prob_emit.py 27d46b1c9efe4dd148fde8be042a21be40e3562d0c7f1273f9de7abae12ebb8d prob_emit.py
fetch $PYPINYIN/phrases_dict.json a45ff140a6b631ca9c82127b280a2f414e0aba6bb2824a0e9d1e77fff359c665 phrases_dict.json
fetch $PYPINYIN/pinyin_dict.json 5f294c01e6c6c0a1c8e329c79335a3f8e0b27d06bf1de7a99244b765892d1e5b pinyin_dict.json

swift build -c release --product chinese-g2p
"$(swift build -c release --show-bin-path)/chinese-g2p" build-lexicon \
    "$WORK/dict.txt" "$WORK/prob_emit.py" "$WORK/phrases_dict.json" "$WORK/pinyin_dict.json" \
    "$WORK/lexicon.bin"
mv "$WORK/lexicon.bin" Sources/CLexicon/lexicon.bin
shasum -a 256 Sources/CLexicon/lexicon.bin
