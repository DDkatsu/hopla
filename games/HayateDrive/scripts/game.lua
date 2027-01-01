-- ハヤテドライブ: 運転席から見るレース
local Road = require("scripts.road")
local AUTOPILOT = false     -- テスト用: true で自分の車も自動で走る

local MAX = Road.SEG * 60   -- いちばん速いとき (1秒に60区間)
local ACCEL = MAX / 5
local BRAKE = -MAX
local DECEL = -MAX / 5
local OFF_DECEL = -MAX / 2
local OFF_LIMIT = MAX / 4
local CENTRI = 0.3
local LAPS = 3
local PLAYER_Z = Road.CAM_H * Road.DEPTH   -- 目から車の先までの距離

local G = {}
local CPU = {
  { name = "アサヒ", img = "images/car_blue.png",   speed = 0.88 },
  { name = "ユウナ", img = "images/car_green.png",  speed = 0.86 },
  { name = "リク",   img = "images/car_yellow.png", speed = 0.84 },
  { name = "シオン", img = "images/car_purple.png", speed = 0.82 },
  { name = "ナギ",   img = "images/car_white.png",  speed = 0.80 },
  { name = "コウ",   img = "images/car_orange.png", speed = 0.78 },
  { name = "ミオ",   img = "images/car_red.png",    speed = 0.76 },
}

local function fmt(t)
  if not t then return "--:--.--" end
  return string.format("%d:%05.2f", math.floor(t / 60), t % 60)
end

local function clamp(v, a, b) return math.max(a, math.min(b, v)) end

local function place_car(c)
  local seg = Road.find(c.z)
  if c.seg ~= seg then
    if c.seg then
      for i, o in ipairs(c.seg.cars) do if o == c then table.remove(c.seg.cars, i); break end end
    end
    table.insert(seg.cars, c)
    c.seg = seg
  end
end

local function reset(state)
  Road.build()
  G = { state = state, pos = 0, x = 0, speed = 0, steer = 0, t = 0, count = 3.99,
        laps = 0, lap_t = 0, best_lap = load_save("best_lap"), best_total = load_save("best_total"),
        cars = {}, sky = 0, shake = 0, place = 8, msg = nil, msg_t = 0 }
  -- 自分はいちばん後ろ。CPU は前に2列で並ぶ
  for i, d in ipairs(CPU) do
    local row = math.floor(i / 2) + 1
    local c = { name = d.name, img = d.img, base = d.speed, speed = 0,
                z = row * Road.SEG * 6 + PLAYER_Z, offset = (i % 2 == 0) and -0.45 or 0.45,
                laps = 0, done = false }
    c.offset = (i % 2 == 1) and 0.45 or -0.45
    G.cars[i] = c
    place_car(c)
  end
  G.x = (8 % 2 == 1) and 0.45 or -0.45
  G.x = -0.45
  if state == "title" then G.speed = MAX * 0.55; G.x = 0 end
end

function start()
  reset("title")
  music("sounds/bgm.ogg", 0.25)
end

-- 自分の進んだ距離 (順位用)
local function my_dist() return G.laps * Road.LEN + G.pos + PLAYER_Z end
local function car_dist(c) return c.laps * Road.LEN + c.z end

local function update_cars(dt)
  for _, c in ipairs(G.cars) do
    local target = MAX * c.base
    if G.state == "count" or G.state == "title" then target = 0 end
    if G.state == "title" then target = MAX * c.base * 0.55 end
    c.speed = c.speed + clamp(target - c.speed, -MAX * dt, ACCEL * 0.9 * dt)
    -- 前の車や自分をよける
    local dodge = 0
    local myz = (G.pos + PLAYER_Z) % Road.LEN
    local ahead = (myz - c.z) % Road.LEN
    if G.state ~= "title" and ahead < Road.SEG * 20 and G.speed < c.speed and math.abs(G.x - c.offset) < 0.5 then
      dodge = (c.offset > G.x) and 1 or -1
    end
    for _, o in ipairs(G.cars) do
      if o ~= c then
        local d = (o.z - c.z) % Road.LEN
        if d < Road.SEG * 15 and o.speed < c.speed and math.abs(o.offset - c.offset) < 0.5 then
          dodge = (c.offset > o.offset) and 1 or -1
          if math.abs(c.offset) > 0.75 then dodge = -dodge end
        end
      end
    end
    c.offset = clamp(c.offset + dodge * dt * 1.2, -0.8, 0.8)
    local nz = c.z + c.speed * dt
    if nz >= Road.LEN then nz = nz - Road.LEN; c.laps = c.laps + 1 end
    c.z = nz
    place_car(c)
  end
