#!/bin/sh
# 使い方: ./build.sh linux | windows | web | android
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
  LIBS="-static -lopengl32 -lgdi32 -lwinmm -lshell32 -lole32 -lwinhttp -limm32 -mwindows"
  RLDEF="-DPLATFORM_DESKTOP -DGRAPHICS_API_OPENGL_33"
elif [ "$TARGET" = linux-sdl ]; then
  # iPad 版と同じ土台 (SDL + OpenGL ES2) を Linux で確かめる用
  CC=gcc; EXE=hopla
  LIBS="-lSDL2 -lm -lpthread -ldl"
  RLDEF="-DPLATFORM_DESKTOP_SDL -DGRAPHICS_API_OPENGL_ES2 -D_GNU_SOURCE $(sdl2-config --cflags)"
  RLSRC="rcore rshapes rtextures rtext rmodels utils raudio"
elif [ "$TARGET" = web ]; then
  # スマホ・パソコンのブラウザ用 (Emscripten が要る: emcc)。できるのは hopla.js と hopla.wasm
  CC=emcc; EXE=hopla.js
  LIBS="-sUSE_GLFW=3 -sALLOW_MEMORY_GROWTH=1 -sSTACK_SIZE=1048576 -sFORCE_FILESYSTEM=1 -lidbfs.js -sINVOKE_RUN=0 -sEXIT_RUNTIME=0 -sENVIRONMENT=web -sEXPORTED_RUNTIME_METHODS=callMain,FS,IDBFS,HEAPF32,HEAPU8 -sMIN_WEBGL_VERSION=1 -sMAX_WEBGL_VERSION=2 -sSINGLE_FILE=1 -lwebsocket.js"
  RLDEF="-DPLATFORM_WEB -DGRAPHICS_API_OPENGL_ES2"
  RLSRC="rcore rshapes rtextures rtext rmodels utils raudio"
elif [ "$TARGET" = android ]; then
  # Android (apk の中身 libhopla.so)。Android NDK が要る: ANDROID_NDK_HOME=<NDK のフォルダ>
  NDK=${ANDROID_NDK_HOME:?ANDROID_NDK_HOME に Android NDK の場所を入れてください}
  # ANDROID_ABI=arm64-v8a (ふつうのスマホ) / x86_64 (エミュレーター・Chromebook)
  ABI=${ANDROID_ABI:-arm64-v8a}
  case $ABI in x86_64) TRIPLE=x86_64-linux-android ;; *) TRIPLE=aarch64-linux-android ;; esac
  OUT=$ROOT/build/android-$ABI; mkdir -p $OUT/obj
  CC="$NDK/toolchains/llvm/prebuilt/linux-x86_64/bin/${TRIPLE}24-clang"; EXE=libhopla.so
  GLUE=$NDK/sources/android/native_app_glue
  ANDEF="-I$GLUE"
  LIBS="-shared -Wl,--no-undefined -u ANativeActivity_onCreate -Wl,-z,max-page-size=16384 -llog -landroid -lEGL -lGLESv2 -lOpenSLES -lm -ldl"
  RLDEF="-DPLATFORM_ANDROID -DGRAPHICS_API_OPENGL_ES2 -fPIC -I$GLUE"
  RLSRC="rcore rshapes rtextures rtext rmodels utils raudio"
else
  CC=gcc; EXE=hopla
  LIBS="-lGL -lm -lpthread -ldl -lrt -lX11"
  RLDEF="-DPLATFORM_DESKTOP -DGRAPHICS_API_OPENGL_33 -D_GNU_SOURCE -D_GLFW_X11"
