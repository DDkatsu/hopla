-- レース本体: 車の動き、CPU、周回、コースの描画
local T = require("scripts.track")
local AUTOPILOT = false   -- テスト用: true でプレイヤーの車も自動で走る

local R, trk
local VMAX = 540
local bump_cd = 0

local CARS = {
  { img = "images/car_red.png",    name = "あなた", ai = false, skill = 1.0 },
  { img = "images/car_blue.png",   name = "ソラ",   ai = true,  skill = 0.97, lane = -35 },
  { img = "images/car_green.png",  name = "カゼ",   ai = true,  skill = 0.94, lane = 30 },
  { img = "images/car_yellow.png", name = "ヒナタ", ai = true,  skill = 0.91, lane = 0 },
}

local function wrap(a)
  while a > math.pi do a = a - 2 * math.pi end
  while a < -math.pi do a = a + 2 * math.pi end
  return a
end

local function clamp(v, a, b) return math.max(a, math.min(b, v)) end

function start()
  local ci = (_G.tsumuji and _G.tsumuji.course) or 1
  trk = T.build(ci)
  R = { tr = trk, ci = ci, state = "count", count = 3.99, t = 0, cars = {}, order = {},
        best_lap = load_save("best_lap_" .. ci), best_total = load_save("best_total_" .. ci),
        new_lap = false, new_total = false, after = 0 }
  _G.race = R
  -- スタートの並び (線のうしろに 2列)
  for i, d in ipairs(CARS) do
    local back = 4 + (i - 1) * 3
    local idx = (trk.N - back) % trk.N + 1
    local p = trk.s[idx]
    local side = (i % 2 == 1) and -1 or 1
    local c = {
      x = p.x + p.nx * side * trk.W * 0.22, y = p.y + p.ny * side * trk.W * 0.22,
      h = math.atan(p.dx, -p.dy), vx = 0, vy = 0, fwd = 0,
      img = d.img, name = tr(d.name), ai = d.ai or AUTOPILOT, skill = d.skill, lane = d.lane or 0,
      player = (i == 1), idx = idx, prog = idx - trk.N - 1, laps = 0, lap_t = 0, lap_times = {},
      boost = 0, off = false, done = false, time = nil, place = i, dust = 0,
    }
    R.cars[i] = c
  end
  R.player = R.cars[1]
  local p = R.player
  camera.x, camera.y = p.x, p.y
  camera.zoom = 1
  fade_in(0.4)
end

-- ===== 車の動き =====
local function drive(c, dt, throttle, steer)
  local fx, fy = math.sin(c.h), -math.cos(c.h)
  local rx, ry = math.cos(c.h), math.sin(c.h)
  local fwd = c.vx * fx + c.vy * fy
  local lat = c.vx * rx + c.vy * ry
  local vmax = VMAX * c.skill * (c.off and 0.42 or 1) + (c.boost > 0 and 230 or 0)
  if throttle > 0 then
    if fwd < vmax then fwd = fwd + (c.off and 260 or 400) * throttle * dt end
  elseif throttle < 0 then
    if fwd > 0 then fwd = fwd - 750 * dt * -throttle else fwd = math.max(-160, fwd - 260 * dt) end
  else
    fwd = fwd - fwd * 0.6 * dt
  end
  if fwd > vmax then fwd = fwd - (fwd - vmax) * 2.5 * dt end
  if c.boost > 0 then fwd = math.max(fwd, VMAX * 0.9) end
  lat = lat * math.exp(-(c.off and 5 or 7.5) * dt)
  local turn = 2.7 * clamp(math.abs(fwd) / 220, 0, 1) * (fwd >= 0 and 1 or -1)
  c.h = c.h + steer * turn * dt
  fx, fy = math.sin(c.h), -math.cos(c.h)
  rx, ry = math.cos(c.h), math.sin(c.h)
  c.vx, c.vy = fx * fwd + rx * lat, fy * fwd + ry * lat
  c.fwd, c.lat = fwd, lat
  c.x, c.y = c.x + c.vx * dt, c.y + c.vy * dt
  -- コースのずっと外には出られない
  c.x = clamp(c.x, trk.minx - 450, trk.maxx + 450)
  c.y = clamp(c.y, trk.miny - 450, trk.maxy + 450)
end

