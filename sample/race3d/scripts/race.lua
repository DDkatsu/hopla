-- 一人称視点のレース (3D のサンプル)
-- ↑ / W でアクセル、↓ / S でブレーキ、← → / A D でハンドル。3周したらゴール
local ROAD_W = 14          -- 道の幅 (メートル)
local N = 240              -- コースの点の数
local LAPS = 3
local track = {}           -- コースの真ん中の点 {x, z}
local car = { x = 0, z = 0, yaw = 0, speed = 0, idx = 1, lap = 0, half = false }
local rivals = {}
local trees = {}
local t, best, finished = 0, nil, false
local steer_view = 0

-- コースの形 (ぐるっと一周する曲線)
local function course(a)
  return 150 * math.cos(a) + 40 * math.cos(2 * a), 100 * math.sin(a) + 25 * math.sin(3 * a)
end

-- 一番近いコースの点 (前回の近くだけ探す)
local function nearest(x, z, from)
  local best_i, best_d = from, math.huge
  for k = -12, 12 do
    local i = (from - 1 + k) % N + 1
    local p = track[i]
    local d = (p.x - x) ^ 2 + (p.z - z) ^ 2
    if d < best_d then best_i, best_d = i, d end
  end
  return best_i, math.sqrt(best_d)
end

function start()
  for i = 1, N do
    local x, z = course((i - 1) / N * math.pi * 2 + math.pi * 0.42)   -- まっすぐな所からスタート
    track[i] = { x = x, z = z }
  end
  -- 点ごとの横向き (道の端を作るため)
  for i = 1, N do
    local a, b = track[(i - 2) % N + 1], track[i % N + 1]
    local dx, dz = b.x - a.x, b.z - a.z
    local len = math.sqrt(dx * dx + dz * dz)
    track[i].nx, track[i].nz = -dz / len, dx / len
    track[i].yaw = math.deg(math.atan(dx, -dz))
  end
  car.x, car.z, car.yaw = track[1].x, track[1].z, track[1].yaw
  -- ライバルの車 3台
  local colors = { "#E53935", "#FDD835", "#43A047" }
  for k = 1, 3 do
    rivals[k] = { pos = 1 + k * 6, side = (k % 2 == 0) and 3 or -3, speed = 24 + k * 2.2, color = colors[k] }
  end
  -- コースの外に木を置く
  for i = 1, N, 4 do
    for _, s in ipairs({ -1, 1 }) do
      local p = track[i]
      local d = ROAD_W / 2 + 6 + random(0, 30)
      if random(0, 10) < 6 then trees[#trees + 1] = { x = p.x + p.nx * d * s, z = p.z + p.nz * d * s, h = 5 + random(0, 4) } end
    end
  end
end

function update(dt)
  if finished then
    if key_pressed("r") then change_scene("main") end
    return
  end
  t = t + dt
  local accel = (key("up") or key("w")) and 1 or 0
  local brake = (key("down") or key("s")) and 1 or 0
  local steer = ((key("right") or key("d")) and 1 or 0) - ((key("left") or key("a")) and 1 or 0)
  -- 速さ: アクセル・ブレーキ・空気の抵抗
  car.speed = car.speed + (accel * 22 - brake * 40) * dt - car.speed * 0.25 * dt
  local i, off = nearest(car.x, car.z, car.idx)
  if off > ROAD_W / 2 then car.speed = car.speed - car.speed * 1.6 * dt end   -- 草の上は遅くなる
  if car.speed < -8 then car.speed = -8 end
  -- ハンドル: 速いほど よく曲がる (止まっていると曲がらない)
  local turn = math.min(math.abs(car.speed) / 12, 1)
  car.yaw = car.yaw + steer * 75 * turn * dt * (car.speed >= 0 and 1 or -1)
  steer_view = steer_view + (steer - steer_view) * math.min(1, dt * 8)
  local fx, _, fz = forward_3d(car.yaw, 0)
  car.x = car.x + fx * car.speed * dt
  car.z = car.z + fz * car.speed * dt
  -- 周回: 半分を過ぎてからスタートの線に戻ったら 1周
  if i > N * 0.45 and i < N * 0.55 then car.half = true end
  if car.half and car.idx > N * 0.9 and i < N * 0.1 then
    car.lap, car.half = car.lap + 1, false
    if car.lap >= LAPS then finished = true; best = t end
  end
  car.idx = i
  for _, r in ipairs(rivals) do r.pos = (r.pos - 1 + r.speed * dt / ((150 + 100) * math.pi * 2 / N)) % N + 1 end
end

local function road_point(i, s)   -- i 番目の点の、真ん中から s メートル横
  local p = track[(i - 1) % N + 1]
  return p.x + p.nx * s, p.z + p.nz * s
end

local function draw_car(x, z, yaw, color)
  cube(x, 0.55, z, 2, 0.8, 4, color, yaw)
  cube(x, 1.2, z, 1.7, 0.6, 2, "#263238", yaw)
  local fx, _, fz = forward_3d(yaw, 0)
  local rx, rz = right_3d(yaw)
  for _, w in ipairs({ { 1, 1.3 }, { -1, 1.3 }, { 1, -1.3 }, { -1, -1.3 } }) do
    cube(x + rx * w[1] + fx * w[2], 0.35, z + rz * w[1] + fz * w[2], 0.4, 0.7, 0.7, "#111111", yaw)
  end
end

function draw()
  local bump = math.sin(t * 30) * 0.02 * math.min(math.abs(car.speed) / 30, 1)
  begin_3d{
    x = car.x, y = 1.15 + bump, z = car.z, yaw = car.yaw, pitch = -2, roll = -steer_view * 1.5,
    fov = 68 + math.min(math.abs(car.speed), 40) * 0.25, far = 600,
    sky = { "#4A90D9", "#D8ECF7", "#6E9E54" },
    fog = { "#D8ECF7", 60, 380 },
  }
  plane(0, 0, 0, 600, 480, "#6EAA4E", "#66A048", 20)   -- 草 (チェック模様で速さが分かる)
  for i = 1, N do
    local ax, az = road_point(i, -ROAD_W / 2)
    local bx, bz = road_point(i, ROAD_W / 2)
    local cx, cz = road_point(i + 1, ROAD_W / 2)
    local dx, dz = road_point(i + 1, -ROAD_W / 2)
    local col = (i % 2 == 0) and "#5B6168" or "#555A61"
    triangle_3d(ax, 0.02, az, bx, 0.02, bz, cx, 0.02, cz, col)
    triangle_3d(ax, 0.02, az, cx, 0.02, cz, dx, 0.02, dz, col)
    -- 縁石 (赤白)
    local curb = (math.floor(i / 2) % 2 == 0) and "#E53935" or "#FFFFFF"
    for _, s in ipairs({ -1, 1 }) do
      local e1x, e1z = road_point(i, s * ROAD_W / 2)
      local e2x, e2z = road_point(i, s * (ROAD_W / 2 + 1))
      local e3x, e3z = road_point(i + 1, s * (ROAD_W / 2 + 1))
      local e4x, e4z = road_point(i + 1, s * ROAD_W / 2)
      triangle_3d(e1x, 0.05, e1z, e2x, 0.05, e2z, e3x, 0.05, e3z, curb)
      triangle_3d(e1x, 0.05, e1z, e3x, 0.05, e3z, e4x, 0.05, e4z, curb)
    end
  end
  -- スタートの線 (白黒のチェック)
  for k = 0, 6 do
    for row = 0, 1 do
      local s0, s1 = -ROAD_W / 2 + k * ROAD_W / 7, -ROAD_W / 2 + (k + 1) * ROAD_W / 7
      local p, q = track[1], track[2]
      local f0, f1 = row * 0.5, row * 0.5 + 0.5
      local function at(s, f)
        local len = math.sqrt((q.x - p.x) ^ 2 + (q.z - p.z) ^ 2)
        return p.x + p.nx * s + (q.x - p.x) / len * f, p.z + p.nz * s + (q.z - p.z) / len * f
      end
      local ax, az = at(s0, f0); local bx, bz = at(s1, f0); local cx, cz = at(s1, f1); local dx, dz = at(s0, f1)
      local col = ((k + row) % 2 == 0) and "#FFFFFF" or "#222222"
      triangle_3d(ax, 0.04, az, bx, 0.04, bz, cx, 0.04, cz, col)
      triangle_3d(ax, 0.04, az, cx, 0.04, cz, dx, 0.04, dz, col)
    end
  end
  -- スタートのゲート
  local lx, lz = road_point(1, -ROAD_W / 2 - 1)
  local rx, rz = road_point(1, ROAD_W / 2 + 1)
  cube(lx, 3, lz, 0.6, 6, 0.6, "#ECEFF1")
  cube(rx, 3, rz, 0.6, 6, 0.6, "#ECEFF1")
  cube((lx + rx) / 2, 6.2, (lz + rz) / 2, ROAD_W + 3, 1, 0.6, "#0092B8", track[1].yaw + 90)
  for _, tr in ipairs(trees) do
    cylinder(tr.x, 1, tr.z, 0.35, 2, "#795548")
    cylinder(tr.x, 2 + tr.h / 2, tr.z, 2.2, tr.h, "#2E7D32", 0)
  end
  for _, r in ipairs(rivals) do
    local i = math.floor(r.pos)
    local x, z = road_point(i, r.side)
    draw_car(x, z, track[i].yaw, r.color)
  end
  end_3d()
end

function draw_ui()
  local w, h = width(), height()
  -- ハンドル (polygon と triangle で描く)
  local cx, cy, r = w / 2, h + 40, 230
  local a = math.rad(steer_view * 40)
  local pts = {}
  for k = 0, 23 do
    local ang = k / 24 * math.pi * 2
    pts[#pts + 1] = cx + math.cos(ang) * r
    pts[#pts + 1] = cy + math.sin(ang) * r
  end
  polygon_line(pts, "#1C1F24", 26)
  local function rot(x, y) return cx + x * math.cos(a) - y * math.sin(a), cy + x * math.sin(a) + y * math.cos(a) end
  local x1, y1 = rot(-r, -60); local x2, y2 = rot(r, -60); local x3, y3 = rot(r, -30); local x4, y4 = rot(-r, -30)
  polygon({ x1, y1, x2, y2, x3, y3, x4, y4 }, "#1C1F24")
  local tx, ty = rot(0, -r)
  local bx1, by1 = rot(-14, -r + 4); local bx2, by2 = rot(14, -r + 4)
  triangle(tx, ty - 8, bx1, by1, bx2, by2, "#E53935")
  -- メーター
  rect(24, 24, 330, 120, "#000000AA")
  text(string.format("%3d km/h", math.floor(math.abs(car.speed) * 3.6)), 40, 34, 44, "white")
  text(string.format("LAP %d / %d    %.1f s", math.min(car.lap + 1, LAPS), LAPS, t), 40, 92, 28, "#B2EBF2")
  if finished then
    rect(0, h / 2 - 80, w, 160, "#000000AA")
    local s = string.format("ゴール!  %.2f 秒   (R でもう一度)", best)
    text(s, w / 2 - text_width(s, 48) / 2, h / 2 - 24, 48, "white")
  elseif t < 3 then
    local s = "↑ アクセル  ↓ ブレーキ  ← → ハンドル"
    text(s, w / 2 - text_width(s, 32) / 2, 40, 32, "white", "black")
  end
end