end

local function finish()
  G.state = "finish"
  G.after = 0
  G.total = G.t
  stop_music()
  sound("sounds/finish.wav", 0.8)
  if not G.best_total or G.t < G.best_total then G.best_total = G.t; G.new_total = true; save("best_total", G.t) end
  G.final_place = G.place
end

local function drive(dt)
  local seg = Road.find(G.pos + PLAYER_Z)
  local pct = G.speed / MAX
  local dx = dt * 2 * pct
  local left, right, gas, brake = false, false, false, false
  if G.state == "race" then
    if AUTOPILOT then
      -- テスト用の運転: 先のカーブを見て、真ん中より少し内側を走る
      local ahead = Road.find(G.pos + PLAYER_Z + Road.SEG * 6)
      local want = clamp(ahead.curve * 0.12, -0.5, 0.5)
      for _, c in ipairs(G.cars) do
        local d = (c.z - (G.pos + PLAYER_Z)) % Road.LEN
        if d < Road.SEG * 14 and math.abs(c.offset - G.x) < 0.5 then want = c.offset > 0 and -0.55 or 0.55 end
      end
      left, right = G.x > want + 0.05, G.x < want - 0.05
      gas = true
    else
      left = key("left"); right = key("right")
      gas = key("up") or key("z") or key("space")       -- space = 画面の A ボタン
      brake = key("down") or key("x") or key("enter")   -- enter = 画面の B ボタン
    end
  elseif G.state == "title" then
    local ahead = Road.find(G.pos + PLAYER_Z + Road.SEG * 5)
    local want = clamp(ahead.curve * 0.1, -0.4, 0.4)
    left, right = G.x > want + 0.03, G.x < want - 0.03
  end
  if left then G.x = G.x - dx elseif right then G.x = G.x + dx end
  local st = (right and 1 or 0) - (left and 1 or 0)
  G.steer = G.steer + (st - G.steer) * math.min(1, dt * 8)
  G.x = G.x - dx * pct * seg.curve * CENTRI
  if G.state == "title" then
    G.speed = MAX * 0.55
  elseif gas then G.speed = G.speed + ACCEL * dt
  elseif brake then G.speed = G.speed + BRAKE * dt
  else G.speed = G.speed + DECEL * dt end
  G.off = math.abs(G.x) > 1.05
  if G.off and G.speed > OFF_LIMIT then
    G.speed = G.speed + OFF_DECEL * dt
    G.shake = 0.15
  end
  -- 道ばたの物にぶつかる
  if G.off then
    for _, s in ipairs(seg.sprites) do
      local w = (s.size / Road.ROAD_W) * 0.35
      if math.abs(G.x - s.offset) < w + 0.1 then
        if G.speed > MAX * 0.2 then sound("sounds/crash.wav", 0.7); G.shake = 0.5; flash("#FFFFFF", 0.15) end
        G.speed = math.min(G.speed, MAX / 6)
        G.x = G.x * 0.92
        break
      end
    end
  end
  -- 車にぶつかる
  local myz = (G.pos + PLAYER_Z) % Road.LEN
  for _, c in ipairs(G.cars) do
    local d = (c.z - myz) % Road.LEN
    if d < Road.SEG * 1.3 and G.speed > c.speed and math.abs(G.x - c.offset) < 0.42 then
      G.speed = c.speed * 0.85
      G.pos = (c.z - PLAYER_Z - Road.SEG * 1.3) % Road.LEN
      G.shake = 0.35
      sound("sounds/bump.wav", 0.8)
      break
    end
  end
  G.x = clamp(G.x, -2.4, 2.4)
  G.speed = clamp(G.speed, 0, MAX)
  local np = G.pos + G.speed * dt
  if np >= Road.LEN then
    np = np - Road.LEN
    if G.state == "race" then
      G.laps = G.laps + 1
      local lt = G.t - G.lap_t
      G.lap_t = G.t
      if not G.best_lap or lt < G.best_lap then G.best_lap = lt; G.new_lap = true; save("best_lap", lt) end
      if G.laps >= LAPS then finish()
      else
        sound("sounds/lap.wav", 0.7)
        G.msg = (G.laps == LAPS - 1) and tr("ファイナルラップ!") or tr("ラップ {1}", fmt(lt)); G.msg_t = 2
      end
    end
  end
  G.pos = np
  G.sky = G.sky + seg.curve * pct * dt * 0.012
