# Hopla - iPad 版 (と、同じ土台の確認用の SDL 版) のビルド設定
#
# iPad 版 (Mac で):
#   cmake -S . -B build-ios -G Xcode -DCMAKE_SYSTEM_NAME=iOS -DCMAKE_OSX_DEPLOYMENT_TARGET=14.0
#   open build-ios/Hopla.xcodeproj    (Xcode で「Signing & Capabilities」の Team を選んで ▶)
#
# 依存ライブラリ (raylib 5.5 / Lua 5.4.7 / SDL2) は自動でダウンロードされます。
# Windows 版はこれまで通り build.sh を使います。

cmake_minimum_required(VERSION 3.21)
project(Hopla C)

include(FetchContent)
set(FETCHCONTENT_QUIET OFF)

# ---- SDL2 (iPad では画面・タッチ・キーボード・音の土台) ----
set(SDL_SHARED OFF CACHE BOOL "" FORCE)
set(SDL_STATIC ON CACHE BOOL "" FORCE)
set(SDL_TEST OFF CACHE BOOL "" FORCE)
FetchContent_Declare(SDL2
    GIT_REPOSITORY https://github.com/libsdl-org/SDL.git
    GIT_TAG release-2.30.10
    GIT_SHALLOW TRUE)
FetchContent_MakeAvailable(SDL2)

# ---- raylib 5.5 (ソースを直接使う。.ttc フォント対応の小さな変更を当てる) ----
FetchContent_Declare(raylib_src
    GIT_REPOSITORY https://github.com/raysan5/raylib.git
    GIT_TAG 5.5
    GIT_SHALLOW TRUE
    PATCH_COMMAND ${CMAKE_COMMAND} -P ${CMAKE_CURRENT_SOURCE_DIR}/cmake/patch_raylib.cmake)
FetchContent_GetProperties(raylib_src)
if(NOT raylib_src_POPULATED)
    FetchContent_Populate(raylib_src)
endif()

# ---- Lua 5.4.7 ----
FetchContent_Declare(lua_src
    GIT_REPOSITORY https://github.com/lua/lua.git
    GIT_TAG v5.4.7
    GIT_SHALLOW TRUE)
FetchContent_GetProperties(lua_src)
if(NOT lua_src_POPULATED)
    FetchContent_Populate(lua_src)
endif()

# ---- Box2D v3.1.1 (2D 物理) ----
FetchContent_Declare(box2d_src
    GIT_REPOSITORY https://github.com/erincatto/box2d.git
    GIT_TAG v3.1.1
    GIT_SHALLOW TRUE)
FetchContent_GetProperties(box2d_src)
if(NOT box2d_src_POPULATED)
    FetchContent_Populate(box2d_src)
