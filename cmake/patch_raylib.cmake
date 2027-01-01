# raylib に .ttc (メイリオ・ヒラギノなどのフォント集) を読めるようにする小さな変更を当てる
file(READ src/rtext.c T)
set(T_0 "${T}")
string(REPLACE "stbtt_InitFont(&fontInfo, (unsigned char *)fileData, 0)"
  "stbtt_InitFont(&fontInfo, (unsigned char *)fileData, (stbtt_GetFontOffsetForIndex((unsigned char *)fileData, 0) < 0) ? 0 : stbtt_GetFontOffsetForIndex((unsigned char *)fileData, 0))" T "${T}")
string(REPLACE "TextIsEqual(fileExtLower, \".otf\"))" "TextIsEqual(fileExtLower, \".otf\") || TextIsEqual(fileExtLower, \".ttc\"))" T "${T}")
if(NOT T STREQUAL T_0)   # 変わった時だけ書く (毎回書くと raylib を毎回作り直すことになる)
  file(WRITE src/rtext.c "${T}")
endif()
file(READ src/config.h C)
set(C_0 "${C}")
string(REPLACE "//#define SUPPORT_FILEFORMAT_JPG      1" "#define SUPPORT_FILEFORMAT_JPG      1" C "${C}")
if(NOT C STREQUAL C_0)   # 変わった時だけ書く (毎回書くと raylib を毎回作り直すことになる)
  file(WRITE src/config.h "${C}")
endif()
# Android: 絶対パス (/data/... ) のファイルは そのまま開く (元は内部フォルダの名前を前に付けてしまう)
file(READ src/utils.c U)
set(U_0 "${U}")
string(REPLACE "FILE *android_fopen(const char *fileName, const char *mode)\n{\n    if (mode[0] == 'w')"
  "FILE *android_fopen(const char *fileName, const char *mode)\n{\n    if (fileName[0] == '/') {\n        #undef fopen\n        return fopen(fileName, mode);\n        #define fopen(name, mode) android_fopen(name, mode)\n    }\n    if (mode[0] == 'w')" U "${U}")
if(NOT U STREQUAL U_0)   # 変わった時だけ書く (毎回書くと raylib を毎回作り直すことになる)
  file(WRITE src/utils.c "${U}")
endif()
# 窓 (OpenGL) を作れなかった時に、そのまま先へ進んで落ちないようにする (呼んだ側が IsWindowReady() で確かめて知らせる)
file(READ src/rcore.c R)
set(R_0 "${R}")
string(REPLACE "    InitPlatform();\n    //------" "    if (InitPlatform() != 0) { TRACELOG(LOG_WARNING, \"SYSTEM: Failed to initialize platform\"); return; }\n    //------" R "${R}")
if(NOT R STREQUAL R_0)   # 変わった時だけ書く (毎回書くと raylib を毎回作り直すことになる)
  file(WRITE src/rcore.c "${R}")
endif()
# ブラウザ: スマホの細かい画素 (devicePixelRatio) で描く。キャンバスの中身を 見た目の大きさ×倍率 にして、見た目の大きさは CSS で保つ
#   倍率は Hopla が Module.hoplaDpr に入れる (runtime.c の webSetup)。マウスの位置の計算 (GLFW) にも新しい大きさを教える
file(READ src/platforms/rcore_web.c W)
set(W_0 "${W}")
string(REPLACE "    int width = EM_ASM_INT( return window.innerWidth; );\n    int height = EM_ASM_INT( return window.innerHeight; );"
  "    int width = EM_ASM_INT( return Math.round(window.innerWidth*(Module.hoplaDpr||1)); );\n    int height = EM_ASM_INT( return Math.round(window.innerHeight*(Module.hoplaDpr||1)); );" W "${W}")
string(REPLACE "    emscripten_set_canvas_element_size(\"#canvas\", width, height);\n\n    SetupViewport(width, height);"
  "    emscripten_set_canvas_element_size(\"#canvas\", width, height);\n    EM_ASM({ var c = Module.canvas; c.style.width = window.innerWidth + \"px\"; c.style.height = window.innerHeight + \"px\"; if (typeof GLFW !== \"undefined\" && GLFW.active) { GLFW.active.width = $0; GLFW.active.height = $1; } }, width, height);\n\n    SetupViewport(width, height);" W "${W}")
if(NOT W STREQUAL W_0)   # 変わった時だけ書く (毎回書くと raylib を毎回作り直すことになる)
  file(WRITE src/platforms/rcore_web.c "${W}")
endif()
# VAO の無いブラウザ (WebGL1 で OES_vertex_array_object が無い時) に、シェーダーに無い頂点の項目 (法線など、場所 -1) を
#   毎回つなごうとして WebGL のエラーを出し続けていた。場所が -1 の時はつながない
file(READ src/rlgl.h G)
set(G_0 "${G}")
foreach(K TEXCOORD01 NORMAL COLOR)
  string(REGEX REPLACE "\n                glVertexAttribPointer\\(RLGL\\.State\\.currentShaderLocs\\[RL_SHADER_LOC_VERTEX_${K}\\], ([^;]*)\\);\n                glEnableVertexAttribArray\\(RLGL\\.State\\.currentShaderLocs\\[RL_SHADER_LOC_VERTEX_${K}\\]\\);"
    "\n                if (RLGL.State.currentShaderLocs[RL_SHADER_LOC_VERTEX_${K}] != -1) { glVertexAttribPointer(RLGL.State.currentShaderLocs[RL_SHADER_LOC_VERTEX_${K}], \\1); glEnableVertexAttribArray(RLGL.State.currentShaderLocs[RL_SHADER_LOC_VERTEX_${K}]); }" G "${G}")
endforeach()
if(NOT G STREQUAL G_0)
  file(WRITE src/rlgl.h "${G}")
endif()