local function ai_input(c)
  local N = trk.N
  local spd = math.max(c.fwd or 0, 0)
  local look = 4 + math.floor(spd / 70)
  local t = trk.s[(c.idx - 1 + look) % N + 1]
  local lane = c.lane * (1 - math.min(1, t.curve * 1.6))
  local tx, ty = t.x + t.nx * lane, t.y + t.ny * lane
  local want = math.atan(tx - c.x, -(ty - c.y))
  local diff = wrap(want - c.h)
  local steer = clamp(diff * 3.2, -1, 1)
  -- 先のカーブを見て速さを決める
  local curve = 0
  for k = 0, 14, 2 do curve = math.max(curve, trk.s[(c.idx - 1 + k + math.floor(spd / 90)) % N + 1].curve) end
  local skill = c.skill
  if not c.player then
    local gap = c.prog - R.player.prog
    if gap > 50 then skill = skill * 0.95 elseif gap < -60 then skill = skill * 1.05 end
  end
  local target = VMAX * skill * (1 - math.min(0.5, curve * 0.75))
  local throttle = 1
  if spd > target + 25 then throttle = -0.6 elseif spd > target then throttle = 0 end
  if math.abs(diff) > 1.2 then throttle = 0.4 end
  return throttle, steer
end

local function finish(c)
  c.done = true
  c.time = R.t
  R.order[#R.order + 1] = c
  if c.player then
    R.state = "finish"
    R.after = 0
    stop_music()
    sound("sounds/finish.wav", 0.8)
    if not R.best_total or R.t < R.best_total then
      R.best_total = R.t; R.new_total = true
      save("best_total_" .. R.ci, R.t)
    end
    particles(c.x, c.y, "confetti")
  end
end

local function lap_check(c)
  while c.prog >= (c.laps + 1) * trk.N do
    c.laps = c.laps + 1
    local lt = R.t - c.lap_t
    c.lap_t = R.t
    c.lap_times[#c.lap_times + 1] = lt
    if c.player then
      if not R.best_lap or lt < R.best_lap then
        R.best_lap = lt; R.new_lap = true
        save("best_lap_" .. R.ci, lt)
        if c.laps < T.LAPS then float_text(tr("ベストラップ!"), c.x, c.y - 50, "#FFE45C", 34) end
      end
      if c.laps < T.LAPS then
        sound("sounds/lap.wav", 0.7)
        if c.laps == T.LAPS - 1 then float_text(tr("ファイナルラップ!"), c.x, c.y - 90, "white", 38) end
      end
    end
    if c.laps >= T.LAPS and not c.done then finish(c) end
  end
end

local function step_car(c, dt)
  local throttle, steer = 0, 0
  if R.state ~= "count" and R.state ~= "pause" then
    if c.ai or c.done then
      throttle, steer = ai_input(c)
      if c.done and c.player then throttle = math.min(throttle, 0.3) end
    else
      if key("up") or key("z") or key("space") then throttle = 1 end   -- space = 画面の A ボタン
      if key("down") or key("x") or key("enter") then throttle = -1 end   -- enter = 画面の B ボタン
      if key("left") then steer = steer - 1 end
      if key("right") then steer = steer + 1 end
    end
  end
  if R.state == "count" or R.state == "pause" then throttle, steer = 0, 0 end
  c.boost = math.max(0, c.boost - dt)
  drive(c, dt, throttle, steer)
  local old = c.idx
  local idx, d = T.nearest(trk, c.x, c.y, c.idx)
  c.idx = idx
  local delta = idx - old
  if delta > trk.N / 2 then delta = delta - trk.N elseif delta < -trk.N / 2 then delta = delta + trk.N end
  c.prog = c.prog + delta
  c.off = d > trk.half + 4
  -- つむじ板 (ブースト)
  for _, b in ipairs(trk.boosts) do
    local p = trk.s[b]
    if (p.x - c.x) ^ 2 + (p.y - c.y) ^ 2 < 46 ^ 2 and c.boost < 0.9 then
      c.boost = 1.1
      if c.player then sound("sounds/boost.wav", 0.6); shake(4, 0.2) end
    end
  end
  if c.off and math.abs(c.fwd) > 120 then
    c.dust = c.dust - dt
    if c.dust <= 0 then
      c.dust = 0.06
      particles(c.x, c.y, "dust", trk.def.deco == "beach" and "#E0C98A" or "#8B6B3E", 2)
    end
  end
  if not c.done then lap_check(c) end
end

local function collide(dt)
  local cars = R.cars
  for i = 1, #cars do
    for j = i + 1, #cars do
      local a, b = cars[i], cars[j]
      local dx, dy = b.x - a.x, b.y - a.y
      local d2 = dx * dx + dy * dy
      if d2 < 34 * 34 and d2 > 0.01 then
        local d = math.sqrt(d2)
        local nx, ny = dx / d, dy / d
        local push = (34 - d) / 2
        a.x, a.y = a.x - nx * push, a.y - ny * push
        b.x, b.y = b.x + nx * push, b.y + ny * push
        local rv = (b.vx - a.vx) * nx + (b.vy - a.vy) * ny
        if rv < 0 then
          local imp = -rv * 0.8
          a.vx, a.vy = a.vx - nx * imp / 2, a.vy - ny * imp / 2
          b.vx, b.vy = b.vx + nx * imp / 2, b.vy + ny * imp / 2
          if (a.player or b.player) and bump_cd <= 0 and imp > 60 then
            sound("sounds/bump.wav", 0.5); bump_cd = 0.3
            particles(a.x + nx * 17, a.y + ny * 17, "hit")
          end
        end
      end
    end
  end
end

local function rank()
  local list = {}
  for _, c in ipairs(R.cars) do list[#list + 1] = c end
  table.sort(list, function(a, b)
    if a.done and b.done then return a.time < b.time end
    if a.done ~= b.done then return a.done end
    return a.prog > b.prog
  end)
  for i, c in ipairs(list) do c.place = i end
  R.ranking = list
end

function update(dt)
  dt = math.min(dt, 1 / 30)
  bump_cd = bump_cd - dt
  if R.state == "pause" then
    if key_pressed("p") then R.state = "race"; music("sounds/bgm.ogg", 0.35) end
    if key_pressed("escape") then fade_out(0.4, function() change_scene("title") end) end
    return
  end
  if R.state == "count" then
    local before = math.ceil(R.count)
    R.count = R.count - dt
    local now = math.ceil(R.count)
    if now ~= before and now >= 1 and now <= 3 then sound("sounds/beep.wav", 0.6) end
    if R.count <= 0 then
      R.state = "race"
      R.go_t = 1
      sound("sounds/go.wav", 0.7)
      music("sounds/bgm.ogg", 0.35)
    end
  elseif R.state == "race" then
    R.t = R.t + dt
    if R.go_t then R.go_t = R.go_t - dt; if R.go_t <= 0 then R.go_t = nil end end
    if key_pressed("p") or key_pressed("escape") then R.state = "pause"; stop_music() end
  elseif R.state == "finish" then
    R.t = R.t + dt
    R.after = R.after + dt
    if R.after > 2.5 then
      R.state = "result"
      R.result_t = 0
      -- まだ走っている CPU は、今の場所で順位を決める
    end
  elseif R.state == "result" then
    R.t = R.t + dt
    R.result_t = R.result_t + dt
    if R.result_t > 0.8 then
      if key_pressed("enter") or key_pressed("space") then fade_out(0.4, function() change_scene("title") end) end
      if key_pressed("r") then fade_out(0.4, function() change_scene("race") end) end
    end
  end
  for _, c in ipairs(R.cars) do step_car(c, dt) end
  collide(dt)
  rank()
  -- カメラは少し先を映す
  local p = R.player
  local tx, ty = p.x + p.vx * 0.35, p.y + p.vy * 0.35
  camera.x = camera.x + (tx - camera.x) * math.min(1, dt * 5)
  camera.y = camera.y + (ty - camera.y) * math.min(1, dt * 5)
end

-- ===== 描画 =====
local function view()
  local w, h = width() / (camera.zoom or 1), height() / (camera.zoom or 1)
  return camera.x - w / 2, camera.y - h / 2, w, h
end

local function draw_deco(d)
  local x, y, s = d.x, d.y, d.s
  if d.kind == "tree" then
    circle(x + 6, y + 10, 34 * s, "#00000030")
    circle(x, y, 34 * s, d.c == 1 and "#2E7D32" or (d.c == 2 and "#388E3C" or "#43A047"))
    circle(x - 9 * s, y - 10 * s, 16 * s, "#66BB6A")
  elseif d.kind == "flower" then
    local cols = { "#FFF176", "#F48FB1", "#FFFFFF" }
    for k = 0, 4 do
      local a = k * 1.2566
      circle(x + math.cos(a) * 6 * s, y + math.sin(a) * 6 * s, 5 * s, cols[d.c])
    end
    circle(x, y, 4 * s, "#FF8F00")
  elseif d.kind == "rock" then
    circle(x + 3, y + 4, 18 * s, "#00000028")
    circle(x, y, 18 * s, "#9E9E9E")
    circle(x - 5 * s, y - 5 * s, 8 * s, "#BDBDBD")
  elseif d.kind == "palm" then
    -- ヤシ: 先のとがった葉を6枚。影→濃い葉→明るい葉の順に重ねる
    local function leaf(a, len, wd, col, dx, dy)
      local cx, cy = math.cos(a), math.sin(a)
      local px, py = -cy, cx
      polygon({ x + dx, y + dy,
        x + dx + cx * len * 0.5 + px * wd, y + dy + cy * len * 0.5 + py * wd,
        x + dx + cx * len, y + dy + cy * len,
        x + dx + cx * len * 0.5 - px * wd, y + dy + cy * len * 0.5 - py * wd }, col)
    end
    for k = 0, 5 do leaf(k * 1.047 + d.c, 46 * s, 11 * s, "#00000022", 10, 14) end
    for k = 0, 5 do leaf(k * 1.047 + d.c, 46 * s, 11 * s, "#1F7A45", 0, 0) end
    for k = 0, 5 do
      local a = k * 1.047 + d.c
      leaf(a + 0.08, 40 * s, 5 * s, "#3FA864", 0, 0)
      line(x, y, x + math.cos(a) * 42 * s, y + math.sin(a) * 42 * s, "#17603A", 2)
    end
    circle(x, y, 10 * s, "#8D6E63"); circle(x - 3 * s, y - 3 * s, 4 * s, "#A98B78")
  elseif d.kind == "pool" then
    -- 潮だまり: ぬれた砂のふち → 浅い水 → 深い水。形は丸を3つ重ねて いびつに
    local B = { { 0, 0, 1 }, { 34, 12, 0.7 }, { -26, 18, 0.62 } }
    local function blob(r, col) for _, b in ipairs(B) do circle(x + b[1] * s, y + b[2] * s, r * b[3] * s, col) end end
    blob(66, "#D4BC80")
    blob(56, "#7FD3F0")
    blob(42, "#3FB4E6")
    local w = 0.5 + 0.5 * math.sin(time() * 2 + x * 0.01)
    set_alpha(0.5 + 0.4 * w)
    circle(x - 16 * s, y - 16 * s, 9 * s, "#BFEAFA"); circle(x - 12 * s, y - 12 * s, 9 * s, "#3FB4E6")   -- 水面の光 (細い三日月)
    set_alpha(1)
  elseif d.kind == "shell" then
    circle(x, y, 7 * s, d.c == 1 and "#FFCCBC" or "#FFF3E0")
    circle(x, y, 3 * s, "#FFAB91")
  end
end

local function draw_car(c)
  local sc = 1.9
  local deg = math.deg(c.h)
  local w, h = 20 * sc, 34 * sc
  image(c.img, c.x - w / 2 + 4, c.y - h / 2 + 6, sc, deg, "#00000055")
  if c.boost > 0 then
    local fx, fy = math.sin(c.h), -math.cos(c.h)
    for k = 1, 3 do
      circle(c.x - fx * (26 + k * 9), c.y - fy * (26 + k * 9), 9 - k * 2, k == 1 and "#FFF59D" or "#FFB74D")
    end
  end
  image(c.img, c.x - w / 2, c.y - h / 2, sc, deg)
  if c.player then
    -- 自分の車の目印: 上に黄色い ▼
    local by = c.y - 52 + math.sin(time() * 6) * 3
    triangle(c.x - 16, by - 18, c.x + 16, by - 18, c.x, by + 4, "#1A1A2E")
    triangle(c.x - 12, by - 15, c.x + 12, by - 15, c.x, by, "#FFE14D")
  end
end

function draw()
  local vx, vy, vw, vh = view()
  rect(vx - 20, vy - 20, vw + 40, vh + 40, trk.def.ground)
  -- 芝刈りのしま (浜は波の跡): 世界に固定した ななめの帯を1本おきに明るく
  local band = 140
  local stripe = trk.def.ground_stripe or "#78C966"
  local k0 = math.floor((vx + vy) / band) - 1
  local k1 = math.floor((vx + vw + vy + vh) / band) + 1
  for k = k0, k1 do
    if k % 2 == 0 then
      local d0, d1 = k * band, (k + 1) * band   -- x + y が d0〜d1 の帯
      polygon({ d0 - vy + 20, vy - 20, d1 - vy + 20, vy - 20, d1 - (vy + vh) - 20, vy + vh + 20, d0 - (vy + vh) - 20, vy + vh + 20 }, stripe)
    end
  end
  -- 地面の模様
  local g = 160
  for gx = math.floor(vx / g) * g, vx + vw, g do
    for gy = math.floor(vy / g) * g, vy + vh, g do
      local hsh = (math.floor(gx / g) * 73856093 ~ math.floor(gy / g) * 19349663) % 7
      circle(gx + 40 + hsh * 12, gy + 60 + hsh * 7, 10 + hsh, trk.def.ground_dot)
    end
  end
  local s, N, W = trk.s, trk.N, trk.W
  local m = W + 40
  local function vis(p) return p.x > vx - m and p.x < vx + vw + m and p.y > vy - m and p.y < vy + vh + m end
  -- 道のまわりの地面のかげ (道が地面から浮いて見えないように)
  for k = 1, N do
    local a, b = s[k], s[k % N + 1]
    if vis(a) or vis(b) then
      line(a.x, a.y, b.x, b.y, "#00000022", W + 46)
    end
  end
  -- 道
  for k = 1, N do
    local a, b = s[k], s[k % N + 1]
    if vis(a) or vis(b) then
      line(a.x, a.y, b.x, b.y, "#5C6068", W)
      circle(a.x, a.y, W / 2, "#5C6068")
    end
  end
  -- 舗装の模様: まんなかは少し明るく、走る線にうすいタイヤの跡、ところどころに小石の粒
  for k = 1, N do
    local a, b = s[k], s[k % N + 1]
    if vis(a) or vis(b) then
      line(a.x, a.y, b.x, b.y, "#62666E", W * 0.5)
      for _, o in ipairs({ -0.16, 0.16 }) do
        line(a.x + a.nx * W * o, a.y + a.ny * W * o, b.x + b.nx * W * o, b.y + b.ny * W * o, "#53575E", 4)
      end
      local hs = (k * 2654435761) % 97
      for q = 0, 2 do
        local o = ((hs * (q + 3)) % 80) / 100 - 0.4
        local t2 = ((hs * (q + 7)) % 100) / 100
        local px, py = a.x + (b.x - a.x) * t2 + a.nx * W * o, a.y + (b.y - a.y) * t2 + a.ny * W * o
        circle(px, py, 2, q == 0 and "#73777F" or "#52565D")
      end
    end
  end
  -- 縁石: 道の向きに直角な短冊を、中心線にそって赤白交互に (左右とも)
  local function strip(a, b, o1, o2, col)
    polygon({ a.x + a.nx * o1, a.y + a.ny * o1, b.x + b.nx * o1, b.y + b.ny * o1,
              b.x + b.nx * o2, b.y + b.ny * o2, a.x + a.nx * o2, a.y + a.ny * o2 }, col)
  end
  for k = 1, N do
    local a, b = s[k], s[k % N + 1]
    if vis(a) or vis(b) then
      local col = (math.floor((k - 1) / 2) % 2 == 0) and "#E53935" or "#F5F5F5"
      for _, sg in ipairs({ 1, -1 }) do
        strip(a, b, sg * (W / 2 - 6), sg * (W / 2 + 11), col)
        strip(a, b, sg * (W / 2 - 8), sg * (W / 2 - 6), "#3E4048")   -- 道との段差の線
      end
    end
  end
  -- 真ん中の点線
  for k = 1, N, 4 do
    local a, b = s[k], s[(k) % N + 1]
    if vis(a) then line(a.x, a.y, b.x, b.y, "#C9CCD1", 4) end
  end
  -- スタートライン (チェッカー)
  local p = s[1]
  if vis(p) then
    local sq = 12
    local n = math.floor(W / sq)
    for row = 0, 1 do
      for k = 0, n - 1 do
        local off = -W / 2 + k * sq
        local cx = p.x + p.nx * off + p.dx * (row * sq - sq)
        local cy = p.y + p.ny * off + p.dy * (row * sq - sq)
        if (k + row) % 2 == 0 then rect(cx - sq / 2, cy - sq / 2, sq, sq, "#111111")
        else rect(cx - sq / 2, cy - sq / 2, sq, sq, "#FFFFFF") end
      end
    end
  end
  -- つむじ板
  for _, b in ipairs(trk.boosts) do
    local q = s[b]
    if vis(q) then
      local pulse = 0.5 + 0.5 * math.sin(time() * 8)
      circle(q.x, q.y, 40, "#00000040")
      circle(q.x, q.y, 36, pulse > 0.5 and "#FFB300" or "#FF8F00")
      image("images/arrow.png", q.x - 24, q.y - 24, 3, math.deg(math.atan(q.dx, -q.dy)))
    end
  end
  -- 飾り
  for _, d in ipairs(trk.deco) do
    if d.x > vx - 80 and d.x < vx + vw + 80 and d.y > vy - 80 and d.y < vy + vh + 80 then draw_deco(d) end
  end
  -- 車 (プレイヤーを最後に)
  for _, c in ipairs(R.cars) do if not c.player then draw_car(c) end end
  draw_car(R.player)
end
