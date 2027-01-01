-- 村・草原・洞くつを歩く。人と話す、お店、宿屋、メニュー、てきとの出会い
local D = require("scripts.data")
local C = require("scripts.common")
local MAPS = require("scripts.maps")

local T = D.TILE
local rpg
local map, info, mapname
local hero
local npcs = {}
local moving = nil          -- { fx, fy, tx, ty, t }
local DIRS = { down = { 0, 1 }, up = { 0, -1 }, left = { -1, 0 }, right = { 1, 0 } }
local FACE = { down = { 1, 2 }, up = { 3, 4 }, left = { 5, 6 }, right = { 5, 6 } }
local name_t = 0
local leaving = false

-- ===== 地図 =====
local function tile_at(c, r)
  local ch = map:get(c, r)
  return ch and D.TILES[ch] or nil, ch
end

local function npc_at(c, r)
  for _, n in ipairs(npcs) do
    if n.def.cx == c and n.def.cy == r and not n.gone then return n end
  end
  return nil
end

local function passable(c, r)
  local t = tile_at(c, r)
  if not t or t.solid then return false end
  if npc_at(c, r) then return false end
  return true
end

local function place(o, c, r) o.x, o.y = (c - 1) * T, (r - 1) * T end

local function load_map(name)
  mapname = name
  info = D.MAP_INFO[name]
  local tiles = {}
  for ch, t in pairs(D.TILES) do
    tiles[ch] = { image = "images/tiles.png", frame = t.frame, frame_w = 16, frame_h = 16 }
  end
  map = tilemap{ map = MAPS[name], tile = T, tiles = tiles }
  _G.mt_map = map   -- 川岸や道のふちを描く Edges が読む
  -- 人を置く
  for _, def in ipairs(D.NPCS[name] or {}) do
    def.cx, def.cy = def.cx or def.x, def.cy or def.y
    if def.id == "guard" and rpg.flags.guard_ok then def.cx, def.cy = 23, 11 end
    if def.boss and rpg.flags.boss then goto skip end
    do
      local o
      if def.boss then
        o = spawn("Boss", 0, 0)
        o.w, o.h = 96, 96
        o.x, o.y = (def.cx - 1) * T - 24, (def.cy - 1) * T - 48
      elseif def.sign then
        o = { x = 0, y = 0, sign = true }
      else
        o = spawn("NPC", 0, 0)
        o.frame_w, o.frame_h = 16, 16
        local f = (def.sprite - 1) * 2 + 1
        animate(o, { f, f + 1 }, 2 + random() * 0.5)
        place(o, def.cx, def.cy)
      end
      npcs[#npcs + 1] = { obj = o, def = def, home = { def.cx, def.cy }, wait = 1 + random() * 3 }
    end
    ::skip::
  end
  camera_follow(hero, 0)
  camera_limit(map)
  music(info.music, 0.35)
  name_t = 2.2
end

-- ===== 話す・お店・宿屋 =====
local open_main_menu

local function do_inn()
  C.say({ tr("宿屋ミナ「ようこそ、ルカ。"), tr("ゆっくり休んでいってね。") }, function()
    rpg.hp, rpg.mp = rpg.mhp, rpg.mmp
    sound("sounds/inn.wav", 0.6)
    fade_out(0.5, "black", function() fade_in(0.6, "black") end)
    after(1.2, function()
      C.say({ tr("HPと MPが ぜんぶ 回復した!"), tr("旅の記録を つけておくね。") }, function()
        save("rpg", rpg)
        C.say(tr("記録しました。いってらっしゃい!"))
      end)
    end)
  end)
end

local function shop_menu(kind, owner)
  local list = D.SHOPS[kind]
  local items = {}
  for _, e in ipairs(list) do
    local label, price, help
    if e[1] == "item" then local it = D.ITEMS[e[2]]; label, price, help = tr(it.name), it.price, tr(it.desc) .. tr(" (もっている数 {1})", rpg.items[e[2]])
    elseif e[1] == "weapon" then local w = D.WEAPONS[e[2]]; label, price, help = tr(w.name), w.price, tr("こうげき +{1}", w.atk) .. (rpg.weapon >= e[2] and tr(" (もっている)") or "")
    else local a = D.ARMORS[e[2]]; label, price, help = tr(a.name), a.price, tr("まもり +{1}", a.def) .. (rpg.armor >= e[2] and tr(" (もっている)") or "") end
    items[#items + 1] = { label = label, right = price .. "G", help = help, entry = e, price = price }
  end
  items[#items + 1] = { label = tr("やめる"), help = "" }
  C.menu{ title = tr("おかね {1}G", rpg.gold), items = items, x = 60, y = 60, w = 460, help = true,
    choose = function(i, it)
      if not it.entry then C.close_menu(); C.say(tr("{1}「また来てね!」", tr(owner))); return end
      local e = it.entry
      if (e[1] == "weapon" and rpg.weapon >= e[2]) or (e[1] == "armor" and rpg.armor >= e[2]) then
        C.say(tr("それは もう 持っているよ。")); return
      end
      if rpg.gold < it.price then sound("sounds/buzz.wav", 0.3); C.say(tr("おかねが たりないみたい…")); return end
      rpg.gold = rpg.gold - it.price
      sound("sounds/buy.wav", 0.5)
      if e[1] == "item" then rpg.items[e[2]] = rpg.items[e[2]] + 1
      elseif e[1] == "weapon" then rpg.weapon = e[2]
      else rpg.armor = e[2] end
      C.close_menu()
      C.say(tr("{1} を 手に入れた!", it.label), function() shop_menu(kind, owner) end)
    end,
    cancel = function() C.close_menu() end }
end

local function talk_to(n)
  local def = n.def
  if def.inn then do_inn(); return end
  if def.shop then
    C.say(tr("{1}「いらっしゃい! 何にする?」", tr(def.name)), function() shop_menu(def.shop, def.name) end)
    return
  end
  if def.boss then
    C.say({ tr("大きな木が ぎしぎしと 体をゆらした…"), tr("ねじれ大樹「…ミズ… モット… ミズヲ…!」") }, function()
      _G.battle = { enemies = { "boss" }, boss = true }
      sound("sounds/encounter.wav", 0.6)
      flash("white", 0.3)
      leaving = true
      after(0.4, function() change_scene("battle") end)
    end)
    return
  end
  local pages = def.talk(rpg.flags)
  for i, pg in ipairs(pages) do pages[i] = tr(pg) end   -- 話す言葉は lang/ の訳で
  C.say(pages, function()
    if def.id == "guard" and rpg.flags.guard_ok and (def.cx ~= 23) then
      def.cx, def.cy = 23, 11
      tween(n.obj, { x = 22 * T, y = 10 * T }, 0.5)
    end
  end)
end

local function interact()
  local d = DIRS[hero.dir]
  local c, r = hero.cx + d[1], hero.cy + d[2]
  local n = npc_at(c, r)
  if not n then
    local t = tile_at(c, r)
    if t and t.counter then n = npc_at(c + d[1], r + d[2]) end   -- 台の向こうの お店の人
  end
  if n then talk_to(n) end
end

-- ===== メニュー =====
local function status_pages()
  local w, a = D.WEAPONS[rpg.weapon], D.ARMORS[rpg.armor]
  return {
    tr("ルカ  レベル {1}   つぎのレベルまで {2}", rpg.lv, D.exp_for(rpg.lv + 1) - rpg.exp),
    tr("HP {1}/{2}   MP {3}/{4}   おかね {5}G", rpg.hp, rpg.mhp, rpg.mp, rpg.mmp, rpg.gold),
    tr("こうげき {1} ({2})   まもり {3} ({4})", rpg.str + w.atk, tr(w.name), rpg.vit + a.def, tr(a.name)),
  }
end

local function item_menu()
  local items = {}
  for _, k in ipairs(D.ITEM_ORDER) do
    if rpg.items[k] > 0 then items[#items + 1] = { label = tr(D.ITEMS[k].name), right = "×" .. rpg.items[k], help = tr(D.ITEMS[k].desc), key = k } end
  end
  if #items == 0 then C.say(tr("どうぐを 持っていない。")); return end
  C.menu{ items = items, x = 320, y = 60, w = 360, help = true, choose = function(i, it)
    local def = D.ITEMS[it.key]
    rpg.items[it.key] = rpg.items[it.key] - 1
    local before_hp, before_mp = rpg.hp, rpg.mp
    if def.heal then rpg.hp = math.min(rpg.mhp, rpg.hp + def.heal) end
    if def.mp then rpg.mp = math.min(rpg.mmp, rpg.mp + def.mp) end
    sound("sounds/heal.wav", 0.5)
    C.close_menu()
    local s = def.heal and tr("HPが {1} 回復した!", rpg.hp - before_hp) or tr("MPが {1} 回復した!", rpg.mp - before_mp)
    C.say(tr("{1} を つかった。 ", tr(def.name)) .. s)
  end }
end

local function skill_menu()
  local items = {}
  for _, s in ipairs(D.SKILLS) do
    if rpg.lv >= s.lv and s.kind == "heal" then
      items[#items + 1] = { label = tr(s.name), right = "MP" .. s.mp, help = tr(s.desc), skill = s, enabled = rpg.mp >= s.mp }
    end
  end
  if #items == 0 then C.say(tr("いま つかえる わざは ない。")); return end
  C.menu{ items = items, x = 320, y = 60, w = 360, help = true, choose = function(i, it)
    local s = it.skill
    rpg.mp = rpg.mp - s.mp
    local before = rpg.hp
    rpg.hp = math.min(rpg.mhp, rpg.hp + s.power + rpg.lv * 4)
    sound("sounds/heal.wav", 0.5)
    C.close_menu()
    C.say(tr("{1}! HPが {2} 回復した!", tr(s.name), rpg.hp - before))
  end }
end

open_main_menu = function()
  C.menu{ items = { tr("どうぐ"), tr("わざ"), tr("つよさ"), tr("きろく"), tr("とじる") }, x = 60, y = 60, w = 240,
    choose = function(i)
      if i == 1 then item_menu()
      elseif i == 2 then skill_menu()
      elseif i == 3 then C.say(status_pages())
      elseif i == 4 then save("rpg", rpg); sound("sounds/inn.wav", 0.4); C.say(tr("旅の記録を つけました。"))
      else C.close_all() end
    end }
end

-- ===== 歩く =====
local function step_done()
  local t, ch = tile_at(hero.cx, hero.cy)
  -- 出入り口
  for _, w in ipairs(D.WARPS[mapname] or {}) do
    if ch == w.at then
      rpg.map, rpg.x, rpg.y, rpg.dir = w.to, w.x, w.y, w.dir
      leaving = true
      sound("sounds/step.wav", 0.4)
      fade_out(0.25, "black", function() change_scene("world") end)
      return
    end
  end
  -- てきが出る
  if t and t.encounter and info.rate > 0 then
    rpg.steps = rpg.steps + 1
    if rpg.steps > 4 and random(1, info.rate) == 1 then
      rpg.steps = 0
      local n = random(1, (mapname == "cave") and 3 or 2)
      if rpg.lv <= 1 then n = 1 end
      local list = {}
      for i = 1, n do list[i] = pick(info.enemies) end
      _G.battle = { enemies = list }
      leaving = true
      sound("sounds/encounter.wav", 0.6)
      flash("white", 0.25)
      shake(6, 0.3)
      after(0.45, function() change_scene("battle") end)
    end
  end
end

function start()
  C.msg, C.menus = nil, {}
  if not _G.rpg then _G.rpg = D.new_game() end
  rpg = _G.rpg
  hero = find("Hero")
  hero.frame_w, hero.frame_h = 16, 16
  hero.cx, hero.cy, hero.dir = rpg.x, rpg.y, rpg.dir
  place(hero, hero.cx, hero.cy)
  load_map(rpg.map)
  fade_in(0.3, "black")
  if _G.after_battle then
    local s = _G.after_battle
    _G.after_battle = nil
    C.say(s)
  end
  if not rpg.flags.intro then
    rpg.flags.intro = true
    C.say({ tr("ここは 水の村 ミナモ。"), tr("村を守ってきた泉が、なぜか かれはじめていた…"), tr("ルカは 長老に呼ばれて 広場へやってきた。"), tr("(矢印で歩く / スペースで話す / X か 右上のボタンで メニュー)") })
  end
end

local function face(dir)
  hero.dir = dir
  local f = FACE[dir]
  hero.flip = dir == "left"
  return f
end

function update(dt)
  name_t = math.max(0, name_t - dt)
  if leaving then return end
  if C.update(dt) then animate(hero, { FACE[hero.dir][1] }, 1); return end

  -- 人がうろうろ歩く
  for _, n in ipairs(npcs) do
    if n.def.walk and not n.moving then
      n.wait = n.wait - dt
      if n.wait <= 0 then
        n.wait = 1.5 + random() * 3
        local d = pick({ { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } })
        local c, r = n.def.cx + d[1], n.def.cy + d[2]
        if math.abs(c - n.home[1]) <= 2 and math.abs(r - n.home[2]) <= 2 and passable(c, r) and not (c == hero.cx and r == hero.cy)
           and not (moving and c == moving.tx and r == moving.ty) then
          n.def.cx, n.def.cy = c, r
          n.moving = true
          n.obj.flip = d[1] > 0
          tween(n.obj, { x = (c - 1) * T, y = (r - 1) * T }, 0.4, "linear", function() n.moving = false end)
        end
      end
    end
  end

  if moving then
    moving.t = moving.t + dt * 5
    local k = math.min(1, moving.t)
    hero.x = ((moving.fx - 1) + (moving.tx - moving.fx) * k) * T
    hero.y = ((moving.fy - 1) + (moving.ty - moving.fy) * k) * T
    if k >= 1 then
      hero.cx, hero.cy = moving.tx, moving.ty
      rpg.x, rpg.y, rpg.dir = hero.cx, hero.cy, hero.dir
      moving = nil
      step_done()
      if leaving then return end
    else return end
  end

  local mx, my = mouse_x(), mouse_y()
  local on_btn = mx >= width() - 180 and mx < width() - 20 and my >= 20 and my < 72
  if key_pressed("x") or key_pressed("escape") or (mouse_pressed("left") and on_btn) then open_main_menu(); return end
  if key_pressed("space") or key_pressed("enter") or key_pressed("z") then interact(); return end

  local want
  if key("up") then want = "up" elseif key("down") then want = "down"
  elseif key("left") then want = "left" elseif key("right") then want = "right" end
  if want then
    local f = face(want)
    local d = DIRS[want]
    local c, r = hero.cx + d[1], hero.cy + d[2]
    if passable(c, r) then
      moving = { fx = hero.cx, fy = hero.cy, tx = c, ty = r, t = 0 }
      animate(hero, f, 7)
    else
      animate(hero, { f[1] }, 1)
    end
  else
    animate(hero, { FACE[hero.dir][1] }, 1)
  end
end

-- 画面に固定の表示は Window オブジェクト (ui) から呼ばれる
function draw_hud()
  if name_t > 0 then
    set_alpha(math.min(1, name_t))
    C.window(width() / 2 - 180, 30, 360, 70)
    local s = tr(info.name)
    text(s, width() / 2 - text_width(s, 32) / 2, 46, 32, "white")
    set_alpha(1)
  end
  if not C.busy() then
    -- メニューのボタン (タッチ・マウスでも開ける)
    C.window(width() - 180, 20, 160, 52)
    text(tr("メニュー"), width() - 100 - text_width(tr("メニュー"), 24) / 2, 33, 24, "white")
    local s = string.format("Lv %d  HP %d/%d  MP %d/%d  %dG", rpg.lv, rpg.hp, rpg.mhp, rpg.mp, rpg.mmp, rpg.gold)
    set_alpha(0.75); rect(width() - text_width(s, 24) - 40, height() - 52, text_width(s, 24) + 28, 40, "#101436"); set_alpha(1)
    text(s, width() - text_width(s, 24) - 26, height() - 46, 24, "white")
  end
  C.draw()
end
