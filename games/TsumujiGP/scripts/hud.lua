-- 画面の上にのせる表示: 順位、周回、タイム、ミニマップ、カウントダウン、結果
local T = require("scripts.track")

local function ctext(s, y, size, col, out)
  text(s, width() / 2 - text_width(s, size) / 2, y, size, col, out or "#1A1A2E")
end

-- 角の丸い札 (不透明。後ろの木や道が透けて読みにくくならないように)
local function rbox(x, y, w, h, r, col)
  rect(x + r, y, w - r * 2, h, col)
  rect(x, y + r, r, h - r * 2, col); rect(x + w - r, y + r, r, h - r * 2, col)
  circle(x + r, y + r, r, col); circle(x + w - r, y + r, r, col)
  circle(x + r, y + h - r, r, col); circle(x + w - r, y + h - r, r, col)
end

local function panel(x, y, w, h, accent)
  rbox(x - 3, y - 3, w + 6, h + 6, 14, "#F4F6FA")   -- 白いふち
  rbox(x, y, w, h, 11, "#161B33")
  rect(x + 11, y + h - 6, w - 22, 3, accent or "#E53935")   -- 下の色の線
end

local SUF = { "ばん", "ばん", "ばん", "ばん" }
local PCOL = { "#FFD54F", "#E0E0E0", "#FFAB76", "#B0BEC5" }

local function minimap(R)
  local tr = R.tr
  local W, H = 230, 170
  local x0, y0 = width() - W - 20, 20
  panel(x0, y0, W, H, "#4FC3F7")
  local sx = (W - 30) / (tr.maxx - tr.minx)
  local sy = (H - 30) / (tr.maxy - tr.miny)
  local sc = math.min(sx, sy)
  local ox = x0 + (W - (tr.maxx - tr.minx) * sc) / 2
  local oy = y0 + (H - (tr.maxy - tr.miny) * sc) / 2
  local function P(x, y) return ox + (x - tr.minx) * sc, oy + (y - tr.miny) * sc end
  local s = tr.s
  for k = 1, tr.N, 2 do
    local a, b = s[k], s[(k + 1) % tr.N + 1]
    local ax, ay = P(a.x, a.y)
    local bx, by = P(b.x, b.y)
    line(ax, ay, bx, by, "#DDE3EE", 5)
  end
  local fx, fy = P(s[1].x, s[1].y)
  rect(fx - 4, fy - 4, 8, 8, "#111111")
  for i = #R.cars, 1, -1 do
    local c = R.cars[i]
    local cx, cy = P(c.x, c.y)
    local col = ({ "#E53935", "#1E88E5", "#43A047", "#FDD835" })[i]
    if c.player then circle(cx, cy, 8, "white") end
    circle(cx, cy, 6, col)
  end
end

local function speedo(R)
  local p = R.player
  local kmh = math.floor(math.max(0, p.fwd or 0) * 0.42)
  local x, y = 24, height() - 96
  -- 右の列 (ゲージと「コース外!」) は 3 桁の速さと km/h が入る幅のあとに置く (重ならないように)
  local rc = x + 18 + text_width("888", 48) + 8 + text_width("km/h", 22) + 14
  local rw = math.max(84, text_width("コース外!", 20))
  panel(x, y, rc - x + rw + 16, 72, p.boost > 0 and "#FFB300" or "#4FC3F7")
  text(tostring(kmh), x + 18, y + 8, 48, p.boost > 0 and "#FFE45C" or "white")
  text("km/h", x + 18 + text_width(tostring(kmh), 48) + 8, y + 34, 22, "#B0BEC5")
  local f = math.min(1, (p.fwd or 0) / 780)
  rect(rc, y + 22, rw, 14, "#0A0D1C")
  rect(rc, y + 22, rw * math.max(0, f), 14, p.boost > 0 and "#FFB300" or "#4FC3F7")
  if p.off then text("コース外!", rc, y + 42, 20, "#FF8A80") end
end

