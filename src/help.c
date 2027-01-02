// ヘルプの画面
// 文章は言語ファイルの help[ページ] にあり、次の簡単な書き方で書く:
//   # 見出し   ## 小見出し   - 箇条書き   > コード (続けた行はひとつの枠になる)   ! ひとこと (水色の枠)
// 命令の一覧とエラーの直し方は apidoc.c とエラーの説明 (err) から作る。
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <ctype.h>
#include <math.h>
#include "raylib.h"
#include "help.h"
#include "update.h"
#include "font.h"
#include "i18n.h"
#include "settings.h"
#include "apidoc.h"
#include "runtime.h"

static const Color H_CYAN   = { 0x00, 0x92, 0xB8, 255 };
static const Color H_CYAN_D = { 0x00, 0x76, 0x96, 255 };
static const Color H_LIGHT  = { 0xE4, 0xF5, 0xFA, 255 };
static const Color H_PANEL  = { 0xF7, 0xFB, 0xFC, 255 };
static const Color H_BORDER = { 0xD3, 0xE4, 0xE9, 255 };
static const Color H_TEXT   = { 0x1F, 0x2D, 0x33, 255 };
static const Color H_SUB    = { 0x6B, 0x80, 0x88, 255 };
static const Color H_CODEBG = { 0xF2, 0xF6, 0xF8, 255 };
static const Color H_ERR    = { 0xE0, 0x4F, 0x5F, 255 };

typedef struct { const char *id, *title; } Page;
static const Page PAGES[] = {
    { "start", "はじめに" }, { "screen", "画面の見方" }, { "script", "スクリプトの基本" },
    { "motion", "動きと演出" }, { "cards", "カードゲームを作る" }, { "genre", "ジャンル別の演出" }, { "game", "アクション・RPGの骨組み" }, { "physics", "2D 物理" }, { "three", "3D・一人称視点" }, { "online", "オンライン対戦" }, { "api", "命令の一覧" }, { "errors", "エラーの直し方" }, { "keys", "ショートカット" },
    { "faq", "困ったとき" }, { "about", "Hopla について" },
};
#define PAGE_N (int)(sizeof PAGES / sizeof PAGES[0])

// エラーの種類 (errhelp.c と同じ id)。ヘルプに並べる順
static const char *ERR_IDS[] = {
    "call_nil_global", "index_nil", "index_nil_result", "arith_nil", "concat", "compare", "compare_nil", "end_missing", "end_extra",
    "then_missing", "then_eq", "do_missing", "unfinished_string", "paren_missing", "fullwidth", "eq_expected",
    "unexpected_symbol", "elif", "slash_comment", "square_list", "return_last", "bad_arg_nil", "bad_arg_range", "call_nil_field", "call_value", "index_value", "arith_string", "length",
    "malformed_number", "bad_escape", "unfinished_long", "break_outside", "no_int", "too_many_locals", "const_assign", "concat_list", "sort_order", "insert_args", "pos_bounds", "name_expected", "func_args", "stack_overflow", "for_number", "for_syntax", "for_table", "for_nil", "local_fn_self", "for_count", "plus_string", "random_empty", "method_global",
    "op_assign", "op_incr", "op_neq", "op_eq3", "op_ternary", "trailing_comma", "op_and", "op_or", "op_not", "index_key_nil", "index_nan", "div_zero", "endless_loop", "user_error", "engine", NULL };

static bool open_ = false;
static int page = 0;
static float scroll = 0, contentH = 0;
static char anchor[64] = ""; static bool anchorPending = false;
static char search[64] = ""; static bool searchFocus = false;
static int pressedId = -1;
static Vector2 M; static bool P, D, R;
static Rectangle clipR;
static double copiedT = -10;

