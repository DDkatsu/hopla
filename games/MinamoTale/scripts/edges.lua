-- 地図のさかい目: 川岸のかげと白い波、道のふち、草むらのふち (タイルの上、人の下に描く)
function start()
  self.z = -999
end

local WATER = { ["~"] = true }
local PATH = { [":"] = true, ["E"] = true, ["C"] = true }
local GRASS = { ["."] = true, ["f"] = true }

local function draw_edges()
  local map = _G.mt_map
  if not map then return end
  local T = 48
  local cx, cy = camera.x or width() / 2, camera.y or height() / 2
  local c0 = math.max(1, math.floor((cx - width() / 2) / T))
  local c1 = math.min(map.cols, math.ceil((cx + width() / 2) / T) + 1)
  local r0 = math.max(1, math.floor((cy - height() / 2) / T))
  local r1 = math.min(map.rows, math.ceil((cy + height() / 2) / T) + 1)
  local t = time()
  local function g(c, r) return map:get(c, r) end
  for r = r0, r1 do
    for c = c0, c1 do
      local ch = g(c, r)
      local x, y = (c - 1) * T, (r - 1) * T
      if WATER[ch] then
        -- 岸: 上と左右の岸にかげ、その内側に白い波
        local up = g(c, r - 1); local lf = g(c - 1, r); local rt = g(c + 1, r); local dn = g(c, r + 1)
        local function land(v) return v and not WATER[v] and v ~= "=" end
        if land(up) then rect(x, y, T, 10, "#245A9C"); rect(x, y, T, 3, "#3E7A3A"); set_alpha(0.8); rect(x, y + 10, T, 3, "#CFEFFF"); set_alpha(1) end
        if land(lf) then rect(x, y, 9, T, "#245A9C"); rect(x, y, 3, T, "#3E7A3A"); set_alpha(0.8); rect(x + 9, y, 3, T, "#CFEFFF"); set_alpha(1) end
        if land(rt) then rect(x + T - 9, y, 9, T, "#245A9C"); rect(x + T - 3, y, 3, T, "#3E7A3A"); set_alpha(0.8); rect(x + T - 12, y, 3, T, "#CFEFFF"); set_alpha(1) end
        if land(dn) then set_alpha(0.7); rect(x, y + T - 3, T, 3, "#CFEFFF"); set_alpha(1) end
        -- 水面のきらめき
        local k = (c * 7 + r * 13) % 5
        local a = math.sin(t * 2 + c * 1.7 + r * 2.3)
        if k == 0 and a > 0.3 then set_alpha(a - 0.3); rect(x + 14, y + 20, 10, 2, "white"); rect(x + 18, y + 18, 2, 2, "white"); set_alpha(1) end
      elseif PATH[ch] then
        -- 道のふち: 草とのさかいを少し暗く
        set_alpha(0.55)
        if GRASS[g(c, r - 1)] or g(c, r - 1) == "," then rect(x, y, T, 3, "#B8975C") end
        if GRASS[g(c, r + 1)] or g(c, r + 1) == "," then rect(x, y + T - 3, T, 3, "#B8975C") end
        if GRASS[g(c - 1, r)] or g(c - 1, r) == "," then rect(x, y, 3, T, "#B8975C") end
        if GRASS[g(c + 1, r)] or g(c + 1, r) == "," then rect(x + T - 3, y, 3, T, "#B8975C") end
        set_alpha(1)
      elseif ch == "R" then
        -- 屋根: てっぺんに棟、のき下に かげ、両はしは少し暗く
        if g(c, r - 1) ~= "R" then rect(x, y, T, 8, "#7A2428"); rect(x, y + 2, T, 2, "#B0443C") end
        if g(c, r + 1) ~= "R" then set_alpha(0.45); rect(x, y + T, T, 8, "#000000"); set_alpha(1) end
        if g(c - 1, r) ~= "R" then set_alpha(0.25); rect(x, y, 6, T, "#000000"); set_alpha(1) end
        if g(c + 1, r) ~= "R" then set_alpha(0.25); rect(x + T - 6, y, 6, T, "#000000"); set_alpha(1) end
      elseif ch == "#" then
        -- 岩の壁: 下が床の所は「正面」。上のふちに光、下に濃いかげの段
        local dn = g(c, r + 1)
        if dn and dn ~= "#" and dn ~= "T" then
          rect(x, y + T - 14, T, 14, "#3A3448"); rect(x, y + T - 14, T, 3, "#6E6682"); rect(x, y + T - 5, T, 5, "#2A2438")
          for i = 0, 2 do rect(x + 6 + i * 16 + (r % 2) * 4, y + T - 11, 2, 6, "#2A2438") end
        end
      elseif ch == "_" or ch == "B" or ch == "S" then
        -- 洞くつの床: 上が壁ならその下に落ちるかげの帯、ところどころ小石とひび
        local up = g(c, r - 1)
        if up == "#" then set_alpha(0.5); rect(x, y, T, 6, "#1A1624"); set_alpha(0.25); rect(x, y + 6, T, 6, "#1A1624"); set_alpha(1) end
        local k = (c * 11 + r * 7) % 6
        if k == 0 then rect(x + 12, y + 30, 6, 4, "#8A7E92"); rect(x + 12, y + 30, 6, 1, "#A89CB0"); rect(x + 30, y + 14, 4, 3, "#8A7E92")
        elseif k == 3 then line(x + 10, y + 12, x + 20, y + 20, "#6A5E72", 2); line(x + 20, y + 20, x + 18, y + 30, "#6A5E72", 2) end
      elseif ch == "," then
        -- 草むらの上のふちに、草の頭を並べて 境目をやわらかく
        local up = g(c, r - 1)
        if up and up ~= "," and up ~= "T" then
          for i = 0, 5 do
            local px = x + i * 8 + 2
            rect(px, y - 4, 2, 6, "#4E9A48"); rect(px + 2, y - 2, 2, 4, "#3E8440"); rect(px, y - 5, 2, 2, "#8CCB6A")
          end
        end
      end
    end
  end
end

-- 人の足もとの影 (地面から浮いて見えないように)
function draw()
  draw_edges()
  for _, o in ipairs(objects) do
    if o.visible ~= false and (o.image == "images/npcs.png" or o.image == "images/hero.png") and o.x > -100 then
      set_alpha(0.32); ellipse(o.x + o.w / 2, o.y + o.h - 2, o.w * 0.4, o.h * 0.12, "#142008"); set_alpha(1)
    end
  end
end
