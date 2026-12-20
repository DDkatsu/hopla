#!/bin/sh
# build.sh (Windows / Linux 版) 用の依存ライブラリを deps/ に用意する
set -e
ROOT=$(cd "$(dirname "$0")/.." && pwd)
DEPS=${DEPS:-$ROOT/deps}
mkdir -p "$DEPS"
[ -d "$DEPS/raylib" ] || git clone -q --depth 1 --branch 5.5 https://github.com/raysan5/raylib.git "$DEPS/raylib"
[ -d "$DEPS/box2d" ] || git clone -q --depth 1 --branch v3.1.1 https://github.com/erincatto/box2d.git "$DEPS/box2d"
[ -d "$DEPS/lua" ] || git clone -q --depth 1 --branch v5.4.7 https://github.com/lua/lua.git "$DEPS/lua"
# .ttc フォント対応などの小さな変更 (何度当てても同じ結果になる)
(cd "$DEPS/raylib" && cmake -P "$ROOT/cmake/patch_raylib.cmake")
echo "deps ready: $DEPS"
