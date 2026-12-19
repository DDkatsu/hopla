-- 横スクロールのサンプル: タイルマップ・コマ送りアニメ・カメラ・セーブ を全部使っています
local SPEED, JUMP, GRAVITY = 300, 820, 2200
local vx, vy = 0, 0
local map
local got, total = 0, 0
local play_time = 0
local cleared = false
local best

local WALK = { 1, 2, 3, 4 }   -- hero.png の 1〜4 コマ目
local STAND = { 1 }

function start()
  -- タイルマップ: maps/stage1.txt の文字1つが1マス
  map = tilemap{
    file = "maps/stage1.txt",
    tile = 48,
    tiles = {
      ["#"] = { image = "images/tiles.png", frame = 1, frame_w = 16, frame_h = 16 },   -- 地面
      ["%"] = { image = "images/tiles.png", frame = 3, frame_w = 16, frame_h = 16 },   -- 土
      ["="] = { image = "images/tiles.png", frame = 2, frame_w = 16, frame_h = 16 },   -- レンガ
    },
    solid = "#%=",   -- ぶつかる文字
  }
  -- P の所から始めて、o の所にコインを置く (文字は空白に置きかえる)
  local p = map:replace("P", ".")[1]
  if p then self.x, self.y = p.x, p.y end
  for _, c in ipairs(map:replace("o", ".")) do
    spawn("Coin", c.x + 12, c.y + 12)
    total = total + 1
  end

  -- コマ送りアニメ: 1コマ 16×16 の画像を区切って使う
  self.frame_w, self.frame_h = 16, 16
  animate(self, STAND, 1)

  -- カメラ: プレイヤーを追いかけて、マップの外は映さない
  camera_follow(self, 0.85)
  camera_limit(map)

  -- セーブ: 一番速いクリア時間を読む (まだ無ければ nil)
  best = load_save("best_time")
end

function update(dt)
  if not cleared then play_time = play_time + dt end

  -- 左右
  vx = 0
  if key("left") then vx = -SPEED; self.flip = true end
  if key("right") then vx = SPEED; self.flip = false end

  -- 重力とジャンプ
  vy = vy + GRAVITY * dt
  if self.on_ground and key_pressed("space") then vy = -JUMP end

  -- 壁や床でぶつかりながら動く
  local hit_x, hit_y = move(self, vx * dt, vy * dt)
  if hit_y then vy = 0 end

  -- 歩いている時だけ足を動かす
  if vx ~= 0 and self.on_ground then animate(self, WALK, 10) else animate(self, STAND, 1) end

  -- コインを取る
  for _, c in ipairs(find_all("Coin")) do
    if c.visible and hit(self, c) then
      remove(c)
      got = got + 1
      particles(c.x + 12, c.y + 12, "sparks")
      if got == total then game_clear() end
    end
  end

  -- 下に落ちたらやり直し
  if self.y > map.height + 200 then change_scene("main") end

  -- R でセーブを消す
  if key_pressed("r") then delete_save(); best = nil; float_text("セーブを消しました", self.x, self.y - 20, "red") end

  local s = string.format("コイン %d / %d   %.1f 秒", got, total, play_time)
  if best then s = s .. string.format("   ベスト %.1f 秒", best) end
  find("Score").text = s
end

function game_clear()
  cleared = true
  float_text("クリア!", self.x + 24, self.y - 30, "#0092B8", 48)
  if not best or play_time < best then
    best = play_time
    save("best_time", best)   -- ゲームを閉じても残る
    float_text("ベスト更新!", self.x + 24, self.y - 80, "#E04060", 36)
  end
  after(2.5, function() change_scene("main") end)
end
