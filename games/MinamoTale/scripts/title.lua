-- タイトル画面: はじめから / つづきから
local C = require("scripts.common")
local D = require("scripts.data")
local t = 0

function start()
  C.msg, C.menus = nil, {}
  music("sounds/town.ogg", 0.3)
  background_effect("gradient", "#5FB4E8", "#E8F6FF", 0.2)
  weather("petals", 0.3)
  local items = { "はじめから", { label = "つづきから", enabled = has_save("rpg") } }
  C.menu{ items = items, x = width() / 2 - 150, y = 440, w = 300, cancel = false, idx = has_save("rpg") and 2 or 1,
    choose = function(i)
      C.close_all()
      if i == 1 then _G.rpg = D.new_game() else _G.rpg = C.copy(load_save("rpg")) end
      fade_out(0.5, "black", function() change_scene("world") end)
    end }
end

function update(dt)
  t = t + dt
  C.update(dt)
end

local function hills(base, amp, seed, col)
  local pts = { 0, height() }
  for x = 0, width(), 32 do
    pts[#pts + 1] = x
    pts[#pts + 1] = base - amp * (0.55 + 0.3 * math.sin(x * 0.006 + seed) + 0.15 * math.sin(x * 0.017 + seed * 2))
  end
  pts[#pts + 1] = width(); pts[#pts + 1] = height()
  polygon(pts, col)
end

local function cloud(x, y, s)
  set_alpha(0.92)
  circle(x, y, 26 * s, "white"); circle(x + 30 * s, y - 12 * s, 32 * s, "white"); circle(x + 64 * s, y, 24 * s, "white")
  rect(x, y, 64 * s, 24 * s, "white")
  set_alpha(1)
end

-- 赤い屋根の家 (丘の上の村)
local function house(x, y, s)
  rect(x, y - 22 * s, 44 * s, 22 * s, "#E8D6B0")
  triangle(x - 6 * s, y - 20 * s, x + 50 * s, y - 20 * s, x + 22 * s, y - 44 * s, "#C8463C")
  rect(x + 17 * s, y - 13 * s, 10 * s, 13 * s, "#6A4428")
end

local function scenery()
  local W = width()
  cloud((140 + t * 6) % (W + 300) - 150, 70, 1.2)
  cloud((760 + t * 4) % (W + 300) - 150, 110, 0.9)
  cloud((1080 + t * 9) % (W + 300) - 150, 40, 0.7)
  hills(360, 140, 1.1, "#A8CDE6")
  hills(400, 90, 3.7, "#7DB98E")
  house(930, 352, 1); house(1010, 362, 0.8); house(250, 366, 0.85)
  -- 手前の草地
  rect(0, 404, W, height() - 404, "#6FB85A"); rect(0, 404, W, 5, "#8ACF6E")
  for i, y in ipairs({ 440, 500, 580, 670 }) do set_alpha(0.15); rect(0, y, W, 2 + i, "#3E7A3A") end
  set_alpha(1)
  -- かれかけの泉 (左下) と 光る水面
  ellipse(220, 560, 150, 46, "#8C7A5C"); ellipse(220, 556, 128, 36, "#4A90D8")
  for k = 0, 2 do
    local a = 0.5 + 0.5 * math.sin(t * 2 + k * 2)
    set_alpha(a); rect(170 + k * 40, 548 + k % 2 * 10, 16, 3, "#D8F0FF")
  end
  set_alpha(1)
  -- ねじれた大樹のかげ (右奥)
  rect(1120, 300, 26, 110, "#4A3A2E"); circle(1133, 290, 62, "#3E6E48"); circle(1095, 312, 40, "#3E6E48"); circle(1172, 316, 44, "#3E6E48")
  -- 草の株
  for i = 0, 18 do
    local x = (i * 151 + 40) % W; local y = 430 + (i * 89 % 270)
    if not (x > 460 and x < 820 and y < 580) then
      triangle(x - 6, y, x - 2, y - 14, x + 1, y, "#3E8A3E"); triangle(x, y, x + 3, y - 18, x + 6, y, "#4E9C48")
    end
  end
end

function draw()
  scenery()
  local cx = width() / 2
  local s = "ミナモ村ものがたり"
  text(s, cx - text_width(s, 88) / 2, 150 + math.sin(t * 1.5) * 4, 88, "white", "#2A4A80")
  s = "かれゆく泉と ねじれた大樹"
  text(s, cx - text_width(s, 30) / 2, 266, 30, "white", "#2A4A80")
  set_alpha(0.25); ellipse(cx, 404, 34, 8, "black"); set_alpha(1)
  image("images/hero_front.png", cx - 40, 326, 5)
  s = "矢印で えらんで スペース / Enter"
  text(s, cx - text_width(s, 22) / 2, 650, 22, "white", "#2A5A30")
  C.draw()
end
