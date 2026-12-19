-- Hopla ランタイム: シーンとオブジェクトの仕組み (エンジンに埋め込まれる)
local objects = {}
local scene_name = nil
local next_scene = nil
_G.objects = objects

local function load_data(rel)
  local chunk = __load_chunk(rel, {})
  local t = chunk()
  if type(t) ~= "table" then error(string.format(__T("%s の中身が正しくありません"), rel), 0) end
  return t
end

if __file_exists("project.lua") then
  __project = load_data("project.lua")
  config = {
    width = __project.width, height = __project.height,
    title = __project.title, background = __project.background,
    touch_pad = __project.touch_pad,
  }
end

local function attach_script(o)
  if o.script and o.script ~= "" then
    local env = setmetatable({ self = o }, { __index = _G })
    local chunk = __load_chunk(o.script, env)
    chunk()
    rawset(o, "__env", env)
  end
end

local function call(o, name, ...)
  local env = rawget(o, "__env")
  if env then
    local f = rawget(env, name)
    if f then f(...) end
  end
end

local function copy_obj(src)
  local o = {}
  for k, v in pairs(src) do
    if not (type(k) == "string" and k:sub(1, 2) == "__") then o[k] = v end
  end
  return o
end

local function build_scene(name)
  local data = load_data("scenes/" .. name .. ".lua")
  objects = {}
  _G.objects = objects
  for _, src in ipairs(data.objects or {}) do
    table.insert(objects, copy_obj(src))
  end
  scene_name = name
  __clear_motion()
  for _, o in ipairs(objects) do attach_script(o) end
  for _, o in ipairs(objects) do call(o, "start") end
end

-- ===== スクリプトから使える命令 =====
function find(name)
  for _, o in ipairs(objects) do
    if o.name == name and not o.__removed then return o end
  end
  return nil
end

function find_all(name)
  local list = {}
  for _, o in ipairs(objects) do
    if o.name == name and not o.__removed then table.insert(list, o) end
  end
  return list
end

function spawn(src, x, y)
  local base = src
  if type(src) == "string" then
    base = find(src)
    if not base then error(string.format(__T("「%s」という名前のオブジェクトがシーンにありません"), src), 2) end
  end
  local o = copy_obj(base)
  o.visible = true
  if x then o.x = x end
  if y then o.y = y end
  table.insert(objects, o)
  attach_script(o)
  call(o, "start")
  return o
end

function remove(o)
  if o then o.__removed = true end
end

function change_scene(name)
  if not __file_exists("scenes/" .. name .. ".lua") then
    error(string.format(__T("「%s」というシーンはありません"), tostring(name)), 2)
  end
  next_scene = name
end

function current_scene() return scene_name end

-- 大きさ (scale) を入れた、画面の上での四角
local function box_of(o)
  local s = o.scale or 1
  local w, h = (o.w or 0) * s, (o.h or 0) * s
  return o.x + ((o.w or 0) - w) / 2, o.y + ((o.h or 0) - h) / 2, w, h
end

function mouse_over(o)
  if not o then return false end
  local mx, my = mouse_x(), mouse_y()
  local x, y, w, h = box_of(o)
  return mx >= x and mx < x + w and my >= y and my < y + h
end

-- ===== なめらかに動かす (tween) =====
local PI = math.pi
local function bounce_out(t)
  if t < 1 / 2.75 then return 7.5625 * t * t
  elseif t < 2 / 2.75 then t = t - 1.5 / 2.75; return 7.5625 * t * t + 0.75
  elseif t < 2.5 / 2.75 then t = t - 2.25 / 2.75; return 7.5625 * t * t + 0.9375
  else t = t - 2.625 / 2.75; return 7.5625 * t * t + 0.984375 end
end
local EASE = {
  linear = function(t) return t end,
  ["in"] = function(t) return t * t * t end,
  out = function(t) t = 1 - t; return 1 - t * t * t end,
  inout = function(t) if t < 0.5 then return 4 * t * t * t end t = -2 * t + 2; return 1 - t * t * t / 2 end,
  back = function(t) local c = 1.70158; t = t - 1; return 1 + (c + 1) * t * t * t + c * t * t end,
  elastic = function(t)
    if t == 0 or t == 1 then return t end
    return 2 ^ (-10 * t) * math.sin((t * 10 - 0.75) * (2 * PI / 3)) + 1
  end,
  bounce = bounce_out,
}
local EASE_NAMES = '"linear" "in" "out" "inout" "back" "elastic" "bounce"'