endif()
file(GLOB B2_SRC ${box2d_src_SOURCE_DIR}/src/*.c)
add_library(box2d_static STATIC ${B2_SRC})
set_property(TARGET box2d_static PROPERTY C_STANDARD 17)
target_include_directories(box2d_static PUBLIC ${box2d_src_SOURCE_DIR}/include PRIVATE ${box2d_src_SOURCE_DIR}/src)
if(CMAKE_C_COMPILER_ID MATCHES "Clang|GNU")
    target_compile_options(box2d_static PRIVATE -w)
endif()

set(RL ${raylib_src_SOURCE_DIR}/src)
add_library(raylib_sdl STATIC
    ${RL}/rcore.c ${RL}/rshapes.c ${RL}/rtextures.c ${RL}/rtext.c ${RL}/rmodels.c ${RL}/utils.c ${RL}/raudio.c)
target_compile_definitions(raylib_sdl PUBLIC PLATFORM_DESKTOP_SDL GRAPHICS_API_OPENGL_ES2)
target_include_directories(raylib_sdl PUBLIC ${RL})
target_link_libraries(raylib_sdl PUBLIC SDL2::SDL2-static)
if(CMAKE_C_COMPILER_ID MATCHES "Clang|GNU")
    target_compile_options(raylib_sdl PRIVATE -w)
endif()
if(APPLE)
    # miniaudio を Objective-C としてコンパイルする必要がある (iOS の音声 API)
    set_source_files_properties(${RL}/raudio.c PROPERTIES COMPILE_FLAGS "-x objective-c")
endif()

set(LUA ${lua_src_SOURCE_DIR})
add_library(lua_static STATIC
    ${LUA}/lapi.c ${LUA}/lcode.c ${LUA}/lctype.c ${LUA}/ldebug.c ${LUA}/ldo.c ${LUA}/ldump.c ${LUA}/lfunc.c
    ${LUA}/lgc.c ${LUA}/llex.c ${LUA}/lmem.c ${LUA}/lobject.c ${LUA}/lopcodes.c ${LUA}/lparser.c ${LUA}/lstate.c
    ${LUA}/lstring.c ${LUA}/ltable.c ${LUA}/ltm.c ${LUA}/lundump.c ${LUA}/lvm.c ${LUA}/lzio.c ${LUA}/lauxlib.c
    ${LUA}/lbaselib.c ${LUA}/lcorolib.c ${LUA}/ldblib.c ${LUA}/liolib.c ${LUA}/lmathlib.c ${LUA}/loadlib.c
    ${LUA}/loslib.c ${LUA}/lstrlib.c ${LUA}/ltablib.c ${LUA}/lutf8lib.c ${LUA}/linit.c)
target_include_directories(lua_static PUBLIC ${LUA})
if(CMAKE_SYSTEM_NAME STREQUAL "iOS")
    # iOS では system() が使えないので Lua の os.execute を無効にする
    target_compile_definitions(lua_static PRIVATE LUA_USE_IOS)
endif()

# ---- prelude.lua を C の文字列にする ----
set(PRELUDE_INC ${CMAKE_CURRENT_BINARY_DIR}/gen/prelude.inc)
add_custom_command(OUTPUT ${PRELUDE_INC}
    COMMAND ${CMAKE_COMMAND} -DIN=${CMAKE_CURRENT_SOURCE_DIR}/src/prelude.lua -DOUT=${PRELUDE_INC} -P ${CMAKE_CURRENT_SOURCE_DIR}/cmake/embed_prelude.cmake
    DEPENDS ${CMAKE_CURRENT_SOURCE_DIR}/src/prelude.lua ${CMAKE_CURRENT_SOURCE_DIR}/cmake/embed_prelude.cmake)

# ---- 言語ファイル (lang/*.lua) を C の文字列にする ----
find_package(Python3 REQUIRED COMPONENTS Interpreter)
set(LANG_CODES ja en zh-Hans zh-Hant ko es fr de pt)
set(LANG_FILES "")
foreach(c ${LANG_CODES})
    list(APPEND LANG_FILES ${CMAKE_CURRENT_SOURCE_DIR}/lang/${c}.lua)
endforeach()
set(LANG_INC ${CMAKE_CURRENT_BINARY_DIR}/gen/lang.inc)
add_custom_command(OUTPUT ${LANG_INC}
    COMMAND ${Python3_EXECUTABLE} ${CMAKE_CURRENT_SOURCE_DIR}/tools/embed.py lang ${LANG_INC} ${LANG_FILES}
    DEPENDS ${LANG_FILES} ${CMAKE_CURRENT_SOURCE_DIR}/tools/embed.py)

# ---- mcp.lua (Claude などから操作する MCP サーバー) を C の文字列にする ----
set(MCP_INC ${CMAKE_CURRENT_BINARY_DIR}/gen/mcp.inc)
add_custom_command(OUTPUT ${MCP_INC}
    COMMAND ${Python3_EXECUTABLE} ${CMAKE_CURRENT_SOURCE_DIR}/tools/embed.py text MCP_LUA ${CMAKE_CURRENT_SOURCE_DIR}/src/mcp.lua ${MCP_INC}
    DEPENDS ${CMAKE_CURRENT_SOURCE_DIR}/src/mcp.lua ${CMAKE_CURRENT_SOURCE_DIR}/tools/embed.py)

set(HOPLA_SRC src/main.c src/runtime.c src/editor.c src/font.c src/codeedit.c
    src/i18n.c src/settings.c src/errhelp.c src/apidoc.c src/help.c src/effects.c src/three.c src/physics.c src/net.c src/apk.c src/update.c src/third_party/uecc/uECC.c ${PRELUDE_INC} ${LANG_INC})
set(FONT_FILE ${CMAKE_CURRENT_SOURCE_DIR}/assets/fonts/BIZUDPGothic-Regular.ttf)

if(CMAKE_SYSTEM_NAME STREQUAL "iOS")
    set(BUNDLE_FONT ${CMAKE_CURRENT_BINARY_DIR}/hopla-font.ttf)
    configure_file(${FONT_FILE} ${BUNDLE_FONT} COPYONLY)
    add_executable(Hopla MACOSX_BUNDLE ${HOPLA_SRC} src/platform_ios.m ${BUNDLE_FONT})
    set_source_files_properties(${BUNDLE_FONT} PROPERTIES MACOSX_PACKAGE_LOCATION Resources)
    target_compile_definitions(Hopla PRIVATE HOPLA_IOS)
    set_target_properties(Hopla PROPERTIES
        MACOSX_BUNDLE_INFO_PLIST ${CMAKE_CURRENT_SOURCE_DIR}/ios/Info.plist.in
        MACOSX_BUNDLE_GUI_IDENTIFIER "com.example.hopla"
        MACOSX_BUNDLE_BUNDLE_NAME "Hopla"
        MACOSX_BUNDLE_BUNDLE_VERSION "1"
        MACOSX_BUNDLE_SHORT_VERSION_STRING "1.0.0"
        XCODE_ATTRIBUTE_TARGETED_DEVICE_FAMILY "2"            # iPad
        XCODE_ATTRIBUTE_PRODUCT_BUNDLE_IDENTIFIER "com.example.hopla"
        XCODE_ATTRIBUTE_CLANG_ENABLE_OBJC_ARC "YES"
        XCODE_ATTRIBUTE_ASSETCATALOG_COMPILER_APPICON_NAME "")
    target_link_libraries(Hopla PRIVATE
        "-framework Foundation" "-framework UIKit" "-framework OpenGLES" "-framework QuartzCore"
        "-framework AVFoundation" "-framework AudioToolbox" "-framework CoreAudio" "-framework CoreGraphics"
        "-framework CoreMotion" "-framework GameController" "-framework Metal" "-framework CoreHaptics"
        "-framework CoreBluetooth")
    target_link_libraries(Hopla PRIVATE SDL2::SDL2main)
else()
    # 確認用: Linux / Mac のデスクトップで iPad と同じ SDL + OpenGL ES の土台を動かす
    add_executable(Hopla ${HOPLA_SRC} src/platform.c src/mcp.c ${MCP_INC})
    add_custom_command(TARGET Hopla POST_BUILD
        COMMAND ${CMAKE_COMMAND} -E copy ${FONT_FILE} $<TARGET_FILE_DIR:Hopla>/hopla-font.ttf)
endif()

target_include_directories(Hopla PRIVATE src ${CMAKE_CURRENT_BINARY_DIR}/gen)
target_link_libraries(Hopla PRIVATE raylib_sdl lua_static box2d_static)
if(NOT APPLE AND NOT WIN32)
    target_link_libraries(Hopla PRIVATE m dl pthread)
endif()