void help_open(const char *pg, const char *anc) {
    open_ = true;
    if (pg) for (int i = 0; i < PAGE_N; i++) if (strcmp(PAGES[i].id, pg) == 0) { page = i; scroll = 0; }
    anchor[0] = 0; anchorPending = false;
    if (anc && anc[0]) { snprintf(anchor, sizeof anchor, "%s", anc); anchorPending = true; search[0] = 0; }
}
bool help_is_open(void) { return open_; }
void help_close(void) { open_ = false; searchFocus = false; }

static float TSZ(float s) { return s * g_set.textScale; }

static bool hbtn(int id, Rectangle r, const char *label, int style) {   // style 0 ふつう 1 シアン 2 文字だけ
    bool h = CheckCollisionPointRec(M, r);
    if (h && P) pressedId = id;
    bool clicked = false;
    if (pressedId == id && R) { clicked = h; pressedId = -1; }
    Color bg = style == 1 ? (h ? H_CYAN_D : H_CYAN) : (h ? H_LIGHT : (style == 2 ? (Color){ 0, 0, 0, 0 } : WHITE));
    if (bg.a) DrawRectangleRounded(r, 0.25f, 6, bg);
    if (style == 0) DrawRectangleRoundedLinesEx(r, 0.25f, 6, 1, h ? H_CYAN : H_BORDER);
    float sz = TSZ(15);
    Vector2 ms = font_measure(label, sz);
    if (ms.x > r.width - 8) { sz = fmaxf(10, sz * (r.width - 8) / ms.x); ms = font_measure(label, sz); }
    font_draw(label, r.x + (r.width - ms.x) / 2, r.y + (r.height - ms.y) / 2, sz, style == 1 ? WHITE : H_TEXT);
    return clicked;
}

// 見えている範囲だけ描く (draw を切ると高さを測るだけ)
static bool visible(float y, float h) { return y + h >= clipR.y && y <= clipR.y + clipR.height; }

static float para(const char *s, float x, float y, float w, float size, Color c) {
    float lh = TSZ(size) * 1.6f;
    float h = font_draw_wrapped(s, x, y, w, TSZ(size), lh, c, false);
    if (visible(y, h)) font_draw_wrapped(s, x, y, w, TSZ(size), lh, c, true);
    return h;
}

// コードの枠 (コピーのボタン付き)
static float codeBox(int id, const char *code, float x, float y, float w) {
    float lh = TSZ(15) * 1.55f;
    int n = 1; for (const char *p = code; *p; p++) if (*p == '\n') n++;
    float h = n * lh + 20;
    if (visible(y, h)) {
        DrawRectangleRounded((Rectangle){ x, y, w, h }, 0.04f, 6, H_CODEBG);
        DrawRectangle((int)x, (int)y + 4, 3, (int)h - 8, H_CYAN);
        const char *p = code; float cy = y + 10;
        char line[512];
        while (1) {
            const char *nl = strchr(p, '\n');
            size_t len = nl ? (size_t)(nl - p) : strlen(p); if (len >= sizeof line) len = sizeof line - 1;
            memcpy(line, p, len); line[len] = 0;
            font_draw(line, x + 16, cy, TSZ(15), (Color){ 0x23, 0x3C, 0x46, 255 });
            cy += lh;
            if (!nl) break;
            p = nl + 1;
        }
        const char *lc = T("コピー");
        float bw = fmaxf(64, font_measure(lc, TSZ(14)).x + 20);
        Rectangle b = { x + w - bw - 8, y + 6, bw, 26 };
        if (CheckCollisionPointRec(M, clipR) && hbtn(id, b, lc, 0)) { SetClipboardText(code); copiedT = GetTime(); }
    }
    return h;
}

