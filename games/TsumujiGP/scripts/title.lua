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

function draw()
  -- 背景: ななめのしま
  rect(0, 0, width(), height(), "#1B2440")
  local off = (t * 60) % 80
  for k = -10, 30 do
    local x = k * 80 + off
    line(x, 0, x - 300, height(), "#222D50", 30)
  end
  -- 走る車
  for i, n in ipairs({ "red", "blue", "green", "yellow" }) do
    local x = ((t * (260 + i * 40) + i * 300) % (width() + 200)) - 100
    image("images/car_" .. n .. ".png", x, 210 + i * 14, 1.2, 90, "#FFFFFF60")
  end
  ctext("つむじGP", 50, 110, "#FFE45C", "#E53935")
  ctext("つむじ風のように かけぬけろ!  3周のレースで1位をめざそう", 180, 26, "#E0E6F5")
  for i, c in ipairs(T.courses) do
    local x, y, w, h = 140 + (i - 1) * 520, 300, 480, 320
    local on = (i == sel)
    rect(x, y, w, h, on and "#2A3866" or "#202A4C")
    rect_line(x, y, w, h, on and "#FFE45C" or "#46527A", on and 4 or 2)
    text(c.name, x + 24, y + 16, 34, on and "white" or "#9AA5C8")
    text(c.sub, x + 24, y + 58, 18, "#B8C2E0")
    -- コースの形
    local s = previews[i]
    local minx, miny, maxx, maxy = math.huge, math.huge, -math.huge, -math.huge
    for _, p in ipairs(s) do
      minx, miny = math.min(minx, p.x), math.min(miny, p.y)
      maxx, maxy = math.max(maxx, p.x), math.max(maxy, p.y)
    end
    local sc = math.min(300 / (maxx - minx), 140 / (maxy - miny))
    local ox, oy = x + 24 + (300 - (maxx - minx) * sc) / 2, y + 96 + (140 - (maxy - miny) * sc) / 2
    rect(x + 16, y + 88, 316, 156, c.ground)
    for k = 1, #s, 2 do
      local a, b = s[k], s[(k + 1) % #s + 1]
      line(ox + (a.x - minx) * sc, oy + (a.y - miny) * sc, ox + (b.x - minx) * sc, oy + (b.y - miny) * sc, "#5C6068", 8)
    end
    rect(ox + (s[1].x - minx) * sc - 5, oy + (s[1].y - miny) * sc - 5, 10, 10, "white")
    text("ベストラップ", x + 346, y + 110, 18, "#B8C2E0")
    text(T.fmt(best[i].lap), x + 346, y + 134, 24, "white")
    text("ベストタイム", x + 346, y + 176, 18, "#B8C2E0")
    text(T.fmt(best[i].total), x + 346, y + 200, 24, "white")
    if on then
      local s2 = "Enter でスタート"
      if math.floor(t * 2.5) % 2 == 0 then text(s2, x + w / 2 - text_width(s2, 26) / 2, y + 266, 26, "#FFE45C") end
    end
  end
  ctext("← → コースをえらぶ   Enter / スペース 決定", 650, 22, "#8C98BE")
end
