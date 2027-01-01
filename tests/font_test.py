#!/usr/bin/env python3
"""ドットフォント (config.font_pixel) と、text の 7 番目でフォントを選ぶテスト。

- font_pixel = 8 で、em 8 ドットのフォントを 64 (8 の倍数) で描くと、にじまず 2 色だけ・ドットが 8×8 の四角になる
- font_pixel が無いと、なめらかに伸び縮みするので にじむ (前と同じ)
- text(s, x, y, size, color, nil, "fonts/other.ttf") と text_width(s, size, "fonts/other.ttf") で別のフォントになる
- font_pixel = { ["fonts/dot.ttf"] = 8 } (表) で、そのファイルだけドットの字になる
- 無いフォントを渡すと、分かる言葉のエラーになる

使い方: python3 tests/font_test.py [hopla の実行ファイル]   (Linux は xvfb-run などで画面を用意する)
"""
import os, shutil, subprocess, sys, tempfile

HERE = os.path.dirname(os.path.abspath(__file__))
exe = os.path.abspath(sys.argv[1] if len(sys.argv) > 1 else os.path.join(HERE, "..", "build", "linux", "hopla"))
src = open(os.path.join(HERE, "shake_begin3d_test.py"), encoding="utf-8").read()
ns = {}; exec(compile(src[:src.index("def boxes")], "png", "exec"), ns)
read_png = ns["read_png"]
OTHER = os.path.join(HERE, "..", "assets", "fonts", "BIZUDPGothic-Regular.ttf")

def run(tmp, name, main, pixel_font=True):
    game = os.path.join(tmp, name); os.makedirs(os.path.join(game, "fonts"))
    if pixel_font: shutil.copy(os.path.join(HERE, "data", "pixel-test.ttf"), os.path.join(game, "font.ttf"))
    shutil.copy(OTHER, os.path.join(game, "fonts", "other.ttf"))
    shutil.copy(os.path.join(HERE, "data", "pixel-test.ttf"), os.path.join(game, "fonts", "dot.ttf"))
    open(os.path.join(game, "main.lua"), "w", encoding="utf-8").write(main)
    out = os.path.join(tmp, "out_" + name).replace("\\", "/")
    spec = os.path.join(tmp, "spec_" + name + ".lua")
    open(spec, "w", encoding="utf-8").write("return { seconds = 0.2, out = %r }\n" % out)
    subprocess.run([exe, "--test", game, spec], timeout=120, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    if not os.path.exists(os.path.join(out, "done.txt")):
        raise SystemExit("FAIL %s: 動かなかった (画面が用意できていない?)" % name)
    err = os.path.join(out, "error.txt")
    log = open(os.path.join(out, "log.txt"), encoding="utf-8").read() if os.path.exists(os.path.join(out, "log.txt")) else ""
    return out, (open(err, encoding="utf-8").read() if os.path.exists(err) else ""), log

def colors_in(path, x0, y0, x1, y1):
    w, h, rows, bpp = read_png(path)
    return {tuple(rows[y][x * bpp:x * bpp + 3]) for y in range(y0, y1) for x in range(x0, x1)}, (w, h, rows, bpp)

HEAD = 'config = { width = 400, height = 300, background = "#000000"%s }\n'
DRAW = 'function draw() text("H", 16, 16, 64, "#FFFFFF") end\n'

def main():
    tmp = tempfile.mkdtemp(prefix="hopla_font_")
    fails = []
    try:
        out, err, _ = run(tmp, "pixel", HEAD % ", font_pixel = 8" + DRAW)
        if err: fails.append("font_pixel でエラー: " + err[:200])
        cs, (w, h, rows, bpp) = colors_in(os.path.join(out, "shot1.png"), 10, 10, 100, 100)
        print("font_pixel = 8: 色 %d 種類" % len(cs))
        if len(cs) != 2: fails.append("font_pixel = 8 で 64 の字がにじんでいる (色が %d 種類)" % len(cs))
        # H の左の縦棒: 白の点の x の範囲が 8 の倍数の幅
        xs = [x for x in range(10, 100) if rows[50][x * bpp] > 128]
        print("H の 50 行目の白: %s" % (xs[:1] + xs[-1:]))
        if not xs or (xs[-1] - xs[0] + 1) != 40: fails.append("H の横幅が 5 ドット × 8 = 40 点でない: %s" % (xs[:1] + xs[-1:]))

        out, err, _ = run(tmp, "smooth", HEAD % "" + DRAW)
        cs, _ = colors_in(os.path.join(out, "shot1.png"), 10, 10, 100, 100)
        print("font_pixel なし: 色 %d 種類" % len(cs))
        if len(cs) <= 2: fails.append("font_pixel なしでも にじまない (比べる元がおかしい)")

        main_other = HEAD % ", font_pixel = 8" + '''function draw()
  text("H", 16, 16, 64, "#FFFFFF")
  text("H", 16, 150, 64, "#FFFFFF", nil, "fonts/other.ttf")
  if not shown then shown = true; print("w " .. text_width("HHH", 64) .. " " .. text_width("HHH", 64, "fonts/other.ttf")) end
end
'''
        out, err, log = run(tmp, "other", main_other)
        if err: fails.append("text の 7 番目でエラー: " + err[:200])
        cs, _ = colors_in(os.path.join(out, "shot1.png"), 10, 140, 100, 230)
        print("fonts/other.ttf: 色 %d 種類 / %s" % (len(cs), log.strip().splitlines()[-1:] if log else ""))
        if len(cs) <= 2: fails.append("text の 7 番目のフォント (ドットでない) がなめらかに描かれていない")
        ws = [l.split("] ", 1)[-1] for l in log.splitlines() if "] w " in l or l.startswith("w ")]
        if not ws or ws[0].split()[1] != "168.0" or ws[0].split()[1] == ws[0].split()[2]: fails.append("text_width の 3 番目でフォントの幅が変わらない: %s" % ws)

        # 表で書くと、font.ttf 以外のファイルもドットの字になる (エディタのシーンの表示も同じ読み方)
        out, err, _ = run(tmp, "table", HEAD % ', font_pixel = { ["fonts/dot.ttf"] = 8 }' + 'function draw() text("H", 16, 16, 64, "#FFFFFF", nil, "fonts/dot.ttf") end\n', pixel_font=False)
        if err: fails.append("font_pixel の表でエラー: " + err[:200])
        cs, _ = colors_in(os.path.join(out, "shot1.png"), 10, 10, 100, 100)
        print("font_pixel の表 (fonts/dot.ttf): 色 %d 種類" % len(cs))
        if len(cs) != 2: fails.append("font_pixel の表で fonts/dot.ttf がにじんでいる (色が %d 種類)" % len(cs))

        out, err, _ = run(tmp, "missing", HEAD % "" + 'function draw() text("A", 0, 0, 20, "white", nil, "fonts/nai.ttf") end\n')
        print("無いフォント: %s" % err.strip().splitlines()[:1])
        if "fonts/nai.ttf" not in err or "main.lua:2" not in err: fails.append("無いフォントのエラーが分かりにくい: %s" % err[:200])
    finally:
        shutil.rmtree(tmp, ignore_errors=True)
    for f in fails: print("FAIL", f)
    print("%d failure(s)" % len(fails))
    sys.exit(1 if fails else 0)

main()