// help[page] の文章を描く。使った高さを返す
static float renderMarkup(const char *src, float x, float y, float w) {
    float y0 = y;
    if (!src) { para(T("(このページの説明はまだありません)"), x, y, w, 16, H_SUB); return 40; }
    const char *p = src;
    char code[4096]; size_t codeLen = 0; int codeId = 5000;
    char line[2048];
    while (1) {
        const char *nl = strchr(p, '\n');
        size_t len = nl ? (size_t)(nl - p) : strlen(p); if (len >= sizeof line) len = sizeof line - 1;
        memcpy(line, p, len); line[len] = 0;
        bool isCode = strncmp(line, "> ", 2) == 0 || strcmp(line, ">") == 0;
        if (!isCode && codeLen) { code[codeLen] = 0; y += codeBox(codeId++, code, x, y, w) + 12; codeLen = 0; }
        if (isCode) {
            const char *c = line[1] ? line + 2 : "";
            size_t cl = strlen(c);
            if (codeLen + cl + 2 < sizeof code) { if (codeLen) code[codeLen++] = '\n'; memcpy(code + codeLen, c, cl); codeLen += cl; }
        } else if (strncmp(line, "## ", 3) == 0) {
            y += 6;
            y += para(line + 3, x, y, w, 18, H_CYAN_D) + 6;
        } else if (strncmp(line, "# ", 2) == 0) {
            if (y > y0) y += 12;
            y += para(line + 2, x, y, w, 23, H_TEXT) + 4;
            if (visible(y, 4)) DrawRectangle((int)x, (int)y, (int)fminf(w, 80), 3, H_CYAN);
            y += 14;
        } else if (strncmp(line, "- ", 2) == 0) {
            if (visible(y, 20)) DrawCircle((int)(x + 8), (int)(y + TSZ(16) * 0.6f), 3, H_CYAN);
            y += para(line + 2, x + 22, y, w - 22, 16, H_TEXT) + 4;
        } else if (strncmp(line, "! ", 2) == 0) {
            float h = font_draw_wrapped(line + 2, 0, 0, w - 36, TSZ(15), TSZ(15) * 1.6f, H_TEXT, false) + 20;
            if (visible(y, h)) {
                DrawRectangleRounded((Rectangle){ x, y, w, h }, 0.08f, 6, H_LIGHT);
                font_draw_wrapped(line + 2, x + 18, y + 10, w - 36, TSZ(15), TSZ(15) * 1.6f, H_CYAN_D, true);
            }
            y += h + 10;
        } else if (!line[0]) {
            y += 8;
        } else {
            y += para(line, x, y, w, 16, H_TEXT) + 4;
        }
        if (!nl) break;
        p = nl + 1;
    }
    if (codeLen) { code[codeLen] = 0; y += codeBox(codeId++, code, x, y, w) + 12; }
    return y - y0;
}

static bool matches(const char *hay, const char *needle) {
    if (!needle[0]) return true;
    if (!hay) return false;
    size_t n = strlen(needle);
    for (const char *h = hay; *h; h++) if (strncasecmp(h, needle, n) == 0) return true;
    return false;
}

static float renderApi(float x, float y, float w) {
    float y0 = y;
    y += renderMarkup(TD("help", "api"), x, y, w);
    int shown = 0;
    for (int cat = 0; cat < AC_COUNT; cat++) {
        bool header = false;
        for (int i = 0; i < API_DOC_COUNT; i++) {
            const ApiDoc *d = &API_DOCS[i];
            if (d->cat != cat) continue;
            const char *desc = TD("api", d->name);
            if (!matches(d->name, search) && !matches(desc, search) && !matches(d->sig, search)) continue;
            if (!header) { y += 14; y += para(api_cat_name(cat), x, y, w, 20, H_CYAN_D) + 8; header = true; }
            if (anchorPending && strcmp(anchor, d->name) == 0) { scroll = y - clipR.y - 8 + scroll; anchorPending = false; }
            bool hl = anchor[0] && strcmp(anchor, d->name) == 0;
            float top = y;
            // 名前と書き方
            float h = font_draw_wrapped(d->sig, 0, 0, w - 24, TSZ(17), TSZ(17) * 1.4f, H_TEXT, false);
            if (visible(y, h + 10)) {
                if (hl) DrawRectangleRounded((Rectangle){ x - 8, y - 6, w + 16, h + 12 }, 0.1f, 6, (Color){ 0xFF, 0xF4, 0xD6, 255 });
                font_draw_wrapped(d->sig, x, y, w - 24, TSZ(17), TSZ(17) * 1.4f, H_CYAN_D, true);
            }
            y += h + 4;
            if (desc) y += para(desc, x + 4, y, w - 4, 15, H_TEXT) + 6;
            y += codeBox(6000 + i, d->example, x + 4, y, w - 4) + 18;
            if (visible(top, y - top)) DrawRectangle((int)x, (int)y - 10, (int)w, 1, H_BORDER);
            shown++;
        }
    }
    if (!shown) y += para(T("見つかりませんでした。別の言葉で探してみてください"), x, y + 10, w, 16, H_SUB) + 20;
    return y - y0;
}

