#!/usr/bin/env python3
"""書き出したゲームのアイコン (project.lua の icon) のテスト。

- icon = "images/ic.png" (横長 80×48) のプロジェクトを hopla --export-apk で書き出し、
  apk のアイコン 5 つ (48〜192 四方) がその画像になっているか (真ん中がその色、縦横の比を保って上下は透明)
- 何も選んでいない時は、ひな形の Hopla のアイコンのまま
- main.lua の config = { icon = "images/none.png" } のように画像が無い時は、log.txt に知らせが出る

使い方: python3 tests/icon_test.py [hopla の実行ファイル]   (Linux は xvfb-run などで画面を用意する)
"""
import os, shutil, struct, subprocess, sys, tempfile, zipfile, zlib

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.join(HERE, "..")
exe = os.path.abspath(sys.argv[1] if len(sys.argv) > 1 else os.path.join(ROOT, "build", "linux", "hopla"))
SIZES = {"mdpi": 48, "hdpi": 72, "xhdpi": 96, "xxhdpi": 144, "xxxhdpi": 192}

def png_write(path, w, h, px):   # px(x, y) -> (r, g, b, a)
    raw = b"".join(b"\0" + bytes(c for x in range(w) for c in px(x, y)) for y in range(h))
    def chunk(t, d): return struct.pack(">I", len(d)) + t + d + struct.pack(">I", zlib.crc32(t + d) & 0xffffffff)
    open(path, "wb").write(b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", w, h, 8, 6, 0, 0, 0))
                           + chunk(b"IDAT", zlib.compress(raw)) + chunk(b"IEND", b""))

