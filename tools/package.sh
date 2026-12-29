#!/bin/sh
# 配布用の zip を作る: tools/package.sh <出力フォルダ>
#   <出力フォルダ>/hopla-<版>-windows.zip と hopla-<版>-source.zip ができる (版は src/runtime.h の HOPLA_VERSION)
# 先に ./build.sh windows を済ませておくこと
set -e
ROOT=$(cd "$(dirname "$0")/.." && pwd)
OUT=$(mkdir -p "$1" && cd "$1" && pwd)
VER=$(sed -n 's/^#define HOPLA_VERSION "\(.*\)"/\1/p' $ROOT/src/runtime.h)
TMP=$(mktemp -d)
W=$TMP/hopla-$VER-windows
mkdir -p $W/sample-code
cp $ROOT/build/windows/hopla.exe $ROOT/README.md $ROOT/README.en.md $ROOT/THIRD_PARTY_LICENSES.txt $ROOT/LICENSE $W/
cp -r $ROOT/sample/. $W/sample-code/
cp $ROOT/tools/windows/claude-setup.bat $W/
mkdir -p $W/docs && cp $ROOT/docs/CLAUDE-MCP.md $ROOT/docs/TUTORIAL.md $ROOT/docs/TUTORIAL.en.md $W/docs/
# 説明書 (docs/manual.html と、その画像)
cp $ROOT/docs/manual.html $W/docs/ && cp -r $ROOT/docs/img $W/docs/
[ -f $ROOT/CHANGELOG.md ] && cp $ROOT/CHANGELOG.md $W/
# すぐ遊べる見本ゲーム (games/)
mkdir -p $W/games
cp -r $ROOT/games/. $W/games/
# Android の apk 書き出しに使うひな形 (tools/build_android.sh で作って android/ に入れてある)
mkdir -p $W/android
cp $ROOT/android/hopla-template.apk $W/android/
# オンライン対戦の中継サーバー (自分のPC用 relay.js と Cloudflare 用)
mkdir -p $W/server
cp -r $ROOT/server/. $W/server/
# スマホ・ブラウザ用の書き出しに使う物 (エンジン本体は tools/build_web.sh で作って web/hopla.js に入れてある)
mkdir -p $W/web
cp $ROOT/web/index.html $ROOT/web/hopla.js $ROOT/assets/fonts/OFL-BIZUDPGothic.txt $W/web/
python3 $ROOT/tools/gen_font_js.py $ROOT/assets/fonts/BIZUDPGothic-Regular.ttf $W/web/font-data.js
rm -f $OUT/hopla-$VER-windows.zip $OUT/hopla-$VER-source.zip
(cd $TMP && zip -qr $OUT/hopla-$VER-windows.zip hopla-$VER-windows)
mkdir -p $TMP/src/hopla2
(cd $ROOT && tar --exclude=./deps --exclude=./build --exclude=./.git --exclude='*.inc' -cf - .) | (cd $TMP/src/hopla2 && tar xf -)
(cd $TMP/src && zip -qr $OUT/hopla-$VER-source.zip hopla2)
rm -rf $TMP
ls -la $OUT