end

local function update_place()
  local me = my_dist()
  local p = 1
  for _, c in ipairs(G.cars) do if car_dist(c) > me then p = p + 1 end end
  if G.state == "race" and p < G.place then sound("sounds/pass.wav", 0.4) end
  G.place = p
end

function update(dt)
  dt = math.min(dt, 1 / 30)
  G.shake = math.max(0, G.shake - dt)
  if G.msg_t > 0 then G.msg_t = G.msg_t - dt end
  if G.state == "title" then
    if key_pressed("enter") or key_pressed("space") then
      stop_music()
      sound("sounds/go.wav", 0.5)
      fade_out(0.4, function() reset("count"); fade_in(0.4) end)
      G.state = "leaving"
    end
  elseif G.state == "count" then
    local before = math.ceil(G.count)
    G.count = G.count - dt
    local now = math.ceil(G.count)
    if now ~= before and now >= 1 and now <= 3 then sound("sounds/beep.wav", 0.6) end
    if G.count <= 0 then
      G.state = "race"; G.go_t = 1
      sound("sounds/go.wav", 0.7)
      music("sounds/bgm.ogg", 0.35)
    end
  elseif G.state == "race" then
    G.t = G.t + dt
    if G.go_t then G.go_t = G.go_t - dt; if G.go_t <= 0 then G.go_t = nil end end
    if key_pressed("p") or key_pressed("escape") then G.state = "pause"; stop_music() end
  elseif G.state == "pause" then
    if key_pressed("p") then G.state = "race"; music("sounds/bgm.ogg", 0.35) end
    if key_pressed("escape") then fade_out(0.4, function() reset("title"); music("sounds/bgm.ogg", 0.25); fade_in(0.4) end); G.state = "leaving" end
    return
  elseif G.state == "finish" then
    G.after = G.after + dt
    G.speed = math.max(MAX * 0.3, G.speed - MAX * 0.5 * dt)
    if G.after > 2.5 then G.state = "result"; G.result_t = 0 end
  elseif G.state == "result" then
    G.result_t = G.result_t + dt
    G.speed = MAX * 0.3
    if G.result_t > 0.8 then
      if key_pressed("enter") or key_pressed("space") then
        fade_out(0.4, function() reset("title"); music("sounds/bgm.ogg", 0.25); fade_in(0.4) end); G.state = "leaving"
      elseif key_pressed("r") then
        fade_out(0.4, function() reset("count"); fade_in(0.4) end); G.state = "leaving"
      end
    end
  end
  if G.state == "leaving" then return end
  update_cars(dt)
  drive(dt)
  if G.state == "race" then update_place() end
end

