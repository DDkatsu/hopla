-- 画面に固定の表示 (文字の窓・メニュー)。ui = true なのでカメラに関係なく描かれる
function draw()
  local w = find("World") or find("Battle")
  if w then send(w, "draw_hud") end
end
