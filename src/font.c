// 文字の表示
// 使われた文字だけをその都度アトラスにする。1つのフォントに無い文字 (韓国語・中国語など) は
// 別のフォントから探して混ぜる。フォントのファイルは必要になってから読む。
#if defined(__ANDROID__)
#include "android.h"
#endif
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <math.h>
#include "font.h"
#include "platform.h"

#define STBTT_STATIC
#define STB_TRUETYPE_IMPLEMENTATION
#pragma GCC diagnostic push
#pragma GCC diagnostic ignored "-Wunused-function"
#include "external/stb_truetype.h"
#pragma GCC diagnostic pop

#define MAX_FONTS 24
typedef struct {
    char path[1024];
    unsigned char *data; int size;
    stbtt_fontinfo info;
    int state;   // 0 まだ読んでいない / 1 読んだ / -1 使えない
} FSrc;
// フォント 1 組の状態。0 = いつもの組 (エディタの画面・ゲーム)、1 = エディタがシーンの文字を
// プロジェクトの font.ttf で描く・測るための組 (ゲームと同じ見た目・同じ w・h にするため)
typedef struct FontSet {
    FSrc srcs[MAX_FONTS]; int srcCount;
    Font font; int fontReady, fontIsCustom;
    int *cps; unsigned char *cpFont; int cpCount, cpCap;
    unsigned char cpSeen[0x110000 / 8];
    int fontDirty, baseSz;
    GlyphInfo *gCache; int gCap, gDone;   // 字の絵の覚え (cps と同じ順。gDone 個目まで描いてある)
    float emFix, baseFix;   // calcEmFix を参照
    int pixel;              // ドットフォント: 字の高さ (em) がこの点の数ちょうどで、にじませない (0 ならふつう)
    struct FontSet *smooth; // ドットフォントに無い字 (日本語など) を なめらかに描くための組 (pixel の時だけ。要る時に作る)
} FontSet;
static FontSet sets[2] = { { .baseSz = 48, .emFix = 1, .baseFix = 0.88f }, { .baseSz = 48, .emFix = 1, .baseFix = 0.88f } };
static FontSet *S = &sets[0];
static int gameSetOn = 0;   // 1 の組を読んであるか
#define srcs (S->srcs)
#define srcCount (S->srcCount)
#define font (S->font)
#define fontReady (S->fontReady)
#define fontIsCustom (S->fontIsCustom)
#define cps (S->cps)
#define cpFont (S->cpFont)
#define cpCount (S->cpCount)
#define cpCap (S->cpCap)
#define cpSeen (S->cpSeen)
#define fontDirty (S->fontDirty)
#define baseSz (S->baseSz)
#define emFix (S->emFix)
#define baseFix (S->baseFix)
#define gCache (S->gCache)
#define gCap (S->gCap)
#define gDone (S->gDone)
#define pixelPx (S->pixel)
static void calcEmFix(void);
static void freeGlyphCache(void);
static void rasterPixel(int f, const int *idx, const int *cpList, int n);

static bool loadSrc(int i) {
    FSrc *f = &srcs[i];
    if (f->state) return f->state > 0;
    f->state = -1;
    if (!f->path[0] || !FileExists(f->path)) return false;
    int size = 0; unsigned char *d = LoadFileData(f->path, &size);
    if (!d) return false;
    int off = stbtt_GetFontOffsetForIndex(d, 0);
    if (off < 0 || !stbtt_InitFont(&f->info, d, off)) { UnloadFileData(d); return false; }
    f->data = d; f->size = size; f->state = 1;
    return true;
}

// その文字を持っている最初のフォント (無ければ最初に読めたフォント)
static int fontFor(int cp) {
    int firstOk = -1;
    for (int i = 0; i < srcCount; i++) {
        if (!loadSrc(i)) continue;
        if (firstOk < 0) firstOk = i;
        if (cp < 0x80 && i == firstOk) return i;     // 英数字は1番目のフォントでそろえる
        if (stbtt_FindGlyphIndex(&srcs[i].info, cp) > 0) return i;
    }
    return firstOk;
}

