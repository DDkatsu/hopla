-- Hopla scene
return {
  objects = {
    { name = "Game", type = "rect", x = 0, y = 0, w = 8, h = 8, rotation = 0, color = "#1E1530", script = "scripts/game.lua", visible = false },
    { name = "タイトル", type = "text", x = 60, y = 40, w = 360, h = 48, color = "#FFD6EC", text = "ペタルドロップ", size = 44, visible = true },
    { name = "せつめい", type = "text", x = 60, y = 430, w = 360, h = 260, color = "#CDBFE6", text = "← → 動かす\n↑ / X まわす   Z 逆まわし\n↓ ゆっくり落とす\nスペース すとんと落とす\nP 一時停止\n\n同じ色だけで1列そろえると\n「満開」でスコア3倍!", size = 22, visible = true },
  },
}