function ease(name, t)
  local f = EASE[name or "out"]
  if not f then error(string.format(__T("「%s」という動き方はありません。使えるもの: %s"), tostring(name), EASE_NAMES), 2) end
  if t < 0 then t = 0 elseif t > 1 then t = 1 end
  return f(t)
end

function lerp(a, b, t) return a + (b - a) * t end

local tweens, timers = {}, {}
function __clear_motion() tweens = {}; timers = {} end

-- tween(物, { x = 100, scale = 1.2 }, 秒, 動き方, 終わった時の関数)
function tween(target, props, seconds, how, done)
  if type(target) ~= "table" then error(__T("tween の1番目には動かす物 (オブジェクトなど) を渡します"), 2) end
  if type(props) ~= "table" then error(__T("tween の2番目には { x = 100 } のように変えたい値を渡します"), 2) end
  if type(how) == "function" then done, how = how, nil end
  how = how or "out"
  if not EASE[how] then error(string.format(__T("「%s」という動き方はありません。使えるもの: %s"), tostring(how), EASE_NAMES), 2) end
  local tw = { target = target, from = {}, to = {}, time = 0, dur = math.max(tonumber(seconds) or 0.3, 0.0001), how = how, done = done }
  for k, v in pairs(props) do
    if type(v) ~= "number" then error(string.format(__T("tween で変えられるのは数だけです (%s)"), tostring(k)), 2) end
    local cur = target[k]
    if cur == nil then cur = (k == "scale" or k == "alpha") and 1 or 0 end
    tw.from[k] = cur; tw.to[k] = v
  end
  -- 同じ物の同じ値を動かしている古い tween は止める
  for _, o in ipairs(tweens) do
    if o.target == target then for k in pairs(props) do o.to[k] = nil end end
  end
  function tw:stop() self.stopped = true end
  table.insert(tweens, tw)
  return tw
end

function stop_tweens(target)
  for _, tw in ipairs(tweens) do if tw.target == target then tw.stopped = true end end
end

function is_moving(target)
  for _, tw in ipairs(tweens) do if tw.target == target and not tw.stopped and next(tw.to) then return true end end
  return false
end

-- after(秒, 関数) : 少し待ってから実行 / every(秒, 関数) : 決まった間隔でくり返す
function after(seconds, fn)
  local t = { left = tonumber(seconds) or 0, fn = fn }
  function t:stop() self.stopped = true end
  table.insert(timers, t); return t
end
function every(seconds, fn)
  local s = math.max(tonumber(seconds) or 1, 0.01)
  local t = { left = s, every = s, fn = fn }
  function t:stop() self.stopped = true end
  table.insert(timers, t); return t
end

-- 弾むように大きくして戻す (クリックした時などの演出)
function bounce(o, amount, seconds)
  amount = amount or 0.2; seconds = seconds or 0.25
  local base = o.__base_scale or o.scale or 1
  o.__base_scale = base
  o.scale = base * (1 + amount)
  tween(o, { scale = base }, seconds, "back", function() o.__base_scale = nil end)
end

local function update_motion(dt)
  local i = 1
  while i <= #tweens do
    local tw = tweens[i]
    if tw.stopped or tw.target.__removed or not next(tw.to) then table.remove(tweens, i)
    else
      tw.time = tw.time + dt
      local t = math.min(tw.time / tw.dur, 1)
      local e = EASE[tw.how](t)
      for k, v in pairs(tw.to) do tw.target[k] = tw.from[k] + (v - tw.from[k]) * e end
      if t >= 1 then
        table.remove(tweens, i)
        if tw.done then tw.done(tw.target) end
      else i = i + 1 end
    end
  end
  i = 1
  while i <= #timers do
    local t = timers[i]
    if t.stopped then table.remove(timers, i)
    else
      t.left = t.left - dt
      if t.left <= 0 then
        if t.every then t.left = t.left + t.every else table.remove(timers, i); i = i - 1 end
        t.fn()
      end
      i = i + 1
    end
  end
end

