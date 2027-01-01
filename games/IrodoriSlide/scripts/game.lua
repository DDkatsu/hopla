-- いろどりスライド: ペンキのしずく「ぺとん」をすべらせて、床を全部ぬるパズル
-- ぺとんは壁にぶつかるまで止まれない。同じ所を何度通ってもよい

local LEVELS = require("scripts.levels")

local PAINTS = {
  { "#FF7A8A", "#FFC2CA" }, { "#FFB347", "#FFDDA6" }, { "#7BD389", "#C4EFC9" },
  { "#5DB7F5", "#B5DEFB" }, { "#A98BF5", "#D9CCFB" }, { "#F57BC4", "#FBC6E6" },
}

local state = "select"        -- select / play / clear
local cursor = 1
local progress                 -- progress[i] = 星の数 (0 ならまだ)
local lv, rows, W, H, tile, ox, oy
local painted, todo
local px, py                   -- ぺとんのマス
local moves, history
local moving                   -- { path = {...}, i = 1, t = 0, dx, dy }
local face_dx, face_dy = 0, 1
local squash = 0
local clear_t = 0
local stars_got = 0
local total = 1                -- その面の床の数 (ぬった割合の帯に使う)

local function paint_of(i) return PAINTS[(i - 1) % #PAINTS + 1] end
-- "#RRGGBB" を k 倍の明るさに (ぺとんの体を床より一段こくする)
local function shade(hex, k)
  local r, g, b = tonumber(hex:sub(2, 3), 16), tonumber(hex:sub(4, 5), 16), tonumber(hex:sub(6, 7), 16)
  return { math.floor(r * k), math.floor(g * k), math.floor(b * k) }
end

local function is_wall(x, y)
  local r = rows[y]
  if not r then return true end
  return r:sub(x, x) == "#" or r:sub(x, x) == ""
end

local function key_of(x, y) return y * 100 + x end

local function load_level(i)
  lv = i
  rows = LEVELS[i].map
  H, W = #rows, #rows[1]
  tile = math.floor(math.min(64, 520 / H, 1000 / W))
  ox = math.floor(640 - W * tile / 2)
  oy = math.floor(390 - H * tile / 2)
  painted, todo = {}, 0
  for y = 1, H do
    for x = 1, W do
      local ch = rows[y]:sub(x, x)
      if ch ~= "#" then todo = todo + 1 end
      if ch == "S" then px, py = x, y end
    end
  end
  total = todo
  painted[key_of(px, py)] = true
  todo = todo - 1
  moves, history, moving = 0, {}, nil
  face_dx, face_dy = 0, 1
  state = "play"
end

local function copy(t) local c = {}; for k, v in pairs(t) do c[k] = v end; return c end

local function star_count()
  local b = LEVELS[lv].best
  if moves <= b then return 3 elseif moves <= b + 3 then return 2 else return 1 end
end

local function finish_level()
  state = "clear"
  clear_t = 0
  stars_got = star_count()
  if stars_got > (progress[lv] or 0) then
    progress[lv] = stars_got
    save("progress", progress)
  end
  sound("sounds/clear.wav", 0.7)
  local cx, cy = ox + W * tile / 2, oy + H * tile / 2
  particles(cx, cy, "confetti")
  particles(cx, cy - 80, "confetti")
end

local function try_slide(dx, dy)
  local path = {}
  local x, y = px, py
  while not is_wall(x + dx, y + dy) do
    x, y = x + dx, y + dy
    path[#path + 1] = { x, y }
  end
  face_dx, face_dy = dx, dy
  if #path == 0 then
    sound("sounds/bump.wav", 0.4)
    squash = 0.25
    return
  end
  table.insert(history, { px = px, py = py, painted = copy(painted), todo = todo, moves = moves })
  moves = moves + 1
  moving = { path = path, i = 1, t = 0, dx = dx, dy = dy, fx = px, fy = py }
  sound("sounds/slide.wav", 0.35)
end

local function undo()
  local h = table.remove(history)
  if not h then return end
  px, py, painted, todo, moves = h.px, h.py, h.painted, h.todo, h.moves
  moving = nil
  sound("sounds/undo.wav", 0.4)
end

-- 画面のボタン (タッチやマウスでも もどす・やりなおし・ステージ選び ができる)
local BUTTONS = {
  { id = "undo",  label = "もどす",       x = 760,  y = 70, w = 150, h = 46 },
  { id = "retry", label = "やりなおし",   x = 922,  y = 70, w = 150, h = 46 },
  { id = "back",  label = "ステージ選び", x = 1084, y = 70, w = 160, h = 46 },
}
local function button_at(mx, my)
  for _, b in ipairs(BUTTONS) do
    if mx >= b.x and mx < b.x + b.w and my >= b.y and my < b.y + b.h then return b.id end
  end
end

local function unlocked(i) return i == 1 or (progress[i - 1] or 0) > 0 end

-- ===== Hopla から呼ばれる =====
function start()
  progress = load_save("progress", {})
  background_effect("gradient", "#FFF6E8", "#E6F0FF", 0.2)
  music("sounds/bgm.ogg", 0.3)
  for i = 1, #LEVELS do if unlocked(i) then cursor = i end end
end

local function update_select()
  local cols = 4
  if key_pressed("right") and cursor < #LEVELS then cursor = cursor + 1; sound("sounds/select.wav", 0.3) end
  if key_pressed("left") and cursor > 1 then cursor = cursor - 1; sound("sounds/select.wav", 0.3) end
  if key_pressed("down") and cursor + cols <= #LEVELS then cursor = cursor + cols; sound("sounds/select.wav", 0.3) end
  if key_pressed("up") and cursor - cols >= 1 then cursor = cursor - cols; sound("sounds/select.wav", 0.3) end
  -- マウスでも選べる
  for i = 1, #LEVELS do
    local bx, by = 340 + ((i - 1) % cols) * 160, 210 + math.floor((i - 1) / cols) * 150
    if mouse_x() >= bx and mouse_x() < bx + 130 and mouse_y() >= by and mouse_y() < by + 120 then
      if mouse_pressed("left") then
        cursor = i
        if unlocked(i) then load_level(i); return end
      end
    end
  end
  if (key_pressed("enter") or key_pressed("space")) and unlocked(cursor) then load_level(cursor) end
end

function update(dt)
  squash = math.max(0, squash - dt)
  if state == "select" then update_select(); return end

  if state == "clear" then
    clear_t = clear_t + dt
    if clear_t > 0.6 then
      if key_pressed("enter") or key_pressed("space") or mouse_pressed("left") then
        if lv < #LEVELS then load_level(lv + 1) else state = "select"; cursor = lv end
      elseif key_pressed("r") then load_level(lv)
      elseif key_pressed("escape") then state = "select" end
    end
    return
  end

  -- play
  local btn = mouse_pressed("left") and button_at(mouse_x(), mouse_y())
  if key_pressed("escape") or btn == "back" then state = "select"; cursor = lv; return end
  if key_pressed("r") or btn == "retry" then load_level(lv); sound("sounds/undo.wav", 0.4); return end
  if key_pressed("z") or key_pressed("backspace") or btn == "undo" then undo(); return end

  if moving then
    moving.t = moving.t + dt * 18
    while moving and moving.t >= 1 do
      moving.t = moving.t - 1
      local c = moving.path[moving.i]
      moving.fx, moving.fy = px, py
      px, py = c[1], c[2]
      local k = key_of(px, py)
      if not painted[k] then
        painted[k] = true
        todo = todo - 1
        sound("sounds/paint.wav", 0.15)
      end
      moving.i = moving.i + 1
      if moving.i > #moving.path then
        squash = 0.18
        moving = nil
        if todo == 0 then finish_level() end
      end
    end
    return
  end

  if key_pressed("left") then try_slide(-1, 0)
  elseif key_pressed("right") then try_slide(1, 0)
  elseif key_pressed("up") then try_slide(0, -1)
  elseif key_pressed("down") then try_slide(0, 1) end
end

-- ===== 描く =====
local function centered(s, cx, y, size, color)
  text(s, cx - text_width(s, size) / 2, y, size, color)
end

-- 角を丸めた四角 (中を塗る)
local function round_box(x, y, w, h, r, color)
  r = math.min(r, w / 2, h / 2)
  rect(x + r, y, w - r * 2, h, color)
  rect(x, y + r, w, h - r * 2, color)
  circle(x + r, y + r, r, color); circle(x + w - r, y + r, r, color)
  circle(x + r, y + h - r, r, color); circle(x + w - r, y + h - r, r, color)
end

local function star(cx, cy, r, on)
  -- 先のとがった5角の星 (フチ・中・つや)
  local function pts(rr, dy)
    local t = {}
    for i = 0, 9 do
      local a = math.rad(-90 + i * 36)
      local k = (i % 2 == 0) and rr or rr * 0.45
      t[#t + 1] = cx + math.cos(a) * k; t[#t + 1] = cy + (dy or 0) + math.sin(a) * k
    end
    return t
  end
  polygon(pts(r + math.max(2, r * 0.18)), on and "#B5741A" or "#FFFFFF")
  polygon(pts(r), on and "#FFC233" or "#D8D2C6")
  if on then polygon(pts(r * 0.5, -r * 0.12), "#FFE38A") end
end

-- 背景のペンキのはね: 画面のすみに、うすい色の大きなしみと小さなしずく (位置は決まった場所)
local SPLATS = {
  { 70, 640, 120, 1 }, { 1210, 600, 100, 2 }, { 1180, 150, 80, 4 }, { 110, 190, 70, 5 },
  { 250, 560, 40, 3 }, { 1050, 660, 50, 6 }, { 1250, 380, 44, 1 }, { 30, 420, 36, 4 },
}
-- 背景の色 (クリーム) とまぜた色を、重ねても濃くならないよう不透明で描く
local function soft(hex, k)
  local r, g, b = tonumber(hex:sub(2, 3), 16), tonumber(hex:sub(4, 5), 16), tonumber(hex:sub(6, 7), 16)
  return { math.floor(255 + (r - 255) * k), math.floor(246 + (g - 246) * k), math.floor(236 + (b - 236) * k) }
end
local function splat(x, y, r, col)
  circle(x, y, r, col)
  for k = 0, 5 do
    local ang = k * 1.05 + r * 0.02
    circle(x + math.cos(ang) * r * 0.78, y + math.sin(ang) * r * 0.78, r * (0.34 + (k % 2) * 0.1), col)
    local d = r * (1.35 + (k % 3) * 0.22)
    circle(x + math.cos(ang + 0.5) * d, y + math.sin(ang + 0.5) * d, r * (0.07 + (k % 2) * 0.05), col)
  end
end
local function draw_bg(single)
  for i, s in ipairs(SPLATS) do
    local p = single or paint_of(s[4])
    splat(s[1], s[2], s[3], soft(p[1], 0.22))
    circle(s[1] - s[3] * 0.3, s[2] - s[3] * 0.3, s[3] * 0.16, soft(p[1], 0.1))   -- つや
  end
end

local function draw_select()
  draw_bg()
  -- ロゴ: 1字ずつペンキの色で、白いふちと濃い影。ところどころ下にしずくがたれる
  local title, size = tr("いろどりスライド"), 64
  local chars = {}
  for _, c in utf8.codes(title) do chars[#chars + 1] = utf8.char(c) end
  local tw = 0
  for _, ch in ipairs(chars) do tw = tw + text_width(ch, size) + 4 end
  local x = 640 - tw / 2
  for i, ch in ipairs(chars) do
    local p = paint_of(i)
    local bob = math.sin(time() * 2 + i * 0.7) * 3
    local y = 40 + bob
    local cw = text_width(ch, size)
    text(ch, x + 3, y + 6, size, "#3E3358")
    for dx = -3, 3, 3 do for dy = -3, 3, 3 do if dx ~= 0 or dy ~= 0 then text(ch, x + dx, y + dy, size, "#FFFFFF") end end end
    text(ch, x, y, size, shade(p[1], 0.92))
    if i % 3 == 1 then
      local dx = x + cw * 0.55
      rect(dx - 4, y + size * 0.78, 8, 12 + (i % 2) * 6, shade(p[1], 0.92))
      circle(dx, y + size * 0.78 + 12 + (i % 2) * 6, 6, shade(p[1], 0.92))
    end
    x = x + cw + 4
  end
  centered(tr("ぺとんを すべらせて 床を ぜんぶ ぬろう"), 640, 136, 24, "#7A6E90")
  for i = 1, #LEVELS do
    local bx, by = 340 + ((i - 1) % 4) * 160, 210 + math.floor((i - 1) / 4) * 150
    local p = paint_of(i)
    local open = unlocked(i)
    local lift = (i == cursor) and -6 or 0
    round_box(bx, by + 6, 130, 120, 18, open and "#D6CCE0" or "#E2DDD5")                  -- 影
    if i == cursor then round_box(bx - 6, by - 6 + lift, 142, 132, 22, "#5A4A7A") end
    by = by + lift
    round_box(bx, by, 130, 120, 18, open and p[1] or "#CFC9C0")
    round_box(bx, by, 130, 96, 18, open and p[2] or "#E4E0DA")
    rect(bx, by + 78, 130, 18, open and p[2] or "#E4E0DA")
    if open then circle(bx + 65, by + 46, 32, "#FFFFFF") end
    centered(tostring(i), bx + 65, by + (open and 20 or 14), open and 44 or 36, open and "#3E3358" or "#A8A195")
    if open then
      local s = progress[i] or 0
      for k = 1, 3 do star(bx + 33 + (k - 1) * 32, by + 108, 10, k <= s) end
    else
      -- カギの絵
      circle(bx + 65, by + 70, 11, "#B5AEA2"); circle(bx + 65, by + 70, 6, "#E4E0DA")
      rect(bx + 65 - 6, by + 70, 12, 6, "#E4E0DA")
      round_box(bx + 51, by + 72, 28, 20, 4, "#B5AEA2")
      circle(bx + 65, by + 81, 3, "#E4E0DA")
    end
  end
  centered(tr("矢印で えらぶ / Enter で はじめる (マウスでも OK)"), 640, 680, 22, "#7A6E90")
  text("ver 1.2", width() - text_width("ver 1.2", 18) - 16, height() - 18 - 12, 18, "#9A8EB0")   -- このゲームの版 (project.lua の version と同じにする)
  language_button(24, 24, 18, "#5A4A7A", "#FFFDF7")   -- 言語の切りかえ (押すと次の言語)
end

local function draw_board()
  local p = paint_of(lv)
  draw_bg(p)
  -- 盤面の影
  -- 盤の額: 角を丸めた濃い紫のふち (上のふちに光)、下に丸い影
  local fw, fh = W * tile, H * tile
  set_alpha(0.18); round_box(ox - 10 + 6, oy - 10 + 12, fw + 20, fh + 22, 18, "#3E3358"); set_alpha(1)
  round_box(ox - 10, oy - 10, fw + 20, fh + 22, 18, "#342A4C")
  round_box(ox - 10, oy - 10, fw + 20, fh + 14, 18, "#6A5D8E")
  round_box(ox - 7, oy - 5, fw + 14, fh + 10, 14, "#3A3052")
  for y = 1, H do
    for x = 1, W do
      local sx, sy = ox + (x - 1) * tile, oy + (y - 1) * tile
      if is_wall(x, y) then
        rect(sx, sy, tile, tile, "#4A3F66")
        -- うすいレンガの目地 (のっぺりした板に見えないように)
        local bh = tile / 2
        for k = 0, 1 do
          rect(sx, sy + k * bh + bh - 2, tile, 2, "#433960")
          local off = ((y + k) % 2 == 0) and 0 or tile / 2
          rect(sx + off, sy + k * bh, 2, bh - 2, "#433960")
        end
        rect(sx + 2, sy + 2, tile * 0.3, 2, "#544873")
        if y < H and not is_wall(x, y + 1) then rect(sx, sy + tile * 0.82, tile, tile * 0.18, "#3A3052") end
        if y > 1 and not is_wall(x, y - 1) then rect(sx, sy, tile, tile * 0.12, "#6A5D8E") end
      else
        if painted[key_of(x, y)] then
          -- ぬれたペンキ: 下地の色に、ぷっくりした明るい面とつやの点
          -- ぬれたペンキ: となりのぬったマスとは境目なしの一続きの面。
          -- 上がぬっていない所だけ明るいふち、下が壁の所は少し暗いふち。つやは数マスに1つ
          rect(sx, sy, tile, tile, p[1])
          if not painted[key_of(x, y - 1)] then rect(sx, sy, tile, tile * 0.1, p[2]) end
          if is_wall(x, y + 1) then rect(sx, sy + tile * 0.9, tile, tile * 0.1, shade(p[1], 0.88)) end
          local h = (x * 7 + y * 13) % 5
          if h == 0 then
            set_alpha(0.32); ellipse(sx + tile * 0.42, sy + tile * 0.4, tile * 0.22, tile * 0.11, "#FFFFFF"); set_alpha(1)
          elseif h == 3 then
            set_alpha(0.26); ellipse(sx + tile * 0.62, sy + tile * 0.6, tile * 0.12, tile * 0.07, "#FFFFFF"); set_alpha(1)
          end
        else
          -- まだぬっていない床: 少しふくらんだタイル (上と左が明るく、下と右にかげ)
          rect(sx, sy, tile, tile, "#E6DECF")
          rect(sx + 2, sy + 2, tile - 4, tile - 4, "#F8F3EA")
          rect(sx + 2, sy + 2, tile - 4, 3, "#FFFFFF")
          rect(sx + 2, sy + 2, 3, tile - 4, "#FFFDF8")
          rect(sx + 2, sy + tile - 6, tile - 4, 4, "#ECE4D6")
          rect(sx + tile - 6, sy + 2, 4, tile - 4, "#F0E9DC")
          circle(sx + tile / 2, sy + tile / 2, 2, "#E9E1D2")
        end
      end
    end
  end
  -- ぺとん
  local bx, by = px, py
  if moving then
    local c = moving.path[moving.i]
    bx = px + (c[1] - px) * moving.t
    by = py + (c[2] - py) * moving.t
  end
  local cx, cy = ox + (bx - 0.5) * tile, oy + (by - 0.5) * tile
  local r = tile * 0.44
  local body = shade(p[1], 0.64)   -- 床の色より はっきり こく (ぬった床にとけないように)
  local sq = squash * 1.5
  local rx, ry = r, r
  if moving then
    if moving.dx ~= 0 then rx, ry = r * 1.2, r * 0.85 else rx, ry = r * 0.85, r * 1.2 end
  elseif sq > 0 then rx, ry = r * (1 + sq), r * (1 - sq * 0.8) end
  set_alpha(0.3); ellipse(cx, cy + r * 0.85, rx * 0.9, r * 0.28, "#1E1830"); set_alpha(1)   -- 足元の影
  -- しずくの形 (上がとがる)。白いふちで、ぬった床の上でも見分けられるように
  triangle(cx - rx * 0.6 - 4, cy - ry * 0.5, cx + rx * 0.6 + 4, cy - ry * 0.5, cx, cy - ry * 1.3 - 5, "#3E3358")
  ellipse(cx, cy, rx + 5, ry + 5, "#3E3358")
  triangle(cx - rx * 0.55, cy - ry * 0.6, cx + rx * 0.55, cy - ry * 0.6, cx, cy - ry * 1.27, "#FFFFFF")
  ellipse(cx, cy, rx + 3, ry + 3, "#FFFFFF")
  triangle(cx - rx * 0.5, cy - ry * 0.62, cx + rx * 0.5, cy - ry * 0.62, cx, cy - ry * 1.17, body)
  ellipse(cx, cy, rx, ry, body)
  set_alpha(0.35); ellipse(cx - rx * 0.15, cy - ry * 0.25, rx * 0.6, ry * 0.45, "#FFFFFF"); set_alpha(1)   -- とろっとしたつや
  circle(cx - rx * 0.6, cy - ry * 0.35, r * 0.12, "white")
  set_alpha(0.55)
  circle(cx - r * 0.55, cy + r * 0.25, r * 0.14, "#FF6F91")
  circle(cx + r * 0.55, cy + r * 0.25, r * 0.14, "#FF6F91")
  set_alpha(1)
  -- 目 (進む方を見る)
  local ex, ey = face_dx * r * 0.25, face_dy * r * 0.2
  for _, s in ipairs({ -1, 1 }) do
    circle(cx + s * r * 0.32 + ex, cy - r * 0.02 + ey, r * 0.26, "white")
    circle(cx + s * r * 0.32 + ex * 1.5, cy - r * 0.02 + ey * 1.5, r * 0.13, "#2A2140")
  end
end

function draw()
  if state == "select" then draw_select(); return end
  draw_board()
  -- 上の表示
  -- 左上の札: ステージの色のふち、手数、ぬった割合の帯
  local p = paint_of(lv)
  round_box(24, 20, 300, 104, 20, "#D6CCE0")
  round_box(24, 14, 300, 104, 20, p[1])
  round_box(30, 20, 288, 92, 16, "#FFFDF7")
  text(tr("ステージ {1}", lv), 48, 26, 34, "#5A4A7A")
  local mv = tr("手数 {1}  (めやす {2})", moves, LEVELS[lv].best)
  text(mv, 48, 66, 20, "#7A6E90")
  local fr = (total - todo) / math.max(1, total)
  round_box(48, 94, 252, 12, 6, "#ECE4D6")
  if fr > 0 then round_box(48, 94, math.max(12, 252 * fr), 12, 6, p[1]) end
  local left = tr("のこり {1} マス", todo)
  text(left, 1240 - text_width(left, 30), 32, 30, "#5A4A7A")
  if state ~= "clear" then centered(tr("矢印 すべる / Z もどす / R やりなおし / Esc ステージ選び"), 640, 682, 20, "#8A7FA0") end
  if state == "play" then
    local hover = button_at(mouse_x(), mouse_y())
    for _, b in ipairs(BUTTONS) do
      local dim = b.id == "undo" and #history == 0
      -- 丸いボタン: 下に影、上は面の色。押せない時は薄く
      local r = b.h / 2
      if not dim then round_box(b.x, b.y + 4, b.w, b.h, r, "#3A2E52") end
      round_box(b.x, b.y, b.w, b.h, r, dim and "#EEE9E0" or (hover == b.id and "#6E5C99" or "#5A4A7A"))
      centered(tr(b.label), b.x + b.w / 2, b.y + 11, 22, dim and "#C4BCB0" or "#FFFFFF")
    end
  end

  if state == "clear" then
    -- 盤の下のほうに、角の丸いカードを出す (ぬり上げた盤が見えるように)
    -- カードは不透明で描く (半透明だと角の丸の重なりが白く浮き、下の文字が透けた)
    local k = math.min(1, clear_t / 0.3)
    local p = paint_of(lv)
    local x, w, h = 400, 480, 230
    local y = 470 + (1 - k) ^ 2 * 260
    set_alpha(0.25 * k); rect(0, 0, width(), height(), "#1E1830"); set_alpha(1)
    round_box(x, y + 8, w, h, 26, "#3A2E52")
    round_box(x, y, w, h, 26, p[1])
    round_box(x + 6, y + 6, w - 12, h - 12, 21, "#FFFDF7")
    text(tr("ぬれた!"), 640 - text_width(tr("ぬれた!"), 50) / 2, y + 18, 50, p[1], "#3E3358")
    for i = 1, 3 do star(560 + (i - 1) * 80, y + 112, 26, i <= stars_got and clear_t > 0.2 + i * 0.15) end
    centered(tr("{1} 手でクリア", moves), 640, y + 146, 24, "#5A4A7A")
    centered(lv < #LEVELS and tr("Enter (タップ) つぎへ / R もう一度 / Esc もどる") or tr("Enter (タップ) で ステージ選びへ"), 640, y + 186, 18, "#7A6E90")
    set_alpha(1)
  end
end
