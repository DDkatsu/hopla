#!/usr/bin/env python3
"""begin_3d の ortho (平行投影)・flat (影なしの塗り)・outline (同じ太さの輪郭線) と、
--test の画面写真に screen_effect がかかっているかのテスト。

使い方: python3 tests/three_view_test.py [hopla の実行ファイル]   (Linux は xvfb-run などで画面を用意する)
"""
import os, shutil, subprocess, sys, tempfile

exe = os.path.abspath(sys.argv[1] if len(sys.argv) > 1 else os.path.join(os.path.dirname(__file__), "..", "build", "linux", "hopla"))

# shake_begin3d_test.py の read_png を使う (読み込むと main() が動くので、関数だけ取り出す)
src = open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "shake_begin3d_test.py"), encoding="utf-8").read()
ns = {}
exec(compile(src[:src.index("def boxes")], "png", "exec"), ns)
read_png = ns["read_png"]

HEAD = 'config = { width = 400, height = 300, background = "#808080" }\n'
GAMES = {
    # 手前と奥に同じ大きさの箱。平行投影なら画面でも同じ高さ
    "ortho": HEAD + '''function draw()
  begin_3d{ x = 0, y = 0, z = 20, ortho = 12, far = 100 }
  cube(-3, 0, 8, 2, 2, 2, "#FF0000"); cube(3, 0, -30, 2, 2, 2, "#00FF00")
  end_3d()
end''',
    "persp": HEAD + '''function draw()
  begin_3d{ x = 0, y = 0, z = 20, fov = 40, far = 100 }
  cube(-3, 0, 8, 2, 2, 2, "#FF0000"); cube(3, 0, -30, 2, 2, 2, "#00FF00")
  end_3d()
end''',
    # 斜めから見た箱。flat なら面の色がそのまま、outline で青い線 (太さ 3)
    "outline": HEAD + '''function draw()
  begin_3d{ x = 6, y = 5, z = 6, look_x = 0, look_y = 0, look_z = 0, ortho = 6, flat = true, outline = 3, outline_color = "#0000FF" }
  cube(0, 0, 0, 2, 2, 2, "#FF0000")
  end_3d()
end''',
    "shaded": HEAD + '''function draw()
  begin_3d{ x = 6, y = 5, z = 6, look_x = 0, look_y = 0, look_z = 0, ortho = 6 }
  cube(0, 0, 0, 2, 2, 2, "#FF0000")
  end_3d()
end''',
    # 画面の写真は screen_effect をかけたあと (invert なら赤 → 水色)
    "effect": 'config = { width = 400, height = 300, background = "#FF0000" }\nscreen_effect("invert")\nfunction draw() end',
}

def run(tmp, name):
    game = os.path.join(tmp, name); os.makedirs(game)
    open(os.path.join(game, "main.lua"), "w", encoding="utf-8").write(GAMES[name] + "\n")
    out = os.path.join(tmp, "out_" + name).replace("\\", "/")
    spec = os.path.join(tmp, "spec_" + name + ".lua")
    open(spec, "w", encoding="utf-8").write("return { seconds = 0.3, shots = { 0.2 }, out = %r }\n" % out)
    subprocess.run([exe, "--test", game, spec], timeout=120, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    if os.path.exists(os.path.join(out, "error.txt")):
        raise SystemExit("FAIL %s: エラー: %s" % (name, open(os.path.join(out, "error.txt"), encoding="utf-8").read()[:300]))
    if not os.path.exists(os.path.join(out, "shot1.png")):
        raise SystemExit("FAIL %s: 画面写真ができなかった (画面が用意できていない?)" % name)
    w, h, rows, bpp = read_png(os.path.join(out, "shot1.png"))
    return w, h, lambda x, y: tuple(rows[y][x * bpp:x * bpp + 3])

def height_of(px, w, h, test):
    ys = [y for y in range(h) for x in range(0, w, 2) if test(px(x, y))]
    return (max(ys) - min(ys) + 1) if ys else 0

def main():
    tmp = tempfile.mkdtemp(prefix="hopla_view3d_")
    fails = []
    red = lambda c: c[0] > 150 and c[1] < 90 and c[2] < 90
    green = lambda c: c[1] > 150 and c[0] < 90 and c[2] < 90
    try:
        w, h, px = run(tmp, "ortho")
        a, b = height_of(px, w, h, red), height_of(px, w, h, green)
        print("ortho: 手前 %d 点 / 奥 %d 点" % (a, b))
        if a == 0 or abs(a - b) > 1: fails.append("ortho で手前と奥の箱の高さが違う: %d と %d" % (a, b))
        if a and abs(a - 300 * 2 / 12) > 3: fails.append("ortho = 12 で 2m の箱が画面の 1/6 にならない: %d 点" % a)
        w, h, px = run(tmp, "persp")
        a, b = height_of(px, w, h, red), height_of(px, w, h, green)
        print("fov 40: 手前 %d 点 / 奥 %d 点" % (a, b))
        if not (a > b * 1.5): fails.append("ふつうの投影で奥の箱が小さく見えない: %d と %d" % (a, b))

        w, h, px = run(tmp, "outline")
        reds = [px(x, y) for y in range(h) for x in range(w) if red(px(x, y))]
        exact = sum(1 for c in reds if c == (255, 0, 0))
        print("flat: 赤の画素 %d のうち 色そのまま %d" % (len(reds), exact))
        if not reds or exact < len(reds) * 0.98: fails.append("flat = true なのに面が暗くなっている (%d / %d)" % (exact, len(reds)))
        # 真ん中の行を左から見て、背景 → 青 (輪郭) → 赤 の順で、青が 3 点前後
        y = h // 2; row = [px(x, y) for x in range(w)]
        first = next((x for x, c in enumerate(row) if c != (128, 128, 128)), None)
        blue = 0
        if first is not None:
            x = first
            while x < w and row[x][2] > 150 and row[x][0] < 90: blue += 1; x += 1
            after = row[x] if x < w else None
        print("outline: 左のふちの青 %d 点、その次 %s" % (blue, after if first is not None else None))
        if not (2 <= blue <= 4) or not after or not red(after): fails.append("outline = 3 の線が 3 点前後の青になっていない: %d 点 (次 %s)" % (blue, after if first is not None else None))
        # 箱の角 (面の折れ目) にも線: 赤の中に青が入っている
        inner = sum(1 for yy in range(h) for xx in range(w) if px(xx, yy)[2] > 150 and px(xx, yy)[0] < 90)
        w2, h2, px2 = run(tmp, "shaded")
        shaded = [px2(x, y) for y in range(h2) for x in range(w2) if red(px2(x, y))]
        if shaded and sum(1 for c in shaded if c == (255, 0, 0)) > len(shaded) * 0.5: fails.append("flat なしでも面の明るさが変わっていない (比べる元がおかしい)")
        if sum(1 for yy in range(h2) for xx in range(w2) if px2(xx, yy)[2] > 150 and px2(xx, yy)[0] < 90): fails.append("outline なしで青い線が出ている")
        print("outline: 青の画素 %d" % inner)

        w, h, px = run(tmp, "effect")
        c = px(w // 2, h // 2)
        print("screen_effect invert の写真: %s" % (c,))
        if not (c[0] < 40 and c[1] > 215 and c[2] > 215): fails.append("画面写真に screen_effect がかかっていない: %s (水色のはず)" % (c,))
    finally:
        shutil.rmtree(tmp, ignore_errors=True)
    for f in fails: print("FAIL", f)
    print("%d failure(s)" % len(fails))
    sys.exit(1 if fails else 0)

main()
