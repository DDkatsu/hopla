# Hopla v1.0.0-beta.5

[English](README.en.md) | **日本語**

軽くて分かりやすい、Windows向けの無料2Dゲームエンジンです。スクリプトはLuaで書きます。
紹介ページ: https://ddkatsu.github.io/hopla/
シーンにオブジェクトを並べて、インスペクターで調整して、▶ で遊べるエディタ付き。
`hopla.exe` 1個(約2.5MB)だけで動きます。インストールは要りません。

## ダウンロード・バグ報告・応援

- **ダウンロード**: [Releases](../../releases/latest) から `hopla-…-windows.zip` を取ってください
- **バグ報告・要望**: [Issues](../../issues/new/choose) からどうぞ。分かる所だけ書けば大丈夫です
- **応援(寄付)**: Hopla は無料です。気に入ったら [GitHub Sponsors](https://github.com/sponsors/DDkatsu) から応援してもらえると、開発を続けられます(このページ上の「♡ Sponsor」ボタンからも開けます)

Windows で「PC が保護されました」と出たら、「詳細情報」→「実行」を押してください。署名していない exe なので出る表示です。

## すぐ遊べる見本ゲーム

zip の `games` フォルダに、Hopla で作ったゲームが8本入っています(落ち物パズル・一筆ぬりパズル・横スクロールアクション・RPG・見下ろしレース・運転席から見るレース・一人称シューティング・3D フライトシューティング)。起動画面の「見本ゲームを遊ぶ」を押すと一覧が出て、選ぶと「ドキュメント\Hopla」にコピーして開きます(元のゲームはそのまま残ります)。中のスクリプトも読めます。一覧は [games/README.md](games/README.md)。

## はじめかた

1. zipを好きな場所に展開して、`hopla.exe` をダブルクリック
   - 青い画面で「Windows によって PC が保護されました」と出たら、「詳細情報」→「実行」を押します(有料の電子署名を付けていないため、初めての時だけ出ます)。「実行」が出ない時は、zip を右クリック →「プロパティ」→「許可する」にチェック → OK のあと、展開し直してください
2. 「新しいプロジェクトを作る」に名前を入れて、「パソコン」「スマホ 縦向き」「スマホ 横向き」から作るゲームを選んで「作る」(画面の大きさと、画面に矢印ボタンを出すかが決まります。あとから変えられます)
3. サンプルのシーン(プレイヤー・コイン・床・メッセージ)が開きます
4. 上の「▶ ゲームを実行」を押すと遊べます(矢印キーで動いてコインを取る)

プロジェクトは「ドキュメント\Hopla」フォルダに保存されます。

はじめてなら [はじめてのゲームを作ろう(コインキャッチ)](docs/TUTORIAL.md) で、20分くらいで1本作れます(完成品は `sample-code/coin-catch`)。

困ったら右上の「ヘルプ」(F1)を押してください。はじめかた・画面の見方・スクリプトの基本・命令一覧・エラーの直し方・ショートカット・よくある質問がまとまっています。

## Claude と一緒に作る(MCP)

Claude(Claude Code)に「Hopla でブロック崩しを作って」と頼むと、Claude が Hopla のプロジェクトを作って、動かして確かめながら仕上げてくれます。

1. zip を展開したフォルダの **`claude-setup.bat` をダブルクリック**(Claude Code に Hopla をつなぎます。1回だけ)
2. Claude Code を開き直して、作りたいゲームを頼む

できたゲームは「ドキュメント\Hopla」に入るので、エディタで開いて続きを自分で作れます。くわしくは [docs/CLAUDE-MCP.md](docs/CLAUDE-MCP.md)。

## オプション

右上の「オプション」で変えられます(設定は「ドキュメント\Hopla\settings.lua」に保存)。

- 言語: 日本語 / English / 简体中文 / 繁體中文 / 한국어 / Español / Français / Deutsch / Português(最初はWindowsの言語に合わせます)
- 画面の大きさ: 自動(Windowsの表示倍率に合わせる)/ 75〜200%
- 文字の大きさ: 小さめ / ふつう / 大きめ / とても大きい
- スクリプトの文字の大きさ、グリッドの細かさ
- 自動保存、下のヒント表示、実行前のエラーチェック、入力候補の表示 のオン・オフ
- 新しい版のお知らせ: 1日に1回 GitHub の Releases を調べて、新しい版があれば起動画面の「Hopla」の横に出ます(押すとダウンロードのページが開きます)。オフにもできます

### 翻訳を直す・増やす

`hopla.exe` の横に `lang` フォルダを作って、言語ファイル(例: `en.lua`)を入れると、そちらが使われます。
新しい言語のファイルを入れると、オプションの言語一覧に追加されます。元になるファイルはソースの `lang/` にあります。

## エディタの画面

| 場所 | できること |
|---|---|
| 左上「シーン」 | シーン(画面)の切り替え・追加・削除。★ はゲーム開始時に開くシーン |
| 左「オブジェクト」 | 四角・丸・文字を置く。一覧で選ぶ、↑↓で重なり順、複製、削除 |
| 真ん中「シーン画面」 | ドラッグで移動、四隅の□で大きさ変更。ホイールでズーム、右ドラッグで画面移動 |
| スクリプト編集 | インスペクターの「開く」でエディタの中で書ける。色分け・行番号・入力補助ボタン付き |
| 右「インスペクター」 | 名前・位置・大きさ・回転・色・文字・画像・スクリプトを調整。何も選んでいない時はゲーム名や画面サイズ |
| 下「素材」 | 画像をクリックするとシーンに置ける(ドラッグで好きな場所に)。音は試し聴き、スクリプトはオブジェクトにドラッグで付けられる |

- 画像(png / jpg)・音(wav / ogg / mp3)のファイルはエディタのウィンドウにドラッグするだけで取り込めます
- 変更は自動で保存されます。Ctrl+Z で元に戻せます
- 「書き出し」を押すと、配布用のフォルダ(ゲーム名.exe と素材)ができます。そのフォルダごと配れば遊んでもらえます
- 書き出したゲームは、起動すると約 2 秒 Hopla のアイコンと「Made with Hopla」が出てから始まります(クリック・キー・タッチで飛ばせます)

文字の入力欄: ←→ でカーソル移動 / Home・End で先頭・最後へ / クリックした所にカーソル / Ctrl+A 全部選択(そのまま打つと置き換え)/ Ctrl+C・Ctrl+X・Ctrl+V / Delete で右の1文字を消す。数値の欄はクリックすると全部選んだ状態になるので、そのまま数字を打てば置き換わります

ショートカット: Ctrl+Z 元に戻す / Ctrl+Y やり直す / Ctrl+S 保存 / Ctrl+D 複製 / Delete 削除 / 矢印キー 1マス移動 / F5 実行 / Alt を押しながらドラッグでマス目に吸着しない

## スクリプトの書き方

インスペクターの「＋ 新しく作る」でオブジェクト用のスクリプトができます。
スクリプトの中では `self` がそのオブジェクトです。

```lua
local speed = 300

function start()        -- シーンが始まった時に1回
  self.text = "スタート!"
end

function update(dt)     -- 毎フレーム (dt は前のフレームからの秒数)
  if key("right") then self.x = self.x + speed * dt end

  local coin = find("コイン")            -- 名前でオブジェクトを探す
  if coin and hit(self, coin) then      -- 重なっていたら
    remove(coin)                        -- 消す
    sound("sounds/coin.wav")
  end
end
```

タッチ画面で遊ぶときは、画面に十字キーと A・B ボタンが出ます(`key("left")` などや `key("space")`(A)、`key("enter")`(B)がそのまま使えます)。

`self` で変えられるもの: `x` `y` `w` `h` `rotation` `color` `visible` `text` `size` `image` `flip`

### シーンとオブジェクトの命令
| 命令 | 説明 |
|---|---|
| `find("名前")` | 名前でオブジェクトを1つ探す |
| `find_all("名前")` | 同じ名前のオブジェクトを全部集める |
| `spawn("名前", x, y)` | オブジェクトを複製して出す(弾や敵を増やす時に) |
| `remove(obj)` | オブジェクトを消す |
| `hit(a, b)` | オブジェクトどうしが重なっていれば true |
| `mouse_over(obj)` | マウスがオブジェクトの上にあれば true |
| `change_scene("名前")` | 別のシーンに切り替える |
| `current_scene()` | 今のシーンの名前 |

## コードだけで作る(上級者向け)

エディタを使わずに `main.lua` だけで作ることもできます。
`main.lua` の入ったフォルダを `hopla.exe` にドラッグ&ドロップすると実行されます。
同梱の `sample-code` フォルダ(「ほしあつめ」)が例です。

`main.lua` の形:

```lua
config = { width = 800, height = 600, title = "はじめてのゲーム", background = "black" }

function start() x = 100 end
function update(dt) if key("right") then x = x + 200 * dt end end
function draw()
  circle(x, 300, 20, "yellow")
  text("こんにちは!", 20, 20, 32, "white")
end
```

## 使える命令

### 描く
| 命令 | 説明 |
|---|---|
| `rect(x, y, 幅, 高さ, 色, 回転)` | 四角(塗りつぶし) |
| `rect_line(x, y, 幅, 高さ, 色, 太さ)` | 四角(線) |
| `circle(x, y, 半径, 色)` | 円(塗りつぶし) |
| `circle_line(x, y, 半径, 色, 太さ)` | 円(線) |
| `ellipse(x, y, 横の半径, 縦の半径, 色)` / `ellipse_line(...)` | 楕円(塗りつぶし / 線)。x, y は中心 |
| `line(x1, y1, x2, y2, 色, 太さ)` | 線 |
| `text(文字, x, y, 大きさ, 色)` | 文字(日本語OK) |
| `text_width(文字, 大きさ)` | 文字の横幅を返す(中央寄せに便利) |
| `image(ファイル名, x, y, 拡大率, 回転角度, 色)` | 画像(png / jpg)。拡大率をマイナスにすると左右反転 |
| `triangle(x1, y1, x2, y2, x3, y3, 色)` / `triangle_line(..., 色, 太さ)` | 三角形(塗りつぶし / 線) |
| `polygon({x1, y1, x2, y2, ...}, 色)` / `polygon_line(点の表, 色, 太さ)` | 多角形。台形やへこんだ形もぬれる |
| `image_part(ファイル名, 元x, 元y, 元幅, 元高さ, x, y, 幅, 高さ, 色)` | 絵の一部を好きな四角に引きのばして描く |
| `image_frame(ファイル名, コマ番号, コマの幅, コマの高さ, x, y, 拡大率, 回転角度, 色)` | 1枚の絵をコマに区切って、その1コマだけを描く(コマ番号は1から、左上から横に数える) |
| `image_size(ファイル名)` | 画像の幅と高さを返す |
| `clear(色)` | 画面を塗りつぶす |

色は `"red"` のような名前、`"赤"` のような日本語、`"#ff8800"`、`{255, 128, 0}` のどれでも書けます。
名前で使える色: white black red green blue yellow orange purple pink gray darkgray lightgray skyblue brown transparent / 白 黒 赤 緑 青 黄 橙 紫 桃 灰 水色 茶

### 入力
| 命令 | 説明 |
|---|---|
| `key("left")` | キーを押している間 true |
| `key_pressed("space")` | 押した瞬間だけ true |
| `key_released("space")` | 離した瞬間だけ true |
| `mouse_x()` `mouse_y()` | マウスの位置 |
| `mouse("left")` / `mouse_pressed("left")` | マウスボタン(left / right / middle) |

キー名: `left right up down space enter escape shift ctrl alt tab backspace delete`、`a`〜`z`、`0`〜`9`、`f1`〜`f12`(F5は再読み込み用)

### 音
| 命令 | 説明 |
|---|---|
| `sound(ファイル名, 音量)` | 効果音を鳴らす(wav / ogg / mp3、音量は0〜1) |
| `music(ファイル名, 音量)` | BGMをループ再生 |
| `stop_music()` | BGMを止める |

### 便利なもの
| 命令 | 説明 |
|---|---|
| `hit(ax, ay, aw, ah, bx, by, bw, bh)` | 四角どうしが重なっていれば true(`hit(a, b)` でオブジェクトどうしも可) |
| `hit_circle(x1, y1, r1, x2, y2, r2)` | 円どうしが重なっていれば true |
| `random(1, 6)` | 1〜6の整数。`random()` なら0〜1の小数 |
| `width()` `height()` | 画面の大きさ |
| `time()` | 起動してからの秒数 |
| `fps()` | 今のFPS |
| `print(...)` | 画面の左下に数秒表示(デバッグ用) |
| `touch_count()` | 画面に触れている指の数 |
| `touch_x(n)` `touch_y(n)` | n 本目の指の位置(ゲーム画面の座標) |
| `quit()` | ゲームを終了 |

ファイルを分けたいときは `require("enemy")` で同じフォルダの `enemy.lua` を読み込めます。

## なめらかな動き・画面の演出・カードゲーム

カードゲームやパズルのような「触って気持ちいい」ゲームを作るための命令があります。くわしくはエディタのヘルプ(「動きと演出」「カードゲームを作る」)を見てください。

- なめらかに動かす: `tween(self, { x = 500, scale = 1.2 }, 0.3, "back")`(動き方は linear / in / out / inout / back / elastic / bounce)、`after` `every` `bounce`
- 画面全体のエフェクト: `screen_effect("crt")`(crt / pixel / vignette / bloom / wave / rgb / gray / sepia / invert / blur / dither / green4 / onebit / vhs / grain / glitch / hurt / night / ink)。`shaders/名前.fs` で自作のシェーダーも使えます
- 動く背景: `background_effect("swirl", 色1, 色2, 速さ)`(swirl / waves / dots / stripes / gradient / stars / fog / grid / checker)
- 手ごたえ: `shake` `flash` `fade_out` `fade_in` `float_text`(浮かぶ文字)
- 見た目の値: `self.scale` `self.alpha` `self.z`(重なり順)`self.shadow` `self.border` `self.outline`
- マウス: スクリプトに `on_click` `on_mouse_enter` `on_mouse_exit` `on_drag_start` `on_drop(other)` を書くと呼ばれます。インスペクターの「マウスでドラッグできる」でドラッグ可能に
- カード: `arrange_hand`(扇形の手札)`arrange_row` `arrange_grid` `shuffle` `pick` `remove_from` `contains` `object_at` `send`

`sample-code/card-demo` はこれらを使った小さなカードのサンプルです。エディタの画面にフォルダごとドラッグすると開けます。

`sample-code/group-demo` は、名前のちがう物(コウモリとキノコなど)にインスペクターで同じグループを付けて、`find_group("enemy")` でまとめて当たりを調べる見本です。

### ジャンル別の演出

アクション・シューティング・ホラー・RPG・レトロなど、いろいろなジャンルでよく使われる演出です。くわしくはヘルプの「ジャンル別の演出」へ。

- パーティクル: `particles(x, y, "explosion")`(explosion / sparks / smoke / dust / confetti / hit / magic / fire / bubbles / hearts)、出し続けるなら `emitter(self, "fire", 30)`
- 当たった手ごたえ: `impact(x, y)`(揺れ+ヒットストップ+火花)、`hit_stop` `hit_flash` `blink` `dissolve`(溶けて消える)`shockwave`(衝撃波)
- 光と闇: `darkness(0.9)` で画面を暗くして、`self.light = 200`(インスペクターの「光の半径」でも可)や `light(x, y, 150)` の所だけ明るく。スコアやボタンは「UI として表示」に印を付けると暗くなりません
- 天気: `weather("rain")`(rain / snow / petals / leaves)
- 残像: `self.trail = true`

`sample-code/fx-demo` で 1〜5 のキーを押すと、ジャンルごとの組み合わせを見られます。

## アクション・RPGの骨組み(タイルマップ・アニメ・カメラ・セーブ)

サンプル `sample-code/platformer`(ソースでは `sample/platformer`)で全部使っています。くわしくはヘルプの「アクション・RPGの骨組み」へ。

```lua
-- タイルマップ: 文字1つが1マス。テキストファイルにも書ける
local map = tilemap{ tile = 48, file = "maps/stage1.txt",
  tiles = { ["#"] = "images/ground.png", ["="] = "#C86E46" }, solid = "#=" }
for _, p in ipairs(map:replace("o", ".")) do spawn("Coin", p.x, p.y) end

-- ぶつかりながら動かす (壁で止まる。床の上なら self.on_ground が true)
vy = vy + 2000 * dt
local hx, hy = move(self, vx * dt, vy * dt)
if hy then vy = 0 end

-- コマ送りアニメ (画像の一覧か、1枚を frame_w × frame_h で区切ったコマ番号)
self.frame_w, self.frame_h = 16, 16
animate(self, { 1, 2, 3, 4 }, 10)

-- カメラ (ui = true の物と draw_ui で描いた物は画面に固定)
camera_follow(self, 0.85)
camera_limit(map)

-- セーブ (ドキュメント/Hopla/saves/ゲーム名.lua に残る)
local best = load_save("best", 0)
if score > best then save("best", score) end
```

## 2D 物理(落ちる・ぶつかる・はねる)

オブジェクトに `body` を書くだけで、重力で落ちて、ぶつかって、はねたり転がったりします(中身は Box2D)。インスペクターの「物理」でも選べます。サンプルは `sample-code/physics`。くわしくはヘルプの「2D 物理」へ。

```lua
-- シーンに書く: dynamic = 動く物 / static = 動かない床や壁 / kinematic = スクリプトで動かす床
{ name = "Ball", type = "circle", x = 300, y = 0, w = 40, h = 40, body = "dynamic", bounce = 0.7 }
-- ほかの性質: friction density shape fixed_rotation gravity_scale bullet sensor damping

push(self, 0, -600)                 -- ぽんと押す (ジャンプ)
force(self, 1500, 0)                -- 押し続ける (毎フレーム)
set_velocity(self, 300, nil)        -- 速さを決める / get_velocity(self)
explode(x, y, 200, 12)              -- 吹き飛ばす
hinge(self, nil, cx, cy, 90, 5000)  -- くぎ付けしてモーターで回す
rope(self, { x = 640, y = 40 })     -- ぶら下げる (ばねは rope(a, b, nil, 4))
local o, hx, hy = physics_ray(x1, y1, x2, y2)
physics_gravity(0, 0)               -- 無重力

function on_hit(other, info)        -- ぶつかり始めに呼ばれる (info.speed は速さ)
  if other.name == "Enemy" then hp = hp - 1 end
end
```

タイルマップの solid のマスは、自動で動かない壁になります。

## 3D・一人称視点(レース・FPS・フライト)

`begin_3d{...}` と `end_3d()` ではさんだ所が 3D の世界になります。y が上、1 が約1メートルです。サンプルは `sample-code/race3d`(一人称のレース)、`sample-code/fps3d`(FPS)、`sample-code/flight3d`(操縦席から見るフライトシューティング)。くわしくはヘルプの「3D・一人称視点」へ。

```lua
function draw()
  begin_3d{ x = px, y = 1.6, z = pz, yaw = yaw, pitch = pitch, roll = 0, fov = 70,
            sky = { "#4A90D9", "#D8ECF7", "#6E9E54" },   -- 空 (上, 地平線, 地面)
            fog = { "#D8ECF7", 40, 300 } }               -- 霧 (色, 始まり, 終わり)
  plane(0, 0, 0, 200, 200, "#6EAA4E", "#66A048", 10)     -- 地面 (チェック模様)
  cube(0, 1, -10, 2, 2, 2, "#0092B8", 45)                -- 箱 (x, y, z は真ん中、最後は向き)
  sphere(4, 1, -12, 1, "red")
  cylinder(-4, 2, -12, 1.5, 4, "#2E7D32", 0)             -- 上の半径 0 で円すい
  triangle_3d(-5, 0, -20, 5, 0, -20, 0, 6, -24, "#8D6E63")
  billboard("images/enemy.png", 2, 1, -6, 1.8)           -- いつもこちらを向く絵
  model("models/car.obj", 0, 0, -15, 1, 90)              -- .obj / .glb / .gltf
  end_3d()
end

-- 進む・見回す
local dx, dy, dz = forward_3d(yaw, pitch)
local rx, rz = right_3d(yaw)
local eyaw, epitch = angle_3d(ex, ey, ez, px, 1.6, pz)   -- 敵をプレイヤーに向ける角度
local dist = distance_3d(ex, ey, ez, px, 1.6, pz)
if mouse_pressed("left") then mouse_lock(true) end
local mx, my = mouse_move()

-- 当たり判定 (ray_hit_ は当たった距離か nil)
local d = ray_hit_sphere(px, 1.6, pz, dx, dy, dz, ex, ey, ez, 1)
local w = ray_hit_cube(px, 1.6, pz, dx, dy, dz, wx, wy, wz, 4, 3, 4)
if hit_sphere(bx, by, bz, 0.5, ex, ey, ez, 2) then boom() end
local sx, sy = to_screen_3d(ex, ey, ez)   -- draw_ui で 3D の場所に印を出す
```

## オンライン対戦(同じ部屋の人とつながる)

同じ「部屋」に入った人どうしで、データを送りあえます。Windows・スマホ・ブラウザのどれからでも、同じ部屋に入れます。サンプル `online` で全部使っています。

```lua
function start()
  net_join("lobby")                 -- lobby という部屋に入る
end

function update(dt)
  net_send({ x = self.x, y = self.y })   -- みんなに送る (1秒に10〜20回で十分)
end

function on_net_message(from, data)     -- だれかから届いた
  others[from].x, others[from].y = data.x, data.y
end
```

- 人の出入りは `on_net_connect(id)` `on_net_join(id)` `on_net_leave(id)` `on_net_error(why)`
- `net_id()`(自分の番号)`net_players()`(部屋にいる人)`net_is_host()`(番号が一番小さい人。敵を動かす係に)`net_status()` `net_leave()`
- ゲームどうしは「中継サーバー」を通してつながります。試すだけなら `node server/relay.js` を動かすだけ。ネットに置く方法(Cloudflare の無料枠)は [server/README.md](server/README.md) にあります
- サーバーの場所は `project.lua` に `online_server = "wss://〜"` と書きます
- 中継サーバーはデータを配るだけで、ずるを防ぐ仕組みはありません

## スマホ・ブラウザで遊んでもらう(Web 書き出し)

エディタの「書き出し」→「スマホ・ブラウザ用」で、export フォルダに `名前-web` フォルダと `名前-web.zip` ができます。

- `index.html` をダブルクリックすると、パソコンのブラウザでそのまま試せます
- zip を [itch.io](https://itch.io/) などに HTML のゲームとして上げると、そのページをスマホで開いて遊べます
- スマホのタップは左クリックとして届きます。`touch_pad` が `auto` か `on` なら、画面ボタン(◀ ▶ ▲ ▼ A B)も出ます
- セーブはブラウザの中に残ります(同じブラウザ・同じアドレスの時だけ)
- 中身は `web/hopla.js`(エンジンを WebAssembly にした物)と、日本語フォント BIZ UDPGothic(`web/font-data.js`)です。全部で約 8.5MB

エンジンを変えた時は、Emscripten を入れて `tools/build_web.sh` で `web/hopla.js` を作り直します。

## Android のスマホで遊んでもらう(apk 書き出し・試験中)

エディタの「書き出し」→「Android 用 (apk)」で、export フォルダに `名前.apk` ができます。Android の開発ツール(Android Studio や SDK)は要りません。

- apk をスマホに送って(USB・Google ドライブ・メールなど)、スマホで開くとインストールできます。「提供元不明のアプリ」の許可を聞かれたら、開いたアプリに許可します
- 横長のゲームは横向き、縦長のゲームは縦向きで動きます。タップは左クリックとして届き、`touch_pad` が `auto` か `on` なら画面ボタンも出ます
- アイコンは右の「プロジェクト設定」の「アイコン」で images の画像を選びます (project.lua の `icon = "images/my_icon.png"`)。Android のホーム画面・ブラウザのタブ・パソコン版の窓に出ます。選ばない時は `images/icon.png`、それも無ければ Hopla のアイコンです
- 署名のかぎは `ドキュメント/Hopla/android-key.bin` に作られます。同じかぎで書き出した apk なら、前の版の上から入れられます。同じ物を `android-key.bin.backup` にも置き、片方がこわれても もう片方から戻します。パソコンを替える時は この2つも持っていってください
- アプリの ID はゲームの題名から作ります(例 `com.hopla.game.mygame`)。題名を変えると別のアプリになります
- 動くのは Android 7.0 以上(arm64 と x86_64)。オンライン対戦は今のところ `ws://` のサーバーだけです(`wss://` はこれから)
- 画面を出さずに書き出すこともできます: `hopla --export-apk <プロジェクトのフォルダ>`

エンジンを変えた時は、Android NDK と SDK を入れて `tools/build_android.sh` で `android/hopla-template.apk` を作り直します。

## エラーが出たら

ゲームは落ちずに、エラー画面に「どのファイルの何行目で」「何が起きたか」「どう直すか」が出ます。
名前の打ち間違いなら「もしかして speed のことですか?」のように候補も出します。
エディタ側にも同じ内容のカードが出て、「スクリプトを開いて直す」を押すとその行が赤く表示されます。
スクリプトを直して保存すれば、ゲームを開いたまま自動でやり直せます。

ほかにも、エラーで困らないための仕組みがあります。

- 実行する前に、全部のスクリプトの書き間違いをチェック(オプションで切れます)
- スクリプトエディタで、書き間違いは赤い波線、知らない命令や全角文字は黄色・ピンクで知らせます
- 命令を打つと候補と使い方が出ます(Tab / Enter で入力)。命令の上で F1 を押すと説明が開きます

## 文字(フォント)について

Windowsに入っているフォントを言語に合わせて自動で使います(日本語はメイリオ・游ゴシックなど、中国語は Microsoft YaHei / JhengHei、韓国語は Malgun Gothic、英語などは Segoe UI)。
1つのフォントに無い文字は、ほかのフォントから自動で補います。
好きなフォントを使いたいときは、フォントファイル(ttf / otf)をエディタにドラッグしてください(プロジェクトに `font.ttf` として入ります)。
ゲームを配るときはフォントのライセンスを確認してください。

## 動作環境

- Windows 10 / 11(64bit)。OpenGL 3.3 に対応したグラフィックス(ここ10年くらいのPCならほぼ対応)
- 書き出したスマホ・ブラウザ用のゲーム: WebGL が使える今のブラウザ(iPhone / Android の Safari・Chrome、パソコンの Chrome・Edge・Firefox など)
- 画面の大きさは Windows の表示倍率(125%・150% など)に合わせてくっきり表示します

## ライセンス

MIT ライセンス。作ったゲームは自由に配布・販売できます。
中身は raylib(zlib ライセンス)と Lua(MIT ライセンス)と Box2D(MIT ライセンス)を使っています。
