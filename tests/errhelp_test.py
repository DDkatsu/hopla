#!/usr/bin/env python3
"""エラー解説のテスト。初心者がよく出すエラーを本当に起こして、解説の見出しが合っているかを見る。

使い方: python3 tests/errhelp_test.py [hopla の実行ファイル]   (Linux は xvfb-run などで画面を用意する)

MCP サーバー (hopla --mcp) の run_game で 1 つずつゲームを動かし、出た解説の見出し (英語) を比べる。
一時的な HOME を使い、オプションで言語を英語にしておく。
"""
import json, os, shutil, subprocess, sys, tempfile

exe = os.path.abspath(sys.argv[1] if len(sys.argv) > 1 else os.path.join(os.path.dirname(__file__), "..", "build", "linux", "hopla"))

# (スクリプト, 解説の見出しに入るべき言葉)
CASES = [
    ("function update() local a = score + 1 end", "math with an empty (nil) value"),
    ('function update() local s = "Score: " .. score end', "joined with .."),
    ("function update() if score > 10 then end end", "compared an empty (nil) value"),
    ("function update() player.x = 1 end", '"player" is empty (nil)'),
    ('function update() local p = find("Player") p.x = 1 end', 'No object named "Player"'),
    ("function update() for i, v in ipairs(enemies) do end end", "The table after in is nil"),
    ("function update() for k, v in pairs(nil) do end end", "The table after in is nil"),
    ("function update() local t = {} t.foo() end", 'no function called "foo"'),
    ("function update() goto_scene(1) end", 'no command called "goto_scene"'),
    ("function update() local n = #nothing end", "# on something without a length"),
    ('function update() local x = math.floor("a") end', '"floor" got the wrong kind of value'),
    ("function update() local s = string.rep(nil, 2) end", '"rep" is missing a value'),
    ('function update() local x = ("abc") + 1 end', "+ was used with text"),
    ("function update() local a = {} a[nil] = 1 end", "The table key is nil"),
    ("function update() local x = 1 // 0 end", "Dividing by 0"),
    ('function update() local x = string.format("%d", 1.5) end', "whole number is needed"),
    ('function update() local x = 1 < "2" end', "can't be compared"),
    ("function update() local s = table.concat({1, {}, 3}) end", "table.concat got a table"),
    ("local f = function(n)\n  if n <= 1 then return 1 end\n  return n * f(n - 1)\nend\nfunction update() f(3) end", "local function cannot call itself"),
    ('function update() error("my own stop") end', "Your script stopped with error"),
    ('function update() assert(false, "hp below zero") end', "Your script stopped with error"),
    ('function update() change_scene("nope") end', "A game command reported a problem"),
    ("function update() circle(100, py, 5) end", '"circle" is missing a value'),
    ("function update() local v = utf8.char(-1) end", '"char" is out of range'),
    ('function update() local n = tonumber("12", 99) end', '"tonumber" is out of range'),
    ("function update() local x = tostring() end", '"tostring" is missing a value'),
    ("function update() if x then elif y then end end", "Lua has no elif"),
    ("function update() x = 1 // comment\nend", "// comments do not work"),
    ("function update() local x = [1, 2] end", "made with { }, not [ ]"),
    ("function update() return 1 x = 2 end", "written after return"),
    ("function update() if x > 1 x = 0 end end", "then is missing"),
    ("function update() x += 1 end", "Lua has no +="),
    ("function update() this.x = 1 end", 'Did you mean "self"'),
    ("function update() local n = len({}) end", 'Did you mean "#list"'),
    ("function update() local t = {} t.push(1) end", 'Did you mean "table.insert(list, v)"'),
    ("function update() console.log(1) end", 'Did you mean "print(x)"'),
    ("function update() wait(1) end", 'Did you mean "after(1, function() ... end)"'),
    ("function update() for i in range(10) do end end", 'Did you mean "for i = 1, 10 do"'),
    ("function update() local s = ('a'):toUpperCase() end", 'Did you mean "s:upper()"'),
    ("function update() local o = {} local n = o.count + 1 end", "math with an empty (nil) value | "),
    ("function update() x = a ? 1 : 2 end", "Lua has no ? :"),
    ("function update() if a === b then end end", '"Equal" is written =='),
    ("function update() print(1, 2,) end", "extra comma before )"),
    ("local function f(a, b,) end", "extra comma before )"),
    ("function update() local t = {a: 1} end", "A name should be here"),
    ("function update() for i = 1 to 10 do end end", "This for is written the wrong way"),
    ("function update() for i = 0; i < 10 do end end", "This for is written the wrong way"),
    ("function update() for (i = 1, 10) do end end", "This for is written the wrong way"),
    ("function update() for i = 1..10 do end end", "This for is written the wrong way"),
    ("function update() for i in 10 do end end", "This for is written the wrong way"),
    ("x = 0\nfunction update() while x < 10 do end end", "This loop never ends"),
]

def main():
    home = tempfile.mkdtemp(prefix="hopla_err_")
    try:
        root = os.path.join(home, "Documents", "Hopla")
        os.makedirs(root)
        with open(os.path.join(root, "settings.lua"), "w", encoding="utf-8") as f:
            f.write('return { language = "en" }\n')
        env = dict(os.environ, HOME=home, USERPROFILE=home)
        p = subprocess.Popen([exe, "--mcp"], stdin=subprocess.PIPE, stdout=subprocess.PIPE, env=env)
        seq = [0]
        def req(method, params=None):
            seq[0] += 1
            p.stdin.write((json.dumps({"jsonrpc": "2.0", "id": seq[0], "method": method, "params": params or {}}) + "\n").encode())
            p.stdin.flush()
            line = p.stdout.readline()
            if not line: raise SystemExit("server closed the connection")
            return json.loads(line)
        req("initialize", {"protocolVersion": "2024-11-05", "capabilities": {}, "clientInfo": {"name": "errhelp_test", "version": "1"}})
        fails = 0
        for i, (code, want) in enumerate(CASES):
            name = "err%02d" % i
            d = os.path.join(root, name); os.makedirs(d)
            with open(os.path.join(d, "main.lua"), "w", encoding="utf-8") as f: f.write(code + "\n")
            r = req("tools/call", {"name": "run_game", "arguments": {"project": name, "seconds": 0.3, "include_screenshots": False}})["result"]
            text = "\n".join(c["text"] for c in r["content"] if c["type"] == "text")
            title = next((l for l in text.split("\n") if l.startswith("Explanation for the user")), "(no explanation)")
            title += " | " + " | ".join(l for l in text.split("\n") if "Did you mean" in l)   # 「もしかして」も比べる
            ok = want in title
            if not ok: fails += 1
            print(("ok   " if ok else "FAIL ") + code.split("\n")[0][:60] + ("" if ok else "\n     want: " + want + "\n     got:  " + title))
        p.stdin.close(); p.wait(timeout=10)
        print("%d failure(s)" % fails)
        return 1 if fails else 0
    finally:
        shutil.rmtree(home, ignore_errors=True)

if __name__ == "__main__":
    sys.exit(main())
