-- ネオンブラスター: ロボットだらけの地下施設を一人称で進むシューティング
-- 壁はレイキャスト (画面の縦1列ごとに光線を飛ばして、壁までの距離で高さを決める) で描く
local MAPS = require("scripts.maps")
local AUTOTEST = false   -- テスト用

local VH = 630           -- 3D を描く高さ (下は計器)
local COLW = 4           -- 1本の光線の幅 (ピクセル)
local FOV = 0.66         -- 視野の広さ
local MOVE, TURN, STRAFE = 3.4, 2.6, 2.8
local RAD = 0.25

local S = {}             -- いまの状態
local grid, GW, GH
local zbuf = {}

-- マウスで見回す (Hopla 0.4.0 以上。古い版ではキーだけで遊べる)
local MOUSE_SENS = 0.0032
local locked = false
local function lock_mouse(on)
  if not mouse_lock then return end
  if on ~= locked then mouse_lock(on); locked = on end
  if on and mouse_move then mouse_move() end   -- たまった動きを捨てる
end


local WALL = {
  ["#"] = { base = { 52, 70, 140 }, trim = { 80, 230, 255 } },
  ["%"] = { base = { 100, 52, 130 }, trim = { 255, 90, 220 } },
  ["="] = { base = { 40, 100, 100 }, trim = { 170, 255, 90 } },
  ["D"] = { base = { 190, 150, 30 }, trim = { 255, 240, 120 } },
  ["E"] = { base = { 30, 150, 80 }, trim = { 220, 255, 230 } },
}
local FOG = { 12, 8, 24 }

local function solid(c) return WALL[c] ~= nil end
local function cell(x, y)
  local row = grid[math.floor(y) + 1]
  if not row then return "#" end
  return row[math.floor(x) + 1] or "#"
end

local function load_floor(n)
  local def = MAPS[n]
  grid = {}
  S.enemies, S.items, S.orbs = {}, {}, {}
  S.floor, S.floor_name = n, tr(def.name)
  S.key = false
  GH = #def.map
  GW = #def.map[1]
  for y, line in ipairs(def.map) do
    grid[y] = {}
    for x = 1, #line do
      local c = line:sub(x, x)
      local cx, cy = x - 0.5, y - 0.5
      if c == "P" then S.px, S.py = cx, cy; c = "."
      elseif c == "R" then table.insert(S.enemies, { kind = "robot", x = cx, y = cy, hp = 3, cool = 1.5 + random(0, 10) / 10, hurt = 0, awake = false }); c = "."
      elseif c == "Y" then table.insert(S.enemies, { kind = "drone", x = cx, y = cy, hp = 2, cool = 1 + random(0, 10) / 10, hurt = 0, awake = false, ph = random(0, 60) / 10 }); c = "."
      elseif c == "K" or c == "+" or c == "A" then table.insert(S.items, { kind = c, x = cx, y = cy }); c = "."
      end
      grid[y][x] = c
    end
  end
  -- 最初はいちばん開けた方を向く
  local best, ba = -1, 0
  for k = 0, 3 do
    local a = k * math.pi / 2
    local d = 0
    while d < 20 and not solid(cell(S.px + math.cos(a) * d, S.py + math.sin(a) * d)) do d = d + 0.25 end
    if d > best then best, ba = d, a end
  end
  S.ang = ba
  S.total_enemies = #S.enemies
  S.msg, S.msg_t = tr(def.name), 2.5
end

local function new_game()
  S = { state = "play", hp = 100, ammo = 30, time = 0, fire_t = 0, flash_t = 0, hurt_t = 0, bob = 0, kills = 0 }
  load_floor(1)
  music("sounds/bgm.ogg", 0.3)
  lock_mouse(true)
end

function start()
  lock_mouse(false)
  S = { state = "title", ang = 0, px = 2.5, py = 2.5, enemies = {}, items = {}, orbs = {}, bob = 0, fire_t = 0, flash_t = 0, hurt_t = 0 }
  load_floor(1)
  S.state = "title"
  S.best = load_save("best_time")
  music("sounds/bgm.ogg", 0.22)
end

-- 光線を1本飛ばす (DDA)。距離、当たった壁、横か縦か、壁のどこに当たったか (0〜1) を返す
local function cast(ox, oy, rx, ry)
  local mx, my = math.floor(ox), math.floor(oy)
  local ddx = rx == 0 and 1e30 or math.abs(1 / rx)
  local ddy = ry == 0 and 1e30 or math.abs(1 / ry)
  local sx, sy, sdx, sdy
  if rx < 0 then sx = -1; sdx = (ox - mx) * ddx else sx = 1; sdx = (mx + 1 - ox) * ddx end
  if ry < 0 then sy = -1; sdy = (oy - my) * ddy else sy = 1; sdy = (my + 1 - oy) * ddy end
  local side, c = 0, "."
  for _ = 1, 64 do
    if sdx < sdy then sdx = sdx + ddx; mx = mx + sx; side = 0
    else sdy = sdy + ddy; my = my + sy; side = 1 end
    local row = grid[my + 1]
    c = row and row[mx + 1] or "#"
    if solid(c) then break end
  end
  local dist
  if side == 0 then dist = sdx - ddx else dist = sdy - ddy end
  local wx
  if side == 0 then wx = oy + dist * ry else wx = ox + dist * rx end
  wx = wx - math.floor(wx)
  return dist, c, side, wx
end

local function los(ax, ay, bx, by)
  local dx, dy = bx - ax, by - ay
  local d = math.sqrt(dx * dx + dy * dy)
  if d < 0.01 then return true end
  local wall = cast(ax, ay, dx / d, dy / d)
  return wall > d
end

local function try_move(o, dx, dy, r)
  r = r or RAD
  local nx = o.x + dx
  if not solid(cell(nx + (dx > 0 and r or -r), o.y - r)) and not solid(cell(nx + (dx > 0 and r or -r), o.y + r)) then o.x = nx end
  local ny = o.y + dy
  if not solid(cell(o.x - r, ny + (dy > 0 and r or -r))) and not solid(cell(o.x + r, ny + (dy > 0 and r or -r))) then o.y = ny end
