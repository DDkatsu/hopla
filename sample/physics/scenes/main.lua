-- Hopla scene
return {
  objects = {
    { name = "Ground", type = "rect", x = 0, y = 670, w = 1280, h = 50, color = "#0092B8", body = "static", visible = true },
    { name = "WallL", type = "rect", x = -40, y = 0, w = 40, h = 720, color = "#0092B8", body = "static", visible = true },
    { name = "WallR", type = "rect", x = 1280, y = 0, w = 40, h = 720, color = "#0092B8", body = "static", visible = true },
    { name = "Shelf", type = "rect", x = 820, y = 470, w = 340, h = 20, color = "#5BC2DC", body = "static", visible = true },
    { name = "Lift", type = "rect", x = 380, y = 560, w = 180, h = 20, color = "#F59E0B", body = "kinematic", script = "scripts/lift.lua", visible = true },
    { name = "Mill", type = "rect", x = 560, y = 250, w = 260, h = 22, color = "#EF476F", body = "dynamic", density = 2, script = "scripts/mill.lua", visible = true },
    { name = "Bob", type = "circle", x = 440, y = 120, w = 56, h = 56, color = "#7C3AED", body = "dynamic", density = 3, bounce = 0.2, script = "scripts/bob.lua", visible = true },
    { name = "Goal", type = "rect", x = 140, y = 560, w = 160, h = 110, color = "#22C55E", alpha = 0.25, body = "static", sensor = true, script = "scripts/goal.lua", visible = true },
    { name = "Cannon", type = "rect", x = 40, y = 300, w = 70, h = 34, color = "#1F2D33", visible = true },
    { name = "Box", type = "rect", x = -200, y = -200, w = 48, h = 48, color = "#FFB703", border = "#1F2D33", border_width = 2, visible = false },
    { name = "Ball", type = "circle", x = -200, y = -200, w = 36, h = 36, color = "#219EBC", visible = false },
    { name = "Score", type = "text", x = 24, y = 20, w = 500, h = 36, color = "#1F2D33", text = "", size = 30, ui = true, visible = true },
    { name = "Help", type = "text", x = 24, y = 60, w = 1200, h = 24, color = "#1F2D33", text = "", size = 22, ui = true, script = "scripts/stage.lua", visible = true },
  },
}
