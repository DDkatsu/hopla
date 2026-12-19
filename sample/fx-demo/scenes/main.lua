-- Hopla scene
return {
  objects = {
    { name = "Demo", type = "rect", x = 0, y = 0, w = 10, h = 10, rotation = 0, color = "#00000000", script = "scripts/demo.lua", visible = false },
    { name = "Torch", type = "rect", x = 180, y = 470, w = 24, h = 90, rotation = 0, color = "#7A4A22", script = "scripts/torch.lua", light = 180, visible = true },
    { name = "Enemy", type = "rect", x = 840, y = 300, w = 140, h = 140, rotation = 0, color = "#E2401C", script = "scripts/enemy.lua", shadow = true, border = "#FFFFFF", border_width = 3, visible = true },
    { name = "Player", type = "circle", x = 400, y = 330, w = 60, h = 60, color = "#7FD8FF", script = "scripts/player.lua", visible = true },
    { name = "Title", type = "text", x = 40, y = 26, w = 220, h = 34, color = "#FFFFFF", text = "1. アクション", size = 34, ui = true, visible = true },
    { name = "Help", type = "text", x = 40, y = 676, w = 620, h = 20, color = "#BFE6F0", text = "1〜5: ジャンル切りかえ / 敵をクリック: 攻撃 / 右クリック: 魔法", size = 20, ui = true, visible = true },
  },
}
