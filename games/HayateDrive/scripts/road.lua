-- 一人称の道路を作って描く道具 (疑似3D: 道を短い区間に分けて、手前から奥へ投影する)
local M = {}
M.SEG = 200          -- 1区間の長さ
M.ROAD_W = 2000      -- 道の半分の幅
M.RUMBLE = 3         -- 縁石の色が変わる区間数
M.CAM_H = 760        -- 目の高さ
M.DRAW = 200         -- 何区間先まで描くか
M.DEPTH = 1 / math.tan(math.rad(50))   -- 視野角 100 度
M.VH = 600           -- 道を描く画面の高さ (下はダッシュボード)
M.ROW = 2            -- 何ピクセルごとに横線を引くか

local segs, N = {}, 0
M.segs = segs

local function last_y() return N == 0 and 0 or segs[N].p2.y end

local function add_segment(curve, y)
  local y0 = last_y()
  N = N + 1
  segs[N] = {
    index = N, curve = curve, sprites = {}, cars = {},
    p1 = { y = y0, z = (N - 1) * M.SEG },
    p2 = { y = y, z = N * M.SEG },
    dark = (math.floor((N - 1) / M.RUMBLE) % 2) == 1,
  }
end

local function ease_in(a, b, t) return a + (b - a) * t * t end
local function ease_out(a, b, t) return a + (b - a) * (1 - (1 - t) * (1 - t)) end
local function ease_inout(a, b, t) return a + (b - a) * (-math.cos(t * math.pi) / 2 + 0.5) end

-- 入り・続き・出の区間数、曲がり (右+ 左-)、高さの変化
local function add_road(enter, hold, leave, curve, dy)
  local y0 = last_y()
  local y1 = y0 + dy
  local total = enter + hold + leave
  for n = 0, enter - 1 do add_segment(ease_in(0, curve, n / enter), ease_inout(y0, y1, n / total)) end
  for n = 0, hold - 1 do add_segment(curve, ease_inout(y0, y1, (enter + n) / total)) end
  for n = 0, leave - 1 do add_segment(ease_out(curve, 0, n / leave), ease_inout(y0, y1, (enter + hold + n) / total)) end
end

local function sprite(n, src, offset, size)
  if segs[n] then table.insert(segs[n].sprites, { src = src, offset = offset, size = size }) end
end

function M.build()
  for k in pairs(segs) do segs[k] = nil end
  N = 0
  local L = { 25, 50, 100 }
  add_road(10, 40, 10, 0, 0)            -- スタートの直線
  add_road(25, 50, 25, 2, 0)             -- ゆるい右
  add_road(20, 30, 20, 0, 2400)          -- 上り
  add_road(25, 40, 25, -4, 0)            -- 左
  add_road(20, 20, 20, 0, -3200)         -- 下り
  add_road(15, 25, 15, 5, 0)             -- きつい右
  add_road(10, 25, 10, 0, 0)
  add_road(15, 20, 15, -3, 1200)         -- S字
  add_road(15, 20, 15, 3, -1200)
  add_road(15, 20, 15, -3, 800)
  add_road(30, 60, 30, 0, 0)             -- 海ぞいの長い直線
  add_road(25, 50, 25, 4, 3000)          -- 上りながら右
  add_road(20, 20, 20, 0, -2000)
  add_road(20, 35, 20, -6, 0)            -- ヘアピン気味の左
  add_road(20, 40, 20, 2, 0)
  add_road(20, 30, 20, 0, -last_y())     -- 高さを0にもどす
  add_road(10, 30, 10, 0, 0)
  M.N = N
  M.LEN = N * M.SEG

  -- 道ばたの物
  for n = 20, N - 10, 7 do
    sprite(n, "images/palm.png", -1.8 - (n % 3) * 0.25, 1100)
    sprite(n + 3, "images/palm.png", 1.8 + (n % 4) * 0.2, 1100)
  end
  for n = 12, N - 10, 24 do
    sprite(n, "images/lamp.png", -1.25, 950)
    sprite(n, "images/lamp.png", 1.25, 950)
  end
  for n = 40, N - 10, 53 do sprite(n, "images/tree.png", -2.6, 1500); sprite(n + 9, "images/tree.png", 2.8, 1500) end
  for n = 30, N - 10, 150 do sprite(n, "images/board.png", 1.6, 1300) end
  -- カーブの前に看板 (外側に置く)
  for n = 2, N do
    local a, b = segs[n - 1].curve, segs[n].curve
    if math.abs(b) >= 2 and math.abs(a) < 0.5 then
      for k = -6, 0, 3 do
        if b > 0 then sprite(n + k, "images/sign_right.png", -1.35, 700)
        else sprite(n + k, "images/sign_left.png", 1.35, 700) end
      end
    end
  end
  -- スタート/ゴールの柱
  sprite(4, "images/board.png", -1.45, 1500)
  sprite(4, "images/board.png", 1.45, 1500)
  for i = 1, 4 do segs[i].start = true end