-- ===== 描画 =====
local function sky()
  local W = width()
  local top, bot = { 46, 44, 104 }, { 246, 160, 110 }
  local band = 12
  for i = 0, 300 / band do
    local t = i / (300 / band)
    rect(0, i * band, W, band + 1, { top[1] + (bot[1] - top[1]) * t, top[2] + (bot[2] - top[2]) * t, top[3] + (bot[3] - top[3]) * t })
  end
  circle(W * 0.62 - G.sky * 600 % W, 230, 70, "#FFD98A")
  circle(W * 0.62 - G.sky * 600 % W, 230, 56, "#FFF1C2")
  local off = (G.sky * 1280) % 1280
  image("images/mountains.png", -off, 300 - 240 + 20, 1)
  image("images/mountains.png", 1280 - off, 300 - 240 + 20, 1)
  if off < 0 then image("images/mountains.png", -1280 - off, 80, 1) end
  -- 海: 山のすそと地面のあいだに、夕日の照り返しが揺れる海の帯 (高さは前のフレームの地平線)
  local hz = math.floor(Road.horizon or 300)
  local sx = W * 0.62 - G.sky * 600 % W
  local seac = { { 70, 52, 112 }, { 88, 64, 128 }, { 106, 78, 140 } }
  for i, c in ipairs(seac) do rect(0, hz - 24 + (i - 1) * 8, W, 9, c) end
  for k = 0, 6 do
    local yy = hz - 22 + k * 3
    local wd = 40 + k * 8 + math.sin(time() * 3 + k) * 10
    rect(sx - wd / 2 + math.sin(time() * 2 + k * 1.7) * 6, yy, wd, 2, k % 2 == 0 and "#FFD27A" or "#FF9E5E")
  end
  rect(0, hz - 2, W, 4, "#E0B07A")   -- 砂浜
end

local function ctext(s, y, size, col, out)
  text(s, width() / 2 - text_width(s, size) / 2, y, size, col, out or "#202030")
end

