-- 操縦席から見るフライトシューティング (3D のサンプル)
-- ↑ ↓ で機首を下げる・上げる / ← → でかたむけて曲がる / W S で速さ / スペースで撃つ
local SIZE, CELLS = 1400, 40          -- 地面の広さと 分けるマスの数
local STEP = SIZE / CELLS
local ground = {}                     -- 前もって作った三角形 {x1,y1,z1, x2,y2,z2, x3,y3,z3, 色}
local me = { x = 0, y = 120, z = 300, yaw = 0, pitch = 0, roll = 0, speed = 60 }
local bullets, drones, booms = {}, {}, {}
local score, cool, crashed, t = 0, 0, false, 0

-- 地面の高さ (波を重ねた山と谷。0 より下は海)
local function height_at(x, z)
  return 38 * math.sin(x * 0.006) * math.cos(z * 0.005) + 22 * math.sin(x * 0.017 + 1) * math.sin(z * 0.013)
         + 10 * math.cos((x + z) * 0.03) - 4
end
local function ground_color(h)
  if h < 0 then return "#2E86C1" elseif h < 12 then return "#7CB342" elseif h < 35 then return "#558B2F"
  elseif h < 52 then return "#8D6E63" else return "#F5F5F5" end
end

local function spawn_drone()
  local a = random() * math.pi * 2
  drones[#drones + 1] = { cx = math.cos(a) * 350, cz = math.sin(a) * 350, y = 90 + random(0, 80),
                          r = 60 + random(0, 80), a = random() * 6, spin = (random(0, 1) * 2 - 1) * 0.5, hp = 2, hit = 0 }
  local d = drones[#drones]
  d.x, d.z = d.cx + math.cos(d.a) * d.r, d.cz + math.sin(d.a) * d.r   -- 出てすぐ弾が当たっても位置がある
end

function start()
  for i = 0, CELLS - 1 do
    for j = 0, CELLS - 1 do
      local x0, z0 = -SIZE / 2 + i * STEP, -SIZE / 2 + j * STEP
      local x1, z1 = x0 + STEP, z0 + STEP
      local a, b, c, d = height_at(x0, z0), height_at(x1, z0), height_at(x1, z1), height_at(x0, z1)
      local sa, sb, sc, sd = math.max(a, 0), math.max(b, 0), math.max(c, 0), math.max(d, 0)   -- 海は平らに
      ground[#ground + 1] = { x0, sa, z0, x1, sb, z0, x1, sc, z1, ground_color((a + b + c) / 3) }
      ground[#ground + 1] = { x0, sa, z0, x1, sc, z1, x0, sd, z1, ground_color((a + c + d) / 3) }
    end
  end
  for _ = 1, 8 do spawn_drone() end
end

function update(dt)
  t = t + dt
  if crashed then
    if key_pressed("r") then change_scene("main") end
    return
  end
  -- 操縦: ロール (かたむき) で曲がり、ピッチで上下する
  local roll_in = ((key("right") and 1 or 0) - (key("left") and 1 or 0))
  local pitch_in = ((key("down") and 1 or 0) - (key("up") and 1 or 0))   -- ↓ で機首を上げる (操縦桿と同じ)
  me.roll = me.roll + (roll_in * 70 - me.roll * 0.8) * dt
  me.roll = math.max(-75, math.min(75, me.roll))
  me.pitch = math.max(-60, math.min(60, me.pitch + pitch_in * 45 * dt))
  me.yaw = me.yaw + math.sin(math.rad(me.roll)) * 55 * dt
  if key("w") then me.speed = math.min(110, me.speed + 30 * dt) end
  if key("s") then me.speed = math.max(30, me.speed - 30 * dt) end
  local fx, fy, fz = forward_3d(me.yaw, me.pitch)
  me.x, me.y, me.z = me.x + fx * me.speed * dt, me.y + fy * me.speed * dt, me.z + fz * me.speed * dt
  -- 広場の外に出たら 自動で戻る向きに
  if math.abs(me.x) > SIZE / 2 - 50 or math.abs(me.z) > SIZE / 2 - 50 then
    local want = math.deg(math.atan(-me.x, me.z))
    local diff = (want - me.yaw + 540) % 360 - 180
    me.yaw = me.yaw + diff * dt
  end
  if me.y < math.max(height_at(me.x, me.z), 0) + 2 then crashed = true; shake(20, 0.6) end
  me.y = math.min(me.y, 400)
  -- 撃つ
  cool = cool - dt
  if key("space") and cool <= 0 then
    cool = 0.12
    local rx, rz = right_3d(me.yaw)
    for _, s in ipairs({ -1, 1 }) do
      bullets[#bullets + 1] = { x = me.x + rx * s * 2, y = me.y - 1, z = me.z + rz * s * 2,
                                dx = fx, dy = fy, dz = fz, life = 1.5 }
    end
  end
  for i = #bullets, 1, -1 do
    local b = bullets[i]
    local v = me.speed + 220
    b.x, b.y, b.z, b.life = b.x + b.dx * v * dt, b.y + b.dy * v * dt, b.z + b.dz * v * dt, b.life - dt
    local gone = b.life <= 0
    for _, d in ipairs(drones) do
      if not gone and hit_sphere(b.x, b.y, b.z, 0.6, d.x, d.y, d.z, 5) then
        gone, d.hp, d.hit = true, d.hp - 1, 0.1
      end
    end
    if gone then table.remove(bullets, i) end
  end
  for i = #drones, 1, -1 do
    local d = drones[i]
    d.a = d.a + d.spin * dt
    d.x, d.z = d.cx + math.cos(d.a) * d.r, d.cz + math.sin(d.a) * d.r
    d.hit = math.max(0, d.hit - dt)
    if d.hp <= 0 then
      booms[#booms + 1] = { x = d.x, y = d.y, z = d.z, t = 0 }
      table.remove(drones, i)
      score = score + 100
      spawn_drone()
    end
  end
  for i = #booms, 1, -1 do booms[i].t = booms[i].t + dt; if booms[i].t > 0.8 then table.remove(booms, i) end end
end

function draw()
  begin_3d{ x = me.x, y = me.y, z = me.z, yaw = me.yaw, pitch = me.pitch, roll = me.roll,
            fov = 70, far = 1500, sky = { "#3F7FCF", "#DCEEFA", "#9BB8A0" }, fog = { "#DCEEFA", 250, 900 } }
  for _, g in ipairs(ground) do
    triangle_3d(g[1], g[2], g[3], g[4], g[5], g[6], g[7], g[8], g[9], g[10])
  end
  for _, d in ipairs(drones) do
    local c = d.hit > 0 and "#FFFFFF" or "#E53935"
    sphere(d.x, d.y, d.z, 3, c)
    cube(d.x, d.y, d.z, 12, 0.6, 2, "#37474F", math.deg(d.a))
    cylinder(d.x, d.y + 3.5, d.z, 0.4, 2, "#FFC107", 0)
  end
  for _, b in ipairs(bullets) do
    line_3d(b.x, b.y, b.z, b.x - b.dx * 6, b.y - b.dy * 6, b.z - b.dz * 6, "#FFEB3B")
  end
  for _, e in ipairs(booms) do
    sphere(e.x, e.y, e.z, 3 + e.t * 22, e.t < 0.3 and "#FFF59D" or "#FF7043")
  end
  end_3d()
end

function draw_ui()
  local w, h = width(), height()
  -- 敵の場所に 印 (to_screen_3d で 3D の位置を画面の位置にする)
  for _, d in ipairs(drones) do
    local sx, sy = to_screen_3d(d.x, d.y, d.z)
    if sx and sx > 0 and sx < w and sy > 0 and sy < h then
      rect_line(sx - 18, sy - 18, 36, 36, "#FF5252", 2)
    end
  end
  -- 照準
  circle_line(w / 2, h / 2, 22, "#B2FF59", 2)
  rect(w / 2 - 2, h / 2 - 2, 4, 4, "#B2FF59")
  -- 操縦席の枠 (polygon)
  polygon({ 0, h, 0, h - 150, 260, h - 110, 420, h - 60, 860, h - 60, 1020, h - 110, w, h - 150, w, h }, "#263238")
  polygon({ 0, 0, 120, 0, 0, 260 }, "#263238")
  polygon({ w, 0, w - 120, 0, w, 260 }, "#263238")
  text(string.format("SPEED %3d   ALT %4d   SCORE %d", math.floor(me.speed * 3.6), math.floor(me.y), score), 440, h - 50, 28, "#B2FF59")
  if crashed then
    rect(0, h / 2 - 70, w, 140, "#000000AA")
    local s = "墜落…   R でもう一度"
    text(s, w / 2 - text_width(s, 44) / 2, h / 2 - 22, 44, "white")
  elseif t < 4 then
    local s = "↑↓ 機首  ← → かたむけて曲がる  W S 速さ  スペース 撃つ"
    text(s, w / 2 - text_width(s, 28) / 2, 30, 28, "white", "black")
  end
end
