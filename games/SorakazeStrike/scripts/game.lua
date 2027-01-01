-- そらかぜストライク: 操縦席から見る 3D フライトシューティング
-- 島の上を飛び、3つの波の敵をたおして、最後に空中要塞をこわす
local AUTOPILOT = false     -- テスト用: true で自動で飛んで撃つ

local SIZE, CELLS = 2600, 36
local STEP = SIZE / CELLS
local ground = {}
local clouds = {}
local rings = {}
local G = {}

local ISLANDS = {
  { 0, -300, 260, 90 }, { 600, 400, 200, 70 }, { -650, 350, 240, 110 }, { -500, -700, 180, 60 },
  { 750, -600, 220, 95 }, { 100, 800, 160, 50 }, { -900, -150, 150, 55 }, { 950, 100, 140, 45 },
}

local function height_at(x, z)
  local h = -18
  for _, is in ipairs(ISLANDS) do
    local dx, dz = x - is[1], z - is[2]
    h = h + is[4] * math.exp(-(dx * dx + dz * dz) / (is[3] * is[3]))
  end
  h = h + 6 * math.sin(x * 0.02) * math.cos(z * 0.017)
  return h
end

local function ground_color(h, i, j)
  local alt = (i + j) % 2 == 0
  if h < 0 then return alt and "#2B7FC0" or "#2A78B6"
  elseif h < 5 then return "#E8D9A0"
  elseif h < 30 then return alt and "#6DB34A" or "#64A844"
  elseif h < 60 then return alt and "#4E8E36" or "#478531"
  elseif h < 80 then return "#8D7A62" else return "#F2F2F2" end
end

local function clamp(v, a, b) return math.max(a, math.min(b, v)) end
local function len3(x, y, z) return math.sqrt(x * x + y * y + z * z) end
local function norm3(x, y, z) local l = len3(x, y, z); if l < 1e-6 then return 0, 0, -1 end return x / l, y / l, z / l end
local function yaw_of(vx, vz) return math.deg(math.atan(vx, -vz)) end