local function dashboard()
  local W, H = width(), height()
  -- 窓わく (左右の柱と上のふち)
  line(0, 0, 150, 560, "#14141C", 60)
  line(W, 0, W - 150, 560, "#14141C", 60)
  line(26, 0, 176, 560, "#2C2C38", 4)          -- 柱の内側のふちに光
  line(W - 26, 0, W - 176, 560, "#2C2C38", 4)
  rect(0, 0, W, 26, "#14141C")
  rect(0, 24, W, 3, "#2C2C38")
  -- バックミラー
  -- 枠 (角を丸めた黒いふち)
  local mx0, my0, mw, mh = W / 2 - 140, 28, 280, 52
  rect(W / 2 - 150, 26, 300, 56, "#14141C"); rect(W / 2 - 146, 20, 292, 68, "#14141C")
  circle(W / 2 - 142, 28, 8, "#14141C"); circle(W / 2 + 142, 28, 8, "#14141C")
  circle(W / 2 - 142, 80, 8, "#14141C"); circle(W / 2 + 142, 80, 8, "#14141C")
  -- うしろの景色: 夕焼けの空・山・道 (自分が走ったぶん、点線が流れる)
  local hz = my0 + 24
  local skyc = { { 70, 58, 120 }, { 150, 96, 130 }, { 220, 140, 120 } }
  for i, c in ipairs(skyc) do rect(mx0, my0 + (i - 1) * 8, mw, 9, c) end
  polygon({ mx0, hz, mx0 + 40, hz - 12, mx0 + 90, hz - 4, mx0 + 150, hz - 14, mx0 + 210, hz - 5, mx0 + mw, hz - 10, mx0 + mw, hz }, "#5A3E6E")
  rect(mx0, hz, mw, mh - 24, "#3E7A4A")
  polygon({ W / 2 - 14, hz, W / 2 + 14, hz, mx0 + mw - 24, my0 + mh, mx0 + 24, my0 + mh }, "#6A6A74")
  line(W / 2 - 14, hz, mx0 + 24, my0 + mh, "#E8E8EE", 2); line(W / 2 + 14, hz, mx0 + mw - 24, my0 + mh, "#E8E8EE", 2)
  local ph = (G.pos / 400) % 1
  for k = 0, 2 do
    local t1 = ((k + ph) / 3) ^ 1.6
    local t2 = math.min(1, t1 + 0.08)
    line(W / 2, hz + (mh - 24) * t1, W / 2, hz + (mh - 24) * t2, "#F0F0F0", 1 + t1 * 3)
  end
  local myz = (G.pos + PLAYER_Z) % Road.LEN
  for _, c in ipairs(G.cars) do
    local back = (myz - c.z) % Road.LEN
    if back < Road.SEG * 25 and back > 0 then
      local s = 1.4 - back / (Road.SEG * 25)
      image(c.img, W / 2 - c.offset * 90 - 32 * s * 0.8, 66 - 40 * s * 0.8, s * 0.8)
    end
  end
  -- ガラスの光り
  set_alpha(0.12); polygon({ mx0 + 30, my0, mx0 + 70, my0, mx0 + 30, my0 + mh, mx0, my0 + mh }, "white"); set_alpha(1)
  -- ダッシュボード
  ellipse(W / 2, 760, 820, 240, "#26262E")
  ellipse(W / 2, 770, 800, 222, "#30303A")
  rect(0, 640, W, 80, "#30303A")
  -- 奥へ向かって 2px ずつ段になった陰 (のっぺりしないように)
  local steps = { "#2C2C36", "#292932", "#26262E" }
  for k, c in ipairs(steps) do ellipse(W / 2, 770 + k * 16, 800 - k * 10, 222 - k * 16, c) end
  -- 上のふち: 明るい線と、そのすぐ下の暗い線で角を立てる
  ellipse_line(W / 2, 760, 820, 240, "#4A4658", 2)
  ellipse_line(W / 2, 763, 816, 236, "#141218", 2)
  -- 縫い目の点線
  for k = 0, 90 do
    local a = math.pi + k / 90 * math.pi
    local px, py = W / 2 + math.cos(a) * 790, 774 + math.sin(a) * 212
    if py < 720 and k % 2 == 0 then rect(px - 3, py - 1, 6, 2, "#56526A") end
  end
  -- 速度計
  local kmh = math.floor(G.speed / MAX * 260)
  local cx, cy = 300, 640
  circle(cx, cy, 98, "#6A6E7E")   -- 金属のふち
  circle(cx, cy, 94, "#3A3E4C")
  circle(cx, cy, 90, "#14141C")
  circle(cx, cy, 84, "#1E2232")
  set_alpha(0.08); circle(cx - 20, cy - 30, 50, "white"); set_alpha(1)
  for k = 0, 13 do
    local a = math.rad(150 + k * 240 / 13)
    line(cx + math.cos(a) * 70, cy + math.sin(a) * 70, cx + math.cos(a) * 80, cy + math.sin(a) * 80, k >= 11 and "#FF6B6B" or "#C8D0E0", 3)
  end
  local a = math.rad(150 + (kmh / 260) * 240)
  line(cx, cy, cx + math.cos(a) * 72, cy + math.sin(a) * 72, "#FF5A3C", 5)
  circle(cx, cy, 9, "#C8D0E0")
  text(tostring(kmh), cx - text_width(tostring(kmh), 30) / 2, cy + 22, 30, "white")
  text("km/h", cx - text_width("km/h", 16) / 2, cy + 54, 16, "#8890A8")
  -- 右の画面: 順位・周回・タイム
  local rx, ry = W - 420, 588
  rect(rx - 8, ry - 8, 316, 132, "#1A1A22"); rect(rx - 6, ry - 6, 312, 2, "#4A4A56")
  rect(rx, ry, 300, 116, "#0E1A24")
  for k = 0, 116, 4 do set_alpha(0.12); rect(rx, ry + k, 300, 1, "#9FF0FF") end   -- 画面の走査線
  set_alpha(1)
  rect_line(rx, ry, 300, 116, "#3E6A7A", 2)
  text(G.place .. "/8", rx + 16, ry + 6, 52, G.place == 1 and "#FFD54F" or "#9FF0FF")
  local lap = math.min(LAPS, G.laps + 1)
  text("LAP " .. lap .. "/" .. LAPS, rx + 150, ry + 12, 26, "#9FF0FF")
  text(fmt(G.total or G.t), rx + 150, ry + 46, 26, "#E8F8FF")
  text("BEST " .. fmt(G.best_lap), rx + 16, ry + 84, 20, "#6FA8B8")
  -- ハンドル
  local rot = G.steer * 70 + (G.shake > 0 and math.sin(time() * 60) * 3 or 0)
  image("images/wheel.png", W / 2 - 160, 520, 1, rot)
