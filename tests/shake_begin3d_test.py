#!/usr/bin/env python3
"""shake() と begin_3d〜end_3d を一緒に使っても、3D の世界が飛ばず、揺れのあとに 2D も 3D もずれないかのテスト。

前は揺れの移動 (画面の点の数) が 3D の頂点にもかかって世界が数メートル飛び、
rlPopMatrix の戻し先も変わって、揺れが終わってもずれたままだった。
update で shake(10, 0.1) を何度か呼び、draw で 3D の赤い箱と 2D の緑の rect_line を描いて、
揺れている間 (0.5 秒、揺れの幅までのずれは正しい) と揺れのあと (2 秒) の画面写真で、赤と緑のある場所を確かめる。

使い方: python3 tests/shake_begin3d_test.py [hopla の実行ファイル]   (Linux は xvfb-run などで画面を用意する)
"""
import os, shutil, struct, subprocess, sys, tempfile, zlib

exe = os.path.abspath(sys.argv[1] if len(sys.argv) > 1 else os.path.join(os.path.dirname(__file__), "..", "build", "linux", "hopla"))

GAME = r'''
config = { width = 400, height = 300, background = "#000000" }
local n = 0
function update(dt)
  n = n + 1
  if SHAKE and time() < 1 and n % 5 == 0 then shake(10, 0.1) end
end
function draw()
  begin_3d{ x = 0, y = 0, z = 10, fov = 60, sky = { "#000000" } }
  cube(0, 0, 0, 2, 2, 2, "#FF0000")
  end_3d()
  rect_line(100, 50, 200, 200, "#00FF00")
end
'''

def read_png(path):
    data = open(path, "rb").read()
    pos, w, h, ctype, idat = 8, 0, 0, 0, b""
    while pos < len(data):
        ln, = struct.unpack(">I", data[pos:pos + 4]); kind = data[pos + 4:pos + 8]; body = data[pos + 8:pos + 8 + ln]
        if kind == b"IHDR": w, h, _, ctype = struct.unpack(">IIBB", body[:10])
        elif kind == b"IDAT": idat += body
        pos += 12 + ln
    bpp = 4 if ctype == 6 else 3
    raw = zlib.decompress(idat); stride = w * bpp
    rows, prev, i = [], bytearray(stride), 0
    for _ in range(h):
        f = raw[i]; line = bytearray(raw[i + 1:i + 1 + stride]); i += 1 + stride
        for x in range(stride):
            a = line[x - bpp] if x >= bpp else 0; b = prev[x]; c = prev[x - bpp] if x >= bpp else 0
            if f == 1: line[x] = (line[x] + a) & 255
            elif f == 2: line[x] = (line[x] + b) & 255
            elif f == 3: line[x] = (line[x] + (a + b) // 2) & 255
            elif f == 4:
                p = a + b - c; pa, pb, pc = abs(p - a), abs(p - b), abs(p - c)
                line[x] = (line[x] + (a if pa <= pb and pa <= pc else (b if pb <= pc else c))) & 255
        rows.append(line); prev = line
    return w, h, rows, bpp

def boxes(path):
    """赤 (3D の箱) と 緑 (2D の枠) の画素の範囲 (左, 上, 右, 下)"""
    w, h, rows, bpp = read_png(path)
    red, green = [w, h, -1, -1], [w, h, -1, -1]
    for y in range(h):
        r = rows[y]
        for x in range(w):
            R, G, B = r[x * bpp], r[x * bpp + 1], r[x * bpp + 2]
            t = red if (R > 150 and G < 80 and B < 80) else green if (G > 150 and R < 80 and B < 80) else None
            if t: t[0] = min(t[0], x); t[1] = min(t[1], y); t[2] = max(t[2], x); t[3] = max(t[3], y)
    return red, green

def run(tmp, name, shake):
    game = os.path.join(tmp, name); os.makedirs(game)
    open(os.path.join(game, "main.lua"), "w", encoding="utf-8").write(("SHAKE = %s\n" % ("true" if shake else "false")) + GAME)
    out = os.path.join(tmp, "out_" + name).replace("\\", "/")
    spec = os.path.join(tmp, "spec_" + name + ".lua")
    open(spec, "w", encoding="utf-8").write("return { seconds = 2.1, shots = { 0.5, 2.0 }, out = %r }\n" % out)
    subprocess.run([exe, "--test", game, spec], timeout=120, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    if not os.path.exists(os.path.join(out, "shot2.png")):
        raise SystemExit("FAIL %s: 画面写真ができなかった (画面が用意できていない?)" % name)
    if os.path.exists(os.path.join(out, "error.txt")):
        raise SystemExit("FAIL %s: エラー: %s" % (name, open(os.path.join(out, "error.txt"), encoding="utf-8").read()[:300]))
    return boxes(os.path.join(out, "shot1.png")), boxes(os.path.join(out, "shot2.png"))

def main():
    tmp = tempfile.mkdtemp(prefix="hopla_shake3d_")
    fails = []
    try:
        (r0, g0), _ = run(tmp, "calm", False)
        (r1, g1), (r2, g2) = run(tmp, "shake", True)
        if r0[2] < 0 or g0[2] < 0: fails.append("揺れなしで赤い箱か緑の枠が見えない: %s %s" % (r0, g0))
        def near(a, b, d): return all(abs(x - y) <= d for x, y in zip(a, b))
        # 3D はカメラの向きを揺れの幅だけ振る作り (three.c)。揺れの幅 (10 点) を大きく超えて飛ばないこと
        if not near(r1, r0, 12): fails.append("揺れている間に 3D の箱が揺れの幅より大きく飛んだ: %s (揺れなし %s)" % (r1, r0))
        if not near(g1, g0, 12): fails.append("揺れている間の 2D の枠が揺れの幅より大きくずれた: %s (揺れなし %s)" % (g1, g0))
        if not near(r2, r0, 1): fails.append("揺れのあと 3D の箱がずれたまま: %s (揺れなし %s)" % (r2, r0))
        if not near(g2, g0, 1): fails.append("揺れのあと 2D の枠がずれたまま: %s (揺れなし %s)" % (g2, g0))
    finally:
        shutil.rmtree(tmp, ignore_errors=True)
    for f in fails: print("FAIL", f)
    print("%d failure(s)" % len(fails))
    sys.exit(1 if fails else 0)

main()
