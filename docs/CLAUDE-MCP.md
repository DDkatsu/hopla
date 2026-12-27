# Claude で Hopla のゲームを作る(MCP)

Hopla には、Claude(Claude Code など)が Hopla を直接さわれる仕組み「MCP サーバー」が入っています。
つなぐと、Claude に「Hopla でブロック崩しを作って」と頼むだけで、Claude が次のことを自分でやります。

- プロジェクトを作る・シーンとスクリプトを書く・直す
- ゲームを裏で動かして確かめる(エラーの場所と直し方、オブジェクトの位置、画面写真)
- キー入力やクリックを送って、操作がちゃんと効くか試す
- ドット絵の画像と効果音を作る
- できたゲームや Hopla のエディタを、あなたの画面に開く

## つなぎかた(1回だけ)

1. [Claude Code](https://code.claude.com/docs/ja/quickstart) を入れておきます
2. Hopla の zip を展開したフォルダにある **`claude-setup.bat` をダブルクリック**
3. 「つなぎました」と出たら、Claude Code を開き直します

うまくいかなかった時は、登録用のコマンドが自動でコピーされます。
Claude Code に貼り付けて「このコマンドを実行して」と頼めば、Claude がつないでくれます。

> hopla.exe を別のフォルダに動かしたら、もう一度 `claude-setup.bat` をダブルクリックしてください。

### 手でつなぐ場合

ターミナル(PowerShell など)で次を実行します。パスは自分の hopla.exe の場所に変えてください。

```
claude mcp add --scope user hopla -- "C:\Users\あなた\Desktop\hopla\hopla.exe" --mcp
```

つながったかどうかは、Claude Code で `/mcp` と打つと確かめられます(「hopla」が connected になっていれば OK)。

### Claude Desktop(チャットのアプリ)の場合

設定 → 開発者 → 「構成を編集」で開く `claude_desktop_config.json` に、次を書き足します。

```json
{
  "mcpServers": {
    "hopla": { "command": "C:\\Users\\あなた\\Desktop\\hopla\\hopla.exe", "args": ["--mcp"] }
  }
}
```

## 頼みかたの例

- 「Hopla でテトリスみたいな落ちものパズルを作って。できたら遊べるように開いて」
- 「Hopla のプロジェクト『ほしあつめ』に、敵を追加して」
- 「いま出ているエラーを直して」
- 「主人公のドット絵を 16×16 で描いて、プレイヤーに使って」

ゲームはいつもの「ドキュメント\Hopla」に保存されるので、あとから Hopla のエディタで開いて自分で続きを作れます。

## Claude が使える道具(ツール)

| 名前 | すること |
|---|---|
| hopla_guide | Hopla の書き方と命令の一覧を読む |
| list_projects / create_project | プロジェクトの一覧・新しく作る |
| list_files / read_file | ファイルの一覧・中身を読む(画像は見られる) |
| write_file / edit_file / delete_file | ファイルを書く・一部を書きかえる・消す(書いたら自動で文法チェック。人が書いたファイルを Claude が初めて書きかえる時と、消す時は、元の中身を ドキュメント/Hopla/rescue に残す) |
| check_project | 全部の .lua の文法と、画像・音・スクリプトのファイルがあるかを確かめる |
| run_game | 窓を出さずに数秒動かして、print の出力・エラーの説明・オブジェクトの様子・画面写真を返す。キーやクリックも送れる |
| play_game / open_editor | あなたの画面にゲーム / エディタを開く |
| make_pixel_art | 文字で描いたドット絵を PNG にする |
| make_sound | 効果音(coin・jump・hit・explosion など)を .wav で作る |

Claude がさわれるのは、Hopla のプロジェクトフォルダの中のファイルだけです。

## しくみ(作る人向け)

- `hopla.exe --mcp` が MCP サーバーとして動きます(標準入出力の JSON-RPC)。中身は `src/mcp.lua`(ツール)と `src/mcp.c`(OS まわり)
- `hopla.exe --test <フォルダ> <spec.lua>` が、窓を出さずに 1/60 秒刻みでゲームを進めて結果をファイルに書きます。run_game はこれを使います(`src/runtime.c` の「自動テスト」の節)
- `hopla.exe --mcp-setup` が `claude mcp add` を実行します
- 動作確認: `python3 tests/mcp_test.py build/linux/hopla`(Linux では Xvfb の上で)。GitHub Actions の mcp-test が Linux と Windows で動かします
