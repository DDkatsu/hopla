#!/usr/bin/env python3
"""BOM 付き・改行 CRLF の Lua ファイルでもゲームが動くかのテスト。

Windows のメモ帳などで「UTF-8 (BOM 付き)」で保存すると、ファイルの先頭に EF BB BF が付く。
Lua はこれを読めないので、Hopla が読む時に取っている。main.lua だけの形と、
project.lua + scenes + scripts + maps の形の両方を --test で動かして確かめる。

使い方: python3 tests/bom_test.py [hopla の実行ファイル]   (Linux は xvfb-run などで画面を用意する)
"""
import os, shutil, subprocess, sys, tempfile

exe = os.path.abspath(sys.argv[1] if len(sys.argv) > 1 else os.path.join(os.path.dirname(__file__), "..", "build", "linux", "hopla"))
BOM = b"\xef\xbb\xbf"

def write(path, text):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, "wb") as f:
        f.write(BOM + text.replace("\n", "\r\n").encode("utf-8"))

def run(game, tmp, name, want):
    out = os.path.join(tmp, "out_" + name)
    spec = os.path.join(tmp, "spec_" + name + ".lua")
    with open(spec, "w", encoding="utf-8") as f:
        f.write("return { seconds = 1, out = %r }\n" % out.replace("\\", "/"))
    subprocess.run([exe, "--test", game, spec], timeout=120, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    if not os.path.exists(os.path.join(out, "done.txt")):
        return "%s: --test が終わらなかった (画面が用意できていない?)" % name
    err = os.path.join(out, "error.txt")
    if os.path.exists(err):
        return "%s: エラーで止まった: %s" % (name, open(err, encoding="utf-8", errors="replace").read()[:300])
    log = open(os.path.join(out, "log.txt"), encoding="utf-8", errors="replace").read()
    if want not in log:
        return "%s: log に %r が無い: %s" % (name, want, log[:300])
    return None

def main():
    tmp = tempfile.mkdtemp(prefix="hopla_bom_")
    fails = []
    try:
        g1 = os.path.join(tmp, "mainonly")
        write(os.path.join(g1, "main.lua"), 'function start() print("main ok") end\nfunction draw() text("hi", 10, 10) end\n')
        fails.append(run(g1, tmp, "mainonly", "main ok"))

        g2 = os.path.join(tmp, "project")
        write(os.path.join(g2, "project.lua"), 'return { title = "BOM", width = 320, height = 240, start = "main" }\n')
        write(os.path.join(g2, "scenes", "main.lua"), 'return {\n  objects = {\n    { name = "P", type = "rect", x = 10, y = 10, w = 20, h = 20, script = "scripts/p.lua" },\n  },\n}\n')
        write(os.path.join(g2, "scripts", "p.lua"), 'function start()\n  map = tilemap{ file = "maps/a.txt", tile = 16, tiles = { ["#"] = { color = "#888888" } }, solid = "#" }\n  print("script ok " .. tostring(is_solid_at(4, 4)))\nend\n')
        write(os.path.join(g2, "maps", "a.txt"), "#..\n...\n")
        fails.append(run(g2, tmp, "project", "script ok true"))
    finally:
        shutil.rmtree(tmp, ignore_errors=True)
    fails = [f for f in fails if f]
    for f in fails: print("FAIL", f)
    print("%d failure(s)" % len(fails))
    sys.exit(1 if fails else 0)

main()
