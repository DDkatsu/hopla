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
    touch_pad = __project.touch_pad, antialias = __project.antialias,
    font_pixel = __project.font_pixel,
    font_base = __project.font_base, icon = __project.icon,
  }
end

-- 命令に渡された値の種類を確かめる。違う時は、呼んだ人の行を指して Lua と同じ形のエラーにする
-- (エラー解説が「〜に渡す値の種類が違います」と説明できるように。中の行で分かりにくく止まらないように)
local function need_num(fname, i, v, opt)
  if v == nil and opt then return end
  if type(v) == "number" or (type(v) == "string" and tonumber(v)) then return end
  error(string.format("bad argument #%d to '%s' (number expected, got %s)", i, fname, v == nil and "no value" or type(v)), 3)
end
-- リスト (表) を受け取る命令用。nil のままだと中の行で「長さが取れない」と分かりにくく止まっていた
local function need_tbl(fname, i, v)
  if type(v) == "table" then return end
  error(string.format("bad argument #%d to '%s' (table expected, got %s)", i, fname, v == nil and "no value" or type(v)), 3)
end
-- 物理の命令用: 数であることに加えて、0 で割った時などの nan / inf も止める (物理エンジンが落ちるため)
local function need_fin(fname, i, v, opt)
  if v == nil and opt then return end
  local n = tonumber(v)
  if type(v) ~= "number" and not (type(v) == "string" and n) then
    error(string.format("bad argument #%d to '%s' (number expected, got %s)", i, fname, v == nil and "no value" or type(v)), 3)
  end
  if n ~= n or n == math.huge or n == -math.huge then
    error(string.format(__T("%s の %d 番目が 計算できない数 (%s) になっています。0 で割っていないか確かめてください"), fname, i, n ~= n and "nan" or tostring(n)), 3)
  end
end
-- あとで描く色 (浮かぶ文字・フラッシュ・パーティクルなど) を、渡したその場で確かめる
local function need_color(v)
  if v == nil then return end
  local ok, e = pcall(__check_color, v)
  if not ok then error(e, 3) end
end
-- 色の一覧 { "red", "#ffcc00" } か (1つの色 {255,128,0} とは区別する)
local function color_list(c) return type(c) == "table" and #c > 0 and type(c[1]) ~= "number" end
-- オブジェクトを受け取る命令用。nil の時は、find の名前のまちがいが多いので そのことも書く
local function need_obj(fname, v)
  if type(v) == "table" and v.x ~= nil then return end
  if v == nil then error(string.format(__T("%s の1番目が nil です。find(\"名前\") の名前が、オブジェクトの名前と合っているか確かめてください"), fname), 3) end
  error(string.format(__T("%s の1番目にはオブジェクトを渡します"), fname), 3)
end
-- あとで呼ぶ関数 (終わった時の処理など) を受け取る命令用。関数でない値をそのまま覚えると、
-- 呼ぶ時にエンジンの中の行で「attempt to call a string value」と止まり、どこで渡したか分からなかった
local function need_opt_fn(fname, i, v)
  if v == nil or type(v) == "function" then return end
  error(string.format("bad argument #%d to '%s' (function expected, got %s)", i, fname, type(v)), 3)
end
local function need_fn(fname, v)
  if type(v) == "function" then return end
  error(string.format(__T("%s の2番目には、あとで動かす処理を function() 〜 end で包んで渡します (例: %s(1, function() change_scene(\"title\") end))"), fname, fname), 3)
end

-- エンジンが呼ぶ関数の名前。Update・on_Click・onclick・updat のように少し違う名前で書くと、
-- 何も言われずに呼ばれないままになるので、近い名前を見つけたら print で知らせる
local CALLBACKS = { "start", "update", "draw", "draw_ui", "on_click", "on_drag_start", "on_drag", "on_drop",
  "on_mouse_enter", "on_mouse_exit", "on_hit", "on_net_connect", "on_net_join", "on_net_leave", "on_net_message", "on_net_error" }
local CALLBACK_SET = {}
for _, n in ipairs(CALLBACKS) do CALLBACK_SET[n] = true end
local function one_char_off(a, b)   -- a が b から1文字 抜けた形か (updat・on_clik。updater のような長い名前は自分の関数とみなす)
  if #a + 1 ~= #b then return false end
  for i = 1, #b do if b:sub(1, i - 1) .. b:sub(i + 1) == a then return true end end
  return false
end
local function near_callback(name)
  if CALLBACK_SET[name] or type(name) ~= "string" then return nil end
  local low = name:lower()
  local flat = low:gsub("_", "")
  for _, n in ipairs(CALLBACKS) do
    if low == n or flat == n:gsub("_", "") then return n end   -- Update・ON_CLICK・onclick・onClick
    if #n >= 6 and one_char_off(low, n) then return n end
  end
  return nil
end
local warned_names = {}
local function warn_callback_names(env, where)
  for k, v in pairs(env) do
    if type(v) == "function" then
      local n = near_callback(k)
      local key = where .. ":" .. tostring(k)
      if n and not warned_names[key] and rawget(env, n) == nil then
        warned_names[key] = true
        print(string.format(__T("注意: %s の「%s」は呼ばれません。「%s」のことですか?"), where, k, n))
      end
    end
  end
end

local function attach_script(o)
  if o.script and o.script ~= "" then
    local env = setmetatable({ self = o }, { __index = _G })
    local chunk = __load_chunk(o.script, env)
    chunk()
    rawset(o, "__env", env)
    warn_callback_names(env, o.script)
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
  local list = data.objects or {}
  local rel = "scenes/" .. name .. ".lua"
  -- 手で書きかえたシーンの形の間違いは、エンジンの中の行ではなくファイルと何番目かで知らせる
  if type(list) ~= "table" then
    error(string.format(__T("%s の objects が表ではありません (%s)。objects = { { name = \"...\", type = \"rect\", ... }, ... } の形で書いてください"), rel, type(list)), 0)
  end
  for i, src in ipairs(list) do
    if type(src) ~= "table" then
      error(string.format(__T("%s の objects の %d 番目が表ではありません (%s)。{ name = \"...\", type = \"rect\", ... } の形で書いてください"), rel, i, type(src)), 0)
    end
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

-- グループ: 名前がちがう物をまとめて扱う (敵が何種類もいる、拾える物がいろいろある など)
-- self.group = "enemy" か "enemy boss" (空白かカンマで区切ると いくつでも) か { "enemy", "boss" }
function in_group(o, g)
  if type(o) ~= "table" then return false end
  local s = rawget(o, "group")
  if s == nil then return false end
  if type(s) == "table" then
    for _, v in ipairs(s) do if v == g then return true end end
    return false
  end
  for w in tostring(s):gmatch("[^%s,]+") do if w == g then return true end end
  return false
