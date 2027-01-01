-- 画面に固定の表示 (体力・ほたる・時間)。ui = true なので暗さの上に描かれる
function draw()
  local run = _G.run
  if not run then return end
  -- 角の丸い札 (後ろの森と混ざらないように)
  local function pill(x, y, w, h)
    local r = h / 2
    rect(x + r, y, w - h, h, "#0B1222"); circle(x + r, y + r, r, "#0B1222"); circle(x + w - r, y + r, r, "#0B1222")
    rect(x + r, y + h - 2, w - h, 2, "#1E2C4A")
  end
  pill(14, 14, 168, 52)
  for i = 1, 3 do
    image(i <= run.hearts and "images/heart_full.png" or "images/heart_empty.png", 28 + (i - 1) * 50, 19, 2.6)
  end
  local ff = run.got .. " / " .. (run.fireflies or 0)
  pill(196, 14, text_width(ff, 28) + 76, 52)
  for k = 0, 3 do set_alpha(0.12); circle(226, 40, 16 - k * 3, "#D8FF7A") end
  set_alpha(1); circle(226, 41, 6, "#F6FF9E"); circle(226, 41, 3, "white")
  text(ff, 248, 25, 28, "#FFF3A0")
  local t = string.format("%d:%04.1f", math.floor(run.time / 60), run.time % 60)
  local st = tr("ステージ {1}", run.stage)
  local w = math.max(text_width(t, 28), text_width(st, 18)) + 36
  pill(width() - 14 - w, 14, w, 52)
  text(t, width() - 32 - text_width(t, 28), 14, 28, "white")
  text(st, width() - 32 - text_width(st, 18), 44, 18, "#9FB0D8")
  if run.over then
    set_alpha(0.7); rect(0, 250, width(), 200, "#0A0A14"); set_alpha(1)
    local s = tr("やられてしまった…")
    text(s, width() / 2 - text_width(s, 48) / 2, 290, 48, "#FF9AB0")
    s = tr("Enter でステージの最初から")
    if math.floor(time() * 2) % 2 == 0 then text(s, width() / 2 - text_width(s, 26) / 2, 370, 26, "white") end
  end
end
