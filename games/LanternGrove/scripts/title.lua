-- タイトル画面
local best
local t = 0
function start()
  darkness(0)
  background_effect("stars", "#1B2A4A", "#05070F", 0.4)
  best = load_save("best_time")
  weather("leaves", 0.4)
end

function update(dt)
  t = t + dt
  if key_pressed("enter") or key_pressed("space") then
    _G.run = { stage = 1, total_fireflies = 0, time = 0 }
    change_scene("stage")
  end
end

-- 背景の松 (三角を3段重ねる)
local function pine(x, base, h, col)
  for k = 0, 2 do
    local w = h * (0.42 - k * 0.09)
    local y = base - h * (0.18 + k * 0.27)
    triangle(x, y - h * 0.42, x - w, y, x + w, y, col)
  end
  rect(x - h * 0.03, base - h * 0.2, h * 0.06, h * 0.2, col)
end

local function scenery()
  local W, H = width(), height()
  -- 月と光のにじみ
  for k = 1, 14 do set_alpha(0.025); circle(1010, 120, 40 + k * 9, "#E8F0FF") end
  set_alpha(1); circle(1010, 120, 42, "#F4F1DC"); circle(996, 110, 9, "#E2DDC2"); circle(1022, 132, 6, "#E2DDC2")
  -- 遠い森・近い森
  for i = 0, 22 do pine(i * 62 + 10, 520 - (i * 37 % 5) * 6, 170 + (i * 53 % 7) * 14, "#162038") end
  for i = 0, 15 do pine(i * 92 - 30, 520, 220 + (i * 71 % 5) * 22, "#0F172B") end
  -- 地面
  rect(0, 486, W, H - 486, "#0A1020"); rect(0, 486, W, 3, "#24324F")
  -- ランタンのあたたかい光
  for k = 1, 24 do set_alpha(0.018); circle(width() / 2 + 70, 412, 20 + k * 7, "#FFB45A") end
  set_alpha(1)
  -- 漂うほたる
  for i = 1, 16 do
    local fx = (i * 173 + t * (12 + i % 5 * 4)) % (W + 40) - 20
    local fy = 330 + (i * 97 % 160) + math.sin(t * 1.3 + i) * 18
    local a = 0.5 + 0.5 * math.sin(t * 2.5 + i * 1.7)
    set_alpha(0.18 * a); circle(fx, fy, 10, "#D8FF7A")
    set_alpha(0.4 + 0.6 * a); circle(fx, fy, 3, "#F6FF9E")
  end
  set_alpha(1)
end

function draw()
  scenery()
  local cx = width() / 2
  local s = "ランタンの森"
  text(s, cx - text_width(s, 96) / 2, 150, 96, "#FFE08A", "#3A2A10")
  s = "灯りをともして、森の門をめざそう"
  text(s, cx - text_width(s, 28) / 2, 270, 28, "#C8D4F0")
  image("images/hero_stand.png", cx - 150, 358, 8)
  image("images/lantern_lit.png", cx + 22, 358, 8)
  s = "← → 走る   スペース / ↑ / Z ジャンプ   敵は上からふむ"
  text(s, cx - text_width(s, 22) / 2, 520, 22, "#AAB6D6")
  if best then
    s = string.format("ベストタイム %d:%04.1f", math.floor(best / 60), best % 60)
    text(s, cx - text_width(s, 24) / 2, 560, 24, "#FFC0D0")
  end
  if math.floor(t * 2) % 2 == 0 then
    s = "Enter で はじめる"
    text(s, cx - text_width(s, 32) / 2, 620, 32, "white")
  end
  text("ver 1.1", width() - text_width("ver 1.1", 18) - 16, height() - 18 - 12, 18, "#7884A8")   -- このゲームの版 (project.lua の version と同じにする)
end