static void fillName(const char *t, char *out, size_t n) {
    // {name} {suggest} {arg} は例の言葉に置きかえる
    size_t w = 0;
    for (const char *p = t; *p && w + 1 < n; ) {
        if (strncmp(p, "{name}", 6) == 0) { const char *r = "xxx"; size_t L = strlen(r); if (w + L < n) { memcpy(out + w, r, L); w += L; } p += 6; }
        else if (strncmp(p, "{suggest}", 9) == 0) { const char *r = "yyy"; size_t L = strlen(r); if (w + L < n) { memcpy(out + w, r, L); w += L; } p += 9; }
        else if (strncmp(p, "{arg}", 5) == 0) { if (w + 1 < n) out[w++] = '2'; p += 5; }
        else out[w++] = *p++;
    }
    out[w] = 0;
}

static float renderErrors(float x, float y, float w) {
    float y0 = y;
    y += renderMarkup(TD("help", "errors"), x, y, w);
    for (int i = 0; ERR_IDS[i]; i++) {
        const char *id = ERR_IDS[i];
        char t1[400], t2[1200], t3[1200];
        fillName(TE(id, 1), t1, sizeof t1); fillName(TE(id, 2), t2, sizeof t2); fillName(TE(id, 3), t3, sizeof t3);
        if (!matches(t1, search) && !matches(t2, search) && !matches(t3, search)) continue;
        if (anchorPending && strcmp(anchor, id) == 0) { scroll = y - clipR.y - 8 + scroll; anchorPending = false; }
        bool hl = anchor[0] && strcmp(anchor, id) == 0;
        float h1 = font_draw_wrapped(t1, 0, 0, w - 40, TSZ(17), TSZ(17) * 1.45f, H_TEXT, false);
        float top = y;
        if (visible(y, h1 + 12)) {
            if (hl) DrawRectangleRounded((Rectangle){ x - 8, y - 6, w + 16, h1 + 12 }, 0.1f, 6, (Color){ 0xFF, 0xF4, 0xD6, 255 });
            DrawCircle((int)x + 9, (int)(y + TSZ(17) * 0.65f), 9, H_ERR);
            Vector2 ms = font_measure("!", TSZ(13));
            font_draw("!", x + 9 - ms.x / 2, y + TSZ(17) * 0.65f - ms.y / 2, TSZ(13), WHITE);
            font_draw_wrapped(t1, x + 28, y, w - 40, TSZ(17), TSZ(17) * 1.45f, H_TEXT, true);
        }
        y += h1 + 6;
        if (visible(y, 20)) font_draw(T("何が起きた?"), x + 28, y, TSZ(13), H_CYAN_D);
        y += TSZ(13) + 6;
        y += para(t2, x + 28, y, w - 28, 15, H_TEXT) + 6;
        if (visible(y, 20)) font_draw(T("直し方"), x + 28, y, TSZ(13), H_CYAN_D);
        y += TSZ(13) + 6;
        y += para(t3, x + 28, y, w - 28, 15, H_TEXT) + 18;
        if (visible(top, y - top)) DrawRectangle((int)x, (int)y - 10, (int)w, 1, H_BORDER);
    }
    return y - y0;
}