static void addCodepoint(int cp) {
    if (cp < 0 || cp >= 0x110000) return;
    if (cpSeen[cp >> 3] & (1 << (cp & 7))) return;
    cpSeen[cp >> 3] |= (unsigned char)(1 << (cp & 7));
    int fi = fontFor(cp);
    if (fi < 0) return;
    if (cpCount == cpCap) {
        cpCap = cpCap ? cpCap * 2 : 512;
        cps = realloc(cps, sizeof(int) * cpCap);
        cpFont = realloc(cpFont, cpCap);
    }
    cps[cpCount] = cp; cpFont[cpCount] = (unsigned char)fi; cpCount++;
    fontDirty = 1;
}

static void noteText(const char *s) {
    if (!fontIsCustom) return;
    int len = (int)strlen(s), i = 0;
    while (i < len) {
        int sz = 0; int cp = GetCodepointNext(s + i, &sz);
        if (sz <= 0) break;
        if (cp >= 32) addCodepoint(cp);
        i += sz;
    }
}

// 字の絵 (ラスタライズした結果) は字ごとに覚えておき、新しく出てきた字だけを描く。
// 前は新しい字が 1 つ出るたびに全部の字を描き直していて、ヘルプを開くだけで 0.5 秒ほど止まっていた
static void rasterNew(void) {
    if (gCap < cpCount) { gCap = cpCap; gCache = realloc(gCache, sizeof(GlyphInfo) * gCap); }
    int *tmp = malloc(sizeof(int) * (cpCount + 1)), *idx = malloc(sizeof(int) * (cpCount + 1));
    // フォントは「上下の余白込みの高さ」で大きさが決まるので、余白の大きい予備のフォント (Noto CJK・メイリオなど) の字は
    // 1番目のフォントより小さく出てしまう (英語の画面で日本語だけ小さい、英字だけの font.ttf で日本語が小さい)。
    // 予備のフォントは字の高さ (em) が1番目と同じになる大きさで読み、基準線 (ベースライン) もそろえる
    int f0 = -1; for (int f = 0; f < srcCount; f++) if (srcs[f].state > 0) { f0 = f; break; }
    float r0 = 1, b0 = 0;
    if (f0 >= 0) {
        int a, d, gp; stbtt_GetFontVMetrics(&srcs[f0].info, &a, &d, &gp);
        float em = stbtt_ScaleForMappingEmToPixels(&srcs[f0].info, 1);
        if (a - d > 0 && em > 0) { r0 = (float)(a - d) * em; b0 = (float)a * baseSz / (float)(a - d); }
        if (pixelPx > 0) { r0 = 1; b0 = (float)a * stbtt_ScaleForMappingEmToPixels(&srcs[f0].info, (float)pixelPx); }   // em = pixel 点
    }
    for (int i = gDone; i < cpCount; i++) { memset(&gCache[i], 0, sizeof gCache[i]); gCache[i].value = cps[i]; }   // 描けなかった字は空の絵
    for (int f = 0; f < srcCount; f++) {
        if (srcs[f].state <= 0) continue;
        int n = 0;
        for (int i = gDone; i < cpCount; i++) if (cpFont[i] == f) { idx[n] = i; tmp[n++] = cps[i]; }
        if (!n) continue;
        int sz = baseSz; float shift = 0;
        if (pixelPx > 0 && f == f0) { rasterPixel(f, idx, tmp, n); continue; }
        if (f != f0 && f0 >= 0) {
            int a, d, gp; stbtt_GetFontVMetrics(&srcs[f].info, &a, &d, &gp);
            float em = stbtt_ScaleForMappingEmToPixels(&srcs[f].info, 1);
            float rf = (a - d > 0 && em > 0) ? (float)(a - d) * em : 1;   // (上下の高さ) ÷ em
            sz = (int)roundf(baseSz * rf / r0);   // ドットフォントの時は r0 = 1 (1番目の em が baseSz)
            if (sz < baseSz / 2) sz = baseSz / 2;
            if (sz > baseSz * 2) sz = baseSz * 2;
            shift = (float)a * sz / (float)(a - d > 0 ? a - d : 1) - b0;   // 基準線のずれ
        }
        GlyphInfo *g = LoadFontData(srcs[f].data, srcs[f].size, sz, tmp, n, FONT_DEFAULT);
        if (!g) continue;
        for (int i = 0; i < n; i++) { if (shift != 0) g[i].offsetY -= (int)roundf(shift); gCache[idx[i]] = g[i]; }
        free(g);   // 中の画像は gCache に移したので、配列だけ捨てる
    }
    gDone = cpCount;
    free(tmp); free(idx);
}

