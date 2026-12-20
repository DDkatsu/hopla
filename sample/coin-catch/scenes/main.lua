-- Hopla scene
return {
  objects = {
    { name = "床", type = "rect", x = 0, y = 620, w = 1280, h = 100, rotation = 0, color = "#9FD8E8", visible = true },
    { name = "コイン", type = "circle", x = 896, y = 335, w = 50, h = 50, color = "#FDE028", script = "scripts/coin.lua", visible = true },
    { name = "プレイヤー", type = "image", x = 280, y = 320, w = 80, h = 80, rotation = 0, color = "#FFFFFF", image = "images/player.png", flip = false, script = "scripts/player.lua", visible = true },
    { name = "メッセージ", type = "text", x = 30, y = 30, w = 1220, h = 44, color = "#1F2D33", text = "矢印キーでコインを取ろう", size = 36, visible = true },
  },
}
