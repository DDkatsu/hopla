-- たたかい: ルカ1人 と てき1〜3体 の かわりばんこ
local D = require("scripts.data")
local C = require("scripts.common")

local rpg, foes, is_boss
local turn = 0
local ended = false
local guard = false
local shake_foe = {}      -- てきごとの ゆれ
local boss_turn = 0

local function rnd(a, b) return a + random() * (b - a) end
local function atk() return rpg.str + D.WEAPONS[rpg.weapon].atk end
local function def() return rpg.vit + D.ARMORS[rpg.armor].def end
local function phys(a, d) return math.max(1, math.floor((a - d * 0.5) * rnd(0.85, 1.15))) end
local function alive() local l = {}; for _, f in ipairs(foes) do if f.hp > 0 then l[#l + 1] = f end end; return l end

local function layout()
  local n = #foes
  for i, f in ipairs(foes) do
    local size = (f.size or 3) * 64
    f.w, f.h = size, size
    f.x = width() / 2 + (i - (n + 1) / 2) * 260 - size / 2
    f.y = 380 - size
  end
end

local command_menu

-- ===== 勝ち・負け =====
local function level_up_msgs()
  local pages = {}
  while rpg.exp >= D.exp_for(rpg.lv + 1) do
    rpg.lv = rpg.lv + 1
    local hp, mp = random(7, 10), random(2, 4)
    rpg.mhp, rpg.mmp = rpg.mhp + hp, rpg.mmp + mp
    rpg.str, rpg.vit, rpg.agi = rpg.str + 3, rpg.vit + 2, rpg.agi + 2
    rpg.hp, rpg.mp = math.min(rpg.mhp, rpg.hp + hp), math.min(rpg.mmp, rpg.mp + mp)
    pages[#pages + 1] = tr("ルカは レベル {1} に あがった!", rpg.lv)
    for _, s in ipairs(D.SKILLS) do
      if s.lv == rpg.lv then pages[#pages + 1] = tr("わざ『{1}』を おぼえた!", tr(s.name)) end
    end
  end
  return pages
end

local function win()
  ended = true
  stop_music()
  sound("sounds/win.wav", 0.6)
  local exp, gold = 0, 0
  for _, f in ipairs(foes) do exp, gold = exp + f.exp, gold + f.gold end
  rpg.exp, rpg.gold = rpg.exp + exp, rpg.gold + gold
  if is_boss then
    rpg.flags.boss = true
    save("rpg", rpg)
    C.say({ tr("ねじれ大樹は くずれるように たおれた…"), tr("洞くつの奥から、水の流れる音が きこえてくる。") }, function()
      fade_out(1.2, "white", function() change_scene("ending") end)
    end)
    return
  end
  local pages = { tr("てきを やっつけた!"), tr("{1} の経験値と {2}G を手に入れた!", exp, gold) }
  local up = level_up_msgs()
  if #up > 0 then after(0.1, function() sound("sounds/levelup.wav", 0.6) end) end
  for _, p in ipairs(up) do pages[#pages + 1] = p end
  -- ときどき やくそうを 落とす
  if random(1, 5) == 1 then rpg.items.herb = rpg.items.herb + 1; pages[#pages + 1] = tr("てきは やくそうを 落としていった!") end
  C.say(pages, function()
    fade_out(0.3, "black", function() change_scene("world") end)
  end)
end

local function lose()
  ended = true
  stop_music()
  sound("sounds/lose.wav", 0.6)
  C.say({ tr("ルカは たおれてしまった…"), "……", tr("気がつくと 村の宿屋で 寝かされていた。") }, function()
    rpg.gold = math.floor(rpg.gold / 2)
    rpg.hp, rpg.mp = rpg.mhp, rpg.mmp
    rpg.map, rpg.x, rpg.y, rpg.dir = "village", 25, 8, "down"
    _G.after_battle = tr("宿屋ミナ「ルカ! 気がついたのね。むりしないで…」(おかねが半分に なった)")
    fade_out(0.6, "black", function() change_scene("world") end)
  end)
end

-- ===== てきの番 =====
local function foe_act(f, pages, effects)
  if is_boss then
    boss_turn = boss_turn + 1
    local r = random(1, 10)
    if boss_turn % 4 == 0 then
      local d = math.floor(phys(f.atk, def()) * 1.5)
      pages[#pages + 1] = { tr("ねじれ大樹の 大地のうねり!"), function() shake(14, 0.5); sound("sounds/quake.wav", 0.7) end }
      pages[#pages + 1] = { tr("ルカは {1} のダメージを うけた!", d), function() rpg.hp = math.max(0, rpg.hp - d); flash("#FF3040", 0.2) end }
      return
    elseif r <= 3 then
      local d = phys(f.atk * 0.8, def())
      pages[#pages + 1] = { tr("ねじれ大樹は 水を しぼりとった!"), function() sound("sounds/drain.wav", 0.6) end }
      pages[#pages + 1] = { tr("ルカは {1} のダメージ! 大樹の傷が いえていく…", d), function()
        rpg.hp = math.max(0, rpg.hp - d); f.hp = math.min(f.mhp, f.hp + d); flash("#40A0FF", 0.2) end }
      return
    end
    local d = phys(f.atk, def())
    if guard then d = math.floor(d / 2) end
    pages[#pages + 1] = { tr("ねじれ大樹の ねっこ打ち!"), function() sound("sounds/hit.wav", 0.5) end }
    pages[#pages + 1] = { tr("ルカは {1} のダメージを うけた!", d), function() rpg.hp = math.max(0, rpg.hp - d); shake(8, 0.25); flash("#FF3040", 0.15) end }
    return
  end
  if f.curse and random(1, 3) == 1 then
    local d = math.floor(phys(f.atk, def()) * 1.3)
    if guard then d = math.floor(d / 2) end
    pages[#pages + 1] = { tr("{1}は やみのつぶてを はなった!", f.name), function() sound("sounds/drain.wav", 0.5) end }
    pages[#pages + 1] = { tr("ルカは {1} のダメージを うけた!", d), function() rpg.hp = math.max(0, rpg.hp - d); shake(8, 0.25); flash("#8040FF", 0.15) end }
    return
  end
  local miss = random(1, 100) <= math.max(3, rpg.agi - f.agi)
  local d = phys(f.atk, def())
  if guard then d = math.floor(d / 2) end
  pages[#pages + 1] = { tr("{1}の こうげき!", f.name), function() sound("sounds/hit.wav", 0.4); f.lunge = 0.25 end }
  if miss then pages[#pages + 1] = { tr("ルカは ひらりと かわした!") }
  else pages[#pages + 1] = { tr("ルカは {1} のダメージを うけた!", d), function() rpg.hp = math.max(0, rpg.hp - d); shake(6, 0.2); flash("#FF3040", 0.12) end } end
end

-- 「ページ (文字と、表示した時に起きること)」を順に見せる
local function play(pages, done)
  local i = 0
  local function nextp()
    i = i + 1
    local p = pages[i]
    if not p then if done then done() end; return end
    if p[2] then p[2]() end
    C.say(p[1], function()
      if rpg.hp <= 0 then lose(); return end
      if #alive() == 0 then win(); return end
      nextp()
    end)
  end
  nextp()
end

local function enemy_phase()
  local pages = {}
  for _, f in ipairs(alive()) do
    foe_act(f, pages)
    if is_boss and f.hp < f.mhp * 0.35 then foe_act(f, pages) end   -- 弱ると2回うごく
  end
  play(pages, function() guard = false; command_menu() end)
end

-- ===== ルカの番 =====
local function hit_foe(f, d, color)
  f.hp = math.max(0, f.hp - d)
  shake_foe[f] = 0.3
  hit_flash(f, color or "white", 0.15)
  float_text(tostring(d), f.x + f.w / 2, f.y - 24, "#FFE066", 44)   -- 数字は敵の絵の上に (顔に重ならないように)
  if f.hp <= 0 then
    -- 倒れた敵は白く光って、光の粒になって消える (前の灰色の煙は灰色の円のかたまりに見えた)
    particles(f.x + f.w / 2, f.y + f.h / 2, "hit")
    particles(f.x + f.w / 2, f.y + f.h / 2, "magic", { "#FFFFFF", "#FFF3B0", "#BFEFFF" }, 20)
    dissolve(f, 0.5)
  end
end

local function hero_attack(f)
  C.close_all()
  local pages = {}
  local d = phys(atk(), f.def)
  local crit = random(1, 16) == 1
  if crit then d = math.floor(d * 1.8) end
  pages[#pages + 1] = { tr("ルカの こうげき!"), function() sound("sounds/slash.wav", 0.5) end }
  pages[#pages + 1] = { (crit and tr("クリティカル! ") or "") .. tr("{1}に {2} のダメージ!", f.name, d), function() hit_foe(f, d); if crit then shake(8, 0.2) end end }
  if f.hp - d <= 0 then pages[#pages + 1] = { tr("{1}を たおした!", f.name) } end
  play(pages, enemy_phase)
end

local function cast(s, target)
  C.close_all()
  rpg.mp = rpg.mp - s.mp
  local pages = { { tr("ルカは {1} を となえた!", tr(s.name)), function() sound(s.kind == "heal" and "sounds/heal.wav" or "sounds/fire.wav", 0.5) end } }
  if s.kind == "heal" then
    local before = rpg.hp
    local amt = s.power + rpg.lv * 4
    pages[#pages + 1] = { tr("HPが {1} 回復した!", math.min(rpg.mhp - before, amt)), function()
      rpg.hp = math.min(rpg.mhp, rpg.hp + amt); particles(width() / 2, 600, "magic", "#80FFC0") end }
  else
    local list = s.kind == "fireall" and alive() or { target }
    for _, f in ipairs(list) do
      local d = math.max(1, math.floor((s.power + rpg.lv * 2 - f.def * 0.2) * rnd(0.9, 1.1)))
      pages[#pages + 1] = { tr("{1}に {2} のダメージ!", f.name, d), function()
        particles(f.x + f.w / 2, f.y + f.h / 2, "fire"); hit_foe(f, d, "#FF8040") end }
      if f.hp - d <= 0 then pages[#pages + 1] = { tr("{1}を たおした!", f.name) } end
    end
  end
  play(pages, enemy_phase)
end

local function use_item(key)
  C.close_all()
  local it = D.ITEMS[key]
  rpg.items[key] = rpg.items[key] - 1
  local pages = { { tr("ルカは {1} を つかった!", tr(it.name)), function() sound("sounds/heal.wav", 0.5) end } }
  if it.heal then
    local amt = math.min(rpg.mhp - rpg.hp, it.heal)
    pages[#pages + 1] = { tr("HPが {1} 回復した!", amt), function() rpg.hp = rpg.hp + amt end }
  else
    local amt = math.min(rpg.mmp - rpg.mp, it.mp)
    pages[#pages + 1] = { tr("MPが {1} 回復した!", amt), function() rpg.mp = rpg.mp + amt end }
  end
  play(pages, enemy_phase)
end

-- 相手を選ぶ (左右で選んで決定)
local target_pick = nil
local function choose_target(done)
  local list = alive()
  if #list == 1 then done(list[1]); return end
  target_pick = { list = list, i = 1, done = done }
end

command_menu = function()
  if ended then return end
  turn = turn + 1
  C.close_all()
  C.menu{ items = { tr("たたかう"), tr("わざ"), tr("どうぐ"), tr("まもる"), tr("にげる") }, x = 40, y = 470, w = 260, cancel = false,
    choose = function(i)
      if i == 1 then choose_target(hero_attack)
      elseif i == 2 then
        local items = {}
        for _, s in ipairs(D.SKILLS) do
          if rpg.lv >= s.lv then items[#items + 1] = { label = tr(s.name), right = "MP" .. s.mp, help = tr(s.desc), skill = s, enabled = rpg.mp >= s.mp } end
        end
        C.menu{ items = items, x = 310, y = 330, w = 380, help = true, choose = function(_, it)
          if it.skill.kind == "fire" then choose_target(function(f) cast(it.skill, f) end) else cast(it.skill) end
        end }
      elseif i == 3 then
        local items = {}
        for _, k in ipairs(D.ITEM_ORDER) do
          if rpg.items[k] > 0 then items[#items + 1] = { label = tr(D.ITEMS[k].name), right = "×" .. rpg.items[k], help = tr(D.ITEMS[k].desc), key = k } end
        end
        if #items == 0 then C.say(tr("どうぐを 持っていない。")); return end
        C.menu{ items = items, x = 310, y = 330, w = 380, help = true, choose = function(_, it) use_item(it.key) end }
      elseif i == 4 then
        C.close_all(); guard = true
        play({ { tr("ルカは みを まもっている。") } }, enemy_phase)
      else
        C.close_all()
        if is_boss then play({ { tr("にげられない!") } }, enemy_phase); return end
        if random(1, 100) <= 65 then
          ended = true
          sound("sounds/run.wav", 0.5)
          C.say(tr("ルカは うまく にげきった!"), function() fade_out(0.3, "black", function() change_scene("world") end) end)
        else
          play({ { tr("しかし まわりこまれてしまった!") } }, enemy_phase)
        end
      end
    end }
end

-- ===== Hopla から呼ばれる =====
function start()
  C.msg, C.menus = nil, {}
  rpg = _G.rpg
  local b = _G.battle or { enemies = { "acorn" } }
  is_boss = b.boss
  foes = {}
  local count = {}
  for _, id in ipairs(b.enemies) do count[id] = (count[id] or 0) + 1 end
  local seen = {}
  for _, id in ipairs(b.enemies) do
    local e = D.ENEMIES[id]
    local f = spawn("Foe", 0, 0)
    for k, v in pairs(e) do f[k] = v end
    f.image = e.img
    f.mhp = e.hp
    f.name = tr(e.name)   -- 画面に出す名前は、今の言語の名前
    if count[id] > 1 then seen[id] = (seen[id] or 0) + 1; f.name = f.name .. string.char(64 + seen[id]) end
    foes[#foes + 1] = f
  end
  layout()
  music(is_boss and "sounds/boss.ogg" or "sounds/battle.ogg", 0.35)
  fade_in(0.3, "white")
  local names = {}
  for _, f in ipairs(foes) do names[#names + 1] = f.name end
  C.say(tr("{1} が あらわれた!", table.concat(names, tr("と "))), command_menu)
end

function update(dt)
  for _, f in ipairs(foes) do
    if f.lunge and f.lunge > 0 then f.lunge = f.lunge - dt end
    if shake_foe[f] then shake_foe[f] = shake_foe[f] - dt; if shake_foe[f] <= 0 then shake_foe[f] = nil end end
    -- ふわふわ
    local i = 0
    for k, g in ipairs(foes) do if g == f then i = k end end
    local base = 380 - f.h
    f.y = base + math.sin(time() * 2 + i) * 6 + ((f.lunge or 0) > 0 and 20 or 0)
    local n = #foes
    f.x = width() / 2 + (i - (n + 1) / 2) * 260 - f.w / 2 + (shake_foe[f] and math.sin(time() * 60) * 8 or 0)
  end
  if target_pick then
    local t = target_pick
    if key_pressed("right") then t.i = t.i % #t.list + 1; sound("sounds/cursor.wav", 0.2) end
    if key_pressed("left") then t.i = (t.i - 2) % #t.list + 1; sound("sounds/cursor.wav", 0.2) end
    -- マウス・タッチ: てきを押すと その てきを ねらう
    local tapped = false
    if mouse_pressed("left") then
      for k, f in ipairs(t.list) do
        if mouse_x() >= f.x and mouse_x() < f.x + f.w and mouse_y() >= f.y and mouse_y() < f.y + f.h then t.i = k; tapped = true end
      end
    end
    if key_pressed("enter") or key_pressed("space") or key_pressed("z") or tapped then
      target_pick = nil; sound("sounds/ok.wav", 0.3); t.done(t.list[t.i])
    elseif key_pressed("escape") or key_pressed("x") then target_pick = nil; sound("sounds/cursor.wav", 0.2) end
    return
  end
  C.update(dt)
end

-- 背景 (世界の後ろ)
local function grad(y0, y1, c1, c2, n)
  local h = (y1 - y0) / n
  for i = 0, n - 1 do
    local k = i / (n - 1)
    rect(0, y0 + i * h, width(), h + 1, { math.floor(c1[1] + (c2[1] - c1[1]) * k), math.floor(c1[2] + (c2[2] - c1[2]) * k), math.floor(c1[3] + (c2[3] - c1[3]) * k) })
  end
end

-- なだらかな山並み (x ごとに sin を足した高さ)
local function hills(base, amp, seed, col)
  local pts = { 0, 400 }
  for x = 0, width(), 32 do
    local y = base - amp * (0.55 + 0.3 * math.sin(x * 0.006 + seed) + 0.15 * math.sin(x * 0.017 + seed * 2))
    pts[#pts + 1] = x; pts[#pts + 1] = y
  end
  pts[#pts + 1] = width(); pts[#pts + 1] = 400
  polygon(pts, col)
end

local function cloud(x, y, s)
  set_alpha(0.9)
  circle(x, y, 26 * s, "white"); circle(x + 30 * s, y - 12 * s, 32 * s, "white"); circle(x + 64 * s, y, 24 * s, "white")
  rect(x, y, 64 * s, 24 * s, "white")
  set_alpha(1)
end

local function field_bg()
  grad(0, 400, { 74, 150, 228 }, { 206, 236, 255 }, 20)
  local t = time()
  cloud((120 + t * 8) % (width() + 300) - 150, 90, 1.1)
  cloud((620 + t * 5) % (width() + 300) - 150, 60, 0.8)
  cloud((960 + t * 10) % (width() + 300) - 150, 140, 0.7)
  hills(330, 150, 1.3, "#9CC3E0")      -- 遠い山 (空にとける色)
  hills(372, 90, 4.1, "#6FA88A")       -- 近い丘
  -- 森の並び
  for i = 0, 26 do
    local x = i * 50 - 10 + (i * 37 % 3) * 6
    local r = 22 + (i * 53 % 4) * 4
    circle(x, 392 - r * 0.6, r, "#3F8A52")
    circle(x - 6, 392 - r * 0.9, r * 0.5, "#4E9C5E")
  end
  -- 地面: 奥ほど細い横じまで、遠近を出す
  grad(392, height(), { 98, 172, 80 }, { 76, 146, 64 }, 8)
  rect(0, 392, width(), 4, "#8ACF6E")
  for i, y in ipairs({ 420, 452, 500, 566, 650 }) do
    set_alpha(0.18); rect(0, y, width(), 3 + i, "#3E7A3A")
  end
  set_alpha(1)
  -- 戦う場所: 少し明るい土の楕円
  set_alpha(0.3); ellipse(width() / 2, 418, 440, 26, "#C9B57A"); set_alpha(1)
  -- 草の株
  for i = 0, 30 do
    local x = (i * 131) % width()
    local y = 420 + (i * 71 % 280)
    local s = 0.6 + (y - 420) / 280
    triangle(x - 6 * s, y, x - 2 * s, y - 14 * s, x + 1 * s, y, "#3E8A3E")
    triangle(x, y, x + 3 * s, y - 18 * s, x + 6 * s, y, "#4E9C48")
    triangle(x + 4 * s, y, x + 9 * s, y - 12 * s, x + 10 * s, y, "#3E8A3E")
  end
end

local function cave_bg()
  grad(0, 400, { 16, 12, 26 }, { 46, 36, 64 }, 20)
  -- 奥の岩かべ
  hills(340, 180, 2.2, "#2A2238")
  hills(380, 90, 5.7, "#352B48")
  -- つらら
  for i = 0, 18 do
    local x = i * 72 + (i * 29 % 5) * 8
    local h = 40 + (i * 47 % 5) * 22
    triangle(x - 16, 0, x + 16, 0, x, h, "#251D33")
    triangle(x - 6, 0, x + 4, 0, x - 1, h * 0.8, "#3A3050")
  end
  -- 光る水晶
  for _, c in ipairs({ { 150, 360 }, { 1040, 350 }, { 1180, 372 } }) do
    for k = 1, 16 do set_alpha(0.022); circle(c[1], c[2] - 30, 10 + k * 4, "#7FE0FF") end
    set_alpha(1)
    local x, y = c[1], c[2]
    polygon({ x - 22, y - 50, x - 12, y - 32, x - 18, y, x - 28, y - 30 }, "#5CC4E8")
    polygon({ x, y - 80, x + 18, y - 40, x, y, x - 18, y - 40 }, "#9EEBFF")
    polygon({ x, y - 80, x + 18, y - 40, x, y }, "#5CC4E8")
    polygon({ x - 4, y - 66, x + 2, y - 50, x - 6, y - 40 }, "#E8FBFF")
  end
  grad(392, height(), { 64, 54, 84 }, { 38, 32, 54 }, 8)
  rect(0, 392, width(), 4, "#5A4C74")
  for i = 0, 22 do
    local x = (i * 149) % width(); local y = 420 + (i * 83 % 270)
    set_alpha(0.5); ellipse(x, y, 10 + i % 3 * 6, 4 + i % 2 * 2, "#2A2238"); set_alpha(1)
  end
end

function draw()
  if rpg.map == "cave" then cave_bg() else field_bg() end
  set_alpha(0.25)
  for _, f in ipairs(foes or {}) do if f.hp > 0 then ellipse(f.x + f.w / 2, 392, f.w * 0.4, 18, "black") end end
  set_alpha(1)
end

function draw_hud()
  -- ルカの ようす
  C.window(width() - 420, 470, 380, 170)
  text(tr("ルカ  Lv {1}", rpg.lv), width() - 390, 492, 30, "white")
  local hpcol = rpg.hp <= rpg.mhp / 4 and "#FF6070" or "white"
  text(string.format("HP %3d / %d", rpg.hp, rpg.mhp), width() - 390, 538, 30, hpcol)
  rect(width() - 390, 574, 300, 8, "#303860"); rect(width() - 390, 574, 300 * rpg.hp / rpg.mhp, 8, rpg.hp <= rpg.mhp / 4 and "#FF6070" or "#60E090")
  text(string.format("MP %3d / %d", rpg.mp, rpg.mmp), width() - 390, 590, 30, "#A0C8FF")
  if target_pick then
    local f = target_pick.list[target_pick.i]
    text("▼", f.x + f.w / 2 - 12, f.y - 40 + math.sin(time() * 8) * 4, 32, "#FFE066", "black")
    C.window(40, 470, 520, 80)
    text(tr("だれを ねらう?  {1}", f.name), 70, 494, 28, "white")
  end
  if is_boss then
    local f = foes[1]
    rect(width() / 2 - 250, 24, 500, 14, "#301020")
    rect(width() / 2 - 250, 24, 500 * f.hp / f.mhp, 14, "#E04060")
    text(f.name, width() / 2 - text_width(f.name, 22) / 2, 44, 22, "white", "black")
  end
  C.draw(40, 465, width() - 500)
end
