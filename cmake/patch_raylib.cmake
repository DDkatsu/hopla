# raylib に .ttc (メイリオ・ヒラギノなどのフォント集) を読めるようにする小さな変更を当てる
file(READ src/rtext.c T)
string(REPLACE "stbtt_InitFont(&fontInfo, (unsigned char *)fileData, 0)"
  "stbtt_InitFont(&fontInfo, (unsigned char *)fileData, (stbtt_GetFontOffsetForIndex((unsigned char *)fileData, 0) < 0) ? 0 : stbtt_GetFontOffsetForIndex((unsigned char *)fileData, 0))" T "${T}")
string(REPLACE "TextIsEqual(fileExtLower, \".otf\"))" "TextIsEqual(fileExtLower, \".otf\") || TextIsEqual(fileExtLower, \".ttc\"))" T "${T}")
file(WRITE src/rtext.c "${T}")
file(READ src/config.h C)
string(REPLACE "//#define SUPPORT_FILEFORMAT_JPG      1" "#define SUPPORT_FILEFORMAT_JPG      1" C "${C}")
file(WRITE src/config.h "${C}")
