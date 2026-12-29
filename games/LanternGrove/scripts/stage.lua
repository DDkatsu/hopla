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
  -- 月 (画面の右上に止まって見える)
  local top = (camera.y or height() / 2) - height() / 2
  local mx, my = left + width() * 0.66, top + 150
  for k = 0, 7 do set_alpha(0.035); circle(mx, my, 90 - k * 8, "#C8D4FF") end
  set_alpha(0.9); circle(mx, my, 30, "#F2EDD2"); circle(mx + 9, my - 6, 26, "#E6E0C0")
  set_alpha(1); circle(mx - 4, my + 2, 24, "#F7F3DE")
  -- 遠くの木のかげ: 3段の三角の針葉樹を、奥ほど明るく小さく、ゆっくり動かす
  local base = map.height - 3 * 48
  local LAYERS = { { k = 0.15, col = "#1D2944", s = 0.7 }, { k = 0.3, col = "#16213A", s = 0.85 }, { k = 0.6, col = "#0F182B", s = 1 } }
  for li, L in ipairs(LAYERS) do
    set_alpha(0.95)
    for i = -1, 14 do
      local sp = 130 * L.s
      local sx = (i * sp - left * L.k) % (sp * 14) - sp
      local wx = left + sx
      local h = (200 + ((i * 37 + li * 11) % 5) * 40) * L.s
      local w = (90 + ((i * 53) % 3) * 20) * L.s
      local tx = wx + sp / 2
      rect(tx - 6 * L.s, base - h * 0.25, 12 * L.s, h * 0.25 + 300, L.col)
      for t = 0, 2 do
        local ty = base - h * 0.2 - t * h * 0.24
        local tw = w * (1 - t * 0.22)
        triangle(tx - tw / 2, ty, tx + tw / 2, ty, tx, ty - h * 0.42, L.col)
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
