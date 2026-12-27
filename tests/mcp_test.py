#!/usr/bin/env python3
# MCP サーバー (hopla --mcp) の動作確認
#   python3 tests/mcp_test.py <hopla の実行ファイル>
# ドキュメント/Hopla に一時的なプロジェクトを作り、ツールを一通り呼んで、最後に消す。
# run_game は画面 (OpenGL) が要るので、Linux では Xvfb などの上で動かす。
import base64, json, os, re, shutil, subprocess, sys

exe = os.path.abspath(sys.argv[1] if len(sys.argv) > 1 else "build/linux/hopla")
p = subprocess.Popen([exe, "--mcp"], stdin=subprocess.PIPE, stdout=subprocess.PIPE)
seq = 0
failed = 0

def req(method, params=None):
    global seq
    seq += 1
    p.stdin.write((json.dumps({"jsonrpc": "2.0", "id": seq, "method": method, "params": params or {}}) + "\n").encode())
    p.stdin.flush()
    line = p.stdout.readline()
    if not line:
        raise SystemExit("server closed the connection")
    d = json.loads(line)
    assert d.get("id") == seq, d
    return d

def call(tool, **args):
    r = req("tools/call", {"name": tool, "arguments": args})["result"]
    text = "\n".join(c["text"] for c in r["content"] if c["type"] == "text")
    images = [base64.b64decode(c["data"]) for c in r["content"] if c["type"] == "image"]
    return text, images, bool(r.get("isError"))

def check(ok, what, detail=""):
    global failed
    print(("ok   " if ok else "FAIL ") + what)
    if not ok:
        failed += 1
        if detail: print("     " + detail.replace("\n", "\n     "))

init = req("initialize", {"protocolVersion": "2025-06-18", "capabilities": {}, "clientInfo": {"name": "test", "version": "1"}})["result"]
check(init["serverInfo"]["name"] == "hopla", "initialize")
p.stdin.write(b'{"jsonrpc":"2.0","method":"notifications/initialized"}\n'); p.stdin.flush()
check(req("ping")["result"] == {}, "ping")
tools = [t["name"] for t in req("tools/list")["result"]["tools"]]
check(len(tools) >= 14 and "run_game" in tools, "tools/list", str(tools))
check("error" in req("nope/method"), "unknown method -> error")

text, _, _ = call("hopla_guide")
check("Command reference" in text and "tween" in text, "hopla_guide")

name = "mcp-test-%d" % os.getpid()
text, _, err = call("create_project", name=name, title="テスト", background="#101820")
check(not err and "Created" in text, "create_project", text)
pdir = text.split(" at ")[1].split(" (")[0]