local function result(R)
  local t = math.min(1, R.result_t / 0.4)
  local w, h = 660, 480
  local x, y = width() / 2 - w / 2, height() / 2 - h / 2 + (1 - t) * 60
  set_alpha(t * 0.7); rect(0, 0, width(), height(), "#0B0F24"); set_alpha(t)
  local me = R.player.place
  local win = me == 1
  -- 優勝なら紙ふぶき
  if win then
    local cols = { "#FFD54F", "#E53935", "#4FC3F7", "#66BB6A", "#FFFFFF" }
    for i = 1, 70 do
      -- 上から落ちて、ひらひら回る (はじめは上半分に多い)
      local sp = 90 + (i * 37 % 7) * 25
      local fx = (i * 97 + math.sin(R.result_t * 2 + i) * 30) % width()
      local fy = ((i * 53) % 420 - 200 + R.result_t * sp) % (height() + 40) - 20
      local a = R.result_t * (2 + i % 4) + i
      local ca, sa = math.cos(a), math.sin(a)
      local hw, hh = 6, 3 * math.abs(math.cos(R.result_t * 5 + i)) + 1
      polygon({ fx - ca * hw + sa * hh, fy - sa * hw - ca * hh, fx + ca * hw + sa * hh, fy + sa * hw - ca * hh,
                fx + ca * hw - sa * hh, fy + sa * hw + ca * hh, fx - ca * hw - sa * hh, fy - sa * hw + ca * hh }, cols[i % 5 + 1])
    end
  end
  rbox(x + 8, y + 12, w, h, 18, "#05070F")
  rbox(x - 4, y - 4, w + 8, h + 8, 22, win and "#FFD54F" or "#F4F6FA")
  rbox(x, y, w, h, 18, "#161B33")
  -- 見出しのリボン
  local head = win and "優勝!" or (me .. "位でゴール")
  -- リボン: 後ろに折り返し、両はしに V の切れ込み。縦の中心をパネルの上の線に合わせる
  local hw = text_width(head, 50) + 80
  local rx, ry, rh = x + w / 2 - hw / 2, y - 34, 68
  local main, back = win and "#E53935" or "#3949AB", win and "#B71C1C" or "#283593"
  for _, sd in ipairs({ -1, 1 }) do
    local ex = sd < 0 and rx - 44 or rx + hw + 44
    local ix = sd < 0 and rx + 10 or rx + hw - 10
    polygon({ ix, ry + 12, ex, ry + 12, ex + sd * -16, ry + 12 + rh / 2, ex, ry + 12 + rh, ix, ry + 12 + rh }, back)
  end
  rect(rx, ry, hw, rh, main)
  rect(rx, ry + rh - 4, hw, 4, back)
  text(head, x + w / 2 - text_width(head, 50) / 2, ry + 8, 50, win and "#FFE14D" or "white", "#7A1010")
  for i, c in ipairs(R.ranking) do
    local yy = y + 74 + (i - 1) * 56
    rbox(x + 28, yy - 6, w - 56, 48, 10, c.player and "#2E3A6E" or "#1D2342")
    if c.player then rect(x + 28, yy - 6, 6, 48, "#FFE45C") end
    circle(x + 70, yy + 18, 18, PCOL[i]); text(tostring(i), x + 70 - text_width(tostring(i), 26) / 2, yy + 3, 26, "#161B33")
    image(c.img, x + 106, yy + 4, 1.0, 90)
    text(c.name, x + 160, yy + 2, 30, "white")
    local ts = c.done and T.fmt(c.time) or (c.laps .. "/" .. T.LAPS .. " 周")
    text(ts, x + w - 52 - text_width(ts, 30), yy + 2, 30, "#CFD8DC")
  end
  local yy = y + 312
  local lt = "ベストラップ  " .. T.fmt(R.best_lap)
  text(lt, x + 52, yy, 26, R.new_lap and "#FFE45C" or "#B0BEC5")
  if R.new_lap then rbox(x + 64 + text_width(lt, 26), yy, 70, 30, 15, "#E53935"); text("NEW", x + 76 + text_width(lt, 26), yy + 3, 22, "white") end
  local bt = "ベストタイム  " .. T.fmt(R.best_total)
  text(bt, x + 52, yy + 40, 26, R.new_total and "#FFE45C" or "#B0BEC5")
  if R.new_total then rbox(x + 64 + text_width(bt, 26), yy + 40, 70, 30, 15, "#E53935"); text("NEW", x + 76 + text_width(bt, 26), yy + 43, 22, "white") end
  if R.result_t > 0.8 then
    local s1, s2 = "Enter タイトルへ", "R もう一度"
    local bw1, bw2 = text_width(s1, 24) + 40, text_width(s2, 24) + 40
    local bx = x + w / 2 - (bw1 + bw2 + 20) / 2
    rbox(bx, y + h - 64, bw1, 42, 21, "#E53935"); text(s1, bx + 20, y + h - 56, 24, "white")
    rbox(bx + bw1 + 20, y + h - 64, bw2, 42, 21, "#3949AB"); text(s2, bx + bw1 + 40, y + h - 56, 24, "white")
  end
  set_alpha(1)
end

function draw()
  local R = _G.race
  if not R then return end
  local p = R.player
  if R.state == "result" then result(R); return end
  -- 順位
  panel(20, 20, 230, 120, PCOL[p.place])
  local place = tostring(p.place)
  circle(78, 78, 46, PCOL[p.place] or "white"); circle(78, 78, 40, "#161B33")
  text(place, 78 - text_width(place, 72) / 2, 36, 72, PCOL[p.place] or "white")
  text("位", 134, 42, 34, "white")
  text("/ " .. #R.cars, 134, 86, 24, "#9AA6C8")
  -- 周回とタイム
  panel(266, 20, 300, 120, "#FFE45C")
  local lap = math.min(T.LAPS, math.max(1, p.laps + 1))
  text("ラップ " .. lap .. " / " .. T.LAPS, 284, 30, 30, "white")
  text(T.fmt(p.done and p.time or R.t), 284, 68, 34, "#FFE45C")
  text("ベスト " .. T.fmt(R.best_lap), 284, 108, 20, "#B0BEC5")
  minimap(R)
  speedo(R)
  if R.state == "count" then
    local n = math.ceil(R.count)
    if n <= 3 and n >= 1 then
      local f = R.count - math.floor(R.count)
      local size = 120 + f * 80
      ctext(tostring(n), 230 - size / 2, size, "#FFFFFF", "#E53935")
    end
    ctext(R.tr.def.name, height() - 150, 34, "white")
    ctext("↑ / Z / A アクセル   ↓ / X / B ブレーキ   ← → ハンドル", height() - 104, 22, "#E0E0E0")
  end
  if R.go_t then
    local size = 150 + (1 - R.go_t) * 60
    set_alpha(math.min(1, R.go_t * 2))
    ctext("GO!", 230 - size / 2, size, "#FFE45C", "#E53935")
    set_alpha(1)
  end
  if R.state == "finish" then
    ctext("FINISH!", 170, 110, "white", "#1E88E5")
  end
  if R.state == "pause" then
    rect(0, 0, width(), height(), "#00000090")
    ctext("一時停止", height() / 2 - 80, 64, "white")
    ctext("P: つづける    Esc: タイトルへ", height() / 2 + 10, 28, "#E0E0E0")
  end
  if R.state == "result" then result(R) end
end