// ドットフォント: 字の高さ (em) をちょうど pixelPx 点にして描き、半端な濃さの点を 0 か 1 にする。
// (raylib の読み込みは 上下の余白込みの高さで大きさを決めるので、ドットの格子とずれて角がにじむ)
static void rasterPixel(int f, const int *idx, const int *cpList, int n) {
    stbtt_fontinfo *fi = &srcs[f].info;
    float sc = stbtt_ScaleForMappingEmToPixels(fi, (float)pixelPx);
    int asc, desc, gap; stbtt_GetFontVMetrics(fi, &asc, &desc, &gap);
    int top = (int)roundf(asc * sc);
    for (int i = 0; i < n; i++) {
        int cp = cpList[i], adv = 0, lsb = 0, w = 0, h = 0, ox = 0, oy = 0;
        stbtt_GetCodepointHMetrics(fi, cp, &adv, &lsb);
        GlyphInfo g = { 0 };
        g.value = cp; g.advanceX = (int)roundf(adv * sc);
        unsigned char *bm = stbtt_GetCodepointBitmap(fi, sc, sc, cp, &w, &h, &ox, &oy);
        if (bm && w > 0 && h > 0) {
            unsigned char *d = malloc((size_t)w * h);
            for (int k = 0; k < w * h; k++) d[k] = bm[k] >= 128 ? 255 : 0;
            g.image = (Image){ d, w, h, 1, PIXELFORMAT_UNCOMPRESSED_GRAYSCALE };
            g.offsetX = ox; g.offsetY = oy + top;
        } else {   // 空白など: 幅だけの空の絵
            int ew = g.advanceX > 0 ? g.advanceX : 1;
            g.image = (Image){ calloc((size_t)ew * pixelPx, 1), ew, pixelPx, 1, PIXELFORMAT_UNCOMPRESSED_GRAYSCALE };
        }
        if (bm) stbtt_FreeBitmap(bm, NULL);
        gCache[idx[i]] = g;
    }
}

static void rebuildFont(void) {
    if (!fontIsCustom || !fontDirty) return;
    fontDirty = 0;
    // font_base で大きな字の絵にした組は、字が増えると文字の絵 (アトラス) が 8192 四方などになり、
    // 作るのが遅く (ゲームが止まる) スマホでは読めない。4096 四方に収まるよう、字の絵を小さくして作り直す (いつもの 48 まで)
    if (pixelPx == 0 && baseSz > 48) {
        bool shrink = false;
        for (;;) {
            long cell = baseSz + baseSz / 4 + 8;
            if (baseSz <= 48 || (long)cpCount * cell * cell <= 4096L * 4096L / 2) break;
            baseSz = baseSz * 4 / 5 < 48 ? 48 : baseSz * 4 / 5; shrink = true;
        }
        if (shrink) { for (int i = 0; i < gDone; i++) if (gCache[i].image.data) UnloadImage(gCache[i].image); gDone = 0; }
    }
    rasterNew();
    int total = cpCount;
    if (!total) return;
    GlyphInfo *all = malloc(sizeof(GlyphInfo) * (total + 1));   // フォントが持つ分 (UnloadFont で捨てられる) は写しを渡す
    for (int i = 0; i < total; i++) { all[i] = gCache[i]; all[i].image = gCache[i].image.data ? ImageCopy(gCache[i].image) : (Image){ 0 }; }
    Rectangle *recs = NULL;
    Image atlas = GenImageFontAtlas(all, &recs, total, baseSz, 4, 0);
    Font nf = { 0 };
    nf.baseSize = baseSz; nf.glyphCount = total; nf.glyphPadding = 4;
    nf.glyphs = all; nf.recs = recs;
    nf.texture = LoadTextureFromImage(atlas);
    UnloadImage(atlas);
    if (nf.texture.id == 0) { UnloadFont(nf); return; }
    if (pixelPx > 0) SetTextureFilter(nf.texture, TEXTURE_FILTER_POINT);   // ドットをそのまま拡大する
    else { GenTextureMipmaps(&nf.texture); SetTextureFilter(nf.texture, TEXTURE_FILTER_TRILINEAR); }
    if (fontReady && fontIsCustom) UnloadFont(font);
    font = nf; fontReady = 1;
}
static void freeGlyphCache(void) {
    for (int i = 0; i < gDone; i++) if (gCache[i].image.data) UnloadImage(gCache[i].image);
    free(gCache); gCache = NULL; gCap = gDone = 0;
}

