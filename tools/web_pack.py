#!/usr/bin/env python3
"""ゲームのフォルダを Web 版用にまとめる (エディタの「書き出し → スマホ・ブラウザ用」と同じ形)
使い方: tools/web_pack.py <ゲームのフォルダ> <出力>
  出力が .js なら game-data.js (window.HOPLA_GAME = "base64")、それ以外は game.hpak そのもの"""
import base64, io, os, struct, sys

SKIP_DIRS = {"export", ".git"}

def files(root):
    for d, dirs, fs in os.walk(root):
        dirs[:] = sorted(x for x in dirs if x not in SKIP_DIRS and not x.startswith("."))
        for f in sorted(fs):
            if f.startswith("."):
                continue
            p = os.path.join(d, f)
            yield os.path.relpath(p, root).replace(os.sep, "/"), p

def main():
    root, out = sys.argv[1], sys.argv[2]
    items = list(files(root))
    o = io.BytesIO()
    o.write(b"HPAK" + struct.pack("<I", len(items)))
    for rel, p in items:
        name = rel.encode("utf-8")
        data = open(p, "rb").read()
        o.write(struct.pack("<H", len(name)) + name + struct.pack("<I", len(data)) + data)
    pack = o.getvalue()
    with open(out, "wb") as f:
        if out.endswith(".js"):
            f.write(b'window.HOPLA_GAME="' + base64.b64encode(pack) + b'";\n')
        else:
            f.write(pack)
    print(f"{out}: {len(items)} files")

if __name__ == "__main__":
    main()