-- ===== 画面の演出 (フラッシュ・フェード・浮かぶ文字) =====
local overlay = nil   -- { color, a, ... }
local floaters = {}

local function overlay_to(color, a0, a1, seconds, done)
  overlay = { color = color or "black", a = a0 }
  tween(overlay, { a = a1 }, seconds, "linear", function()
    if a1 <= 0 then overlay = nil end
    if done then done() end
  end)
end
function flash(color, seconds) overlay_to(color or "white", 0.8, 0, seconds or 0.25) end
function fade_out(seconds, color, done)
  if type(color) == "function" then done, color = color, nil end
  overlay_to(color or "black", overlay and overlay.a or 0, 1, seconds or 0.5, done)
end
function fade_in(seconds, color, done)
  if type(color) == "function" then done, color = color, nil end
  overlay_to(color or "black", 1, 0, seconds or 0.5, done)
end

-- float_text("+10", x, y, 色, 大きさ) : ふわっと上がって消える文字
function float_text(s, x, y, color, size)
  local f = { s = tostring(s), x = x, y = y, color = color or "white", size = size or 28, alpha = 1 }
  table.insert(floaters, f)
  tween(f, { y = y - 50 }, 0.9, "out")
  tween(f, { alpha = 0 }, 0.9, "in", function() f.dead = true end)
  return f
end