end

function M.find(z)
  return segs[math.floor(z / M.SEG) % N + 1]
end

local function project(p, cx, cy, cz, W)
  local dx, dy, dz = -cx, p.y - cy, p.z - cz
  p.cz = dz
  p.scale = M.DEPTH / dz
  p.sx = W / 2 + p.scale * dx * W / 2
  p.sy = M.VH / 2 - p.scale * dy * M.VH / 2
  p.sw = p.scale * M.ROAD_W * W / 2
end

local function mix(c, f, fog)
  return { c[1] + (f[1] - c[1]) * fog, c[2] + (f[2] - c[2]) * fog, c[3] + (f[3] - c[3]) * fog }
end

M.colors = {
  fog = { 236, 150, 120 },
  -- 夕方の色: 芝は少し暗く黄みに、道は紫寄りに、縁石の白は夕日の色を帯びる
  light = { road = { 106, 96, 113 }, grass = { 93, 135, 72 }, rumble = { 244, 230, 220 }, lane = { 240, 226, 214 }, edge = { 236, 222, 210 }, track = { 96, 86, 104 }, verge = { 200, 168, 118 } },
  dark  = { road = { 92, 83, 100 },  grass = { 79, 122, 69 },  rumble = { 208, 70, 74 }, edge = { 236, 222, 210 }, track = { 84, 75, 92 }, verge = { 184, 150, 104 } },
}

