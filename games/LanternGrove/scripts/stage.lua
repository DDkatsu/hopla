-- ステージの組み立て: 地図を読んで、敵・ほたる・いしどうろう・門を置く
-- ゲーム全体の進み具合は _G.run に入れておく (シーンが変わっても残る)

local DARK = { 0.35, 0.55, 0.7 }
local NAMES = { "もりの入り口", "よるの谷", "いせきの奥" }
local SKY = { { "#1B2A4A", "#0B1020" }, { "#241B44", "#0A0A1C" }, { "#2A1B2E", "#0C0810" } }

function start()
  if not _G.run then _G.run = { stage = 1, total_fireflies = 0, time = 0 } end
  self.z = -2000   -- 木のかげはタイルマップより後ろに描く
  local run = _G.run
  run.hearts = 3
  run.got = 0
  run.cleared = false
  run.over = false

  local map = tilemap{
    file = "maps/stage" .. run.stage .. ".txt",
    tile = 48,
    tiles = {
      ["#"] = { image = "images/tiles.png", frame = 1, frame_w = 16, frame_h = 16 },
      ["%"] = { image = "images/tiles.png", frame = 2, frame_w = 16, frame_h = 16 },
      ["B"] = { image = "images/tiles.png", frame = 3, frame_w = 16, frame_h = 16 },
      ["="] = { image = "images/tiles.png", frame = 4, frame_w = 16, frame_h = 16 },
      ["^"] = { image = "images/tiles.png", frame = 5, frame_w = 16, frame_h = 16 },
      ["&"] = { image = "images/tiles.png", frame = 6, frame_w = 16, frame_h = 16 },
      ["$"] = { image = "images/tiles.png", frame = 7, frame_w = 16, frame_h = 16 },
    },
    solid = "#%B=&$",
  }
  run.map = map
  -- 上に地面がある所は土にする (草は一番上だけ)。深い所ほど暗い土にして、夜の森になじませる
  local DEEP = { "&", "$" }
  for c = 1, map.cols do
    local depth = 0
    for r = 1, map.rows do
      if map:get(c, r) == "#" then
        if depth > 0 then map:set(c, r, DEEP[math.min(depth, #DEEP)]) end
        depth = depth + 1
      else
        depth = 0
      end
    end
  end

  local p = map:replace("P", ".")[1]
  run.checkpoint = { x = p.x + 9, y = p.y + 4 }
  local player = find("Player")
  player.x, player.y = run.checkpoint.x, run.checkpoint.y

  for _, q in ipairs(map:replace("o", ".")) do spawn("Firefly", q.x + 16, q.y + 16) end
  run.fireflies = #find_all("Firefly") - 1   -- 見本の1つは数えない
  for _, q in ipairs(map:replace("m", ".")) do spawn("Mushroom", q.x, q.y) end
  for _, q in ipairs(map:replace("b", ".")) do spawn("Bat", q.x, q.y) end
  for _, q in ipairs(map:replace("L", ".")) do spawn("Lantern", q.x, q.y) end
  local g = map:replace("G", ".")[1]
  spawn("Gate", g.x, g.y - 48)
  -- トゲの場所を覚えておく (さわると痛い)
  run.spikes = map:find("^")

  darkness(DARK[run.stage])
  background_effect("stars", SKY[run.stage][1], SKY[run.stage][2], 0.3)
  camera.zoom = 1.3
  camera_follow(player, 0.85)
  camera_limit(map)
  music("sounds/bgm.ogg", 0.3)
  float_text("ステージ " .. run.stage .. "  " .. NAMES[run.stage], width() / 2, 200, "#FFE9A8", 40)
  self.title_t = 2.5
end

function update(dt)
  local run = _G.run
  if not run.cleared and not run.over then run.time = run.time + dt end
  self.title_t = math.max(0, (self.title_t or 0) - dt)
end

-- 遠くの木のかげ (カメラより遅く動いて奥行きを出す)
function draw()
  local run = _G.run
  local cx = camera.x or width() / 2
  local left = cx - width() / 2
  local map = run.map
  for layer = 1, 2 do
    local k = layer == 1 and 0.3 or 0.6
    local col = layer == 1 and "#18233A" or "#101A2C"
    set_alpha(0.9)
    for i = -1, 12 do
      local sx = (i * 150 - left * k) % (150 * 12) - 150
      local wx = left + sx
      local h = 140 + ((i * 37) % 5) * 30 + layer * 40
      local base = map.height - 3 * 48
      rect(wx + 60, base - h * 0.4, 24, h * 0.4 + 200, col)
      for t = 0, 3 do
        local w = 150 - t * 30
        rect(wx + 72 - w / 2, base - h * 0.4 - t * 40 - 40, w, 44, col)
      end
    end
  end
  set_alpha(1)
  -- ランタンのあたたかい光 (主人公のまわりをほんのり橙色に)
  local sp = find("PlayerSprite")
  if sp and sp.visible ~= false then
    local lx = sp.x + sp.w / 2 + (sp.flip and -12 or 12)
    local ly = sp.y + sp.h * 0.6
    local f = 1 + math.sin(time() * 9) * 0.03
    for k = 0, 11 do   -- 少しずつ小さい円を重ねて、ふちの見えないぼかしにする
      set_alpha(0.022)
      circle(lx, ly, (150 - k * 11) * f, "#FFB45A")
    end
    set_alpha(1)
  end
end
