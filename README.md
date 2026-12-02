# 「AHC入門」サンプルコード Swift版

## はじめに

『AHC入門 ～見て、考えて、改善するAtCoder Heuristic Contest』の
[公式サンプルコード](https://github.com/thun-c/ahc_book_samples)をSwiftに翻訳したものです。
第2〜6章を収録しています。前提とする処理系はAtCoder Swift 6.2.0です。

## ディレクトリ構成

章ごとに独立したSwiftパッケージです。ファイル名はC++版に対応しています。

```text
.
├── 02_intro
├── 03_koutiku
├── 04_local
├── 05_mc
├── 06_bayes
│   ├── Package.swift
│   ├── Package.resolved
│   └── Sources
│       └── *.swift
├── LICENSE
└── README.md
```

## 使い方

各章の問題文ページからローカルテスタをダウンロードして展開し、章の中に`tools`を配置してください。
ツールの準備や入力生成は、書籍と公式ツールの説明に従ってください。

```text
02_intro
├── Package.swift
├── Package.resolved
├── Sources
│   └── 01_greedy.swift
└── tools
    └── in
        └── 0000.txt
```

章のディレクトリへ移動し、実行するサンプルをビルドします。
第2章の最初のサンプルの場合は、次のコマンドです。

```sh
cd 02_intro/
swift build -c release --product 01_greedy
```

実行ファイルは`.build/release/01_greedy`に作られます。
ほかのサンプルも、`--product`と実行ファイルの名前をソースの拡張子を除いた名前に替えて使えます。

テストケース`0000.txt`を入力し、出力を`tools/out/01_greedy.txt`に保存します。

```sh
mkdir -p tools/out
.build/release/01_greedy < tools/in/0000.txt > tools/out/01_greedy.txt
```

続いて、公式ツールでスコアを評価します。
`vis`には、実行時に使った入力ファイルと、保存した出力ファイルをこの順で渡します。

```sh
cd tools
cargo run --release --bin vis in/0000.txt out/01_greedy.txt
```

依存ライブラリは初回ビルド時に取得されます。

第6章は対話型なので、実行ファイルを公式テスタに渡します。

```sh
cd 06_bayes/
swift build -c release --product 01_dijkstra
cd tools
cargo run --release --bin tester in/0000.txt ../.build/release/01_dijkstra
```

全入力のスコアを集計する場合は、章のディレクトリで`./do_all.sh 01_dijkstra.swift`を実行します。
必要なヘッダーの内容は各Swiftファイルに展開済みなので、`combiner.sh`による統合は不要です。

公式ツールや生成した入出力ファイルは、このリポジトリには含めません。

## ライセンス

移植元はEita Aoki氏によるMIT Licenseのコードです。
各ソースファイルに原本のライセンス表記を残しています。