fi
CFLAGS="-Os -std=gnu99 -ffunction-sections -fdata-sections"
[ "$TARGET" = android ] && CFLAGS="$CFLAGS -fPIC"
for f in $LUASRC; do [ $OUT/obj/$f.o -nt $DEPS/lua/$f.c ] || $CC $CFLAGS -c $DEPS/lua/$f.c -o $OUT/obj/$f.o; done
# raylib への小さな変更 (cmake/patch_raylib.cmake) を毎回当てる。何度当てても同じ。
#   deps を前に取ってきたままだと、あとで足した変更が入らない (Web の画素の倍率・窓の大きさを変えた後のマウスの位置がそうだった)
command -v cmake >/dev/null && (cd $DEPS/raylib && cmake -P $ROOT/cmake/patch_raylib.cmake)
# rcore.c は platforms/rcore_*.c と rlgl.h を中に読み込むので、そちらが新しくても作り直す
for f in $RLSRC; do [ $OUT/obj/rl_$f.o -nt $DEPS/raylib/src/$f.c ] && { [ $f != rcore ] || [ -z "$(find $DEPS/raylib/src/platforms/rcore_*.c $DEPS/raylib/src/rlgl.h -newer $OUT/obj/rl_$f.o)" ]; } || $CC $CFLAGS $RLDEF -I$DEPS/raylib/src -I$DEPS/raylib/src/external/glfw/include -w -c $DEPS/raylib/src/$f.c -o $OUT/obj/rl_$f.o; done
# 2D 物理 (Box2D v3.1)。Web では SSE が無いので SIMD を使わない
B2DEF=""; [ "$TARGET" = web ] && B2DEF="-DBOX2D_DISABLE_SIMD"; [ "$TARGET" = android ] && B2DEF="-fPIC"
for c in $DEPS/box2d/src/*.c; do f=b2_$(basename $c .c); [ $OUT/obj/$f.o -nt $c ] || $CC -O2 -std=gnu17 $B2DEF -ffunction-sections -fdata-sections -I$DEPS/box2d/include -I$DEPS/box2d/src -w -c $c -o $OUT/obj/$f.o; done
# prelude.lua と言語ファイルを C の文字列に埋め込む
python3 $ROOT/tools/embed.py prelude $ROOT/src/prelude.lua $ROOT/src/prelude.inc
python3 $ROOT/tools/embed.py text MCP_LUA $ROOT/src/mcp.lua $ROOT/src/mcp.inc
python3 $ROOT/tools/embed.py lang $ROOT/src/lang.inc $ROOT/lang/ja.lua $ROOT/lang/en.lua $ROOT/lang/zh-Hans.lua $ROOT/lang/zh-Hant.lua $ROOT/lang/ko.lua $ROOT/lang/es.lua $ROOT/lang/fr.lua $ROOT/lang/de.lua $ROOT/lang/pt.lua
SRCS="main runtime editor font codeedit i18n settings errhelp apidoc help effects three physics net apk update mcp"
[ "$TARGET" = web ] && SRCS="main runtime font i18n settings errhelp apidoc effects three physics net"   # Web はゲームだけ (エディタなし)
[ "$TARGET" = android ] && SRCS="main runtime font i18n settings errhelp apidoc effects three physics net android"   # Android もゲームだけ
for f in $SRCS; do
  STD=""; [ $f = physics ] && STD="-std=gnu11"   # Box2D のヘッダは C11
  $CC $CFLAGS $STD -Wall -Wno-misleading-indentation -Wno-format-truncation -I$DEPS/lua -I$DEPS/raylib/src -I$DEPS/box2d/include $ANDEF -c $ROOT/src/$f.c -o $OUT/obj/$f.o
done
# 署名 (apk 書き出し用) の ECDSA。エディタのある版だけ
if [ "$TARGET" != web ] && [ "$TARGET" != android ]; then
  $CC $CFLAGS -w -c $ROOT/src/third_party/uecc/uECC.c -o $OUT/obj/uecc.o
fi
if [ "$TARGET" = android ]; then
  $CC $CFLAGS -w -I$GLUE -c $GLUE/android_native_app_glue.c -o $OUT/obj/glue.o
fi
$CC $CFLAGS -Wall -c $ROOT/src/platform.c -o $OUT/obj/platform.o
[ "$TARGET" = web ] || [ "$TARGET" = android ] && rm -f $OUT/obj/editor.o $OUT/obj/codeedit.o $OUT/obj/help.o $OUT/obj/apk.o $OUT/obj/uecc.o
if [ "$TARGET" = windows ]; then
  x86_64-w64-mingw32-windres -I$ROOT/src $ROOT/src/hopla.rc -O coff -o $OUT/obj/res.o
  RES=$OUT/obj/res.o
fi
if [ "$TARGET" = web ]; then
  $CC -o $OUT/$EXE $OUT/obj/*.o -Os $LIBS
else
  $CC -o $OUT/$EXE $OUT/obj/*.o -Wl,--gc-sections -s $LIBS
fi
ls -la $OUT/$EXE