static void addSrc(const char *p) {
    if (!p || !p[0] || srcCount >= MAX_FONTS) return;
    for (int i = 0; i < srcCount; i++) if (strcmp(srcs[i].path, p) == 0) return;
    memset(&srcs[srcCount], 0, sizeof srcs[0]);
    snprintf(srcs[srcCount].path, sizeof srcs[0].path, "%s", p);
    srcCount++;
}

#define WF "C:/Windows/Fonts/"
static const char *JA[] = { WF "meiryo.ttc", WF "YuGothM.ttc", WF "BIZ-UDGothicR.ttc", WF "msgothic.ttc", NULL };
static const char *SC[] = { WF "msyh.ttc", WF "simsun.ttc", NULL };
static const char *TC[] = { WF "msjh.ttc", WF "mingliu.ttc", NULL };
static const char *KO[] = { WF "malgun.ttf", WF "gulim.ttc", NULL };
static const char *LA[] = { WF "segoeui.ttf", WF "arial.ttf", NULL };
static const char *LX[] = {   // Linux (開発・確認用)
    "/usr/share/fonts/opentype/noto/NotoSansCJK-Regular.ttc",
    "/usr/share/fonts/truetype/fonts-japanese-gothic.ttf",
    "/usr/share/fonts/truetype/wqy/wqy-zenhei.ttc",
    "/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf", NULL };

static void addList(const char **l) { for (int i = 0; l[i]; i++) addSrc(l[i]); }

void font_init(const char *gameDir, int baseSize, const char *lang) {
    baseSz = baseSize;
    freeGlyphCache();
    srcCount = 0; cpCount = 0; memset(cpSeen, 0, sizeof cpSeen);
    char p[2048];
    // ゲームのフォルダのフォントが最優先
    if (gameDir) {
        snprintf(p, sizeof p, "%s/font.ttf", gameDir); if (FileExists(p)) addSrc(p);
        snprintf(p, sizeof p, "%s/font.otf", gameDir); if (FileExists(p)) addSrc(p);
    }
    if (!lang) lang = "ja";
#if defined(__ANDROID__)
    // Android: apk に入れた hopla-font.ttf (内部フォルダに広げてある)。足りない字は端末のフォントで
    { char fp[1100]; snprintf(fp, sizeof fp, "%s/hopla-font.ttf", android_data_dir()); addSrc(fp); }
    addSrc("/system/fonts/NotoSansCJK-Regular.ttc");
    (void)JA; (void)SC; (void)TC; (void)KO; (void)LX; (void)LA; (void)addList;
#elif defined(__EMSCRIPTEN__)
    // ブラウザ: パソコンのフォントは読めないので、ページと一緒に置いた hopla-font.ttf を使う
    addSrc("/hopla-font.ttf");
    (void)JA; (void)SC; (void)TC; (void)KO; (void)LX; (void)LA; (void)addList;
#else
    // 言語に合った字形のフォントを先に、残りは足りない文字の予備として後ろに並べる
    if (strncmp(lang, "zh-Hant", 7) == 0) { addList(TC); addList(SC); addList(JA); addList(KO); }
    else if (strncmp(lang, "zh", 2) == 0) { addList(SC); addList(TC); addList(JA); addList(KO); }
    else if (strncmp(lang, "ko", 2) == 0) { addList(KO); addList(JA); addList(SC); addList(TC); }
    else if (strncmp(lang, "ja", 2) == 0) { addList(JA); addList(SC); addList(TC); addList(KO); }
    else { addSrc("/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf"); addList(LA); addList(JA); addList(SC); addList(TC); addList(KO); }
    addList(LA);
    addList(LX);
#endif
    // 同梱フォント (どれも無い時用)
    if (plat_resource_dir()[0]) { snprintf(p, sizeof p, "%shopla-font.ttf", plat_resource_dir()); addSrc(p); }

    fontIsCustom = 0;
    for (int i = 0; i < srcCount; i++) if (loadSrc(i)) { fontIsCustom = 1; break; }
    if (fontIsCustom) {
        for (int c = 32; c < 127; c++) addCodepoint(c);
        rebuildFont();
        if (fontReady) { calcEmFix(); return; }
        fontIsCustom = 0;
    }
    font = GetFontDefault(); fontReady = 1; emFix = 1;
}

