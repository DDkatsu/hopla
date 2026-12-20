#!/usr/bin/env python3
"""Web 版で使う日本語フォントを font-data.js (window.HOPLA_FONT = "base64") にする
使い方: tools/gen_font_js.py <フォント.ttf> <出力 font-data.js>"""
import base64, sys
data = open(sys.argv[1], "rb").read()
with open(sys.argv[2], "wb") as f:
    f.write(b"/* BIZ UDPGothic (SIL Open Font License 1.1) */\nwindow.HOPLA_FONT=\"" + base64.b64encode(data) + b"\";\n")
