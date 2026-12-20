#!/bin/sh
# 使い方: ./build.sh linux | windows
set -e
TARGET=${1:-windows}
DEPS=${DEPS:-$(cd "$(dirname "$0")" && pwd)/deps}
ROOT=$(cd "$(dirname "$0")" && pwd)
OUT=$ROOT/build/$TARGET
mkdir -p $OUT/obj
LUASRC="lapi lcode lctype ldebug ldo ldump lfunc lgc llex lmem lobject lopcodes lparser lstate lstring ltable ltm lundump lvm lzio lauxlib lbaselib lcorolib ldblib liolib lmathlib loadlib loslib lstrlib ltablib lutf8lib linit"
RLSRC="rcore rshapes rtextures rtext rmodels utils raudio rglfw"
if [ "$TARGET" = windows ]; then
  CC=x86_64-w64-mingw32-gcc; EXE=hopla.exe
  LIBS="-static -lopengl32 -lgdi32 -lwinmm -lshell32 -lole32 -mwindows"
  RLDEF="-DPLATFORM_DESKTOP -DGRAPHICS_API_OPENGL_33"
elif [ "$TARGET" = linux-sdl ]; then
  # iPad 版と同じ土台 (SDL + OpenGL ES2) を Linux で確かめる用
  CC=gcc; EXE=hopla
  LIBS="-lSDL2 -lm -lpthread -ldl"
  RLDEF="-DPLATFORM_DESKTOP_SDL -DGRAPHICS_API_OPENGL_ES2 -D_GNU_SOURCE $(sdl2-config --cflags)"
  RLSRC="rcore rshapes rtextures rtext rmodels utils raudio"
else
  CC=gcc; EXE=hopla
  LIBS="-lGL -lm -lpthread -ldl -lrt -lX11"
  RLDEF="-DPLATFORM_DESKTOP -DGRAPHICS_API_OPENGL_33 -D_GNU_SOURCE -D_GLFW_X11"
fi
CFLAGS="-Os -std=gnu99 -ffunction-sections -fdata-sections"
for f in $LUASRC; do [ $OUT/obj/$f.o -nt $DEPS/lua/$f.c ] || $CC $CFLAGS -c $DEPS/lua/$f.c -o $OUT/obj/$f.o; done
for f in $RLSRC; do [ $OUT/obj/rl_$f.o -nt $DEPS/raylib/src/$f.c ] || $CC $CFLAGS $RLDEF -I$DEPS/raylib/src -I$DEPS/raylib/src/external/glfw/include -w -c $DEPS/raylib/src/$f.c -o $OUT/obj/rl_$f.o; done
# 2D 物理 (Box2D v3.1)
for c in $DEPS/box2d/src/*.c; do f=b2_$(basename $c .c); [ $OUT/obj/$f.o -nt $c ] || $CC -O2 -std=gnu17 -ffunction-sections -fdata-sections -I$DEPS/box2d/include -I$DEPS/box2d/src -w -c $c -o $OUT/obj/$f.o; done
# prelude.lua と言語ファイルを C の文字列に埋め込む
python3 $ROOT/tools/embed.py prelude $ROOT/src/prelude.lua $ROOT/src/prelude.inc
python3 $ROOT/tools/embed.py lang $ROOT/src/lang.inc $ROOT/lang/ja.lua $ROOT/lang/en.lua $ROOT/lang/zh-Hans.lua $ROOT/lang/zh-Hant.lua $ROOT/lang/ko.lua $ROOT/lang/es.lua $ROOT/lang/fr.lua $ROOT/lang/de.lua $ROOT/lang/pt.lua
for f in main runtime editor font codeedit i18n settings errhelp apidoc help effects three physics; do
  $CC $CFLAGS -Wall -Wno-misleading-indentation -Wno-format-truncation -I$DEPS/lua -I$DEPS/raylib/src -I$DEPS/box2d/include -c $ROOT/src/$f.c -o $OUT/obj/$f.o
done
$CC $CFLAGS -Wall -c $ROOT/src/platform.c -o $OUT/obj/platform.o
if [ "$TARGET" = windows ]; then
  x86_64-w64-mingw32-windres -I$ROOT/src $ROOT/src/hopla.rc -O coff -o $OUT/obj/res.o
  RES=$OUT/obj/res.o
fi
$CC -o $OUT/$EXE $OUT/obj/*.o -Wl,--gc-sections -s $LIBS
ls -la $OUT/$EXE
