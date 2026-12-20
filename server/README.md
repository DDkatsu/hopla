# Hopla オンライン対戦の中継サーバー

ゲームどうしは直接つながらず、この中継サーバーを通してデータをやりとりします。
サーバーは部屋に来た人に番号 (1P, 2P...) を付けて、送られたデータを同じ部屋のほかの人へ配るだけです。
ゲームの中身は知らないので、どのゲームでも同じサーバーが使えます。

中身は2つあって、約束 (送るデータの形) は同じです。

| | どこで動く | 使う時 |
|---|---|---|
| `relay.js` | 自分のパソコン (Node.js) | 作りながら試す。同じ Wi-Fi の中で遊ぶ |
| `cloudflare/` | Cloudflare Workers (無料枠あり) | ネットに公開して、離れた人と遊ぶ |

## 1. 自分のパソコンで試す (relay.js)

[Node.js](https://nodejs.org/) を入れて、このフォルダで次を実行します。ほかに入れる物はありません。

```
node relay.js
```

Windows なら `start-relay.bat` をダブルクリックしても同じです。

`Hopla relay: ws://localhost:8787` と出たら準備完了です。
ゲームの `project.lua` を `online_server = "ws://localhost:8787"` にして (書かなければこれになります)、ゲームを2つ起動すると、つながります。

同じ Wi-Fi のスマホから遊ぶ時は、`localhost` をパソコンの IP アドレス (例: `ws://192.168.1.20:8787`) に変えます。
番号を変えたい時は `PORT=9000 node relay.js` のようにします。

## 2. Cloudflare に置く (ネットに公開)

Cloudflare Workers と Durable Objects で動きます。無料プランで置けます。

1. [Cloudflare](https://dash.cloudflare.com/sign-up) のアカウントを作る (無料)
2. このリポジトリの `server/cloudflare` フォルダで、次を順に実行する

```
npx wrangler login      # ブラウザが開くので、Cloudflare にログインして許可する
npx wrangler deploy     # サーバーを置く
```

3. 最後に `https://hopla-relay.<あなたの名前>.workers.dev` のようなアドレスが出ます。
   ゲームの `project.lua` に、`https://` を `wss://` に変えて書きます。

```lua
online_server = "wss://hopla-relay.<あなたの名前>.workers.dev",
```

ブラウザで `https://hopla-relay.<あなたの名前>.workers.dev` を開いて `Hopla relay OK` と出れば動いています。

### 無料枠の目安

Cloudflare の無料プランでは、Durable Objects は 1日 10万リクエストまで使えます。
ゲームから届く WebSocket のメッセージは 20通で 1リクエストと数えられるので、1日におよそ 200万通です
(配る側の送信は数えられません)。
1人が 1秒に 15回 位置を送ると、ざっと 1日 延べ 35〜40時間ぶん遊べる計算です (これは目安で、実際は遊び方で変わります)。
超えた日はその日の 0時 (UTC、日本時間の朝9時) まで つながらなくなるだけで、勝手にお金がかかることはありません。

くわしくは [Durable Objects の料金](https://developers.cloudflare.com/durable-objects/platform/pricing/) を見てください。

## 送るデータの形 (自分でサーバーを作る人向け)

WebSocket で JSON の文字を1通ずつ送ります。つなぐ時、アドレスの後ろに `?room=ゲームの題名/部屋の名前` が付きます。

| 向き | データ | 意味 |
|---|---|---|
| ゲーム → サーバー | `{"t":"join","game":"題名","room":"部屋"}` | 部屋に入る |
| ゲーム → サーバー | `{"t":"send","d":データ,"to":番号}` | 送る (`to` が無ければ全員) |
| サーバー → ゲーム | `{"t":"welcome","id":番号,"peers":[番号...]}` | 入れた。自分の番号と、もういた人 |
| サーバー → ゲーム | `{"t":"join","id":番号}` / `{"t":"leave","id":番号}` | だれかが来た / 帰った |
| サーバー → ゲーム | `{"t":"msg","from":番号,"d":データ}` | データが届いた |
| サーバー → ゲーム | `{"t":"full"}` | 満員 (1部屋 16人まで) |

1通は 64KB まで。中継サーバーは届いた物をそのまま配るだけで、ずるを防ぐ仕組みはありません。
