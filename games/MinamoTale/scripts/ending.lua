-- おしまい
local t = 0
local lines = {
  "ねじれ大樹が たおれ、地下の水は ふたたび 流れはじめた。",
  "ミナモ村の泉は 青くすみわたり、",
  "村には 子どもたちの わらい声が もどってきた。",
  "",
  "ルカの名は 水をとりもどした勇者として",
  "長く 語りつがれたという。",
  "",
  "おしまい",
  "",
  "あそんでくれて ありがとう!",
}
function start()
  fade_in(1.5, "white")
  music("sounds/town.ogg", 0.35)
  background_effect("gradient", "#2A5A9A", "#9AD8FF", 0.3)
  weather("petals", 0.5)
end
function update(dt)
  t = t + dt
  if t > 4 and (key_pressed("enter") or key_pressed("space")) then
    fade_out(0.8, "black", function() change_scene("title") end)
  end
end
function draw()
  for i, s in ipairs(lines) do
    local a = math.max(0, math.min(1, t * 1.2 - i * 0.5))
    if a > 0 then
      set_alpha(a)
      local size = (s == "おしまい") and 48 or 30
      s = tr(s)
      text(s, width() / 2 - text_width(s, size) / 2, 110 + i * 48, size, "white", "#1A2A50")
    end
  end
  set_alpha(1)
  if t > 4 and math.floor(t * 2) % 2 == 0 then
    local s = tr("Enter で タイトルへ")
    text(s, width() / 2 - text_width(s, 24) / 2, 660, 24, "white", "#1A2A50")
  end
end
