-- 画面に固定の表示 (体力・ほたる・時間)。ui = true なので暗さの上に描かれる
function draw()
  local run = _G.run
  if not run then return end
  for i = 1, 3 do
    image(i <= run.hearts and "images/heart_full.png" or "images/heart_empty.png", 24 + (i - 1) * 52, 18, 3)
  end
  text("ほたる " .. run.got .. " / " .. (run.fireflies or 0), 200, 24, 30, "#FFF3A0", "#101828")
  local t = string.format("%d:%04.1f", math.floor(run.time / 60), run.time % 60)
  text(t, width() - 24 - text_width(t, 30), 24, 30, "white", "#101828")
  text("ステージ " .. run.stage, width() - 24 - text_width("ステージ " .. run.stage, 22), 62, 22, "#C8D4F0", "#101828")
  if run.over then
    set_alpha(0.7); rect(0, 250, width(), 200, "#0A0A14"); set_alpha(1)
    local s = "やられてしまった…"
    text(s, width() / 2 - text_width(s, 48) / 2, 290, 48, "#FF9AB0")
    s = "Enter でステージの最初から"
    if math.floor(time() * 2) % 2 == 0 then text(s, width() / 2 - text_width(s, 26) / 2, 370, 26, "white") end
  end
end
