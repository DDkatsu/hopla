#ifndef HOPLA_TEXTFILE_H
#define HOPLA_TEXTFILE_H
// 文字ファイルを UTF-8 の文字列として読む (raylib.h のあとで include する)。
// ・先頭の BOM (EF BB BF) は取る (Lua は読めず「unexpected symbol near '<\239>'」で止まる)
// ・メモ帳の「UTF-16 LE / BE」(先頭 FF FE / FE FF) は UTF-8 に直す
// ・改行の CR LF は LF にする (Windows の LoadFileText と同じ)
// 返した文字列は UnloadFileText で消す。読めない時は NULL。
#include <string.h>
static inline char *hopla_load_text(const char *path) {
    int n = 0;
    unsigned char *d = LoadFileData(path, &n);
    if (!d) return NULL;
    char *out;
    size_t k = 0;
    if (n >= 2 && ((d[0] == 0xFF && d[1] == 0xFE) || (d[0] == 0xFE && d[1] == 0xFF))) {
        int le = d[0] == 0xFF;
        out = (char *)MemAlloc((unsigned int)(n / 2) * 3 + 4);
        for (int i = 2; i + 1 < n; i += 2) {
            unsigned c = le ? (unsigned)(d[i] | d[i + 1] << 8) : (unsigned)(d[i] << 8 | d[i + 1]);
            if (c >= 0xD800 && c < 0xDC00 && i + 3 < n) {   // 2 つ組 (絵文字など)
                unsigned c2 = le ? (unsigned)(d[i + 2] | d[i + 3] << 8) : (unsigned)(d[i + 2] << 8 | d[i + 3]);
                if (c2 >= 0xDC00 && c2 < 0xE000) { c = 0x10000 + ((c - 0xD800) << 10) + (c2 - 0xDC00); i += 2; }
            }
            if (c == 0) c = 0xFFFD;
            if (c < 0x80) out[k++] = (char)c;
            else if (c < 0x800) { out[k++] = (char)(0xC0 | c >> 6); out[k++] = (char)(0x80 | (c & 63)); }
            else if (c < 0x10000) { out[k++] = (char)(0xE0 | c >> 12); out[k++] = (char)(0x80 | (c >> 6 & 63)); out[k++] = (char)(0x80 | (c & 63)); }
            else { out[k++] = (char)(0xF0 | c >> 18); out[k++] = (char)(0x80 | (c >> 12 & 63)); out[k++] = (char)(0x80 | (c >> 6 & 63)); out[k++] = (char)(0x80 | (c & 63)); }
        }
    } else {
        int b = (n >= 3 && d[0] == 0xEF && d[1] == 0xBB && d[2] == 0xBF) ? 3 : 0;
        out = (char *)MemAlloc((unsigned int)(n - b) + 1);
        memcpy(out, d + b, (size_t)(n - b));
        k = (size_t)(n - b);
    }
    out[k] = 0;
    UnloadFileData(d);
    size_t j = 0;   // CR LF → LF
    for (size_t i = 0; i < k; i++) if (!(out[i] == '\r' && out[i + 1] == '\n')) out[j++] = out[i];
    out[j] = 0;
    return out;
}
// UTF-8 として正しいか (Shift-JIS などで保存したファイルを見分ける)
static inline int hopla_is_utf8(const char *s) {
    const unsigned char *p = (const unsigned char *)s;
    while (*p) {
        if (*p < 0x80) { p++; continue; }
        int m = (*p & 0xE0) == 0xC0 ? 1 : (*p & 0xF0) == 0xE0 ? 2 : (*p & 0xF8) == 0xF0 ? 3 : -1;
        if (m < 0 || *p == 0xC0 || *p == 0xC1) return 0;
        for (int i = 1; i <= m; i++) if ((p[i] & 0xC0) != 0x80) return 0;
        p += m + 1;
    }
    return 1;
}
#endif