// Windows のメイリオや Segoe UI は上下の余白が大きく、同じ大きさでも字が小さく見える。
// 1番目のフォントの字の高さ (em) が指定の大きさになるように拡大し、基準線の位置もそろえる

static void calcEmFix(void) {
    emFix = 1; baseFix = 0.88f;
    if (!fontIsCustom || pixelPx > 0) return;
    for (int i = 0; i < srcCount; i++) {
        if (srcs[i].state <= 0) continue;
        int asc, desc, gap; stbtt_GetFontVMetrics(&srcs[i].info, &asc, &desc, &gap);
        float em = stbtt_ScaleForMappingEmToPixels(&srcs[i].info, 1), ph = stbtt_ScaleForPixelHeight(&srcs[i].info, 1);
        float f = em > 0 && ph > 0 ? em / ph : 1;
        if (f > 1.2f) { emFix = fminf(f, 1.6f); baseFix = asc * ph; }
        break;
    }
}

static int boldOn = 0;
// 太字: 少しずらして重ねて描く (どの言語のフォントでも使える)
void font_set_bold(int on) { boldOn = on; }
static float boldOff(float size) { return boldOn ? fmaxf(0.6f, size / 26.0f) : 0; }

static void drawPlain(const char *s, float x, float y, float size, Color c);
static Vector2 measurePlain(const char *s, float size);
// ---- ドットフォントに無い字 ----
// ドットの組は字をドットの大きさ (8 点など) で持つので、そのフォントに無い字 (日本語など) まで
// そこで描くと ひどく角ばる。無い字は「なめらかな組」(同じフォントの並び、ふつうの読み方) で描き、
// 字の高さ (em) と基準線をドットの字にそろえる
static int pixF0(void) { for (int f = 0; f < srcCount; f++) if (srcs[f].state > 0) return f; return -1; }
static bool inPixelFont(int f0, int cp) { return cp < 0x80 || cp == '\n' || (f0 >= 0 && stbtt_FindGlyphIndex(&srcs[f0].info, cp) > 0); }
static FontSet *smoothSet(void) {
    if (S->smooth) return S->smooth;
    FontSet *P = S, *T = calloc(1, sizeof(FontSet));
    if (!T) return NULL;
    int nb = srcCount; static char paths[MAX_FONTS][1024];
    for (int i = 0; i < nb; i++) memcpy(paths[i], srcs[i].path, sizeof paths[i]);
    S = T; baseSz = 48; emFix = 1; baseFix = 0.88f;
    for (int i = 0; i < nb; i++) addSrc(paths[i]);
    fontIsCustom = srcCount > 0 && loadSrc(0);
    if (fontIsCustom) { for (int c = 32; c < 127; c++) addCodepoint(c); rebuildFont(); if (fontReady) calcEmFix(); else fontIsCustom = 0; }
    bool ok = fontIsCustom && fontReady;
    if (!ok) { font_free(); free(T); T = NULL; }
    S = P; P->smooth = T;
    return T;
}
// なめらかな組で 字の高さ size (em) の字を、ドットの字と同じ基準線に置く: 呼ぶ大きさ X と y のずれ
static bool smoothPlace(FontSet *T, float size, float *X, float *dy) {
    int f0 = pixF0(); if (f0 < 0) return false;
    int a, d, gp; stbtt_GetFontVMetrics(&srcs[f0].info, &a, &d, &gp);
    float em1 = stbtt_ScaleForMappingEmToPixels(&srcs[f0].info, 1);
    if (a - d <= 0 || em1 <= 0) return false;
    float R = (a - d) * em1, A = (float)a / (a - d);   // (上下の高さ) ÷ em、ascent ÷ (上下の高さ)
    FontSet *P = S; S = T; float te = emFix, tb = baseFix; S = P;   // T の値 (名前が #define と重なるので S を通す)
    float x = size * R / te, sz = x * te;
    float adj = te != 1 ? sz * tb - x * 0.88f : 0;
    *X = x; *dy = size * A * R - sz * A + adj;   // ドットの基準線 (em で a) と なめらかな組の基準線を合わせる
    return true;
}
// 字のかたまり (ドットの字か、そうでないか) ごとに描く・測る。draw = false なら幅だけ
static float pixelRuns(const char *s, float x, float y, float size, Color c, bool draw) {
    int f0 = pixF0(), len = (int)strlen(s), i = 0;
    float cx = x, cy = y, maxW = 0;
    char buf[1024];
    while (i < len) {
        int sz0 = 0, cp = GetCodepointNext(s + i, &sz0); if (sz0 <= 0) break;
        if (cp == '\n') { if (cx - x > maxW) maxW = cx - x; cx = x; cy += size + 2; i += sz0; continue; }
        bool pix = inPixelFont(f0, cp);
        int j = i, n = 0;
        while (j < len) {
            int z = 0, q = GetCodepointNext(s + j, &z); if (z <= 0 || q == '\n' || inPixelFont(f0, q) != pix || n + z >= (int)sizeof buf) break;
            memcpy(buf + n, s + j, z); n += z; j += z;
        }
        if (j == i) { j = i + sz0; memcpy(buf, s + i, sz0 < (int)sizeof buf ? sz0 : 0); n = sz0; }
        buf[n] = 0;
        float w = 0;
        if (pix) { if (draw) drawPlain(buf, cx, cy, size, c); w = measurePlain(buf, size).x; }
        else {
            FontSet *P = S, *T = smoothSet(); float X = size, dy = 0;
            if (T && smoothPlace(T, size, &X, &dy)) {
                S = T;
                if (draw) drawPlain(buf, cx, cy + dy, X, c);
                w = measurePlain(buf, X).x;
                S = P;
            } else { if (draw) drawPlain(buf, cx, cy, size, c); w = measurePlain(buf, size).x; }
        }
        cx += w; i = j;
    }
    if (cx - x > maxW) maxW = cx - x;
    return maxW;
}
static bool needRuns(const char *s) {   // ドットの組で、ドットのフォントに無い字がある
    if (pixelPx <= 0) return false;
    int f0 = pixF0(), len = (int)strlen(s), i = 0;
    while (i < len) { int z = 0, cp = GetCodepointNext(s + i, &z); if (z <= 0) break; if (!inPixelFont(f0, cp)) return true; i += z; }
    return false;
}

