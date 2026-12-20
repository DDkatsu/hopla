# はじめてのゲームを作ろう(コインキャッチ)

日本語 | [English](TUTORIAL.en.md)

上から落ちてくるコインを、左右に動いて受け止めるゲームを作ります。30秒で何枚取れるかを競って、いちばん良かった数はセーブされます。

ゲームを最初から最後まで作るのに、だいたい20分くらいです。できあがった物は `sample-code/coin-catch` に入っているので、困ったら見比べてください。

覚えること:
- オブジェクトを `self.x` で動かす
- `find` でほかのオブジェクトを見つける、`hit` で当たったか調べる
- 数をおぼえておいて、文字で出す
- 時間を数えて、おしまいにする。Enter でやり直す
- `save` / `load_save` でベストを残す

---

## 1. プロジェクトを作る

1. `hopla.exe` を開く
2. 「新しいプロジェクトを作る」に `コインキャッチ` と入れて、「パソコン」を選んで「作る」
3. 上の「▶ ゲームを実行」を押してみる

プレイヤー・コイン・床・メッセージの入ったシーンが最初からあって、矢印キーで動けます。ここから少しずつ変えていきます。ゲームの画面は閉じて、エディタに戻ってください。

## 2. プレイヤーを左右だけ動くようにする

1. シーン画面の青いプレイヤーをクリックする
2. 右のインスペクターの「スクリプト」の「開く」を押す
3. 中身を全部消して、次のように書きかえる

```lua
-- プレイヤー: 左右に動いて、落ちてくるコインを受け止める
local speed = 400

function start()
  self.y = 540   -- 床の上に立たせる
end

function update(dt)
  if key("left") then self.x = self.x - speed * dt end
  if key("right") then self.x = self.x + speed * dt end
  self.x = math.max(0, math.min(1280 - self.w, self.x))   -- 画面の外に出ない
end
```

4. Ctrl+S で保存して、「▶ ゲームを実行」

- `start()` はシーンが始まった時に1回だけ動きます
- `update(dt)` は1秒に60回くらい動きます。`dt` は前の回からの秒数です。`speed * dt` にしておくと、パソコンの速さが違っても同じ速さで動きます
- `math.max` と `math.min` で、x が 0 より小さくならず、`1280 - 幅` より大きくならないようにしています

## 3. コインを落とす

コインにもスクリプトを付けます。

1. 黄色いコインをクリックする
2. インスペクターの「スクリプト」の「＋ 新しく作る」を押して、名前に `coin` と入れる
3. 開いたスクリプトを次のように書く

```lua
-- コイン: 上から落ちてきて、下まで行ったら上に戻る
local fall = 250

function update(dt)
  self.y = self.y + fall * dt
  if self.y > 720 then
    self.y = -60
    self.x = math.random(0, 1230)
  end
end
```

4. Ctrl+S で保存して実行

y は下に行くほど大きくなります。画面の下(720)を越えたら、画面の上の外(-60)に戻して、横の場所を `math.random` でばらばらにしています。

## 4. 取ったら数える

プレイヤーのスクリプトに戻って、コインに当たったら数を1つ増やします。

```lua
-- プレイヤー: 左右に動いて、落ちてくるコインを受け止める
local speed = 400
local score

function start()
  score = 0
  self.y = 540
end

function update(dt)
  if key("left") then self.x = self.x - speed * dt end
  if key("right") then self.x = self.x + speed * dt end
  self.x = math.max(0, math.min(1280 - self.w, self.x))

  local coin = find("コイン")
  if coin and hit(self, coin) then
    score = score + 1
    float_text("+1", coin.x, coin.y, "orange")
    coin.y = -60                       -- 消さずに上へ戻す
    coin.x = math.random(0, 1230)
  end

  find("メッセージ").text = "コイン " .. score .. " 枚"
end
```

- `find("コイン")` で、名前が「コイン」のオブジェクトを探します。名前はインスペクターの「名前」と同じにします
- `hit(self, coin)` は、自分とコインが重なっていれば true になります
- `float_text` は、ふわっと浮かんで消える文字を出します
- `..` は文字をつなぎます。`"コイン " .. 3 .. " 枚"` は「コイン 3 枚」になります

## 5. 30秒でおしまいにする

のこり時間を数えて、0 になったらおしまいにします。おしまいの後は Enter で、シーンを最初からやり直します。

```lua
local speed = 400
local score, time_left, over

function start()
  score = 0
  time_left = 30
  over = false
  self.y = 540
end

function update(dt)
  local msg = find("メッセージ")

  if over then   -- おしまいの後は Enter を待つだけ
    if key_pressed("enter") then change_scene("main") end
    return
  end

  if key("left") then self.x = self.x - speed * dt end
  if key("right") then self.x = self.x + speed * dt end
  self.x = math.max(0, math.min(1280 - self.w, self.x))

  local coin = find("コイン")
  if coin and hit(self, coin) then
    score = score + 1
    float_text("+1", coin.x, coin.y, "orange")
    coin.y = -60
    coin.x = math.random(0, 1230)
  end

  time_left = time_left - dt
  if time_left <= 0 then
    over = true
    msg.text = "おしまい! " .. score .. " 枚  Enter でもう一度"
  else
    msg.text = "コイン " .. score .. " 枚   のこり " .. math.ceil(time_left) .. " 秒"
  end
end
```

- `key` は押している間ずっと true、`key_pressed` は押した瞬間だけ true です
- `change_scene("main")` で、今のシーンをもう一度最初から始めます(`start()` も、もう一度動きます)
- `math.ceil` は小数を切り上げます(29.3 → 30)
- `return` は、そこで `update` を終わらせます

## 6. ベストの数をセーブする

ゲームを閉じても、いちばん良かった数が残るようにします。5 のスクリプトに2か所足します。

`start()` の中に1行:

```lua
  best = load_save("best", 0)   -- 保存が無ければ 0
```

(1行目の `local score, time_left, over` は `local score, time_left, over, best` にします)

おしまいにする所を:

```lua
  if time_left <= 0 then
    over = true
    if score > best then best = score; save("best", best) end
    msg.text = "おしまい! " .. score .. " 枚 (ベスト " .. best .. " 枚)  Enter でもう一度"
```

`save("best", best)` は「best という名前で数を残す」、`load_save("best", 0)` は「best を読む。無ければ 0」です。保存の中身は「ドキュメント\Hopla\saves」に入ります。

## 7. 人に遊んでもらう

1. 上の「書き出し」を押す
2. 「パソコン用 (Windows)」を選ぶと、プロジェクトの `export` フォルダに exe と素材ができます。そのフォルダごと渡せば、Hopla を持っていない人でも遊べます
3. 「スマホ・ブラウザ用 (Web)」を選ぶと、ブラウザで遊べる形になります。できた zip を itch.io などに上げると、スマホからも遊べます

## もっと良くするには

- 時間がたつほどコインを速くする(`coin.lua` の `fall` を、`self.y` を戻すたびに少し増やす)
- 爆弾を足して、当たったら -3 にする(コインを「複製」して色と名前を変え、プレイヤーのスクリプトで `find("爆弾")` を調べる)
- 音を鳴らす(wav や ogg をエディタにドラッグして取り込み、`sound("sounds/coin.wav")`)
- `particles(coin.x, coin.y, "sparks")` で、取った時に火花を出す

命令の一覧はエディタの「ヘルプ」(F1)の「命令一覧」にあります。うまく動かない時は、エラーの画面に出る「直し方」を見てください。
