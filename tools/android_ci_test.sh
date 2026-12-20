#!/bin/sh
# エミュレーターに apk を入れて起動し、画面写真とログを取る (GitHub Actions の android-test から呼ぶ)
#   使い方: tools/android_ci_test.sh <apk> <アプリの ID>
APK=$1; PKG=$2
adb install -r "$APK" || { echo "::error::apk をインストールできませんでした"; exit 1; }
adb logcat -c
adb shell am start -W -n "$PKG/android.app.NativeActivity"
sleep 12
adb exec-out screencap -p > shot1.png
# 画面のまんなかを押す (サンプル physics は 押すと玉を撃つ)
SIZE=$(adb shell wm size | sed 's/.*: //' | tr -d '\r')
W=${SIZE%x*}; H=${SIZE#*x}
adb shell input tap $((H / 2)) $((W / 2))
sleep 3
adb exec-out screencap -p > shot2.png
PID=$(adb shell pidof "$PKG" | tr -d '\r')
adb logcat -d > logcat.txt
grep -iE "hopla|raylib|INFO: |WARNING: |ERROR: |FATAL|AndroidRuntime|DEBUG.*pid|libc.*Fatal" logcat.txt | grep -v "chatty" | tail -40 > log_short.txt
python3 - "$PID" <<'PY'
import sys
from PIL import Image
pid = sys.argv[1]
out = ["running=" + ("yes pid " + pid if pid else "NO (落ちた)")]
for f in ("shot1.png", "shot2.png"):
    try:
        im = Image.open(f).convert("RGB")
        small = im.resize((32, 32))
        cols = small.getcolors(32 * 32)
        cols.sort(reverse=True)
        top = ", ".join("#%02X%02X%02X x%d" % (c[1][0], c[1][1], c[1][2], c[0]) for c in cols[:6])
        out.append("%s %dx%d: %s" % (f, im.width, im.height, top))
    except Exception as e:
        out.append("%s: %s" % (f, e))
print("::notice title=android-test::" + "%0A".join(out))
log = open("log_short.txt", errors="replace").read().strip().splitlines()
for i in range(0, min(len(log), 40), 10):
    print("::notice title=logcat %d::" % i + "%0A".join(l.replace("%", "%25")[:200] for l in log[i:i + 10]))
if not pid: sys.exit(1)
PY
