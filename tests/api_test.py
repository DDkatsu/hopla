#!/usr/bin/env python3
"""Lua の命令の総当たりテスト (窓なしの --test で動かす)。

使い方: python3 tests/api_test.py [hopla の実行ファイル]   (Linux は xvfb-run などで画面を用意する)

確かめること:
  1. 全部の命令を、値なし・nil・表・文字・物 などのおかしな値で呼んでも、
     エンジンの中の行 (hopla:…) で止まらない (呼んだ人の行を指す、分かるエラーになる)。
     ゲームもそのあと止まらない (覚えておいてあとで呼ぶ値の確かめ忘れを見つける)。
  2. 省ける値を省いた書き方が動く (text("Score", 10, 10) など。前に止まっていたもの)。
  3. 値が足りない時の番号が 1 番目から数えたものになる。
"""
import os, shutil, sys, tempfile, subprocess

exe = sys.argv[1] if len(sys.argv) > 1 else os.path.join(os.path.dirname(__file__), "..", "build", "linux", "hopla")
exe = os.path.abspath(exe)

GAME = r'''
local OUT = [==[@OUT@]==]
local skip = { quit=1, change_scene=1, restart=1, mouse_lock=1, mouse_unlock=1, net_join=1, net_leave=1,
  error=1, assert=1, draw=1, update=1, dofile=1, require=1, load=1, loadfile=1, collectgarbage=1, print=1,
  select=1, setmetatable=1, rawset=1, rawget=1, rawequal=1, rawlen=1, next=1, pairs=1, ipairs=1, type=1,
  tostring=1, tonumber=1, pcall=1, xpcall=1, getmetatable=1, unpack=1, warn=1, load_scene=1,
  delete_save=1, save=1 }
local lines, frames = {}, 0
local function put(s) lines[#lines + 1] = s end
local function O() return { name = "T", type = "rect", x = 10, y = 10, w = 20, h = 20 } end
local function check(label, f, want)   -- want: nil なら成功すること、文字ならエラーにその言葉が入ること
  local ok, e = pcall(f)
  if want == nil then
    if not ok then put("FAIL " .. label .. " | " .. tostring(e)) end
  elseif ok or not tostring(e):find(want, 1, true) then
    put("FAIL " .. label .. " | want '" .. want .. "' got " .. tostring(e))
  end
end
local function fuzz()
  local names = {}
  for k, v in pairs(_G) do
    if type(v) == "function" and not skip[k] and not k:match("^__") and not k:match("^on_") then names[#names + 1] = k end
  end
  table.sort(names)
  local sets = { {}, { nil, nil, nil }, { {}, {}, {} }, { "x", "y", "z" }, { O(), nil, nil }, { O(), "x", "y" },
    { O(), {}, {} }, { O(), O(), "z" }, { O(), O(), {} }, { 1, 2, {} }, { 1, "a", 3 }, { O(), 1, "q" }, { "red", {}, 1 } }
  local n = 0
  for _, k in ipairs(names) do
    for _, a in ipairs(sets) do
      local ok, e = pcall(_G[k], table.unpack(a, 1, 3))
      n = n + 1
      if not ok and type(e) == "string" and e:match("^hopla:") then put("FAIL fuzz " .. k .. " | " .. e:gsub("\n.*", "")) end
    end
  end
  put("calls " .. n)
end
function draw()
  frames = frames + 1
  if frames == 1 then
    -- 省ける値を省いた書き方
    check("text 3", function() text("Score", 10, 10) end)
    check("text 4", function() text("Score", 10, 10, 20) end)
    check("text num", function() text(123, 10, 40) end)
    check("text_width 1", function() assert(text_width("abc") > 0) end)
    check("text_width 2", function() assert(text_width("abc", 20) == text_width("abc")) end)
    -- 値が足りない時は 1 番目から数えた番号
    check("circle nil", function() circle(nil, nil, nil) end, "#1 to 'circle'")
    check("hit_circle nil", function() hit_circle(nil, nil, 10, nil, nil, 10) end, "#1 to 'hit_circle'")
    check("triangle nil", function() triangle(1, 2, nil, 4, 5, nil) end, "#3 to 'triangle'")
    -- リストの道具・あとで呼ぶ関数
    check("contains nil", function() contains(nil, 1) end, "table expected")
    check("shuffle ok", function() assert(#shuffle({ 1, 2, 3 }) == 3) end)
    check("remove name", function() remove("Coin") end, "remove")
    check("dissolve fn", function() dissolve(O(), 1, "remove") end, "function expected")
    check("json 2", function() assert(json_encode({ 1, 2 }, {}) == "[1,2]") end)
    check("save cycle", function() local c = {}; c.me = c; save("cyc", c) end, "main.lua:")
    check("save load", function() save("v", { 1, { a = "x\n" }, b = 1 / 0 }); local v = load_save("v"); assert(v[2].a == "x\n" and v.b == math.huge) end)
    fuzz()
  elseif frames == 90 then   -- 覚えておいた値で、あとから止まらないか
    put("end")
    local f = io.open(OUT, "w"); f:write(table.concat(lines, "\n")); f:close()
  end
end
'''

def main():
    tmp = tempfile.mkdtemp(prefix="hopla_api_")
    try:
        game = os.path.join(tmp, "game"); os.makedirs(game)
        res = os.path.join(tmp, "res.txt").replace("\\", "/")
        out = os.path.join(tmp, "out").replace("\\", "/")
        with open(os.path.join(game, "main.lua"), "w", encoding="utf-8") as f:
            f.write(GAME.replace("@OUT@", res))
        spec = os.path.join(tmp, "spec.lua")
        with open(spec, "w", encoding="utf-8") as f:
            f.write("return {seconds=2,out=[==[%s]==]}\n" % out)
        env = dict(os.environ, HOME=tmp, USERPROFILE=tmp)
        subprocess.run([exe, "--test", game, spec], env=env, timeout=120,
                       stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        fails = []
        if not os.path.exists(os.path.join(out, "done.txt")): fails.append("the game did not finish (no done.txt)")
        err = os.path.join(out, "error.txt")
        if os.path.exists(err):
            fails.append("the game stopped with an error: " + open(err, encoding="utf-8", errors="replace").read().split("\n")[0])
        text = open(res, encoding="utf-8").read() if os.path.exists(res) else ""
        if "end" not in text.split("\n"): fails.append("no result file")
        fails += [l for l in text.split("\n") if l.startswith("FAIL")]
        calls = [l for l in text.split("\n") if l.startswith("calls ")]
        print(calls[0] if calls else "calls ?")
        for f in fails: print(f)
        print("%d failure(s)" % len(fails))
        return 1 if fails else 0
    finally:
        shutil.rmtree(tmp, ignore_errors=True)

if __name__ == "__main__":
    sys.exit(main())