local function build_world()
  for i = 0, CELLS - 1 do
    for j = 0, CELLS - 1 do
      local x0, z0 = -SIZE / 2 + i * STEP, -SIZE / 2 + j * STEP
      local x1, z1 = x0 + STEP, z0 + STEP
      local a, b, c, d = height_at(x0, z0), height_at(x1, z0), height_at(x1, z1), height_at(x0, z1)
      local sa, sb, sc, sd = math.max(a, 0), math.max(b, 0), math.max(c, 0), math.max(d, 0)
      ground[#ground + 1] = { x0, sa, z0, x1, sb, z0, x1, sc, z1, ground_color((a + b + c) / 3, i, j) }
      ground[#ground + 1] = { x0, sa, z0, x1, sc, z1, x0, sd, z1, ground_color((a + c + d) / 3, i, j + 1) }
    end
  end
  for k = 1, 22 do
    local cx, cz = random(-1100, 1100), random(-1100, 1100)
    local cy = random(170, 260)
    -- 雲は絵 (billboard)。いつもこちらを向くので、下から見ても白いまま
    clouds[k] = { cx, cy, cz, random(46, 72), random(1, 3) }
  end
  local spots = { { 0, 120, -300 }, { 600, 110, 400 }, { -650, 160, 350 }, { 300, 90, -50 }, { -300, 100, -500 }, { 750, 150, -600 } }
  for _, s in ipairs(spots) do rings[#rings + 1] = { x = s[1], y = s[2], z = s[3], r = 22, cool = 0 } end
end

local function say(s, t) G.msg, G.msg_t = s, t or 2.5 end

-- ===== 敵 =====
local function add_drone()
  local a = random() * math.pi * 2
  local r = random(250, 650)
  table.insert(G.enemies, { kind = "drone", cx = math.cos(a) * r, cz = math.sin(a) * r, y = random(80, 200),
    orbit = random(50, 120), a = random() * 6, spin = (random(0, 1) * 2 - 1) * 0.45, hp = 2, hit = 0, cool = random(20, 40) / 10, rad = 7, score = 100 })
  local e = G.enemies[#G.enemies]
  e.x, e.z = e.cx + math.cos(e.a) * e.orbit, e.cz + math.sin(e.a) * e.orbit
end

local function add_fighter()
  local a = random() * math.pi * 2
  local e = { kind = "fighter", x = math.cos(a) * 900, y = random(120, 220), z = math.sin(a) * 900, hp = 3, hit = 0,
    cool = random(20, 35) / 10, rad = 8, score = 250, vx = 0, vy = 0, vz = 0, away = 0 }
  e.vx, e.vy, e.vz = norm3(-e.x, 0, -e.z)
  table.insert(G.enemies, e)
end

local function add_boss()
  local boss = { kind = "core", x = 0, y = 230, z = -420, hp = 24, hit = 0, cool = 99, rad = 22, score = 3000, a = 0, locked = true }
  table.insert(G.enemies, boss)
  for k = 1, 4 do
    table.insert(G.enemies, { kind = "turret", boss = boss, k = k, x = 0, y = 0, z = 0, hp = 6, hit = 0, cool = 1 + k * 0.5, rad = 9, score = 500 })
  end
  G.boss = boss
end

local function start_wave(n)
  G.wave = n
  if n == 1 then for _ = 1, 6 do add_drone() end; say(tr("WAVE 1  ドローンを全部たおせ!"))
  elseif n == 2 then for _ = 1, 5 do add_drone() end; for _ = 1, 3 do add_fighter() end; say(tr("WAVE 2  戦闘機が来るぞ!"))
  else
    for _ = 1, 2 do add_fighter() end
    add_boss()
    say(tr("WAVE 3  空中要塞が接近! まず砲台を4つこわせ"), 3.5)
    music("sounds/boss.ogg", 0.35)
  end
  sound("sounds/wave.wav", 0.7)
end

local function reset(state)
  G = { state = state, x = 0, y = 150, z = 600, yaw = 0, pitch = 0, roll = 0, speed = 70, hp = 100,
        bullets = {}, missiles = {}, shots = {}, booms = {}, enemies = {}, score = 0, t = 0, cool = 0,
        mcool = 0, hurt = 0, msg = nil, msg_t = 0, wave = 0, lock = nil, lock_t = 0, wave_wait = 0,
        best = load_save("best_score") }
  for _, r in ipairs(rings) do r.cool = 0 end
  if state == "play" then start_wave(1); music("sounds/bgm.ogg", 0.35) end
end

function start()
  build_world()
  reset("title")
  music("sounds/bgm.ogg", 0.25)
end

local function boom(x, y, z, big)
  table.insert(G.booms, { x = x, y = y, z = z, t = 0, big = big or 1 })
  sound("sounds/boom.wav", big and big > 1 and 0.8 or 0.5)
end

local function hurt(n)
  if G.state ~= "play" then return end
  G.hp = G.hp - n
  G.hurt = 0.4
  shake(8, 0.25)
  sound("sounds/hurt.wav", 0.6)
  if G.hp <= 0 then
    G.hp = 0
    G.state = "over"; G.over_t = 0
    boom(G.x, G.y - 4, G.z, 2)
    stop_music()
    sound("sounds/over.wav", 0.7)
  end
end

local function enemy_fire(e, sp, dmg)
  local dx, dy, dz = norm3(G.x - e.x, G.y - e.y, G.z - e.z)
  -- 少し先を狙う
  local fx, fy, fz = forward_3d(G.yaw, G.pitch)
  local d = len3(G.x - e.x, G.y - e.y, G.z - e.z)
  local lead = d / sp * 0.6
  dx, dy, dz = norm3(G.x + fx * G.speed * lead - e.x, G.y + fy * G.speed * lead - e.y, G.z + fz * G.speed * lead - e.z)
  table.insert(G.shots, { x = e.x, y = e.y, z = e.z, dx = dx * sp, dy = dy * sp, dz = dz * sp, life = 6, dmg = dmg })
  if d < 500 then sound("sounds/enemy.wav", 0.3) end
end

local function update_enemies(dt)
  for i = #G.enemies, 1, -1 do
    local e = G.enemies[i]
    e.hit = math.max(0, e.hit - dt)
    if e.kind == "drone" then
      e.a = e.a + e.spin * dt
      e.x, e.z = e.cx + math.cos(e.a) * e.orbit, e.cz + math.sin(e.a) * e.orbit
    elseif e.kind == "fighter" then
      local tx, ty, tz = G.x - e.x, G.y - e.y, G.z - e.z
      local d = len3(tx, ty, tz)
      if d < 60 then e.away = 2.5 end
      if e.away > 0 then e.away = e.away - dt; tx, ty, tz = -tx + e.vz * 200, 40, -tz - e.vx * 200 end
      local wx, wy, wz = norm3(tx, ty, tz)
      local k = math.min(1, 1.3 * dt)
      e.vx, e.vy, e.vz = norm3(e.vx + (wx - e.vx) * k, e.vy + (wy - e.vy) * k, e.vz + (wz - e.vz) * k)
      e.x, e.y, e.z = e.x + e.vx * 75 * dt, e.y + e.vy * 75 * dt, e.z + e.vz * 75 * dt
      e.y = math.max(e.y, math.max(height_at(e.x, e.z), 0) + 40)
    elseif e.kind == "core" then
      e.a = e.a + dt * 0.12
      e.x, e.z = math.sin(e.a) * 420, -math.cos(e.a) * 420
      local alive = 0
      for _, o in ipairs(G.enemies) do if o.kind == "turret" then alive = alive + 1 end end
      if e.locked and alive == 0 then e.locked = false; say(tr("砲台全滅! 赤く光るコアを撃て!"), 3) end
    elseif e.kind == "turret" then
      local b = e.boss
      local ang = b.a * 2 + e.k * math.pi / 2
      e.x, e.y, e.z = b.x + math.cos(ang) * 40, b.y - 4, b.z + math.sin(ang) * 40
    end
    -- 撃つ
    e.cool = e.cool - dt
    local d = len3(G.x - e.x, G.y - e.y, G.z - e.z)
    if e.cool <= 0 and G.state == "play" then
      if e.kind == "drone" then e.cool = random(28, 45) / 10; if d < 450 then enemy_fire(e, 95, 8) end
      elseif e.kind == "fighter" then e.cool = random(18, 30) / 10; if d < 500 then enemy_fire(e, 130, 10) end
      elseif e.kind == "turret" then e.cool = random(22, 34) / 10; if d < 650 then enemy_fire(e, 110, 9) end
      else e.cool = 99 end
    end
  end
  for i = #G.shots, 1, -1 do
    local s = G.shots[i]
    s.x, s.y, s.z, s.life = s.x + s.dx * dt, s.y + s.dy * dt, s.z + s.dz * dt, s.life - dt
    local gone = s.life <= 0
    if not gone and hit_sphere(s.x, s.y, s.z, 1.5, G.x, G.y, G.z, 4) then hurt(s.dmg); gone = true end
    if gone then table.remove(G.shots, i) end
  end
end

local function kill(e)
  for i, o in ipairs(G.enemies) do if o == e then table.remove(G.enemies, i); break end end
  G.score = G.score + e.score
  boom(e.x, e.y, e.z, e.kind == "core" and 4 or (e.kind == "turret" and 1.6 or 1))
  float_text("+" .. e.score, width() / 2 + 90, height() / 2 - 120, "#FFFFFF", 34)
  if G.lock == e then G.lock = nil end
  if e.kind == "core" then
    -- 残りもまとめて落ちる
    for k = #G.enemies, 1, -1 do local o = G.enemies[k]; boom(o.x, o.y, o.z, 1); table.remove(G.enemies, k) end
  end
end

local function damage(e, n)
  if e.kind == "core" and e.locked then e.hit = 0.05; sound("sounds/hit.wav", 0.2); return end
  e.hp = e.hp - n
  e.hit = 0.12
  sound("sounds/hit.wav", 0.35)
  if e.hp <= 0 then kill(e) end
end

-- 前にいる敵をロックオン
local function find_lock()
  local fx, fy, fz = forward_3d(G.yaw, G.pitch)
  local best, bs
  for _, e in ipairs(G.enemies) do
    if not (e.kind == "core" and e.locked) then
      local dx, dy, dz = e.x - G.x, e.y - G.y, e.z - G.z
      local d = len3(dx, dy, dz)
      if d < 800 then
        local dot = (dx * fx + dy * fy + dz * fz) / d
        if dot > 0.95 then
          local s = d * (2 - dot)
          if not bs or s < bs then best, bs = e, s end
        end
      end
    end
  end
  return best
end

local function controls(dt)
  local roll_in, pitch_in, fire, missile, faster, slower = 0, 0, false, false, false, false
  if AUTOPILOT then
    -- いちばん近い敵へ向かい、正面に来たら撃つ
    local tgt, td
    for _, e in ipairs(G.enemies) do
      if not (e.kind == "core" and e.locked) then
        local d = len3(e.x - G.x, e.y - G.y, e.z - G.z)
        if not td or d < td then tgt, td = e, d end
      end
    end
    local want_yaw, want_pitch = G.yaw, 0
    if tgt then
      local dx, dy, dz = tgt.x - G.x, tgt.y - G.y, tgt.z - G.z
      if td < 90 then dx, dz = -dx, -dz end
      want_yaw = yaw_of(dx, dz)
      want_pitch = math.deg(math.atan(dy, math.sqrt(dx * dx + dz * dz)))
    end
    local gh = math.max(height_at(G.x, G.z), 0)
    if G.y < gh + 60 then want_pitch = 25 end
    local dy_ = (want_yaw - G.yaw + 540) % 360 - 180
    roll_in = clamp(dy_ / 25, -1, 1)
    pitch_in = clamp((G.pitch - want_pitch) / 10, -1, 1)
    local fx, fy, fz = forward_3d(G.yaw, G.pitch)
    if tgt then
      local dx, dy, dz = norm3(tgt.x - G.x, tgt.y - G.y, tgt.z - G.z)
      if dx * fx + dy * fy + dz * fz > 0.985 and td < 450 then fire = true end
    end
    missile = G.lock ~= nil and G.lock_t > 0.6
  else
    roll_in = (key("right") and 1 or 0) - (key("left") and 1 or 0)
    pitch_in = (key("down") and 1 or 0) - (key("up") and 1 or 0)
    fire = key("space") or key("z")
    missile = key_pressed("x") or key_pressed("c") or key_pressed("enter")   -- enter は画面ボタンの B
    faster, slower = key("w"), key("s")
  end
  G.roll = G.roll + (roll_in * 70 - G.roll * 0.9) * dt
  G.roll = clamp(G.roll, -75, 75)
  G.pitch = clamp(G.pitch - pitch_in * 50 * dt, -60, 60)
  G.yaw = G.yaw + math.sin(math.rad(G.roll)) * 60 * dt
  if faster then G.speed = math.min(130, G.speed + 35 * dt) end
  if slower then G.speed = math.max(40, G.speed - 35 * dt) end
  return fire, missile
end

local function update_play(dt)
  G.t = G.t + dt
  local fire, missile = controls(dt)
  local fx, fy, fz = forward_3d(G.yaw, G.pitch)
  G.x, G.y, G.z = G.x + fx * G.speed * dt, G.y + fy * G.speed * dt, G.z + fz * G.speed * dt
  if math.abs(G.x) > SIZE / 2 - 150 or math.abs(G.z) > SIZE / 2 - 150 then
    local want = yaw_of(-G.x, -G.z)
    G.yaw = G.yaw + ((want - G.yaw + 540) % 360 - 180) * dt * 1.5
    if G.msg_t <= 0 then say(tr("作戦区域の外だ。もどれ!"), 1.5) end
  end
  local gh = math.max(height_at(G.x, G.z), 0)
  if G.y < gh + 3 then
    hurt(30)
    G.y = gh + 25
    G.pitch = 25
    boom(G.x, gh, G.z, 1)
  end
  G.y = math.min(G.y, 480)
  -- 機銃
  G.cool = G.cool - dt
  if fire and G.cool <= 0 then
    G.cool = 0.1
    local rx, rz = right_3d(G.yaw)
    for _, s in ipairs({ -1, 1 }) do
      table.insert(G.bullets, { x = G.x + rx * s * 2.5, y = G.y - 1.2, z = G.z + rz * s * 2.5, dx = fx, dy = fy, dz = fz, life = 1.6 })
    end
    sound("sounds/gun.wav", 0.25)
  end
  -- ロックオンとミサイル
  local l = find_lock()
  if l ~= G.lock then G.lock = l; G.lock_t = 0; if l then sound("sounds/lock.wav", 0.4) end end
  if G.lock then G.lock_t = G.lock_t + dt end
  G.mcool = math.max(0, G.mcool - dt)
  if missile and G.mcool <= 0 then
    G.mcool = 1.6
    table.insert(G.missiles, { x = G.x, y = G.y - 2, z = G.z, vx = fx, vy = fy, vz = fz, target = G.lock, life = 5 })
    sound("sounds/missile.wav", 0.5)
  end
  for i = #G.bullets, 1, -1 do
    local b = G.bullets[i]
    local v = G.speed + 260
    b.x, b.y, b.z, b.life = b.x + b.dx * v * dt, b.y + b.dy * v * dt, b.z + b.dz * v * dt, b.life - dt
    local gone = b.life <= 0 or b.y < math.max(height_at(b.x, b.z), 0)
    if not gone then
      for _, e in ipairs(G.enemies) do
        if hit_sphere(b.x, b.y, b.z, 1, e.x, e.y, e.z, e.rad) then gone = true; damage(e, 1); break end
      end
    end
    if gone then table.remove(G.bullets, i) end
  end
  for i = #G.missiles, 1, -1 do
    local m = G.missiles[i]
    local t = m.target
    local alive = false
    for _, e in ipairs(G.enemies) do if e == t then alive = true end end
    if alive then
      local wx, wy, wz = norm3(t.x - m.x, t.y - m.y, t.z - m.z)
      local k = math.min(1, 4 * dt)
      m.vx, m.vy, m.vz = norm3(m.vx + (wx - m.vx) * k, m.vy + (wy - m.vy) * k, m.vz + (wz - m.vz) * k)
    end
    local v = 230
    m.x, m.y, m.z, m.life = m.x + m.vx * v * dt, m.y + m.vy * v * dt, m.z + m.vz * v * dt, m.life - dt
    local gone = m.life <= 0
    for _, e in ipairs(G.enemies) do
      if not gone and hit_sphere(m.x, m.y, m.z, 2, e.x, e.y, e.z, e.rad + 2) then gone = true; damage(e, 4) end
    end
    if gone then table.remove(G.missiles, i) end
  end
  -- 輪をくぐると回復
  for _, r in ipairs(rings) do
    r.cool = math.max(0, r.cool - dt)
    if r.cool <= 0 and len3(G.x - r.x, G.y - r.y, G.z - r.z) < r.r then
      r.cool = 20
      G.hp = math.min(100, G.hp + 25)
      G.score = G.score + 50
      sound("sounds/ring.wav", 0.6)
      say(tr("リング通過! 修理 +25"), 1.5)
    end
  end
  update_enemies(dt)
  -- 次の波
  if #G.enemies == 0 and G.state == "play" then
    if G.wave >= 3 then
      G.state = "clear"; G.clear_t = 0
      stop_music(); sound("sounds/clear.wav", 0.8)
      G.score = G.score + math.max(0, math.floor(3000 - G.t * 10)) + G.hp * 20
      if not G.best or G.score > G.best then G.best = G.score; G.new_best = true; save("best_score", G.score) end
    else
      G.wave_wait = G.wave_wait + dt
      if G.wave_wait > 2 then G.wave_wait = 0; start_wave(G.wave + 1) end
    end
  end
end

function update(dt)
  dt = math.min(dt, 1 / 30)
  G.hurt = math.max(0, G.hurt - dt)
  if G.msg_t > 0 then G.msg_t = G.msg_t - dt end
  for i = #G.booms, 1, -1 do G.booms[i].t = G.booms[i].t + dt; if G.booms[i].t > 1 then table.remove(G.booms, i) end end
  if G.state == "title" then
    G.t = G.t + dt
    G.yaw = G.yaw + dt * 12
    local fx, _, fz = forward_3d(G.yaw, 0)
    G.x, G.z = -fx * 0 + math.sin(math.rad(G.yaw - 90)) * 500, -math.cos(math.rad(G.yaw - 90)) * 500
    G.y = 170
    G.pitch = -8
    G.roll = -10
    if key_pressed("enter") or key_pressed("space") then
      sound("sounds/wave.wav", 0.5)
      fade_out(0.4, function() reset("play"); fade_in(0.4) end)
      G.state = "leaving"
    end
    return
  end
  if G.state == "leaving" then return end
  if G.state == "pause" then
    if key_pressed("p") then G.state = "play"; music(G.wave >= 3 and "sounds/boss.ogg" or "sounds/bgm.ogg", 0.35) end
    if key_pressed("escape") then fade_out(0.4, function() reset("title"); music("sounds/bgm.ogg", 0.25); fade_in(0.4) end); G.state = "leaving" end
    return
  end
  if G.state == "play" then
    if key_pressed("p") or key_pressed("escape") then G.state = "pause"; stop_music(); return end
    update_play(dt)
  elseif G.state == "over" or G.state == "clear" then
    local k = G.state == "over" and "over_t" or "clear_t"
    G[k] = G[k] + dt
    if G.state == "clear" then
      local fx, fy, fz = forward_3d(G.yaw, G.pitch)
      G.pitch = math.min(20, G.pitch + 10 * dt)
      G.x, G.y, G.z = G.x + fx * G.speed * dt, G.y + fy * G.speed * dt, G.z + fz * G.speed * dt
    end
    if G[k] > 1.5 then
      if key_pressed("enter") or key_pressed("space") then
        fade_out(0.4, function() reset("title"); music("sounds/bgm.ogg", 0.25); fade_in(0.4) end); G.state = "leaving"
      elseif key_pressed("r") then
        fade_out(0.4, function() reset("play"); fade_in(0.4) end); G.state = "leaving"
      end
    end
  end
end

-- ===== 描画 =====
local function draw_enemy(e)
  local hit = e.hit > 0
  if e.kind == "drone" then
    -- 4本の腕の先でプロペラが回る、まるい偵察機
    local body = hit and "#FFFFFF" or "#E8463A"
    sphere(e.x, e.y, e.z, 4, body)
    cylinder(e.x, e.y, e.z, 4.35, 1.4, "#263238", 4.35)
    sphere(e.x, e.y + 2.2, e.z, 2.2, hit and "#FFFFFF" or "#FF8A80")
    local ad = math.deg(e.a)
    cube(e.x, e.y, e.z, 17, 0.9, 1.4, "#37474F", ad + 45)
    cube(e.x, e.y, e.z, 17, 0.9, 1.4, "#37474F", ad - 45)
    for k = 0, 3 do
      local r = math.rad(ad + 45 + k * 90)
      local ax, az = e.x + math.cos(r) * 8.5, e.z - math.sin(r) * 8.5
      cylinder(ax, e.y + 0.4, az, 0.7, 1.6, "#263238")
      cube(ax, e.y + 1.3, az, 7.5, 0.15, 0.9, "#ECEFF1", time() * 1400 + k * 40)
    end
    sphere(e.x, e.y - 3.2, e.z, 1.6, math.floor(time() * 5) % 2 == 0 and "#FFEB3B" or "#FFA000")
  elseif e.kind == "fighter" then
    local yaw = yaw_of(e.vx, e.vz)
    local c = hit and "#FFFFFF" or "#7E57C2"
    local dk = hit and "#FFFFFF" or "#4527A0"
    local fx, fz = math.sin(math.rad(yaw)), -math.cos(math.rad(yaw))
    local rx, rz = -fz, fx
    local function P(f, u, r) return e.x + fx * f + rx * r, e.y + u, e.z + fz * f + rz * r end
    local function tri(a1, a2, a3, col)
      local x1, y1, z1 = P(a1[1], a1[2], a1[3]); local x2, y2, z2 = P(a2[1], a2[2], a2[3]); local x3, y3, z3 = P(a3[1], a3[2], a3[3])
      triangle_3d(x1, y1, z1, x2, y2, z2, x3, y3, z3, col)
      triangle_3d(x1, y1, z1, x3, y3, z3, x2, y2, z2, col)
    end
    cube(e.x, e.y, e.z, 2.4, 1.8, 9, c, yaw)
    -- 機首 (とがった四角すい)
    local n = { 8, 0, 0 }
    tri({ 4.5, 0.9, -1.2 }, { 4.5, 0.9, 1.2 }, n, c)
    tri({ 4.5, -0.9, -1.2 }, { 4.5, -0.9, 1.2 }, n, dk)
    tri({ 4.5, 0.9, -1.2 }, { 4.5, -0.9, -1.2 }, n, dk)
    tri({ 4.5, 0.9, 1.2 }, { 4.5, -0.9, 1.2 }, n, dk)
    -- 後ろに流れた主翼と尾翼
    tri({ 2, 0, 0 }, { -3.5, 0, 8 }, { -4.5, 0, 0 }, c)
    tri({ 2, 0, 0 }, { -3.5, 0, -8 }, { -4.5, 0, 0 }, c)
    tri({ -1, 0.05, 1.2 }, { -3.5, 0.05, 8 }, { -4, 0.05, 6.5 }, "#FFD54F")
    tri({ -1, 0.05, -1.2 }, { -3.5, 0.05, -8 }, { -4, 0.05, -6.5 }, "#FFD54F")
    tri({ -2.5, 0.9, 0 }, { -4.5, 4, 0 }, { -4.6, 0.9, 0 }, dk)
    tri({ -3, 0, 0 }, { -4.6, 0, 3.4 }, { -4.6, 0, -3.4 }, dk)
    sphere(e.x + fx * 2.2, e.y + 1, e.z + fz * 2.2, 1.1, "#81D4FA")
    sphere(e.x - fx * 4.8, e.y, e.z - fz * 4.8, 1.0, math.floor(time() * 10) % 2 == 0 and "#FFB74D" or "#FFF176")
  elseif e.kind == "core" then
    local yaw = math.deg(e.a) + 90
    -- 要塞: 暗い下腹と明るい甲板の2段、ふちに黄色の帯、甲板の上に艦橋とアンテナ
    cube(e.x, e.y + 3, e.z, 116, 4, 24, "#2E3A42", yaw)
    cube(e.x, e.y + 7, e.z, 120, 4, 26, "#6A7C88", yaw)
    local fx0, fz0 = math.sin(math.rad(yaw)), -math.cos(math.rad(yaw))
    local sx0, sz0 = -fz0, fx0
    for s = -1, 1, 2 do
      cube(e.x + sx0 * 13.2 * s, e.y + 9.2, e.z + sz0 * 13.2 * s, 120, 0.6, 0.8, "#FFD54F", yaw)
      cube(e.x + fx0 * 60.5 * s, e.y + 7, e.z + fz0 * 60.5 * s, 1.2, 3, 22, "#FFD54F", yaw)
    end
    cube(e.x, e.y + 14, e.z, 50, 10, 20, "#546E7A", yaw)
    cube(e.x, e.y + 19.2, e.z, 50, 0.6, 20, "#8FA3AF", yaw)
    cube(e.x - fx0 * 8, e.y + 22, e.z - fz0 * 8, 14, 6, 10, "#37474F", yaw)
    cube(e.x - fx0 * 8 + sx0 * 5.1, e.y + 23, e.z - fz0 * 8 + sz0 * 5.1, 8, 1.6, 0.3, "#4FC3F7", yaw)
    cylinder(e.x + fx0 * 16, e.y + 19, e.z + fz0 * 16, 0.5, 12, "#B0BEC5")
    sphere(e.x + fx0 * 16, e.y + 31, e.z + fz0 * 16, 1.2, math.floor(time() * 3) % 2 == 0 and "#FF5252" or "#5C1010")
    cylinder(e.x, e.y - 6, e.z, 30, 10, "#455A64", 18)
    sphere(e.x, e.y - 8, e.z, 14, e.locked and "#5C6BC0" or (hit and "#FFFFFF" or (math.floor(time() * 6) % 2 == 0 and "#FF1744" or "#FF8A80")))
    for s = -1, 1, 2 do
      local fx, fz = math.sin(math.rad(yaw)), -math.cos(math.rad(yaw))
      cylinder(e.x + fx * 62 * s, e.y + 6, e.z + fz * 62 * s, 4, 6, "#90A4AE", 4)
    end
  elseif e.kind == "turret" then
    sphere(e.x, e.y, e.z, 6, hit and "#FFFFFF" or "#FFB300")
    cube(e.x, e.y + 5, e.z, 3, 4, 3, "#37474F", 0)
  end
end

local function draw_world()
  local sky = { "#2F6FC4", "#CFE6FA", "#A8C8B0" }
  local fog = { "#CFE6FA", 350, 1300 }
  if G.state == "over" then sky = { "#4A3A5A", "#D8A890", "#806050" }; fog = { "#D8A890", 300, 1200 } end
  begin_3d{ x = G.x, y = G.y, z = G.z, yaw = G.yaw, pitch = G.pitch, roll = G.roll, fov = 72, far = 1800, sky = sky, fog = fog }
  for _, g in ipairs(ground) do
    triangle_3d(g[1], g[2], g[3], g[4], g[5], g[6], g[7], g[8], g[9], g[10])
  end
  for _, c in ipairs(clouds) do
    billboard("images/cloud" .. c[5] .. ".png", c[1], c[2], c[3], c[4])
  end
  for _, r in ipairs(rings) do
    -- 修理リング: 絵の輪 (いつもこちらを向く)。白い区切りが回り、使った後は灰色
    local fr = math.floor(time() * 8) % 4 + 1   -- コマは 1 から (0 だと絵全体が出る)
    local col = r.cool <= 0 and { 255, 255, 255 } or { 120, 120, 120 }
    billboard("images/ring.png", r.x, r.y, r.z, r.r * 2 + 4, col, fr, 256, 256)
  end
  for _, e in ipairs(G.enemies) do draw_enemy(e) end
  for _, b in ipairs(G.bullets) do
    line_3d(b.x, b.y, b.z, b.x - b.dx * 7, b.y - b.dy * 7, b.z - b.dz * 7, "#FFF176")
  end
  for _, m in ipairs(G.missiles) do
    sphere(m.x, m.y, m.z, 0.9, "#ECEFF1")
    sphere(m.x - m.vx * 3, m.y - m.vy * 3, m.z - m.vz * 3, 1.4, "#FFB74D")
  end
  for _, s in ipairs(G.shots) do
    sphere(s.x, s.y, s.z, 1.8, math.floor(time() * 12) % 2 == 0 and "#FF4081" or "#FFFFFF")
  end
  for _, e in ipairs(G.booms) do
    -- 爆発は絵: 白い光→火の玉→黒ずむ→けむり。小さな玉をずらして重ね、ふくらみを出す
    local fr = math.min(3, math.floor(e.t * 4.5))
    local r = (8 + e.t * 34) * e.big
    local fade = fr == 3 and math.floor(255 * math.max(0, 1 - (e.t - 0.67) * 3)) or 255
    local col = { 255, 255, 255, fade }
    billboard("images/boom.png", e.x, e.y + e.t * 6, e.z, r * 2, col, fr + 1, 128, 128)   -- コマは 1 から
    if e.t > 0.12 then
      local f2 = math.min(3, fr + 1)
      billboard("images/boom.png", e.x + r * 0.45, e.y + r * 0.2 + e.t * 8, e.z, r * 1.2, col, f2 + 1, 128, 128)
      billboard("images/boom.png", e.x - r * 0.4, e.y - r * 0.15 + e.t * 4, e.z + r * 0.3, r * 1.1, col, f2 + 1, 128, 128)
    end
  end
  end_3d()
end

function draw()
  draw_world()
end

local function ctext(s, y, size, col, out)
  text(s, width() / 2 - text_width(s, size) / 2, y, size, col, out or "#0A1A30")
end

local function radar(cx, cy, r)
  circle(cx, cy, r, "#0A2A20C0")
  circle_line(cx, cy, r, "#7CFFB0", 2)
  circle_line(cx, cy, r / 2, "#3A8060", 1)
  local sc = r / 900
  local yr = math.rad(G.yaw)
  for _, e in ipairs(G.enemies) do
    local dx, dz = e.x - G.x, e.z - G.z
    -- 自分の向きを上にする
    local lx = dx * math.cos(yr) + dz * math.sin(yr)
    local lz = -dx * math.sin(yr) + dz * math.cos(yr)
    local px, py = cx + lx * sc, cy + lz * sc
    local d = math.sqrt((px - cx) ^ 2 + (py - cy) ^ 2)
    if d > r - 4 then px, py = cx + (px - cx) / d * (r - 4), cy + (py - cy) / d * (r - 4) end
    local big = e.kind == "core"
    circle(px, py, big and 6 or 3.5, e.kind == "turret" and "#FFB300" or "#FF5252")
  end
  -- 回る走査線と、その後ろに消えていく光
  local sa = time() * 2.2
  for k = 0, 7 do
    local a1 = sa - k * 0.07
    set_alpha(0.5 * (1 - k / 8))
    line(cx, cy, cx + math.sin(a1) * (r - 3), cy - math.cos(a1) * (r - 3), "#7CFFB0", 3)
  end
  set_alpha(1)
  rect(cx - 1, cy - r + 2, 2, 8, "#7CFFB0")   -- 上が機首の向き
  triangle(cx, cy - 7, cx - 5, cy + 5, cx + 5, cy + 5, "#FFFFFF")
end

function draw_ui()
  local w, h = width(), height()
  if G.state == "title" then
    local t = time()
    local function rbox(x, y, bw, bh, r, col)
      rect(x + r, y, bw - r * 2, bh, col); rect(x, y + r, bw, bh - r * 2, col)
      circle(x + r, y + r, r, col); circle(x + bw - r, y + r, r, col)
      circle(x + r, y + bh - r, r, col); circle(x + bw - r, y + bh - r, r, col)
    end
    -- ロゴの後ろに、ななめの帯と風の線
    polygon({ 0, 96, w, 60, w, 236, 0, 272 }, "#0E3A78")
    polygon({ 0, 262, w, 226, w, 236, 0, 272 }, "#FFD54F")
    polygon({ 0, 96, w, 60, w, 68, 0, 104 }, "#FFFFFF")
    for i = 0, 5 do
      local x = (t * 520 + i * 260) % (w + 300) - 300
      local y = 120 + i * 22
      line(x, y - (x / w) * 36, x + 160, y - ((x + 160) / w) * 36, "#5FA8FF", 2)
    end
    -- 小さな機体が帯をよこぎる
    local px = (t * 180) % (w + 200) - 100
    local py = 214 - (px / w) * 36
    polygon({ px + 26, py, px - 14, py - 6, px - 20, py, px - 14, py + 6 }, "#FFFFFF")
    polygon({ px + 2, py, px - 10, py - 22, px - 16, py - 22, px - 8, py }, "#E3F2FD")
    polygon({ px + 2, py, px - 10, py + 22, px - 16, py + 22, px - 8, py }, "#B0C8E0")
    line(px - 24, py, px - 90, py, "#FFFFFF80", 2)
    local logo = tr("そらかぜストライク")
    text(logo, w / 2 - text_width(logo, 96) / 2 + 5, 115, 96, "#061A3A")
    ctext(logo, 110, 96, "#FFFFFF", "#1E5AA8")
    local sub = tr("島々の空を守れ! 3つの波の敵と、空中要塞をたおそう")
    local sw = math.max(720, text_width(sub, 28) + 80)   -- 訳が長い言語でも、板からはみ出さないように
    rbox(w / 2 - sw / 2, 296, sw, 52, 26, "#14305A")
    ctext(sub, 306, 28, "white")
    -- 出撃ボタン
    local bw = text_width(tr("Enter / スペース で出撃"), 36) + 80
    local up = math.floor(t * 2) % 2 == 0 and 0 or 3
    rbox(w / 2 - bw / 2, 388 + 6, bw, 64, 32, "#8A5A00")
    rbox(w / 2 - bw / 2, 388 + up, bw, 64, 32, "#FFC107")
    rbox(w / 2 - bw / 2 + 6, 392 + up, bw - 12, 26, 13, "#FFE082")
    ctext(tr("Enter / スペース で出撃"), 400 + up, 36, "#3A2400", "#FFE9A0")
    -- 操作の板
    rbox(w / 2 - 560, 486, 1120, 96, 18, "#0E2442")
    do   -- 操作の説明は、画面の幅に入る大きさで (言語で長さが変わる)
      local s, z = tr("↑↓ 機首   ← → かたむけて曲がる   W S 速さ   スペース/Z 機銃   X / Enter ミサイル (ロックオン)   P 一時停止"), 20
      while z > 14 and text_width(s, z) > w - 40 do z = z - 1 end
      ctext(s, 502 + (20 - z) / 2, z, "#E3F2FD")
    end
    ctext(tr("金色のリングをくぐると修理できます"), 540, 20, "#FFE082")
    if G.best then rbox(w / 2 - 150, 604, 300, 44, 22, "#0E2442"); ctext(tr("ハイスコア {1}", G.best), 612, 26, "#FFE082") end
    text("ver 1.2", w - text_width("ver 1.2", 18) - 16, h - 18 - 12, 18, "#E3F2FD")   -- このゲームの版 (project.lua の version と同じにする)
    language_button(24, 24, 18, "#E3F2FD", "#0E2442")   -- 言語の切りかえ (押すと次の言語)
    return
  end
  -- 敵の印 (撃墜・完了の画面では、印・修理の札・照準を描かない)
  local playing = G.state == "play" or G.state == "pause"
  for _, e in ipairs(playing and G.enemies or {}) do
    local sx, sy = to_screen_3d(e.x, e.y, e.z)
    if sx and sx > 0 and sx < w and sy > 0 and sy < h then
      local s = e.kind == "core" and 40 or 18
      local col = (e.kind == "core" and e.locked) and "#90A4AE" or "#FF5252"
      if e ~= G.lock then
        -- 角だけのかっこ
        local q = s * 0.5
        for _, c in ipairs({ { -1, -1 }, { 1, -1 }, { -1, 1 }, { 1, 1 } }) do
          local cx, cy = sx + c[1] * s, sy + c[2] * s
          line(cx, cy, cx - c[1] * q, cy, col, 2); line(cx, cy, cx, cy - c[2] * q, col, 2)
        end
      end
      if e == G.lock then
        local k = G.lock_t > 0.6 and "#FFEB3B" or "#FFFFFF"
        local rr = s + 10 + math.max(0, 0.6 - G.lock_t) * 60
        circle_line(sx, sy, rr, k, 3)
        if G.lock_t > 0.6 then text("LOCK", sx + rr + 4, sy - 10, 20, "#FFEB3B", "#000000") end
      end
    end
  end
  for _, r in ipairs(rings) do
    if r.cool <= 0 then
      local sx, sy = to_screen_3d(r.x, r.y, r.z)
      local near = len3(r.x - G.x, r.y - G.y, r.z - G.z) < 700
      local far_c = sx and math.abs(sx - w / 2) + math.abs(sy - h / 2) > 90
      if G.state == "play" and near and far_c and sx > 0 and sx < w and sy > 0 and sy < h - 150 then
        -- リングの上に、金のふちの札と下向きの小さな三角 (どのリングの印か分かるように)
        local ty = sy - 58
        local tw = text_width(tr("+ 修理"), 20) + 24
        rect(sx - tw / 2 - 2, ty - 2, tw + 4, 32, "#FFC107")
        rect(sx - tw / 2, ty, tw, 28, "#14305A")
        triangle(sx - 8, ty + 30, sx + 8, ty + 30, sx, ty + 40, "#FFC107")
        text(tr("+ 修理"), sx - tw / 2 + 12, ty + 3, 20, "#FFE082")
      end
    end
  end
  -- 照準
  if playing then
    circle_line(w / 2, h / 2, 24, "#B2FF59", 2)
    rect(w / 2 - 2, h / 2 - 2, 4, 4, "#B2FF59")
    line(w / 2 - 40, h / 2, w / 2 - 28, h / 2, "#B2FF59", 2)
    line(w / 2 + 28, h / 2, w / 2 + 40, h / 2, "#B2FF59", 2)
  end
  if playing and G.lock and G.mcool <= 0 and G.lock_t > 0.6 then
    local mw = text_width(tr("X でミサイル発射!"), 24) + 40
    rect(w / 2 - mw / 2, h - 186, mw, 36, "#3A2A00"); rect(w / 2 - mw / 2, h - 186, mw, 2, "#FFEB3B")
    ctext(tr("X でミサイル発射!"), h - 182, 24, "#FFEB3B", "#000000")
  end
  -- 水平線のめやす (かたむき)
  local a = math.rad(-G.roll)
  local ox, oy = math.cos(a) * 140, math.sin(a) * 140
  local py = h / 2 + G.pitch * 4
  line(w / 2 - ox, py - oy, w / 2 - ox * 0.45, py - oy * 0.45, "#B2FF5980", 2)
  line(w / 2 + ox * 0.45, py + oy * 0.45, w / 2 + ox, py + oy, "#B2FF5980", 2)
  -- 操縦席のわく (ゆれても空がのぞかないよう、画面の外まで描く)
  local E = 120
  -- 窓の柱: 外の影→本体→内側の光る縁
  polygon({ -E, -E, 160, -E, -E, 330 }, "#141C24")
  polygon({ -E, -E, 140, -E, -E, 300 }, "#2A3844")
  polygon({ -E, -E, 112, -E, -E, 250 }, "#22303A")
  line(140, -E, -E, 300, "#5E7484", 3)
  line(160, -E, -E, 330, "#0C1218", 3)
  polygon({ w + E, -E, w - 160, -E, w + E, 330 }, "#141C24")
  polygon({ w + E, -E, w - 140, -E, w + E, 300 }, "#2A3844")
  polygon({ w + E, -E, w - 112, -E, w + E, 250 }, "#22303A")
  line(w - 140, -E, w + E, 300, "#5E7484", 3)
  line(w - 160, -E, w + E, 330, "#0C1218", 3)
  -- 計器板: 上のふち→本体の段→下ほど暗く
  polygon({ -E, h + E, -E, h - 200, 240, h - 136, w - 240, h - 136, w + E, h - 200, w + E, h + E }, "#151E26")
  polygon({ -E, h + E, -E, h - 190, 244, h - 128, w - 244, h - 128, w + E, h - 190, w + E, h + E }, "#2A3844")
  polygon({ -E, h + E, -E, h - 172, 250, h - 112, w - 250, h - 112, w + E, h - 172, w + E, h + E }, "#22303A")
  line(244, h - 128, w - 244, h - 128, "#6E8696", 2)
  line(-E, h - 190, 244, h - 128, "#6E8696", 2)
  line(w - 244, h - 128, w + E, h - 190, "#6E8696", 2)
  -- 計器の窓 (暗いガラスに細い枠)
  local function pane(x, y, pw, ph)
    rect(x - 2, y - 2, pw + 4, ph + 4, "#0C1218")
    rect(x, y, pw, ph, "#0B1A1A")
    rect(x, y, pw, 2, "#1E3A34")
  end
  pane(28, h - 92, 230, 76)
  pane(278, h - 112, 330, 96)
  pane(628, h - 112, 330, 96)
  for _, sx in ipairs({ 22, 264, 614, 964 }) do circle(sx, h - 12, 3, "#4A5A66") end
  -- 計器
  text("HP", 294, h - 104, 22, "#B2FF59")
  rect(340, h - 102, 220, 20, "#0A1A10")
  local hpc = G.hp > 50 and "#66BB6A" or (G.hp > 25 and "#FFCA28" or "#EF5350")
  rect(340, h - 102, 220 * G.hp / 100, 20, hpc)
  rect(340, h - 102, 220 * G.hp / 100, 4, "#FFFFFF50")
  for i = 1, 9 do rect(340 + i * 22, h - 102, 1, 20, "#0A1A1080") end
  text(string.format("SPD %3d  ALT %4d", math.floor(G.speed * 3.6), math.floor(G.y)), 294, h - 64, 26, "#B2FF59")
  text("SCORE " .. G.score, 644, h - 106, 26, "#FFFFFF")
  local mready = G.mcool <= 0
  rect(644, h - 62, 12, 22, mready and "#FFEB3B" or "#3A4A52")
  text(mready and "MISSILE OK" or "MISSILE ...", 664, h - 64, 24, mready and "#FFEB3B" or "#78909C")
  text(tr("WAVE {1}/3   敵 {2}", math.max(1, G.wave), #G.enemies), 42, h - 84, 22, "#E3F2FD")
  text(string.format("%d:%04.1f", math.floor(G.t / 60), G.t % 60), 42, h - 50, 20, "#B0BEC5")
  circle(w - 112, h - 96, 90, "#0C1218")
  circle(w - 112, h - 96, 86, "#3A4A56")
  radar(w - 112, h - 96, 80)
  if G.hurt > 0 then rect(0, 0, w, h, { 255, 30, 30, math.floor(G.hurt * 250) }) end
  if G.msg and G.msg_t > 0 then
    -- 知らせは紺の札に乗せ、左右に黄色の印 (空の上で文字だけが浮かないように)
    local mw = text_width(G.msg, 32) + 64
    local a = math.min(1, G.msg_t * 3)
    set_alpha(a)
    rect(w / 2 - mw / 2, 62, mw, 50, "#0E3A78E0")
    rect(w / 2 - mw / 2, 62, mw, 3, "#FFFFFF")
    rect(w / 2 - mw / 2, 109, mw, 3, "#FFD54F")
    rect(w / 2 - mw / 2 + 12, 78, 8, 18, "#FFD54F"); rect(w / 2 + mw / 2 - 20, 78, 8, 18, "#FFD54F")
    ctext(G.msg, 68, 32, "white")
    set_alpha(1)
  end
  if G.y < math.max(height_at(G.x, G.z), 0) + 35 and G.state == "play" and math.floor(time() * 4) % 2 == 0 then
    ctext("PULL UP!", h / 2 + 60, 34, "#FF5252", "#000000")
  end
  if G.state == "pause" then
    rect(0, 0, w, h, "#00000090")
    ctext(tr("一時停止"), 260, 64, "white")
    ctext(tr("P: つづける    Esc: タイトルへ"), 350, 28, "#E0E0E0")
  elseif G.state == "over" then
    -- 赤く暗い帯に警告のしま、画面のまわりを暗く (黒い帯だけにしない)
    for k = 1, 16 do rect(-60, -60, w + 120, 60 + k * 9, { 40, 0, 0, 14 }); rect(-60, h - k * 9, w + 120, 60 + k * 9, { 40, 0, 0, 14 }) end
    local y0, y1 = h / 2 - 120, h / 2 + 110
    rect(-60, y0, w + 120, y1 - y0, "#1A0E12")
    local pl = 0.5 + 0.5 * math.sin(time() * 5)
    rect(-60, y0, w + 120, 3, "#FF5252"); rect(-60, y1 - 3, w + 120, 3, "#FF5252")
    rect(-60, y0 + 8, w + 120, 1, { 255, 82, 82, math.floor(80 + 120 * pl) })
    rect(-60, y1 - 9, w + 120, 1, { 255, 82, 82, math.floor(80 + 120 * pl) })
    ctext(tr("撃墜された…"), h / 2 - 90, 64, "#FF8A80")
    ctext(tr("スコア {1}", G.score), h / 2 - 6, 30, "white")
    if G.over_t > 1.5 then ctext(tr("R: もう一度    Enter: タイトルへ"), h / 2 + 46, 26, "#E0E0E0") end
  elseif G.state == "clear" then
    -- タイトルと同じななめの帯に、金の線と勲章 (黒い帯だけにしない)
    local e = math.min(1, G.clear_t / 0.35)
    local sl = 36
    local y0, y1 = h / 2 - 160, h / 2 + 140
    local xr = -60 + (w + 120) * (1 - (1 - e) ^ 3)
    polygon({ -60, y0 + sl, xr, y0, xr, y1 - sl, -60, y1 }, "#0E3A78E8")
    polygon({ -60, y0 + sl, xr, y0, xr, y0 + 8, -60, y0 + sl + 8 }, "#FFFFFF")
    polygon({ -60, y1 - 10, xr, y1 - sl - 10, xr, y1 - sl, -60, y1 }, "#FFD54F")
    if e >= 1 then
      local mx, my = w / 2 - text_width(tr("ミッション完了!"), 70) / 2 - 64, h / 2 - 86
      polygon({ mx - 14, my - 40, mx - 4, my - 40, mx + 6, my - 12, mx - 4, my - 12 }, "#E53935")
      polygon({ mx + 14, my - 40, mx + 4, my - 40, mx - 6, my - 12, mx + 4, my - 12 }, "#1E88E5")
      circle(mx, my, 26, "#8A5A00"); circle(mx, my, 23, "#FFC107"); circle(mx, my, 15, "#FFE082")
      polygon({ mx, my - 11, mx + 4, my - 3, mx + 11, my - 3, mx + 5, my + 3, mx + 7, my + 11, mx, my + 6, mx - 7, my + 11, mx - 5, my + 3, mx - 11, my - 3, mx - 4, my - 3 }, "#8A5A00")
    end
    ctext(tr("ミッション完了!"), h / 2 - 130, 70, "#FFE082", "#1E5AA8")
    ctext(tr("タイム {1}", string.format("%d:%04.1f", math.floor(G.t / 60), G.t % 60)), h / 2 - 30, 30, "white")
    ctext(tr("スコア {1}", G.score) .. (G.new_best and tr("  ハイスコア!") or ""), h / 2 + 14, 34, G.new_best and "#FFE45C" or "white")
    if G.clear_t > 1.5 then ctext(tr("Enter: タイトルへ    R: もう一度"), h / 2 + 80, 26, "#E0E0E0") end
  end
end
