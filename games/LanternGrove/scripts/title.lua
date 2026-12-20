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

function draw()
  local cx = width() / 2
  local s = "ランタンの森"
  text(s, cx - text_width(s, 96) / 2, 150, 96, "#FFE08A", "#3A2A10")
  s = "灯りをともして、森の門をめざそう"
  text(s, cx - text_width(s, 28) / 2, 270, 28, "#C8D4F0")
  image("images/hero_stand.png", cx - 150, 360, 8)
  image("images/lantern_lit.png", cx + 22, 360, 8)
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
end
