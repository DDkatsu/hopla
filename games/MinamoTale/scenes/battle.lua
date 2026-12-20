-- Hopla scene
return {
  objects = {
    { name = "Battle", type = "rect", x = 0, y = 0, w = 8, h = 8, rotation = 0, color = "#000000", script = "scripts/battle.lua", visible = false },
    { name = "Foe", type = "image", x = -400, y = -400, w = 192, h = 192, rotation = 0, color = "#FFFFFF", image = "images/e_acorn.png", flip = false, visible = false },
    { name = "Window", type = "rect", x = 0, y = 0, w = 8, h = 8, rotation = 0, color = "#000000", script = "scripts/window.lua", ui = true, visible = false },
  },
}
