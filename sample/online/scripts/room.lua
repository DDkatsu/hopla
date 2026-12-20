-- オンライン対戦のサンプル: 同じ部屋に入った人の丸が 画面に出る
-- 2つ起動するか、スマホ用に書き出して 2台で開くと 動きが伝わる
local others = {}   -- 番号 → { body = 丸, tag = 名札 }

local COLORS = { "#0092B8", "#F59E0B", "#EF476F", "#22C55E", "#7C3AED", "#14B8A6", "#F97316", "#64748B" }

local function color_of(id) return COLORS[(id - 1) % #COLORS + 1] end

local function add_other(id)
  if others[id] then return end
  local body = spawn("Other", -200, -200)
  body.color = color_of(id)
  body.visible = false            -- 位置が届くまでは隠しておく
  local tag = spawn("Tag", -200, -200)
  tag.text = id .. "P"
  others[id] = { body = body, tag = tag, tx = nil, ty = nil }
end

function start()
  find("Help").text = "矢印キー / WASD / 画面タップ: 動く   スペース: 手をふる   R: 入り直し"
  net_join("lobby")
end

-- 部屋に入れた
function on_net_connect(id)
  local me = find("Me")
  me.color = color_of(id)
  float_text(id .. "P として入りました", me.x + 32, me.y - 10)
end

-- だれかが来た (入ったときに もういた人の分も呼ばれる)
function on_net_join(id) add_other(id) end

-- だれかが帰った
function on_net_leave(id)
  local o = others[id]
  if o then remove(o.body); remove(o.tag); others[id] = nil end
end

-- データが届いた
function on_net_message(from, data)
  add_other(from)
  local o = others[from]
  if data.kind == "pos" then
    if not o.tx then o.body.x, o.body.y = data.x, data.y end   -- 初めては すぐその場所へ
    o.tx, o.ty = data.x, data.y
    o.body.visible = true
  elseif data.kind == "wave" then
    float_text("やあ!", o.body.x + 32, o.body.y - 10)
    bounce(o.body)
  end
end

function on_net_error(why)
  if why == "full" then float_text("部屋が満員です", 640, 360) end
end

function update(dt)
  -- 届いた位置へ なめらかに寄せる (送るのは1秒に15回なので そのままだとカクつく)
  for _, o in pairs(others) do
    if o.tx then
      local k = math.min(1, dt * 12)
      o.body.x = o.body.x + (o.tx - o.body.x) * k
      o.body.y = o.body.y + (o.ty - o.body.y) * k
    end
    o.tag.x, o.tag.y = o.body.x + 8, o.body.y - 26
  end

  local st = net_status()
  local labels = {
    offline = "つながっていません",
    connecting = "つないでいます…",
    online = "オンライン: " .. #net_players() .. " 人  (あなたは " .. tostring(net_id()) .. "P)",
    full = "部屋が満員です",
    error = "サーバーにつながりません (server/relay.js を動かしていますか?)",
  }
  self.text = labels[st] or st

  if key_pressed("r") then net_leave(); net_join("lobby") end
end