def png_read(data):   # 8 ビットの RGBA / RGB だけ読む
    assert data[:8] == b"\x89PNG\r\n\x1a\n"
    i, idat = 8, b""
    while i < len(data):
        n, t = struct.unpack(">I4s", data[i:i + 8]); d = data[i + 8:i + 8 + n]; i += 12 + n
        if t == b"IHDR": w, h, bd, ct = struct.unpack(">IIBB", d[:10])
        elif t == b"IDAT": idat += d
    bpp = {6: 4, 2: 3}[ct]; assert bd == 8
    raw = zlib.decompress(idat); st = w * bpp; rows = []; prev = bytearray(st); p = 0
    for _ in range(h):
        f = raw[p]; line = bytearray(raw[p + 1:p + 1 + st]); p += 1 + st
        for x in range(st):
            a = line[x - bpp] if x >= bpp else 0; b = prev[x]; c = prev[x - bpp] if x >= bpp else 0
            if f == 1: line[x] = (line[x] + a) & 255
            elif f == 2: line[x] = (line[x] + b) & 255
            elif f == 3: line[x] = (line[x] + (a + b) // 2) & 255
            elif f == 4:
                pa, pb, pc = abs(b - c), abs(a - c), abs(a + b - 2 * c)
                line[x] = (line[x] + (a if pa <= pb and pa <= pc else b if pb <= pc else c)) & 255
        rows.append(line); prev = line
    def get(x, y):
        v = rows[y][x * bpp:(x + 1) * bpp]
        return tuple(v) + ((255,) if bpp == 3 else ())
    return w, h, get

def main():
    tmp = tempfile.mkdtemp(prefix="hopla_icon_")
    fails = []
    try:
        env = dict(os.environ, HOME=tmp, USERPROFILE=tmp)   # 署名のかぎを自分の ドキュメント に作らない
        # --export-apk は hopla の横の android/hopla-template.apk を使う (無ければリポジトリのものを置く)
        tdir = os.path.join(os.path.dirname(exe), "android")
        tpl = os.path.join(tdir, "hopla-template.apk")
        if not os.path.exists(tpl):
            os.makedirs(tdir, exist_ok=True); shutil.copy(os.path.join(ROOT, "android", "hopla-template.apk"), tpl)
        tz = zipfile.ZipFile(tpl)

        def project(name, extra):
            d = os.path.join(tmp, name); os.makedirs(os.path.join(d, "images"))
            open(os.path.join(d, "project.lua"), "w", encoding="utf-8").write(
                'return {\n  title = "%s",\n  width = 320,\n  height = 240,\n  start = "main",\n%s}\n' % (name, extra))
            os.makedirs(os.path.join(d, "scenes"))
            open(os.path.join(d, "scenes", "main.lua"), "w", encoding="utf-8").write("return { objects = {} }\n")
            return d

        def export(d):
            r = subprocess.run([exe, "--export-apk", d], env=env, timeout=120, capture_output=True)
            apks = [f for f in os.listdir(os.path.join(d, "export")) if f.endswith(".apk")] if os.path.isdir(os.path.join(d, "export")) else []
            if r.returncode != 0 or not apks: raise SystemExit("FAIL apk を作れなかった: %s" % r.stderr.decode(errors="replace"))
            return zipfile.ZipFile(os.path.join(d, "export", apks[0]))

        # 1) icon を選んだ時: 横長の赤い絵 → 真ん中は赤、上下の余りは透明
        d = project("IconGame", '  icon = "images/ic.png",\n')
        png_write(os.path.join(d, "images", "ic.png"), 80, 48, lambda x, y: (220, 30, 40, 255))
        z = export(d)
        for dpi, px in SIZES.items():
            w, h, get = png_read(z.read("res/mipmap-%s-v4/ic_launcher.png" % dpi))
            c, top = get(w // 2, h // 2), get(w // 2, 1)
            ok = (w, h) == (px, px) and abs(c[0] - 220) < 8 and c[1] < 50 and c[3] > 240 and top[3] < 10
            print(("ok   " if ok else "FAIL ") + "icon %s: %dx%d 真ん中 %s 上の端 %s" % (dpi, w, h, c, top))
            if not ok: fails.append("icon を選んだ apk のアイコン (%s)" % dpi)

        # 2) 何も選ばない (images/icon.png も無い) 時は Hopla のアイコンのまま
        d = project("NoIcon", "")
        z = export(d)
        same = all(z.read("res/mipmap-%s-v4/ic_launcher.png" % k) == tz.read("res/mipmap-%s-v4/ic_launcher.png" % k) for k in SIZES)
        print(("ok   " if same else "FAIL ") + "icon なし: Hopla のアイコンのまま")
        if not same: fails.append("icon を選ばない時に Hopla のアイコンでない")

        # 3) 画像が無い時の知らせ (main.lua だけの形)
        g = os.path.join(tmp, "missing"); os.makedirs(g)
        open(os.path.join(g, "main.lua"), "w", encoding="utf-8").write('config = { width = 320, height = 240, icon = "images/none.png" }\nfunction draw() end\n')
        out = os.path.join(tmp, "out_missing").replace("\\", "/")
        sp = os.path.join(tmp, "spec.lua"); open(sp, "w", encoding="utf-8").write("return { seconds = 0.2, out = %r }\n" % out)
        subprocess.run([exe, "--test", g, sp], env=env, timeout=120, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        if not os.path.exists(os.path.join(out, "done.txt")): raise SystemExit("FAIL ゲームが動かなかった (画面が用意できていない?)")
        log = open(os.path.join(out, "log.txt"), encoding="utf-8").read() if os.path.exists(os.path.join(out, "log.txt")) else ""
        ok = "images/none.png" in log
        print(("ok   " if ok else "FAIL ") + "画像が無い時の知らせ: " + log.strip()[:120])
        if not ok: fails.append("アイコンの画像が無い時に知らせが出ない")
    finally:
        shutil.rmtree(tmp, ignore_errors=True)
    print("%d failure(s)" % len(fails))
    for f in fails: print("  " + f)
    return 1 if fails else 0

if __name__ == "__main__":
    sys.exit(main())
