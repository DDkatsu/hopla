-- タイトル画面: はじめから / つづきから
local C = require("scripts.common")
local D = require("scripts.data")
local t = 0

local function title_menu()
  C.close_all()
  local items = { tr("はじめから"), { label = tr("つづきから"), enabled = has_save("rpg") } }
  C.menu{ items = items, x = width() / 2 - 150, y = 440, w = 300, cancel = false, idx = has_save("rpg") and 2 or 1,
    choose = function(i)
      C.close_all()
      if i == 1 then _G.rpg = D.new_game() else _G.rpg = C.copy(load_save("rpg")) end
      fade_out(0.5, "black", function() change_scene("world") end)
    end }
end

function start()
  C.msg, C.menus = nil, {}
  music("sounds/town.ogg", 0.3)
  background_effect("gradient", "#5FB4E8", "#E8F6FF", 0.2)
  weather("petals", 0.3)
  title_menu()
end

function update(dt)
  t = t + dt
  C.update(dt)
end

-- 背景は 320x180 のドット絵を4倍で (1ドット=4px。地図の人物と同じ細かさ)
local function scenery()
  image("images/title_bg.png", 0, 0, 4)
  -- 泉の水面のきらめき (4px の升目に合わせる)
  for k = 0, 2 do
    local a = 0.5 + 0.5 * math.sin(t * 2 + k * 2.1)
    set_alpha(a); rect(140 + k * 64, 536 + (k % 2) * 16, 16, 4, "#E0F4FF")
  end
  set_alpha(1)
end

function draw()
  scenery()
  local cx = width() / 2
  local s = tr("ミナモ村ものがたり")
  text(s, cx - text_width(s, 88) / 2, 150 + math.sin(t * 1.5) * 4, 88, "white", "#2A4A80")
  s = tr("かれゆく泉と ねじれた大樹")
  text(s, cx - text_width(s, 30) / 2, 266, 30, "white", "#2A4A80")
  image("images/hero_front.png", cx - 32, 340, 4)
  s = tr("矢印で えらんで スペース / Enter")
  text(s, cx - text_width(s, 22) / 2, 650, 22, "white", "#2A5A30")
  text("ver 1.2", width() - text_width("ver 1.2", 18) - 16, height() - 18 - 12, 18, "#FFFFFF")   -- このゲームの版 (project.lua の version と同じにする)
  if language_button(24, 24, 20, "white", "#2A4A80") then title_menu() end   -- 言語の切りかえ (メニューの文字も作り直す)
  C.draw()
end
