-- 地形のふち: 崖の側面のかげ・草のたれ・穴の底の闇 (タイルマップの上に描く)
local SOLID = { ["#"] = true, ["%"] = true, ["B"] = true, ["&"] = true, ["$"] = true }

function start()
  self.z = -900   -- タイルマップ (-1000) のすぐ上、人や敵より下
end

local function solid(map, c, r)
  if c < 1 or c > map.cols or r < 1 or r > map.rows then return false end
  return SOLID[map:get(c, r)] or false
end

function draw()
  local run = _G.run
  local map = run and run.map
  if not map then return end
  local T = 48
  local cx = camera.x or width() / 2
  local c0 = math.max(1, math.floor((cx - width()) / T))
  local c1 = math.min(map.cols, math.ceil((cx + width()) / T) + 1)
  for c = c0, c1 do
    for r = 1, map.rows do
      if solid(map, c, r) then
        local x, y = (c - 1) * T, (r - 1) * T
        local top = not solid(map, c, r - 1)
        for _, side in ipairs({ -1, 1 }) do
          if not solid(map, c + side, r) then
            local ex = side < 0 and x or x + T - 9
            -- 側面のかげ (外側ほど濃い2段) と、外側の細いふち
            set_alpha(0.35); rect(ex, y, 9, T, "#120A06")
            set_alpha(0.55); rect(side < 0 and x or x + T - 4, y, 4, T, "#120A06")
            set_alpha(1); rect(side < 0 and x or x + T - 2, y, 2, T, "#2A1A10")
            -- 草のたれ (一番上のタイルだけ)
            if top and map:get(c, r) == "#" then
              local gx = side < 0 and x - 3 or x + T
              rect(gx, y + 3, 3, 12, "#3E8A3A"); rect(gx, y + 15, 3, 6, "#2D6A2C")
            end
          end
        end
        -- 高台の足もとに落ちるかげ (下が空いていて、さらに下に地面がある時は描かない。上が空いている地面だけ)
        if top and r > 1 and solid(map, c - 1, r - 1) ~= solid(map, c + 1, r - 1) then
          local sx = solid(map, c - 1, r - 1) and x or x
          set_alpha(0.4); rect(sx, y + 12, T, 6, "#1C140E"); set_alpha(1)
        end
      end
    end
    -- 穴: 一番下の段が空なら、底を闇に沈める (後ろの幹を見せない)
    if not solid(map, c, map.rows) then
      local x = (c - 1) * T
      local h = map.rows * T
      local bands = { { 0.3, 168 }, { 0.55, 120 }, { 0.8, 76 }, { 1, 36 } }
      for _, b in ipairs(bands) do
        set_alpha(b[1]); rect(x - 1, h - b[2], T + 2, b[2] + 200, "#03040A")
      end
      set_alpha(1)
    end
  end
end
