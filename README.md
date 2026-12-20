# swift-chinese-g2p

纯 Swift 的中文文字转读音（G2P）工具，适合放在语音合成之前使用：分词、拼音（含多音字和
变调）、数字转中文读法。词典已经编译进库里，不需要 Python、联网或额外的资源文件。

*Chinese word segmentation, pinyin and number normalization in pure Swift, as used in
front of a text-to-speech model. It follows jieba, pypinyin and cn2an; the dictionaries
are built in.*

## 安装

```swift
.package(url: "https://github.com/jingfelix/swift-chinese-g2p", from: "0.1.0")
```

需要 Swift 5.9，支持 macOS 12 和 iOS 15 以上。三个库可以单独使用：

| 库 | 作用 | 参照 |
|---|---|---|
| `ChineseSegmenter` | 分词 | jieba 0.42.1 的默认模式 |
| `Pinyin` | 拼音，带变调 | pypinyin 0.55.0 |
| `ChineseNumbers` | 数字、日期、百分数等转中文读法 | cn2an 0.5.24 |

## 使用

```swift
import ChineseNumbers
import ChineseSegmenter
import Pinyin

Segmenter().cut("我来到北京清华大学")
// ["我", "来到", "北京", "清华大学"]

let converter = PinyinConverter()
converter.convert("重庆市的银行，GPU")
// ["chong2", "qing4", "shi4", "de5", "yin2", "hang2", "，", "GPU"]
converter.convert(words: ["不对"])  // 已经分好词
// ["bu2", "dui4"]

ChineseNumberNormalizer().normalize("2026年涨了12.5%")
// "二零二六年涨了百分之十二点五"
```

声调写成末尾的数字，5 是轻声，`ü` 写成 `v`。变调只在词内发生。不是中文的内容原样保留。`Pinyin` 不处理
数字，需要时先用 `ChineseNumbers` 转换。

## 和原版的异同

分词和数字转换的结果与 jieba、cn2an 一致。拼音只有一处不同：pypinyin 的词典没有收录的词，
原版逐字取最常见的读音，这里改为拆成更小的词再查，所以“重庆市”读 chóng qìng shì，而不是
zhòng qìng shì。

在 [CPP](https://github.com/kakaobrain/g2pM) 多音字数据集的 89,371 句上，这处改动纠正了 779 处
读音，另有 66 处与标注变得不一致。带声调的准确率：

| | 测试集 | 训练集 |
|---|---:|---:|
| jieba 加 pypinyin 的规则 | 85.78% | 85.57% |
| 本项目 | 86.54% | 86.37% |

没有实现 jieba 的全模式、搜索引擎模式、词性标注和自定义词典，也没有 pypinyin 的其他拼音风格。

## 内存

词典约 6 MB，是二进制文件里的只读数据，用到哪一页系统才读哪一页，内存紧张时可以随时回收，
不会复制到堆上。自带的命令行工具处理一句话时，整个进程的内存峰值约 2.5 MB。

## 开发

```bash
swift test
sh scripts/build_lexicon.sh                # 从 jieba 和 pypinyin 的原始数据重新生成词典
swift build -c release
uv run scripts/compare_with_python.py      # 用 186,666 条文本与 Python 版逐条对照
```

## 许可证

MIT。词典数据和所参照的项目 jieba、pypinyin、cn2an 也都是 MIT，声明见
[THIRD_PARTY_LICENSES.md](THIRD_PARTY_LICENSES.md)。
