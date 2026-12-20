-- 一人称視点のシューティング (3D のサンプル)
-- クリックでマウスを使う (見回す) / WASD で歩く / 左クリックで撃つ / Esc でマウスを戻す
-- マウスが無いときは ← → で向きを変えて、スペースで撃つ
local MAP = {
  "##################",
  "#P....#..........#",
  "#.....#..E....E..#",
  "#..##.#..........#",
  "#..#......####...#",
  "#..#..E...#..#...#",
  "#.........#..#.E.#",
  "####..#####..#...#",
  "#.....#......#...#",
  "#..E..#..E.......#",
  "#.....#......##..#",
  "#..........E.....#",
  "##################",
}
local CELL, WALL_H, EYE = 4, 3.2, 1.6
local p = { x = 0, z = 0, yaw = 90, pitch = 0, hp = 100 }
local enemies = {}
local shots = {}          -- 弾の跡 (少しの間だけ線を描く)
local flash, hurt, score, locked, over = 0, 0, 0, false, false
local walls = {}

local function cell(x, z)
  local cx, cz = math.floor(x / CELL) + 1, math.floor(z / CELL) + 1
  local row = MAP[cz]
  return row and row:sub(cx, cx) or "#"
end
local function blocked(x, z, r)
  return cell(x - r, z - r) == "#" or cell(x + r, z - r) == "#" or cell(x - r, z + r) == "#" or cell(x + r, z + r) == "#"
end