void font_draw(const char *s, float x, float y, float size, Color c) {
    if (needRuns(s)) { if (pixelPx > 0) { x = roundf(x); y = roundf(y); } pixelRuns(s, x, y, size, c, true); return; }
    drawPlain(s, x, y, size, c);
}
static void drawPlain(const char *s, float x, float y, float size, Color c) {
    noteText(s); rebuildFont();
    float sz = size * emFix;
    if (emFix != 1) y -= sz * baseFix - size * 0.88f;   // 基準線を余白の少ないフォントと同じ所に
    float sp = fontIsCustom ? 0 : size / 10.0f;
    float b = boldOff(size);
    if (pixelPx > 0) { x = roundf(x); y = roundf(y); }   // ドットを点の格子にそろえる
    DrawTextEx(font, s, (Vector2){ x, y }, sz, sp, c);
    if (b > 0) DrawTextEx(font, s, (Vector2){ x + b, y }, sz, sp, c);
}

// 長い文章を描く前に、使う字をまとめて覚えさせる (字の表を 1 回で作り直せる)
void font_prepare(const char *s) { if (s) noteText(s); }

Vector2 font_measure(const char *s, float size) {
    if (needRuns(s)) { Vector2 m = measurePlain(s, size); m.x = pixelRuns(s, 0, 0, size, WHITE, false); return m; }
    return measurePlain(s, size);
}
static Vector2 measurePlain(const char *s, float size) {
    noteText(s); rebuildFont();
    Vector2 m = MeasureTextEx(font, s, size * emFix, fontIsCustom ? 0 : size / 10.0f);
    m.x += boldOff(size);
    m.y /= emFix;
    return m;
}

