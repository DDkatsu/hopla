-- Hopla MCP サーバー (hopla.exe --mcp)
-- Claude などの AI が Hopla のゲームを作る・直す・動かして確かめるための窓口。
-- やりとりは MCP (JSON-RPC 2.0、1行に1メッセージ) で、標準入出力を使う。
-- OS まわりの関数 (__readline / __send / __ls / __test など) は src/mcp.c にある。
-- ツールの説明は AI が読むので英語で書く。

-- ============================================================
-- JSON
-- ============================================================
local json = {}
local NULL = setmetatable({}, { __tostring = function() return "null" end })
local ARRAY_MT = { __jsontype = "array" }
json.null = NULL
function json.array(t) return setmetatable(t or {}, ARRAY_MT) end

local escapes = { ['"'] = '\\"', ['\\'] = '\\\\', ['\b'] = '\\b', ['\f'] = '\\f', ['\n'] = '\\n', ['\r'] = '\\r', ['\t'] = '\\t' }
local function enc_str(s)
  return '"' .. s:gsub('[%c"\\]', function(c) return escapes[c] or string.format("\\u%04x", c:byte()) end) .. '"'
end

local function is_array(t)
  local mt = getmetatable(t)
  if mt == ARRAY_MT then return true end
  local n = 0
  for k in pairs(t) do
    if type(k) ~= "number" then return false end
    n = n + 1
  end
  return n > 0 and n == #t
end

