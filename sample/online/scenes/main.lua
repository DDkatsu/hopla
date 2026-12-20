-- Hopla scene
return {
  objects = {
    { name = "Me", type = "circle", x = 600, y = 320, w = 64, h = 64, color = "#0092B8", script = "scripts/me.lua", visible = true },
    { name = "Other", type = "circle", x = -200, y = -200, w = 64, h = 64, color = "#F59E0B", visible = false },
    { name = "Tag", type = "text", x = -200, y = -200, w = 120, h = 24, color = "#1F2D33", text = "", size = 20, visible = false },
    { name = "Status", type = "text", x = 24, y = 20, w = 900, h = 36, color = "#1F2D33", text = "", size = 30, ui = true, script = "scripts/room.lua", visible = true },
    { name = "Help", type = "text", x = 24, y = 62, w = 1200, h = 24, color = "#1F2D33", text = "", size = 22, ui = true, visible = true },
  },
}
