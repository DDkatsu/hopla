-- Hopla scene
return {
  objects = {
    { name = "Player", type = "image", x = 100, y = 400, w = 48, h = 48, rotation = 0, color = "#FFFFFF", image = "images/hero.png", flip = false, script = "scripts/player.lua", visible = true },
    { name = "Coin", type = "circle", x = -100, y = -100, w = 24, h = 24, color = "#FDE028", visible = false },
    { name = "Score", type = "text", x = 24, y = 20, w = 400, h = 36, color = "#1F2D33", text = "", size = 32, ui = true, visible = true },
    { name = "Help", type = "text", x = 24, y = 62, w = 700, h = 24, color = "#1F2D33", text = "← → で動く / スペースでジャンプ / R でセーブを消す", size = 22, ui = true, visible = true },
  },
}
