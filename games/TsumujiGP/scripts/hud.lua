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
  panel(x, y, 250, 72, p.boost > 0 and "#FFB300" or "#4FC3F7")
  text(tostring(kmh), x + 18, y + 8, 48, p.boost > 0 and "#FFE45C" or "white")
  text("km/h", x + 18 + text_width(tostring(kmh), 48) + 8, y + 34, 22, "#B0BEC5")
  local f = math.min(1, (p.fwd or 0) / 780)
  rect(x + 150, y + 22, 84, 14, "#0A0D1C")
  rect(x + 150, y + 22, 84 * math.max(0, f), 14, p.boost > 0 and "#FFB300" or "#4FC3F7")
  if p.off then text("コース外!", x + 150, y + 42, 20, "#FF8A80") end
end

local function result(R)
  local t = math.min(1, R.result_t / 0.4)
  local w, h = 640, 470
  local x, y = width() / 2 - w / 2, height() / 2 - h / 2 + (1 - t) * 60
  set_alpha(t)
  rect(x, y, w, h, "#10142AE8")
  rect_line(x, y, w, h, "#FFD54F", 3)
  local me = R.player.place
  local head = me == 1 and "優勝!" or (me .. "位でゴール")
  text(head, x + w / 2 - text_width(head, 56) / 2, y + 22, 56, me == 1 and "#FFD54F" or "white", "#000000")
  for i, c in ipairs(R.ranking) do
    local yy = y + 110 + (i - 1) * 52
    if c.player then rect(x + 30, yy - 6, w - 60, 46, "#FFFFFF20") end
    text(i .. "位", x + 50, yy, 32, PCOL[i])
    image(c.img, x + 130, yy - 2, 1.0, 90)
    text(c.name, x + 180, yy, 32, "white")
    local ts = c.done and T.fmt(c.time) or (c.laps .. "/" .. T.LAPS .. " 周")
    text(ts, x + w - 60 - text_width(ts, 32), yy, 32, "#CFD8DC")
  end
  local yy = y + 330
  local lt = "ベストラップ  " .. T.fmt(R.best_lap) .. (R.new_lap and "  NEW!" or "")
  text(lt, x + 50, yy, 26, R.new_lap and "#FFE45C" or "#B0BEC5")
  local bt = "ベストタイム  " .. T.fmt(R.best_total) .. (R.new_total and "  NEW!" or "")
  text(bt, x + 50, yy + 36, 26, R.new_total and "#FFE45C" or "#B0BEC5")
  if R.result_t > 0.8 and math.floor(time() * 2) % 2 == 0 then
    local s = "Enter: タイトルへ    R: もう一度"
    text(s, x + w / 2 - text_width(s, 24) / 2, y + h - 50, 24, "white")
  end
  set_alpha(1)
end

function draw()
  local R = _G.race
  if not R then return end
  local p = R.player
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
    ctext("↑ / Z アクセル   ↓ / X ブレーキ   ← → ハンドル", height() - 104, 22, "#E0E0E0")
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
