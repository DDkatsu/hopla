#!/usr/bin/env python3
"""3D を描くゲームで shake を何度も使っても、画面の文字や計器 (draw_ui) がずれないかのテスト。

前は begin_3d〜end_3d のあと、揺れのずれが次の揺れに足され続け、
そらかぜストライクのように撃たれるたび計器やフェードの黒い板が画面の外へ流れていった。
揺れが終わったあと、左上の (0, 0) に描いた赤い四角がその場所にあるかを画面写真で確かめる。

使い方: python3 tests/shake3d_test.py [hopla の実行ファイル]   (Linux は xvfb-run などで画面を用意する)
"""
import os, subprocess, sys, tempfile, zlib, struct

exe = os.path.abspath(sys.argv[1] if len(sys.argv) > 1 else os.path.join(os.path.dirname(__file__), "..", "build", "linux", "hopla"))

GAME = r'''
local n = 0
function update(dt)
  n = n + 1
  if time() < 2 and n % 6 == 0 then shake(40, 0.2) end
end
function draw()
  begin_3d{ x = 0, y = 2, z = 10, yaw = 0, pitch = 0, roll = 20, sky = { "#204060" } }
  cube(0, 0, 0, 4, 4, 4, "#80C0FF")
  end_3d()
end
function draw_ui()
  rect(0, 0, 40, 40, "#FF0000")
end
'''

def read_png(path):
    """PNG を読んで (幅, 高さ, 画素を返す関数)。PIL が無くても動くよう自前で読む。"""
    data = open(path, "rb").read()
    pos, w, h, ctype, idat = 8, 0, 0, 0, b""
    while pos < len(data):
        ln, = struct.unpack(">I", data[pos:pos + 4]); kind = data[pos + 4:pos + 8]; body = data[pos + 8:pos + 8 + ln]
        if kind == b"IHDR": w, h, _, ctype = struct.unpack(">IIBB", body[:10])
        elif kind == b"IDAT": idat += body
        pos += 12 + ln
    bpp = 4 if ctype == 6 else 3
    raw = zlib.decompress(idat)
    stride = w * bpp
    rows, prev, i = [], bytearray(stride), 0
    for _ in range(h):
        f = raw[i]; line = bytearray(raw[i + 1:i + 1 + stride]); i += 1 + stride
        for x in range(stride):
            a = line[x - bpp] if x >= bpp else 0
            b = prev[x]; c = prev[x - bpp] if x >= bpp else 0
            if f == 1: line[x] = (line[x] + a) & 255
            elif f == 2: line[x] = (line[x] + b) & 255
            elif f == 3: line[x] = (line[x] + (a + b) // 2) & 255
            elif f == 4:
                p = a + b - c; pa, pb, pc = abs(p - a), abs(p - b), abs(p - c)
                line[x] = (line[x] + (a if pa <= pb and pa <= pc else (b if pb <= pc else c))) & 255
        rows.append(line); prev = line
    return w, h, lambda x, y: tuple(rows[y][x * bpp:x * bpp + 3])

def main():
    tmp = tempfile.mkdtemp(prefix="hopla_shake3d_")
    game = os.path.join(tmp, "game"); os.makedirs(game)
    open(os.path.join(game, "main.lua"), "w", encoding="utf-8").write(GAME)
    out = os.path.join(tmp, "out")
    spec = os.path.join(tmp, "spec.lua")
    open(spec, "w", encoding="utf-8").write("return { seconds = 3, out = %r, shots = { 2.8 } }\n" % out.replace("\\", "/"))
    subprocess.run([exe, "--test", game, spec], timeout=180, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    shot = os.path.join(out, "shot1.png")
    if not os.path.exists(os.path.join(out, "done.txt")) or not os.path.exists(shot):
        print("NG: --test が終わらなかった (画面が用意できていない?)"); return 1
    w, h, px = read_png(shot)
    inside, outside = px(20, 20), px(70, 70)
    red = lambda c: c[0] > 200 and c[1] < 60 and c[2] < 60
    if red(inside) and not red(outside):
        print("OK: 揺れのあとも draw_ui の位置はずれない"); return 0
    print("NG: draw_ui がずれた (20,20)=%s (70,70)=%s" % (inside, outside)); return 1

if __name__ == "__main__":
    sys.exit(main())