void font_free(void) {
    if (S->smooth) { FontSet *P = S; S = P->smooth; font_free(); free(S); S = P; S->smooth = NULL; }
    if (fontIsCustom && fontReady) UnloadFont(font);
    for (int i = 0; i < srcCount; i++) if (srcs[i].data) UnloadFileData(srcs[i].data);
    srcCount = 0; fontReady = 0; fontIsCustom = 0;
    freeGlyphCache();
    free(cps); free(cpFont); cps = NULL; cpFont = NULL; cpCount = cpCap = 0;
}

// エディタ用: プロジェクトに font.ttf / font.otf があれば、シーンの文字用の組をそれで読む。無ければ組を捨てる
void font_game_init(const char *gameDir, const char *lang, int pixel, int base) {
    FontSet *keep = S;
    S = &sets[0]; int bs = baseSz;
    S = &sets[1];
    if (gameSetOn) font_free();
    gameSetOn = 0;
    char p[2048]; bool has = false;
    if (gameDir && gameDir[0]) {
        snprintf(p, sizeof p, "%s/font.ttf", gameDir); if (FileExists(p)) has = true;
        snprintf(p, sizeof p, "%s/font.otf", gameDir); if (FileExists(p)) has = true;
    }
    if (has) {
        pixelPx = pixel > 0 && pixel <= 256 ? pixel : 0;   // project.lua の font_pixel (ゲームと同じにじませない字)
        font_init(gameDir, pixelPx > 0 ? pixelPx : (base >= 16 && base <= 256 ? base : bs), lang);
        // 読めなかった時 (こわれたファイル) は、いつもの組を使う
        if (fontIsCustom && srcCount > 0 && srcs[0].state > 0) gameSetOn = 1;
        else font_free();
    }
    S = keep;
}
// 1 にすると、次に 0 にするまでの font_draw・font_measure がプロジェクトのフォントになる (無ければ何もしない)
void font_use_game(int on) { S = (on && gameSetOn) ? &sets[1] : &sets[0]; }
int font_game_loaded(void) { return gameSetOn; }

// ---- ゲームが使う ほかのフォント (text の 7 番目・font_pixel) ----
// 1 つのファイル + ドットの大きさ (+ 字の絵の大きさ) ごとに 1 組。足りない字は いつもの組と同じフォントから探す
// 戻り値: 組の番号 / FONT_ERR_READ (読めない) / FONT_ERR_MISSING (ファイルが無い) / FONT_ERR_LIMIT (組が多すぎる)
typedef struct { char path[1024]; int pixel, base; FontSet *set; } XFont;
static XFont xfonts[MAX_XFONTS]; static int xfCount = 0;
int font_load_file(const char *path, int pixel, int base) {
    if (pixel > 0 || base < 16 || base > 256) base = 0;   // ドットフォントは pixel の大きさで作るので base は使わない
    if (!path) return FONT_ERR_MISSING;
    for (int i = 0; i < xfCount; i++) if (xfonts[i].pixel == pixel && xfonts[i].base == base && strcmp(xfonts[i].path, path) == 0) return xfonts[i].set ? i : FONT_ERR_READ;
    if (!FileExists(path)) return FONT_ERR_MISSING;
    if (xfCount >= MAX_XFONTS) return FONT_ERR_LIMIT;
    XFont *x = &xfonts[xfCount];
    snprintf(x->path, sizeof x->path, "%s", path); x->pixel = pixel; x->base = base; x->set = NULL;
    FontSet *keep = S;
    FontSet *fs = calloc(1, sizeof(FontSet));
    if (!fs) return FONT_ERR_READ;
    // 足りない字の予備: いつもの組と同じフォント
    S = &sets[0];
    int nb = srcCount; static char basePaths[MAX_FONTS][1024];
    for (int i = 0; i < nb; i++) memcpy(basePaths[i], srcs[i].path, sizeof basePaths[i]);
    S = fs;
    baseSz = pixel > 0 ? pixel : base > 0 ? base : 48; emFix = 1; baseFix = 0.88f; pixelPx = pixel;
    addSrc(path);
    for (int i = 0; i < nb; i++) addSrc(basePaths[i]);
    fontIsCustom = srcCount > 0 && loadSrc(0);
    if (fontIsCustom) {
        for (int c = 32; c < 127; c++) addCodepoint(c);
        rebuildFont();
        if (fontReady) calcEmFix(); else fontIsCustom = 0;
    }
    bool ok = fontIsCustom && fontReady;
    if (!ok) { font_free(); free(fs); fs = NULL; }
    S = keep;
    x->set = fs; xfCount++;
    return ok ? xfCount - 1 : FONT_ERR_READ;
}
// 番号の組で描く・測る (-1 でいつもの組に戻す)
void font_use(int idx) { S = (idx >= 0 && idx < xfCount && xfonts[idx].set) ? xfonts[idx].set : &sets[0]; }
void font_free_files(void) {
    FontSet *keep = S;
    for (int i = 0; i < xfCount; i++) if (xfonts[i].set) { S = xfonts[i].set; font_free(); free(xfonts[i].set); }
    xfCount = 0; S = keep == &sets[0] || keep == &sets[1] ? keep : &sets[0];
}