void help_draw(float W, float H, Vector2 mouse, bool pressed, bool down, bool released) {
    if (!open_) return;
    M = mouse; P = pressed; D = down; R = released;
    DrawRectangle(0, 0, (int)W + 1, (int)H + 1, (Color){ 10, 40, 50, 110 });
    float bw = fminf(W - 40, 1120), bh = H - 40;
    Rectangle box = { (W - bw) / 2, (H - bh) / 2, bw, bh };
    DrawRectangleRounded((Rectangle){ box.x + 2, box.y + 4, bw, bh }, 0.02f, 8, (Color){ 0, 40, 60, 40 });
    DrawRectangleRounded(box, 0.02f, 8, WHITE);

    // 上のバー
    float top = 60;
    DrawCircle((int)box.x + 30, (int)box.y + 30, 12, H_CYAN);
    DrawCircle((int)box.x + 30, (int)box.y + 30, 5, WHITE);
    font_draw(T("ヘルプ"), box.x + 52, box.y + 30 - TSZ(22) / 2 - 2, TSZ(22), H_TEXT);
    const char *lClose = T("閉じる");
    float cw = fmaxf(90, font_measure(lClose, TSZ(15)).x + 30);
    Rectangle bClose = { box.x + bw - cw - 16, box.y + 13, cw, 34 };
    if (hbtn(1, bClose, lClose, 1) || (IsKeyPressed(KEY_ESCAPE) && !searchFocus)) { help_close(); return; }
    if (IsKeyPressed(KEY_ESCAPE) && searchFocus) searchFocus = false;

    // 探す欄 (命令の一覧・エラーのページ)
    bool canSearch = strcmp(PAGES[page].id, "api") == 0 || strcmp(PAGES[page].id, "errors") == 0;
    if (canSearch) {
        Rectangle sf = { bClose.x - 16 - 300, box.y + 13, 300, 34 };
        bool h = CheckCollisionPointRec(M, sf);
        if (P) searchFocus = h;
        DrawRectangleRounded(sf, 0.25f, 6, WHITE);
        DrawRectangleRoundedLinesEx(sf, 0.25f, 6, searchFocus ? 2 : 1, searchFocus ? H_CYAN : (h ? H_CYAN : H_BORDER));
        if (searchFocus) {
            int c;
            while ((c = GetCharPressed()) > 0) {
                int sz = 0; const char *u = CodepointToUTF8(c, &sz);
                size_t L = strlen(search);
                if (L + sz < sizeof search - 1) { memcpy(search + L, u, sz); search[L + sz] = 0; scroll = 0; anchor[0] = 0; }
            }
            if (IsKeyPressed(KEY_BACKSPACE) || IsKeyPressedRepeat(KEY_BACKSPACE)) {
                int L = (int)strlen(search);
                if (L > 0) { do { L--; } while (L > 0 && ((unsigned char)search[L] & 0xC0) == 0x80); search[L] = 0; scroll = 0; }
            }
        }
        float fs = TSZ(15);
        if (search[0]) font_draw(search, sf.x + 12, sf.y + (34 - fs) / 2 - 1, fs, H_TEXT);
        else font_draw(T("探す (例: key, 色, nil)"), sf.x + 12, sf.y + (34 - fs) / 2 - 1, fs, H_SUB);
        if (searchFocus && fmod(GetTime(), 1.0) < 0.55) {
            float cx = sf.x + 12 + (search[0] ? font_measure(search, fs).x : 0);
            DrawRectangle((int)cx + 1, (int)sf.y + 8, 2, 18, H_CYAN);
        }
    }
    DrawRectangle((int)box.x, (int)(box.y + top), (int)bw, 1, H_BORDER);

    // 左: ページの一覧
    float navW = fminf(240, bw * 0.26f);
    Rectangle nav = { box.x, box.y + top + 1, navW, bh - top - 1 };
    DrawRectangle((int)nav.x, (int)nav.y, (int)nav.width, (int)nav.height - 10, H_PANEL);
    // 窓が低い時は 行の間をつめて 全部のページが入るようにする
    float step = fminf(44, fmaxf(26, (nav.height - 24) / PAGE_N)), ih = step - 6;
    for (int i = 0; i < PAGE_N; i++) {
        Rectangle it = { nav.x + 10, nav.y + 12 + i * step, navW - 20, ih };
        bool h = CheckCollisionPointRec(M, it);
        if (i == page) DrawRectangleRounded(it, 0.2f, 6, H_LIGHT);
        else if (h) DrawRectangleRounded(it, 0.2f, 6, (Color){ 0xEE, 0xF7, 0xFA, 255 });
        if (i == page) DrawRectangle((int)it.x, (int)(it.y + ih / 2 - 11), 3, 22, H_CYAN);
        const char *lab = T(PAGES[i].title);
        float fs = fminf(TSZ(16), ih - 6); Vector2 ms = font_measure(lab, fs);
        if (ms.x > it.width - 24) { fs = fmaxf(11, fs * (it.width - 24) / ms.x); }
        font_draw(lab, it.x + 16, it.y + (ih - fs) / 2 - 1, fs, i == page ? H_CYAN_D : H_TEXT);
        if (h && P) { page = i; scroll = 0; anchor[0] = 0; anchorPending = false; search[0] = 0; }
    }

    // 右: 本文
    Rectangle body = { box.x + navW + 1, box.y + top + 1, bw - navW - 1, bh - top - 12 };
    clipR = body;
    if (CheckCollisionPointRec(M, body)) scroll -= GetMouseWheelMove() * 60;
    // ドラッグでもスクロール (タッチ用)
    static bool drag = false; static float dragY = 0, dragS = 0;
    if (P && CheckCollisionPointRec(M, body)) { drag = true; dragY = M.y; dragS = scroll; }
    if (drag) { if (D) { if (fabsf(M.y - dragY) > 6) scroll = dragS - (M.y - dragY); } else drag = false; }
    float maxS = fmaxf(0, contentH - body.height + 40);
    if (scroll > maxS) scroll = maxS; if (scroll < 0) scroll = 0;
    ui_clip_begin(body.x, body.y, body.width, body.height);
    float x = body.x + 36, w = body.width - 72, y = body.y + 26 - scroll;
    float y0 = y;
    const char *id = PAGES[page].id;
    if (strcmp(id, "api") == 0) y += renderApi(x, y, w);
    else if (strcmp(id, "errors") == 0) y += renderErrors(x, y, w);
    else {
        font_prepare(TD("help", id));   // ページの字をまとめて用意 (1 字ずつ字の表を作り直さない)
        y += renderMarkup(TD("help", id), x, y, w);
        if (strcmp(id, "about") == 0) {
            char v[200]; snprintf(v, sizeof v, "Hopla v%s", update_pretty(HOPLA_VERSION));
            y += para(v, x, y + 10, w, 15, H_SUB) + 20;
        }
    }
    contentH = y - y0;
    ui_clip_end();
    // スクロールバー
    if (maxS > 0) {
        float sh = body.height * body.height / (contentH + 40);
        float sy = body.y + (body.height - sh) * (scroll / maxS);
        DrawRectangleRounded((Rectangle){ body.x + body.width - 8, sy, 5, sh }, 1, 4, (Color){ 0x9F, 0xD8, 0xE8, 255 });
    }
    if (GetTime() - copiedT < 2) {
        const char *m = T("コピーしました。スクリプトに貼り付け (Ctrl+V) できます");
        float mw = font_measure(m, TSZ(14)).x;
        Rectangle t = { box.x + (bw - mw) / 2 - 16, box.y + bh - 50, mw + 32, 34 };
        DrawRectangleRounded(t, 0.4f, 6, H_CYAN_D);
        font_draw(m, t.x + 16, t.y + (34 - TSZ(14)) / 2 - 1, TSZ(14), WHITE);
    }
    if (R) pressedId = -1;
}
