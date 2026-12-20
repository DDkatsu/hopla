# raylib に .ttc (メイリオ・ヒラギノなどのフォント集) を読めるようにする小さな変更を当てる
file(READ src/rtext.c T)
string(REPLACE "stbtt_InitFont(&fontInfo, (unsigned char *)fileData, 0)"
  "stbtt_InitFont(&fontInfo, (unsigned char *)fileData, (stbtt_GetFontOffsetForIndex((unsigned char *)fileData, 0) < 0) ? 0 : stbtt_GetFontOffsetForIndex((unsigned char *)fileData, 0))" T "${T}")
string(REPLACE "TextIsEqual(fileExtLower, \".otf\"))" "TextIsEqual(fileExtLower, \".otf\") || TextIsEqual(fileExtLower, \".ttc\"))" T "${T}")
file(WRITE src/rtext.c "${T}")
file(READ src/config.h C)
string(REPLACE "//#define SUPPORT_FILEFORMAT_JPG      1" "#define SUPPORT_FILEFORMAT_JPG      1" C "${C}")
file(WRITE src/config.h "${C}")
# Android: 絶対パス (/data/... ) のファイルは そのまま開く (元は内部フォルダの名前を前に付けてしまう)
file(READ src/utils.c U)
string(REPLACE "FILE *android_fopen(const char *fileName, const char *mode)\n{\n    if (mode[0] == 'w')"
  "FILE *android_fopen(const char *fileName, const char *mode)\n{\n    if (fileName[0] == '/') {\n        #undef fopen\n        return fopen(fileName, mode);\n        #define fopen(name, mode) android_fopen(name, mode)\n    }\n    if (mode[0] == 'w')" U "${U}")
file(WRITE src/utils.c "${U}")
