-- タイトルとコース選び
local T = require("scripts.track")
local sel = 1
local previews = {}
local best = {}
local t = 0

function start()
  sel = (_G.tsumuji and _G.tsumuji.course) or 1
  for i = 1, #T.courses do
    previews[i] = T.samples(i)
    best[i] = { lap = load_save("best_lap_" .. i), total = load_save("best_total_" .. i) }
  end
  music("sounds/bgm.ogg", 0.25)
  fade_in(0.4)
end

local function go()
  _G.tsumuji = { course = sel }
  sound("sounds/go.wav", 0.6)
  stop_music()
  fade_out(0.5, function() change_scene("race") end)
end

function update(dt)
  t = t + dt
  if key_pressed("left") and sel > 1 then sel = sel - 1; sound("sounds/beep.wav", 0.4) end
  if key_pressed("right") and sel < #T.courses then sel = sel + 1; sound("sounds/beep.wav", 0.4) end
  if mouse_pressed("left") then
    local mx, my = mouse_x(), mouse_y()
    for i = 1, #T.courses do
      local x = 140 + (i - 1) * 520
      if mx > x and mx < x + 480 and my > 300 and my < 620 then
        if sel == i then go() else sel = i; sound("sounds/beep.wav", 0.4) end
      end
    end
  end
  if key_pressed("enter") or key_pressed("space") then go() end
end

local function ctext(s, y, size, col, out)
  text(s, width() / 2 - text_width(s, size) / 2, y, size, col, out)
end

local function rbox(x, y, w, h, r, col)
  rect(x + r, y, w - r * 2, h, col)
  rect(x, y + r, r, h - r * 2, col); rect(x + w - r, y + r, r, h - r * 2, col)
  circle(x + r, y + r, r, col); circle(x + w - r, y + r, r, col)
  circle(x + r, y + h - r, r, col); circle(x + w - r, y + h - r, r, col)
end

function draw()
  -- 背景: ななめのしま
  rect(0, 0, width(), height(), "#1B2440")
  local off = (t * 60) % 80
  for k = -10, 30 do
    local x = k * 80 + off
    line(x, 0, x - 300, height(), "#202A4B", 30)
  end
  -- 横切る道と、そこを走る車
  local ry = 220
  rect(0, ry, width(), 70, "#5C6068")
  for k = 0, width() / 40 do
    local col = k % 2 == 0 and "#E53935" or "#FAFAFA"
    local x = k * 40 - (t * 300) % 80
    rect(x, ry - 8, 40, 8, col); rect(x + 40 * (k % 2 == 0 and 1 or -1) * 0, ry + 70, 40, 8, col)
  end
  for k = 0, width() / 60 do rect(k * 60 - (t * 300) % 60, ry + 34, 30, 3, "#C9CCD1") end
  for i, n in ipairs({ "red", "blue", "green", "yellow" }) do
    local x = ((t * (240 + i * 50) + i * 330) % (width() + 200)) - 100
    local y = ry + (i % 2 == 0 and 8 or 36)
    image("images/car_" .. n .. ".png", x + 3, y + 4, 1.3, 90, "#00000060")
    image("images/car_" .. n .. ".png", x, y, 1.3, 90)
  end
  ctext(tr("つむじGP"), 50, 110, "#FFE45C", "#E53935")
  ctext(tr("つむじ風のように かけぬけろ!  3周のレースで1位をめざそう"), 172, 26, "#E0E6F5")
  for i, c in ipairs(T.courses) do
    local x, y, w, h = 140 + (i - 1) * 520, 316, 480, 304
    local on = (i == sel)
    local lift = on and -6 or 0
    y = y + lift
    rbox(x + 6, y + 10 - lift, w, h, 16, "#0E1428")                -- かげ
    if on then rbox(x - 4, y - 4, w + 8, h + 8, 20, "#FFE45C") end -- えらんでいる印
    rbox(x, y, w, h, 16, on and "#2A3866" or "#222B4D")
    text(tr(c.name), x + 24, y + 16, 34, on and "white" or "#9AA5C8")
    text(tr(c.sub), x + 24, y + 58, 18, "#B8C2E0")
    -- コースの形 (縁石つき)
    local s = previews[i]
    local minx, miny, maxx, maxy = math.huge, math.huge, -math.huge, -math.huge
    for _, p in ipairs(s) do
      minx, miny = math.min(minx, p.x), math.min(miny, p.y)
      maxx, maxy = math.max(maxx, p.x), math.max(maxy, p.y)
    end
    local sc = math.min(280 / (maxx - minx), 128 / (maxy - miny))
    local ox, oy = x + 26 + (296 - (maxx - minx) * sc) / 2, y + 100 + (128 - (maxy - miny) * sc) / 2
    rbox(x + 16, y + 88, 316, 152, 10, c.ground)
    local function seg(wd, col, step)
      for k = 1, #s, step do
        local a, b = s[k], s[k % #s + 1]
        line(ox + (a.x - minx) * sc, oy + (a.y - miny) * sc, ox + (b.x - minx) * sc, oy + (b.y - miny) * sc, col(k), wd)
        circle(ox + (a.x - minx) * sc, oy + (a.y - miny) * sc, wd / 2, col(k))
      end
    end
    seg(14, function(k) return math.floor(k / 3) % 2 == 0 and "#E53935" or "#FAFAFA" end, 1)
    seg(9, function() return "#5C6068" end, 1)
    local sx, sy = ox + (s[1].x - minx) * sc, oy + (s[1].y - miny) * sc
    rect(sx - 6, sy - 6, 6, 6, "#111111"); rect(sx, sy - 6, 6, 6, "white"); rect(sx - 6, sy, 6, 6, "white"); rect(sx, sy, 6, 6, "#111111")
    text(tr("ベストラップ"), x + 346, y + 104, 18, "#B8C2E0")
    text(T.fmt(best[i].lap), x + 346, y + 128, 24, "white")
    text(tr("ベストタイム"), x + 346, y + 170, 18, "#B8C2E0")
    text(T.fmt(best[i].total), x + 346, y + 194, 24, "white")
    if on then
      local s2 = tr("Enter でスタート")
      local bw = text_width(s2, 26) + 56
      local pulse = 0.85 + 0.15 * math.sin(t * 5)
      rbox(x + w / 2 - bw / 2, y + 252, bw, 40, 20, "#C62828")
      rbox(x + w / 2 - bw / 2, y + 248, bw, 40, 20, pulse > 0.95 and "#FF5A4E" or "#E53935")
      text(s2, x + w / 2 - text_width(s2, 26) / 2, y + 254, 26, "white")
    end
  end
  ctext(tr("← → コースをえらぶ   Enter / スペース 決定"), 654, 22, "#8C98BE")
  text("ver 1.2", width() - text_width("ver 1.2", 18) - 16, height() - 18 - 12, 18, "#8C98BE")   -- このゲームの版 (project.lua の version と同じにする)
  language_button(24, 24, 18, "#E0E6F5", "#161B33")   -- 言語の切りかえ (押すと次の言語)
end