function start()
  for z, row in ipairs(MAP) do
    for x = 1, #row do
      local ch = row:sub(x, x)
      local wx, wz = (x - 0.5) * CELL, (z - 0.5) * CELL
      if ch == "#" then walls[#walls + 1] = { x = wx, z = wz }
      elseif ch == "P" then p.x, p.z = wx, wz
      elseif ch == "E" then enemies[#enemies + 1] = { x = wx, z = wz, hp = 3, hit = 0, t = random() * 3 } end
    end
  end
end

-- 目の前の壁までの距離 (ray_hit_cube で全部の壁を調べる)
local function wall_distance(ox, oy, oz, dx, dy, dz)
  local best = 1000
  for _, w in ipairs(walls) do
    local d = ray_hit_cube(ox, oy, oz, dx, dy, dz, w.x, WALL_H / 2, w.z, CELL, WALL_H, CELL)
    if d and d < best then best = d end
  end
  return best
end

local function shoot()
  flash = 0.08
  local dx, dy, dz = forward_3d(p.yaw, p.pitch)
  local wall = wall_distance(p.x, EYE, p.z, dx, dy, dz)
  local target, near = nil, wall
  for _, e in ipairs(enemies) do
    local d = ray_hit_sphere(p.x, EYE, p.z, dx, dy, dz, e.x, 1.2, e.z, 0.9)
    if d and d < near then target, near = e, d end
  end
  shots[#shots + 1] = { x = p.x + dx * near, y = EYE + dy * near, z = p.z + dz * near, life = 0.15 }
  if target then
    target.hp, target.hit = target.hp - 1, 0.12
    if target.hp <= 0 then
      target.dead = true
      score = score + 100
    end
  end
end

function update(dt)
  if over then
    if key_pressed("r") then mouse_lock(false); change_scene("main") end
    return
  end
  -- マウスで見回す
  if not locked and mouse_pressed("left") then mouse_lock(true); locked = true
  elseif locked then
    local mx, my = mouse_move()
    p.yaw = p.yaw + mx * 0.12
    p.pitch = math.max(-60, math.min(60, p.pitch - my * 0.12))
    if mouse_pressed("left") then shoot() end
    if key_pressed("escape") then mouse_lock(false); locked = false end
  end
  if key("left") then p.yaw = p.yaw - 120 * dt end
  if key("right") then p.yaw = p.yaw + 120 * dt end
  if key_pressed("space") then shoot() end
  -- 歩く (壁にぶつかったら その向きだけ止める)
  local fx, _, fz = forward_3d(p.yaw, 0)
  local rx, rz = right_3d(p.yaw)
  local f = ((key("w") or key("up")) and 1 or 0) - ((key("s") or key("down")) and 1 or 0)
  local s = (key("d") and 1 or 0) - (key("a") and 1 or 0)
  local speed = 6
  local nx = p.x + (fx * f + rx * s) * speed * dt
  local nz = p.z + (fz * f + rz * s) * speed * dt
  if not blocked(nx, p.z, 0.4) then p.x = nx end
  if not blocked(p.x, nz, 0.4) then p.z = nz end
  -- 敵: 見つけたら近づいてくる
  for i = #enemies, 1, -1 do
    local e = enemies[i]
    e.t, e.hit = e.t + dt, math.max(0, e.hit - dt)
    if e.dead then table.remove(enemies, i)
    else
      local dx, dz = p.x - e.x, p.z - e.z
      local d = math.sqrt(dx * dx + dz * dz)
      if d < 16 and d > 1.2 then
        local ex, ez = e.x + dx / d * 2.2 * dt, e.z + dz / d * 2.2 * dt
        if not blocked(ex, e.z, 0.5) then e.x = ex end
        if not blocked(e.x, ez, 0.5) then e.z = ez end
      end
      if d < 1.4 then p.hp = p.hp - 25 * dt; hurt = 0.2 end
    end
  end
  for i = #shots, 1, -1 do shots[i].life = shots[i].life - dt; if shots[i].life <= 0 then table.remove(shots, i) end end
  flash, hurt = math.max(0, flash - dt), math.max(0, hurt - dt)
  if p.hp <= 0 or #enemies == 0 then over = true; mouse_lock(false); locked = false end
end

function draw()
  begin_3d{ x = p.x, y = EYE, z = p.z, yaw = p.yaw, pitch = p.pitch, fov = 75, far = 120,
            fog = { "#1B1F27", 8, 40 } }
  local W, H = #MAP[1] * CELL, #MAP * CELL
  plane(W / 2, 0, H / 2, W, H, "#3A4150", "#353B48", CELL)       -- 床
  plane(W / 2, WALL_H, H / 2, W, H, "#262B35")                   -- 天井
  for i, w in ipairs(walls) do
    cube(w.x, WALL_H / 2, w.z, CELL, WALL_H, CELL, (i % 3 == 0) and "#0092B8" or "#00839F")
  end
  for _, e in ipairs(enemies) do
    local frame = e.hit > 0 and 3 or (math.floor(e.t * 4) % 2 + 1)
    billboard("images/enemy.png", e.x, 1.2 + math.sin(e.t * 3) * 0.1, e.z, 1.8, "white", frame, 32, 32)
  end
  for _, s in ipairs(shots) do sphere(s.x, s.y, s.z, 0.08, "#FFEB3B") end
  end_3d()
end

function draw_ui()
  local w, h = width(), height()
  -- 照準
  rect(w / 2 - 12, h / 2 - 1, 24, 3, "white")
  rect(w / 2 - 1, h / 2 - 12, 3, 24, "white")
  -- 銃 (polygon で描く)
  local kick = flash > 0 and 18 or 0
  polygon({ w - 360, h, w - 260, h - 210 + kick, w - 200, h - 220 + kick, w - 150, h }, "#37474F")
  polygon({ w - 255, h - 205 + kick, w - 230, h - 300 + kick, w - 205, h - 305 + kick, w - 205, h - 215 + kick }, "#546E7A")
  if flash > 0 then
    triangle(w - 230, h - 300, w - 190, h - 360, w - 250, h - 350, "#FFEB3B")
    triangle(w - 230, h - 300, w - 205, h - 370, w - 175, h - 320, "#FF9800")
  end
  if hurt > 0 then rect(0, 0, w, h, "#E5393540") end
  rect(20, h - 70, 260, 50, "#00000099")
  text("HP " .. math.max(0, math.floor(p.hp)) .. "    SCORE " .. score, 36, h - 60, 28, "white")
  text("のこり " .. #enemies, 20, 20, 28, "white", "black")
  if over then
    rect(0, h / 2 - 70, w, 140, "#000000AA")
    local s = (#enemies == 0 and "全部たおした!" or "やられた…") .. "   R でもう一度"
    text(s, w / 2 - text_width(s, 44) / 2, h / 2 - 22, 44, "white")
  elseif not locked then
    local s = "クリックでマウス操作 (見回す・撃つ) / WASD で歩く"
    text(s, w / 2 - text_width(s, 30) / 2, h / 2 + 60, 30, "white", "black")
  end
end