end

local function say(s, t) S.msg, S.msg_t = s, t or 2 end

-- 前にある扉や出口を調べる
local function touch_ahead()
  local fx, fy = math.cos(S.ang), math.sin(S.ang)
  for _, d in ipairs({ 0.45, 0.7 }) do
    local x, y = S.px + fx * d, S.py + fy * d
    local c = cell(x, y)
    if c == "D" then
      if S.key then
        grid[math.floor(y) + 1][math.floor(x) + 1] = "."
        sound("sounds/door.wav", 0.6)
        say(tr("扉が開いた!"))
      elseif S.msg_t <= 0 then
        say(tr("カギが必要だ"))
      end
      return
    elseif c == "E" then
      S.state = "clear"
      S.clear_t = 0
      sound("sounds/clear.wav", 0.7)
      stop_music()
      return
    end
  end
end

-- ===== 敵 =====
local function hurt_player(n)
  if S.state ~= "play" then return end
  S.hp = S.hp - n
  S.hurt_t = 0.35
  sound("sounds/hurt.wav", 0.6)
  shake(6, 0.2)
  if S.hp <= 0 then
    S.hp = 0
    S.state = "dead"
    S.dead_t = 0
    lock_mouse(false)
    stop_music()
    sound("sounds/over.wav", 0.7)
  end
end

local function update_enemies(dt)
  for _, e in ipairs(S.enemies) do
    e.hurt = math.max(0, e.hurt - dt)
    local dx, dy = S.px - e.x, S.py - e.y
    local d = math.sqrt(dx * dx + dy * dy)
    local see = d < 11 and los(e.x, e.y, S.px, S.py)
    if see then e.awake = true end
    if e.awake and S.state == "play" then
      local o = { x = e.x, y = e.y }
      if e.kind == "robot" then
        if d > 2.2 then try_move(o, dx / d * 1.3 * dt, dy / d * 1.3 * dt, 0.3) end
      else
        e.ph = e.ph + dt
        local sx, sy = -dy / d, dx / d
        local side = math.sin(e.ph * 1.5)
        local fwd = d > 3.5 and 1 or (d < 2.5 and -1 or 0)
        try_move(o, (dx / d * fwd * 1.8 + sx * side * 2) * dt, (dy / d * fwd * 1.8 + sy * side * 2) * dt, 0.3)
      end
      e.x, e.y = o.x, o.y
      e.cool = e.cool - dt
      if e.cool <= 0 and see then
        e.cool = (e.kind == "robot" and 1.9 or 1.4) + random(0, 8) / 10
        local sp = e.kind == "robot" and 4.2 or 5.2
        table.insert(S.orbs, { x = e.x, y = e.y, vx = dx / d * sp, vy = dy / d * sp, dmg = e.kind == "robot" and 12 or 8, life = 4 })
        if d < 9 then sound("sounds/enemy_shot.wav", 0.35) end
      end
    end
  end
  for i = #S.orbs, 1, -1 do
    local o = S.orbs[i]
    o.x, o.y = o.x + o.vx * dt, o.y + o.vy * dt
    o.life = o.life - dt
    local hit = false
    if (o.x - S.px) ^ 2 + (o.y - S.py) ^ 2 < 0.35 ^ 2 then hurt_player(o.dmg); hit = true end
    if hit or o.life <= 0 or solid(cell(o.x, o.y)) then table.remove(S.orbs, i) end
  end
end

-- 画面上の位置 (sx, 深さ, 高さ) を求める
local function to_cam(x, y)
  local dx, dy = math.cos(S.ang), math.sin(S.ang)
  local plx, ply = -dy * FOV, dx * FOV
  local rx, ry = x - S.px, y - S.py
  local inv = 1 / (plx * dy - dx * ply)
  local tx = inv * (dy * rx - dx * ry)
  local ty = inv * (-ply * rx + plx * ry)
  return width() / 2 * (1 + tx / ty), ty
end

local function shoot()
  if S.fire_t > 0 then return end
  if S.ammo <= 0 then sound("sounds/empty.wav", 0.4); S.fire_t = 0.3; say(tr("弾がない!"), 1); return end
  S.ammo = S.ammo - 1
  S.fire_t = 0.22
  S.flash_t = 0.07
  sound("sounds/shoot.wav", 0.5)
  local W = width()
  local best, bd
  for _, e in ipairs(S.enemies) do
    local sx, ty = to_cam(e.x, e.y)
    if ty > 0.2 then
      local half = (VH / ty) * 0.32
      local col = math.floor(W / 2 / COLW)
      if math.abs(sx - W / 2) < half and ty < (zbuf[col] or 0) + 0.3 and (not bd or ty < bd) then best, bd = e, ty end
    end
  end
  if best then
    best.hp = best.hp - 1
    best.hurt = 0.15
    best.awake = true
    sound("sounds/hit.wav", 0.5)
    if best.hp <= 0 then
      local sx, ty = to_cam(best.x, best.y)
      particles(sx, VH / 2 + VH / (2 * ty) * 0.3, "explosion", nil, 30)
      sound("sounds/boom.wav", 0.6)
      for i, e in ipairs(S.enemies) do if e == best then table.remove(S.enemies, i); break end end
      S.kills = (S.kills or 0) + 1
      -- ときどき弾を落とす
      if random(1, 3) == 1 then table.insert(S.items, { kind = "A", x = best.x, y = best.y }) end
    end
  end
end

