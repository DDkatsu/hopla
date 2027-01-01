-- 文字の窓とメニューの仕組み (村・草原・たたかいで共通)
local C = {}
C.msg = nil       -- { pages, i, shown, done }
C.menus = {}      -- 重なったメニュー (いちばん上が操作できる)

local FONT = 28

function C.copy(t)
  if type(t) ~= "table" then return t end
  local c = {}
  for k, v in pairs(t) do c[k] = C.copy(v) end
  return c
end

function C.window(x, y, w, h)
  -- 不透明の地に、上から下へ少し暗くなる帯 (後ろの地図が透けて読みにくくならないように)
  local n = 6
  for i = 0, n - 1 do
    local k = i / (n - 1)
    rect(x, y + h * i / n, w, h / n + 1, { math.floor(28 - 12 * k), math.floor(36 - 16 * k), math.floor(72 - 30 * k) })
  end
  rect_line(x + 3, y + 3, w - 6, h - 6, "#E8ECFF", 3)
  rect_line(x + 8, y + 8, w - 16, h - 16, "#4A5490", 1)
end

-- say({ "1ページ目", "2ページ目" }, 終わった時の関数)
function C.say(pages, done)
  if type(pages) == "string" then pages = { pages } end
  -- 「長老ハク「…」」のように名前で始まるページは、名前を札に分ける (続くページも同じ人)
  local out, names, who = {}, {}, nil
  for i, pg in ipairs(pages) do
    local nm = pg:match("^(.-)「")
    local ja = language() == "ja"   -- 訳では「の前は いつも話す人の名前 (名前に空白が入ってもよい)。「 は外して見せる
    if nm and (nm == "" or nm:find("」", 1, true) or (ja and nm:find(" ", 1, true))) then nm = nil end
    if nm and (utf8.len(nm) or 99) <= (ja and 8 or 20) then who = nm; pg = pg:sub(#nm + 1); if not ja then pg = pg:sub(4) end end
    out[i], names[i] = pg, who
  end
  C.msg = { pages = out, names = names, i = 1, shown = 0, done = done, t = 0 }
end

-- menu{ items = { "はい", "いいえ" } か { { label =, right =, enabled = } }, x, y, w, choose = function(i) end, cancel = function() end }
function C.menu(m)
  for i, it in ipairs(m.items) do if type(it) == "string" then m.items[i] = { label = it } end end
  m.idx = m.idx or 1
  m.w = m.w or 260
  table.insert(C.menus, m)
  return m
end
function C.close_menu() table.remove(C.menus) end
function C.close_all() C.menus = {} end
function C.busy() return C.msg ~= nil or #C.menus > 0 end

local function ok_pressed() return key_pressed("enter") or key_pressed("space") or key_pressed("z") end
local function back_pressed() return key_pressed("escape") or key_pressed("x") or key_pressed("backspace") or mouse_pressed("right") end

-- マウス・タッチ: メニューの何番目の上か (外なら nil)
local function menu_h(m) return 30 + #m.items * 40 + (m.title and 40 or 0) end
local function item_at(m)
  local mx, my = mouse_x(), mouse_y()
  if mx < m.x or mx >= m.x + m.w then return nil, false end
  local inside = my >= m.y and my < m.y + menu_h(m)
  local top = m.y + 20 + (m.title and 40 or 0) - 4
  local i = math.floor((my - top) / 40) + 1
  if i >= 1 and i <= #m.items then return i, true end
  return nil, inside
end

function C.update(dt)
  if C.msg then
    local m = C.msg
    local len = utf8.len(m.pages[m.i]) or 0
    m.shown = math.min(len, m.shown + dt * 45)
    m.t = m.t + dt
    if (ok_pressed() or mouse_pressed("left")) and m.t > 0.08 then
      if m.shown < len then m.shown = len
      else
        sound("sounds/cursor.wav", 0.25)
        m.i = m.i + 1
        m.shown = 0
        m.t = 0
        if m.i > #m.pages then
          C.msg = nil
          if m.done then m.done() end
        end
      end
    end
    return true
  end
  local m = C.menus[#C.menus]
  if m then
    local n = #m.items
    if key_pressed("down") then m.idx = m.idx % n + 1; sound("sounds/cursor.wav", 0.2) end
    if key_pressed("up") then m.idx = (m.idx - 2) % n + 1; sound("sounds/cursor.wav", 0.2) end
    -- マウス・タッチ: 項目を押すと選んで決定、メニューの外を押すと もどる
    local tap, tapped_menu = false, false
    if mouse_pressed("left") then
      local i, inside = item_at(m)
      if i then m.idx = i; tap = true elseif not inside then tapped_menu = true end
    end
    if m.on_move then m.on_move(m.idx) end
    if ok_pressed() or tap then
      local it = m.items[m.idx]
      if it.enabled == false then sound("sounds/buzz.wav", 0.3)
      else sound("sounds/ok.wav", 0.3); if m.choose then m.choose(m.idx, it) end end
    elseif (back_pressed() or tapped_menu) and m.cancel ~= false then
      sound("sounds/cursor.wav", 0.2)
      if m.cancel then m.cancel() else C.close_menu() end
    end
    return true
  end
  return false
end

function C.draw_menu(m)
  local h = menu_h(m)
  C.window(m.x, m.y, m.w, h)
  local y = m.y + 20
  if m.title then text(m.title, m.x + 24, y, 24, "#AEB8F0"); y = y + 40 end
  for i, it in ipairs(m.items) do
    local col = it.enabled == false and "#6A7090" or "white"
    if i == m.idx then text("▶", m.x + 14, y + 2, 24, "#FFE066") end
    text(it.label, m.x + 44, y, FONT, col)
    if it.right then text(it.right, m.x + m.w - 24 - text_width(it.right, 24), y + 3, 24, col) end
    y = y + 40
  end
  if m.help then
    local it = m.items[m.idx]
    if it and it.help then
      C.window(m.x, m.y + h + 8, math.max(m.w, 520), 70)
      text(it.help, m.x + 24, m.y + h + 30, 24, "#E8ECFF")
    end
  end
end

function C.draw_msg(x, y, w)
  local m = C.msg
  if not m then return end
  x, y, w = x or 40, y or 520, w or (width() - 80)
  C.window(x, y, w, 180)
  local who = m.names and m.names[m.i]
  if who then
    local tw = text_width(who, 26) + 40
    C.window(x + 24, y - 44, tw, 50)
    text(who, x + 44, y - 32, 26, "#FFE9A8")
  end
  local s = m.pages[m.i]
  local n = math.floor(m.shown)
  local cut = utf8.offset(s, n + 1)
  local part = cut and s:sub(1, cut - 1) or s
  local size = 32   -- 長い文 (ほかの言語の訳) は、窓に入る大きさまで小さくする
  while size > 20 and text_width(s, size) > w - 80 do size = size - 2 end
  text(part, x + 40, y + 34 + (32 - size) / 2, size, "white")
  if m.shown >= (utf8.len(s) or 0) and math.floor(time() * 3) % 2 == 0 then
    text("▼", x + w - 60, y + 130, 24, "#FFE066")
  end
end

function C.draw(mx, my, mw)
  for _, m in ipairs(C.menus) do C.draw_menu(m) end
  C.draw_msg(mx, my, mw)
end

return C
