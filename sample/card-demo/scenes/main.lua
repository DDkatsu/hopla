-- Hopla scene
return {
  objects = {
    { name = "Dealer", type = "rect", x = 0, y = 0, w = 10, h = 10, rotation = 0, color = "#00000000", script = "scripts/dealer.lua", visible = false },
    { name = "Card", type = "rect", x = -300, y = 0, w = 110, h = 154, rotation = 0, color = "#FFFFFF", script = "scripts/card.lua", draggable = true, shadow = true, border = "#2A3A44", border_width = 2, visible = false },
    { name = "Title", type = "text", x = 40, y = 30, w = 450, h = 30, color = "#FFFFFF", text = "カードを選んで「出す」を押そう", size = 30, visible = true },
    { name = "Score", type = "text", x = 40, y = 80, w = 144, h = 36, color = "#FFD23F", text = "スコア 0", size = 36, visible = true },
    { name = "Help", type = "text", x = 40, y = 670, w = 590, h = 20, color = "#BFE6F0", text = "クリック: 選ぶ / ドラッグ: 並べかえ / C: 画面効果 / B: 背景", size = 20, visible = true },
    { name = "PlayButton", type = "rect", x = 1060, y = 420, w = 180, h = 70, rotation = 0, color = "#0092B8", script = "scripts/button.lua", shadow = true, visible = true },
    { name = "PlayLabel", type = "text", x = 1110, y = 438, w = 64, h = 32, color = "#FFFFFF", text = "出す", size = 32, visible = true },
  },
}
