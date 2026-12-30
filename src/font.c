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
typedef struct {
    FSrc srcs[MAX_FONTS]; int srcCount;
    Font font; int fontReady, fontIsCustom;
    int *cps; unsigned char *cpFont; int cpCount, cpCap;
    unsigned char cpSeen[0x110000 / 8];
    int fontDirty, baseSz;
    GlyphInfo *gCache; int gCap, gDone;   // 字の絵の覚え (cps と同じ順。gDone 個目まで描いてある)
    float emFix, baseFix;   // calcEmFix を参照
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
static void calcEmFix(void);
static void freeGlyphCache(void);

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
    }
    for (int i = gDone; i < cpCount; i++) { memset(&gCache[i], 0, sizeof gCache[i]); gCache[i].value = cps[i]; }   // 描けなかった字は空の絵
    for (int f = 0; f < srcCount; f++) {
        if (srcs[f].state <= 0) continue;
        int n = 0;
        for (int i = gDone; i < cpCount; i++) if (cpFont[i] == f) { idx[n] = i; tmp[n++] = cps[i]; }
        if (!n) continue;
        int sz = baseSz; float shift = 0;
        if (f != f0 && f0 >= 0) {
            int a, d, gp; stbtt_GetFontVMetrics(&srcs[f].info, &a, &d, &gp);
            float em = stbtt_ScaleForMappingEmToPixels(&srcs[f].info, 1);
            float rf = (a - d > 0 && em > 0) ? (float)(a - d) * em : 1;   // (上下の高さ) ÷ em
            sz = (int)roundf(baseSz * rf / r0);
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

static void rebuildFont(void) {
    if (!fontIsCustom || !fontDirty) return;
    fontDirty = 0;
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
    GenTextureMipmaps(&nf.texture);
    SetTextureFilter(nf.texture, TEXTURE_FILTER_TRILINEAR);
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
    if (!fontIsCustom) return;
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

void font_draw(const char *s, float x, float y, float size, Color c) {
    noteText(s); rebuildFont();
    float sz = size * emFix;
    if (emFix != 1) y -= sz * baseFix - size * 0.88f;   // 基準線を余白の少ないフォントと同じ所に
    float sp = fontIsCustom ? 0 : size / 10.0f;
    float b = boldOff(size);
    DrawTextEx(font, s, (Vector2){ x, y }, sz, sp, c);
    if (b > 0) DrawTextEx(font, s, (Vector2){ x + b, y }, sz, sp, c);
}

// 長い文章を描く前に、使う字をまとめて覚えさせる (字の表を 1 回で作り直せる)
void font_prepare(const char *s) { if (s) noteText(s); }

Vector2 font_measure(const char *s, float size) {
    noteText(s); rebuildFont();
    Vector2 m = MeasureTextEx(font, s, size * emFix, fontIsCustom ? 0 : size / 10.0f);
    m.x += boldOff(size);
    m.y /= emFix;
    return m;
}

void font_free(void) {
    if (fontIsCustom && fontReady) UnloadFont(font);
    for (int i = 0; i < srcCount; i++) if (srcs[i].data) UnloadFileData(srcs[i].data);
    srcCount = 0; fontReady = 0; fontIsCustom = 0;
    freeGlyphCache();
    free(cps); free(cpFont); cps = NULL; cpFont = NULL; cpCount = cpCap = 0;
}

// エディタ用: プロジェクトに font.ttf / font.otf があれば、シーンの文字用の組をそれで読む。無ければ組を捨てる
void font_game_init(const char *gameDir, const char *lang) {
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
        font_init(gameDir, bs, lang);
        // 読めなかった時 (こわれたファイル) は、いつもの組を使う
        if (fontIsCustom && srcCount > 0 && srcs[0].state > 0) gameSetOn = 1;
        else font_free();
    }
    S = keep;
}
// 1 にすると、次に 0 にするまでの font_draw・font_measure がプロジェクトのフォントになる (無ければ何もしない)
void font_use_game(int on) { S = (on && gameSetOn) ? &sets[1] : &sets[0]; }
int font_game_loaded(void) { return gameSetOn; }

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