function json.encode(v)
  local t = type(v)
  if v == nil or v == NULL then return "null"
  elseif t == "boolean" then return v and "true" or "false"
  elseif t == "number" then
    if v ~= v or v == math.huge or v == -math.huge then return "null" end
    if math.type(v) == "integer" then return tostring(v) end
    if v == math.floor(v) and math.abs(v) < 1e15 then return string.format("%d", v) end
    return string.format("%.14g", v)
  elseif t == "string" then return enc_str(v)
  elseif t == "table" then
    local out = {}
    if is_array(v) then
      for i = 1, #v do out[i] = json.encode(v[i]) end
      return "[" .. table.concat(out, ",") .. "]"
    end
    local keys = {}
    for k in pairs(v) do keys[#keys + 1] = tostring(k) end
    table.sort(keys)
    for _, k in ipairs(keys) do
      local x = v[k]; if x == nil then x = v[tonumber(k)] end
      out[#out + 1] = enc_str(k) .. ":" .. json.encode(x)
    end
    return "{" .. table.concat(out, ",") .. "}"
  end
  return "null"
end

local function utf8_of(cp) return utf8.char(cp) end

function json.decode(s)
  local pos = 1
  local function err(msg) error("JSON parse error at " .. pos .. ": " .. msg, 0) end
  local function ws() pos = s:find("[^ \t\r\n]", pos) or #s + 1 end
  local value
  local function str()
    pos = pos + 1
    local buf = {}
    while true do
      local c = s:sub(pos, pos)
      if c == "" then err("unterminated string") end
      if c == '"' then pos = pos + 1; break end
      if c == "\\" then
        local e = s:sub(pos + 1, pos + 1)
        local map = { b = "\b", f = "\f", n = "\n", r = "\r", t = "\t", ['"'] = '"', ["\\"] = "\\", ["/"] = "/" }
        if map[e] then buf[#buf + 1] = map[e]; pos = pos + 2
        elseif e == "u" then
          local cp = tonumber(s:sub(pos + 2, pos + 5), 16) or err("bad \\u")
          pos = pos + 6
          if cp >= 0xD800 and cp <= 0xDBFF and s:sub(pos, pos + 1) == "\\u" then
            local lo = tonumber(s:sub(pos + 2, pos + 5), 16)
            if lo and lo >= 0xDC00 and lo <= 0xDFFF then
              cp = 0x10000 + (cp - 0xD800) * 0x400 + (lo - 0xDC00); pos = pos + 6
            end
          end
          buf[#buf + 1] = utf8_of(cp)
        else err("bad escape") end
      else
        local j = s:find('["\\]', pos) or #s + 1
        buf[#buf + 1] = s:sub(pos, j - 1)
        pos = j
      end
    end
    return table.concat(buf)
  end
  function value()
    ws()
    local c = s:sub(pos, pos)
    if c == "{" then
      pos = pos + 1; local t = {}
      ws(); if s:sub(pos, pos) == "}" then pos = pos + 1; return t end
      while true do
        ws(); if s:sub(pos, pos) ~= '"' then err("expected key") end
        local k = str(); ws()
        if s:sub(pos, pos) ~= ":" then err("expected :") end
        pos = pos + 1
        t[k] = value(); ws()
        local d = s:sub(pos, pos); pos = pos + 1
        if d == "}" then return t elseif d ~= "," then err("expected , or }") end
      end
    elseif c == "[" then
      pos = pos + 1; local t = json.array({})
      ws(); if s:sub(pos, pos) == "]" then pos = pos + 1; return t end
      while true do
        t[#t + 1] = value(); ws()
        local d = s:sub(pos, pos); pos = pos + 1
        if d == "]" then return t elseif d ~= "," then err("expected , or ]") end
      end
    elseif c == '"' then return str()
    elseif s:sub(pos, pos + 3) == "true" then pos = pos + 4; return true
    elseif s:sub(pos, pos + 4) == "false" then pos = pos + 5; return false
    elseif s:sub(pos, pos + 3) == "null" then pos = pos + 4; return NULL
    else
      local num = s:match("^-?%d+%.?%d*[eE]?[-+]?%d*", pos)
      if not num or num == "" then err("unexpected character") end
      pos = pos + #num
      return math.tointeger(tonumber(num)) or tonumber(num)
    end
  end
  local v = value()
  return v
end

-- ============================================================
-- 小道具
-- ============================================================
local SEP = "/"
local function join(a, b) return (a:gsub("[/\\]+$", "")) .. SEP .. b end
local function nonnull(v) if v == NULL then return nil end return v end

local function read_file(p)
  local f = io.open(p, "rb"); if not f then return nil end
  local s = f:read("a"); f:close(); return s
end

local function write_file(p, s)
  -- 一時ファイルに書いてから入れかえる (途中で止まっても元の中身が半分にならない)
  if not __write(p, s) then error("could not write " .. p .. " (is the file open in another app, or is the folder read-only?)", 0) end
end

local function parent_dir(p) return p:match("^(.*)[/\\][^/\\]*$") end

-- Claude が書きかえる・消す前の中身を ドキュメント/Hopla/rescue に残す (エディタの予備と同じ場所)。
-- 書きかえは このつながりの中で そのファイルの最初の1回だけ (= Claude が触る前の中身)。消す時は毎回
local backed_up = {}
local function bkey(p) return (p:gsub("\\", "/"):lower()) end   -- 区切りや大文字の違いで別のファイル扱いにしない
local function keep_backup(dir, rel, why)
  local full = join(dir, rel)
  if why ~= "deleted" and backed_up[bkey(full)] then return nil end
  local old = read_file(full)
  if not old then return nil end
  backed_up[bkey(full)] = true
  local rdir = join(__home(), "rescue")
  if not __isdir(rdir) then __mkdir(rdir) end
  local proj = (dir:match("([^/\\]+)$") or "project")
  local name = string.format("%s_%s_%s_%s", proj, (rel:gsub("[/\\:]", "_")), why, os.date("%Y%m%d-%H%M%S"))
  if not __write(join(rdir, name), old) then return nil end
  return join(rdir, name)
end

-- 名前 (ドキュメント/Hopla の下) か、フルパスでプロジェクトを指す
local function project_dir(name)
  name = nonnull(name)
  if type(name) ~= "string" or name == "" then error("'project' is required (a project name from list_projects, or a full folder path)", 0) end
  local dir
  if name:match("^%a:[/\\]") or name:match("^[/\\]") then dir = name:gsub("[/\\]+$", "")
  else
    if name:find("%.%.") or name:find("[/\\]") then error("project name must not contain '/', '\\' or '..'", 0) end
    dir = join(__home(), name)
  end
  if not __isdir(dir) then error("project folder not found: " .. dir .. " (use list_projects, or create_project)", 0) end
  if not __isfile(join(dir, "project.lua")) and not __isfile(join(dir, "main.lua")) then
    error("not a Hopla project (no project.lua or main.lua): " .. dir, 0)
  end
  return dir
end

-- プロジェクトの中のファイルだけを触る (.. や絶対パスは断る)
local function safe_rel(rel)
  rel = nonnull(rel)
  if type(rel) ~= "string" or rel == "" then error("'path' is required (relative to the project folder, e.g. scripts/player.lua)", 0) end
  rel = rel:gsub("\\", "/"):gsub("^%./", "")
  if rel:match("^/") or rel:match("^%a:") then error("path must be relative to the project folder", 0) end
  for part in rel:gmatch("[^/]+") do
    if part == ".." then error("path must stay inside the project folder ('..' is not allowed)", 0) end
  end
  return rel
end

local function list_tree(dir, prefix, out, depth)
  out = out or {}; prefix = prefix or ""; depth = depth or 0
  if depth > 6 or #out > 2000 then return out end
  local items = __ls(dir)
  table.sort(items, function(a, b) return a.name < b.name end)
  for _, it in ipairs(items) do
    if it.name:sub(1, 1) ~= "." or it.name == ".hopla_error.txt" then
      local rel = prefix .. it.name
      if it.dir then
        out[#out + 1] = { path = rel .. "/", dir = true }
        list_tree(join(dir, it.name), rel .. "/", out, depth + 1)
      else
        out[#out + 1] = { path = rel, size = it.size }
      end
    end
  end
  return out
end

-- Lua の表を読む (project.lua / scenes/*.lua)。命令は使えない空の環境で実行する
local function load_table(text, name)
  local chunk, e = load(text, "=" .. name, "t", {})
  if not chunk then return nil, e end
  local ok, t = pcall(chunk)
  if not ok then return nil, tostring(t) end
  if type(t) ~= "table" then return nil, name .. " must 'return { ... }' a table" end
  return t
end

local function explain(msg, dir)
  local e = __explain(msg, dir)
  local lines = {}
  if e.title ~= "" then lines[#lines + 1] = "Explanation for the user (" .. __lang() .. "): " .. e.title end
  if e.file ~= "" then lines[#lines + 1] = "Where: " .. e.file .. (e.line > 0 and (" line " .. e.line) or "") end
  if e.code ~= "" then lines[#lines + 1] = "Code: " .. e.code:gsub("^%s+", "") end
  if e.what ~= "" then lines[#lines + 1] = "What happened: " .. e.what end
  if e.suggest ~= "" then lines[#lines + 1] = e.suggest end
  if e.fix ~= "" then lines[#lines + 1] = "How to fix: " .. e.fix end
  return table.concat(lines, "\n")
end

-- .lua を書いた後の確認 (文法 + シーン / プロジェクトの形)
local function check_lua_file(dir, rel, text)
  local problems = {}
  local e = __check(text, "@" .. rel)
  if e then
    problems[#problems + 1] = "Syntax error: " .. e .. "\n" .. explain(e, dir)
    return problems
  end
  if rel == "project.lua" or rel:match("^scenes/[^/]+%.lua$") then
    local t, le = load_table(text, rel)
    if not t then problems[#problems + 1] = "This file must only 'return { ... }' plain data: " .. tostring(le)
    elseif rel ~= "project.lua" then
      if type(t.objects) ~= "table" then problems[#problems + 1] = "A scene must return { objects = { ... } }" else
        for i, o in ipairs(t.objects) do
          local label = "objects[" .. i .. "] (" .. tostring(o.name) .. ")"
          if type(o.name) ~= "string" then problems[#problems + 1] = label .. ": needs name = \"...\"" end
          if not ({ rect = 1, circle = 1, text = 1, image = 1 })[o.type] then problems[#problems + 1] = label .. ": type must be rect, circle, text or image" end
          if type(o.script) == "string" and o.script ~= "" and not __isfile(join(dir, o.script)) then problems[#problems + 1] = label .. ": script file not found yet: " .. o.script end
          if o.type == "image" and type(o.image) == "string" and o.image ~= "" and not __isfile(join(dir, o.image)) then problems[#problems + 1] = label .. ": image file not found yet: " .. o.image end
        end
      end
    else
      if t.start and not __isfile(join(dir, "scenes/" .. tostring(t.start) .. ".lua")) then
        problems[#problems + 1] = "start scene file not found yet: scenes/" .. tostring(t.start) .. ".lua"
      end
    end
  end
  return problems
end

-- ============================================================
-- ツール
-- ============================================================
local tools, handlers = {}, {}
local function tool(def, fn)
  def.inputSchema = def.inputSchema or { type = "object", properties = {} }
  if def.inputSchema.properties and next(def.inputSchema.properties) == nil then def.inputSchema.properties = setmetatable({}, { __jsontype = "object" }) end
  tools[#tools + 1] = def
  handlers[def.name] = fn
end

local function text_result(s) return { content = json.array({ { type = "text", text = s } }) } end

local P_PROJECT = { type = "string", description = "Project name (folder in Documents/Hopla, as shown by list_projects) or a full folder path" }
local P_PATH = { type = "string", description = "File path relative to the project folder, e.g. scripts/player.lua, scenes/main.lua, project.lua" }

-- ---- 案内 ----
local GUIDE_HEAD = [[
# Hopla game engine — guide for AI assistants

Hopla is a light 2D game engine for beginners (C core + Lua 5.4 scripts). Version: %s.
Projects live in: %s
The user's language is "%s". Talk to the user in that language and use it for in-game text unless they ask otherwise.

## How to build a game with these tools
1. create_project (or pick one with list_projects), then read its files.
2. Write scenes and scripts with write_file / edit_file. Every .lua file is syntax-checked when you write it.
3. check_project, then run_game to actually play it headlessly: you get print() output, errors (with explanations),
   the final state of every object, optional probe values, and screenshots. Send keys/clicks with `input` to test controls.
4. Fix and repeat until it works. Finally call play_game so the user can play it in a real window
   (or open_editor to show it in the Hopla editor).
5. Assets: make_pixel_art writes PNG sprites from text rows; make_sound writes simple .wav sound effects.

## Project layout
- project.lua:  return { title = "My Game", width = 1280, height = 720, background = "#F0F8FB", start = "main", touch_pad = "auto" }
  (touch_pad: "on" for phone games, "off", or "auto")
- scenes/<name>.lua: return { objects = { {...}, {...} } } — plain data only, no code. The editor rewrites this file when the user saves,
  and it drops unknown fields, so only use these fields in scenes:
  name, type ("rect" | "circle" | "text" | "image"), x, y, w, h (x,y = top-left corner, in game pixels), rotation, color ("#RRGGBB" or "#RRGGBBAA"),
  visible, script ("scripts/x.lua"), text, size (text), image ("images/x.png"), flip (image), draggable, shadow, border, border_width, light, ui.
  Set other fields (z, scale, alpha, outline, your own values) from scripts.
- scripts/<name>.lua: attached to an object with script = "scripts/<name>.lua". Inside, `self` is that object.
  Define start(), update(dt), draw() and mouse events (on_click, on_mouse_enter, on_mouse_exit, on_drag_start, on_drag, on_drop).
  Objects are drawn automatically from their fields; draw() is for extra drawing (rect, text, image...) in game coordinates.
- images/, sounds/: assets (png/jpg, wav/ogg/mp3). Paths are always relative to the project folder.
- main.lua (optional): global start/update/draw that run every frame besides the objects; can also define `config`.
- Each script has its own variables: `score = 1` inside a script is only visible in that script.
  Share state with `_G.score = 1` (read it as score elsewhere), call another object's function with send("Name", "func", ...),
  or find("Name") and change its fields. A common pattern: an invisible "Game" object whose script runs the rules and draws the board.
- Spawn copies at runtime with spawn("Template", x, y) (put an invisible template object in the scene), delete with remove(obj).
- Many objects with one name: find_all("Coin") returns a list. Different kinds that share a role (bats and slimes as enemies):
  give them group = "enemy" (in the scene, or self.group = "enemy" in start(); several groups: "enemy boss"),
  then `for _, e in ipairs(find_group("enemy")) do ... end` and in_group(obj, "enemy"). spawn() copies keep the group.
  Hidden templates are included in find_all/find_group, so skip `o.visible == false` if needed.
- Screen size: width(), height(). Random: random(a, b). Collisions: hit(a, b), hit_circle(a, b).
- Keys for key()/key_pressed(): "left" "right" "up" "down" "space" "enter" "escape" "shift" "ctrl" "alt" "tab" "a".."z" "0".."9" "f1".."f12".
- The game auto-reloads when a .lua file is saved, so the user sees your edits right away if the game is open.

## Tips
- Keep logic deterministic and test it with run_game + input + probe (e.g. probe = "return _G.score").
- For a whole playthrough, give run_game a `bot` (Lua run every frame, e.g. "if find('Player').x < 900 then bot_key('right') end"), a long `seconds` (up to 1800) and `speed` = 8 so it finishes quickly.
- For grid games (puzzle, tetromino-style, match-3...), keep the grid in a Lua table in a manager script and draw it in draw() with rect().
- Use the effect helpers (tween, particles, shake, flash, float_text, screen_effect) to make the game feel good.
- Text supports Japanese and other languages.
]]

local GUIDE_MAIN = { "script", "motion", "game" }
local GUIDE_EXTRA = { "cards", "genre", "physics", "three", "online" }

tool({
  name = "hopla_guide",
  title = "Hopla guide",
  description = "Read this first. Explains how Hopla projects, scenes and scripts work and lists every scripting command with examples. Call once (no arguments) before writing Hopla code. Extra chapters on demand: section = cards (card games, mouse, drag), genre (particles and effects by genre), physics (Box2D), three (3D games), online (multiplayer).",
  inputSchema = { type = "object", properties = {
    section = { type = "string", enum = { "main", "commands", "cards", "genre", "physics", "three", "online", "all" },
      description = "main (default: basics + command list), commands (command list only), one extra chapter, or all" },
  } },
  annotations = { readOnlyHint = true },
}, function(a)
  local section = nonnull(a.section) or "main"
  local out = {}
  local function chapter(t)
    local h = __help(t, "en")
    if h then out[#out + 1] = (h:gsub("\n> ", "\n    "):gsub("^> ", "    "):gsub("\n! ", "\nNote: ")) end
  end
  local extra = false
  for _, t in ipairs(GUIDE_EXTRA) do if t == section then extra = true end end
  if extra then chapter(section); return text_result(table.concat(out, "\n")) end
  if section ~= "commands" then
    out[#out + 1] = string.format(GUIDE_HEAD, HOPLA_VERSION, __home(), __lang())
    for _, t in ipairs(GUIDE_MAIN) do chapter(t) end
    if section == "all" then for _, t in ipairs(GUIDE_EXTRA) do chapter(t) end
    else out[#out + 1] = "# More chapters\nCall hopla_guide again with section = \"cards\" (card games, mouse, drag and drop), \"genre\" (particles, lighting, weather, retro looks), \"physics\" (Box2D bodies and joints), \"three\" (3D games) or \"online\" (multiplayer) when the game needs them. Their commands are already in the list below." end
  end
  out[#out + 1] = "# Command reference"
  local cat
  for _, d in ipairs(__api("en")) do
    if d.category ~= cat then cat = d.category; out[#out + 1] = "\n## " .. cat end
    out[#out + 1] = "- `" .. d.sig .. "` — " .. (d.desc or ""):gsub("\n", " ") .. "\n    " .. d.example:gsub("\n", "\n    ")
  end
  return text_result(table.concat(out, "\n"))
end)

tool({
  name = "list_projects",
  title = "List Hopla projects",
  description = "List the Hopla projects in the user's Documents/Hopla folder (and the bundled samples, if any).",
  annotations = { readOnlyHint = true },
}, function()
  local lines = { "Projects folder: " .. __home() }
  local any = false
  for _, it in ipairs(__ls(__home())) do
    if it.dir and __isfile(join(join(__home(), it.name), "project.lua")) then
      local t = load_table(read_file(join(join(__home(), it.name), "project.lua")) or "", "project.lua") or {}
      lines[#lines + 1] = string.format("- %s  (title: %s, %sx%s)", it.name, tostring(t.title), tostring(t.width), tostring(t.height))
      any = true
    end
  end
  if not any then lines[#lines + 1] = "(no projects yet — use create_project)" end
  local samples = join(parent_dir(__exe()) or ".", "sample-code")
  if __isdir(samples) then
    lines[#lines + 1] = "\nSamples (read them for examples; pass the full path as project): "
    for _, it in ipairs(__ls(samples)) do
      if it.dir then lines[#lines + 1] = "- " .. join(samples, it.name) end
    end
  end
  return text_result(table.concat(lines, "\n"))
end)

tool({
  name = "create_project",
  title = "Create a Hopla project",
  description = "Create a new empty Hopla project in Documents/Hopla (project.lua, an empty scenes/main.lua, and scripts/ images/ sounds/ folders).",
  inputSchema = { type = "object", required = json.array({ "name" }), properties = {
    name = { type = "string", description = "Folder name for the project (letters, numbers, Japanese are fine; no / \\ : * ? \" < > |)" },
    title = { type = "string", description = "Window title (defaults to name)" },
    screen = { type = "string", enum = { "pc", "phone_portrait", "phone_landscape" }, description = "pc = 1280x720 (default), phone_portrait = 720x1280, phone_landscape = 1280x720 with on-screen buttons" },
    background = { type = "string", description = "Background color, e.g. #101820 (default #F0F8FB)" },
  } },
}, function(a)
  local name = nonnull(a.name)
  if type(name) ~= "string" or name == "" or name:find('[/\\:%*%?"<>|]') or name:find("%.%.") or name:match("^%s") or name:match("[%s%.]$") then
    error("invalid project name", 0)
  end
  local dir = join(__home(), name)
  if __isdir(dir) then error("a project with that name already exists: " .. dir, 0) end
  local screen = nonnull(a.screen) or "pc"
  local w, h = 1280, 720
  if screen == "phone_portrait" then w, h = 720, 1280 end
  for _, sub in ipairs({ "", "scenes", "scripts", "images", "sounds" }) do __mkdir(sub == "" and dir or join(dir, sub)) end
  local title = (nonnull(a.title) or name):gsub('["\\\n]', "")
  local bg = (nonnull(a.background) or "#F0F8FB"):gsub('["\\\n]', "")
  write_file(join(dir, "project.lua"), string.format(
    '-- Hopla project\nreturn {\n  title = "%s",\n  width = %d,\n  height = %d,\n  background = "%s",\n  start = "main",\n  touch_pad = "%s",\n}\n',
    title, w, h, bg, screen == "pc" and "auto" or "on"))
  write_file(join(dir, "scenes/main.lua"), "-- Hopla scene\nreturn {\n  objects = {\n  },\n}\n")
  backed_up[bkey(join(dir, "project.lua"))] = true; backed_up[bkey(join(dir, "scenes/main.lua"))] = true   -- 作ったばかりのひな形は予備に残さない
  return text_result("Created project '" .. name .. "' at " .. dir .. " (" .. w .. "x" .. h .. ").\nNext: add objects to scenes/main.lua and scripts in scripts/. Read hopla_guide if you have not yet.")
end)

tool({
  name = "list_files",
  title = "List project files",
  description = "List all files in a Hopla project with their sizes.",
  inputSchema = { type = "object", required = json.array({ "project" }), properties = { project = P_PROJECT } },
  annotations = { readOnlyHint = true },
}, function(a)
  local dir = project_dir(a.project)
  local lines = { "Project folder: " .. dir }
  for _, f in ipairs(list_tree(dir)) do lines[#lines + 1] = f.dir and f.path or (f.path .. "  (" .. f.size .. " bytes)") end
  return text_result(table.concat(lines, "\n"))
end)

tool({
  name = "read_file",
  title = "Read a project file",
  description = "Read a file in a Hopla project. Text files are returned as text; PNG/JPG images are returned as images.",
  inputSchema = { type = "object", required = json.array({ "project", "path" }), properties = { project = P_PROJECT, path = P_PATH } },
  annotations = { readOnlyHint = true },
}, function(a)
  local dir, rel = project_dir(a.project), safe_rel(a.path)
  local full = join(dir, rel)
  if not __isfile(full) then error("file not found: " .. rel, 0) end
  local ext = (rel:match("%.([%w]+)$") or ""):lower()
  if ext == "png" or ext == "jpg" or ext == "jpeg" then
    return { content = json.array({ { type = "text", text = rel }, { type = "image", data = __b64file(full), mimeType = ext == "png" and "image/png" or "image/jpeg" } }) }
  end
  if ext == "wav" or ext == "ogg" or ext == "mp3" or ext == "ttf" or ext == "otf" then
    return text_result(rel .. " is a binary file (" .. #(read_file(full) or "") .. " bytes)")
  end
  return text_result(read_file(full) or "")
end)

local function after_write(dir, rel, text, verb, kept)
  local msg = { verb .. " " .. rel .. " (" .. #text .. " bytes)." .. (kept and (" The version before your first change is kept in " .. kept .. ".") or "") }
  if rel:match("%.lua$") then
    local p = check_lua_file(dir, rel, text)
    if #p == 0 then msg[#msg + 1] = "Lua check: OK."
    else msg[#msg + 1] = "PROBLEMS:\n- " .. table.concat(p, "\n- ") end
  end
  return text_result(table.concat(msg, "\n"))
end

tool({
  name = "write_file",
  title = "Write a project file",
  description = "Create or overwrite a text file in a Hopla project (scripts, scenes, project.lua, shaders...). Folders are created as needed. .lua files are syntax-checked and scenes are validated after writing; problems are reported with beginner-friendly explanations.",
  inputSchema = { type = "object", required = json.array({ "project", "path", "content" }), properties = {
    project = P_PROJECT, path = P_PATH, content = { type = "string", description = "The whole file content (UTF-8)" } } },
}, function(a)
  local dir, rel = project_dir(a.project), safe_rel(a.path)
  local text = nonnull(a.content)
  if type(text) ~= "string" then error("'content' is required", 0) end
  local full = join(dir, rel)
  local pd = parent_dir(full); if pd and not __isdir(pd) then __mkdir(pd) end
  local prev = read_file(full)
  if prev == nil then backed_up[bkey(full)] = true end   -- 新しく作ったファイル: Claude が触る前の中身は無い
  local kept = (prev ~= nil and prev ~= text) and keep_backup(dir, rel, "before_mcp") or nil
  write_file(full, text)
  return after_write(dir, rel, text, "Wrote", kept)
end)

tool({
  name = "edit_file",
  title = "Edit a project file",
  description = "Replace an exact piece of text in a project file (old_text must appear exactly once unless replace_all is true). Good for small changes to long scripts. .lua files are re-checked after the edit.",
  inputSchema = { type = "object", required = json.array({ "project", "path", "old_text", "new_text" }), properties = {
    project = P_PROJECT, path = P_PATH,
    old_text = { type = "string", description = "Exact text to find (including spaces and line breaks)" },
    new_text = { type = "string", description = "Replacement text" },
    replace_all = { type = "boolean", description = "Replace every occurrence (default false)" } } },
}, function(a)
  local dir, rel = project_dir(a.project), safe_rel(a.path)
  local full = join(dir, rel)
  local text = read_file(full) or error("file not found: " .. rel, 0)
  local old, new = nonnull(a.old_text), nonnull(a.new_text)
  if type(old) ~= "string" or old == "" or type(new) ~= "string" then error("'old_text' and 'new_text' are required", 0) end
  local count, start = 0, 1
  while true do
    local i = text:find(old, start, true); if not i then break end
    count = count + 1; start = i + #old
  end
  if count == 0 then error("old_text was not found in " .. rel .. " (read_file it again and copy the text exactly)", 0) end
  if count > 1 and a.replace_all ~= true then error("old_text appears " .. count .. " times in " .. rel .. "; add more surrounding text or set replace_all", 0) end
  local out, pos = {}, 1
  while true do
    local i = text:find(old, pos, true); if not i then break end
    out[#out + 1] = text:sub(pos, i - 1); out[#out + 1] = new; pos = i + #old
    if a.replace_all ~= true then break end
  end
  out[#out + 1] = text:sub(pos)
  text = table.concat(out)
  local kept = keep_backup(dir, rel, "before_mcp")
  write_file(full, text)
  return after_write(dir, rel, text, "Edited (" .. (a.replace_all == true and count or 1) .. " replacement)", kept)
end)

tool({
  name = "delete_file",
  title = "Delete a project file",
  description = "Delete one file from a Hopla project.",
  inputSchema = { type = "object", required = json.array({ "project", "path" }), properties = { project = P_PROJECT, path = P_PATH } },
  annotations = { destructiveHint = true },
}, function(a)
  local dir, rel = project_dir(a.project), safe_rel(a.path)
  if rel == "project.lua" then error("refusing to delete project.lua", 0) end
  local full = join(dir, rel)
  if not __isfile(full) then error("file not found: " .. rel, 0) end
  local kept = keep_backup(dir, rel, "deleted")
  if not kept and rel:match("%.lua$") then error("could not keep a backup of " .. rel .. " in Documents/Hopla/rescue, so it was not deleted", 0) end
  if not __remove(full) then error("could not delete " .. rel, 0) end
  return text_result("Deleted " .. rel .. (kept and (" (a copy is kept in " .. kept .. ")") or ""))
end)

-- プロジェクト全体の確認
local function check_project(dir)
  local problems, nlua = {}, 0
  for _, f in ipairs(list_tree(dir)) do
    if not f.dir and f.path:match("%.lua$") then
      nlua = nlua + 1
      for _, p in ipairs(check_lua_file(dir, f.path, read_file(join(dir, f.path)) or "")) do problems[#problems + 1] = f.path .. ": " .. p end
      -- スクリプトの中の "images/..." "sounds/..." が本当にあるか
      local src = read_file(join(dir, f.path)) or ""
      for q in src:gmatch('["\']((%a+)/[^"\']+%.%a+)["\']') do
        local top = q:match("^(%a+)/")
        if (top == "images" or top == "sounds" or top == "scripts" or top == "shaders") and not __isfile(join(dir, q)) then
          problems[#problems + 1] = f.path .. ": file not found: " .. q
        end
      end
    end
  end
  return problems, nlua
end

tool({
  name = "check_project",
  title = "Check a project",
  description = "Check every .lua file in a project for syntax errors, validate scenes, and look for missing script/image/sound files. Fast; does not run the game.",
  inputSchema = { type = "object", required = json.array({ "project" }), properties = { project = P_PROJECT } },
  annotations = { readOnlyHint = true },
}, function(a)
  local dir = project_dir(a.project)
  local problems, n = check_project(dir)
  if #problems == 0 then return text_result("OK: " .. n .. " Lua files checked, no problems found.") end
  return text_result(#problems .. " problem(s):\n- " .. table.concat(problems, "\n- "))
end)

local function lua_quote(s) return string.format("%q", s) end

tool({
  name = "run_game",
  title = "Run and test the game",
  description = "Run the game headlessly (no window) for a few seconds of game time at a fixed 60 fps and report what happened: print() output, the first runtime error with a beginner-friendly explanation, the final state of all objects, an optional probe value, and screenshots. Use `input` to simulate key presses and mouse clicks to test controls.",
  inputSchema = { type = "object", required = json.array({ "project" }), properties = {
    project = P_PROJECT,
    seconds = { type = "number", description = "Game time to run, 0.1–1800 seconds (default 3). For long runs, also set speed." },
    speed = { type = "integer", description = "Fast-forward: draw only 1 of every N frames (1–64, default 1). Game time, dt and update() are unchanged; screenshot frames and the last frame are always drawn." },
    bot = { type = "string", description = "Lua code run inside the game every frame before update(), with locals t (seconds) and frame. Use bot_key(\"right\") to hold a key for this frame and bot_mouse(x, y, true) to move/press the mouse. It can read the game's globals and find(...). e.g. \"local p = find('Player') if p and p.x < 600 then bot_key('right') end\"" },
    input = { type = "array", description = "Simulated input (up to 4096 events). Key: {at=1.0, key=\"left\", hold=0.1}. Mouse click (game coordinates): {at=2.0, x=640, y=360, button=\"left\", hold=0.1}. hold defaults to 0.1 s.",
      items = { type = "object", properties = {
        at = { type = "number" }, key = { type = "string" }, hold = { type = "number" },
        x = { type = "number" }, y = { type = "number" }, button = { type = "string", enum = { "left", "right", "middle" } } } } },
    screenshots = { type = "array", items = { type = "number" }, description = "Extra screenshot times in seconds (max 8). A screenshot of the last frame is always included. Screenshots show the final picture, after screen_effect and shockwave." },
    probe = { type = "string", description = "Lua code run inside the game at the end; its return value is reported. e.g. \"return _G.score\" or \"return find('Player').x\"" },
    include_screenshots = { type = "boolean", description = "Return screenshots as images (default true)" },
  } },
}, function(a)
  local dir = project_dir(a.project)
  local seconds = tonumber(nonnull(a.seconds)) or 3
  if seconds < 0.1 then seconds = 0.1 end
  if seconds > 1800 then seconds = 1800 end
  local speed = math.floor(tonumber(nonnull(a.speed)) or 1)
  if speed < 1 then speed = 1 end
  if speed > 64 then speed = 64 end
  local out = join(__tmp(), "hopla-mcp-test")
  __mkdir(out)
  local spec = { "return {", "  seconds = " .. seconds .. ",", "  out = " .. lua_quote(out) .. "," }
  if nonnull(a.probe) then spec[#spec + 1] = "  probe = " .. lua_quote(a.probe) .. "," end
  spec[#spec + 1] = "  speed = " .. speed .. ","
  if type(nonnull(a.bot)) == "string" then spec[#spec + 1] = "  bot = " .. lua_quote(a.bot) .. "," end
  spec[#spec + 1] = "  input = {"
  for _, e in ipairs(nonnull(a.input) or {}) do
    local parts = {}
    for _, k in ipairs({ "at", "hold", "x", "y" }) do if tonumber(nonnull(e[k])) then parts[#parts + 1] = k .. " = " .. tonumber(e[k]) end end
    for _, k in ipairs({ "key", "button" }) do if type(nonnull(e[k])) == "string" then parts[#parts + 1] = k .. " = " .. lua_quote(e[k]) end end
    spec[#spec + 1] = "    { " .. table.concat(parts, ", ") .. " },"
  end
  spec[#spec + 1] = "  },"
  local shots = {}
  for i, t in ipairs(nonnull(a.screenshots) or {}) do if i <= 8 and tonumber(t) then shots[#shots + 1] = tostring(tonumber(t)) end end
  spec[#spec + 1] = "  shots = { " .. table.concat(shots, ", ") .. " },"
  spec[#spec + 1] = "}"
  local specPath = join(out, "spec.lua")
  write_file(specPath, table.concat(spec, "\n"))
  __remove(join(out, "done.txt"))

  local code = __test(dir, specPath, 20 + seconds * (0.4 + 2.6 / speed))
  local lines = {}
  local done = read_file(join(out, "done.txt"))
  if code == -2 then
    lines[#lines + 1] = "TIMEOUT: the game did not finish in time. Probably an endless loop (a while/repeat loop that never ends, or a loop that keeps spawning). It was stopped."
  elseif code == -1 then
    lines[#lines + 1] = "Could not start hopla (" .. __exe() .. ")."
  elseif not done then
    lines[#lines + 1] = "The test run ended unexpectedly (exit code " .. tostring(code) .. ")."
  else
    lines[#lines + 1] = "Ran " .. done
  end
  local err = read_file(join(out, "error.txt"))
  if code == 2 then
    lines[#lines + 1] = "Bad run_game arguments: " .. tostring(err)
    err = nil
  elseif err and err ~= "" then
    lines[#lines + 1] = "\nERROR:\n" .. err .. "\n\n" .. explain(err, dir)
  else
    lines[#lines + 1] = "No errors."
  end
  local log = read_file(join(out, "log.txt"))
  if log and log ~= "" then
    if #log > 6000 then log = log:sub(1, 3000) .. "\n...(cut)...\n" .. log:sub(-3000) end
    lines[#lines + 1] = "\nprint() output (game time in brackets):\n" .. log
  end
  local probe = read_file(join(out, "probe.txt"))
  if probe then lines[#lines + 1] = "\nprobe result: " .. probe end
  local state = read_file(join(out, "state.txt"))
  if state then
    if #state > 8000 then state = state:sub(1, 8000) .. "\n...(cut)" end
    lines[#lines + 1] = "\nFinal state:\n" .. state
  end
  local content = json.array({ { type = "text", text = table.concat(lines, "\n") } })
  if a.include_screenshots ~= false then
    for i = 1, 16 do
      local p = join(out, "shot" .. i .. ".png")
      if not __isfile(p) then break end
      content[#content + 1] = { type = "image", data = __b64file(p), mimeType = "image/png" }
    end
  end
  return { content = content, isError = (code ~= 0 or (err and err ~= "")) and true or nil }
end)

tool({
  name = "play_game",
  title = "Open the game for the user",
  description = "Start the game in a normal window on the user's screen so they can play it. Returns immediately. The window reloads automatically when files change.",
  inputSchema = { type = "object", required = json.array({ "project" }), properties = { project = P_PROJECT } },
}, function(a)
  local dir = project_dir(a.project)
  if not __open(dir, "play") then error("could not start the game", 0) end
  return text_result("Opened the game window for the user: " .. dir)
end)

tool({
  name = "open_editor",
  title = "Open in the Hopla editor",
  description = "Open the project in the Hopla editor on the user's screen (scene view + inspector). Returns immediately.",
  inputSchema = { type = "object", required = json.array({ "project" }), properties = { project = P_PROJECT } },
}, function(a)
  local dir = project_dir(a.project)
  if not __isfile(join(dir, "project.lua")) then error("only projects with project.lua can be opened in the editor", 0) end
  if not __open(dir, "edit") then error("could not start the editor", 0) end
  return text_result("Opened the Hopla editor for: " .. dir)
end)

-- 色の文字 (#RGB / #RRGGBB / #RRGGBBAA / 名前) → r, g, b, a
local NAMED = { white = "FFFFFF", black = "000000", red = "E62937", green = "00C850", blue = "0079F1", yellow = "FDE028",
  orange = "FFA100", purple = "A050DC", pink = "FF6DC2", gray = "828282", grey = "828282", skyblue = "66BFFF", brown = "7F6A4F", cyan = "0092B8" }
local function parse_color(c)
  if c == nil or c == NULL or c == "" or c == "transparent" then return 0, 0, 0, 0 end
  c = tostring(c):gsub("^#", "")
  c = NAMED[c:lower()] or c
  if #c == 3 then c = c:gsub(".", "%0%0") end
  if #c == 6 then c = c .. "FF" end
  if #c ~= 8 or c:find("[^%x]") then error("bad color: " .. tostring(c), 0) end
  return tonumber(c:sub(1, 2), 16), tonumber(c:sub(3, 4), 16), tonumber(c:sub(5, 6), 16), tonumber(c:sub(7, 8), 16)
end

tool({
  name = "make_pixel_art",
  title = "Make a pixel-art image",
  description = "Draw a PNG sprite from text rows. Each character is one pixel and is looked up in the palette ('.' and ' ' are transparent unless given in the palette). All rows must have the same length. Example: palette {\"k\":\"#1F2D33\",\"c\":\"#0092B8\"}, rows [\"..kk..\", \".kcck.\", \"kcccck\"].",
  inputSchema = { type = "object", required = json.array({ "project", "path", "palette", "rows" }), properties = {
    project = P_PROJECT,
    path = { type = "string", description = "Where to save, e.g. images/player.png" },
    palette = { type = "object", description = "Map of single characters to colors (#RGB, #RRGGBB, #RRGGBBAA or a color name)", additionalProperties = { type = "string" } },
    rows = { type = "array", items = { type = "string" }, description = "Pixel rows, top to bottom (max 256x256)" },
    scale = { type = "integer", description = "Enlarge each pixel to scale x scale (1–32, default 1). Keep 1 and size the object with w/h if you want crisp scaling in game." },
  } },
}, function(a)
  local dir, rel = project_dir(a.project), safe_rel(a.path)
  if not rel:lower():match("%.png$") then error("path must end with .png", 0) end
  local rows, pal = nonnull(a.rows), nonnull(a.palette) or {}
  if type(rows) ~= "table" or #rows == 0 then error("'rows' is required", 0) end
  local colors = {}
  for k, v in pairs(pal) do
    if utf8.len(k) ~= 1 then error("palette keys must be single characters: " .. k, 0) end
    colors[k] = string.char(parse_color(v))
  end
  local clear = string.char(0, 0, 0, 0)
  local w = utf8.len(rows[1]) or error("rows must be UTF-8 text", 0)
  if w < 1 or w > 256 or #rows > 256 then error("image must be 1..256 pixels wide and tall", 0) end
  local buf = {}
  for y, row in ipairs(rows) do
    if utf8.len(row) ~= w then error("row " .. y .. " has " .. tostring(utf8.len(row)) .. " pixels, expected " .. w .. " (all rows must be the same length)", 0) end
    for _, cp in utf8.codes(row) do
      local ch = utf8.char(cp)
      local c = colors[ch]
      if not c then
        if ch == "." or ch == " " then c = clear else error("character '" .. ch .. "' in row " .. y .. " is not in the palette", 0) end
      end
      buf[#buf + 1] = c
    end
  end
  local full = join(dir, rel)
  local pd = parent_dir(full); if pd and not __isdir(pd) then __mkdir(pd) end
  local scale = math.tointeger(tonumber(nonnull(a.scale)) or 1) or 1
  if not __save_png(full, w, #rows, table.concat(buf), scale) then error("could not save " .. rel, 0) end
  return { content = json.array({ { type = "text", text = string.format("Saved %s (%dx%d pixels%s).", rel, w * scale, #rows * scale, scale > 1 and (", scale " .. scale) or "") },
    { type = "image", data = __b64file(full), mimeType = "image/png" } }) }
end)

tool({
  name = "make_sound",
  title = "Make a sound effect",
  description = "Generate a short retro sound effect (.wav) for the game. Play it in scripts with sound(\"sounds/name.wav\").",
  inputSchema = { type = "object", required = json.array({ "project", "path", "kind" }), properties = {
    project = P_PROJECT,
    path = { type = "string", description = "Where to save, e.g. sounds/jump.wav" },
    kind = { type = "string", enum = { "coin", "jump", "hit", "explosion", "blip", "select", "powerup", "laser", "lose", "clear", "drop" } },
    length = { type = "number", description = "Length multiplier 0.2–5 (default 1)" },
    pitch = { type = "number", description = "Pitch multiplier 0.25–4 (default 1)" },
    seed = { type = "integer", description = "Random seed for noise-based sounds (default 1)" },
  } },
}, function(a)
  local dir, rel = project_dir(a.project), safe_rel(a.path)
  if not rel:lower():match("%.wav$") then error("path must end with .wav", 0) end
  local full = join(dir, rel)
  local pd = parent_dir(full); if pd and not __isdir(pd) then __mkdir(pd) end
  if not __make_sound(full, a.kind, tonumber(nonnull(a.length)) or 1, tonumber(nonnull(a.pitch)) or 1, math.tointeger(tonumber(nonnull(a.seed)) or 1) or 1) then
    error("could not save " .. rel, 0)
  end
  return text_result("Saved " .. rel .. ". Use it with sound(\"" .. rel .. "\").")
end)

-- ============================================================
-- MCP のやりとり
-- ============================================================
local INSTRUCTIONS = [[Hopla is the user's own beginner-friendly 2D game engine (Lua scripts). With these tools you can create and edit Hopla game projects, run them headlessly to test (errors, object state, screenshots, simulated input), make pixel art and sound effects, and open the game or the editor on the user's screen. Call hopla_guide before writing Hopla code.]]

local SUPPORTED = { ["2025-11-25"] = true, ["2025-06-18"] = true, ["2025-03-26"] = true, ["2024-11-05"] = true }

local function reply(id, result) __send(json.encode({ jsonrpc = "2.0", id = id, result = result })) end
local function reply_error(id, code, message) __send(json.encode({ jsonrpc = "2.0", id = id, error = { code = code, message = message } })) end

local function handle(msg)
  local id, method, params = msg.id, msg.method, nonnull(msg.params) or {}
  if id == NULL then id = nil end
  if method == "initialize" then
    local v = nonnull(params.protocolVersion)
    reply(id, {
      protocolVersion = SUPPORTED[v] and v or "2025-06-18",
      capabilities = { tools = { listChanged = false } },
      serverInfo = { name = "hopla", title = "Hopla game engine", version = HOPLA_VERSION },
      instructions = INSTRUCTIONS,
    })
  elseif method == "tools/list" then
    reply(id, { tools = json.array(tools) })
  elseif method == "tools/call" then
    local fn = handlers[nonnull(params.name) or ""]
    if not fn then reply_error(id, -32602, "Unknown tool: " .. tostring(params.name)); return end
    local ok, res = pcall(fn, nonnull(params.arguments) or {})
    if ok then reply(id, res)
    else
      local m = tostring(res)
      reply(id, { content = json.array({ { type = "text", text = "Error: " .. m } }), isError = true })
    end
  elseif method == "ping" then
    reply(id, {})
  elseif id ~= nil and method then
    reply_error(id, -32601, "Method not found: " .. tostring(method))
  end
  -- 通知 (notifications/initialized など) には返事をしない
end

while true do
  local line = __readline()
  if not line then break end
  if line:match("%S") then
    local ok, msg = pcall(json.decode, line)
    if not ok then
      __send(json.encode({ jsonrpc = "2.0", id = NULL, error = { code = -32700, message = tostring(msg) } }))
    elseif type(msg) == "table" and msg[1] ~= nil then
      for _, m in ipairs(msg) do local ok2, e = pcall(handle, m); if not ok2 then __debug(tostring(e)) end end
    elseif type(msg) == "table" then
      local ok2, e = pcall(handle, msg)
      if not ok2 then
        __debug(tostring(e))
        if msg.id ~= nil and msg.id ~= NULL then reply_error(msg.id, -32603, tostring(e)) end
      end
    end
  end
end