local function pickup()
  for i = #S.items, 1, -1 do
    local it = S.items[i]
    if (it.x - S.px) ^ 2 + (it.y - S.py) ^ 2 < 0.55 ^ 2 then
      local take = true
      if it.kind == "K" then S.key = true; sound("sounds/key.wav", 0.7); say(tr("カギを手に入れた! 黄色い扉が開けられる"))
      elseif it.kind == "+" then
        if S.hp >= 100 then take = false else S.hp = math.min(100, S.hp + 35); sound("sounds/pickup.wav", 0.6); say(tr("回復 +35"), 1.2) end
      elseif it.kind == "A" then S.ammo = S.ammo + 12; sound("sounds/pickup.wav", 0.6); say(tr("弾 +12"), 1.2) end
      if take then table.remove(S.items, i) end
    end
  end
end

-- テスト用の自動操作: 敵が見えたら撃ち、あとはカギ→扉→出口へ最短の道をすすむ
local function bfs_next(gx, gy)
  local sx, sy = math.floor(S.px) + 1, math.floor(S.py) + 1
  local prev = { [sy * 1000 + sx] = false }
  local q, h = { { sx, sy } }, 1
  while h <= #q do
    local x, y = q[h][1], q[h][2]; h = h + 1
    if x == gx and y == gy then
      local k = y * 1000 + x
      local path = {}
      while prev[k] do path[#path + 1] = k; k = prev[k] end
      local n = path[#path] or (gy * 1000 + gx)
      return n % 1000, math.floor(n / 1000)
    end
    for _, d in ipairs({ { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } }) do
      local nx, ny = x + d[1], y + d[2]
      local k = ny * 1000 + nx
      local c = grid[ny] and grid[ny][nx]
      if c and prev[k] == nil and (not solid(c) or (nx == gx and ny == gy)) then
        prev[k] = y * 1000 + x
        q[#q + 1] = { nx, ny }
      end
    end
  end
end

local function autotest(dt)
  local near, nd
  for _, e in ipairs(S.enemies) do
    local d = math.sqrt((e.x - S.px) ^ 2 + (e.y - S.py) ^ 2)
    if d < 9 and (not nd or d < nd) and los(S.px, S.py, e.x, e.y) then near, nd = e, d end
  end
  for _, e in ipairs({ near }) do
    local d = nd
    do
      local want = math.atan(e.y - S.py, e.x - S.px)
      local diff = (want - S.ang + math.pi) % (2 * math.pi) - math.pi
      S.ang = S.ang + math.max(-TURN * dt, math.min(TURN * dt, diff))
      local col = math.floor(width() / 2 / COLW)
      if math.abs(diff) < 0.1 and (zbuf[col] or 0) > d - 0.3 then shoot() end
      return
    end
  end
  local gx, gy
  if not S.key then
    for _, it in ipairs(S.items) do if it.kind == "K" then gx, gy = math.floor(it.x) + 1, math.floor(it.y) + 1 end end
  end
  if not gx then
    for y = 1, GH do for x = 1, GW do
      if grid[y][x] == "D" then gx, gy = x, y end
    end end
  end
  if not gx then
    for y = 1, GH do for x = 1, GW do
      if grid[y][x] == "E" then gx, gy = x, y end
    end end
  end
  if not gx then return end
  local nx, ny = bfs_next(gx, gy)
  if not nx then return end
  local tx, ty = nx - 0.5, ny - 0.5
  local want = math.atan(ty - S.py, tx - S.px)
  local diff = (want - S.ang + math.pi) % (2 * math.pi) - math.pi
  S.ang = S.ang + math.max(-TURN * dt, math.min(TURN * dt, diff))
  if math.abs(diff) < 0.5 then
    local o = { x = S.px, y = S.py }
    try_move(o, math.cos(S.ang) * MOVE * dt, math.sin(S.ang) * MOVE * dt)
    -- 角に引っかからないように、マスの真ん中へ寄せる
    local cx, cy = math.floor(o.x) + 0.5, math.floor(o.y) + 0.5
    try_move(o, (cx - o.x) * 3 * dt, (cy - o.y) * 3 * dt)
    S.px, S.py = o.x, o.y
    if solid(grid[ny][nx]) then touch_ahead() end
  end
end

function update(dt)
  dt = math.min(dt, 1 / 30)
  S.fire_t = math.max(0, (S.fire_t or 0) - dt)
  S.flash_t = math.max(0, (S.flash_t or 0) - dt)
  S.hurt_t = math.max(0, (S.hurt_t or 0) - dt)
  if (S.msg_t or 0) > 0 then S.msg_t = S.msg_t - dt end
  if S.state == "title" then
    S.ang = S.ang + dt * 0.25
    if key_pressed("enter") or key_pressed("space") then
      sound("sounds/pickup.wav", 0.6)
      fade_out(0.4, function() new_game(); fade_in(0.4) end)
      S.state = "leaving"
    end
    return
  end
  if S.state == "leaving" then return end
  if S.state == "pause" then
    if key_pressed("p") or mouse_pressed("left") then S.state = "play"; music("sounds/bgm.ogg", 0.3); lock_mouse(true) end
    if key_pressed("escape") then fade_out(0.4, function() start(); fade_in(0.4) end); S.state = "leaving" end
    return
  end
  if S.state == "dead" then
    S.dead_t = S.dead_t + dt
    if S.dead_t > 1 and (key_pressed("enter") or key_pressed("space")) then
      local f = S.floor
      fade_out(0.4, function()
        S.hp, S.ammo, S.state = 100, math.max(S.ammo or 0, 30), "play"
        load_floor(f); music("sounds/bgm.ogg", 0.3); lock_mouse(true); fade_in(0.4)
      end)
      S.state = "leaving"
    end
    return
  end
  if S.state == "clear" then
    S.clear_t = S.clear_t + dt
    if S.clear_t > 2 then
      if S.floor < #MAPS then
        local f = S.floor + 1
        fade_out(0.4, function() load_floor(f); S.state = "play"; music("sounds/bgm.ogg", 0.3); fade_in(0.4) end)
        S.state = "leaving"
      else
        S.state = "win"
        S.win_t = 0
        lock_mouse(false)
        S.best = load_save("best_time")
        if not S.best or S.time < S.best then S.best = S.time; S.new_best = true; save("best_time", S.time) end
      end
    end
    return
  end
  if S.state == "win" then
    S.win_t = S.win_t + dt
    if S.win_t > 1.5 and (key_pressed("enter") or key_pressed("space")) then
      fade_out(0.4, function() start(); fade_in(0.4) end); S.state = "leaving"
    end
    return
  end
  -- play
  S.time = S.time + dt
  -- 弾が少ないときは、ゆっくり自動で充填される
  if S.ammo < 10 then
    S.regen = (S.regen or 0) + dt
    if S.regen >= 1.2 then S.regen = 0; S.ammo = S.ammo + 1 end
  else S.regen = 0 end
  if key_pressed("p") or key_pressed("escape") then S.state = "pause"; stop_music(); lock_mouse(false); return end
  if not locked and mouse_pressed("left") then lock_mouse(true) end
  local moving = false
  if AUTOTEST then
    autotest(dt); moving = true
  else
    if locked and mouse_move then
      local mx = mouse_move()
      S.ang = S.ang + (mx or 0) * MOUSE_SENS
    end
    if key("left") then S.ang = S.ang - TURN * dt end
    if key("right") then S.ang = S.ang + TURN * dt end
    local fx, fy = math.cos(S.ang), math.sin(S.ang)
    local mx, my = 0, 0
    if key("up") or key("w") then mx, my = mx + fx, my + fy end
    if key("down") or key("s") then mx, my = mx - fx, my - fy end
    if key("a") then mx, my = mx + fy, my - fx end
    if key("d") then mx, my = mx - fy, my + fx end
    if mx ~= 0 or my ~= 0 then
      local l = math.sqrt(mx * mx + my * my)
      local o = { x = S.px, y = S.py }
      try_move(o, mx / l * MOVE * dt, my / l * MOVE * dt)
      S.px, S.py = o.x, o.y
      moving = true
      if key("up") or key("w") then touch_ahead() end
    end
    if key("space") or key("z") or key("x") or mouse("left") then shoot() end
  end
  if moving then S.bob = S.bob + dt * 9 end
  pickup()
  update_enemies(dt)
end

-- ===== 描画 =====
local function mixc(c, f)
  return { c[1] + (FOG[1] - c[1]) * f, c[2] + (FOG[2] - c[2]) * f, c[3] + (FOG[3] - c[3]) * f }
end

local function draw_view()
  local W = width()
  local half = VH / 2
  -- 天井と床
  local n = 16
  for i = 0, n - 1 do
    local t = i / n
    rect(0, i * half / n, W, half / n + 1, { 26 - t * 18, 18 - t * 12, 46 - t * 26 })
    rect(0, half + i * half / n, W, half / n + 1, { 10 + t * 30, 10 + t * 22, 22 + t * 34 })
  end
  -- 床と天井の格子 (マスのさかい目を、遠いほど暗く。壁がこの上に描かれるので向こう側は隠れる)
  local NEAR = 0.2
  local function seg(ax, ay, bx, by, cf, cc)
    local sa, ta = to_cam(ax, ay)
    local sb, tb = to_cam(bx, by)
    if ta < NEAR and tb < NEAR then return end
    if ta < NEAR or tb < NEAR then
      local f = (NEAR - ta) / (tb - ta)
      local cx, cy = ax + (bx - ax) * f, ay + (by - ay) * f
      if ta < NEAR then ax, ay = cx, cy; sa, ta = to_cam(ax, ay) else bx, by = cx, cy; sb, tb = to_cam(bx, by) end
    end
    local d = math.min(ta, tb)
    if d > 9 then return end
    local k = 1 - d / 9
    local ha, hb = VH / ta / 2, VH / tb / 2
    line(sa, half + ha, sb, half + hb, { cf[1] * k + 14 * (1 - k), cf[2] * k + 12 * (1 - k), cf[3] * k + 30 * (1 - k) }, 1 + k * 2)
    line(sa, half - ha, sb, half - hb, { cc[1] * k + 20 * (1 - k), cc[2] * k + 14 * (1 - k), cc[3] * k + 36 * (1 - k) }, 1 + k)
  end
  -- 地平線のもや: 遠くがかすんで奥行きが出るよう、まんなかに淡い帯を重ねる
  for i = 1, 4 do
    set_alpha(0.07)
    rect(0, half - i * 10, W, i * 20, { 120, 90, 200 })
  end
  set_alpha(1)
  local gx0, gy0 = math.floor(S.px), math.floor(S.py)
  local CF, CC = { 70, 54, 150 }, { 48, 40, 96 }
  for k = -8, 9 do
    for j = -8, 8 do
      seg(gx0 + k, gy0 + j, gx0 + k, gy0 + j + 1, CF, CC)
      seg(gx0 + j, gy0 + k, gx0 + j + 1, gy0 + k, CF, CC)
    end
  end
  local dx, dy = math.cos(S.ang), math.sin(S.ang)
  local plx, ply = -dy * FOV, dx * FOV
  local cols = math.floor(W / COLW)
  local pulse = 0.75 + 0.25 * math.sin(time() * 4)
  for c = 0, cols - 1 do
    local camx = 2 * (c + 0.5) / cols - 1
    local rx, ry = dx + plx * camx, dy + ply * camx
    local dist, ch, side, wx = cast(S.px, S.py, rx, ry)
    if dist < 0.05 then dist = 0.05 end
    zbuf[c] = dist
    local h = VH / dist
    local top = half - h / 2
    local w = WALL[ch] or WALL["#"]
    local fog = math.min(1, dist / 13)
    local shade = side == 1 and 0.72 or 1
    local b = w.base
    local base = { b[1] * shade, b[2] * shade, b[3] * shade }
    local x = c * COLW
    -- 模様: 扉はしま、出口は明るく光る
    if ch == "D" then base = { 70 * shade, 60 * shade, 40 * shade } end
    if ch == "E" then base = { b[1] * pulse, b[2] * pulse * 1.2, b[3] * pulse } end
    rect(x, top, COLW, h, mixc(base, fog))
    if ch == "#" or ch == "%" or ch == "=" then
      -- 近くで見ても一色の板にならないよう、上下のかげと、はめこみのパネルを描く
      local function k(m) return mixc({ base[1] * m, base[2] * m, base[3] * m }, fog) end
      rect(x, top, COLW, h * 0.16, k(0.72))
      rect(x, top + h * 0.84, COLW, h * 0.16, k(0.6))
      local u = (wx % 0.5) / 0.5
      if u > 0.1 and u < 0.9 then
        local inset = k(0.74)
        rect(x, top + h * 0.19, COLW, h * 0.26, inset)
        rect(x, top + h * 0.53, COLW, h * 0.26, inset)
        -- パネルのふち: 上はへこんだかげ、下は光の当たる角 (近くでも一色の板に見えないように)
        local edge = math.max(1, h * 0.008)
        rect(x, top + h * 0.19, COLW, edge * 2, k(0.5))
        rect(x, top + h * 0.53, COLW, edge * 2, k(0.5))
        rect(x, top + h * 0.45 - edge, COLW, edge, k(1.4))
        rect(x, top + h * 0.79 - edge, COLW, edge, k(1.4))
        -- はしのパネルの左右のふち
        if u < 0.14 or u > 0.86 then rect(x, top + h * 0.19, COLW, h * 0.6, k(u < 0.5 and 0.55 or 1.15)) end
        -- 小さなびょう
        if math.abs(u - 0.2) < 0.02 or math.abs(u - 0.8) < 0.02 then
          rect(x, top + h * 0.215, COLW, math.max(1, h * 0.012), k(1.5))
          rect(x, top + h * 0.755, COLW, math.max(1, h * 0.012), k(1.5))
        end
        if u > 0.42 and u < 0.58 then
          rect(x, top + h * 0.27, COLW, math.max(1, h * 0.025), mixc({ w.trim[1] * 0.7, w.trim[2] * 0.7, w.trim[3] * 0.7 }, math.min(1, fog * 0.7)))
        end
      end
    end
    if ch == "D" then
      -- 扉: まんなかは横板のシャッター、上下は斜めの黄色と黒の帯、中央にカギの灯り
      local function k(c, m) return mixc({ c[1] * m * shade, c[2] * m * shade, c[3] * m * shade }, fog) end
      local slat = h * 0.62 / 9
      for i = 0, 8 do
        local yy = top + h * 0.19 + i * slat
        rect(x, yy, COLW, slat, k({ 80, 76, 64 }, 1))
        rect(x, yy, COLW, math.max(1, slat * 0.18), k({ 130, 124, 104 }, 1))
        rect(x, yy + slat * 0.82, COLW, math.max(1, slat * 0.18), k({ 30, 28, 22 }, 1))
      end
      for _, band in ipairs({ 0.07, 0.81 }) do
        local seg = 6
        for j = 0, seg - 1 do
          local v = (j + 0.5) / seg
          local yel = math.floor(wx * 8 + v * 1.2) % 2 == 0
          rect(x, top + h * (band + 0.12 * j / seg), COLW, h * 0.12 / seg + 1,
            yel and k({ 240, 190, 40 }, 1) or k({ 24, 20, 14 }, 1))
        end
      end
      if wx < 0.05 or wx > 0.95 then rect(x, top, COLW, h, k({ 30, 30, 36 }, 1)) end
      -- 中央のカギ穴の板: 黄色い枠に黒い穴。灯りは持っていないと赤、持つと緑
      local dx5 = math.abs(wx - 0.5)
      if dx5 < 0.075 then
        rect(x, top + h * 0.40, COLW, h * 0.2, k({ 240, 190, 40 }, 1))
        if dx5 < 0.06 then rect(x, top + h * 0.41, COLW, h * 0.18, k({ 20, 18, 14 }, 1)) end
        if dx5 < 0.022 then rect(x, top + h * (0.445 + dx5), COLW, h * (0.03 - dx5), k({ 0, 0, 0 }, 1)) end
        if dx5 < 0.01 then rect(x, top + h * 0.47, COLW, h * 0.07, k({ 0, 0, 0 }, 1)) end
        if dx5 > 0.03 and dx5 < 0.05 then
          local lc = S.key and { 80, 255, 140 } or { 255, 70, 70 }
          rect(x, top + h * 0.425, COLW, h * 0.025, mixc(lc, math.min(1, fog * 0.5)))
        end
      end
    end
    local tf = math.min(1, fog * 0.6)
    local trim = mixc(w.trim, tf)
    local th = math.max(1, h * 0.03)
    rect(x, top + h * 0.06, COLW, th, trim)
    rect(x, top + h * 0.90, COLW, th, trim)
    -- 継ぎ目
    if ch ~= "D" and ch ~= "E" and (wx < 0.04 or math.abs(wx - 0.5) < 0.02) then
      rect(x, top, COLW, h, mixc({ 10, 10, 20 }, fog * 0.5))
    elseif ch == "#" or ch == "%" then
      rect(x, top + h * 0.48, COLW, math.max(1, h * 0.012), mixc({ 20, 20, 40 }, fog))
    end
    if ch == "E" then
      -- 出口: 暗い枠に緑のネオン、奥は下ほど明るい光、上向きの矢印
      local function g(c) return mixc(c, fog * 0.7) end
      local jamb = wx < 0.12 or wx > 0.88
      rect(x, top, COLW, h, g({ 14, 22, 20 }))
      if not jamb then
        local y0, y1 = top + h * 0.16, top + h
        for i = 0, 7 do
          local f = i / 7
          rect(x, y0 + (y1 - y0) * i / 8, COLW, (y1 - y0) / 8 + 1,
            g({ 10 + 30 * f * pulse, 40 + 150 * f * pulse, 30 + 80 * f * pulse }))
        end
        local sc = (time() * 0.25) % 0.1
        for i = 0, 8 do
          local yy = y0 + (y1 - y0) * (i * 0.1 + sc)
          if yy < y1 then rect(x, yy, COLW, math.max(1, h * 0.006), g({ 120, 255, 170 })) end
        end
        local d = math.abs(wx - 0.5)
        if d < 0.2 then
          for _, base_y in ipairs({ 0.36, 0.52 }) do
            local yy = top + h * (base_y + d * 0.7 - ((time() * 0.3) % 0.08))
            rect(x, yy, COLW, h * 0.05, g({ 230, 255, 240 }))
          end
        end
        rect(x, y0, COLW, math.max(2, h * 0.012), g({ 90, 255, 150 }))
      else
        rect(x, top + h * 0.04, COLW, math.max(1, h * 0.01), g({ 40, 70, 60 }))
      end
      local e = math.abs(wx - 0.12) < 0.02 or math.abs(wx - 0.88) < 0.02
      if e then rect(x, top + h * 0.14, COLW, h * 0.86, g({ 120, 255, 170 })) end
      if not jamb and wx < 0.86 and wx > 0.14 then
        rect(x, top + h * 0.135, COLW, math.max(2, h * 0.015), g({ 120, 255, 170 }))
      end
    end
  end
  -- 敵・アイテム・弾 (奥から手前へ)
  local list = {}
  for _, e in ipairs(S.enemies) do list[#list + 1] = { o = e, t = "e" } end
  for _, it in ipairs(S.items) do list[#list + 1] = { o = it, t = "i" } end
  for _, o in ipairs(S.orbs) do list[#list + 1] = { o = o, t = "o" } end
  for _, s in ipairs(list) do s.sx, s.ty = to_cam(s.o.x, s.o.y) end
  table.sort(list, function(a, b) return a.ty > b.ty end)
  for _, s in ipairs(list) do
    if s.ty > 0.25 then
      local col = math.floor(s.sx / COLW)
      local cl = math.max(0, math.min(cols - 1, col))
      if s.sx > -200 and s.sx < W + 200 and s.ty < (zbuf[cl] or 99) + 0.2 then
        local hgt = VH / s.ty
        local floor_y = half + hgt / 2
        local fog = math.min(1, s.ty / 13)
        local v = math.floor(255 * (1 - fog * 0.8))
        local tint = { v, v, v }
        local o = s.o
        if s.t == "e" then
          if o.hurt > 0 then tint = { 255, 120, 120 } end
          if o.kind == "robot" then
            local sc = hgt * 0.72 / 64
            local fr = (math.floor(time() * 4 + o.x) % 2) + 1
            image_frame("images/robot.png", fr, 64, 64, s.sx - 32 * sc, floor_y - 64 * sc, sc, 0, tint)
          else
            local sc = hgt * 0.42 / 48
            local fr = (math.floor(time() * 12) % 2) + 1
            local fy = floor_y - hgt * 0.55 + math.sin(time() * 3 + o.ph) * hgt * 0.04
            image_frame("images/drone.png", fr, 64, 48, s.sx - 32 * sc, fy - 24 * sc, sc, 0, tint)
          end
        elseif s.t == "i" then
          local img = o.kind == "K" and "images/key.png" or (o.kind == "+" and "images/medkit.png" or "images/ammo.png")
          local sc = hgt * 0.22 / 40
          local bob = math.sin(time() * 3 + o.x) * hgt * 0.02
          -- 床のかげと、ふわっと光る輪 (色は種類ごと)
          local gc = o.kind == "K" and "#FFD54F" or (o.kind == "+" and "#FF6A8A" or "#50E0FF")
          set_alpha(0.45 * (1 - fog)); ellipse(s.sx, floor_y - hgt * 0.01, 15 * sc, 4 * sc, "black")
          set_alpha((0.16 + 0.08 * math.sin(time() * 4 + o.x)) * (1 - fog))
          ellipse(s.sx, floor_y - 20 * sc - hgt * 0.04 + bob, 30 * sc, 26 * sc, gc)
          ellipse(s.sx, floor_y - 20 * sc - hgt * 0.04 + bob, 20 * sc, 18 * sc, gc)
          set_alpha(1)
          image(img, s.sx - 20 * sc, floor_y - 40 * sc - hgt * 0.04 + bob, sc, 0, tint)
        else
          local sc = hgt * 0.12 / 24
          image("images/orb.png", s.sx - 12 * sc, half - 12 * sc, sc)
        end
      end
    end
  end
end

local function minimap()
  local W = width()
  local cs = 6
  local x0, y0 = W - GW * cs - 16, 16
  rect(x0 - 4, y0 - 4, GW * cs + 8, GH * cs + 8, "#000000A0")
  for y = 1, GH do
    for x = 1, GW do
      local c = grid[y][x]
      if solid(c) then
        local col = c == "D" and "#C8A030" or (c == "E" and "#40D080" or "#3A4A80")
        rect(x0 + (x - 1) * cs, y0 + (y - 1) * cs, cs, cs, col)
      end
    end
  end
  for _, it in ipairs(S.items) do
    if it.kind == "K" then rect(x0 + it.x * cs - 2, y0 + it.y * cs - 2, 4, 4, "#FFD54F") end
  end
  circle(x0 + S.px * cs, y0 + S.py * cs, 3, "#FFFFFF")
  line(x0 + S.px * cs, y0 + S.py * cs, x0 + (S.px + math.cos(S.ang) * 1.6) * cs, y0 + (S.py + math.sin(S.ang) * 1.6) * cs, "#FFFFFF", 2)
end

local function ctext(s, y, size, col, out)
  text(s, width() / 2 - text_width(s, size) / 2, y, size, col, out or "#000000")
end

local function hud()
  local W, H = width(), height()
  -- 武器
  local bx = math.sin(S.bob) * 12
  local by = math.abs(math.cos(S.bob)) * 10 + (S.fire_t > 0.12 and 18 or 0)
  -- 銃は右に寄せ、ねらいの十字と敵をかくさない
  image("images/blaster.png", W / 2 - 216 + 170 + bx, VH - 250 + by, 1.35)
  if S.flash_t > 0 then image("images/flash.png", W / 2 - 48 + 170 + bx, VH - 258 + by, 1) end
  -- 照準
  local cx, cy = W / 2, VH / 2
  rect(cx - 14, cy - 1, 10, 2, "#9FF8FF"); rect(cx + 4, cy - 1, 10, 2, "#9FF8FF")
  rect(cx - 1, cy - 14, 2, 10, "#9FF8FF"); rect(cx - 1, cy + 4, 2, 10, "#9FF8FF")
  -- 下の計器: 区切った箱に、HP は目盛りつきのバー
  rect(0, VH, W, H - VH, "#0C0A18")
  for k = 0, 3 do set_alpha(0.25 - k * 0.06); rect(0, VH - 4 + k * 2, W, 2, "#50E0FF") end
  set_alpha(1)
  rect(0, VH, W, 3, "#50E0FF")
  local function box(x, w, col)
    rect(x, VH + 12, w, H - VH - 22, "#141228")
    rect(x, VH + 12, w, 2, col); rect(x, VH + 12, 2, H - VH - 22, col)
  end
  box(16, 430, "#50E0FF")
  text("HP", 30, VH + 26, 26, "#9FF8FF")
  local hpc = S.hp > 50 and "#50F090" or (S.hp > 25 and "#FFD54F" or "#FF5A5A")
  for i = 0, 19 do
    local on = S.hp > i * 5
    rect(80 + i * 15, VH + 26, 12, 30, on and hpc or "#2A1A30")
    if on then rect(80 + i * 15, VH + 26, 12, 4, "#FFFFFF60") end
  end
  text(tostring(math.floor(S.hp)), 388, VH + 22, 32, "white")
  box(462, 150, "#FFB04F")
  for i = 0, 2 do rect(478 + i * 9, VH + 30, 6, 22, "#50E0FF"); rect(478 + i * 9, VH + 26, 6, 4, "#AAF6FF") end
  text(tostring(S.ammo), 516, VH + 22, 32, S.ammo > 0 and "white" or "#FF6B6B")
  if S.ammo < 10 then text(tr("充填中"), 556, VH + 34, 16, "#80C8FF") end
  box(628, 120, S.key and "#FFD54F" or "#3A3456")
  -- 訳の長さは言語で変わるので、枠に入る大きさまで字を小さくする
  local function fit(s, size, maxw) while size > 12 and text_width(s, size) > maxw do size = size - 1 end; return size end
  if S.key then image("images/key.png", 642, VH + 22, 1) ; local s = tr("カギ"); local z = fit(s, 22, 58); text(s, 684, VH + 28 + (22 - z) / 2, z, "#FFD54F")
  else local s = tr("カギ なし"); local z = fit(s, 18, 96); text(s, 646, VH + 30 + (18 - z) / 2, z, "#5A5478") end
  box(764, 170, "#FF70C8")
  do local s = tr("敵 のこり"); local z = fit(s, 20, 98); text(s, 780, VH + 30 + (20 - z) / 2, z, "#FFB0E0") end
  text(tostring(#S.enemies), 886, VH + 22, 32, "white")
  box(950, 160, "#50E0FF")
  text(S.floor_name, 964, VH + 18, 22, "#9FF8FF")
  text(string.format("%d:%04.1f", math.floor(S.time / 60), S.time % 60), 964, VH + 48, 22, "#C8C8E0")
  minimap()
  if S.hurt_t > 0 then rect(0, 0, W, VH, { 255, 0, 0, math.floor(S.hurt_t * 300) }) end
  if S.msg and S.msg_t > 0 then ctext(S.msg, 120, 34, "white", "#3010A0") end
end

function draw()
  draw_view()
  local W = width()
  if S.state == "title" then
    local H = height()
    rect(0, 0, W, H, "#08061060")
    -- 下の帯: ネオンの床が続くように、手前へ広がる線
    rect(0, VH, W, H - VH, "#0A0818")
    for i = -12, 12 do
      line(W / 2 + i * 40, VH, W / 2 + i * 160, H, "#3A2A7A")
    end
    for k = 0, 2 do rect(0, VH + 18 + k * k * 14, W, 1, "#3A2A7A") end
    rect(0, VH, W, 2, "#50E0FF")
    -- ロゴ: 光のにじみ + 上下の線
    local t = time()
    local logo = tr("ネオンブラスター")
    local lx = W / 2 - text_width(logo, 100) / 2
    set_alpha(0.10)
    for _, o in ipairs({ { -5, 0 }, { 5, 0 }, { 0, -5 }, { 0, 5 }, { -4, -4 }, { 4, 4 }, { -4, 4 }, { 4, -4 } }) do
      text(logo, lx + o[1], 110 + o[2], 100, "#FF40C0")
    end
    set_alpha(1)
    local lw = text_width(logo, 100) + 80
    rect(W / 2 - lw / 2, 96, lw, 3, "#FF5AD0"); rect(W / 2 - lw / 2 + 40, 90, lw - 80, 2, "#50E0FF")
    rect(W / 2 - lw / 2, 226, lw, 3, "#50E0FF"); rect(W / 2 - lw / 2 + 40, 233, lw - 80, 2, "#FF5AD0")
    local sx = W / 2 - lw / 2 + ((t * 260) % lw)
    rect(sx - 30, 226, 60, 3, "#FFFFFF")
    ctext(logo, 110, 100, "#7FF6FF", "#B0208C")
    -- 説明の板
    rect(W / 2 - 470, 246, 940, 92, "#0C0A1CD8")   -- 1 行目が左右の線に付かない幅
    rect(W / 2 - 470, 246, 4, 92, "#50E0FF"); rect(W / 2 + 466, 246, 4, 92, "#FF5AD0")
    ctext(tr("暴走したロボットの地下施設を、3つのフロアをぬけて脱出しよう"), 258, 28, "white")
    ctext(tr("カギを拾って黄色い扉を開け、緑に光る出口へ"), 300, 24, "#E8D8FF")
    -- スタート
    local pulse = 0.6 + 0.4 * math.abs(math.sin(t * 3))
    local bw = text_width(tr("Enter / スペース でスタート"), 34) + 64
    rect(W / 2 - bw / 2, 384, bw, 62, "#1A0E3A")
    set_alpha(pulse); rect(W / 2 - bw / 2, 384, bw, 3, "#FF5AD0"); rect(W / 2 - bw / 2, 443, bw, 3, "#FF5AD0")
    rect(W / 2 - bw / 2, 384, 3, 62, "#FF5AD0"); rect(W / 2 + bw / 2 - 3, 384, 3, 62, "#FF5AD0"); set_alpha(1)
    ctext(tr("Enter / スペース でスタート"), 396, 34, "#FFFFFF")
    -- 操作: 下の帯に
    ctext(tr("マウス 見回す   左クリック / スペース / Z 撃つ   W S / ↑↓ 前後   A D 横に動く"), 646, 22, "#C8D0F0")
    ctext(tr("← → でも向きを変えられます   Esc / P 一時停止 (マウスがもどります)"), 682, 20, "#8890B8")
    if S.best then ctext(tr("ベストタイム {1}", string.format("%d:%04.1f", math.floor(S.best / 60), S.best % 60)), 486, 26, "#FFD9A0") end
    text("ver 1.2", W - text_width("ver 1.2", 18) - 16, H - 18 - 12, 18, "#8890B8")   -- このゲームの版 (project.lua の version と同じにする)
    language_button(24, 24, 18, "#C8D0F0", "#140A30")   -- 言語の切りかえ (押すと次の言語)
    return
  end
  if S.state == "leaving" and not S.hp then return end
  hud()
  if S.state == "pause" then
    rect(0, 0, W, height(), "#00000090")
    ctext(tr("一時停止"), 230, 64, "white")
    ctext(tr("P / クリック: つづける    Esc: タイトルへ"), 320, 28, "#E0E0E0")
  elseif S.state == "dead" then
    rect(0, 0, W, VH, "#40000090")
    -- 画面が乱れたような赤いノイズの線と、文字の後ろの暗い帯
    for i = 0, 14 do
      local yy = (i * 53 + math.floor(time() * 30) * 37) % VH
      set_alpha(0.25); rect(((i * 97 + math.floor(time() * 20) * 13) % 200) - 100, yy, W, 2 + i % 3, "#FF3050")
    end
    set_alpha(0.7); rect(0, 180, W, 210, "#12040A"); set_alpha(1)
    rect(0, 180, W, 2, "#FF3050"); rect(0, 388, W, 2, "#FF3050")
    local jit = math.sin(time() * 40) > 0.6 and 4 or 0
    ctext(tr("やられた…"), 200 + jit, 80, "#FF8080")
    if S.dead_t > 1 then ctext(tr("Enter: このフロアをやり直す"), 330, 30, "white") end
  elseif S.state == "clear" then
    -- 緑の帯が横から伸び、下の線が次の階までの時間を示す
    local e = math.min(1, S.clear_t / 0.25)
    local bw2 = W * (1 - (1 - e) ^ 3)
    set_alpha(0.78); rect(W / 2 - bw2 / 2, 178, bw2, 120, "#04140C"); set_alpha(1)
    rect(W / 2 - bw2 / 2, 178, bw2, 3, "#40FF90"); rect(W / 2 - bw2 / 2, 295, bw2, 3, "#40FF90")
    set_alpha(0.35); rect(W / 2 - bw2 / 2, 184, bw2, 2, "#40FF90"); rect(W / 2 - bw2 / 2, 290, bw2, 2, "#40FF90"); set_alpha(1)
    if e >= 1 then
      ctext(tr("{1} 突破!", S.floor_name), 200, 64, "#80FFB0", "#104020")
      local p = math.min(1, S.clear_t / 2)
      rect(W / 2 - 160, 276, 320, 4, "#103020"); rect(W / 2 - 160, 276, 320 * p, 4, "#80FFB0")
    end
  elseif S.state == "win" then
    rect(0, 0, W, height(), "#000000B0")
    -- 結果の板: 暗い板にシアンとピンクのネオン枠、上に走査線 (文字だけが浮かないように)
    local bx, by, bw, bh = W / 2 - 340, 110, 680, 440
    rect(bx + 8, by + 10, bw, bh, "#00000080")
    rect(bx, by, bw, bh, "#0C0A1E")
    for yy = by, by + bh, 4 do set_alpha(0.08); rect(bx, yy, bw, 1, "#7FF6FF") end
    set_alpha(1)
    local gl = 0.6 + 0.4 * math.sin(time() * 3)
    rect_line(bx, by, bw, bh, "#7FF6FF", 3)
    set_alpha(0.35 * gl); rect_line(bx - 4, by - 4, bw + 8, bh + 8, "#7FF6FF", 3); set_alpha(1)
    rect_line(bx + 10, by + 10, bw - 20, bh - 20, "#B0208C", 1)
    rect(bx + 60, by + 150, bw - 120, 2, "#3A2A6A")
    ctext(tr("脱出成功!"), 140, 90, "#7FF6FF", "#B0208C")
    ctext(tr("タイム {1}", string.format("%d:%04.1f", math.floor(S.time / 60), S.time % 60)), 290, 40, "white")
    ctext(tr("たおしたロボット {1}", S.kills or 0), 350, 30, "#FFB0E0")
    if S.best then ctext(tr("ベストタイム {1}", string.format("%d:%04.1f", math.floor(S.best / 60), S.best % 60)) .. (S.new_best and "  NEW!" or ""), 400, 30, S.new_best and "#FFE45C" or "#C8C8E0") end
    if S.win_t > 1.5 then ctext(tr("Enter: タイトルへ"), 490, 28, "white") end
  end
end