-- 道と道ばたの物、CPU の車を描く。
-- pos: 自分の位置 (z)、px: 道の中での横の位置 (-1〜1)、cars: 車の一覧
function M.draw(pos, px, cars)
  local W = width()
  local base = M.find(pos)
  local pct = (pos % M.SEG) / M.SEG
  local camY = base.p1.y + (base.p2.y - base.p1.y) * pct + M.CAM_H
  local maxy = M.VH
  local x, dx = 0, -(base.curve * pct)
  local C = M.colors
  local drawn = {}
  for n = 0, M.DRAW - 1 do
    local seg = segs[(base.index - 1 + n) % N + 1]
    local loop = seg.index < base.index and M.LEN or 0
    project(seg.p1, px * M.ROAD_W - x, camY, pos - loop, W)
    project(seg.p2, px * M.ROAD_W - x - dx, camY, pos - loop, W)
    x = x + dx
    dx = dx + seg.curve
    seg.clip = maxy
    seg.fog = 1 - math.exp(-((n / M.DRAW) ^ 2) * 3.2)
    local p1, p2 = seg.p1, seg.p2
    if p1.cz > M.DEPTH and p2.sy < p1.sy and p2.sy < maxy then
      local pal = seg.dark and C.dark or C.light
      local fog = seg.fog
      local grass = mix(pal.grass, C.fog, fog)
      local road = mix(pal.road, C.fog, fog)
      local rumble = mix(pal.rumble, C.fog, fog)
      local lane = pal.lane and mix(pal.lane, C.fog, fog)
      local edge = mix(pal.edge, C.fog, fog)
      local verge = mix(pal.verge, C.fog, fog)      -- 道のふちの白い線 (縁石の内側)
      local track = mix(pal.track, C.fog, fog)    -- 車が通って少し黒ずんだ2本のわだち
      if seg.start then road = seg.index % 2 == 0 and { 30, 30, 30 } or { 240, 240, 240 }; lane = nil; track = nil end
      local y1, y2 = math.min(p1.sy, maxy), p2.sy
      rect(0, y2, W, y1 - y2 + 1, grass)
      local h = p1.sy - p2.sy
      local r = math.floor(y2)
      while r < y1 do
        local t = (p1.sy - r) / h
        local cx = p1.sx + (p2.sx - p1.sx) * t
        local w = p1.sw + (p2.sw - p1.sw) * t
        local rh = math.min(M.ROW, y1 - r) + 1
        rect(cx - w * 1.34, r, w * 2.68, rh, verge)   -- 縁石の外の砂の路肩 (海ぞいの道)
        rect(cx - w * 1.12, r, w * 2.24, rh, rumble)
        rect(cx - w, r, w * 2, rh, road)
        if track then
          -- 3つの車線それぞれに、タイヤの通る2本のうすいわだち
          local tw = w / 14
          for k = -1, 1 do
            local lc = cx + k * w * 2 / 3
            rect(lc - w / 7 - tw / 2, r, tw, rh, track)
            rect(lc + w / 7 - tw / 2, r, tw, rh, track)
          end
        end
        local ew = w / 40
        rect(cx - w + ew, r, ew, rh, edge)
        rect(cx + w - ew * 2, r, ew, rh, edge)
        if lane then
          local lw = w / 36
          rect(cx - w / 3 - lw / 2, r, lw, rh, lane)
          rect(cx + w / 3 - lw / 2, r, lw, rh, lane)
        end
        r = r + M.ROW
      end
      maxy = p2.sy
    end
    drawn[#drawn + 1] = seg
  end
  M.horizon = maxy   -- いちばん奥の地面の上のふち (海を描く高さに使う)
  -- 奥から手前へ: 道ばたの物と車
  for i = #drawn, 1, -1 do
    local seg = drawn[i]
    local p = seg.p1
    if p.cz > M.DEPTH * 1.2 then
      local tint = math.floor(255 - seg.fog * 120)
      local col = { tint, math.floor(tint * 0.9), math.floor(tint * 0.84) }   -- 夕日で少し赤く
      for _, s in ipairs(seg.sprites) do
        local iw, ih = image_size(s.src)
        local sw = s.size * p.scale * W / 2
        local sc = sw / iw
        local sx = p.sx + p.scale * s.offset * M.ROAD_W * W / 2 - sw / 2
        local sy = p.sy - ih * sc
        if sy < seg.clip and sw > 1 then
          image(s.src, sx, sy, sc, 0, col)
          if s.src == "images/lamp.png" and sw > 3 then
            -- 夕方なので街灯がともる: 電球のまわりにあたたかい光のにじみ
            local gx, gy = sx + sw / 2, sy + 13 * sc
            for k = 1, 5 do
              set_alpha(0.045 * (1 - seg.fog)); circle(gx, gy, (17 - k * 2.6) * sc, k < 4 and "#FFC878" or "#FFF1C2")
            end
            set_alpha(1)
          end
        end
      end
      for _, c in ipairs(seg.cars) do
        -- 区間の中の位置に合わせて少し近づける
        local f = (c.z % M.SEG) / M.SEG
        local scale = p.scale + (seg.p2.scale - p.scale) * f
        local bx = p.sx + (seg.p2.sx - p.sx) * f
        local by = p.sy + (seg.p2.sy - p.sy) * f
        local sw = 560 * scale * W / 2
        local sc = sw / 64
        local sx = bx + scale * c.offset * M.ROAD_W * W / 2 - sw / 2
        local sy = by - 40 * sc
        if sy < seg.clip and sw > 1 then image(c.img, sx, sy, sc, 0, col) end
      end
    end
  end
end

return M