try:
    text, _, err = call("write_file", project=name, path="scenes/main.lua", content='''-- Hopla scene
return {
  objects = {
    { name = "Game", type = "rect", x = 0, y = 0, w = 10, h = 10, color = "#00000000", script = "scripts/game.lua", visible = true },
    { name = "Hero", type = "image", x = 100, y = 300, w = 64, h = 64, image = "images/hero.png", script = "scripts/hero.lua", visible = true },
    { name = "Score", type = "text", x = 20, y = 20, w = 300, h = 40, text = "スコア 0", size = 36, color = "#FFFFFF", visible = true },
  },
}
''')
    check("script file not found yet" in text, "write_file scene (warns about missing script)", text)
    text, imgs, err = call("make_pixel_art", project=name, path="images/hero.png", palette={"k": "#1F2D33", "c": "#0092B8", "w": "white"},
                           rows=["..kkkk..", ".kcccck.", "kcwccwck", "kcccccck", "kcccccck", ".kcccck.", "..k..k..", "..k..k.."])
    check(not err and imgs and imgs[0][:4] == b"\x89PNG", "make_pixel_art", text)
    text, _, err = call("write_file", project=name, path="scripts/hero.lua", content='''local speed = 300
function update(dt)
  if key("right") then self.x = self.x + speed * dt end
  if key_pressed("space") then _G.score = (_G.score or 0) + 1; print("jump", _G.score); sound("sounds/jump.wav") end
  find("Score").text = "スコア " .. (_G.score or 0)
end
''')
    check("Lua check: OK" in text, "write_file script", text)
    text, _, err = call("write_file", project=name, path="scripts/game.lua", content='function draw()\n  rect(400, 600, 32, 32, "#0092B8")\nend\nfunction on_click() print("clicked") end\n')
    text, _, err = call("make_sound", project=name, path="sounds/jump.wav", kind="jump")
    check(not err and os.path.getsize(os.path.join(pdir, "sounds", "jump.wav")) > 1000, "make_sound", text)
    text, _, err = call("check_project", project=name)
    check(text.startswith("OK"), "check_project", text)
    text, _, err = call("list_files", project=name)
    check("scripts/hero.lua" in text, "list_files", text)
    text, _, err = call("read_file", project=name, path="scripts/hero.lua")
    check("local speed = 300" in text, "read_file")

    text, imgs, err = call("run_game", project=name, seconds=2,
                           input=[{"at": 0.2, "key": "right", "hold": 1.0}, {"at": 0.5, "key": "space"}, {"at": 1.0, "key": "space"}, {"at": 1.5, "x": 5, "y": 5}],
                           screenshots=[0.5], probe="return {score=_G.score, x=math.floor(find('Hero').x)}")
    check("No errors" in text and "score=2" in text and "x=400" in text and "clicked" in text, "run_game (input, probe, print)", text)
    check(len(imgs) == 2 and all(i[:4] == b"\x89PNG" for i in imgs), "run_game screenshots", "%d images" % len(imgs))

    # これまでに直した不具合が戻っていないか (セーブの math.huge・名前の大文字・打ちまちがいの「もしかして」)
    probe = """
local nm = (config and config.title) or (__project and __project.title) or "game"
save("bt", math.huge); save("tb", { t = -math.huge })
local t = load("return " .. (__save_read(nm) or "nil"), "=s", "t", {})()
local ok1, e1 = pcall(screen_effect, "vignete")
local ok2 = pcall(screen_effect, "CRT"); screen_effect("none")
local ok3 = pcall(background_effect, "Swirl"); background_effect("none")
local ok4 = pcall(tween, find("Hero"), { scale = 1 }, 0.1, "Bounce")
local ok5, e5 = pcall(tween, find("Hero"), { scale = 1 }, 0.1, "bonce")
local ok6 = pcall(mouse, "Left")
return { huge = type(t) == "table" and t.bt == math.huge and t.tb.t == -math.huge,
  fxtypo = not ok1 and tostring(e1):find("vignette", 1, true) ~= nil, fxcase = ok2 and ok3,
  ease = ok4 and not ok5 and tostring(e5):find("bounce", 1, true) ~= nil, mousecase = ok6 }
"""
    text, _, err = call("run_game", project=name, seconds=0.5, include_screenshots=False, probe=probe)
    for k in ("huge", "fxtypo", "fxcase", "ease", "mousecase"):
        check(("%s=true" % k) in text, "regression: " + k, text)

    text, _, err = call("edit_file", project=name, path="scripts/game.lua", old_text='print("clicked")', new_text='print(nothing.x)')
    check("Lua check: OK" in text, "edit_file")
    text, _, err = call("run_game", project=name, seconds=1, input=[{"at": 0.2, "x": 5, "y": 5}], include_screenshots=False)
    check(err and "ERROR" in text and "scripts/game.lua" in text and "line 4" in text, "run_game reports a runtime error with explanation", text)

    text, _, err = call("edit_file", project=name, path="scripts/game.lua", old_text="function draw()", new_text="function draw(")
    check("Syntax error" in text, "syntax error is reported on write", text)

    # Claude が新しく作ったファイルは予備を残さない
    call("write_file", project=name, path="scripts/new.lua", content="-- a\n")
    text, _, err = call("write_file", project=name, path="scripts/new.lua", content="-- b\n")
    check("kept in" not in text, "no backup for a file Claude created", text)
    call("delete_file", project=name, path="scripts/new.lua")
    # 書きかえ・削除の前の中身が ドキュメント/Hopla/rescue に残る (Claude が触る前に戻せるように)
    with open(os.path.join(pdir, "scripts", "tmp.lua"), "w", encoding="utf-8") as f: f.write("-- first\n")   # 人が書いたファイル
    text, _, err = call("write_file", project=name, path="scripts/tmp.lua", content="-- second\n")
    m = re.search(r"kept in (.+?)\.(\s|$)", text); kept = m.group(1) if m else ""
    check(kept and os.path.isfile(kept) and open(kept, encoding="utf-8").read() == "-- first\n", "write_file keeps the version before the first change", text)
    text, _, err = call("write_file", project=name, path="scripts/tmp.lua", content="-- third\n")
    check("kept in" not in text, "only the first change in a session is backed up", text)
    text, _, err = call("delete_file", project=name, path="scripts/tmp.lua")
    m = re.search(r"kept in (.+?)\)", text); kept2 = m.group(1) if m else ""
    check(kept2 and os.path.isfile(kept2) and open(kept2, encoding="utf-8").read() == "-- third\n", "delete_file keeps a copy", text)
    for k in (kept, kept2):
        if k and os.path.isfile(k): os.remove(k)

    text, _, err = call("read_file", project=name, path="../secret.txt")
    check(err, "path outside the project is refused")
finally:
    p.stdin.close()
    p.wait(timeout=10)
    shutil.rmtree(pdir, ignore_errors=True)
    rdir = os.path.join(os.path.dirname(pdir), "rescue")   # このテストが残した予備を片づける
    if os.path.isdir(rdir):
        for f in os.listdir(rdir):
            if f.startswith(os.path.basename(pdir) + "_"): os.remove(os.path.join(rdir, f))

print("\n%d failure(s)" % failed)
sys.exit(1 if failed else 0)
