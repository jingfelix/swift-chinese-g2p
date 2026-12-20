#!/usr/bin/env -S uv run --script
# /// script
# requires-python = ">=3.10,<3.13"
# dependencies = ["jieba==0.42.1", "pypinyin==0.55.0", "cn2an==0.5.24", "setuptools<81"]
# ///
"""Compare every stage with jieba, pypinyin and cn2an on 186,666 texts.

pypinyin reads a word outside its dictionary character by character. This package
reads the words inside it instead, so the reference here is pypinyin with such words
added to its dictionary. Texts where plain pypinyin differs are only counted.

Run `swift build -c release` first, then `uv run scripts/compare_with_python.py`.
"""

import argparse
import json
import logging
import math
import random
import subprocess
import sys
import warnings
from concurrent.futures import ProcessPoolExecutor
from pathlib import Path

warnings.simplefilter("ignore")  # Expected for numbers that cn2an rejects.
ROOT = Path(__file__).resolve().parent.parent
LATIN = "Hello world PyTorch 2.8 GPU don't naïve café e-mail C++ a_b 50% v1.0.3 Wi-Fi iPhone17 x.y".split()
PUNCTUATION = list("，。！？；：、“”‘’…—,.!?;:'\"()（）《》- \n\t") + ["...", "···", "\r\n", "～", "℃", "%"]
SPECIAL = ["〇", "𠮷", "é", "ß", "Ａ", "１２", "😀", "の", "한", "㐀", "\u3000"]


def suites():
    from jieba import get_module_res
    from pypinyin.constants import PHRASES_DICT, PINYIN_DICT

    with get_module_res("dict.txt") as file:
        words = [line.split(" ")[0] for line in file.read().decode().splitlines()]
    phrases, characters = sorted(PHRASES_DICT), [chr(c) for c in sorted(PINYIN_DICT)]
    han = [c for c in characters if "\u4e00" <= c <= "\u9fa5"]
    common = [w for w in words if len(w) > 1 and all("\u4e00" <= c <= "\u9fa5" for c in w)]

    def chunks(items, size, joiner=""):
        return [joiner.join(items[i : i + size]) for i in range(0, len(items), size)]

    def number(rng):
        n = rng.choice([rng.randrange(10**k) for k in (1, 2, 4, 9, 16, 18)])
        return rng.choice(
            [str(n), f"{n}.{rng.randrange(1000)}", f"-{n}", f"{n}%", f"{rng.randrange(1, 50)}/{rng.randrange(1, 50)}",
             f"{rng.randrange(1900, 2100)}年{rng.randrange(1, 13)}月{rng.randrange(1, 32)}日", f"{rng.randrange(1, 13)}月",
             f"{rng.randrange(20)}-{rng.randrange(20, 90)}{rng.choice(['个', '公斤', '分钟', '岁'])}", f"{n}℃", f"0{n}",
             f"{rng.randrange(24)}:{rng.randrange(60):02}", f"1{n:010}"[:11]]
        )

    def mixed(seed, count):
        rng = random.Random(seed)
        kinds = [
            (45, lambda: rng.choice(common)),
            (15, lambda: "".join(rng.choices(han, k=rng.randrange(1, 5)))),
            (12, lambda: rng.choice(PUNCTUATION)),
            (13, lambda: number(rng)),
            (10, lambda: " ".join(rng.choices(LATIN, k=rng.randrange(1, 4)))),
            (5, lambda: rng.choice(SPECIAL)),
        ]
        weights, makers = zip(*kinds)
        return ["".join(make() for make in rng.choices(makers, weights, k=rng.randrange(1, 18))) for _ in range(count)]

    rng = random.Random(7)
    result = {
        "characters": characters,
        "phrases-a": phrases[::2],
        "phrases-b": phrases[1::2],
        "words-a": chunks(words[::2], 8, "，"),
        "words-b": chunks(words[1::2], 8, "，"),
        "unsegmented": chunks(random.Random(3).sample(common, 60000), 6),
        "numbers": [str(n) for n in range(11000)] + [number(rng) + rng.choice(common) for _ in range(9000)],
    }
    for seed in range(4):
        result[f"mixed-{seed}"] = mixed(seed, 6000)
    return result


