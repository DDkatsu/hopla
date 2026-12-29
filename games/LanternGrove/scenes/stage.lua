-- Hopla scene
return {
  objects = {
    { name = "Stage", type = "rect", x = 0, y = 0, w = 8, h = 8, rotation = 0, color = "#0B1020", script = "scripts/stage.lua", visible = false },
    { name = "Decor", type = "rect", x = 0, y = 0, w = 8, h = 8, rotation = 0, color = "#0B1020", script = "scripts/decor.lua", visible = false },
    { name = "Glow", type = "rect", x = 0, y = 0, w = 8, h = 8, rotation = 0, color = "#0B1020", script = "scripts/glow.lua", visible = false },
    { name = "Gate", type = "image", x = -400, y = 0, w = 48, h = 96, rotation = 0, color = "#FFFFFF", image = "images/gate.png", flip = false, script = "scripts/gate.lua", visible = false },
    { name = "Lantern", type = "image", x = -400, y = 100, w = 48, h = 48, rotation = 0, color = "#FFFFFF", image = "images/lantern.png", flip = false, script = "scripts/lantern.lua", visible = false },
    { name = "Firefly", type = "circle", x = -400, y = 200, w = 16, h = 16, color = "#C8E060", script = "scripts/firefly.lua", visible = false },
    { name = "Mushroom", type = "image", x = -400, y = 300, w = 48, h = 48, rotation = 0, color = "#FFFFFF", image = "images/mushroom.png", flip = false, script = "scripts/mushroom.lua", visible = false },
    { name = "Bat", type = "image", x = -400, y = 400, w = 48, h = 48, rotation = 0, color = "#FFFFFF", image = "images/bat.png", flip = false, script = "scripts/bat.lua", visible = false },
    { name = "Player", type = "rect", x = 100, y = 400, w = 30, h = 44, rotation = 0, color = "#FF0000", script = "scripts/player.lua", visible = false },
    { name = "PlayerSprite", type = "image", x = 91, y = 396, w = 48, h = 48, rotation = 0, color = "#FFFFFF", image = "images/hero.png", flip = false, visible = true },
    { name = "HUD", type = "rect", x = 0, y = 0, w = 8, h = 8, rotation = 0, color = "#0B1020", script = "scripts/hud.lua", ui = true, visible = false },
  },
}