// 幅 maxW で折り返して描く (draw=false なら高さを測るだけ)。使った高さを返す
// 英語などは単語の切れ目で、日本語・中国語などはどの文字の後でも折り返す
float font_draw_wrapped(const char *s, float x, float y, float maxW, float size, float lineH, Color c, bool draw) {
    float cy = y;
    const char *p = s;
    if (!s || !*s) return 0;
    while (*p) {
        const char *start = p, *q = p, *lastBreak = NULL;
        float w = 0;
        while (*q && *q != '\n') {
            int sz = 0; int cp = GetCodepointNext(q, &sz); if (sz <= 0) sz = 1;
            char ch[8]; memcpy(ch, q, sz); ch[sz] = 0;
            float cw = font_measure(ch, size).x;
            if (w + cw > maxW && q > start) {
                // 句読点や閉じカッコは行頭にしない (少しはみ出しても前の行に入れる)
                bool closer = cp == 0x3001 || cp == 0x3002 || cp == 0xFF0C || cp == 0xFF0E || cp == 0xFF09 || cp == 0x300D || cp == 0x300F
                           || cp == 0xFF01 || cp == 0xFF1F || cp == 0x3009 || cp == 0x300B || cp == 0x3011 || cp == 0x30FC || cp == 0xFF1A;
                if (closer) { q += sz; lastBreak = q; break; }
                if (cp >= 0x2E80) lastBreak = q;
                break;
            }
            w += cw;
            q += sz;
            if (cp == ' ' || cp >= 0x2E80) lastBreak = q;
        }
        const char *end = (!*q || *q == '\n') ? q : (lastBreak && lastBreak > start ? lastBreak : q);
        if (draw) {
            char line[2048]; size_t n = (size_t)(end - start); if (n >= sizeof line) n = sizeof line - 1;
            memcpy(line, start, n); line[n] = 0;
            while (n > 0 && line[n - 1] == ' ') line[--n] = 0;
            font_draw(line, x, cy, size, c);
        }
        cy += lineH;
        p = end;
        if (*p == '\n') p++;
        else while (*p == ' ') p++;
    }
    return cy - y;
}

// 日本語入力の変換中の文字を カーソルの所に描く (x, y はカーソルの左上、h は行の高さ。エディタの座標)
// 変換の候補の窓も ここに出るよう OS に伝える
#include "settings.h"
void ime_draw(float x, float y, float h, float size) {
    plat_ime_caret(x * g_uiScale, (y + h) * g_uiScale, h * g_uiScale);
    const char *p = plat_ime_preedit();
    if (!p || !p[0]) return;
    Vector2 m = font_measure(p, size);
    Color bg = { 0xE0, 0xF4, 0xF8, 255 }, line = { 0x00, 0x92, 0xB8, 255 }, ink = { 0x1F, 0x2D, 0x33, 255 };
    DrawRectangle((int)x, (int)y, (int)m.x + 4, (int)h, bg);
    font_draw(p, x + 2, y + (h - size) / 2 - 1, size, ink);
    DrawRectangle((int)x + 1, (int)(y + h - 3), (int)m.x + 2, 2, line);
    DrawRectangle((int)(x + m.x + 3), (int)y + 2, 2, (int)h - 4, line);   // 変換中のカーソル
}
