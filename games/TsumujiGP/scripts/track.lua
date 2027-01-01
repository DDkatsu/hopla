-- コースのデータと、コースの形を作る道具
local M = {}
M.STEP = 24
M.LAPS = 3

M.courses = {
  {
    name = "はらっぱサーキット", sub = "みどりの丘をめぐる、はじめてのコース",
    ground = "#6DBE5A", ground_dot = "#5FAE4E", ground_stripe = "#76C763", deco = "field", width = 180, scale = 1.3,
    pts = { {400,1600},{400,700},{700,350},{1200,400},{1450,800},{1800,900},{2300,600},{2800,700},
            {2900,1200},{2600,1500},{2100,1450},{1800,1750},{1300,1900},{800,1900} },
    start = { 400, 1250 },
    boosts = { 0.08, 0.47, 0.83 },
  },
  {
    name = "なぎさベイ", sub = "ヘアピンが2つ。つむじ板をうまく使おう",
    ground = "#E8D39C", ground_dot = "#D9C285", ground_stripe = "#EEDCAA", deco = "beach", width = 160, scale = 1.15,
    pts = { {500,500},{1500,400},{2600,450},{3000,800},{2700,1150},{2000,1100},{1700,1400},{2300,1700},
            {2900,1900},{2700,2300},{1600,2300},{700,2100},{350,1500},{700,1100},{400,800} },
    start = { 1000, 450 },
    boosts = { 0.12, 0.40, 0.70, 0.88 },
  },
}

local function cr(a, b, c, d, t)
  local t2, t3 = t * t, t * t * t
  return 0.5 * (2 * b + (-a + c) * t + (2 * a - 5 * b + 4 * c - d) * t2 + (-a + 3 * b - 3 * c + d) * t3)
end

-- 決まった並びの乱数 (毎回同じ飾りになる)
local function lcg(seed)
  local s = seed
  return function()
    s = (s * 1103515245 + 12345) % 2147483648
    return s / 2147483648
  end
end

-- コースの点を 24px おきに並べ直す
function M.samples(i)
  local c = M.courses[i]
  local P, n, sc = c.pts, #c.pts, c.scale or 1
  local dense = {}
  for k = 1, n do
    local p0, p1, p2, p3 = P[(k - 2) % n + 1], P[k], P[k % n + 1], P[(k + 1) % n + 1]
    for j = 0, 19 do
      local t = j / 20
      dense[#dense + 1] = { x = cr(p0[1], p1[1], p2[1], p3[1], t) * sc, y = cr(p0[2], p1[2], p2[2], p3[2], t) * sc }
    end
  end
  local s = { { x = dense[1].x, y = dense[1].y } }
  local need = M.STEP
  for k = 1, #dense do
    local a, b = dense[k], dense[k % #dense + 1]
    local L = math.sqrt((b.x - a.x) ^ 2 + (b.y - a.y) ^ 2)
    local u = 0
    while L - u >= need do
      u = u + need
      local t = u / L
      s[#s + 1] = { x = a.x + (b.x - a.x) * t, y = a.y + (b.y - a.y) * t }
      need = M.STEP
    end
    need = need - (L - u)
  end
  local l = s[#s]
  if (l.x - s[1].x) ^ 2 + (l.y - s[1].y) ^ 2 < (M.STEP * 0.5) ^ 2 then table.remove(s) end
  -- スタートはまっすぐな所にする (start に近い点を1番目に並べかえる)
  if c.start then
    local bi, bd = 1, math.huge
    for k, p in ipairs(s) do
      local d = (p.x - c.start[1] * sc) ^ 2 + (p.y - c.start[2] * sc) ^ 2
      if d < bd then bd, bi = d, k end
    end
    local r = {}
    for k = 0, #s - 1 do r[#r + 1] = s[(bi - 1 + k) % #s + 1] end
    s = r
  end
  return s
end

function M.build(i)
  local c = M.courses[i]
  local s = M.samples(i)
  local N = #s
  local minx, miny, maxx, maxy = math.huge, math.huge, -math.huge, -math.huge
  for k = 1, N do
    local a, b = s[(k - 2) % N + 1], s[k % N + 1]
    local dx, dy = b.x - a.x, b.y - a.y
    local L = math.sqrt(dx * dx + dy * dy)
    s[k].dx, s[k].dy = dx / L, dy / L
    s[k].nx, s[k].ny = -s[k].dy, s[k].dx
    minx, miny = math.min(minx, s[k].x), math.min(miny, s[k].y)
    maxx, maxy = math.max(maxx, s[k].x), math.max(maxy, s[k].y)
  end
  -- 曲がり具合 (先の向きとのちがい)
  for k = 1, N do
    local a, b = s[k], s[(k + 9) % N + 1]
    local cross = a.dx * b.dy - a.dy * b.dx
    local dot = a.dx * b.dx + a.dy * b.dy
    s[k].curve = math.abs(math.atan(cross, dot))
  end
  local W = c.width
  -- 飾り (木・花・ヤシ・水たまり)
  local rnd = lcg(1234 + i * 77)
  local deco = {}
  local tries = 0
  while #deco < 320 and tries < 4000 do
    tries = tries + 1
    local x = minx - 500 + rnd() * (maxx - minx + 1000)
    local y = miny - 500 + rnd() * (maxy - miny + 1000)
    local r = rnd()
    local kind
    if c.deco == "field" then kind = r < 0.45 and "tree" or (r < 0.85 and "flower" or "rock")
    else kind = r < 0.35 and "palm" or (r < 0.6 and "pool" or (r < 0.85 and "shell" or "rock")) end
    local sz = 0.7 + rnd() * 0.6
    -- 飾りの大きさに合わせて道から離す (大きな潮だまりやヤシの葉が縁石にかからないように)
    local reach = ({ pool = 130, palm = 60, tree = 44, rock = 24 })[kind] or 14
    local clear = W / 2 + 30 + reach * sz
    local ok = true
    for k = 1, N do
      local p = s[k]
      if (p.x - x) ^ 2 + (p.y - y) ^ 2 < clear ^ 2 then ok = false; break end
    end
    -- 木と岩が重ならないよう、大きな飾りどうしも離す
    if ok and kind ~= "flower" and kind ~= "shell" then
      for _, d in ipairs(deco) do
        if d.kind ~= "flower" and d.kind ~= "shell" and (d.x - x) ^ 2 + (d.y - y) ^ 2 < (60 * (sz + d.s)) ^ 2 then ok = false; break end
      end
    end
    if ok then
      deco[#deco + 1] = { x = x, y = y, kind = kind, s = sz, c = math.floor(rnd() * 3) + 1 }
    end
  end
  table.sort(deco, function(a, b) return a.y < b.y end)
  local boosts = {}
  for _, f in ipairs(c.boosts) do boosts[#boosts + 1] = math.floor(f * N) + 1 end
  return { def = c, s = s, N = N, W = W, half = W / 2, deco = deco, boosts = boosts,
           minx = minx, miny = miny, maxx = maxx, maxy = maxy }
end

-- いちばん近い点を、前回の場所のまわりだけさがす
function M.nearest(tr, x, y, from)
  local s, N = tr.s, tr.N
  local best, bd = from, math.huge
  for k = -20, 40 do
    local j = (from - 1 + k) % N + 1
    local p = s[j]
    local d = (p.x - x) ^ 2 + (p.y - y) ^ 2
    if d < bd then bd, best = d, j end
  end
  return best, math.sqrt(bd)
end

function M.fmt(t)
  if not t then return "--:--.--" end
  return string.format("%d:%05.2f", math.floor(t / 60), t % 60)
end

return M