def divide(word):
    """The most probable path of jieba without the word itself."""
    import jieba

    frequencies, total = jieba.dt.FREQ, math.log(jieba.dt.total)
    route = {len(word): (0, 0)}
    for start in range(len(word) - 1, -1, -1):
        ends = [e for e in range(start + 1, len(word) + 1) if e - start < len(word) and frequencies.get(word[start:e])]
        route[start] = max(
            (math.log(frequencies.get(word[start:e]) or 1) - total + route[e][0], e) for e in ends or [start + 1])
    start = 0
    while start < len(word):
        yield word[start : route[start][1]]
        start = route[start][1]


def readings(word):
    from pypinyin.constants import PHRASES_DICT, PINYIN_DICT

    if word in PHRASES_DICT:
        return [[reading[0]] for reading in PHRASES_DICT[word]]
    if len(word) > 1:
        return [reading for part in divide(word) for reading in readings(part)]
    return [[PINYIN_DICT[ord(word)].split(",")[0]]]


def lazy_pinyin_by_parts(words, **options):
    """pypinyin.lazy_pinyin with a reading for every word made of known characters."""
    from pypinyin import lazy_pinyin
    from pypinyin.constants import PHRASES_DICT, PINYIN_DICT

    missing = {w for w in words if len(w) > 1 and w not in PHRASES_DICT and all(ord(c) in PINYIN_DICT for c in w)}
    added = {word: readings(word) for word in missing}
    PHRASES_DICT.update(added)
    try:
        return lazy_pinyin(words, **options)
    finally:
        for word in added:
            del PHRASES_DICT[word]


def check(job):
    name, texts, tool = job
    import cn2an
    import jieba
    from pypinyin import Style, lazy_pinyin

    jieba.setLogLevel(logging.ERROR)
    logging.disable(logging.CRITICAL)
    process = subprocess.run(
        [tool, "dump"], input="".join(json.dumps(text) + "\n" for text in texts), capture_output=True, text=True, check=True
    )
    lines = process.stdout.splitlines()
    assert len(lines) == len(texts), f"{len(lines)} results for {len(texts)} texts"
    failures = {"numbers": [], "words": [], "pinyin": []}
    options = dict(style=Style.TONE3, tone_sandhi=True, neutral_tone_with_five=True)
    improved = 0
    for text, line in zip(texts, lines):
        actual = json.loads(line)
        words = list(jieba.cut(text))
        expected = {
            "numbers": cn2an.transform(text, "an2cn"),
            "words": words,
            "pinyin": lazy_pinyin_by_parts(words, **options),
        }
        improved += lazy_pinyin(words, **options) != expected["pinyin"]
        for stage in failures:
            if expected[stage] != actual[stage]:
                failures[stage].append((text, expected[stage], actual[stage]))
    return name, len(texts), improved, failures


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--tool", default=str(ROOT / ".build/release/chinese-g2p"))
    parser.add_argument("--suite", action="append", help="run only this suite")
    parser.add_argument("--jobs", type=int, default=4)
    parser.add_argument("--show", type=int, default=5)
    args = parser.parse_args()
    jobs = [(name, texts, args.tool) for name, texts in suites().items() if not args.suite or name in args.suite]
    failed, total = False, 0
    with ProcessPoolExecutor(args.jobs) as pool:
        for name, count, improved, failures in pool.map(check, jobs):
            total += count
            summary = ", ".join(f"{stage} {count - len(found)}" for stage, found in failures.items())
            print(f"{name}: {count} texts, identical: {summary} (plain pypinyin {count - improved})", flush=True)
            for stage, found in failures.items():
                failed |= bool(found)
                for text, expected, actual in found[: args.show]:
                    print(f"  {stage} {text!r}\n    python {expected!r}\n    swift  {actual!r}")
    print(f"{total} texts in total")
    sys.exit(failed)


if __name__ == "__main__":
    main()
