-- グループの見本: 名前がちがう物 (コウモリとキノコ、ほしとハート) を group でまとめて扱う
-- Hopla scene
return {
  objects = {
    { name = "メッセージ", type = "text", x = 30, y = 24, w = 9, h = 32, color = "#2E2A3A", text = "", size = 32, visible = true },
    { name = "プレイヤー", type = "rect", x = 600, y = 600, w = 56, h = 56, rotation = 0, color = "#0092B8", script = "scripts/player.lua", visible = true },
    { name = "コウモリ", type = "circle", x = 200, y = 200, w = 60, h = 40, color = "#7E57C2", script = "scripts/fly.lua", group = "enemy", visible = true },
    { name = "コウモリ", type = "circle", x = 900, y = 380, w = 60, h = 40, color = "#7E57C2", script = "scripts/fly.lua", group = "enemy", visible = true },
    { name = "キノコ", type = "rect", x = 420, y = 120, w = 56, h = 56, rotation = 0, color = "#E53935", script = "scripts/hop.lua", group = "enemy", visible = true },
    { name = "キノコ", type = "rect", x = 1080, y = 300, w = 56, h = 56, rotation = 0, color = "#E53935", script = "scripts/hop.lua", group = "enemy", visible = true },
    { name = "ほし", type = "circle", x = 150, y = 520, w = 40, h = 40, color = "#FDD835", group = "item", visible = true },
    { name = "ほし", type = "circle", x = 700, y = 160, w = 40, h = 40, color = "#FDD835", group = "item", visible = true },
    { name = "ほし", type = "circle", x = 1150, y = 560, w = 40, h = 40, color = "#FDD835", group = "item", visible = true },
    { name = "ハート", type = "circle", x = 560, y = 420, w = 44, h = 44, color = "#F06292", group = "item", visible = true },
  },
}