-- ===== パーティクル (爆発・火花・煙・紙吹雪 など) =====
local parts, emitters = {}, {}
local weather_now = nil
local MAX_PARTS = 2000
local PRESET = {
  explosion = { count = 36, speed = {80, 360}, life = {0.35, 0.9}, size = {6, 16}, drag = 2.5, shrink = true, glow = true,
                colors = {"#fff3b0", "#ffc94d", "#ff8a2b", "#e2401c", "#8a8a8a"} },
  sparks    = { count = 22, speed = {160, 420}, life = {0.2, 0.5}, size = {2, 4}, gravity = 500, drag = 1, shape = "line", glow = true,
                colors = {"#fffbe0", "#ffd75e", "#ffae3b"} },
  smoke     = { count = 14, speed = {10, 50}, life = {0.9, 1.8}, size = {10, 22}, grow = 1.8, gravity = -40, drag = 1, fade = true, alpha = 0.6,
                colors = {"#9a9a9a", "#7d7d7d", "#b5b5b5"} },
  dust      = { count = 10, speed = {30, 110}, life = {0.3, 0.6}, size = {4, 9}, gravity = -20, drag = 4, fade = true, up = true,
                colors = {"#d9cbb0", "#c2b394"} },
  confetti  = { count = 50, speed = {200, 520}, life = {1.2, 2.2}, size = {5, 9}, gravity = 480, drag = 1.2, shape = "rect", up = true,
                colors = {"#ff5a7a", "#ffd23f", "#3ec7ff", "#6ee36b", "#b77bff"} },
  hit       = { count = 12, speed = {120, 300}, life = {0.15, 0.35}, size = {3, 7}, drag = 5, shrink = true,
                colors = {"#ffffff", "#ffe38a"} },
  magic     = { count = 24, speed = {20, 120}, life = {0.6, 1.2}, size = {2, 5}, gravity = -60, drag = 1.5, shape = "star", fade = true, glow = true,
                colors = {"#b48cff", "#7fd8ff", "#ffffff", "#ff9be8"} },
  fire      = { count = 6, speed = {20, 70}, life = {0.4, 0.8}, size = {6, 12}, gravity = -160, drag = 1, shrink = true, glow = true, up = true,
                colors = {"#fff0a0", "#ffb43c", "#ff6a1f", "#d9301a"} },
  bubbles   = { count = 8, speed = {10, 40}, life = {1.0, 2.0}, size = {3, 8}, gravity = -70, drag = 1, shape = "ring", fade = true,
                colors = {"#bfefff", "#ffffff"} },
  hearts    = { count = 8, speed = {30, 90}, life = {0.8, 1.4}, size = {6, 10}, gravity = -50, drag = 1.5, shape = "heart", fade = true, up = true,
                colors = {"#ff5a8a", "#ff8fb1"} },
}
local PRESET_NAMES = {}
for k in pairs(PRESET) do PRESET_NAMES[#PRESET_NAMES + 1] = '"' .. k .. '"' end
table.sort(PRESET_NAMES)
PRESET_NAMES = table.concat(PRESET_NAMES, " ")

local function rnd(a, b) return a + math.random() * (b - a) end

local function add_part(p)
  if #parts >= MAX_PARTS then table.remove(parts, 1) end
  parts[#parts + 1] = p
end

local function spawn_parts(x, y, kind, color, count, level)
  local pr = PRESET[kind]
  if not pr then error(string.format(__T("「%s」というパーティクルはありません。使えるもの: %s"), tostring(kind), PRESET_NAMES), level or 3) end
  local cols = pr.colors
  if type(color) == "string" or (type(color) == "table" and color.r) then cols = { color }
  elseif type(color) == "table" and #color > 0 then cols = color end
  for _ = 1, math.floor(count or pr.count) do
    local ang = pr.up and rnd(-PI * 0.85, -PI * 0.15) or rnd(0, PI * 2)
    local sp = rnd(pr.speed[1], pr.speed[2])
    add_part({ x = x, y = y, vx = math.cos(ang) * sp, vy = math.sin(ang) * sp, age = 0,
      life = rnd(pr.life[1], pr.life[2]), size = rnd(pr.size[1], pr.size[2]), color = cols[math.random(#cols)],
      pr = pr, rot = rnd(0, 360), spin = rnd(-540, 540) })
  end
end

-- particles(x, y, 種類, 色, 数) : その場所にパーティクルを出す
function particles(x, y, kind, color, count)
  spawn_parts(tonumber(x) or 0, tonumber(y) or 0, kind or "explosion", color, count, 3)
end

-- emitter(物, 種類, 1秒に出す数, 色) : 物から出し続ける (たいまつの火、煙など)。:stop() で止まる
function emitter(target, kind, per_second, color)
  if type(target) ~= "table" then error(__T("emitter の1番目には物 (オブジェクト) か { x = 100, y = 200 } を渡します"), 2) end
  if not PRESET[kind or "fire"] then spawn_parts(0, 0, kind, nil, 0, 3) end
  local e = { target = target, kind = kind or "fire", rate = per_second or 20, color = color, acc = 0 }
  function e:stop() self.stopped = true end
  emitters[#emitters + 1] = e
  return e
end

-- weather(種類, 量) : 画面全体に雨・雪・花びらを降らせる。weather("none") で止まる
local WEATHER = { rain = true, snow = true, petals = true, leaves = true }
function weather(kind, amount)
  if kind == nil or kind == "none" then weather_now = nil; return end
  if not WEATHER[kind] then error(string.format(__T("「%s」という天気はありません。使えるもの: %s"), tostring(kind), '"rain" "snow" "petals" "leaves" "none"'), 2) end
  weather_now = { kind = kind, amount = tonumber(amount) or 1, acc = 0 }
end

local function weather_spawn(dt)
  local w = weather_now
  if not w then return end
  local W, H = width(), height()
  local rate = ({ rain = 260, snow = 60, petals = 14, leaves = 10 })[w.kind] * w.amount * (W / 1280)
  w.acc = w.acc + rate * dt
  while w.acc >= 1 do
    w.acc = w.acc - 1
    local x = rnd(-100, W + 100)
    if w.kind == "rain" then
      add_part({ x = x, y = -20, vx = -120, vy = rnd(800, 1000), age = 0, life = (H + 60) / 800, size = rnd(1, 2),
        color = "#a9c6ff", pr = { shape = "line", alpha = 0.55, stretch = 0.025 }, weather = true })
    elseif w.kind == "snow" then
      add_part({ x = x, y = -10, vx = rnd(-20, 20), vy = rnd(40, 90), age = 0, life = (H + 40) / 40, size = rnd(2, 5),
        color = "white", pr = { alpha = 0.9 }, sway = rnd(10, 30), phase = rnd(0, 6), weather = true })
    else
      local cols = w.kind == "petals" and { "#ffc0d6", "#ffd6e4", "#ff9fbf" } or { "#e0902a", "#c8641e", "#e8b83a", "#9a5a1e" }
      add_part({ x = x, y = -10, vx = rnd(20, 70), vy = rnd(50, 100), age = 0, life = (H + 40) / 50, size = rnd(5, 9),
        color = cols[math.random(#cols)], pr = { shape = "rect", alpha = 1 }, sway = rnd(20, 50), phase = rnd(0, 6),
        rot = rnd(0, 360), spin = rnd(-180, 180), weather = true })
    end
  end
end

local function update_parts(dt)
  weather_spawn(dt)
  local i = 1
  while i <= #emitters do
    local e = emitters[i]
    if e.stopped or e.target.__removed then table.remove(emitters, i)
    else
      e.acc = e.acc + e.rate * dt
      local n = math.floor(e.acc)
      if n > 0 then
        e.acc = e.acc - n
        local x, y = e.target.x or 0, e.target.y or 0
        if e.target.w then local bx, by, bw, bh = box_of(e.target); x, y = bx + bw / 2, by + bh / 2 end
        spawn_parts(x, y, e.kind, e.color, n)
      end
      i = i + 1
    end
  end
  local H = height()
  i = 1
  while i <= #parts do
    local p = parts[i]
    p.age = p.age + dt
    if p.age >= p.life or (p.weather and p.y > H + 20) then table.remove(parts, i)
    else
      local pr = p.pr
      if pr.drag then local k = math.max(0, 1 - pr.drag * dt); p.vx = p.vx * k; p.vy = p.vy * k end
      p.vy = p.vy + (pr.gravity or 0) * dt
      p.x = p.x + p.vx * dt; p.y = p.y + p.vy * dt
      if p.sway then p.x = p.x + math.sin(p.age * 2 + p.phase) * p.sway * dt end
      if p.spin then p.rot = p.rot + p.spin * dt end
      i = i + 1
    end
  end
end

local function draw_parts()
  for _, p in ipairs(parts) do
    local pr = p.pr
    local t = p.age / p.life
    local s = p.size
    if pr.shrink then s = s * (1 - t) elseif pr.grow then s = s * (1 + pr.grow * t) end
    local a = (pr.alpha or 1)
    if pr.fade then a = a * (1 - t) elseif t > 0.7 then a = a * (1 - t) / 0.3 end
    set_alpha(a)
    local sh = pr.shape
    if sh == "line" then
      local k = pr.stretch or 0.04
      line(p.x, p.y, p.x - p.vx * k, p.y - p.vy * k, p.color, s)
    elseif sh == "rect" then
      rect(p.x - s / 2, p.y - s / 4, s, s / 2, p.color, p.rot)
    elseif sh == "star" then
      line(p.x - s * 1.5, p.y, p.x + s * 1.5, p.y, p.color, math.max(1, s / 2))
      line(p.x, p.y - s * 1.5, p.x, p.y + s * 1.5, p.color, math.max(1, s / 2))
      circle(p.x, p.y, s * 0.6, p.color)
    elseif sh == "ring" then
      circle_line(p.x, p.y, s, p.color, 1.5)
    elseif sh == "heart" then
      circle(p.x - s * 0.35, p.y, s * 0.45, p.color); circle(p.x + s * 0.35, p.y, s * 0.45, p.color)
      rect(p.x - s * 0.42, p.y - s * 0.42, s * 0.84, s * 0.84, p.color, 45)
    else
      circle(p.x, p.y, s, p.color)
    end
    if pr.glow and t < 0.8 then light(p.x, p.y, s * 6, 0, (1 - t) * 0.7) end
  end
  set_alpha(1)
end

-- ===== 当たった時の演出 =====
local stop_left = 0
-- hit_stop(秒) : ほんの少しだけゲームを止めて、当たった重さを出す
function hit_stop(seconds) stop_left = math.max(stop_left, tonumber(seconds) or 0.08) end

-- hit_flash(物, 色, 秒) : 物を一瞬白く (色) 光らせる
function hit_flash(o, color, seconds)
  if type(o) ~= "table" then return end
  o.flash = 1; o.flash_color = color or "white"
  tween(o, { flash = 0 }, seconds or 0.15, "linear")
end

-- blink(物, 秒, 間隔) : 物を点滅させる (やられた後の無敵時間など)
function blink(o, seconds, interval)
  if type(o) ~= "table" then return end
  if o.__blink_timer then o.__blink_timer:stop() end
  local h = every(interval or 0.08, function() o.__blink = not o.__blink end)
  o.__blink_timer = h
  after(seconds or 1, function() h:stop(); if o.__blink_timer == h then o.__blink = nil; o.__blink_timer = nil end end)
end

-- dissolve(物, 秒, 終わった時の関数) : 物が溶けるように消える (関数がなければ最後に消す)
function dissolve(o, seconds, done)
  if type(o) ~= "table" then return end
  o.dissolve = o.dissolve or 0
  tween(o, { dissolve = 1 }, seconds or 0.8, "linear", function()
    if done then done(o) else remove(o) end
  end)
end

-- impact(x, y, 強さ) : 揺れ + ヒットストップ + 火花 をまとめて (アクションの「当たった!」)
function impact(x, y, power)
  power = tonumber(power) or 1
  shake(6 * power, 0.2)
  hit_stop(0.05 * power)
  spawn_parts(x, y, "hit", nil, math.floor(12 * power))
  if power >= 1.5 then shockwave(x, y, 160 * power, 0.6) end
end

-- ===== リストの道具 (カードの山札など) =====
function shuffle(list)
  for i = #list, 2, -1 do
    local j = math.random(i)
    list[i], list[j] = list[j], list[i]
  end
  return list
end
function pick(list) if #list == 0 then return nil end return list[math.random(#list)] end
function remove_from(list, item)
  for i = #list, 1, -1 do if list[i] == item then table.remove(list, i); return true end end
  return false
end
function contains(list, item)
  for _, v in ipairs(list) do if v == item then return true end end
  return false
end

-- ===== 並べる (手札・横一列・ます目) =====
local function check_list(list, fname)
  if type(list) ~= "table" then error(string.format(__T("%s には並べたいオブジェクトのリスト ({ a, b, c } や find_all の結果) を渡します"), fname), 3) end
end

-- arrange_hand(カード, 真ん中のx, y, 間隔, かたむき) : 扇のように並べる。selected = true のカードは少し上がる
function arrange_hand(cards, cx, y, gap, angle, seconds)
  check_list(cards, "arrange_hand")
  local n = #cards
  if n == 0 then return end
  local w = cards[1].w or 100
  gap = gap or (w * 0.8)
  angle = angle or 4
  local mid = (n + 1) / 2
  for i, c in ipairs(cards) do
    if not c.dragging then
      local k = i - mid
      local tx = cx + k * gap - (c.w or w) / 2
      local ty = y + math.abs(k) * math.abs(k) * angle * 0.6
      if c.selected then ty = ty - (c.h or 140) * 0.2 end
      tween(c, { x = tx, y = ty, rotation = k * angle }, seconds or 0.25, "out")
      c.z = i
    end
  end
end

-- arrange_row(物, x, y, 間隔) : 左から横に並べる
function arrange_row(list, x, y, gap, seconds)
  check_list(list, "arrange_row")
  local cx = x
  for i, o in ipairs(list) do
    if not o.dragging then tween(o, { x = cx, y = y, rotation = 0 }, seconds or 0.25, "out") end
    cx = cx + (o.w or 0) + (gap or 10)
    o.z = i
  end
end

-- arrange_grid(物, x, y, 列の数, 横の間隔, 縦の間隔)
function arrange_grid(list, x, y, cols, gx, gy, seconds)
  check_list(list, "arrange_grid")
  cols = math.max(1, cols or 4)
  for i, o in ipairs(list) do
    local c, r = (i - 1) % cols, (i - 1) // cols
    local tx = x + c * ((o.w or 0) + (gx or 10))
    local ty = y + r * ((o.h or 0) + (gy or gx or 10))
    if not o.dragging then tween(o, { x = tx, y = ty, rotation = 0 }, seconds or 0.25, "out") end
  end
end

-- ===== マウスで触る (クリック・ドラッグ) =====
-- スクリプトに on_click / on_drag_start / on_drag / on_drop / on_mouse_enter / on_mouse_exit を書くと呼ばれる
-- オブジェクトの draggable = true でドラッグできる
local drag = nil   -- { o, dx, dy }

local function order_of(list)
  local arr = {}
  for i, o in ipairs(list) do arr[i] = o; o.__i = i end
  table.sort(arr, function(a, b)
    local za, zb = a.z or 0, b.z or 0
    if a.ui then za = za + 1e9 end
    if b.ui then zb = zb + 1e9 end
    if a.dragging then za = math.huge end
    if b.dragging then zb = math.huge end
    if za ~= zb then return za < zb end
    return a.__i < b.__i
  end)
  return arr
end

local function wants_mouse(o)
  if o.draggable then return true end
  local env = rawget(o, "__env")
  return env and (rawget(env, "on_click") or rawget(env, "on_mouse_enter") or rawget(env, "on_mouse_exit")
    or rawget(env, "on_drag_start") or rawget(env, "on_drop")) and true or false
end

-- object_at(x, y [, 除く物]) : その場所で一番手前にあるオブジェクト
function object_at(x, y, except)
  local arr = order_of(objects)
  for i = #arr, 1, -1 do
    local o = arr[i]
    if o ~= except and not o.__removed and o.visible ~= false then
      local bx, by, bw, bh = box_of(o)
      if x >= bx and x < bx + bw and y >= by and y < by + bh then return o end
    end
  end
  return nil
end

local press = nil   -- 押した物と場所 (クリックかドラッグかを決めるため)

local function update_mouse()
  local mx, my = mouse_x(), mouse_y()
  -- 手前から順に、マウスを使うオブジェクトを探す
  local top = nil
  if not drag then
    local arr = order_of(objects)
    for i = #arr, 1, -1 do
      local o = arr[i]
      if not o.__removed and o.visible ~= false and wants_mouse(o) and mouse_over(o) then top = o; break end
    end
  else top = drag.o end
  for _, o in ipairs(objects) do
    local h = (o == top)
    if h ~= (o.hovered or false) then
      o.hovered = h
      call(o, h and "on_mouse_enter" or "on_mouse_exit")
    end
  end
  if mouse_pressed() and top and not drag then
    press = { o = top, x = mx, y = my }
  end
  -- 押したまま少し動かしたらドラッグ、動かさずに離したらクリック
  if press and not drag then
    local o = press.o
    if o.__removed then press = nil
    elseif mouse() then
      if o.draggable and (math.abs(mx - press.x) > 5 or math.abs(my - press.y) > 5) then
        drag = { o = o, dx = press.x - o.x, dy = press.y - o.y }
        o.dragging = true
        press = nil
        stop_tweens(o)
        call(o, "on_drag_start")
      end
    else
      press = nil
      if mouse_over(o) then call(o, "on_click") end
    end
  end
  if drag then
    local o = drag.o
    if o.__removed then drag = nil
    elseif mouse() then
      o.x, o.y = mx - drag.dx, my - drag.dy
      call(o, "on_drag")
    else
      o.dragging = false
      drag = nil
      call(o, "on_drop", object_at(mx, my, o))
    end
  end
end

-- send(物 または 名前, "関数の名前", ...) : ほかのオブジェクトのスクリプトの関数を呼ぶ
function send(target, fname, ...)
  local o = target
  if type(target) == "string" then
    o = find(target)
    if not o then error(string.format(__T("「%s」という名前のオブジェクトがシーンにありません"), target), 2) end
  end
  if type(o) ~= "table" then error(__T("send の1番目にはオブジェクトか、その名前を渡します"), 2) end
  local env = rawget(o, "__env")
  local f = env and rawget(env, fname)
  if not f then error(string.format(__T("「%s」のスクリプトに %s という関数がありません"), tostring(o.name), tostring(fname)), 2) end
  return f(...)
end

function dragging_object() return drag and drag.o or nil end

-- ===== 毎フレームの処理 =====
local function draw_obj(o, ghost)
  if o.visible == false or o.__blink then return end
  local a = o.alpha
  local x, y, w, h = box_of(o)
  local s = o.scale or 1
  local t = o.type
  -- 影 (shadow = true) と ふち (border = 色, border_width = 太さ)
  if o.shadow and not ghost and (t == "rect" or t == "image") then
    set_alpha((a or 1) * (a or 1) * 0.35 * (1 - (o.dissolve or 0)))
    rect(x + 6 * s, y + 8 * s, w, h, "black", o.rotation or 0)
    set_alpha(a or 1)
  end
  -- 白く光る (flash) ・溶ける (dissolve)
  if not ghost and ((o.flash or 0) > 0 or (o.dissolve or 0) > 0) then
    __obj_fx(o.flash or 0, o.flash_color or "white", o.dissolve or 0)
  end
  if o.border and t == "rect" then
    local b = (o.border_width or 3) * s
    rect(x - b, y - b, w + b * 2, h + b * 2, o.border, o.rotation or 0)
  end
  if t == "rect" then
    rect(x, y, w, h, o.color, o.rotation or 0)
  elseif t == "circle" then
    __ellipse(x + w / 2, y + h / 2, w / 2, h / 2, o.color)
  elseif t == "text" then
    text(o.text or "", x, y, (o.size or 24) * s, o.color, o.outline)
  elseif t == "image" then
    if o.image and o.image ~= "" then
      __image_box(o.image, x, y, w, h, o.rotation or 0, o.color, o.flip)
    end
  end
end

function __hopla_start()
  if __project and __project.start then build_scene(__project.start) end
  if start then start() end
end

function __hopla_update(dt)
  if stop_left > 0 then stop_left = stop_left - dt; return end
  update_motion(dt)
  update_parts(dt)
  update_mouse()
  local n = #objects
  for i = 1, n do
    local o = objects[i]
    if not o.__removed then call(o, "update", dt) end
  end
  if update then update(dt) end
  for i = #objects, 1, -1 do
    if objects[i].__removed then table.remove(objects, i) end
  end
  -- 残像 (trail = true か 数) のための位置の記録
  for _, o in ipairs(objects) do
    if o.trail then
      local tr = o.__trail or {}
      o.__trail = tr
      table.insert(tr, 1, { o.x, o.y, o.rotation })
      local n = (type(o.trail) == "number" and o.trail or 8)
      while #tr > n do table.remove(tr) end
    elseif o.__trail then o.__trail = nil end
  end
  for i = #floaters, 1, -1 do if floaters[i].dead then table.remove(floaters, i) end end
  if next_scene then
    local s = next_scene
    next_scene = nil
    drag = nil; press = nil; floaters = {}; overlay = nil
    parts = {}; emitters = {}; stop_left = 0; weather_now = nil
    build_scene(s)
  end
end

local function draw_trail(o)
  local tr = o.__trail
  if not tr or #tr == 0 or o.visible == false then return end
  local ox, oy, orot = o.x, o.y, o.rotation
  local n = #tr
  for i = 1, n, 2 do
    local p = tr[i]
    o.x, o.y, o.rotation = p[1], p[2], p[3]
    set_alpha((o.alpha or 1) * 0.45 * (1 - (i - 1) / n))
    draw_obj(o, true)
  end
  o.x, o.y, o.rotation = ox, oy, orot
end

function __hopla_draw()
  local arr = order_of(objects)
  local ui = {}
  for i = 1, #arr do
    local o = arr[i]
    if o.ui and not o.__removed then ui[#ui + 1] = o
    elseif not o.__removed then
      if o.trail then draw_trail(o) end
      set_alpha(o.alpha or 1)   -- alpha (0〜1) はスクリプトの draw にも効く
      draw_obj(o)
      if not o.__blink then call(o, "draw") end
      __obj_fx()
      set_alpha(1)
      if (tonumber(o.light) or 0) > 0 and o.visible ~= false then
        local x, y, w, h = box_of(o)
        light(x + w / 2, y + h / 2, tonumber(o.light) or 120, o.light_flicker and 1 or 0)
      end
    end
  end
  if draw then draw() end
  set_alpha(1)
  draw_parts()
  __draw_darkness(width(), height())
  -- ui = true の物は暗さの上に描く (スコア・ボタンなど)
  for _, o in ipairs(ui) do
    set_alpha(o.alpha or 1)
    draw_obj(o)
    if not o.__blink then call(o, "draw") end
    __obj_fx()
    set_alpha(1)
  end
  for _, f in ipairs(floaters) do
    set_alpha(f.alpha)
    local w = text_width(f.s, f.size)
    text(f.s, f.x - w / 2, f.y, f.size, f.color, "black")
  end
  set_alpha(1)
  if overlay and overlay.a > 0 then
    set_alpha(overlay.a)
    rect(0, 0, width(), height(), overlay.color)
    set_alpha(1)
  end
end
