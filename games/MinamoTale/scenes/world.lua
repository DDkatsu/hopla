-- Hopla scene
return {
  objects = {
    { name = "World", type = "rect", x = 0, y = 0, w = 8, h = 8, rotation = 0, color = "#000000", script = "scripts/world.lua", visible = false },
    { name = "Edges", type = "rect", x = 0, y = 0, w = 8, h = 8, rotation = 0, color = "#000000", script = "scripts/edges.lua", visible = false },
    { name = "NPC", type = "image", x = -200, y = -200, w = 48, h = 48, rotation = 0, color = "#FFFFFF", image = "images/npcs.png", flip = false, visible = false },
    { name = "Boss", type = "image", x = -400, y = -400, w = 144, h = 144, rotation = 0, color = "#FFFFFF", image = "images/e_boss.png", flip = false, visible = false },
    { name = "Hero", type = "image", x = 0, y = 0, w = 48, h = 48, rotation = 0, color = "#FFFFFF", image = "images/hero.png", flip = false, visible = true },
    { name = "Window", type = "rect", x = 0, y = 0, w = 8, h = 8, rotation = 0, color = "#000000", script = "scripts/window.lua", ui = true, visible = false },
  },
}
