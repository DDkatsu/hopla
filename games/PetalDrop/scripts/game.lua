-- ペタルドロップ: 花びらのブロックを積んで、横1列をそろえて消す落ち物パズル
-- ブロックは 2・3・5 マスの形。同じ色だけで1列そろえると「満開」でスコア3倍

local COLS, ROWS, CELL = 10, 20, 32
local FX, FY = 480, 40                 -- 盤面の左上

-- 花びらの色 (落ちてくる形ごとにランダムで1色)
local PETALS = {
  { base = "#FF6FAE", light = "#FFB3D4", dark = "#C2447F" },  -- さくら
  { base = "#FFC93D", light = "#FFE69A", dark = "#C48F12" },  -- たんぽぽ
  { base = "#5BB8FF", light = "#A9DBFF", dark = "#2F7FC2" },  -- あじさい
}

-- 形: n × n の箱の中のマス (箱の中で回す)
local SHAPES = {
  { name = "め",   n = 2, w = 3, cells = { {0,0}, {1,0} } },
  { name = "えだ", n = 3, w = 3, cells = { {0,1}, {1,1}, {2,1} } },
  { name = "は",   n = 2, w = 3, cells = { {0,0}, {0,1}, {1,1} } },
  { name = "つぼみ", n = 3, w = 2, cells = { {0,0}, {1,0}, {0,1}, {1,1}, {0,2} } },
  { name = "はち", n = 3, w = 2, cells = { {0,1}, {2,1}, {0,2}, {1,2}, {2,2} } },
  { name = "はな", n = 3, w = 1, cells = { {1,0}, {0,1}, {1,1}, {2,1}, {1,2} } },
}

local grid        -- grid[r][c] = 色番号 (0 は空)
local cur         -- 落ちている形 { shape, cells, x, y, color }
local queue       -- 次に来る形
local bag = {}
local state = "title"   -- title / play / clearing / pause / over
local score, lines, level, best = 0, 0, 1, 0
local fall_t, lock_t, lock_moves = 0, 0, 0
local das_dir, das_t = 0, 0
local clearing_rows, clear_t, clear_bloom = {}, 0, {}
local pop_t, pop_n = -9, 0      -- 点数の文字が続けて出た時に重ならないよう、少しずつ下へずらす
local combo = 0
local petals_bg = {}
local over_t = 0

-- ===== 盤面 =====
local function new_grid()
  grid = {}
  for r = 1, ROWS do
    grid[r] = {}
    for c = 1, COLS do grid[r][c] = 0 end
  end
end

local function cell_free(c, r)
  if c < 1 or c > COLS or r > ROWS then return false end
  if r < 1 then return true end          -- 盤面より上ははみ出してもよい
  return grid[r][c] == 0
end

local function rotate_cells(cells, n, dir)
  local out = {}
  for i, p in ipairs(cells) do
    if dir > 0 then out[i] = { n - 1 - p[2], p[1] } else out[i] = { p[2], n - 1 - p[1] } end
  end
  return out
end

local function fits(cells, x, y)
  for _, p in ipairs(cells) do
    if not cell_free(x + p[1], y + p[2]) then return false end
  end
  return true
end

-- ===== 次の形を選ぶ (重みつきの袋。小さい形が多め) =====
local function refill_bag()
  for i, s in ipairs(SHAPES) do
    for _ = 1, s.w do table.insert(bag, i) end
  end
  shuffle(bag)
end

