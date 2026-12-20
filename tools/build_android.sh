#!/bin/sh
# Android の apk のひな形 (android/hopla-template.apk) を作り直す
#   要る物: Android NDK (ANDROID_NDK_HOME) と、Android SDK の build-tools (aapt2) と platforms (android.jar)
#     ANDROID_BUILD_TOOLS=<build-tools のフォルダ>  ANDROID_JAR=<platforms/android-XX/android.jar>
#   エンジンの C や prelude.lua を変えたら実行して、android/hopla-template.apk もコミットする
#   (GitHub の自動ビルドではこれを作らないので、出来上がりをリポジトリに入れておく)
#   ひな形は署名していない。エディタの書き出しが ゲームを詰めてから署名する
set -e
ROOT=$(cd "$(dirname "$0")/.." && pwd)
: "${ANDROID_NDK_HOME:?ANDROID_NDK_HOME に Android NDK の場所を入れてください}"
: "${ANDROID_BUILD_TOOLS:?ANDROID_BUILD_TOOLS に build-tools のフォルダを入れてください}"
: "${ANDROID_JAR:?ANDROID_JAR に android.jar の場所を入れてください}"
cd "$ROOT"
ANDROID_ABI=arm64-v8a ./build.sh android
ANDROID_ABI=x86_64 ./build.sh android
T=$(mktemp -d)
"$ANDROID_BUILD_TOOLS/aapt2" compile --dir android/res -o $T/res.zip
"$ANDROID_BUILD_TOOLS/aapt2" link -o $T/base.apk -I "$ANDROID_JAR" --manifest android/AndroidManifest.xml \
  --min-sdk-version 24 --target-sdk-version 36 --no-auto-version $T/res.zip
mkdir -p $T/add/lib/arm64-v8a $T/add/lib/x86_64 $T/add/assets
cp build/android-arm64-v8a/libhopla.so $T/add/lib/arm64-v8a/
cp build/android-x86_64/libhopla.so $T/add/lib/x86_64/
cp assets/fonts/BIZUDPGothic-Regular.ttf $T/add/assets/hopla-font.ttf
cp assets/fonts/OFL-BIZUDPGothic.txt THIRD_PARTY_LICENSES.txt $T/add/assets/
# AndroidManifest.xml と resources.arsc は圧縮しないで入れる (エディタがそのまま読み書きする)
python3 - $T/base.apk $T/add android/hopla-template.apk <<'PY'
import sys, zipfile, os
src, add, out = sys.argv[1:4]
with zipfile.ZipFile(src) as a, zipfile.ZipFile(out, "w") as z:
    for i in a.infolist():
        if i.is_dir(): continue
        z.writestr(zipfile.ZipInfo(i.filename, (1980, 1, 1, 0, 0, 0)), a.read(i.filename), zipfile.ZIP_STORED if i.filename in ("AndroidManifest.xml", "resources.arsc") or i.filename.endswith(".png") else zipfile.ZIP_DEFLATED)
    for root, _, files in os.walk(add):
        for f in sorted(files):
            full = os.path.join(root, f); rel = os.path.relpath(full, add).replace(os.sep, "/")
            zi = zipfile.ZipInfo(rel, (1980, 1, 1, 0, 0, 0)); zi.compress_type = zipfile.ZIP_DEFLATED
            z.writestr(zi, open(full, "rb").read(), zipfile.ZIP_DEFLATED, 9)
PY
rm -rf $T
ls -la android/hopla-template.apk