end

local function rbox(x, y, w, h, r, col)
  rect(x + r, y, w - r * 2, h, col)
  rect(x, y + r, r, h - r * 2, col); rect(x + w - r, y + r, r, h - r * 2, col)
  circle(x + r, y + r, r, col); circle(x + w - r, y + r, r, col)
  circle(x + r, y + h - r, r, col); circle(x + w - r, y + h - r, r, col)
end

local function result()
  local t = math.min(1, G.result_t / 0.4)
  local w, h = 600, 340
  local x, y = width() / 2 - w / 2, 130 + (1 - t) * 50
  set_alpha(t * 0.6); rect(0, 0, width(), height(), "#0B0F24"); set_alpha(t)
  local p = G.final_place
  local win = p == 1
  if win then   -- 紙ふぶき
    local cols = { "#FFD54F", "#E53935", "#4FC3F7", "#66BB6A", "#FFFFFF" }
    for i = 1, 60 do
      local fx = (i * 97 + math.sin(G.result_t * 2 + i) * 30) % width()
      local fy = ((i * 53) % 420 - 200 + G.result_t * (90 + (i * 37 % 7) * 25)) % (height() + 40) - 20
      local a = G.result_t * (2 + i % 4) + i
      local ca, sa = math.cos(a), math.sin(a)
      local hw, hh = 6, 3 * math.abs(math.cos(G.result_t * 5 + i)) + 1
      polygon({ fx - ca * hw + sa * hh, fy - sa * hw - ca * hh, fx + ca * hw + sa * hh, fy + sa * hw - ca * hh,
                fx + ca * hw - sa * hh, fy + sa * hw + ca * hh, fx - ca * hw - sa * hh, fy - sa * hw + ca * hh }, cols[i % 5 + 1])
    end
  end
  rbox(x + 8, y + 12, w, h, 18, "#05070F")
  rbox(x - 4, y - 4, w + 8, h + 8, 22, win and "#FFD54F" or "#F4F6FA")
  rbox(x, y, w, h, 18, "#161B33")
  -- 見出しのリボン
  local head = win and tr("優勝!") or tr("{1}位でゴール", p)
  local hw = text_width(head, 50) + 80
  local rx, ry, rh = x + w / 2 - hw / 2, y - 34, 68
  local main, back = win and "#E53935" or "#3949AB", win and "#B71C1C" or "#283593"
  for _, sd in ipairs({ -1, 1 }) do
    local ex = sd < 0 and rx - 44 or rx + hw + 44
    local ix = sd < 0 and rx + 10 or rx + hw - 10
    polygon({ ix, ry + 12, ex, ry + 12, ex + sd * -16, ry + 12 + rh / 2, ex, ry + 12 + rh, ix, ry + 12 + rh }, back)
  end
  rect(rx, ry, hw, rh, main); rect(rx, ry + rh - 4, hw, 4, back)
  text(head, x + w / 2 - text_width(head, 50) / 2, ry + 8, 50, win and "#FFE14D" or "white", "#7A1010")
  -- タイム
  rbox(x + 40, y + 62, w - 80, 70, 12, "#222A4C")
  text(tr("タイム"), x + 64, y + 82, 28, "#B0BEC5")
  local ts = fmt(G.total)
  text(ts, x + w - 64 - text_width(ts, 44), y + 72, 44, "white")
  local function row(label, val, new, yy)
    local s = label .. "  " .. fmt(val)
    text(s, x + 64, yy, 26, new and "#FFE45C" or "#B0BEC5")
    if new then rbox(x + 76 + text_width(s, 26), yy, 70, 30, 15, "#E53935"); text("NEW", x + 88 + text_width(s, 26), yy + 3, 22, "white") end
  end
  row(tr("ベストラップ"), G.best_lap, G.new_lap, y + 156)
  row(tr("ベストタイム"), G.best_total, G.new_total, y + 196)
  if G.result_t > 0.8 then
    local s1, s2 = tr("Enter タイトルへ"), tr("R もう一度")
    local bw1, bw2 = text_width(s1, 24) + 40, text_width(s2, 24) + 40
    local bx = x + w / 2 - (bw1 + bw2 + 20) / 2
    rbox(bx, y + h - 70, bw1, 42, 21, "#E53935"); text(s1, bx + 20, y + h - 62, 24, "white")
    rbox(bx + bw1 + 20, y + h - 70, bw2, 42, 21, "#3949AB"); text(s2, bx + bw1 + 40, y + h - 62, 24, "white")
  end
  set_alpha(1)