local function next_piece()
  if #bag == 0 then refill_bag() end
  local i = table.remove(bag)
  return { shape = SHAPES[i], color = random(1, #PETALS) }
end

local function spawn_piece()
  local p = table.remove(queue, 1)
  table.insert(queue, next_piece())
  local s = p.shape
  cur = { shape = s, cells = {}, x = math.floor((COLS - s.n) / 2) + 1, y = 0, color = p.color }
  for i, q in ipairs(s.cells) do cur.cells[i] = { q[1], q[2] } end
  -- 形の一番上が盤面の1行目に来るように
  local top = 99
  for _, q in ipairs(cur.cells) do top = math.min(top, q[2]) end
  cur.y = 1 - top
  fall_t, lock_t, lock_moves = 0, 0, 0
  if not fits(cur.cells, cur.x, cur.y) then
    cur.y = cur.y - 1
    if not fits(cur.cells, cur.x, cur.y) then return false end
  end
  return true
end

local function ghost_y()
  local y = cur.y
  while fits(cur.cells, cur.x, y + 1) do y = y + 1 end
  return y
end

-- ===== 動かす =====
local function try_move(dx, dy)
  if fits(cur.cells, cur.x + dx, cur.y + dy) then
    cur.x, cur.y = cur.x + dx, cur.y + dy
    if lock_t > 0 and lock_moves < 15 then lock_t = 0; lock_moves = lock_moves + 1 end
    return true
  end
  return false
end

local KICKS = { {0,0}, {-1,0}, {1,0}, {0,-1}, {-2,0}, {2,0}, {-1,-1}, {1,-1} }
local function try_rotate(dir)
  local cells = rotate_cells(cur.cells, cur.shape.n, dir)
  for _, k in ipairs(KICKS) do
    if fits(cells, cur.x + k[1], cur.y + k[2]) then
      cur.cells, cur.x, cur.y = cells, cur.x + k[1], cur.y + k[2]
      if lock_t > 0 and lock_moves < 15 then lock_t = 0; lock_moves = lock_moves + 1 end
      sound("sounds/turn.wav", 0.5)
      return true
    end
  end
  return false
end

local function fall_interval()
  return math.max(0.05, 0.8 * 0.84 ^ (level - 1))
end

local function cell_xy(c, r) return FX + (c - 1) * CELL, FY + (r - 1) * CELL end

-- ===== 置く・消す =====
local function find_full_rows()
  local rows, bloom = {}, {}
  for r = 1, ROWS do
    local full, same, first = true, true, grid[r][1]
    for c = 1, COLS do
      if grid[r][c] == 0 then full = false; break end
      if grid[r][c] ~= first then same = false end
    end
    if full then rows[#rows + 1] = r; bloom[r] = same end
  end
  return rows, bloom
end

local function game_over()
  state = "over"
  over_t = 0
  stop_music()
  sound("sounds/over.wav", 0.7)
  shake(10, 0.4)
  if score > best then
    best = score
    save("best", best)
  end
end

local function lock_piece()
  local above = false
  for _, p in ipairs(cur.cells) do
    local c, r = cur.x + p[1], cur.y + p[2]
    if r < 1 then above = true else grid[r][c] = cur.color end
  end
  cur = nil
  sound("sounds/land.wav", 0.5)
  if above then game_over(); return end
  local rows, bloom = find_full_rows()
  if #rows > 0 then
    state = "clearing"
    clearing_rows, clear_bloom, clear_t = rows, bloom, 0
    local blooms = 0
    for _, r in ipairs(rows) do if bloom[r] then blooms = blooms + 1 end end
    combo = combo + 1
    local base = ({ 100, 300, 600, 1000 })[math.min(#rows, 4)] + math.max(0, #rows - 4) * 500
    local gain = base * level * (blooms > 0 and 3 or 1) + (combo > 1 and 50 * (combo - 1) * level or 0)
    score = score + gain
    local midr = rows[math.ceil(#rows / 2)]
    local _, y = cell_xy(1, midr)
    if time() - pop_t < 1 then pop_n = (pop_n + 1) % 3 else pop_n = 0 end
    pop_t = time()
    local py = math.min(y - 14, FY + 120 + pop_n * 96)
    if blooms > 0 then
      sound("sounds/bloom.wav", 0.8)
      float_text(tr("満開! +{1}", gain), FX + COLS * CELL / 2, py, "#FFE4F2", 44)
      for _, r in ipairs(rows) do
        if bloom[r] then
          local _, ry = cell_xy(1, r)
          particles(FX + COLS * CELL / 2, ry + CELL / 2, "confetti")
          particles(FX + COLS * CELL / 2, ry + CELL / 2, "hearts")
        end
      end
      flash("#FFE4F2", 0.3)
    else
      sound("sounds/clear.wav", 0.6)
      float_text("+" .. gain, FX + COLS * CELL / 2, py, "#FFF3B0", 44)
    end
    if combo > 1 then float_text(tr("{1} れんさ!", combo), FX + COLS * CELL / 2, py + 48, "#FFFFFF", 34) end
    if #rows >= 3 then shake(6, 0.25) end
    for _, r in ipairs(rows) do
      for c = 1, COLS do
        local x, y2 = cell_xy(c, r)
        if c % 2 == 1 then particles(x + CELL / 2, y2 + CELL / 2, "sparks", PETALS[grid[r][c]].light, 6) end
      end
    end
  else
    combo = 0
    if not spawn_piece() then game_over() end
  end
end

local function finish_clear()
  -- 消える行を取りのぞいて、上に空の行を足す
  local keep = {}
  local del = {}
  for _, r in ipairs(clearing_rows) do del[r] = true end
  for r = 1, ROWS do if not del[r] then keep[#keep + 1] = grid[r] end end
  local n = ROWS - #keep
  grid = {}
  for r = 1, n do
    grid[r] = {}
    for c = 1, COLS do grid[r][c] = 0 end
  end
  for _, row in ipairs(keep) do grid[#grid + 1] = row end
  local before = level
  lines = lines + n
  level = math.floor(lines / 8) + 1
  if level > before then
    sound("sounds/level.wav", 0.7)
    float_text(tr("レベル {1}!", level), FX + COLS * CELL / 2, FY + 200, "#A9DBFF", 44)
  end
  clearing_rows = {}
  state = "play"
  if not spawn_piece() then game_over() end
end

local function hard_drop()
  local gy = ghost_y()
  local d = gy - cur.y
  cur.y = gy
  score = score + d * 2
  local x = FX + (cur.x - 1) * CELL + cur.shape.n * CELL / 2
  particles(x, FY + (gy + 1) * CELL, "sparks", PETALS[cur.color].light, 8)
  shake(3, 0.12)
  lock_piece()
end

local function start_game()
  new_grid()
  queue, bag = {}, {}
  for _ = 1, 3 do table.insert(queue, next_piece()) end
  score, lines, level, combo = 0, 0, 1, 0
  state = "play"
  spawn_piece()
  music("sounds/bgm.ogg", 0.35)
end

-- ===== Hopla から呼ばれる =====
function start()
  best = load_save("best", 0)
  new_grid()
  queue = {}
  background_effect("gradient", "#2A1A44", "#101828", 0.3)
  for i = 1, 26 do
    petals_bg[i] = { x = random() * width(), y = random() * height(), s = 4 + random() * 8, v = 20 + random() * 40, ph = random() * 6.28, c = random(1, 3) }
  end
end

function update(dt)
  for _, p in ipairs(petals_bg) do
    p.y = p.y + p.v * dt
    p.x = p.x + math.sin(time() + p.ph) * 20 * dt
    if p.y > height() + 10 then p.y = -10; p.x = random() * width() end
  end

  if state == "title" then
    if key_pressed("enter") or key_pressed("space") then start_game() end
    return
  end
  if state == "over" then
    over_t = over_t + dt
    if over_t > 1 and key_pressed("enter") then start_game() end
    return
  end
  if state == "pause" then
    if key_pressed("p") or key_pressed("escape") then state = "play"; music("sounds/bgm.ogg", 0.35) end
    return
  end
  if state == "clearing" then
    clear_t = clear_t + dt
    if clear_t >= 0.35 then finish_clear() end
    return
  end

  -- ここから play
  if key_pressed("p") or key_pressed("escape") then state = "pause"; stop_music(); return end

  -- 左右 (押しっぱなしで連続して動く)
  local dir = 0
  if key("left") then dir = -1 elseif key("right") then dir = 1 end
  if dir ~= 0 then
    if dir ~= das_dir then
      das_dir, das_t = dir, 0
      if try_move(dir, 0) then sound("sounds/move.wav", 0.3) end
    else
      das_t = das_t + dt
      while das_t > 0.17 do
        das_t = das_t - 0.05
        if try_move(dir, 0) then sound("sounds/move.wav", 0.2) end
      end
    end
  else das_dir = 0 end

  if key_pressed("up") or key_pressed("x") then try_rotate(1) end
  if key_pressed("z") then try_rotate(-1) end
  if key_pressed("space") then hard_drop(); return end

  -- 落ちる
  local interval = fall_interval()
  if key("down") then interval = math.min(interval, 0.035) end
  fall_t = fall_t + dt
  while fall_t >= interval do
    fall_t = fall_t - interval
    if try_move(0, 1) then
      if key("down") then score = score + 1 end
    else break end
  end

  -- 床についたら少し待ってから置く
  if not fits(cur.cells, cur.x, cur.y + 1) then
    lock_t = lock_t + dt
    if lock_t >= 0.5 then lock_piece() end
  else lock_t = 0 end
end

-- ===== 描く =====
-- 小さな5枚の花 (ブロックの模様)
local function flower(cx, cy, r, petal, heart)
  for k = 0, 4 do
    local a = -math.pi / 2 + k * math.pi * 2 / 5
    circle(cx + math.cos(a) * r, cy + math.sin(a) * r, r * 0.72, petal)
  end
  circle(cx, cy, r * 0.55, heart)
end

-- 角を丸めた四角 (中を塗る)
local function round_box(x, y, w, h, r, color)
  rect(x + r, y, w - r * 2, h, color)
  rect(x, y + r, w, h - r * 2, color)
  circle(x + r, y + r, r, color); circle(x + w - r, y + r, r, color)
  circle(x + r, y + h - r, r, color); circle(x + w - r, y + h - r, r, color)
end

local function draw_block(x, y, size, color)
  local p = PETALS[color]
  local r = math.max(2, size * 0.18)
  round_box(x + 1, y + 1, size - 2, size - 2, r, p.dark)
  round_box(x + 2, y + 2, size - 4, size - 6, r - 1, p.base)
  rect(x + r + 1, y + 3, size - r * 2 - 2, math.max(1, size * 0.08), p.light)   -- 上のつや
  flower(x + size / 2, y + size / 2 - size * 0.02, size * 0.17, p.light, "#FFFFFF")
end

local function draw_cell(x, y, color, alpha)
  set_alpha(alpha or 1)
  draw_block(x, y, CELL, color)
  set_alpha(1)
end

local function draw_mini(piece, x, y, size)
  local s = piece.shape
  local minx, miny, maxx, maxy = 9, 9, -9, -9
  for _, q in ipairs(s.cells) do
    minx, miny = math.min(minx, q[1]), math.min(miny, q[2])
    maxx, maxy = math.max(maxx, q[1]), math.max(maxy, q[2])
  end
  local bw, bh = (maxx - minx + 1) * size, (maxy - miny + 1) * size
  for _, q in ipairs(s.cells) do
    draw_block(x - bw / 2 + (q[1] - minx) * size, y - bh / 2 + (q[2] - miny) * size, size, piece.color)
  end
end

local function panel(x, y, w, h)
  set_alpha(0.92)   -- 後ろの花びらが盤や文字の上に重なって見えないように
  rect(x, y, w, h, "#0E0A18")
  set_alpha(1)
  rect_line(x, y, w, h, "#4B3A6E", 2)
end

local function centered(s, cx, y, size, color)
  text(s, cx - text_width(s, size) / 2, y, size, color, "#140E22")
end

function draw()
  -- 背景の花びら
  -- くるくる回りながら舞う、先のとがった花びらの形
  for _, p in ipairs(petals_bg) do
    local a = time() * (0.6 + p.v / 60) + p.ph
    local ca, sa = math.cos(a), math.sin(a)
    local len, wid = p.s * 2.2, p.s * 0.9 * (0.55 + 0.45 * math.abs(math.sin(time() * 1.3 + p.ph)))
    local pts = {}
    for k = 0, 11 do
      local t = k / 11
      local along, side = (t - 0.5) * len, math.sin(t * math.pi) ^ 0.8 * wid
      pts[#pts + 1] = p.x + along * ca - side * sa
      pts[#pts + 1] = p.y + along * sa + side * ca
    end
    for k = 11, 0, -1 do
      local t = k / 11
      local along, side = (t - 0.5) * len, -math.sin(t * math.pi) ^ 0.8 * wid * 0.7
      pts[#pts + 1] = p.x + along * ca - side * sa
      pts[#pts + 1] = p.y + along * sa + side * ca
    end
    set_alpha(0.4)
    polygon(pts, PETALS[p.c].light)
  end
  set_alpha(1)

  -- 左の欄: 題の下の飾りと、操作の説明のカード
  for k = 0, 2 do flower(78 + k * 34, 120, 8, PETALS[k + 1].base, "#FFFFFF") end
  do   -- 訳の長さは言語で変わるので、盤にかからない幅まで字を小さくする
    local s, z = tr("花びらを積んで 列をそろえよう"), 18
    while z > 12 and text_width(s, z) > 280 do z = z - 1 end
    text(s, 176, 111 + (18 - z) / 2, z, "#CDBFE6")
  end
  panel(44, 410, 384, 266)   -- 説明の 8 行 (20 の字で 1 行 30) が入る高さ
  rect(44, 410, 6, 266, "#FF6FAE")
  -- 「満開」の見本: 同じ色の列
  -- 満開の見本も説明と同じカードに入れ、左の欄の空きを埋める
  panel(44, 160, 384, 200)
  rect(44, 160, 6, 200, "#FFC93D")
  text(tr("「満開」= 同じ色だけの1列"), 64, 176, 20, "#E6DAFF")
  local glow = 0.18 + 0.12 * math.sin(time() * 3)
  round_box(56, 208, 360, 46, 12, { 40 + 200 * glow, 24 + 80 * glow, 50 + 120 * glow })
  for c = 0, 9 do draw_block(64 + c * 34, 216, 30, 1) end
  text(tr("スコア"), 64, 276, 22, "#CDBFE6")
  text(tr("3倍!"), 64 + text_width(tr("スコア") .. " ", 22), 266, 40, "#FFC93D", "#3A1A10")
  for k = 0, 2 do
    local fx = 300 + k * 38
    flower(fx, 300 + math.sin(time() * 2 + k) * 3, 11, PETALS[1].base, "#FFF3B0")
  end

  -- 盤面
  -- 盤の外まわり: ふちにやわらかい光と二重の枠、四すみに花 (灰色の細い線だけにしない)
  do
    local bx, by, bw, bh = FX - 8, FY - 8, COLS * CELL + 16, ROWS * CELL + 16
    for k = 1, 4 do
      set_alpha(0.08)
      round_box(bx - k * 4, by - k * 4, bw + k * 8, bh + k * 8, 10 + k * 4, "#FF6FAE")
    end
    set_alpha(1)
    panel(bx, by, bw, bh)
    rect_line(bx - 4, by - 4, bw + 8, bh + 8, "#FF8FC0", 2)
    rect_line(bx + 3, by + 3, bw - 6, bh - 6, "#2A2044", 1)
    for _, q in ipairs({ { bx - 4, by - 4 }, { bx + bw + 4, by - 4 }, { bx - 4, by + bh + 4 }, { bx + bw + 4, by + bh + 4 } }) do
      flower(q[1], q[2], 9, PETALS[1].base, "#FFF3B0")
    end
  end
  for r = 1, ROWS do
    for c = 1, COLS do
      local x, y = cell_xy(c, r)
      if (r + c) % 2 == 0 then set_alpha(0.25); rect(x, y, CELL, CELL, "#2E2350"); set_alpha(1) end
    end
  end
  if grid then
    for r = 1, ROWS do
      local flashing = state == "clearing" and contains(clearing_rows, r)
      for c = 1, COLS do
        local v = grid[r][c]
        if v ~= 0 then
          local x, y = cell_xy(c, r)
          if flashing then
            -- 消える列: ブロックがふくらみながら、その花の色に光って消える (白く塗りつぶさない)
            local k = clear_t / 0.35
            local grow = k * 6
            set_alpha((1 - k) * 0.55)
            round_box(x + 1 - grow, y + 1 - grow, CELL - 2 + grow * 2, CELL - 2 + grow * 2, 8, PETALS[v].light)
            set_alpha(1)
            draw_cell(x, y, v, 1 - k)
          else
            draw_cell(x, y, v)
          end
        end
      end
    end
  end

  if cur and (state == "play" or state == "pause") then
    -- 落ちる先の影
    local gy = ghost_y()
    for _, p in ipairs(cur.cells) do
      local r = gy + p[2]
      if r >= 1 then
        local x, y = cell_xy(cur.x + p[1], r)
        local gc = PETALS[cur.color].base
        -- 中は塗らず、同じ色のふち線と小さな花の点だけ (濁った色のブロックに見えないように)
        set_alpha(0.08); rect(x + 3, y + 3, CELL - 6, CELL - 6, gc)
        set_alpha(0.6); rect_line(x + 3, y + 3, CELL - 6, CELL - 6, PETALS[cur.color].light, 2)
        set_alpha(0.3); circle(x + CELL / 2, y + CELL / 2, 4, "#FFFFFF")
        set_alpha(1)
      end
    end
    for _, p in ipairs(cur.cells) do
      local r = cur.y + p[2]
      if r >= 1 then
        local x, y = cell_xy(cur.x + p[1], r)
        draw_cell(x, y, cur.color)
      end
    end
  end

  -- 右のパネル: 次の形・スコア
  local px = FX + COLS * CELL + 40
  local PW = 396   -- 左の欄と同じ幅にして、画面の左右の余白をそろえる
  panel(px, FY - 8, PW, 300)
  text(tr("つぎ"), px + 16, FY + 2, 26, "#CDBFE6")
  if queue then
    -- 次の形は光る枠の中に大きく、その先の2つは小さな枠に並べる
    local gl = 0.5 + 0.5 * math.sin(time() * 3)
    round_box(px + 20, FY + 40, PW - 40, 110, 14, { 90 + 60 * gl, 40 + 30 * gl, 90 + 40 * gl })
    round_box(px + 26, FY + 46, PW - 52, 98, 10, "#1A1230")
    local sw = (PW - 52) / 2
    for i = 2, 3 do
      local sx = px + 20 + (i - 2) * (sw + 12)
      round_box(sx, FY + 166, sw, 108, 10, "#2A2044")
      round_box(sx + 3, FY + 169, sw - 6, 102, 8, "#150F26")
    end
    for i, q in ipairs(queue) do
      if i == 1 then draw_mini(q, px + PW / 2, FY + 95, 30)
      elseif i <= 3 then draw_mini(q, px + 20 + (i - 2) * (sw + 12) + sw / 2, FY + 220, 22) end
    end
  end

  -- 数字の板: 上にスコアを大きく、下にライン・レベル・ベストを3つ並べる
  panel(px, FY + 310, PW, 232)
  text(tr("スコア"), px + 20, FY + 324, 22, "#CDBFE6")
  text(tostring(score), px + 20, FY + 350, 48, "#FFE69A", "#140E22")
  rect(px + 20, FY + 418, PW - 40, 2, "#2A2044")
  local cw = (PW - 40) / 3
  local function cellv(i, label, value, color)
    local x = px + 20 + (i - 1) * cw
    if i > 1 then rect(x - 6, FY + 432, 2, 92, "#2A2044") end
    text(label, x + 6, FY + 434, 20, "#CDBFE6")
    text(tostring(value), x + 6, FY + 462, 36, color, "#140E22")
  end
  cellv(1, tr("ライン"), lines, "white")
  cellv(2, tr("レベル"), level, "#A9DBFF")
  cellv(3, tr("ベスト"), best, "#FFB3D4")

  -- 状態ごとの表示 (盤の上にカードを出す)
  local cx = FX + COLS * CELL / 2
  local function card(y, h, edge)
    local x, w = FX + 14, COLS * CELL - 28
    set_alpha(0.5); round_box(x + 4, y + 6, w, h, 12, "#05030A"); set_alpha(1)
    round_box(x, y, w, h, 12, edge)
    round_box(x + 3, y + 3, w - 6, h - 6, 10, "#1A1230")
  end
  local function button(label, y)
    local w = text_width(label, 20) + 44
    local on = math.floor(time() * 2) % 2 == 0
    round_box(cx - w / 2, y, w, 40, 20, on and "#FF8FC0" or "#E0609A")
    text(label, cx - text_width(label, 20) / 2, y + 9, 20, "#2A0E1E")
  end
  if state == "title" then
    -- 空っぽの盤にしないよう、下に花のブロックを積んだ見本と、ゆっくり落ちる形を見せる
    local demo = { "1122233311", "1212333121", "2211132233", "3322211123" }
    for i, row in ipairs(demo) do
      for c = 1, COLS do
        local v = tonumber(row:sub(c, c))
        local x, y = cell_xy(c, ROWS - #demo + i)
        if not (i == 1 and (c == 4 or c == 5)) then set_alpha(0.85); draw_cell(x, y, v); set_alpha(1) end
      end
    end
    local ft = (time() * 0.5) % 1
    for _, p in ipairs({ { 4, 0 }, { 5, 0 }, { 5, 1 } }) do
      local x, y = cell_xy(p[1], 1 + p[2])
      set_alpha(0.8 * math.min(1, (1 - ft) * 3)); draw_cell(x, y + ft * CELL * 3, 1); set_alpha(1)
    end
    card(FY + 186, 240, "#FF6FAE")
    for k = 0, 2 do flower(cx - 40 + k * 40, FY + 216, 10, PETALS[k + 1].base, "#FFFFFF") end
    centered(tr("ペタルドロップ"), cx, FY + 244, 36, "#FFD6EC")
    centered(tr("花びらを積んで 列をそろえよう"), cx, FY + 298, 18, "#CDBFE6")
    button(tr("Enter で はじめる"), FY + 350)
    centered("ver 1.2", cx, FY + 400, 16, "#9C8CC0")
    language_button(px + PW - 118, FY + 560, 18, "#FFD6EC", "#2A2044")   -- 言語の切りかえ (押すと次の言語)   -- このゲームの版 (project.lua の version と同じにする)。右下はスマホの B ボタンに隠れるのでカードの中に
  elseif state == "pause" then
    card(FY + 250, 130, "#A9DBFF")
    centered(tr("ひとやすみ"), cx, FY + 272, 38, "white")
    centered(tr("P でつづける"), cx, FY + 326, 20, "#CDBFE6")
  elseif state == "over" then
    -- 盤は上から順に暗くして、しおれたように見せる
    local dk = math.min(1, over_t / 0.8)
    set_alpha(0.75 * dk); rect(FX, FY, COLS * CELL, ROWS * CELL * dk, "#0A0614"); set_alpha(1)
    card(FY + 170, 290, "#FFB3D4")
    for k = 0, 2 do flower(cx - 116 + k * 20, FY + 212, 6, PETALS[k + 1].base, "#FFFFFF"); flower(cx + 76 + k * 20, FY + 212, 6, PETALS[3 - k].base, "#FFFFFF") end
    centered(tr("おしまい"), cx, FY + 192, 42, "#FFB3D4")
    centered(tr("スコア {1}", score), cx, FY + 256, 30, "#FFE69A")
    if score >= best and score > 0 then centered(tr("ベスト更新!"), cx, FY + 298, 24, "#FFC93D") end
    rect(FX + 44, FY + 336, COLS * CELL - 88, 2, "#3A2C5A")
    centered(tr("ライン {1}   レベル {2}", lines, level), cx, FY + 348, 20, "#CDBFE6")
    if over_t > 1 then button(tr("Enter で もう一度"), FY + 390) end
  end
end
