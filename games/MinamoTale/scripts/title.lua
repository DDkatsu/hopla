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

function draw()
  local cx = width() / 2
  local s = "ミナモ村ものがたり"
  text(s, cx - text_width(s, 88) / 2, 150 + math.sin(t * 1.5) * 4, 88, "white", "#2A4A80")
  s = "かれゆく泉と ねじれた大樹"
  text(s, cx - text_width(s, 30) / 2, 270, 30, "#2A4A80")
  image("images/hero_front.png", cx - 32, 340, 4)
  s = "矢印で えらんで スペース / Enter"
  text(s, cx - text_width(s, 22) / 2, 640, 22, "#2A4A80")
  C.draw()
end