end

function draw()
  local sx, sy = 0, 0
  sky()
  Road.draw(G.pos, G.x, G.cars)
  if G.shake > 0 then
    -- 揺れは画面の上に細い帯を重ねて表す
    rect(0, 0, width(), 4, "#00000040")
  end
  if G.state == "title" then
    local W, H = width(), height()
    -- 上だけ暗くして文字を読みやすく (下の道や車はくすませない)
    for i = 0, 9 do set_alpha(0.42 - i * 0.04); rect(0, i * 32, W, 32, "#140E28") end
    set_alpha(1)
    -- ロゴの後ろの、ななめの速さの帯
    local logo = tr("ハヤテドライブ")
    local lw = text_width(logo, 110)
    local lx = W / 2 - lw / 2
    local sl = 26
    polygon({ lx - 60 + sl, 104, lx + lw + 40 + sl, 104, lx + lw + 40, 210, lx - 60, 210 }, "#C0392B")
    polygon({ lx - 40 + sl, 112, lx + lw + 20 + sl, 112, lx + lw + 20, 202, lx - 40, 202 }, "#E8573A")
    -- 帯の下に濃い赤の板をもう1枚 (厚み) と、上のふちの明るい線
    polygon({ lx - 60 + sl + 8, 210, lx + lw + 40 + 8, 210, lx + lw + 40 + 2, 222, lx - 60 + 2, 222 }, "#7A1A14")
    line(lx - 40 + sl, 113, lx + lw + 20 + sl, 113, "#FF9A70", 3)
    -- 速さの線: 帯の左右のはしから出る、先細りの3本 (長さをそろえて流れる)
    for k = 0, 2 do
      local yy = 132 + k * 26
      local ox = (time() * 500 + k * 90) % 180
      local L = 150 - ox * 0.5
      local ax = lx - 60 + sl * (1 - (yy - 104) / 106) - 12 - ox
      polygon({ ax, yy - 3, ax, yy + 3, ax - L, yy }, "#FFD54F")
      local bx = lx + lw + 40 + sl * (1 - (yy - 104) / 106) + 12 + ox
      polygon({ bx, yy - 3, bx, yy + 3, bx + L, yy }, "#FFD54F")
    end
    text(logo, W / 2 - lw / 2 + 6, 102, 110, "#5A1410")
    ctext(logo, 96, 110, "#FFE45C", "#7A1A10")
    -- 説明の 2 行は うす暗い板の上に (2 行目が奥の車に重なって読みにくかった)
    -- 説明の 2 行は板を置かず、太めの暗いふちで背景の上に直接
    local function otext(s, y, size, col)
      local x = W / 2 - text_width(s, size) / 2
      for dx = -2, 2, 2 do for dy = -2, 2, 2 do if dx ~= 0 or dy ~= 0 then text(s, x + dx, y + dy, size, "#1A1030") end end end
      text(s, x + 1, y + 3, size, "#1A1030")
      text(s, x, y, size, col)
    end
    otext(tr("運転席から見る、ゆうやけ海岸線の3周レース"), 236, 30, "white")
    otext(tr("8台中いちばん後ろからスタート。全員ぬいて1位をめざそう"), 280, 24, "#FFE6C8")
    -- 下の帯: 道の絵が終わる所を夕焼け色のふちでしめて、操作の説明をまとめる
    for i = 0, 7 do rect(0, 572 + i * 3, W, 3, { 20, 16, 34, 30 + i * 28 }) end
    rect(0, 596, W, H - 596, "#141022")
    rect(0, 596, W, 3, "#FF8A50")
    rect(0, 599, W, 1, "#FFD54F80")
    if math.floor(time() * 2) % 2 == 0 then ctext(tr("Enter / スペース でスタート"), 612, 34, "#FFFFFF", "#7A2A1A") end
    ctext(tr("↑ / Z / A アクセル   ↓ / X / B ブレーキ   ← → ハンドル   P 一時停止"), 660, 20, "#D8D8EC")
    local s = tr("ベストラップ {1}    ベストタイム {2}", fmt(G.best_lap), fmt(G.best_total))
    ctext(s, 688, 20, "#FFD9A0")
    text("ver 1.2", W - text_width("ver 1.2", 18) - 16, H - 18 - 12, 18, "#9A90B8")   -- このゲームの版 (project.lua の version と同じにする)
    language_button(24, 24, 18, "#FFE6C8", "#140E28")   -- 言語の切りかえ (押すと次の言語)
    return
  end
  dashboard()
  -- スタートの信号: 3, 2, 1 で赤が1つずつともり、GO! で3つとも緑に
  local lit, green = 0, false
  if G.state == "count" then lit = 4 - math.ceil(G.count) end
  if G.go_t then lit, green = 3, true end
  if lit > 0 then
    local W = width()
    local bx, by = W / 2 - 96, 104
    rect(W / 2 - 4, 88, 8, 18, "#14141C")
    rect(bx + 4, by + 4, 192, 64, "#00000060")
    rect(bx, by, 192, 64, "#1A1A22"); rect_line(bx, by, 192, 64, "#44444F", 2)
    for k = 1, 3 do
      local cx, cy = bx + 36 + (k - 1) * 60, by + 32
      local on = k <= lit
      local col = on and (green and "#5CFF7A" or "#FF3B30") or "#3A1A1E"
      circle(cx, cy, 22, "#0C0C10")
      if on then set_alpha(0.3); circle(cx, cy, 21, col); set_alpha(1) end
      circle(cx, cy, 18, col)
      if on then set_alpha(0.5); circle(cx - 6, cy - 6, 6, "white"); set_alpha(1) end
    end
  end
  if G.state == "count" then
    local n = math.ceil(G.count)
    if n >= 1 and n <= 3 then
      local f = G.count - math.floor(G.count)
      -- 出た瞬間に 1.3 倍から 1.0 倍へ。黒い太ぶちと、下にずらした濃い赤の影
      local pop = 1 + math.max(0, f - 0.75) * 1.2
      local size = math.floor(170 * pop)
      local s = tostring(n)
      local x, y = width() / 2 - text_width(s, size) / 2, 250 - size / 2
      text(s, x + 2, y + 8, size, "#5A0E0A")
      for dx = -4, 4, 2 do for dy = -4, 4, 2 do if dx * dx + dy * dy >= 8 then text(s, x + dx, y + dy, size, "#120A0A") end end end
      text(s, x, y, size, "#FFFFFF", "#E53935")
    end
  end
  if G.go_t then
    set_alpha(math.min(1, G.go_t * 2))
    ctext("GO!", 185, 150, "#FFE45C", "#E53935")
    set_alpha(1)
  end
  if G.msg and G.msg_t > 0 and G.state == "race" then ctext(G.msg, 150, 44, "white", "#1E3A8A") end
  if G.off and G.state == "race" then ctext(tr("コースアウト!"), 420, 30, "#FF8A80") end
  if G.state == "finish" then ctext("FINISH!", 140, 120, "white", "#1E88E5") end
  if G.state == "pause" then
    rect(0, 0, width(), height(), "#00000090")
    ctext(tr("一時停止"), 260, 64, "white")
    ctext(tr("P: つづける    Esc: タイトルへ"), 350, 28, "#E0E0E0")
  end
  if G.state == "result" then result() end
end
