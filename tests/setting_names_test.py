#!/usr/bin/env python3
"""config・project.lua の設定の名前を少しまちがえた時 (font_pixcel・Width・touchpad など) に、
画面の下 (と log.txt) に「〜のことですか?」と出るかのテスト。自分で足した項目 (speed など) には何も言わない。

使い方: python3 tests/setting_names_test.py [hopla の実行ファイル]   (Linux は xvfb-run などで画面を用意する)
"""
import os, shutil, subprocess, sys, tempfile

HERE = os.path.dirname(os.path.abspath(__file__))
exe = os.path.abspath(sys.argv[1] if len(sys.argv) > 1 else os.path.join(HERE, "..", "build", "linux", "hopla"))

def run(tmp, name, files):
    game = os.path.join(tmp, name)
    for rel, body in files.items():
        os.makedirs(os.path.dirname(os.path.join(game, rel)), exist_ok=True)
        open(os.path.join(game, rel), "w", encoding="utf-8").write(body)
    out = os.path.join(tmp, "out_" + name).replace("\\", "/")
    sp = os.path.join(tmp, "spec_" + name + ".lua")
    open(sp, "w", encoding="utf-8").write("return { seconds = 0.2, out = %r }\n" % out)
    subprocess.run([exe, "--test", game, sp], timeout=120, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    if not os.path.exists(os.path.join(out, "done.txt")):
        raise SystemExit("FAIL %s: 動かなかった (画面が用意できていない?)" % name)
    log = os.path.join(out, "log.txt")
    return open(log, encoding="utf-8").read() if os.path.exists(log) else ""

def has(log, *words):   # 1 行に全部の言葉がある (画面の言語によらず。名前は「」か "" で囲まれる)
    q = lambda w: w if w == "project.lua" else None
    for line in log.splitlines():
        if all((w in line) if q(w) else ("「%s」" % w in line or '"%s"' % w in line) for w in words): return True
    return False

def main():
    tmp = tempfile.mkdtemp(prefix="hopla_setnames_")
    fails = []
    try:
        log = run(tmp, "config", {"main.lua": 'config = { Width = 400, height = 300, font_pixcel = 8, touchpad = "on", titel = "x", speed = 3, my_color = "red", fp = 1 }\nfunction draw() end\n'})
        print(log.strip())
        for bad, good in (("Width", "width"), ("font_pixcel", "font_pixel"), ("touchpad", "touch_pad"), ("titel", "title")):
            if not has(log, bad, good): fails.append("config の %s で %s の案内が出ない" % (bad, good))
        for mine in ("speed", "my_color", "fp"):
            if has(log, mine): fails.append("自分で足した %s に注意が出た" % mine)
        log = run(tmp, "project", {"project.lua": 'return { title = "t", width = 400, height = 300, backgrund = "#000000", start = "main", level_max = 5 }\n',
                                   "scenes/main.lua": "return { objects = {} }\n"})
        print(log.strip())
        if not has(log, "project.lua", "backgrund", "background"): fails.append("project.lua の backgrund で案内が出ない")
        if "level_max" in log: fails.append("project.lua の自分の項目 level_max に注意が出た")
        log = run(tmp, "ok", {"main.lua": 'config = { width = 400, height = 300, title = "ok", font_pixel = 8, font_base = { ["a.ttf"] = 64 } }\nfunction draw() end\n'})
        if log.strip(): fails.append("正しい名前だけなのに注意が出た: " + log[:200])
    finally:
        shutil.rmtree(tmp, ignore_errors=True)
    for f in fails: print("FAIL", f)
    print("%d failure(s)" % len(fails))
    sys.exit(1 if fails else 0)

main()