end
function find_group(g)
  if type(g) ~= "string" or g == "" then error(__T("find_group にはグループの名前を文字で渡します (例: find_group(\"enemy\"))"), 2) end
  local list = {}
  for _, o in ipairs(objects) do
    if not o.__removed and in_group(o, g) then list[#list + 1] = o end
  end
  return list
end

function spawn(src, x, y)
  local base = src
  if type(src) == "string" then
    base = find(src)
    if not base then error(string.format(__T("「%s」という名前のオブジェクトがシーンにありません"), src), 2) end
  else
    need_obj("spawn", src)
  end
  need_num("spawn", 2, x, true); need_num("spawn", 3, y, true)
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
  if o ~= nil and o ~= false and type(o) ~= "table" then need_obj("remove", o) end   -- remove("Coin") のように名前を渡した時も、ここで分かるように
  if o then o.__removed = true end
end

-- hit(a, b): 物と物の当たり。消した物を find すると nil になるので、nil や消した物は「当たっていない」にする。
-- (前は「bad argument #2 to 'hit'」で止まっていた。if hit(self, find("Coin")) は よく書くので)
-- 名前のまちがいにも気づけるよう、nil の時は その行ごとに1回だけ知らせる
local c_hit = hit
local hit_warned = {}
function hit(a, b, ...)
  if select("#", ...) == 0 then
    if a == nil or b == nil then
      local info = debug.getinfo(2, "Sl")
      local where = info and ((info.short_src or "?") .. ":" .. (info.currentline or 0)) or "?"
      if not hit_warned[where] then
        hit_warned[where] = true
        print(string.format(__T("%s: hit に nil を渡したので「当たっていない」にしました (消した物か、find の名前のまちがいかもしれません)"), where))
      end
      return false
    end
    if type(a) ~= "table" then error(string.format(__T("%s の1番目にはオブジェクトを渡します"), "hit"), 2) end
    if type(b) ~= "table" then error(string.format(__T("%s の2番目にはオブジェクトを渡します"), "hit"), 2) end
    if rawget(a, "__removed") or rawget(b, "__removed") then return false end
    return c_hit(a, b)
  end
  -- hit(x1, y1, w1, h1, x2, y2, w2, h2)
  local v = { a, b, ... }
  for i = 1, 8 do need_num("hit", i, v[i]) end
  return c_hit(a, b, ...)
end

-- つづりの近さ (入れかえ・足し・消しの回数)
local function name_dist(a, b)
  local la, lb = #a, #b
  local prev = {}
  for j = 0, lb do prev[j] = j end
  for i = 1, la do
    local cur = { [0] = i }
    for j = 1, lb do
      local c = (a:sub(i, i) == b:sub(j, j)) and 0 or 1
      cur[j] = math.min(prev[j] + 1, cur[j - 1] + 1, prev[j - 1] + c)
    end
    prev = cur
  end
  return prev[lb]
end

-- 名前の打ちまちがい ("sparkl" "snw" など) に、表の中のいちばん近い名前を「もしかして」で添える
local function maybe_name(s, tbl)
  if type(s) ~= "string" or s == "" then return "" end
  local best, bd = nil, math.huge
  for k in pairs(tbl) do
    if type(k) == "string" then local d = name_dist(s:lower(), k) if d < bd or (d == bd and k < best) then best, bd = k, d end end
  end
  if best and bd <= math.max(1, #s // 3) then return "  " .. string.format(__T("もしかして「%s」?"), best) end
  return ""
end

function change_scene(name)
  if type(name) == "number" then name = tostring(name) end   -- scenes/1.lua なども今までどおり
  if type(name) ~= "string" then
    error(string.format("bad argument #1 to 'change_scene' (string expected, got %s)", name == nil and "no value" or type(name)), 2)
  end
  local names = __scene_names()
  for _, n in ipairs(names) do if n == name then next_scene = name; return end end
  -- 無い時: 大文字・小文字だけ違う名前 (Windows では動いてもスマホ・ブラウザでは動かない) と 近い名前を探す
  for _, n in ipairs(names) do
    if n:lower() == name:lower() then
      error(string.format(__T("「%s」というシーンはありません。「%s」ならあります (大文字と小文字は別の名前です。Windows で動いても スマホ・ブラウザ用では止まります)"), name, n), 2)
    end
  end
  local best, bd = nil, math.huge
  for _, n in ipairs(names) do
    local d = name_dist(name:lower(), n:lower())
    if d < bd then best, bd = n, d end
  end
  if best and bd <= math.max(2, #name // 3) then
    error(string.format(__T("「%s」というシーンはありません。もしかして「%s」?"), name, best), 2)
  end
  if #names == 0 then error(string.format(__T("「%s」というシーンはありません"), name), 2) end
  table.sort(names)
  error(string.format(__T("「%s」というシーンはありません (あるシーン: %s)"), name, table.concat(names, ", ")), 2)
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
  need_obj("mouse_over", o)
  local mx, my = mouse_x(), mouse_y()
  if not o.ui and to_world then mx, my = to_world(mx, my) end   -- カメラが動いていても、世界の位置で比べる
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
  if type(name) == "string" and not EASE[name] and EASE[name:lower()] then name = name:lower() end   -- "Bounce" も同じ
  local f = EASE[name or "out"]
  if not f then error(string.format(__T("「%s」という動き方はありません。使えるもの: %s"), tostring(name), EASE_NAMES) .. maybe_name(name, EASE), 2) end
  need_num("ease", 2, t); t = tonumber(t)
  if t < 0 then t = 0 elseif t > 1 then t = 1 end
  return f(t)
end

function lerp(a, b, t) need_num("lerp", 1, a); need_num("lerp", 2, b); need_num("lerp", 3, t); return a + (b - a) * t end

local tweens, timers = {}, {}
-- エラーの「もしかして」用: 今のシーンのオブジェクトの名前
function __object_names() local t = {} for _, o in ipairs(objects) do if type(o.name) == "string" then t[#t + 1] = o.name end end return t end
function __clear_motion() tweens = {}; timers = {} end

-- tween(物, { x = 100, scale = 1.2 }, 秒, 動き方, 終わった時の関数)
function tween(target, props, seconds, how, done)
  if type(target) ~= "table" then error(__T("tween の1番目には動かす物 (オブジェクトなど) を渡します"), 2) end
  if type(props) ~= "table" then error(__T("tween の2番目には { x = 100 } のように変えたい値を渡します"), 2) end
  if type(how) == "function" then done, how = how, nil end
  need_opt_fn("tween", 5, done)
  how = how or "out"
  if type(how) == "string" and not EASE[how] and EASE[how:lower()] then how = how:lower() end
  if not EASE[how] then error(string.format(__T("「%s」という動き方はありません。使えるもの: %s"), tostring(how), EASE_NAMES) .. maybe_name(how, EASE), 2) end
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
  need_num("after", 1, seconds, true); need_fn("after", fn)
  local t = { left = tonumber(seconds) or 0, fn = fn }
  function t:stop() self.stopped = true end
  table.insert(timers, t); return t
end
function every(seconds, fn)
  need_num("every", 1, seconds, true); need_fn("every", fn)
  local s = math.max(tonumber(seconds) or 1, 0.01)
  local t = { left = s, every = s, fn = fn }
  function t:stop() self.stopped = true end
  table.insert(timers, t); return t
end

-- 弾むように大きくして戻す (クリックした時などの演出)
function bounce(o, amount, seconds)
  need_obj("bounce", o); need_num("bounce", 2, amount, true); need_num("bounce", 3, seconds, true)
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
function flash(color, seconds) need_color(color); need_num("flash", 2, seconds, true); overlay_to(color or "white", 0.8, 0, seconds or 0.25) end
function fade_out(seconds, color, done)
  if type(color) == "function" then done, color = color, nil end
  need_num("fade_out", 1, seconds, true); need_color(color); need_opt_fn("fade_out", 3, done)
  overlay_to(color or "black", overlay and overlay.a or 0, 1, seconds or 0.5, done)
end
function fade_in(seconds, color, done)
  if type(color) == "function" then done, color = color, nil end
  need_num("fade_in", 1, seconds, true); need_color(color); need_opt_fn("fade_in", 3, done)
  overlay_to(color or "black", 1, 0, seconds or 0.5, done)
end

-- float_text("+10", x, y, 色, 大きさ) : ふわっと上がって消える文字
function float_text(s, x, y, color, size)
  need_num("float_text", 2, x); need_num("float_text", 3, y); need_color(color); need_num("float_text", 5, size, true)
  x, y, size = tonumber(x), tonumber(y), tonumber(size)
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
  if not pr then error(string.format(__T("「%s」というパーティクルはありません。使えるもの: %s"), tostring(kind), PRESET_NAMES) .. maybe_name(kind, PRESET), level or 3) end
  local cols = pr.colors
  if color_list(color) then cols = color
  elseif color ~= nil then cols = { color } end   -- "red" / "#ff8800" / {255,128,0} の1色
  -- 一度に出すのは MAX_PARTS まで (大きすぎる数で長く止まらないように)
  for _ = 1, math.min(MAX_PARTS, math.floor(tonumber(count) or pr.count)) do
    local ang = pr.up and rnd(-PI * 0.85, -PI * 0.15) or rnd(0, PI * 2)
    local sp = rnd(pr.speed[1], pr.speed[2])
    add_part({ x = x, y = y, vx = math.cos(ang) * sp, vy = math.sin(ang) * sp, age = 0,
      life = rnd(pr.life[1], pr.life[2]), size = rnd(pr.size[1], pr.size[2]), color = cols[math.random(#cols)],
      pr = pr, rot = rnd(0, 360), spin = rnd(-540, 540) })
  end
end

-- particles(x, y, 種類, 色, 数) : その場所にパーティクルを出す
function particles(x, y, kind, color, count)
  need_num("particles", 1, x); need_num("particles", 2, y); need_num("particles", 5, count, true)
  if color_list(color) then for _, c in ipairs(color) do need_color(c) end else need_color(color) end
  spawn_parts(tonumber(x) or 0, tonumber(y) or 0, kind or "explosion", color, count, 3)
end

-- emitter(物, 種類, 1秒に出す数, 色) : 物から出し続ける (たいまつの火、煙など)。:stop() で止まる
function emitter(target, kind, per_second, color)
  if type(target) ~= "table" then error(__T("emitter の1番目には物 (オブジェクト) か { x = 100, y = 200 } を渡します"), 2) end
  if not PRESET[kind or "fire"] then spawn_parts(0, 0, kind, nil, 0, 3) end
  need_num("emitter", 3, per_second, true)
  if color_list(color) then for _, c in ipairs(color) do need_color(c) end else need_color(color) end
  local e = { target = target, kind = kind or "fire", rate = tonumber(per_second) or 20, color = color, acc = 0 }
  function e:stop() self.stopped = true end
  emitters[#emitters + 1] = e
  return e
end

-- weather(種類, 量) : 画面全体に雨・雪・花びらを降らせる。weather("none") で止まる
local WEATHER = { rain = true, snow = true, petals = true, leaves = true }
function weather(kind, amount)
  if kind == nil or kind == "none" then weather_now = nil; return end
  if not WEATHER[kind] then error(string.format(__T("「%s」という天気はありません。使えるもの: %s"), tostring(kind), '"rain" "snow" "petals" "leaves" "none"') .. maybe_name(kind, WEATHER), 2) end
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

-- ===== 3D のパーティクルと浮かぶ文字 =====
-- 2D と同じ種類 (PRESET) を、1m = 60 点として 3D に出す。描くのは end_3d の直前 (その 3D の絵の中)
local parts3d, floaters3d = {}, {}
local P3 = 1 / 60
function particles_3d(x, y, z, kind, color, count)
  need_num("particles_3d", 1, x); need_num("particles_3d", 2, y); need_num("particles_3d", 3, z); need_num("particles_3d", 6, count, true)
  if color_list(color) then for _, c in ipairs(color) do need_color(c) end else need_color(color) end
  kind = kind or "explosion"
  local pr = PRESET[kind]
  if not pr then spawn_parts(0, 0, kind, nil, 0, 3) end
  local cols = pr.colors
  if color_list(color) then cols = color elseif color ~= nil then cols = { color } end
  for _ = 1, math.min(MAX_PARTS, math.floor(tonumber(count) or pr.count)) do
    -- 向きは球の上にばらまく (up の種類は上半分だけ)
    local dy = pr.up and rnd(0.15, 1) or rnd(-1, 1)
    local a, r = rnd(0, PI * 2), math.sqrt(math.max(0, 1 - dy * dy))
    local sp = rnd(pr.speed[1], pr.speed[2]) * P3
    if #parts3d >= MAX_PARTS then table.remove(parts3d, 1) end
    parts3d[#parts3d + 1] = { x = x, y = y, z = z, vx = math.cos(a) * r * sp, vy = dy * sp, vz = math.sin(a) * r * sp,
      age = 0, life = rnd(pr.life[1], pr.life[2]), size = rnd(pr.size[1], pr.size[2]) * P3, color = cols[math.random(#cols)],
      pr = pr, rot = rnd(0, 360), spin = rnd(-540, 540) }
  end
end

-- float_text_3d(文字, x, y, z, 色, 大きさ) : 3D の場所から上にふわっと浮かんで消える文字 (得点・ダメージ)
function float_text_3d(s, x, y, z, color, size)
  need_num("float_text_3d", 2, x); need_num("float_text_3d", 3, y); need_num("float_text_3d", 4, z)
  need_color(color); need_num("float_text_3d", 6, size, true)
  local f = { s = tostring(s), x = x, y = y, z = z, color = color or "white", size = tonumber(size) or 28, alpha = 1, age = 0 }
  floaters3d[#floaters3d + 1] = f
  return f
end

local function update_parts3d(dt)
  local i = 1
  while i <= #parts3d do
    local p = parts3d[i]
    p.age = p.age + dt
    if p.age >= p.life then table.remove(parts3d, i)
    else
      local pr = p.pr
      if pr.drag then local k = math.max(0, 1 - pr.drag * dt); p.vx, p.vy, p.vz = p.vx * k, p.vy * k, p.vz * k end
      p.vy = p.vy - (pr.gravity or 0) * P3 * dt   -- 2D は下向きが +、3D は上が +
      p.x, p.y, p.z = p.x + p.vx * dt, p.y + p.vy * dt, p.z + p.vz * dt
      p.rot = p.rot + p.spin * dt
      i = i + 1
    end
  end
  for j = #floaters3d, 1, -1 do
    local f = floaters3d[j]
    f.age = f.age + dt
    if f.age >= 0.9 then table.remove(floaters3d, j) end
  end
end

function __draw_parts3d()
  for _, p in ipairs(parts3d) do
    local pr = p.pr
    local t = p.age / p.life
    local s = p.size
    if pr.shrink or pr.fade then s = s * (1 - t) elseif pr.grow then s = s * (1 + pr.grow * t) end
    if t > 0.7 and not (pr.shrink or pr.fade) then s = s * (1 - t) / 0.3 end
    if pr.shape == "line" then
      local k = pr.stretch or 0.04
      line_3d(p.x, p.y, p.z, p.x - p.vx * k, p.y - p.vy * k, p.z - p.vz * k, p.color)
    elseif s > 0.001 then
      cube(p.x, p.y, p.z, s, s, s, p.color, p.rot)
    end
  end
end

local function draw_floaters3d()
  for _, f in ipairs(floaters3d) do
    local k = f.age / 0.9
    local e = 1 - (1 - k) * (1 - k)   -- はじめ速く、あとゆっくり
    local sx, sy = to_screen_3d(f.x, f.y + e * 1.0, f.z)
    if sx then
      set_alpha(k < 0.5 and 1 or (1 - k) / 0.5)
      local w = text_width(f.s, f.size)
      text(f.s, sx - w / 2, sy - f.size / 2, f.size, f.color, "black")
    end
  end
  set_alpha(1)
end

-- ===== 当たった時の演出 =====
local stop_left = 0
-- hit_stop(秒) : ほんの少しだけゲームを止めて、当たった重さを出す
-- 止めるのは長くても 2 秒まで (大きすぎる値でゲームが止まったままにならないように)
function hit_stop(seconds) stop_left = math.min(2, math.max(stop_left, tonumber(seconds) or 0.08)) end

-- hit_flash(物, 色, 秒) : 物を一瞬白く (色) 光らせる
function hit_flash(o, color, seconds)
  if type(o) ~= "table" then return end
  need_color(color)
  o.flash = 1; o.flash_color = color or "white"
  tween(o, { flash = 0 }, seconds or 0.15, "linear")
end

-- blink(物, 秒, 間隔) : 物を点滅させる (やられた後の無敵時間など)
function blink(o, seconds, interval)
  if type(o) ~= "table" then return end
  need_num("blink", 2, seconds, true); need_num("blink", 3, interval, true)
  if o.__blink_timer then o.__blink_timer:stop() end
  local h = every(interval or 0.08, function() o.__blink = not o.__blink end)
  o.__blink_timer = h
  after(seconds or 1, function() h:stop(); if o.__blink_timer == h then o.__blink = nil; o.__blink_timer = nil end end)
end

-- dissolve(物, 秒, 終わった時の関数) : 物が溶けるように消える (関数がなければ最後に消す)
function dissolve(o, seconds, done)
  if type(o) ~= "table" then return end
  need_num("dissolve", 2, seconds, true); need_opt_fn("dissolve", 3, done)
  o.dissolve = o.dissolve or 0
  tween(o, { dissolve = 1 }, seconds or 0.8, "linear", function()
    if done then done(o) else remove(o) end
  end)
end

-- impact(x, y, 強さ) : 揺れ + ヒットストップ + 火花 をまとめて (アクションの「当たった!」)
function impact(x, y, power)
  need_num("impact", 1, x); need_num("impact", 2, y); need_num("impact", 3, power, true)
  x, y, power = tonumber(x), tonumber(y), tonumber(power) or 1
  shake(6 * power, 0.2)
  hit_stop(0.05 * power)
  spawn_parts(x, y, "hit", nil, math.floor(12 * power))
  if power >= 1.5 then shockwave(x, y, 160 * power, 0.6) end
end

-- ===== リストの道具 (カードの山札など) =====
function shuffle(list)
  need_tbl("shuffle", 1, list)
  for i = #list, 2, -1 do
    local j = math.random(i)
    list[i], list[j] = list[j], list[i]
  end
  return list
end
function pick(list) need_tbl("pick", 1, list) if #list == 0 then return nil end return list[math.random(#list)] end
function remove_from(list, item)
  need_tbl("remove_from", 1, list)
  for i = #list, 1, -1 do if list[i] == item then table.remove(list, i); return true end end
  return false
end
function contains(list, item)
  need_tbl("contains", 1, list)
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
  need_num("arrange_hand", 2, cx); need_num("arrange_hand", 3, y); need_num("arrange_hand", 4, gap, true); need_num("arrange_hand", 5, angle, true)
  cx, y, gap, angle = tonumber(cx), tonumber(y), tonumber(gap), tonumber(angle)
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
  need_num("arrange_row", 2, x); need_num("arrange_row", 3, y); need_num("arrange_row", 4, gap, true)
  x, y, gap = tonumber(x), tonumber(y), tonumber(gap)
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
  need_num("arrange_grid", 2, x); need_num("arrange_grid", 3, y); need_num("arrange_grid", 4, cols, true)
  need_num("arrange_grid", 5, gx, true); need_num("arrange_grid", 6, gy, true)
  x, y, cols, gx, gy = tonumber(x), tonumber(y), tonumber(cols), tonumber(gx), tonumber(gy)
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

-- 描く順 (z の小さい順、ui は手前、ドラッグ中は一番手前。同じなら並んでいる順)。
-- 順番を決める値は先に1回だけ出しておき、全部同じ (z も ui も使っていない) 時は並べかえない (物が多い時に軽く)
local function by_order(a, b)
  local ka, kb = a.__k, b.__k
  if ka ~= kb then return ka < kb end
  return a.__i < b.__i
end
local function order_of(list)
  local arr, plain = {}, true
  for i = 1, #list do
    local o = list[i]
    arr[i] = o; o.__i = i
    local k
    if o.dragging then k = math.huge else
      k = tonumber(o.z) or 0
      if o.ui then k = k + 1e9 end
    end
    o.__k = k
    if k ~= 0 then plain = false end
  end
  if not plain then table.sort(arr, by_order) end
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
  need_num("object_at", 1, x); need_num("object_at", 2, y)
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
  local smx, smy = mouse_x(), mouse_y()
  local wmx, wmy = to_world(smx, smy)
  local mx, my = wmx, wmy   -- ふつうの物は世界の位置、ui = true の物は画面の位置で扱う
  local function mpos(o) if o and o.ui then return smx, smy end return wmx, wmy end
  -- 手前から順に、マウスを使うオブジェクトを探す
  local top = nil
  if not drag then
    -- マウスを使う物だけを並べる (全部を並べると、物が多い時に重い)
    local cand = {}
    for i = 1, #objects do
      local o = objects[i]
      if not o.__removed and o.visible ~= false and wants_mouse(o) then cand[#cand + 1] = o end
    end
    local arr = order_of(cand)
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
    mx, my = mpos(top)
    press = { o = top, x = mx, y = my }
  end
  -- 押したまま少し動かしたらドラッグ、動かさずに離したらクリック
  if press and not drag then
    local o = press.o
    mx, my = mpos(o)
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
    mx, my = mpos(o)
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

-- ===== カメラ =====
-- camera.x / camera.y : 画面の真ん中に映す場所 (nil なら動かさない)
-- camera.zoom : 大きさ (2 で2倍)  camera.rotation : 回転 (度)
camera = { x = nil, y = nil, zoom = 1, rotation = 0 }
local cam_follow, cam_smooth, cam_limit = nil, 0, nil
local in_world = false

local function cam_center()
  return camera.x or width() / 2, camera.y or height() / 2
end

-- camera_follow(obj [, なめらかさ 0〜1]) : カメラがオブジェクトを追いかける。nil で止める
function camera_follow(o, smooth)
  if o ~= nil then need_obj("camera_follow", o) end   -- nil は「追いかけるのをやめる」
  need_num("camera_follow", 2, smooth, true)
  cam_follow = o
  cam_smooth = tonumber(smooth) or 0
  if o then
    local x, y, w, h = box_of(o)
    camera.x, camera.y = x + w / 2, y + h / 2
  end
end

-- camera_limit(x, y, w, h) か camera_limit(タイルマップ) : カメラがこの範囲の外を映さないようにする。nil で解除
function camera_limit(x, y, w, h)
  if x == nil then cam_limit = nil; return end
  if type(x) == "table" then
    local m = x
    cam_limit = { m.x or 0, m.y or 0, m.width or m.w or 0, m.height or m.h or 0 }
  else
    need_num("camera_limit", 1, x); need_num("camera_limit", 2, y); need_num("camera_limit", 3, w); need_num("camera_limit", 4, h)
    cam_limit = { tonumber(x), tonumber(y), tonumber(w), tonumber(h) }
  end
end

function camera_reset()
  camera.x, camera.y, camera.zoom, camera.rotation = nil, nil, 1, 0
  cam_follow, cam_limit = nil, nil
end

local function update_camera(dt)
  if cam_follow then
    if cam_follow.__removed then cam_follow = nil
    else
      local x, y, w, h = box_of(cam_follow)
      local tx, ty = x + w / 2, y + h / 2
      local cx, cy = cam_center()
      if cam_smooth > 0 then
        local k = 1 - (cam_smooth ^ (dt * 60))   -- フレームの速さが変わっても同じ追い方になる
        camera.x, camera.y = cx + (tx - cx) * k, cy + (ty - cy) * k
      else camera.x, camera.y = tx, ty end
    end
  end
  if cam_limit and (camera.x or camera.y) then
    local z = camera.zoom or 1
    local hw, hh = width() / 2 / z, height() / 2 / z
    local lx, ly, lw, lh = cam_limit[1], cam_limit[2], cam_limit[3], cam_limit[4]
    local cx, cy = cam_center()
    if lw <= hw * 2 then cx = lx + lw / 2 else cx = math.max(lx + hw, math.min(cx, lx + lw - hw)) end
    if lh <= hh * 2 then cy = ly + lh / 2 else cy = math.max(ly + hh, math.min(cy, ly + lh - hh)) end
    camera.x, camera.y = cx, cy
  end
end

-- to_screen(x, y) : ゲームの世界の位置 → 画面の位置 / to_world(x, y) : その逆
function to_screen(x, y)
  need_num("to_screen", 1, x); need_num("to_screen", 2, y)
  local cx, cy = cam_center()
  local z, r = camera.zoom or 1, math.rad(camera.rotation or 0)
  local dx, dy = (x - cx) * z, (y - cy) * z
  local c, s = math.cos(r), math.sin(r)
  return width() / 2 + dx * c - dy * s, height() / 2 + dx * s + dy * c
end
function to_world(x, y)
  need_num("to_world", 1, x); need_num("to_world", 2, y)
  local cx, cy = cam_center()
  local z, r = camera.zoom or 1, math.rad(-(camera.rotation or 0))
  local dx, dy = (x - width() / 2) / z, (y - height() / 2) / z
  local c, s = math.cos(r), math.sin(r)
  return cx + dx * c - dy * s, cy + dx * s + dy * c
end
-- mouse_world() : マウスが指している、ゲームの世界の位置
function mouse_world() return to_world(mouse_x(), mouse_y()) end

local function cam_active()
  return camera.x ~= nil or camera.y ~= nil or (camera.zoom or 1) ~= 1 or (camera.rotation or 0) ~= 0
end
local function world_begin()
  if cam_active() then local cx, cy = cam_center(); __camera_push(cx, cy, camera.zoom or 1, camera.rotation or 0); in_world = true end
end
local function world_end()
  if in_world then __camera_pop(); in_world = false end
end

-- 光と波紋は画面の上に描くので、世界の位置を画面の位置に直してから渡す
do
  local raw_light, raw_shock = light, shockwave
  if raw_light then
    function light(x, y, r, ...)
      need_num("light", 1, x); need_num("light", 2, y); need_num("light", 3, r, true)
      if in_world then x, y = to_screen(x, y); r = (r or 120) * (camera.zoom or 1) end
      return raw_light(x, y, r, ...)
    end
  end
  if raw_shock then
    function shockwave(x, y, size, ...)
      need_num("shockwave", 1, x); need_num("shockwave", 2, y); need_num("shockwave", 3, size, true)
      if cam_active() then x, y = to_screen(x, y); if size then size = size * (camera.zoom or 1) end end
      return raw_shock(x, y, size, ...)
    end
  end
end

-- ===== コマ送りアニメ =====
-- animate(obj, コマの一覧, 1秒に何コマ, くり返すか, 終わった時の関数)
--   コマの一覧: { "images/walk1.png", "images/walk2.png" } (画像を順に) か
--              { 1, 2, 3, 4 } (1枚の画像を frame_w × frame_h で区切ったコマの番号)
local anims = {}
local function same_frames(a, b)
  if a == b then return true end
  if type(a) ~= "table" or type(b) ~= "table" or #a ~= #b then return false end
  for i = 1, #a do if a[i] ~= b[i] then return false end end
  return true
end
function animate(o, frames, fps, loop, done)
  if type(o) ~= "table" then error(__T("animate の1番目にはオブジェクトを渡します"), 2) end
  if type(frames) ~= "table" or #frames == 0 then error(__T("animate の2番目にはコマの一覧を { } で渡します (例: { 1, 2, 3 })"), 2) end
  if type(frames[1]) == "number" and not (o.frame_w and o.frame_h) then
    error(__T("コマを番号で選ぶ時は、先に frame_w と frame_h (1コマの幅と高さ) を決めてください"), 2)
  end
  need_num("animate", 3, fps, true); need_opt_fn("animate", 5, done)
  local a = anims[o]
  if a and same_frames(a.frames, frames) and a.fps == (fps or 8) then return end   -- 同じアニメなら最初からにしない
  a = { frames = frames, fps = fps or 8, loop = loop ~= false, done = done, t = 0, i = 1 }
  anims[o] = a
  local f = frames[1]
  if type(f) == "number" then o.frame = f else o.image = f end
  o.anim_playing = true
end
function stop_animate(o)
  if anims[o] then anims[o] = nil; o.anim_playing = false end
end
local function update_anims(dt)
  for o, a in pairs(anims) do
    if o.__removed then anims[o] = nil
    else
      a.t = a.t + dt
      local step = 1 / math.max(0.01, a.fps)
      while a.t >= step do
        a.t = a.t - step
        a.i = a.i + 1
        if a.i > #a.frames then
          if a.loop then a.i = 1
          else
            a.i = #a.frames; anims[o] = nil; o.anim_playing = false
            if a.done then a.done(o) end
            break
          end
        end
      end
      local f = a.frames[a.i]
      if type(f) == "number" then o.frame = f else o.image = f end
    end
  end
end

-- ===== タイルマップ =====
-- tilemap{ tile = 32, map = { "....", "####" } か file = "maps/stage1.txt",
--          tiles = { ["#"] = "images/ground.png", ["="] = "#8B5A2B" }, solid = "#=" }
local maps = {}
local function is_image_path(v) return type(v) == "string" and (v:find("%.png$") or v:find("%.jpe?g$") or v:find("%.bmp$")) end
local function split_chars(line)
  local t = {}
  for _, c in utf8.codes(line) do t[#t + 1] = utf8.char(c) end
  return t
end
local TM = {}
TM.__index = TM

function tilemap(def)
  if type(def) ~= "table" then error(__T("tilemap には { } で設定を渡します (例: tilemap{ tile = 32, map = { \"##\" } })"), 2) end
  local rows = def.map
  if def.file then
    local s = __read_text(def.file)
    if not s then error(string.format(__T("ファイル \"%s\" が見つかりません"), def.file), 2) end
    rows = {}
    for line in (s .. "\n"):gmatch("(.-)\r?\n") do rows[#rows + 1] = line end
    while #rows > 0 and rows[#rows] == "" do rows[#rows] = nil end
  end
  if type(rows) ~= "table" then error(__T("tilemap に map (文字の行の一覧) か file (テキストファイル) を渡してください"), 2) end
  local m = setmetatable({}, TM)
  m.tile = def.tile or 32
  m.x, m.y = def.x or 0, def.y or 0
  m.tiles = def.tiles or {}
  m.solid = {}
  if type(def.solid) == "string" then for _, c in ipairs(split_chars(def.solid)) do m.solid[c] = true end
  elseif type(def.solid) == "table" then for _, c in ipairs(def.solid) do m.solid[c] = true end end
  m.visible = def.visible ~= false
  m.z = def.z or -1000
  m.grid = {}
  m.cols = 0
  for r, line in ipairs(rows) do
    m.grid[r] = split_chars(line)
    m.cols = math.max(m.cols, #m.grid[r])
  end
  m.rows = #rows
  m.width, m.height = m.cols * m.tile, m.rows * m.tile
  m.physics = def.physics
  m.friction, m.bounce = def.friction, def.bounce
  maps[#maps + 1] = m
  return m
end

-- map:get(列, 行) / map:set(列, 行, 文字) : 列と行は 1 から
function TM:get(c, r) local row = self.grid[r]; return row and row[c] or nil end
function TM:set(c, r, ch)
  if r < 1 or c < 1 then return end
  self.grid[r] = self.grid[r] or {}
  for i = #self.grid[r] + 1, c - 1 do self.grid[r][i] = " " end
  self.grid[r][c] = ch
  rawset(self, "__ph_dirty", true)
  if c > self.cols then self.cols = c; self.width = c * self.tile end
  if r > self.rows then self.rows = r; self.height = r * self.tile end
end
-- map:cell(x, y) : 世界の位置 → 列と行
function TM:cell(x, y) return math.floor((x - self.x) / self.tile) + 1, math.floor((y - self.y) / self.tile) + 1 end
-- map:at(x, y) : その位置の文字
function TM:at(x, y) local c, r = self:cell(x, y); return self:get(c, r) end
function TM:is_solid(x, y) local ch = self:at(x, y); return ch ~= nil and self.solid[ch] == true end
-- map:find(文字) : その文字がある所の一覧 { x, y, col, row } (x, y はマスの左上)
function TM:find(ch)
  local list = {}
  for r = 1, self.rows do
    local row = self.grid[r]
    for c = 1, #row do
      if row[c] == ch then list[#list + 1] = { x = self.x + (c - 1) * self.tile, y = self.y + (r - 1) * self.tile, col = c, row = r } end
    end
  end
  return list
end
-- map:replace(文字, 新しい文字) : 全部置きかえて、置きかえた場所の一覧を返す
function TM:replace(ch, to)
  local list = self:find(ch)
  for _, p in ipairs(list) do self.grid[p.row][p.col] = to end
  rawset(self, "__ph_dirty", true)
  return list
end
function TM:remove()
  for _, id in ipairs(rawget(self, "__bodies") or {}) do __ph_remove(id) end
  rawset(self, "__bodies", {})
  for i = #maps, 1, -1 do if maps[i] == self then table.remove(maps, i) end end
end

local function draw_map(m)
  if not m.visible then return end
  local ts = m.tile
  -- 画面に映っているマスだけ描く
  local x0, y0 = to_world(0, 0)
  local x1, y1 = to_world(width(), height())
  local x2, y2 = to_world(width(), 0)
  local x3, y3 = to_world(0, height())
  local minx, maxx = math.min(x0, x1, x2, x3), math.max(x0, x1, x2, x3)
  local miny, maxy = math.min(y0, y1, y2, y3), math.max(y0, y1, y2, y3)
  local c0 = math.max(1, math.floor((minx - m.x) / ts) + 1)
  local c1 = math.min(m.cols, math.floor((maxx - m.x) / ts) + 1)
  local r0 = math.max(1, math.floor((miny - m.y) / ts) + 1)
  local r1 = math.min(m.rows, math.floor((maxy - m.y) / ts) + 1)
  for r = r0, r1 do
    local row = m.grid[r]
    for c = c0, math.min(c1, #row) do
      local t = m.tiles[row[c]]
      if t then
        local x, y = m.x + (c - 1) * ts, m.y + (r - 1) * ts
        if type(t) == "table" then
          if t.image then __image_box(t.image, x, y, ts, ts, 0, t.color or "white", false, t.frame or 0, t.frame_w or 0, t.frame_h or 0)
          elseif t.color then rect(x, y, ts, ts, t.color) end
        elseif is_image_path(t) then __image_box(t, x, y, ts, ts, 0, "white", false)
        else rect(x, y, ts, ts, t) end
      end
    end
  end
end

-- ===== ぶつかりながら動かす =====
-- move(obj, dx, dy) : 壁 (タイルマップの solid や、solid = true のオブジェクト) で止まりながら動かす
--   返り値: 横でぶつかったか, 縦でぶつかったか。 obj.on_ground (床の上にいるか) も分かる
local function solid_hit(o, x, y, w, h)
  local e = 0.001
  for _, m in ipairs(maps) do
    local c0, r0 = m:cell(x + e, y + e)
    local c1, r1 = m:cell(x + w - e, y + h - e)
    for r = r0, r1 do
      for c = c0, c1 do
        local ch = m:get(c, r)
        if ch and m.solid[ch] then
          return m.x + (c - 1) * m.tile, m.y + (r - 1) * m.tile, m.tile, m.tile
        end
      end
    end
  end
  for _, s in ipairs(objects) do
    if s ~= o and s.solid and not s.__removed then
      if x < s.x + (s.w or 0) - e and x + w > s.x + e and y < s.y + (s.h or 0) - e and y + h > s.y + e then
        return s.x, s.y, s.w or 0, s.h or 0
      end
    end
  end
  return nil
end
local function move_axis(o, d, horiz)
  if d == 0 then return false end
  local w, h = o.w or 0, o.h or 0
  local step = 8
  for _, m in ipairs(maps) do step = math.min(step, m.tile / 2) end
  local n = math.max(1, math.ceil(math.abs(d) / step))
  local part = d / n
  for _ = 1, n do
    if horiz then o.x = o.x + part else o.y = o.y + part end
    local bx, by, bw, bh = solid_hit(o, o.x, o.y, w, h)
    if bx then
      if horiz then o.x = (part > 0) and (bx - w) or (bx + bw)
      else o.y = (part > 0) and (by - h) or (by + bh) end
      return true
    end
  end
  return false
end
function move(o, dx, dy)
  if type(o) ~= "table" then error(__T("move の1番目にはオブジェクトを渡します"), 2) end
  need_num("move", 2, dx, true); need_num("move", 3, dy, true); dx, dy = tonumber(dx), tonumber(dy)
  local hx = move_axis(o, dx or 0, true)
  local hy = move_axis(o, dy or 0, false)
  o.on_ground = hy and (dy or 0) > 0
  if (dy or 0) <= 0 and not hy then
    -- 止まっている時も、すぐ下が床なら on_ground を true に
    o.on_ground = solid_hit(o, o.x, o.y + 1, o.w or 0, o.h or 0) ~= nil and (dy or 0) == 0
  end
  return hx, hy
end
-- is_solid_at(x, y) : その場所が壁か
function is_solid_at(x, y) return solid_hit(nil, x, y, 0.002, 0.002) ~= nil end

-- ===== セーブ =====
-- save(名前, 値) : 値を保存 (ゲームを閉じても残る)。数・文字・true/false・表 が保存できる
-- load_save(名前, 無かった時の値) : 保存した値を読む / delete_save(名前) : 消す (名前なしで全部)
local save_cache = nil
local function save_name() return (config and config.title) or (__project and __project.title) or "game" end
local function ser(v, depth)
  local t = type(v)
  if t == "number" then
    -- math.huge (「まだ記録なし」のベストタイムによく使う) は 0 にせず、読み直しても同じ値に戻す
    if v ~= v then return "(0/0)" end
    if v == math.huge then return "1e999" elseif v == -math.huge then return "-1e999" end
    return math.type(v) == "integer" and tostring(v) or string.format("%.17g", v)
  elseif t == "string" then return string.format("%q", v)
  elseif t == "boolean" then return tostring(v)
  elseif t == "table" then
    if depth > 20 then error(__T("save で保存する表が深すぎます (表の中に自分が入っていませんか?)"), 0) end
    local parts = {}
    for k, x in pairs(v) do
      local kt = type(k)
      if (kt == "string" or kt == "number") and type(x) ~= "function" and not (kt == "string" and k:sub(1, 2) == "__") then
        parts[#parts + 1] = "[" .. ser(k, depth + 1) .. "]=" .. ser(x, depth + 1)
      end
    end
    return "{" .. table.concat(parts, ",") .. "}"
  end
  return "nil"
end
local function save_load_all()
  if save_cache then return save_cache end
  save_cache = {}
  local s = __save_read(save_name())
  if s then
    local f = load("return " .. s, "=save", "t", {})
    local ok, t = pcall(f or function() end)
    if ok and type(t) == "table" then save_cache = t
    elseif s:find("%S") then
      -- 読めないセーブ (途中で切れた・手で書きかえた など)。このまま次の save で上書きすると
      -- 中の進み具合が消えるので、先に別の名前で残しておく (同じ中身があれば それを使う)
      local kept
      for i = 1, 20 do
        local name = save_name() .. (i == 1 and ".broken" or (".broken" .. i))
        local old = __save_read(name)
        if old == s then kept = name; break end
        if old == nil then
          if __save_write(name, s) then kept = name end
          break
        end
      end
      print(string.format(__T("セーブ「%s」が読めませんでした。元の中身は %s に残してあります"), save_name(),
        kept and __save_path(kept) or "-"))
    end
  end
  return save_cache
end
local function save_flush()
  if not __save_write(save_name(), ser(save_cache or {}, 0)) then
    error(__T("セーブを書きこめませんでした (ドキュメント フォルダに書きこめるか確かめてください)"), 3)
  end
end
function save(key, value)
  if type(key) ~= "string" and type(key) ~= "number" then error(__T("save の1番目には名前 (文字) を渡します (例: save(\"best\", 100))"), 2) end
  local t = save_load_all()
  if type(value) == "function" or type(value) == "userdata" then error(__T("save で保存できるのは 数・文字・true/false・表 だけです"), 2) end
  if type(value) == "table" then   -- 今の中身を写して保存
    local ok, str = pcall(ser, value, 0)
    if not ok then error(str, 2) end   -- 深すぎる表は、エンジンの中ではなく save を呼んだ行で知らせる
    value = load("return " .. str, "=save", "t", {})()
  end
  t[key] = value
  save_flush()
end
local function deep_copy(v)
  if type(v) ~= "table" then return v end
  local c = {}
  for k, x in pairs(v) do c[k] = deep_copy(x) end
  return c
end
function load_save(key, default)
  local v = save_load_all()[key]
  if v == nil then return default end
  return deep_copy(v)   -- 写しを返す (書きかえても save するまで保存の中身は変わらない)
end
function delete_save(key)
  local t = save_load_all()
  if key == nil then save_cache = {} else t[key] = nil end
  save_flush()
end
function has_save(key) return save_load_all()[key] ~= nil end

-- ===== 言語 (ゲームを外国語でも遊べるように) =====
-- ゲームのフォルダに lang/en.lua (英語) のように「元の文 → 訳」の表を置き、文を tr("はじめる") と書く。
-- 元の文の言語は project.lua の language (書かなければ "ja")。選んだ言語は自動でセーブに残る。
-- 文字のオブジェクト (type = "text") の text は、表に訳があれば tr を書かなくても訳して描く
local LANG_CODES = { "ja", "en", "es", "fr", "de", "pt", "it", "ru", "ko", "zh-Hans", "zh-Hant", "nl", "pl", "tr", "id", "vi", "th" }
local LANG_NAMES = { ja = "日本語", en = "English", es = "Español", fr = "Français", de = "Deutsch", pt = "Português",
  it = "Italiano", ru = "Русский", ko = "한국어", ["zh-Hans"] = "简体中文", ["zh-Hant"] = "繁體中文", nl = "Nederlands",
  pl = "Polski", tr = "Türkçe", id = "Bahasa Indonesia", vi = "Tiếng Việt", th = "ไทย" }
local lang_list, lang_now, lang_dict, lang_missing = nil, nil, nil, {}
local function lang_base() return (__project and type(__project.language) == "string" and __project.language) or "ja" end
local function lang_available()
  if lang_list then return lang_list end
  lang_list = { lang_base() }
  for _, c in ipairs(LANG_CODES) do
    if c ~= lang_list[1] and __file_exists("lang/" .. c .. ".lua") then lang_list[#lang_list + 1] = c end
  end
  return lang_list
end
local function lang_has(code)
  for _, c in ipairs(lang_available()) do if c == code then return true end end
  return false
end
local function lang_load(code)
  lang_now, lang_dict = code, nil
  if code ~= lang_base() then
    local ok, t = pcall(load_data, "lang/" .. code .. ".lua")
    if not ok then error(string.format(__T("言語のファイル lang/%s.lua が読めません: %s"), code, tostring(t)), 0) end
    lang_dict = t
  end
end
local function lang_init()
  if lang_now then return end
  local want = load_save("__language", nil)
  if type(want) ~= "string" or not lang_has(want) then
    local sys = system_language()
    want = lang_base()
    if lang_has(sys) then want = sys
    elseif lang_has(sys:sub(1, 2)) then want = sys:sub(1, 2)
    elseif sys ~= lang_base() and lang_has("en") then want = "en" end   -- 知らない言語の人には英語
  end
  lang_load(want)
end
function languages()
  local t = {}
  for i, c in ipairs(lang_available()) do t[i] = c end
  return t
end
function language() lang_init(); return lang_now end
function language_name(code)
  if code == nil then code = language() end
  if type(code) ~= "string" then error(__T("language_name には言語の名前 (例: \"en\") を渡します"), 2) end
  return LANG_NAMES[code] or code
end
function set_language(code)
  if type(code) ~= "string" then error(__T("set_language には言語の名前を渡します (例: set_language(\"en\"))"), 2) end
  if not lang_has(code) then
    error(string.format(__T("言語「%s」の訳がありません。ゲームのフォルダに lang/%s.lua を作ってください (今ある言語: %s)"),
      code, code, table.concat(lang_available(), ", ")), 2)
  end
  lang_load(code)
  save("__language", code)
end
function next_language()
  local list, now = lang_available(), language()
  for i, c in ipairs(list) do
    if c == now then set_language(list[i % #list + 1]); return lang_now end
  end
  set_language(list[1]); return lang_now
end
local function lang_fill(s, ...)
  local n = select("#", ...)
  if n == 0 then return s end
  local args = { ... }
  return (s:gsub("{(%d+)}", function(i)
    i = tonumber(i)
    if i >= 1 and i <= n then return tostring(args[i]) end
  end))
end
function tr(s, ...)
  if s == nil then return "" end
  if type(s) ~= "string" then s = tostring(s) end
  lang_init()
  if lang_dict and s:find("%S") then   -- 空や空白だけの文は訳さない (知らせも出さない)
    local v = lang_dict[s]
    if type(v) == "string" then return lang_fill(v, ...) end
    if not lang_missing[s] then   -- 訳の抜けは1回だけ知らせる (ゲームは元の文のまま続く)
      lang_missing[s] = true
      print(string.format(__T("lang/%s.lua に「%s」の訳がありません"), lang_now, s))
    end
  end
  return lang_fill(s, ...)
end
function __tr_obj(s)   -- 文字のオブジェクト用: 訳があれば訳す (無くても知らせない)
  if s == nil or s == "" then return s or "" end
  lang_init()
  if lang_dict then
    local v = lang_dict[s]
    if type(v) == "string" then return v end
  end
  return s
end
-- 言語を切りかえるボタン。押すと次の言語になって true を返す (そのフレームのクリックはボタンが使ったということ)
function language_button(x, y, size, color, bg)
  need_num("language_button", 1, x); need_num("language_button", 2, y); need_num("language_button", 3, size, true)
  size = size or 20
  if color ~= nil then need_color(color) end
  if bg ~= nil then need_color(bg) end
  local label = "◆ " .. language_name()
  local w, h = 0, size * 1.7
  for _, c in ipairs(lang_available()) do   -- 幅は一番長い言語の名前に合わせる (切りかえても位置が動かない)
    w = math.max(w, text_width("◆ " .. language_name(c), size) + size * 1.2)
  end
  local mx, my = mouse_x(), mouse_y()
  local over = mx >= x and mx < x + w and my >= y and my < y + h
  rect(x, y, w, h, bg or (over and "#00000099" or "#00000066"))
  rect_line(x, y, w, h, color or "white", over and 2 or 1)
  text(label, x + size * 0.6, y + (h - size) / 2, size, color or "white")
  if over and mouse_pressed() then next_language(); return true end
  return false
end

-- ===== 2D 物理 (Box2D) =====
-- オブジェクトに body = "dynamic" (落ちる・はねる) / "static" (動かない床や壁) / "kinematic" (決まった動きの床)
-- と書くだけで物理で動く。 bounce (はね 0〜1) friction (すべりにくさ) density (重さ) shape ("box" / "circle")
-- fixed_rotation (回らない) gravity_scale (重力の効き) bullet (速い弾) sensor (すり抜けて当たりだけ知る) damping (空気の抵抗)
-- タイルマップの solid のマスも、物理を使う物があれば自動で動かない壁になる
local ph_objs = {}      -- 番号 → オブジェクト (タイルマップの壁は その map)
local ph_used = false

local function ph_kind(o)
  local k = o.body
  if k == true then k = "dynamic" end
  if k ~= "dynamic" and k ~= "static" and k ~= "kinematic" then
    error(string.format(__T("body には \"dynamic\" (動く)・\"static\" (動かない)・\"kinematic\" (決まった動き) のどれかを書きます (今は %s)"), tostring(o.body)), 0)
  end
  return k
end

-- 体を持つ物に nan / inf が入ると物理エンジンが落ちるので、物の名前と項目で知らせる
local PH_KEYS = { "x", "y", "w", "h", "rotation", "scale" }
local function ph_check(o)
  for _, k in ipairs(PH_KEYS) do
    local v = tonumber(rawget(o, k))
    if v and (v ~= v or v == math.huge or v == -math.huge) then
      error(string.format(__T("「%s」の %s が 計算できない数 (%s) になっています。0 で割っていないか確かめてください"), tostring(o.name), k, v ~= v and "nan" or tostring(v)), 0)
    end
  end
end

local function ph_make(o)
  local kind = ph_kind(o)
  local w, h = (o.w or 0) * (o.scale or 1), (o.h or 0) * (o.scale or 1)
  local shape = o.shape or (o.type == "circle" and "circle" or "box")
  local id = __ph_add(kind, shape, o.x + (o.w or 0) / 2, o.y + (o.h or 0) / 2, w, h, o.rotation or 0,
    o.density or 1, o.friction or 0.6, o.bounce or 0, o.fixed_rotation and true or false,
    o.gravity_scale or 1, o.bullet and true or false, o.sensor and true or false, o.damping or 0)
  rawset(o, "__body", id); rawset(o, "__body_kind", kind)
  rawset(o, "__sx", o.x); rawset(o, "__sy", o.y); rawset(o, "__sr", o.rotation or 0)
  ph_objs[id] = o
  ph_used = true
  return id
end

local function ph_drop(o)
  local id = rawget(o, "__body")
  if id then
    __ph_remove(id)
    ph_objs[id] = nil
    rawset(o, "__body", nil)
  end
end

-- 物理の命令に渡されたオブジェクトの体 (まだ無ければ作る)
local function body_of(o, fname)
  if type(o) ~= "table" or o.x == nil then error(string.format(__T("%s の1番目にはオブジェクトを渡します"), fname), 3) end
  if not o.body then error(string.format(__T("%s は body を書いたオブジェクトに使います (例: body = \"dynamic\")"), fname), 3) end
  return rawget(o, "__body") or ph_make(o)
end

local function map_drop_bodies(m)
  for _, id in ipairs(rawget(m, "__bodies") or {}) do __ph_remove(id); ph_objs[id] = nil end
  rawset(m, "__bodies", {})
end

-- タイルマップの solid のマスを、横につながった分ずつ 1つの壁にする
local function map_build_bodies(m)
  map_drop_bodies(m)
  if m.physics == false then return end
  local list = rawget(m, "__bodies")
  local ts = m.tile
  for r = 1, m.rows do
    local row = m.grid[r] or {}
    local c = 1
    while c <= #row do
      if m.solid[row[c]] then
        local c2 = c
        while c2 + 1 <= #row and m.solid[row[c2 + 1]] do c2 = c2 + 1 end
        local n = c2 - c + 1
        local id = __ph_add("static", "box", m.x + (c - 1) * ts + n * ts / 2, m.y + (r - 1) * ts + ts / 2, n * ts, ts, 0,
          1, m.friction or 0.6, m.bounce or 0, false, 1, false, false, 0)
        ph_objs[id] = m
        list[#list + 1] = id
        c = c2 + 1
      else c = c + 1 end
    end
  end
  rawset(m, "__ph_dirty", false)
end

local function ph_scene_reset()
  ph_objs = {}
  ph_used = false
  __ph_reset()
end

local function update_physics(dt)
  if not ph_used then
    local any = false
    for _, o in ipairs(objects) do if o.body and not o.__removed then any = true; break end end
    if not any then return end
  end
  -- 体を作る・消す・スクリプトで動かした分を体に伝える
  for _, o in ipairs(objects) do
    local id = rawget(o, "__body")
    if o.__removed then
      if id then ph_drop(o) end
    elseif not o.body then
      if id then ph_drop(o) end
    else
      ph_check(o)
      local kind = ph_kind(o)
      if id and kind ~= rawget(o, "__body_kind") then ph_drop(o); id = nil end
      if not id then ph_make(o)
      elseif o.x ~= o.__sx or o.y ~= o.__sy or (o.rotation or 0) ~= o.__sr then
        if kind == "kinematic" or o.dragging then
          -- 決まった動き・ドラッグ中は 速さで動かす (上に乗った物も一緒に運ばれる・離すと投げられる)
          local d = math.max(dt, 1 / 240)
          __ph_setvel(id, (o.x - o.__sx) / d, (o.y - o.__sy) / d, ((o.rotation or 0) - o.__sr) / d)
          rawset(o, "__vmove", true)
        else
          __ph_set(id, o.x + (o.w or 0) / 2, o.y + (o.h or 0) / 2, o.rotation or 0)
        end
      elseif rawget(o, "__vmove") then
        __ph_setvel(id, 0, 0, 0)
        rawset(o, "__vmove", nil)
      end
    end
  end
  for _, m in ipairs(maps) do
    if rawget(m, "__ph_dirty") ~= false then map_build_bodies(m) end
  end
  __ph_step(dt)
  -- 体の場所をオブジェクトに戻す
  for id, o in pairs(ph_objs) do
    if getmetatable(o) ~= TM and rawget(o, "__body_kind") ~= "static" then
      local cx, cy, r = __ph_get(id)
      if cx then
        o.x, o.y, o.rotation = cx - (o.w or 0) / 2, cy - (o.h or 0) / 2, r
        rawset(o, "__sx", o.x); rawset(o, "__sy", o.y); rawset(o, "__sr", r)
        if rawget(o, "__body_kind") == "dynamic" then o.on_ground = __ph_ground(id) end
      end
    elseif getmetatable(o) ~= TM then
      rawset(o, "__sx", o.x); rawset(o, "__sy", o.y); rawset(o, "__sr", o.rotation or 0)
    end
  end
  -- ぶつかり始めを知らせる: オブジェクトのスクリプトの on_hit(相手, info) と main の on_hit(a, b, info)
  local hs = __ph_hits()
  for i = 1, #hs, 5 do
    local a, b = ph_objs[hs[i]], ph_objs[hs[i + 1]]
    if a and b and not a.__removed and not b.__removed then
      local sp, nx, ny = hs[i + 2], hs[i + 3], hs[i + 4]
      call(a, "on_hit", b, { speed = sp, nx = nx, ny = ny })
      call(b, "on_hit", a, { speed = sp, nx = -nx, ny = -ny })
      if on_hit then on_hit(a, b, { speed = sp, nx = nx, ny = ny }) end
    end
  end
end

-- physics_gravity(x, y) : 重力 (ふつうは 0, 980。0, 0 で無重力)
function physics_gravity(x, y)
  need_fin("physics_gravity", 1, x, true); need_fin("physics_gravity", 2, y, true)
  __ph_gravity(tonumber(x) or 0, tonumber(y) or 980) end
-- push(obj, x, y) : その向きに ぽんと押す (速さが x, y だけ増える。ジャンプ・ショット)
function push(o, x, y)
  need_fin("push", 2, x, true); need_fin("push", 3, y, true)
  __ph_push(body_of(o, "push"), tonumber(x) or 0, tonumber(y) or 0, 0) end
-- force(obj, x, y) : 毎フレーム呼ぶと その向きに押し続ける (ロケット・風)
function force(o, x, y)
  need_fin("force", 2, x, true); need_fin("force", 3, y, true)
  __ph_push(body_of(o, "force"), tonumber(x) or 0, tonumber(y) or 0, 1) end
-- set_velocity(obj, vx, vy) / get_velocity(obj) : 速さ (1秒に進む点)。 nil の向きは変えない
function set_velocity(o, vx, vy)
  need_fin("set_velocity", 2, vx, true); need_fin("set_velocity", 3, vy, true)
  __ph_setvel(body_of(o, "set_velocity"), vx, vy) end
function get_velocity(o) return __ph_getvel(body_of(o, "get_velocity")) end
-- set_spin(obj, 度/秒) : 回る速さ
function set_spin(o, s)
  need_fin("set_spin", 2, s, true)
  __ph_setvel(body_of(o, "set_spin"), nil, nil, tonumber(s) or 0) end
-- hinge(a, b, x, y [, モーターの速さ, 強さ]) : (x, y) の点で 2つをくぎで止める。 b が nil なら 画面にくぎ付け
function hinge(a, b, x, y, speed, power)
  need_fin("hinge", 3, x, true); need_fin("hinge", 4, y, true); need_fin("hinge", 5, speed, true); need_fin("hinge", 6, power, true)
  local ib = b and body_of(b, "hinge") or 0
  return __ph_hinge(body_of(a, "hinge"), ib, tonumber(x) or 0, tonumber(y) or 0, speed, power)
end
-- rope(a, b [, 長さ, ばね]) : 2つをひもでつなぐ。 ばね (1〜10) を入れると ばねになる
--   b に { x = , y = } を渡すと その点につなぐ
function rope(a, b, len, spring)
  need_fin("rope", 3, len, true); need_fin("rope", 4, spring, true)
  if type(b) == "table" and b.body == nil and b.x and b.y and b.w == nil then
    return __ph_rope(body_of(a, "rope"), 0, len, spring, b.x, b.y)
  end
  return __ph_rope(body_of(a, "rope"), body_of(b, "rope"), len, spring)
end
-- unjoin(つなぎ) : hinge / rope を外す
function unjoin(j) if j then need_num("unjoin", 1, j); __ph_unjoin(j) end end
-- physics_ray(x1, y1, x2, y2) : 線の先で最初に当たる物 (無ければ nil)。 当たった物, x, y
function physics_ray(x1, y1, x2, y2)
  need_fin("physics_ray", 1, x1); need_fin("physics_ray", 2, y1); need_fin("physics_ray", 3, x2); need_fin("physics_ray", 4, y2)
  local id, hx, hy, nx, ny = __ph_ray(x1, y1, x2, y2)
  if not id then return nil end
  return ph_objs[id], hx, hy, nx, ny
end
-- physics_at(x, y) : その点にある 物理の物
function physics_at(x, y)
  need_fin("physics_at", 1, x); need_fin("physics_at", 2, y)
  local id = __ph_at(x, y)
  return id and ph_objs[id] or nil
end
-- explode(x, y [, 半径, 強さ]) : まわりの物を吹き飛ばす
function explode(x, y, radius, power)
  need_fin("explode", 1, x); need_fin("explode", 2, y); need_fin("explode", 3, radius, true); need_fin("explode", 4, power, true)
  __ph_explode(x, y, radius or 150, power or 10) end

-- ===== オンライン対戦 =====
-- net_join("部屋の名前") で中継サーバーにつないで、同じ部屋の人と net_send(データ) で送り合う
-- 届くと on_net_message(from, data)、人が来ると on_net_join(id)、帰ると on_net_leave(id) が呼ばれる
-- (オブジェクトのスクリプトにも main.lua にも書ける)。サーバーは project.lua の online_server か net_join の2番目
local net = { status = "offline", id = nil, peers = {}, room = nil, error = nil }

-- JSON (サーバーとのやりとりの形)
local function jesc(s)
  return '"' .. s:gsub('[%c"\\]', function(c)
    local m = { ['"'] = '\\"', ['\\'] = '\\\\', ['\n'] = '\\n', ['\r'] = '\\r', ['\t'] = '\\t' }
    return m[c] or string.format("\\u%04x", c:byte())
  end) .. '"'
end
local function jenc(v, depth)
  depth = depth or 0
  if depth > 20 then error(__T("net_send で送る表の入れ子が深すぎます"), 0) end
  local t = type(v)
  if t == "nil" then return "null"
  elseif t == "boolean" then return v and "true" or "false"
  elseif t == "number" then
    if v ~= v or v == math.huge or v == -math.huge then return "0" end
    if math.type(v) == "integer" then return tostring(v) end
    return string.format("%.14g", v)
  elseif t == "string" then return jesc(v)
  elseif t == "table" then
    local n = #v
    local isArr = n > 0 or next(v) == nil
    if isArr then for k in pairs(v) do if type(k) ~= "number" or k < 1 or k > n or k % 1 ~= 0 then isArr = false; break end end end
    local out = {}
    if isArr then
      for i = 1, n do out[i] = jenc(v[i], depth + 1) end
      return "[" .. table.concat(out, ",") .. "]"
    end
    for k, x in pairs(v) do
      local tx = type(x)
      if (type(k) == "string" or type(k) == "number") and tx ~= "function" and tx ~= "userdata" and tx ~= "thread"
        and not (type(k) == "string" and k:sub(1, 2) == "__") then
        out[#out + 1] = jesc(tostring(k)) .. ":" .. jenc(x, depth + 1)
      end
    end
    return "{" .. table.concat(out, ",") .. "}"
  end
  return "null"
end
local function jdec(s)
  local pos = 1
  local function ws() pos = s:find("[^ \t\r\n]", pos) or #s + 1 end
  local val
  local function str()
    local out, i = {}, pos + 1
    while true do
      local c = s:sub(i, i)
      if c == "" then error("json") end
      if c == '"' then pos = i + 1; return table.concat(out) end
      if c == "\\" then
        local e = s:sub(i + 1, i + 1)
        local map = { b = "\b", f = "\f", n = "\n", r = "\r", t = "\t", ['"'] = '"', ["\\"] = "\\", ["/"] = "/" }
        if e == "u" then
          local cp = tonumber(s:sub(i + 2, i + 5), 16) or 63
          i = i + 6
          if cp >= 0xD800 and cp <= 0xDBFF and s:sub(i, i + 1) == "\\u" then
            local lo = tonumber(s:sub(i + 2, i + 5), 16) or 0xDC00
            cp = 0x10000 + (cp - 0xD800) * 0x400 + (lo - 0xDC00); i = i + 6
          end
          out[#out + 1] = utf8.char(cp)
        else out[#out + 1] = map[e] or e; i = i + 2 end
      else
        local j = s:find('["\\]', i) or #s + 1
        out[#out + 1] = s:sub(i, j - 1); i = j
      end
    end
  end
  function val()
    ws()
    local c = s:sub(pos, pos)
    if c == "{" then
      local t = {}; pos = pos + 1; ws()
      if s:sub(pos, pos) == "}" then pos = pos + 1; return t end
      while true do
        ws(); local k = str(); ws(); pos = pos + 1   -- :
        local key = tonumber(k) and math.tointeger(tonumber(k)) or k
        t[key] = val(); ws()
        local d = s:sub(pos, pos); pos = pos + 1
        if d == "}" then return t end
      end
    elseif c == "[" then
      local t = {}; pos = pos + 1; ws()
      if s:sub(pos, pos) == "]" then pos = pos + 1; return t end
      while true do
        t[#t + 1] = val(); ws()
        local d = s:sub(pos, pos); pos = pos + 1
        if d == "]" then return t end
      end
    elseif c == '"' then return str()
    elseif s:sub(pos, pos + 3) == "true" then pos = pos + 4; return true
    elseif s:sub(pos, pos + 4) == "false" then pos = pos + 5; return false
    elseif s:sub(pos, pos + 3) == "null" then pos = pos + 4; return nil
    else
      local num = s:match("^-?%d+%.?%d*[eE]?[-+]?%d*", pos)
      if not num or num == "" then error("json") end
      pos = pos + #num
      return math.tointeger(tonumber(num)) or tonumber(num)
    end
  end
  return val()
end
json_encode, json_decode = function(v) return jenc(v) end, function(s) local ok, v = pcall(jdec, s); if ok then return v end return nil end

local function net_fire(name, ...)
  for _, o in ipairs(objects) do if not o.__removed then call(o, name, ...) end end
  local f = rawget(_G, name)
  if type(f) == "function" then f(...) end
end

local function url_part(s)
  return (s:gsub("[^%w%-%._~/]", function(c) return string.format("%%%02X", c:byte()) end))
end

-- net_join(部屋の名前 [, サーバー]) : 部屋に入る (同じ名前の部屋の人とつながる)
function net_join(room, server)
  room = tostring(room or "lobby")
  server = server or (__project and __project.online_server) or (config and config.online_server) or "ws://localhost:8787"
  if type(server) ~= "string" or not (server:find("^wss?://")) then
    error(__T("サーバーは \"ws://\" か \"wss://\" で始まるアドレスで書きます (例: \"ws://localhost:8787\")"), 2)
  end
  local game = (config and config.title) or (__project and __project.title) or "game"
  net.room, net.game = room, game
  net.id, net.peers, net.error = nil, {}, nil
  net.status = "connecting"
  local sep = server:find("?", 1, true) and "&" or "?"
  if not __net_open(server .. sep .. "room=" .. url_part(game .. "/" .. room)) then
    net.status = "error"; net.error = "connect"
  end
end
-- net_leave() : 部屋を出る
function net_leave() __net_close(); net.status = "offline"; net.id = nil; net.peers = {} end
-- net_send(データ [, 相手の番号]) : 同じ部屋の人 (全員か、番号の人) に送る。数・文字・true/false・表 が送れる
function net_send(data, to)
  if net.status ~= "online" then return false end
  __net_send(jenc({ t = "send", d = data, to = to }))
  return true
end
-- net_status() : "offline" (つないでいない) / "connecting" (つないでいる途中) / "online" (部屋に入った) / "full" (満員) / "error"
function net_status() return net.status end
-- net_id() : 自分の番号 (部屋に入った順に 1, 2, 3...)
function net_id() return net.id end
-- net_players() : 部屋にいる人の番号の一覧 (自分も入る。小さい順)
function net_players()
  local list = {}
  if net.id then list[1] = net.id end
  for id in pairs(net.peers) do list[#list + 1] = id end
  table.sort(list)
  return list
end
-- net_is_host() : 部屋にいる中で 自分の番号が一番小さいか (敵を動かすなど、1人だけがやる処理に)
function net_is_host()
  if not net.id then return false end
  for id in pairs(net.peers) do if id < net.id then return false end end
  return true
end

local function update_net()
  if net.status == "offline" then return end
  local ev = __net_poll()
  for i = 1, #ev, 2 do
    local kind, text = ev[i], ev[i + 1]
    if kind == 1 then
      __net_send(jenc({ t = "join", game = net.game, room = net.room }))
    elseif kind == 2 then
      local m = json_decode(text)
      if type(m) == "table" then
        if m.t == "welcome" then
          net.id = m.id; net.status = "online"; net.peers = {}
          for _, p in ipairs(m.peers or {}) do net.peers[p] = true end
          net_fire("on_net_connect", net.id)
          for _, p in ipairs(m.peers or {}) do net_fire("on_net_join", p) end
        elseif m.t == "join" then net.peers[m.id] = true; net_fire("on_net_join", m.id)
        elseif m.t == "leave" then net.peers[m.id] = nil; net_fire("on_net_leave", m.id)
        elseif m.t == "msg" then net_fire("on_net_message", m.from, m.d)
        elseif m.t == "full" then net.status = "full"; __net_close(); net_fire("on_net_error", "full")
        end
      end
    elseif kind == 3 then
      local was = net.status
      net.status = "offline"; net.id = nil
      for id in pairs(net.peers) do net_fire("on_net_leave", id) end
      net.peers = {}
      if was == "online" then net_fire("on_net_error", "closed") end
    elseif kind == 4 then
      net.status = "error"; net.error = text
      net_fire("on_net_error", text)
    end
  end
end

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
    text(__tr_obj(o.text), x, y, (o.size or 24) * s, o.color, o.outline, o.font)
  elseif t == "image" then
    if o.image and o.image ~= "" then
      if o.frame_w and o.frame_h then
        __image_box(o.image, x, y, w, h, o.rotation or 0, o.color, o.flip, o.frame or 1, o.frame_w, o.frame_h)
      else
        __image_box(o.image, x, y, w, h, o.rotation or 0, o.color, o.flip)
      end
    end
  end
end

local engine_globals = nil   -- エンジンが用意した名前 (main.lua を読む前に覚える)
function __hopla_remember_globals()
  engine_globals = {}
  for k in pairs(_G) do engine_globals[k] = true end
end
-- config・project.lua の設定の名前。font_pixcel・Width・touchpad のように少し違う名前で書くと、
-- 何も言われずに効かないままになるので、近い名前を見つけたら print で知らせる (手書きの自分の項目は近くなければ黙る)
local SETTINGS = { "width", "height", "title", "background", "fps", "touch_pad", "antialias", "font_pixel", "font_base",
  "online_server", "start", "language", "version", "icon" }
local SETTING_SET = {}
for _, n in ipairs(SETTINGS) do SETTING_SET[n] = true end
local function edit_distance(a, b)   -- 入れかえ (widht) も 1 と数える
  local d = {}
  for i = 0, #a do d[i] = { [0] = i } end
  for j = 0, #b do d[0][j] = j end
  for i = 1, #a do
    for j = 1, #b do
      local c = a:sub(i, i) == b:sub(j, j) and 0 or 1
      d[i][j] = math.min(d[i - 1][j] + 1, d[i][j - 1] + 1, d[i - 1][j - 1] + c)
      if i > 1 and j > 1 and a:sub(i, i) == b:sub(j - 1, j - 1) and a:sub(i - 1, i - 1) == b:sub(j, j) then d[i][j] = math.min(d[i][j], d[i - 2][j - 2] + 1) end
    end
  end
  return d[#a][#b]
end
local function near_setting(name)
  if type(name) ~= "string" or SETTING_SET[name] then return nil end
  local low = name:lower()
  local flat = low:gsub("[_%-]", "")
  for _, n in ipairs(SETTINGS) do
    if low == n or flat == n:gsub("_", "") then return n end   -- Width・touchpad・FontPixel
  end
  if #low < 4 then return nil end
  for _, n in ipairs(SETTINGS) do
    if edit_distance(low, n) <= (#n >= 8 and 2 or 1) then return n end
  end
  return nil
end
local function warn_setting_names(t, where)
  if type(t) ~= "table" then return end
  for k in pairs(t) do
    local n = near_setting(k)
    if n and rawget(t, n) == nil then print(string.format(__T("注意: %s の「%s」は使われません。「%s」のことですか?"), where, k, n)) end
  end
end

function __hopla_start()
  if __project then warn_setting_names(__project, "project.lua") elseif type(config) == "table" then warn_setting_names(config, "config") end
  if engine_globals then   -- main.lua で書いた関数だけを見る
    local mine = {}
    for k, v in pairs(_G) do if not engine_globals[k] and type(v) == "function" then mine[k] = v end end
    for k in pairs(CALLBACK_SET) do if rawget(_G, k) ~= nil then mine[k] = rawget(_G, k) end end
    warn_callback_names(mine, "main.lua")
  end
  if __project and __project.start then build_scene(__project.start) end
  if start then start() end
end

-- オブジェクトの数の項目に、数でない値 (self.x = "abc" や { } など) が入っていないか確かめる。
-- 入っていると、あとで描く時にエンジンの中の行で止まって分かりにくいので、物の名前と項目で知らせる
local NUM_KEYS = { "x", "y", "w", "h", "rotation", "scale", "alpha", "z" }
local function check_obj_values(o)
  for i = 1, #NUM_KEYS do
    local k = NUM_KEYS[i]
    local v = rawget(o, k)
    if v ~= nil and type(v) ~= "number" and not (type(v) == "string" and tonumber(v)) then
      error(string.format(__T("「%s」の %s に数ではない値 (%s) が入っています。数を入れてください (例: self.%s = 100)"),
        tostring(o.name), k, type(v) == "string" and ('"' .. v .. '"') or type(v), k), 0)
    end
  end
  local c = rawget(o, "color")
  if c ~= nil and c ~= rawget(o, "__color_ok") then   -- 色は変わった時だけ確かめる
    local ok, e = pcall(__check_color, c)
    if not ok then error(string.format(__T("「%s」の color: %s"), tostring(o.name), tostring(e)), 0) end
    rawset(o, "__color_ok", c)
  end
end

-- エンジンの中の行 (hopla:…) で止まった時に、エンジンが呼ぶ。数の項目に変な値が入った物があれば、その説明を返す
-- (ふだんは update の最後に確かめるが、draw の中で入れた値や hit_stop の間に入れた値はそこを通らないため)
function __explain_bad_values()
  for i = 1, #objects do
    local ok, e = pcall(check_obj_values, objects[i])
    if not ok then return tostring(e) end
  end
  return nil
end

function __hopla_update(dt)
  if stop_left > 0 then stop_left = stop_left - dt; return end
  update_motion(dt)
  update_anims(dt)
  update_parts(dt)
  update_parts3d(dt)
  update_mouse()
  local n = #objects
  for i = 1, n do
    local o = objects[i]
    if not o.__removed then call(o, "update", dt) end
  end
  if update then update(dt) end
  update_physics(dt)
  update_net()
  for i = #objects, 1, -1 do
    if objects[i].__removed then table.remove(objects, i) end
  end
  for i = 1, #objects do check_obj_values(objects[i]) end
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
  update_camera(dt)
  if next_scene then
    local s = next_scene
    next_scene = nil
    drag = nil; press = nil; floaters = {}; overlay = nil
    parts = {}; emitters = {}; stop_left = 0; weather_now = nil
    parts3d = {}; floaters3d = {}
    maps = {}; anims = {}; camera_reset()
    ph_scene_reset()
    __fx_scene_reset()   -- darkness と background_effect は前のシーンから持ちこさない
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

-- 画面の外の物は描かない (横に長いステージなどで、見えない物の分だけ軽くなる)。
-- 四角・丸・画像で w と h がある物だけ。回っていても、影やふちがあってもはみ出さないよう広めに見る
local view_l, view_t, view_r, view_b = 0, 0, 0, 0
local function set_view()
  local z = camera.zoom or 1; if z <= 0 then z = 1 end
  local hw, hh = width() / 2 / z, height() / 2 / z
  if (camera.rotation or 0) ~= 0 then local d = math.sqrt(hw * hw + hh * hh); hw, hh = d, d end
  local cx, cy
  if cam_active() then cx, cy = cam_center() else cx, cy = width() / 2, height() / 2 end
  view_l, view_t, view_r, view_b = cx - hw, cy - hh, cx + hw, cy + hh
end
local CULL_TYPES = { rect = true, circle = true, image = true }
local function off_view(o)
  if not CULL_TYPES[o.type] then return false end
  local w, h = tonumber(o.w) or 0, tonumber(o.h) or 0
  if w <= 0 or h <= 0 then return false end
  local x, y, bw, bh = box_of(o)
  local m = (bw > bh and bw or bh) * 0.5 + 16 + (tonumber(o.border_width) or 3) * (tonumber(o.scale) or 1)
  return x + bw + m < view_l or x - m > view_r or y + bh + m < view_t or y - m > view_b
end

function __hopla_draw()
  local arr = order_of(objects)
  local ui = {}
  set_view()
  world_begin()
  local maps_sorted = {}
  for i, m in ipairs(maps) do maps_sorted[i] = m end
  table.sort(maps_sorted, function(a, b) return (a.z or 0) < (b.z or 0) end)
  local mi = 1
  for i = 1, #arr do
    local o = arr[i]
    -- タイルマップは z の順に、オブジェクトの間にはさんで描く (ふつうは一番後ろ)
    while mi <= #maps_sorted and (maps_sorted[mi].z or 0) <= (o.z or 0) and not o.ui do draw_map(maps_sorted[mi]); mi = mi + 1 end
    if o.ui and not o.__removed then ui[#ui + 1] = o
    elseif not o.__removed then
      if o.trail then draw_trail(o) end
      set_alpha(o.alpha or 1)   -- alpha (0〜1) はスクリプトの draw にも効く
      if not off_view(o) then draw_obj(o) end
      if not o.__blink then call(o, "draw") end
      __obj_fx()
      set_alpha(1)
      if (tonumber(o.light) or 0) > 0 and o.visible ~= false then
        local x, y, w, h = box_of(o)
        light(x + w / 2, y + h / 2, tonumber(o.light) or 120, o.light_flicker and 1 or 0)
      end
    end
  end
  while mi <= #maps_sorted do draw_map(maps_sorted[mi]); mi = mi + 1 end
  if draw then draw() end
  set_alpha(1)
  draw_parts()
  world_end()
  __draw_darkness(width(), height())
  -- ui = true の物は暗さの上に、カメラに関係なく画面に描く (スコア・ボタンなど)
  for _, o in ipairs(ui) do
    set_alpha(o.alpha or 1)
    draw_obj(o)
    if not o.__blink then call(o, "draw") end
    __obj_fx()
    set_alpha(1)
  end
  -- オブジェクトのスクリプトの draw_ui も、カメラに関係なく画面に描く
  for i = 1, #arr do
    local o = arr[i]
    if not o.__removed and not o.__blink then call(o, "draw_ui"); set_alpha(1) end
  end
  if draw_ui then draw_ui() end
  set_alpha(1)
  world_begin()
  for _, f in ipairs(floaters) do
    set_alpha(f.alpha)
    local w = text_width(f.s, f.size)
    text(f.s, f.x - w / 2, f.y, f.size, f.color, "black")
  end
  world_end()
  set_alpha(1)
  draw_floaters3d()
  if overlay and overlay.a > 0 then
    set_alpha(overlay.a)
    rect(0, 0, width(), height(), overlay.color)
    set_alpha(1)
  end
end

-- ここまでがエンジンの名前 (このあと読む main.lua の関数と分けるため)
__hopla_remember_globals()
