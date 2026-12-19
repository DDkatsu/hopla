# Hopla に協力する

ありがとうございます。どんな形でも助かります。

- **バグ報告・要望**: [Issues](../../issues/new/choose) からテンプレートを選んでください。
- **翻訳の直し**: `lang/src/strings.tsv` と `lang/src/docs_<言語>.lua` を直して、`python3 tools/gen_lang.py` で `lang/*.lua` を作り直します。`--check` で訳の抜けを確認できます。
- **コード**: Pull Request を歓迎します。大きな変更は先に Issue で相談してもらえると助かります。

## ビルド

```sh
./scripts/fetch_deps.sh      # raylib と Lua を取ってくる
./build.sh windows           # MinGW で hopla.exe を作る
```

送ってもらった変更は MIT ライセンスで公開されます。
