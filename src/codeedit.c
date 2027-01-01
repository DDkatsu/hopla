// Hopla 内蔵のスクリプトエディタ
// 外部のテキストエディタが無くてもスクリプトを書けるようにする。
// 初心者向けの手助け: 入力候補 / 命令の説明 / 書き間違いのその場チェック / 全角文字の警告 / F1 でヘルプ
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <ctype.h>
#include <stdbool.h>
#include <math.h>
#include "raylib.h"
#include "textfile.h"
#include "lua.h"
#include "lauxlib.h"
#include "font.h"
#include "runtime.h"
#include "codeedit.h"
#include "i18n.h"
#include "settings.h"
#include "errhelp.h"
#include "apidoc.h"
#include "platform.h"

static const Color K_CYAN   = { 0x00, 0x92, 0xB8, 255 };
static const Color K_CYAN_D = { 0x00, 0x76, 0x96, 255 };
static const Color K_LIGHT  = { 0xE4, 0xF5, 0xFA, 255 };
static const Color K_BORDER = { 0xD3, 0xE4, 0xE9, 255 };
static const Color K_TEXT   = { 0x1F, 0x2D, 0x33, 255 };
static const Color K_SUB    = { 0x6B, 0x80, 0x88, 255 };
static const Color K_KW     = { 0xB0, 0x3A, 0x9A, 255 };   // キーワード
static const Color K_STR    = { 0x2E, 0x8B, 0x3E, 255 };   // 文字列
static const Color K_NUM    = { 0xD0, 0x6A, 0x00, 255 };   // 数字
static const Color K_COM    = { 0x8A, 0x9C, 0xA3, 255 };   // コメント
static const Color K_API    = { 0x00, 0x76, 0x96, 255 };   // Hopla の命令
static const Color K_ERR    = { 0xE0, 0x4F, 0x5F, 255 };
static const Color K_WARN   = { 0xE0, 0x9A, 0x00, 255 };

static float FS = 18.0f;          // 文字の大きさ (オプションで変わる)
static float LH = 26.0f;          // 行の高さ

static bool isOpen = false;
static char path[1024], title[256];
static char **lines = NULL; static int lineCount = 0, lineCap = 0;
static int cl = 0, cc = 0;           // カーソルの行と列 (バイト位置)
static float scrollY = 0, scrollX = 0;
static bool modified = false;
static double caretT = 0;
static char status[512] = ""; static double statusT = -10;
static char *undoBuf[60]; static int undoN = 0;
static char *redoBuf[60]; static int redoN = 0;   // 元に戻した分 (Ctrl+Y でやり直す)
static int lastEditKind = 0; static double lastEditT = 0;
static int pressedBtn = -1;
static bool dragScroll = false; static float dragStartY = 0, dragStartScroll = 0; static bool dragMovedK = false;

// 書き間違いのチェック
static bool checkDirty = true; static double lastEditT2 = 0;
static bool synBad = false; static ErrInfo synErr;
static int markLine = -1; static char markNote[256];     // ゲームの実行で起きたエラーの行 (0 始まり)
typedef struct { int line, from, to; int kind; char name[128]; char suggest[128]; } Warn;   // kind 0 知らない命令 1 全角文字 2 無い物の名前 3 無いファイル 4 無いシーン
#define MAX_WARN 64
static Warn warns[MAX_WARN]; static int warnCount = 0;
// 入力候補
static bool acOpen = false; static int acSel = 0;
static const char *acItems[8]; static int acCount = 0; static int acFrom = 0;
// 文字列の中の候補 (find("…") ならオブジェクトの名前、image("…") なら画像…)。エディタから毎フレーム渡される
enum { NM_OBJ, NM_IMAGE, NM_SOUND, NM_SCENE, NM_ALLOBJ, NM_GROUP, NM_KEY, NM_KINDS };   // NM_ALLOBJ: すべてのシーンのオブジェクトの名前 (まちがいの印用)
static const char *const *nmList[NM_KINDS]; static int nmCount[NM_KINDS];
static char acBuf[8][160]; static bool acInStr = false; static char acQuote = '"';
void code_set_names(int kind, const char *const *names, int n) { if (kind >= 0 && kind < NM_KINDS) { nmList[kind] = names; nmCount[kind] = n; } }
static void keyNamesInit(void) {   // key("…") の候補はエンジンのキーの名前から
    static const char *list[160]; static int n = -1;
    if (n >= 0) return;
    n = 0;
    for (const char *k; (k = hopla_key_name(n)) && n < 160; n++) list[n] = k;
    nmList[NM_KEY] = list; nmCount[NM_KEY] = n;
}
static char helpWord[64] = ""; static char helpPage[16] = "api";

// 選んだ範囲 (Shift+矢印・Shift+クリック・Ctrl+A)。端の片方 (selL, selC) とカーソル (cl, cc) の間
static bool selOn = false; static int selL = 0, selC = 0;
static bool noSnap = false;   // 選んだ所を消した直後の入力は、元に戻す1回分にまとめる
static void touched(void) {
    modified = true; checkDirty = true; lastEditT2 = GetTime(); markLine = -1;
    selOn = false;   // 中身が変わったら選びなおし (古い範囲で消さないように)
}

// ---------------- 行の管理 ----------------
static void freeLines(void) { for (int i = 0; i < lineCount; i++) free(lines[i]); lineCount = 0; }
static void pushLine(const char *s, size_t n) {
    if (lineCount == lineCap) { lineCap = lineCap ? lineCap * 2 : 128; lines = realloc(lines, sizeof(char *) * lineCap); }
    char *l = malloc(n + 1); memcpy(l, s, n); l[n] = 0;
    lines[lineCount++] = l;
}
static void insertLine(int at, const char *s) {
    pushLine("", 0);
    memmove(&lines[at + 1], &lines[at], sizeof(char *) * (lineCount - 1 - at));
    lines[at] = strdup(s);
}
static void removeLine(int at) {
    free(lines[at]);
    memmove(&lines[at], &lines[at + 1], sizeof(char *) * (lineCount - 1 - at));
    lineCount--;
}

static void setText(const char *t) {
    selOn = false;
    freeLines();
    const char *p = t;
    while (1) {
        const char *nl = strchr(p, '\n');
        size_t n = nl ? (size_t)(nl - p) : strlen(p);
        // タブは空白2つ、CR は捨てる (長い行も切らない。前は 4096 バイトで切れて、保存すると消えていた)
        char *buf = malloc(n * 2 + 1); size_t k = 0;
        for (size_t i = 0; i < n; i++) {
            if (p[i] == '\r') continue;
            if (p[i] == '\t') { buf[k++] = ' '; buf[k++] = ' '; continue; }
            buf[k++] = p[i];
        }
        pushLine(buf, k);
        free(buf);
        if (!nl) break;
        p = nl + 1;
    }
    if (lineCount == 0) pushLine("", 0);
}

static char *getText(void) {
    size_t total = 1;
    for (int i = 0; i < lineCount; i++) total += strlen(lines[i]) + 1;
    char *t = malloc(total), *w = t;
    for (int i = 0; i < lineCount; i++) {
        size_t n = strlen(lines[i]); memcpy(w, lines[i], n); w += n;
        if (i < lineCount - 1) *w++ = '\n';
    }
    *w = 0;
    return t;
}

static void snapshot(int kind) {
    if (noSnap) { noSnap = false; lastEditKind = kind; lastEditT = GetTime(); return; }
    // 同じ種類の連続した入力は1つにまとめる
    if (kind != 0 && kind == lastEditKind && GetTime() - lastEditT < 1.0) { lastEditT = GetTime(); return; }
    lastEditKind = kind; lastEditT = GetTime();
    if (undoN == 60) { free(undoBuf[0]); memmove(undoBuf, undoBuf + 1, sizeof(char *) * 59); undoN--; }
    undoBuf[undoN++] = getText();
    // 新しく書きかえたら、やり直しの分は捨てる
    for (int i = 0; i < redoN; i++) free(redoBuf[i]);
    redoN = 0;
}

static void setStatusK(const char *m) { snprintf(status, sizeof status, "%s", m); statusT = GetTime(); }

// ---------------- ほかのアプリでの書きかえ ----------------
// 「外部エディタで開く」などでファイルが書きかえられたのに気づかないと、古い中身のまま保存して消してしまう。
// 最後に読んだ / 保存した時の時刻と中身の指紋を覚えておき、変わっていたら読み直す。
static long diskMtime = 0; static unsigned diskHash = 0; static double diskCheckT = 0;
static unsigned fnv(const char *t) { unsigned h = 2166136261u; for (; *t; t++) { if (*t == '\r') continue; h = (h ^ (unsigned char)*t) * 16777619u; } return h; }
static void noteDisk(const char *text) { diskMtime = GetFileModTime(path); diskHash = fnv(text); diskCheckT = GetTime(); }
static void clampCaret(void);
// 戻り値: 0 変わりなし / 1 読み直した / 2 両方で書きかえていた (予備に残した)
static int checkDisk(bool force) {
    if (!force && GetTime() - diskCheckT < 1.0) return 0;
    diskCheckT = GetTime();
    long m = GetFileModTime(path);
    if (m == 0 || m == diskMtime) return 0;     // 消えた時は何もしない (保存すれば作り直す)
    char *d = hopla_load_text(path);
    if (!d) return 0;
    char *dn = malloc(strlen(d) * 2 + 1);   // setText と同じ形 (タブは空白2つ) にそろえて比べる
    size_t k = 0; for (const char *c = d; *c; c++) { if (*c == '\t') { dn[k++] = ' '; dn[k++] = ' '; } else dn[k++] = *c; } dn[k] = 0;
    UnloadFileText(d);
    if (fnv(dn) == diskHash) { diskMtime = m; free(dn); return 0; }
    int res;
    if (!modified) {
        // こちらで書きかえていない → ほかのアプリの内容に読み直す (元に戻すで前の中身にも戻れる)
        snapshot(0);
        int keepL = cl, keepC = cc;
        setText(dn); cl = keepL; cc = keepC; clampCaret();
        modified = false; checkDirty = true; lastEditT2 = GetTime(); markLine = -1; lastEditKind = 0;
        setStatusK(T("ほかのアプリで書きかえられたので、読み直しました"));
        res = 1;
    } else {
        // 両方で書きかえた → こちらの内容は残し、ほかのアプリの内容を予備に残す
        char dir[1100]; snprintf(dir, sizeof dir, "%s", GetDirectoryPath(path));
        char name[440]; snprintf(name, sizeof name, "%s_%s_other_app.lua", GetFileName(GetDirectoryPath(dir)), GetFileNameWithoutExt(path));
        bool r = settings_rescue(name, dn);
        snprintf(status, sizeof status, "%s%s%s", T("ほかのアプリでも書きかえられました。こちらの内容を残します"),
                 r ? "  " : "", r ? T("ほかのアプリの内容は ドキュメント/Hopla/rescue に残しました") : "");
        statusT = GetTime();
        res = 2;
    }
    noteDisk(dn);
    free(dn);
    return res;
}

// ---------------- 公開する関数 ----------------
bool code_open(const char *file, const char *name) {
    if (isOpen && !code_close()) return false;   // 前のファイルを保存できなかった時は開きかえない
    char *t = hopla_load_text(file);
    snprintf(path, sizeof path, "%s", file);
    snprintf(title, sizeof title, "%s", name ? name : GetFileName(file));
    setText(t ? t : "");
    if (t) UnloadFileText(t);
    { char *now = getText(); noteDisk(now); free(now); }
    cl = cc = 0; scrollY = scrollX = 0; modified = false;
    checkDirty = true; lastEditT2 = 0; markLine = -1; acOpen = false; synBad = false; warnCount = 0;
    for (int i = 0; i < undoN; i++) free(undoBuf[i]);
    undoN = 0; lastEditKind = 0;
    for (int i = 0; i < redoN; i++) free(redoBuf[i]);
    redoN = 0;
    isOpen = true;
    setStatusK(T("ここでスクリプトを書けます。保存するとゲームにすぐ反映されます"));
    return true;
}

bool code_is_open(void) { return isOpen; }
const char *code_path(void) { return path; }

// 保存できなかった時は元のファイルを残し (plat_write_text)、今の内容を ドキュメント/Hopla/rescue に予備として書く
static bool saveFile(void) {
    int other = checkDisk(true);   // 書く前に、ほかのアプリの書きかえを確かめる (消さないように)
    char *t = getText();
    bool ok = plat_write_text(path, t);
    if (ok) {
        modified = false;
        noteDisk(t);
        if (other != 2) setStatusK(T("保存しました"));   // 予備に残した知らせは消さない
    } else {
        // 予備の名前: プロジェクトのフォルダ名_ファイル名 (…/<プロジェクト>/scripts/x.lua)
        char dir[1100]; snprintf(dir, sizeof dir, "%s", GetDirectoryPath(path));
        char name[400]; snprintf(name, sizeof name, "%s_%s", GetFileName(GetDirectoryPath(dir)), GetFileName(path));
        bool r = settings_rescue(name, t);
        snprintf(status, sizeof status, "%s%s%s", T("保存できませんでした。ほかのアプリでファイルを開いていないか、書き込めるフォルダかを確かめてください"),
                 r ? "  " : "", r ? T("予備を ドキュメント/Hopla/rescue に残しました") : "");
        statusT = GetTime();
    }
    free(t);
    return ok;
}

void code_save(void) { if (isOpen && modified) saveFile(); }
const char *code_status(void) { return status; }

bool code_close(void) {
    if (!isOpen) return true;
    if (modified && !saveFile()) return false;   // 閉じずに、知らせを見せる
    isOpen = false;
    return true;
}

void code_close_anyway(void) { if (isOpen && !code_close()) isOpen = false; }   // 保存できなくても閉じる (予備は rescue に残る)

// ---------------- 編集操作 ----------------
static void clampCaret(void) {
    if (cl < 0) cl = 0; if (cl >= lineCount) cl = lineCount - 1;
    int n = (int)strlen(lines[cl]);
    if (cc > n) cc = n; if (cc < 0) cc = 0;
    while (cc > 0 && ((unsigned char)lines[cl][cc] & 0xC0) == 0x80) cc--;
}

// 選んだ範囲を前から後ろの順で返す。何も選んでいなければ false
static bool selRange(int *l0, int *c0, int *l1, int *c1) {
    if (!selOn) return false;
    if (selL < 0 || selL >= lineCount) { selOn = false; return false; }
    int n = (int)strlen(lines[selL]); if (selC > n) selC = n; if (selC < 0) selC = 0;
    if (selL == cl && selC == cc) return false;
    if (selL < cl || (selL == cl && selC < cc)) { *l0 = selL; *c0 = selC; *l1 = cl; *c1 = cc; }
    else { *l0 = cl; *c0 = cc; *l1 = selL; *c1 = selC; }
    return true;
}
static char *selText(void) {
    int l0, c0, l1, c1; if (!selRange(&l0, &c0, &l1, &c1)) return NULL;
    size_t total = 1;
    for (int i = l0; i <= l1; i++) total += strlen(lines[i]) + 1;
    char *t = malloc(total), *w = t;
    for (int i = l0; i <= l1; i++) {
        int a = i == l0 ? c0 : 0, b = i == l1 ? c1 : (int)strlen(lines[i]);
        memcpy(w, lines[i] + a, b - a); w += b - a;
        if (i < l1) *w++ = '\n';
    }
    *w = 0;
    return t;
}
// 選んだ範囲を消す (元に戻す用の記録は呼ぶ側で)
static bool deleteSel(void) {
    int l0, c0, l1, c1; if (!selRange(&l0, &c0, &l1, &c1)) { selOn = false; return false; }
    size_t a = (size_t)c0, b = strlen(lines[l1] + c1);
    char *m = malloc(a + b + 1);
    memcpy(m, lines[l0], a); memcpy(m + a, lines[l1] + c1, b + 1);
    for (int i = l1; i > l0; i--) removeLine(i);
    free(lines[l0]); lines[l0] = m;
    cl = l0; cc = c0; selOn = false;
    touched(); caretT = GetTime();
    return true;
}
// 単語ごとに動く (Ctrl+←→)。英数字と _ と日本語などの文字を1つのかたまり、記号は記号でかたまりにする
static int chClass(unsigned char c) { return c == ' ' ? 0 : (isalnum(c) || c == '_' || c >= 0x80) ? 1 : 2; }
static void wordLeft(void) {
    if (cc == 0) { if (cl > 0) { cl--; cc = (int)strlen(lines[cl]); } return; }
    const char *s = lines[cl];
    while (cc > 0 && s[cc - 1] == ' ') cc--;
    if (cc > 0) { int k = chClass((unsigned char)s[cc - 1]); while (cc > 0 && chClass((unsigned char)s[cc - 1]) == k) cc--; }
}
static void wordRight(void) {
    const char *s = lines[cl]; int n = (int)strlen(s);
    if (cc >= n) { if (cl < lineCount - 1) { cl++; cc = 0; } return; }
    int k = chClass((unsigned char)s[cc]);
    if (k != 0) while (cc < n && chClass((unsigned char)s[cc]) == k) cc++;
    while (cc < n && s[cc] == ' ') cc++;
}
// カーソルの所の単語を選ぶ (ダブルクリック)
static void selectWordAt(void) {
    const char *s = lines[cl]; int n = (int)strlen(s);
    int at = cc < n ? cc : cc - 1; if (at < 0) return;
    int k = chClass((unsigned char)s[at]);
    int a = at, b = at;
    while (a > 0 && chClass((unsigned char)s[a - 1]) == k) a--;
    while (b < n && chClass((unsigned char)s[b]) == k) b++;
    selOn = true; selL = cl; selC = a; cc = b;
}
// ---- 対になるカッコ ----
// 行の中で、文字列とコメントの外にある所に 1 を付ける (複数行の [[ ]] は見ない)
static void codeMask(const char *s, char *mask, int n) {
    char q = 0;
    for (int i = 0; i < n; i++) {
        mask[i] = 0;
        if (q) { if (s[i] == '\\' && i + 1 < n) { mask[++i] = 0; } else if (s[i] == q) q = 0; continue; }
        if (s[i] == '-' && s[i + 1] == '-') { for (; i < n; i++) mask[i] = 0; break; }
        if (s[i] == '"' || s[i] == '\'') { q = s[i]; continue; }
        mask[i] = 1;
    }
}
// カーソルの右か左にあるカッコと対になるカッコを探す。見つかれば true (a: カーソル側, b: 相手)
static bool matchBracket(int *al, int *ac, int *bl, int *bc) {
    const char *open = "([{", *close = ")]}";
    const char *s = lines[cl]; int n = (int)strlen(s);
    if (n > 4096) return false;
    char mask[4100]; codeMask(s, mask, n);
    int at = -1;
    if (cc < n && mask[cc] && (strchr(open, s[cc]) || strchr(close, s[cc]))) at = cc;
    else if (cc > 0 && mask[cc - 1] && (strchr(open, s[cc - 1]) || strchr(close, s[cc - 1]))) at = cc - 1;
    if (at < 0 || !s[at]) return false;
    char ch = s[at]; const char *po = strchr(open, ch);
    char want = po ? close[po - open] : open[strchr(close, ch) - close];
    int dir = po ? 1 : -1, depth = 0;
    for (int li = cl, steps = 0; li >= 0 && li < lineCount && steps < 3000; li += dir, steps++) {
        const char *t = lines[li]; int m = (int)strlen(t);
        if (m > 4096) return false;
        char mk[4100]; codeMask(t, mk, m);
        int i = li == cl ? at : (dir > 0 ? 0 : m - 1);
        for (; i >= 0 && i < m; i += dir) {
            if (!mk[i]) continue;
            if (t[i] == ch) depth++;
            else if (t[i] == want && --depth == 0) { *al = cl; *ac = at; *bl = li; *bc = i; return true; }
        }
    }
    return false;
}

static bool hasSel(void) { int a, b, c, d; return selRange(&a, &b, &c, &d); }
// 選んだ行 (選んでいなければ今の行) の範囲。最後の行の頭までしか選んでいない時は、その行は入れない
static void selLines(int *a, int *b) {
    int l0, c0, l1, c1;
    if (!selRange(&l0, &c0, &l1, &c1)) { *a = *b = cl; return; }
    if (l1 > l0 && c1 == 0) l1--;
    *a = l0; *b = l1;
}

static void insertText(const char *s) {
    // 複数行にも対応
    const char *p = s;
    while (*p) {
        const char *nl = strchr(p, '\n');
        size_t n = nl ? (size_t)(nl - p) : strlen(p);
        char *L0 = lines[cl];
        size_t len = strlen(L0);
        char *nlb = malloc(len + n + 1);
        memcpy(nlb, L0, cc); memcpy(nlb + cc, p, n); memcpy(nlb + cc + n, L0 + cc, len - cc + 1);
        // CR とタブを整える
        size_t w = 0;
        for (size_t i = 0; nlb[i]; i++) if (nlb[i] != '\r') nlb[w++] = nlb[i] == '\t' ? ' ' : nlb[i];
        nlb[w] = 0;
        free(L0); lines[cl] = nlb; cc += (int)n;
        if (!nl) break;
        // 改行
        char *rest = strdup(lines[cl] + cc);
        lines[cl][cc] = 0;
        insertLine(cl + 1, rest); free(rest);
        cl++; cc = 0;
        p = nl + 1;
    }
    touched(); caretT = GetTime();
}

static int indentOf(const char *s) { int n = 0; while (s[n] == ' ') n++; return n; }

static bool endsWithOpener(const char *s) {
    // then / do / function(...) / repeat / { で終わる行の次は字下げする
    char t[4096]; snprintf(t, sizeof t, "%s", s);
    char *c = strstr(t, "--"); if (c) *c = 0;
    int n = (int)strlen(t); while (n > 0 && t[n - 1] == ' ') t[--n] = 0;
    if (n == 0) return false;
    if (t[n - 1] == '{' || t[n - 1] == '(') return true;
    const char *ends[] = { "then", "do", "else", "repeat" };
    for (int i = 0; i < 4; i++) {
        int k = (int)strlen(ends[i]);
        if (n >= k && strcmp(t + n - k, ends[i]) == 0 && (n == k || !isalnum((unsigned char)t[n - k - 1]))) return true;
    }
    if (strstr(t, "function") && t[n - 1] == ')' && !strstr(t, " end")) return true;
    return false;
}

static void newline(void) {
    snapshot(0);
    int ind = indentOf(lines[cl]);
    bool open = endsWithOpener(lines[cl]) && cc == (int)strlen(lines[cl]);
    char *rest = strdup(lines[cl] + cc);
    lines[cl][cc] = 0;
    // 次の行: 字下げ + 残り
    int extra = open ? 2 : 0;
    char *nl = malloc(ind + extra + strlen(rest) + 1);
    memset(nl, ' ', ind + extra);
    strcpy(nl + ind + extra, rest);
    insertLine(cl + 1, nl);
    free(nl); free(rest);
    cl++; cc = ind + extra;
    touched(); caretT = GetTime();
}

static void backspace(void) {
    snapshot(2);
    if (cc > 0) {
        int p = cc;
        do { p--; } while (p > 0 && ((unsigned char)lines[cl][p] & 0xC0) == 0x80);
        // 字下げの空白はまとめて2つ消す
        if (p == cc - 1 && lines[cl][p] == ' ' && cc >= 2 && lines[cl][cc - 2] == ' ' && indentOf(lines[cl]) >= cc) p = cc - 2;
        memmove(lines[cl] + p, lines[cl] + cc, strlen(lines[cl] + cc) + 1);
        cc = p;
    } else if (cl > 0) {
        int prevLen = (int)strlen(lines[cl - 1]);
        char *m = malloc(prevLen + strlen(lines[cl]) + 1);
        strcpy(m, lines[cl - 1]); strcat(m, lines[cl]);
        free(lines[cl - 1]); lines[cl - 1] = m;
        removeLine(cl);
        cl--; cc = prevLen;
    }
    touched(); caretT = GetTime();
}

static void deleteForward(void) {
    snapshot(3);
    int n = (int)strlen(lines[cl]);
    if (cc < n) {
        int p = cc + 1;
        while (p < n && ((unsigned char)lines[cl][p] & 0xC0) == 0x80) p++;
        memmove(lines[cl] + cc, lines[cl] + p, strlen(lines[cl] + p) + 1);
    } else if (cl < lineCount - 1) {
        char *m = malloc(n + strlen(lines[cl + 1]) + 1);
        strcpy(m, lines[cl]); strcat(m, lines[cl + 1]);
        free(lines[cl]); lines[cl] = m;
        removeLine(cl + 1);
    }
    touched(); caretT = GetTime();
}

static void undo(void) {
    if (!undoN) { setStatusK(T("これ以上戻せません")); return; }
    char *t = undoBuf[--undoN];
    if (redoN == 60) { free(redoBuf[0]); memmove(redoBuf, redoBuf + 1, sizeof(char *) * 59); redoN--; }
    redoBuf[redoN++] = getText();
    int keepL = cl, keepC = cc;
    setText(t); free(t);
    cl = keepL; cc = keepC; clampCaret();
    touched(); lastEditKind = 0;
    setStatusK(T("元に戻しました"));
}

static void redo(void) {
    if (!redoN) { setStatusK(T("これ以上やり直せません")); return; }
    char *t = redoBuf[--redoN];
    if (undoN == 60) { free(undoBuf[0]); memmove(undoBuf, undoBuf + 1, sizeof(char *) * 59); undoN--; }
    undoBuf[undoN++] = getText();
    int keepL = cl, keepC = cc;
    setText(t); free(t);
    cl = keepL; cc = keepC; clampCaret();
    touched(); lastEditKind = 0;
    setStatusK(T("やり直しました"));
}

// Ctrl+/ : 今の行を「--」で止める / 戻す
static void toggleComment(void) {
    snapshot(0);
    char *L0 = lines[cl];
    int ind = indentOf(L0);
    if (strncmp(L0 + ind, "--", 2) == 0) {
        int cut = 2 + (L0[ind + 2] == ' ' ? 1 : 0);
        memmove(L0 + ind, L0 + ind + cut, strlen(L0 + ind + cut) + 1);
        if (cc > ind) cc = cc - cut < ind ? ind : cc - cut;
        setStatusK(T("この行を元に戻しました (コメントを外しました)"));
    } else {
        size_t len = strlen(L0);
        char *nl = malloc(len + 4);
        memcpy(nl, L0, ind); memcpy(nl + ind, "-- ", 3); memcpy(nl + ind + 3, L0 + ind, len - ind + 1);
        free(L0); lines[cl] = nl;
        if (cc >= ind) cc += 3;
        setStatusK(T("この行をコメントにしました (動かなくなります)"));
    }
    clampCaret(); touched(); lastEditKind = 0; caretT = GetTime();
}

// Tab / Shift+Tab : 選んだ行 (または今の行) をまとめて字下げ / 字上げ
static void indentLines(bool out) {
    int a, b; selLines(&a, &b);
    bool keep = hasSel();
    int sL = selL, sC = selC;
    snapshot(0);
    for (int i = a; i <= b; i++) {
        char *L0 = lines[i];
        int d;
        if (out) {
            d = -(indentOf(L0) >= 2 ? 2 : indentOf(L0));
            if (d) memmove(L0, L0 - d, strlen(L0 - d) + 1);
        } else {
            if (!L0[0] && a != b) continue;   // 空の行はそのまま
            size_t len = strlen(L0); char *nl = malloc(len + 3);
            nl[0] = nl[1] = ' '; memcpy(nl + 2, L0, len + 1);
            free(L0); lines[i] = nl; d = 2;
        }
        if (i == cl) { cc += d; if (cc < 0) cc = 0; }
        if (i == sL) { sC += d; if (sC < 0) sC = 0; }
    }
    clampCaret(); touched(); lastEditKind = 0; caretT = GetTime();
    if (keep) { selOn = true; selL = sL; selC = sC; }
}
// Ctrl+/ を選んだ行にまとめて: 全部コメントなら戻す、そうでなければ全部コメントに
static void toggleCommentLines(void) {
    int a, b; selLines(&a, &b);
    int sL = selL, sC = selC;
    bool all = true;
    for (int i = a; i <= b; i++) { const char *L0 = lines[i]; int ind = indentOf(L0); if (L0[ind] && strncmp(L0 + ind, "--", 2) != 0) all = false; }
    snapshot(0);
    for (int i = a; i <= b; i++) {
        char *L0 = lines[i]; int ind = indentOf(L0), d = 0;
        if (!L0[ind]) continue;
        if (all) {
            d = -(2 + (L0[ind + 2] == ' ' ? 1 : 0));
            memmove(L0 + ind, L0 + ind - d, strlen(L0 + ind - d) + 1);
        } else if (strncmp(L0 + ind, "--", 2) != 0) {
            size_t len = strlen(L0); char *nl = malloc(len + 4);
            memcpy(nl, L0, ind); memcpy(nl + ind, "-- ", 3); memcpy(nl + ind + 3, L0 + ind, len - ind + 1);
            free(L0); lines[i] = nl; d = 3;
        }
        if (i == cl && cc > ind) { cc += d; if (cc < ind) cc = ind; }
        if (i == sL && sC > ind) { sC += d; if (sC < ind) sC = ind; }
    }
    clampCaret(); touched(); lastEditKind = 0; caretT = GetTime();
    selOn = true; selL = sL; selC = sC;
    setStatusK(all ? T("選んだ行を元に戻しました (コメントを外しました)") : T("選んだ行をコメントにしました (動かなくなります)"));
}

// Alt+↑↓ : 選んだ行 (または今の行) を1行上・下へ動かす
static void moveLines(int dir) {
    int a, b; selLines(&a, &b);
    if ((dir < 0 && a == 0) || (dir > 0 && b >= lineCount - 1)) return;
    bool keep = hasSel(); int sL = selL, sC = selC;
    snapshot(0);
    if (dir < 0) { char *t = lines[a - 1]; memmove(&lines[a - 1], &lines[a], sizeof(char *) * (b - a + 1)); lines[b] = t; }
    else { char *t = lines[b + 1]; memmove(&lines[a + 1], &lines[a], sizeof(char *) * (b - a + 1)); lines[a] = t; }
    cl += dir; touched(); lastEditKind = 0; caretT = GetTime();
    if (keep) { selOn = true; selL = sL + dir; selC = sC; }
}
// Ctrl+D : 選んだ行 (または今の行) を下に複製する
static void dupLines(void) {
    int a, b; selLines(&a, &b);
    bool keep = hasSel(); int sL = selL, sC = selC, n = b - a + 1;
    snapshot(0);
    for (int i = 0; i < n; i++) insertLine(b + 1 + i, lines[a + i]);
    cl += n; touched(); lastEditKind = 0; caretT = GetTime();
    if (keep) { selOn = true; selL = sL + n; selC = sC; }
    setStatusK(n > 1 ? T("選んだ行を複製しました") : T("この行を複製しました"));
}

// Ctrl+X : 今の行を切り取る
static void cutLine(void) {
    snapshot(0);
    {   // 改行も入れておくと、行の頭で Ctrl+V した時にそのまま1行として戻る
        size_t n = strlen(lines[cl]); char *t = malloc(n + 2);
        memcpy(t, lines[cl], n); t[n] = '\n'; t[n + 1] = 0;
        SetClipboardText(t); free(t);
    }
    if (lineCount > 1) { removeLine(cl); if (cl >= lineCount) cl = lineCount - 1; }
    else { lines[cl][0] = 0; }
    cc = 0; clampCaret(); touched(); lastEditKind = 0; caretT = GetTime();
    setStatusK(T("この行を切り取りました"));
}

// ---------------- 色分け ----------------
static const char *KW[] = { "and", "break", "do", "else", "elseif", "end", "false", "for", "function", "goto", "if", "in",
    "local", "nil", "not", "or", "repeat", "return", "then", "true", "until", "while", "self", NULL };
static const char *LUA_STD[] = { "print", "pairs", "ipairs", "tostring", "tonumber", "type", "math", "string", "table", "os",
    "select", "error", "assert", "pcall", "xpcall", "setmetatable", "getmetatable", "rawget", "rawset", "rawequal", "rawlen",
    "next", "require", "load", "utf8", "coroutine", "objects", "config", "HOPLA_VERSION", "_G", "collectgarbage", NULL };

static bool inList(const char **list, const char *w, int n) {
    for (int i = 0; list[i]; i++) if ((int)strlen(list[i]) == n && strncmp(list[i], w, n) == 0) return true;
    return false;
}
static bool isApi(const char *w, int n) {
    const ApiDoc *d = api_find(w, n);
    return d && d->cat != AC_LUA && d->cat != AC_FIELD;
}
static bool idc(char c) { return isalnum((unsigned char)c) || c == '_'; }

static float drawSeg(const char *s, int n, float x, float y, Color c) {
    char buf[4096]; if (n > (int)sizeof buf - 1) n = sizeof buf - 1;
    memcpy(buf, s, n); buf[n] = 0;
    font_draw(buf, x, y, FS, c);
    return font_measure(buf, FS).x;
}

static float prefixW(const char *s, int n) {
    char buf[4096]; if (n > (int)sizeof buf - 1) n = sizeof buf - 1;
    memcpy(buf, s, n); buf[n] = 0;
    return font_measure(buf, FS).x;
}

static void drawLineColored(const char *s, float x, float y) {
    int i = 0, n = (int)strlen(s);
    while (i < n) {
        int j = i; Color c = K_TEXT;
        if (s[i] == '-' && s[i + 1] == '-') { j = n; c = K_COM; }
        else if (s[i] == '"' || s[i] == '\'') {
            char q = s[i]; j = i + 1;
            while (j < n && s[j] != q) { if (s[j] == '\\' && j + 1 < n) j++; j++; }
            if (j < n) j++;
            c = K_STR;
        } else if (isdigit((unsigned char)s[i])) {
            while (j < n && (isalnum((unsigned char)s[j]) || s[j] == '.')) j++;
            c = K_NUM;
        } else if (isalpha((unsigned char)s[i]) || s[i] == '_') {
            while (j < n && idc(s[j])) j++;
            if (inList(KW, s + i, j - i)) c = K_KW;
            else if ((isApi(s + i, j - i) || (j - i == 5 && strncmp(s + i, "start", 5) == 0)) && !(i > 0 && s[i - 1] == '.')) c = K_API;
        } else {
            // 記号や日本語は次の区切りまでまとめて描く
            j = i + 1;
            while (j < n && !(idc(s[j]) || s[j] == '"' || s[j] == '\'' || (s[j] == '-' && s[j + 1] == '-'))) j++;
        }
        x += drawSeg(s + i, j - i, x, y, c);
        i = j;
    }
}

// ---------------- 書き間違いのチェック ----------------
// このファイルで作られている名前 (function xxx / local xxx / xxx = / 引数 / for の変数)
static char **defs = NULL; static int defCount = 0, defCap = 0;
static void addDef(const char *s, int n) {
    for (int i = 0; i < defCount; i++) if ((int)strlen(defs[i]) == n && strncmp(defs[i], s, n) == 0) return;
    if (defCount == defCap) { defCap = defCap ? defCap * 2 : 64; defs = realloc(defs, sizeof(char *) * defCap); }
    char *d = malloc(n + 1); memcpy(d, s, n); d[n] = 0; defs[defCount++] = d;
}
static bool isDef(const char *s, int n) {
    for (int i = 0; i < defCount; i++) if ((int)strlen(defs[i]) == n && strncmp(defs[i], s, n) == 0) return true;
    return false;
}

// 1行を「文字列・コメントの外」だけ見て、言葉ごとに fn を呼ぶ
typedef void (*TokFn)(int line, const char *s, int from, int to, int kind);  // kind 0 名前 1 全角文字
static void scanLine(int li, TokFn fn) {
    const char *s = lines[li]; int n = (int)strlen(s), i = 0;
    while (i < n) {
        if (s[i] == '-' && s[i + 1] == '-') return;
        if (s[i] == '"' || s[i] == '\'') {
            char q = s[i]; i++;
            while (i < n && s[i] != q) { if (s[i] == '\\') i++; i++; }
            i++; continue;
        }
        if (s[i] == '[' && s[i + 1] == '[') { const char *e = strstr(s + i + 2, "]]"); if (!e) return; i = (int)(e - s) + 2; continue; }
        if (isalpha((unsigned char)s[i]) || s[i] == '_') {
            int j = i; while (j < n && idc(s[j])) j++;
            fn(li, s, i, j, 0); i = j; continue;
        }
        if ((unsigned char)s[i] >= 0x80) {
            int sz = 0; GetCodepointNext(s + i, &sz); if (sz < 1) sz = 1;
            fn(li, s, i, i + sz, 1); i += sz; continue;
        }
        i++;
    }
}

static void collectDefs(int li, const char *s, int from, int to, int kind) {
    (void)li;
    if (kind) return;
    // 直前の言葉
    int p = from - 1; while (p >= 0 && s[p] == ' ') p--;
    int pe = p + 1; while (p >= 0 && idc(s[p])) p--;
    int ps = p + 1;
    bool afterFunction = pe - ps == 8 && strncmp(s + ps, "function", 8) == 0;
    bool afterLocal = pe - ps == 5 && strncmp(s + ps, "local", 5) == 0;
    bool afterFor = pe - ps == 3 && strncmp(s + ps, "for", 3) == 0;
    bool afterComma = pe == ps && p >= 0 && s[p] == ',';
    const char *q = s + to; while (*q == ' ') q++;
    bool assign = q[0] == '=' && q[1] != '=';
    bool inParams = false;
    // function name(a, b) の a, b
    const char *fp = strstr(s, "function");
    if (fp && fp < s + from) {
        const char *op = strchr(fp, '('), *clp = op ? strchr(op, ')') : NULL;
        if (op && op < s + from && (!clp || clp > s + from)) inParams = true;
    }
    if (afterFunction || afterLocal || afterFor || afterComma || assign || inParams) addDef(s + from, to - from);
}

static void collectWarn(int li, const char *s, int from, int to, int kind) {
    if (warnCount >= MAX_WARN) return;
    Warn *w = &warns[warnCount];
    if (kind == 1) {
        memset(w, 0, sizeof *w);
        w->line = li; w->from = from; w->to = to; w->kind = 1;
        memcpy(w->name, s + from, to - from); w->name[to - from] = 0;
        // 同じ行で続く全角文字はまとめる
        if (warnCount > 0 && warns[warnCount - 1].kind == 1 && warns[warnCount - 1].line == li && warns[warnCount - 1].to == from) { warns[warnCount - 1].to = to; return; }
        warnCount++;
        return;
    }
    // 名前( の形で、前が . : でなく、知らない名前
    const char *q = s + to; while (*q == ' ') q++;
    if (*q != '(') return;
    if (from > 0 && (s[from - 1] == '.' || s[from - 1] == ':')) return;
    int n = to - from;
    if (inList(KW, s + from, n) || inList(LUA_STD, s + from, n) || isApi(s + from, n) || isDef(s + from, n)) return;
    // function name( の定義そのもの
    int p = from - 1; while (p >= 0 && s[p] == ' ') p--;
    if (p >= 7 && strncmp(s + p - 7, "function", 8) == 0) return;
    memset(w, 0, sizeof *w);
    w->line = li; w->from = from; w->to = to; w->kind = 0;
    if (n >= (int)sizeof w->name) n = sizeof w->name - 1;
    memcpy(w->name, s + from, n); w->name[n] = 0;
    const char *sg = api_similar(w->name);
    if (sg) snprintf(w->suggest, sizeof w->suggest, "%s", sg);
    warnCount++;
}

// ---- find("名前") / image("ファイル") / change_scene("シーン") の名前が、本当にあるか ----
static int editDist(const char *a, const char *b) {   // バイト単位の近さ (短い名前用)
    int la = (int)strlen(a), lb = (int)strlen(b);
    if (la > 60 || lb > 60) return 99;
    int prev[64], cur[64];
    for (int j = 0; j <= lb; j++) prev[j] = j;
    for (int i = 1; i <= la; i++) {
        cur[0] = i;
        for (int j = 1; j <= lb; j++) {
            int c = prev[j - 1] + (tolower((unsigned char)a[i - 1]) != tolower((unsigned char)b[j - 1]));
            if (prev[j] + 1 < c) c = prev[j] + 1;
            if (cur[j - 1] + 1 < c) c = cur[j - 1] + 1;
            cur[j] = c;
        }
        memcpy(prev, cur, sizeof(int) * (lb + 1));
    }
    return prev[lb];
}
static void projDirOf(char *out, size_t n) {   // .../<プロジェクト>/scripts/x.lua か .../<プロジェクト>/main.lua
    char d[1024]; snprintf(d, sizeof d, "%s", GetDirectoryPath(path));
    if (strcmp(GetFileName(d), "scripts") == 0) snprintf(out, n, "%s", GetPrevDirectoryPath(d));
    else snprintf(out, n, "%s", d);
}
static int nameStringAt(const char *s, int c, int *start, char *quote);
static void checkNameRefs(int li) {
    keyNamesInit();
    const char *s = lines[li]; int n = (int)strlen(s);
    char pd[1024]; projDirOf(pd, sizeof pd);
    bool inStr = false; char q = 0;
    for (int i = 0; i < n && warnCount < MAX_WARN; i++) {
        if (!inStr && s[i] == '-' && s[i + 1] == '-') return;
        if (inStr) { if (s[i] == '\\') i++; else if (s[i] == q) inStr = false; continue; }
        if (s[i] != '"' && s[i] != '\'') continue;
        inStr = true; q = s[i];
        int st = 0; char qq;
        int kind = nameStringAt(s, i + 1, &st, &qq);
        if (kind < 0) continue;
        int e = st; while (e < n && s[e] != q && s[e] != '\\') e++;
        if (e >= n || s[e] != q) continue;            // 閉じていない / \ を使っている
        int a = e + 1; while (a < n && s[a] == ' ') a++;
        if (a < n && s[a] != ')' && s[a] != ',') continue;   // "Enemy" .. i のような組み立てた名前は見ない
        int len = e - st;
        if (len <= 0 || len >= 127) continue;
        char nm[128]; memcpy(nm, s + st, len); nm[len] = 0;
        int wk = -1; const char *sug = NULL;
        if (kind == NM_OBJ) {
            if (nmCount[NM_ALLOBJ] == 0) continue;   // まだ名前の一覧をもらっていない
            bool found = false; int best = 99;
            for (int k = 0; k < nmCount[NM_ALLOBJ]; k++) {
                const char *o = nmList[NM_ALLOBJ][k];
                if (!o) continue;
                if (strcmp(o, nm) == 0) { found = true; break; }
                int d = editDist(o, nm);
                if (d < best) { best = d; sug = o; }
            }
            if (found) continue;
            int lim = len / 3; if (lim < 1) lim = 1;
            if (best > lim) sug = NULL;
            wk = 2;
        } else if (kind == NM_IMAGE || kind == NM_SOUND) {
            char fp[1300]; snprintf(fp, sizeof fp, "%s/%s", pd, nm);
            if (FileExists(fp)) continue;
            wk = 3;
            // images/ を書き忘れた時など
            const char *const *L = nmList[kind]; int LN = nmCount[kind]; int best = 99;
            for (int k = 0; k < LN; k++) {
                if (!L[k]) continue;
                const char *b = strrchr(L[k], '/'); b = b ? b + 1 : L[k];
                if (strcasecmp(b, nm) == 0 || strcasecmp(L[k], nm) == 0) { sug = L[k]; best = 0; break; }
                int d = editDist(L[k], nm); if (d < best) { best = d; sug = L[k]; }
            }
            int lim = len / 3; if (lim < 1) lim = 1;
            if (best > lim) sug = NULL;
        } else if (kind == NM_SCENE) {
            char fp[1300]; snprintf(fp, sizeof fp, "%s/scenes/%s.lua", pd, nm);
            if (FileExists(fp) || nmCount[NM_SCENE] == 0) continue;
            wk = 4; int best = 99;
            for (int k = 0; k < nmCount[NM_SCENE]; k++) { int d = editDist(nmList[NM_SCENE][k], nm); if (d < best) { best = d; sug = nmList[NM_SCENE][k]; } }
            int lim = len / 3; if (lim < 1) lim = 1;
            if (best > lim) sug = NULL;
        } else if (kind == NM_KEY) {
            if (hopla_key_valid(nm)) continue;
            int best = 99;
            for (int k = 0; k < nmCount[NM_KEY]; k++) { int d = editDist(nmList[NM_KEY][k], nm); if (d < best) { best = d; sug = nmList[NM_KEY][k]; } }
            int lim = len / 3; if (lim < 2) lim = len >= 4 ? 2 : 1;   // "spcae" (入れかわり) も space と分かるように
            if (best > lim) sug = NULL;
            wk = 6;
        } else if (kind == NM_GROUP) {
            // グループはスクリプトで self.group = "…" と付けることもあるので、近い名前がある (打ちまちがいらしい) 時だけ印を付ける
            if (nmCount[NM_GROUP] == 0) continue;
            bool found = false; int best = 99;
            for (int k = 0; k < nmCount[NM_GROUP]; k++) {
                const char *g = nmList[NM_GROUP][k];
                if (!g) continue;
                if (strcmp(g, nm) == 0) { found = true; break; }
                int d = editDist(g, nm); if (d < best) { best = d; sug = g; }
            }
            if (found) continue;
            int lim = len / 3; if (lim < 1) lim = 1;
            if (best > lim || !sug) continue;
            // このスクリプトのほかの所にも "名前" があれば (group = "名前" で付けている時など) 印は付けない
            char qn[132]; snprintf(qn, sizeof qn, "\"%s\"", nm);
            int seen = 0;
            for (int k = 0; k < lineCount && seen < 2; k++) for (const char *f = strstr(lines[k], qn); f && seen < 2; f = strstr(f + 1, qn)) seen++;
            if (seen >= 2) continue;
            wk = 5;
        }
        if (wk < 0) continue;
        Warn *w = &warns[warnCount++];
        memset(w, 0, sizeof *w);
        w->line = li; w->from = st; w->to = e; w->kind = wk;
        snprintf(w->name, sizeof w->name, "%s", nm);
        if (sug) snprintf(w->suggest, sizeof w->suggest, "%s", sug);
    }
}

static void runCheck(void) {
    checkDirty = false;
    char *t = getText();
    lua_State *l = luaL_newstate();
    char chunk[300]; snprintf(chunk, sizeof chunk, "=%s", title);
    synBad = luaL_loadbufferx(l, t, strlen(t), chunk, "t") != LUA_OK;
    if (synBad) err_analyze_text(lua_tostring(l, -1), t, &synErr);
    lua_close(l);
    free(t);
    for (int i = 0; i < defCount; i++) free(defs[i]);
    defCount = 0;
    for (int i = 0; i < lineCount; i++) scanLine(i, collectDefs);
    warnCount = 0;
    for (int i = 0; i < lineCount; i++) scanLine(i, collectWarn);
    for (int i = 0; i < lineCount; i++) checkNameRefs(i);
}

static const Warn *warnAt(int line) {
    for (int i = 0; i < warnCount; i++) if (warns[i].line == line) return &warns[i];
    return NULL;
}

static void warnText(const Warn *w, char *out, size_t n) {
    if (w->kind >= 2) {
        const char *base = w->kind == 2 ? T("「%s」という名前のオブジェクトは、どのシーンにもありません (find は nil になります)")
                         : w->kind == 3 ? T("「%s」というファイルは、プロジェクトのフォルダにありません")
                         : w->kind == 6 ? T("「%s」というキーはありません (例: \"left\" \"space\" \"a\" \"enter\")")
                         : w->kind == 5 ? T("「%s」というグループは、シーンにもスクリプトにも見つかりません (find_group は空っぽになります)")
                         : T("「%s」というシーンはありません");
        char a[400]; snprintf(a, sizeof a, base, w->name);
        if (w->suggest[0]) { char b[300]; snprintf(b, sizeof b, T("もしかして「%s」?"), w->suggest); snprintf(out, n, "%s  %s", a, b); }
        else snprintf(out, n, "%s", a);
        return;
    }
    if (w->kind == 1) {
        if (strcmp(w->name, "\xE3\x80\x80") == 0) snprintf(out, n, "%s", T("全角スペースが入っています。半角スペースにしてください (文字列やコメントの中なら大丈夫)"));
        else snprintf(out, n, T("全角の「%s」が入っています。命令や記号は半角で書きます (文字列やコメントの中なら大丈夫)"), w->name);
    } else if (w->suggest[0]) snprintf(out, n, T("「%s」という命令は見つかりません。もしかして「%s」?"), w->name, w->suggest);
    else snprintf(out, n, T("「%s」という命令は見つかりません。つづりを確かめてください (ほかのファイルで作った関数なら大丈夫です)"), w->name);
}

// ---------------- 入力候補 ----------------
static int wordStart(const char *s, int c) {   // カーソルの前の「名前」(self.x のような . も含む) の始まり
    int p = c;
    while (p > 0 && (idc(s[p - 1]) || s[p - 1] == '.')) p--;
    return p;
}

// カーソルが find("…") などの文字列の中なら、その種類 (NM_*) と文字列の始まりを返す。違えば -1
static int nameStringAt(const char *s, int c, int *start, char *quote) {
    bool inStr = false; char q = 0; int qs = -1;
    for (int i = 0; i < c; i++) {
        if (!inStr && s[i] == '-' && s[i + 1] == '-') return -1;
        if (!inStr && (s[i] == '"' || s[i] == '\'')) { inStr = true; q = s[i]; qs = i; }
        else if (inStr && s[i] == '\\') i++;
        else if (inStr && s[i] == q) inStr = false;
    }
    if (!inStr) return -1;
    int p = qs - 1;
    while (p >= 0 && s[p] == ' ') p--;
    if (p < 0 || s[p] != '(') return -1;
    p--; while (p >= 0 && s[p] == ' ') p--;
    int e = p + 1;
    while (p >= 0 && idc(s[p])) p--;
    int b = p + 1, n = e - b;
    if (n <= 0) return -1;
    if (b > 0 && (s[b - 1] == '.' || s[b - 1] == ':')) return -1;   // map:find("^") などは別の命令
    static const struct { const char *f; int kind; } F[] = {
        { "find", NM_OBJ }, { "find_all", NM_OBJ }, { "spawn", NM_OBJ }, { "send", NM_OBJ },
        { "image", NM_IMAGE }, { "image_frame", NM_IMAGE }, { "image_part", NM_IMAGE }, { "image_size", NM_IMAGE }, { "billboard", NM_IMAGE },
        { "sound", NM_SOUND }, { "music", NM_SOUND }, { "change_scene", NM_SCENE }, { "find_group", NM_GROUP },
        { "key", NM_KEY }, { "key_pressed", NM_KEY }, { "key_released", NM_KEY },
    };
    for (size_t k = 0; k < sizeof F / sizeof F[0]; k++)
        if ((int)strlen(F[k].f) == n && strncmp(F[k].f, s + b, n) == 0) { *start = qs + 1; *quote = q; return F[k].kind; }
    return -1;
}

static void updateAutocomplete(void) {
    keyNamesInit();
    acCount = 0; acInStr = false;
    const char *s = lines[cl];
    {   // 文字列の中: 名前の候補
        int st = 0; char q = '"';
        int kind = nameStringAt(s, cc, &st, &q);
        if (kind >= 0) {
            int n = cc - st;
            for (int i = 0; i < nmCount[kind] && acCount < 8; i++) {
                const char *nm = nmList[kind][i];
                if (!nm || !nm[0]) continue;
                // "images/hero.png" は "images/h" でも "h" でも出す (ファイル名の頭でも合わせる)
                const char *base = strrchr(nm, '/'); base = base ? base + 1 : nm;
                bool ok = ((int)strlen(nm) >= n && strncasecmp(nm, s + st, n) == 0) ||
                          (n > 0 && !memchr(s + st, '/', n) && (int)strlen(base) >= n && strncasecmp(base, s + st, n) == 0);
                if (!ok) continue;
                if ((int)strlen(nm) == n && strncmp(nm, s + st, n) == 0) continue;   // もう全部書いてある
                bool dup = false; for (int k = 0; k < acCount; k++) if (strcmp(acBuf[k], nm) == 0) dup = true;
                if (dup) continue;
                snprintf(acBuf[acCount], sizeof acBuf[0], "%s", nm);
                acItems[acCount] = acBuf[acCount]; acCount++;
            }
            acFrom = st; acInStr = true; acQuote = q;
            if (acCount == 0) acOpen = false;
            if (acSel >= acCount) acSel = 0;
            return;
        }
    }
    int from = wordStart(s, cc);
    int n = cc - from;
    if (n < 2 || isdigit((unsigned char)s[from])) { acOpen = false; return; }
    // コメントや文字列の中では出さない
    bool inStr = false; char q = 0;
    for (int i = 0; i < from; i++) {
        if (!inStr && s[i] == '-' && s[i + 1] == '-') { acOpen = false; return; }
        if (!inStr && (s[i] == '"' || s[i] == '\'')) { inStr = true; q = s[i]; }
        else if (inStr && s[i] == '\\') i++;
        else if (inStr && s[i] == q) inStr = false;
    }
    if (inStr) { acOpen = false; return; }
    acFrom = from;
    for (int i = 0; i < API_DOC_COUNT && acCount < 8; i++) {
        const char *nm = API_DOCS[i].name;
        if ((int)strlen(nm) > n && strncasecmp(nm, s + from, n) == 0) acItems[acCount++] = nm;
    }
    for (int i = 0; i < api_alias_count() && acCount < 8; i++) {   // json_decode・to_screen など、まとめて書いた方の名前も
        const char *nm = api_alias_name(i);
        if ((int)strlen(nm) > n && strncasecmp(nm, s + from, n) == 0) acItems[acCount++] = nm;
    }
    const char *kws[] = { "function", "local", "return", "then", "else", "elseif", "while", "repeat", "until", "false", "true", "nil", NULL };
    for (int i = 0; kws[i] && acCount < 8; i++) {
        if ((int)strlen(kws[i]) > n && strncmp(kws[i], s + from, n) == 0 && !api_find(kws[i], -1)) acItems[acCount++] = kws[i];
    }
    for (int i = 0; i < defCount && acCount < 8; i++) {
        if ((int)strlen(defs[i]) > n && strncmp(defs[i], s + from, n) == 0 && !api_find(defs[i], -1)) {
            bool dup = false; for (int k = 0; k < acCount; k++) if (strcmp(acItems[k], defs[i]) == 0) dup = true;
            if (!dup) acItems[acCount++] = defs[i];
        }
    }
    if (acCount == 0) acOpen = false;
    if (acSel >= acCount) acSel = 0;
}

static void acceptAutocomplete(void) {
    if (!acOpen || acSel < 0 || acSel >= acCount) return;
    const char *nm = acItems[acSel];
    snapshot(0);
    // 書きかけの部分を消して、名前を入れる
    memmove(lines[cl] + acFrom, lines[cl] + cc, strlen(lines[cl] + cc) + 1);
    cc = acFrom;
    insertText(nm);
    if (acInStr) {   // 文字列の中: 閉じる " が無ければ足して、その後ろへ
        if (lines[cl][cc] == acQuote) cc++;
        else { char qq[2] = { acQuote, 0 }; insertText(qq); }
        acOpen = false; acInStr = false;
        return;
    }
    const ApiDoc *d = api_find(nm, -1);
    if (d && d->cat != AC_FIELD && d->cat != AC_LUA && d->cat != AC_EVENT && lines[cl][cc] != '(') {
        bool args = strstr(d->sig, "()") == NULL;
        insertText("()");
        if (args) cc--;
    }
    acOpen = false;
}

// カーソルのところの命令 (書いている途中のカッコの中ならその命令)
static const ApiDoc *apiAtCaret(void) {
    const char *s = lines[cl];
    int from = wordStart(s, cc), to = cc;
    while (s[to] && (idc(s[to]) || s[to] == '.')) to++;
    const ApiDoc *d = to > from ? api_find(s + from, to - from) : NULL;
    if (d) return d;
    // 開いたままの ( の前の名前
    int depth = 0;
    for (int i = cc - 1; i >= 0; i--) {
        if (s[i] == ')') depth++;
        else if (s[i] == '(') {
            if (depth == 0) {
                int e = i; while (e > 0 && s[e - 1] == ' ') e--;
                int b = e; while (b > 0 && (idc(s[b - 1]) || s[b - 1] == '.')) b--;
                if (e > b) return api_find(s + b, e - b);
                return NULL;
            }
            depth--;
        }
    }
    return NULL;
}

// ---------------- 画面 ----------------
static bool kbtn(int id, Rectangle r, const char *label, bool primary, Vector2 m, bool pressed, bool released, bool input) {
    bool h = input && CheckCollisionPointRec(m, r);
    if (h && pressed) pressedBtn = id;
    bool clicked = false;
    if (pressedBtn == id && released) { clicked = h; pressedBtn = -1; }
    Color bg = primary ? (h ? K_CYAN_D : K_CYAN) : (h ? K_LIGHT : WHITE);
    DrawRectangleRounded(r, 0.25f, 6, bg);
    if (!primary) DrawRectangleRoundedLinesEx(r, 0.25f, 6, 1, h ? K_CYAN : K_BORDER);
    float sz = 15 * g_set.textScale;
    Vector2 ms = font_measure(label, sz);
    if (ms.x > r.width - 8) { sz = fmaxf(10, sz * (r.width - 8) / ms.x); ms = font_measure(label, sz); }
    font_draw(label, r.x + (r.width - ms.x) / 2, r.y + (r.height - ms.y) / 2, sz, primary ? WHITE : K_TEXT);
    return clicked;
}
static float kbw(const char *l, float minW) { return fmaxf(minW, font_measure(l, 15 * g_set.textScale).x + 24); }

// 1行に収まらなければ「…」で切る
static void textFit(const char *s, float x, float y, float size, Color c, float maxW) {
    if (font_measure(s, size).x <= maxW) { font_draw(s, x, y, size, c); return; }
    char buf[1024]; snprintf(buf, sizeof buf, "%s", s);
    int len = (int)strlen(buf);
    while (len > 0) {
        do { len--; } while (len > 0 && ((unsigned char)buf[len] & 0xC0) == 0x80);
        buf[len] = 0;
        char t[1100]; snprintf(t, sizeof t, "%s…", buf);
        if (font_measure(t, size).x <= maxW) { font_draw(t, x, y, size, c); return; }
    }
}

static void wavy(float x0, float x1, float y, Color c) {
    for (float x = x0; x < x1; x += 4) DrawLineEx((Vector2){ x, y + ((int)((x - x0) / 4) % 2 ? 2 : 0) }, (Vector2){ fminf(x + 4, x1), y + ((int)((x - x0) / 4) % 2 ? 0 : 2) }, 1.5f, c);
}

void code_goto(int line, const char *note) {
    if (!isOpen || line < 1) return;
    cl = line - 1; if (cl >= lineCount) cl = lineCount - 1;
    cc = indentOf(lines[cl]);
    markLine = cl;
    snprintf(markNote, sizeof markNote, "%s", note ? note : "");
    scrollY = fmaxf(0, cl * LH - 120);
    caretT = GetTime();
}

const char *code_help_word(void) { return helpWord; }
const char *code_help_page(void) { return helpPage; }

// ---- 検索 (Ctrl+F) ----
static bool findOpen = false;
static char findBuf[128] = "";
static bool replOpen = false; static char replBuf[128] = ""; static int findFocus = 0;   // Ctrl+H の置きかえ。0 検索の欄 / 1 置きかえの欄
static Rectangle findRect;
static bool gotoOpen = false; static char gotoBuf[8] = "";   // Ctrl+G: 行へ移動   // 検索の欄の場所 (前のフレーム)。ここを押しても本文のカーソルは動かさない
// 英字の大文字・小文字は区別しない
static const char *findIn(const char *s, const char *w) {
    size_t n = strlen(w);
    if (!n) return NULL;
    for (const char *p = s; *p; p++) {
        size_t i = 0;
        while (i < n && p[i]) {
            unsigned char a = (unsigned char)p[i], b = (unsigned char)w[i];
            if (a >= 'A' && a <= 'Z') a += 32;
            if (b >= 'A' && b <= 'Z') b += 32;
            if (a != b) break;
            i++;
        }
        if (i == n) return p;
    }
    return NULL;
}
static int findCount(int *nth) {
    int total = 0; *nth = 0;
    for (int i = 0; i < lineCount; i++)
        for (const char *p = findIn(lines[i], findBuf); p; p = findIn(p + 1, findBuf)) {
            total++;
            if (i == cl && (int)(p - lines[i]) == cc) *nth = total;
        }
    return total;
}
// li 行の at から len バイトを replBuf に置きかえる
static void replaceAt(int li, int at, int len) {
    size_t n = strlen(lines[li]), r = strlen(replBuf);
    char *m = malloc(n - len + r + 1);
    memcpy(m, lines[li], at); memcpy(m + at, replBuf, r); memcpy(m + at + r, lines[li] + at + len, n - at - len + 1);
    free(lines[li]); lines[li] = m;
}
static bool findGo(int dir);
// カーソルが見つけた所にあれば置きかえて次へ。なければ次を探すだけ
static void replaceOne(void) {
    if (!findBuf[0]) return;
    const char *p = findIn(lines[cl] + cc, findBuf);
    if (p && p == lines[cl] + cc) {
        snapshot(0);
        replaceAt(cl, cc, (int)strlen(findBuf));
        cc += (int)strlen(replBuf);
        touched(); lastEditKind = 0;
        if (!findGo(1)) setStatusK(T("置きかえました (ほかにはありません)"));
    } else if (!findGo(1)) setStatusK(T("見つかりませんでした"));
}
static void replaceAll(void) {
    if (!findBuf[0]) return;
    int fl = (int)strlen(findBuf), rl = (int)strlen(replBuf), count = 0;
    for (int i = 0; i < lineCount; i++) if (findIn(lines[i], findBuf)) { count = 1; break; }
    if (!count) { setStatusK(T("見つかりませんでした")); return; }
    count = 0;
    snapshot(0);
    for (int i = 0; i < lineCount; i++) {
        int from = 0;
        for (const char *p; (p = findIn(lines[i] + from, findBuf)) != NULL; ) {
            int at = (int)(p - lines[i]);
            replaceAt(i, at, fl);
            if (i == cl && cc > at) cc = cc >= at + fl ? cc + rl - fl : at;
            from = at + rl; count++;
        }
    }
    clampCaret(); touched(); lastEditKind = 0;
    char m[128]; snprintf(m, sizeof m, T("%d か所を置きかえました (Ctrl+Z で戻せます)"), count); setStatusK(m);
}

// dir = 1 で次、-1 で前。見つかったらカーソルをそこへ
static bool findGo(int dir) {
    if (!findBuf[0] || lineCount == 0) return false;
    for (int step = 0; step <= lineCount; step++) {
        int li = ((cl + dir * step) % lineCount + lineCount) % lineCount;
        const char *s = lines[li];
        int best = -1;
        for (const char *p = findIn(s, findBuf); p; p = findIn(p + 1, findBuf)) {
            int at = (int)(p - s);
            if (dir > 0) {
                if (step == 0 && at <= cc) continue;
                best = at; break;
            } else {
                if (step == 0 && at >= cc) break;
                best = at;
            }
        }
        if (step == lineCount && best < 0) break;
        if (best >= 0) { cl = li; cc = best; caretT = GetTime(); return true; }
    }
    // 1つだけで今いる所がそれ、の時
    int nth; if (findCount(&nth) > 0) return true;
    return false;
}

static void ensureCaretVisible(Rectangle TA) {
    float cy = cl * LH;
    if (cy < scrollY) scrollY = cy;
    if (cy + LH > scrollY + TA.height - 30) scrollY = cy + LH - TA.height + 30;
}

int code_draw(Rectangle A, Vector2 m, bool pressed, bool down, bool released, bool input, bool allowExternal) {
    int result = CODE_NONE;
    FS = (float)g_set.codeFont; LH = roundf(FS * 1.45f);
    checkDisk(false);
    if (checkDirty && GetTime() - lastEditT2 > 0.35) runCheck();
    // 自動保存 (オプションの「変更を自動で保存する」)。打つ手が 4 秒止まって、書きまちがいが無い時だけ。
    // パソコンが急に止まっても、書いたスクリプトが消えないように。書きかけで文が壊れている間は保存しない
    {
        static double autoFailT = -100;
        if (g_set.autosave && modified && !checkDirty && !synBad && lastEditT2 > 0 && GetTime() - lastEditT2 > 4 && GetTime() - autoFailT > 10) {
            if (saveFile()) { setStatusK(T("自動で保存しました")); result = CODE_SAVED; }
            else autoFailT = GetTime();
        }
    }
    DrawRectangleRec(A, WHITE);
    DrawRectangle((int)A.x, (int)A.y, (int)A.width, 1, K_BORDER);
    float ts = g_set.textScale;

    // 上のバー
    float bx = A.x + 12, by = A.y + 8;
    float rx = A.x + A.width - 12;
    const char *lClose = T("閉じる"), *lSave = T("保存"), *lUndo = T("元に戻す"), *lRedo = T("やり直す"), *lExt = T("外部エディタで開く"), *lHelp = T("ヘルプ");
    Rectangle bClose = { rx - kbw(lClose, 80), by, kbw(lClose, 80), 32 }; rx -= bClose.width + 8;
    Rectangle bSave = { rx - kbw(lSave, 70), by, kbw(lSave, 70), 32 }; rx -= bSave.width + 8;
    Rectangle bRedo = { rx - kbw(lRedo, 80), by, kbw(lRedo, 80), 32 }; rx -= bRedo.width + 8;
    Rectangle bUndo = { rx - kbw(lUndo, 80), by, kbw(lUndo, 80), 32 }; rx -= bUndo.width + 8;
    Rectangle bHelp = { rx - kbw(lHelp, 60), by, kbw(lHelp, 60), 32 }; rx -= bHelp.width + 8;
    Rectangle bExt = { rx - kbw(lExt, 110), by, kbw(lExt, 110), 32 }; if (allowExternal) rx -= bExt.width + 8;
    font_draw("{ }", bx, by + 6, 16 * ts, K_CYAN);
    char t[300]; snprintf(t, sizeof t, "%s%s", title, modified ? "  ●" : "");
    textFit(t, bx + 34, by + 6, 17 * ts, K_TEXT, rx - bx - 40);
    if (kbtn(1, bClose, lClose, false, m, pressed, released, input)) { if (code_close()) return CODE_CLOSED; }
    if (kbtn(2, bSave, lSave, true, m, pressed, released, input)) { if (saveFile()) result = CODE_SAVED; }
    if (kbtn(3, bUndo, lUndo, false, m, pressed, released, input)) undo();
    if (kbtn(9, bRedo, lRedo, false, m, pressed, released, input)) redo();
    if (kbtn(5, bHelp, lHelp, false, m, pressed, released, input)) {
        const ApiDoc *d = apiAtCaret();
        snprintf(helpPage, sizeof helpPage, "api"); snprintf(helpWord, sizeof helpWord, "%s", d ? d->name : "");
        result = CODE_HELP;
    }
    if (allowExternal && kbtn(4, bExt, lExt, false, m, pressed, released, input)) { if (saveFile()) result = CODE_EXTERNAL; }

    // 入力補助のボタン (タッチでも書きやすいように)
    // { ボタンの文字, 入れる文字, 入れた後カーソルを何文字戻すか }
    static const struct { const char *label, *text; int back; } snips[] = {
        { "self.x", "self.x", 0 }, { "self.y", "self.y", 0 }, { "key", "key(\"right\")", 0 },
        { "if", NULL, 0 }, { "end", "end", 0 }, { "find", "find(\"\")", 2 }, { "hit", "hit(self, )", 1 },
        { "sound", "sound(\"sounds/\")", 2 }, { "print", "print()", 1 }, { "=", " = ", 0 }, { "==", " == ", 0 },
        { "+", " + ", 0 }, { "-", " - ", 0 }, { "*", " * ", 0 }, { "(", "(", 0 }, { ")", ")", 0 }, { "\"", "\"", 0 }, { ".", ".", 0 },
    };
    float sx = A.x + 12, sy = A.y + 48;
    for (int i = 0; i < (int)(sizeof snips / sizeof snips[0]); i++) {
        float w = font_measure(snips[i].label, 15 * ts).x + 20; if (w < 36) w = 36;
        if (sx + w > A.x + A.width - 12) break;
        Rectangle r = { sx, sy, w, 30 };
        if (kbtn(100 + i, r, snips[i].label, false, m, pressed, released, input)) {
            snapshot(0);
            if (!snips[i].text) {
                // if 〜 then 〜 end の形を入れて、条件を書く位置にカーソルを置く
                int ind = indentOf(lines[cl]);
                int sl = cl, sc = cc;
                char buf[512];
                snprintf(buf, sizeof buf, "if  then\n%*s\n%*send", ind + 2, "", ind, "");
                insertText(buf);
                cl = sl; cc = sc + 3;
            } else {
                insertText(snips[i].text);
                cc -= snips[i].back;
            }
            clampCaret();
            acOpen = false;
        }
        sx += w + 6;
    }

    // 下: 情報バー (と、書き間違いがある時のエラーのバー)
    float infoH = 28 * ts;
    bool showErrBar = synBad || markLine >= 0;
    float errH = showErrBar ? 56 * ts : 0;
    Rectangle TA = { A.x, A.y + 86, A.width, A.height - 86 - infoH - errH };
    DrawRectangle((int)TA.x, (int)TA.y, (int)TA.width, 1, K_BORDER);
    float gut = fmaxf(56, font_measure("0000", 14).x + 22);
    DrawRectangle((int)TA.x, (int)TA.y + 1, (int)gut, (int)TA.height - 1, (Color){ 0xF7, 0xFB, 0xFC, 255 });
    bool inT = input && CheckCollisionPointRec(m, TA);
    bool ctrl = IsKeyDown(KEY_LEFT_CONTROL) || IsKeyDown(KEY_RIGHT_CONTROL) || IsKeyDown(KEY_LEFT_SUPER) || IsKeyDown(KEY_RIGHT_SUPER);
    if (inT) {
        float wh = GetMouseWheelMove();
        if (ctrl && wh != 0) {   // Ctrl + ホイールで文字の大きさ
            g_set.codeFont += wh > 0 ? 2 : -2;
            if (g_set.codeFont < 12) g_set.codeFont = 12; if (g_set.codeFont > 36) g_set.codeFont = 36;
            settings_save();
        } else scrollY -= wh * LH * 3;
    }
    // 入力候補の一覧 (前のフレームの位置) をクリックした時
    static Rectangle acRect; static float acItemH = 0;
    if (acOpen && input && pressed && CheckCollisionPointRec(m, acRect)) {
        int k = (int)((m.y - acRect.y - 4) / acItemH);
        if (k >= 0 && k < acCount) { acSel = k; acceptAutocomplete(); }
        pressed = false; released = false;
    }
    // 指(マウス)でドラッグしてスクロール
    if (inT && pressed && !(findOpen && CheckCollisionPointRec(m, findRect))) { dragScroll = true; dragStartY = m.y; dragStartScroll = scrollY; dragMovedK = false; acOpen = false; }
    if (dragScroll) {
        if (fabsf(m.y - dragStartY) > 8) dragMovedK = true;
        if (dragMovedK) scrollY = dragStartScroll - (m.y - dragStartY);
        if (released) {
            // 動かさずに離したらカーソルを置く
            if (!dragMovedK && m.x > TA.x + gut) {
                if (IsKeyDown(KEY_LEFT_SHIFT) || IsKeyDown(KEY_RIGHT_SHIFT)) { if (!selOn) { selOn = true; selL = cl; selC = cc; } }
                else selOn = false;
                int li = (int)((m.y - TA.y - 8 + scrollY) / LH);
                if (li < 0) li = 0; if (li >= lineCount) li = lineCount - 1;
                cl = li;
                const char *s = lines[cl]; int n = (int)strlen(s), i = 0;
                float lx = TA.x + gut + 10 - scrollX;
                cc = n;
                while (i < n) {
                    int sz = 0; GetCodepointNext(s + i, &sz); if (sz <= 0) sz = 1;
                    float w0 = prefixW(s, i), w1 = prefixW(s, i + sz);
                    if (m.x < lx + (w0 + w1) / 2) { cc = i; break; }
                    i += sz;
                }
                caretT = GetTime();
                // ダブルクリックで単語を選ぶ
                static double lastClickT = -1; static int lastClickL = -1, lastClickC = -1;
                bool shiftNow = IsKeyDown(KEY_LEFT_SHIFT) || IsKeyDown(KEY_RIGHT_SHIFT);
                if (!shiftNow && GetTime() - lastClickT < 0.4 && lastClickL == cl && abs(lastClickC - cc) <= 3) { selectWordAt(); lastClickT = -1; }
                else { lastClickT = GetTime(); lastClickL = cl; lastClickC = cc; }
            }
            dragScroll = false;
        }
        if (!down && !released) dragScroll = false;
    }
    float maxS = fmaxf(0, lineCount * LH + 40 - TA.height);
    if (scrollY > maxS) scrollY = maxS; if (scrollY < 0) scrollY = 0;

    // 検索 (Ctrl+F で開く。文字を打つ / Enter・F3 で次 / Shift+Enter で前 / Esc で閉じる)
    // Ctrl+G: 番号を打って Enter でその行へ (エラーの行番号を見て飛ぶ時など)
    if (input && ctrl && IsKeyPressed(KEY_G)) { gotoOpen = true; findOpen = false; gotoBuf[0] = 0; acOpen = false; while (GetCharPressed() > 0) {} }
    if (input && gotoOpen) {
        int c;
        while ((c = GetCharPressed()) > 0) {
            size_t n = strlen(gotoBuf);
            if (c >= '0' && c <= '9' && n < sizeof gotoBuf - 1) { gotoBuf[n] = (char)c; gotoBuf[n + 1] = 0; }
        }
        if ((IsKeyPressed(KEY_BACKSPACE) || IsKeyPressedRepeat(KEY_BACKSPACE)) && gotoBuf[0]) gotoBuf[strlen(gotoBuf) - 1] = 0;
        if ((IsKeyPressed(KEY_ENTER) || IsKeyPressed(KEY_KP_ENTER)) && gotoBuf[0]) {
            int ln = atoi(gotoBuf);
            if (ln < 1) ln = 1; if (ln > lineCount) ln = lineCount;
            cl = ln - 1; cc = indentOf(lines[cl]); selOn = false; caretT = GetTime();
            scrollY = fmaxf(0, cl * LH - TA.height / 3);
            gotoOpen = false;
        }
        if (IsKeyPressed(KEY_ESCAPE)) gotoOpen = false;
        input = false;
    }
    bool inputBar = input;   // 検索中は下で input を止めるので、検索の欄のボタン用に覚えておく
    if (input && ctrl && (IsKeyPressed(KEY_F) || IsKeyPressed(KEY_H))) {
        bool wantRepl = IsKeyPressed(KEY_H);
        if (!findOpen) {
            // カーソルの所の単語を最初に入れておく
            const char *s = lines[cl]; int a0 = cc, b0 = cc;
            while (a0 > 0 && (isalnum((unsigned char)s[a0 - 1]) || s[a0 - 1] == '_')) a0--;
            while (s[b0] && (isalnum((unsigned char)s[b0]) || s[b0] == '_')) b0++;
            if (b0 > a0 && b0 - a0 < (int)sizeof findBuf) { memcpy(findBuf, s + a0, b0 - a0); findBuf[b0 - a0] = 0; }
        }
        {   // 1行の中を選んでいたら、それを探す
            int l0, c0, l1, c1;
            if (selRange(&l0, &c0, &l1, &c1) && l0 == l1 && c1 - c0 < (int)sizeof findBuf) { memcpy(findBuf, lines[l0] + c0, c1 - c0); findBuf[c1 - c0] = 0; cl = l0; cc = c0; selOn = false; }
        }
        findOpen = true; acOpen = false;
        replOpen = wantRepl; findFocus = wantRepl && findBuf[0] ? 1 : 0;
        while (GetCharPressed() > 0) {}
    }
    if (input && IsKeyPressed(KEY_F3)) { if (findGo(IsKeyDown(KEY_LEFT_SHIFT) || IsKeyDown(KEY_RIGHT_SHIFT) ? -1 : 1)) ensureCaretVisible(TA); else if (findBuf[0]) setStatusK(T("見つかりませんでした")); }
    if (input && findOpen) {
        int c;
        bool changed = false;
        if (replOpen && IsKeyPressed(KEY_TAB)) findFocus = !findFocus;
        char *fbuf = replOpen && findFocus ? replBuf : findBuf;
        while ((c = GetCharPressed()) > 0) {
            if (ctrl) continue;
            int sz = 0; const char *u = CodepointToUTF8(c, &sz);
            size_t n = strlen(fbuf);
            if (n + sz < sizeof findBuf) { memcpy(fbuf + n, u, sz); fbuf[n + sz] = 0; changed = true; }
        }
        if ((IsKeyPressed(KEY_BACKSPACE) || IsKeyPressedRepeat(KEY_BACKSPACE)) && fbuf[0]) {
            size_t n = strlen(fbuf);
            do { n--; } while (n > 0 && ((unsigned char)fbuf[n] & 0xC0) == 0x80);
            fbuf[n] = 0; changed = true;
        }
        if (fbuf == replBuf) changed = false;   // 置きかえの欄を打っている時は探しなおさない
        if (changed && findBuf[0]) {
            // 打つたびに、今の場所から最初に見つかる所へ (今の場所も含む)
            int sc = cc; cc = cc > 0 ? cc - 1 : 0;
            if (cc == 0 && sc == 0) { if (cl > 0) { cl--; cc = (int)strlen(lines[cl]); } else { cl = lineCount - 1; cc = (int)strlen(lines[cl]); } }
            if (findGo(1)) ensureCaretVisible(TA); else cc = sc;
        }
        bool enterK = IsKeyPressed(KEY_ENTER) || IsKeyPressed(KEY_KP_ENTER) || IsKeyPressedRepeat(KEY_ENTER);
        if (enterK && replOpen && findFocus) {   // Enter: 1つ置きかえて次へ / Ctrl+Enter: すべて
            if (ctrl) replaceAll(); else replaceOne();
            ensureCaretVisible(TA);
        }
        else if (enterK) {
            if (findGo(IsKeyDown(KEY_LEFT_SHIFT) || IsKeyDown(KEY_RIGHT_SHIFT) ? -1 : 1)) ensureCaretVisible(TA);
            else if (findBuf[0]) setStatusK(T("見つかりませんでした"));
        }
        if (IsKeyPressed(KEY_ESCAPE)) findOpen = false;
        if (ctrl && IsKeyPressed(KEY_S)) { if (saveFile()) result = CODE_SAVED; }
        if (ctrl && IsKeyPressed(KEY_Z)) { if (IsKeyDown(KEY_LEFT_SHIFT) || IsKeyDown(KEY_RIGHT_SHIFT)) redo(); else undo(); }   // 置きかえた後すぐ戻せるように
        if (ctrl && IsKeyPressed(KEY_Y)) redo();
        input = false;   // 検索中は 本文に打ちこまない
    }

    // キーボード
    if (input) {
        int c; bool typed = false;
        while ((c = GetCharPressed()) > 0) {
            if (ctrl) continue;
            int sz = 0; const char *u = CodepointToUTF8(c, &sz);
            char buf[8]; memcpy(buf, u, sz); buf[sz] = 0;
            if (hasSel()) { snapshot(0); deleteSel(); noSnap = true; }
            snapshot(1);
            insertText(buf);
            typed = idc((char)c) || c == '.';
            { int st; char q; if (nameStringAt(lines[cl], cc, &st, &q) >= 0) typed = true; }   // find(" の中では名前の候補
            if (!typed) acOpen = false;
        }
        if (typed && g_set.autocomplete) { acOpen = true; acSel = 0; }
        if (acOpen) updateAutocomplete();
        #define KP(k) (IsKeyPressed(k) || IsKeyPressedRepeat(k))
        bool acKeys = acOpen && acCount > 0;
        if (acKeys && (KP(KEY_TAB) || KP(KEY_ENTER) || KP(KEY_KP_ENTER))) acceptAutocomplete();
        else if (acKeys && KP(KEY_DOWN)) acSel = (acSel + 1) % acCount;
        else if (acKeys && KP(KEY_UP)) acSel = (acSel + acCount - 1) % acCount;
        else if (acKeys && IsKeyPressed(KEY_ESCAPE)) acOpen = false;
        else {
            bool shiftK = IsKeyDown(KEY_LEFT_SHIFT) || IsKeyDown(KEY_RIGHT_SHIFT);
            bool sel = hasSel();
            if ((KP(KEY_ENTER) || KP(KEY_KP_ENTER)) && sel) { snapshot(0); deleteSel(); noSnap = true; sel = false; }
            if (KP(KEY_ENTER) || KP(KEY_KP_ENTER)) newline();
            if ((KP(KEY_BACKSPACE) || KP(KEY_DELETE)) && sel) { snapshot(0); deleteSel(); acOpen = false; }
            else {
                if (KP(KEY_BACKSPACE) && ctrl) {   // Ctrl+Backspace: 前の単語を消す
                    selOn = true; selL = cl; selC = cc; wordLeft();
                    if (hasSel()) { snapshot(0); deleteSel(); } else selOn = false;
                    acOpen = false;
                }
                else if (KP(KEY_BACKSPACE)) { backspace(); if (acOpen) updateAutocomplete(); }
                if (KP(KEY_DELETE)) deleteForward();
            }
            if (KP(KEY_TAB)) {
                if (shiftK) indentLines(true);
                else if (sel) indentLines(false);
                else { snapshot(1); insertText("  "); }
            }
            bool altK = IsKeyDown(KEY_LEFT_ALT) || IsKeyDown(KEY_RIGHT_ALT);
            if (altK && KP(KEY_UP)) { acOpen = false; moveLines(-1); }
            if (altK && KP(KEY_DOWN)) { acOpen = false; moveLines(1); }
            // Shift を押しながら動かすと選ぶ。押さずに動かすと選ぶのをやめる
            bool mv = !altK && (KP(KEY_LEFT) || KP(KEY_RIGHT) || KP(KEY_UP) || KP(KEY_DOWN) || KP(KEY_HOME) || KP(KEY_END) || KP(KEY_PAGE_UP) || KP(KEY_PAGE_DOWN));
            if (mv) { if (shiftK) { if (!selOn) { selOn = true; selL = cl; selC = cc; } } else selOn = false; }
            if (KP(KEY_LEFT) && ctrl) { acOpen = false; wordLeft(); caretT = GetTime(); }
            else if (KP(KEY_RIGHT) && ctrl) { acOpen = false; wordRight(); caretT = GetTime(); }
            else if (KP(KEY_LEFT)) { acOpen = false; if (cc > 0) { do { cc--; } while (cc > 0 && ((unsigned char)lines[cl][cc] & 0xC0) == 0x80); } else if (cl > 0) { cl--; cc = (int)strlen(lines[cl]); } caretT = GetTime(); }
            else if (KP(KEY_RIGHT)) { acOpen = false; int n = (int)strlen(lines[cl]); if (cc < n) { cc++; while (cc < n && ((unsigned char)lines[cl][cc] & 0xC0) == 0x80) cc++; } else if (cl < lineCount - 1) { cl++; cc = 0; } caretT = GetTime(); }
            if (!altK && KP(KEY_UP) && cl > 0) { float px = prefixW(lines[cl], cc); cl--; cc = (int)strlen(lines[cl]); while (cc > 0 && prefixW(lines[cl], cc) > px) cc--; clampCaret(); caretT = GetTime(); }
            if (!altK && KP(KEY_DOWN) && cl < lineCount - 1) { float px = prefixW(lines[cl], cc); cl++; cc = (int)strlen(lines[cl]); while (cc > 0 && prefixW(lines[cl], cc) > px) cc--; clampCaret(); caretT = GetTime(); }
            // Ctrl+Home / Ctrl+End でファイルの最初・最後へ。Home / End は行の頭・終わり
            if (KP(KEY_HOME) && ctrl) { acOpen = false; cl = 0; cc = 0; caretT = GetTime(); ensureCaretVisible(TA); }
            else if (KP(KEY_HOME)) cc = indentOf(lines[cl]) < cc ? indentOf(lines[cl]) : 0;
            if (KP(KEY_END) && ctrl) { acOpen = false; cl = lineCount - 1; cc = (int)strlen(lines[cl]); caretT = GetTime(); ensureCaretVisible(TA); }
            else if (KP(KEY_END)) cc = (int)strlen(lines[cl]);
            // PageUp / PageDown で 1 画面ぶん動く (見えている所も一緒に動かす)
            if (KP(KEY_PAGE_UP) || KP(KEY_PAGE_DOWN)) {
                acOpen = false;
                int page = (int)((TA.height - 30) / LH) - 1; if (page < 1) page = 1;
                int d = KP(KEY_PAGE_UP) ? -page : page;
                float px = prefixW(lines[cl], cc);
                cl += d; if (cl < 0) cl = 0; if (cl > lineCount - 1) cl = lineCount - 1;
                cc = (int)strlen(lines[cl]); while (cc > 0 && prefixW(lines[cl], cc) > px) cc--;
                clampCaret();
                scrollY += d * LH; if (scrollY < 0) scrollY = 0;
                ensureCaretVisible(TA); caretT = GetTime();
            }
            if (IsKeyPressed(KEY_ESCAPE)) { if (hasSel()) selOn = false; else if (code_close()) return CODE_CLOSED; }
        }
        if (ctrl && IsKeyPressed(KEY_S)) { if (saveFile()) result = CODE_SAVED; }
        bool shift = IsKeyDown(KEY_LEFT_SHIFT) || IsKeyDown(KEY_RIGHT_SHIFT);
        if (ctrl && IsKeyPressed(KEY_Z)) { if (shift) redo(); else undo(); }
        if (ctrl && IsKeyPressed(KEY_Y)) redo();
        if (ctrl && IsKeyPressed(KEY_V)) { const char *cb = GetClipboardText(); if (cb && cb[0]) { snapshot(0); if (deleteSel()) noSnap = true; insertText(cb); noSnap = false; } }
        if (ctrl && (IsKeyPressed(KEY_SLASH) || IsKeyPressed(KEY_KP_DIVIDE))) { acOpen = false; if (hasSel()) toggleCommentLines(); else toggleComment(); }
        if (ctrl && (IsKeyPressed(KEY_D) || IsKeyPressedRepeat(KEY_D))) { acOpen = false; dupLines(); ensureCaretVisible(TA); }
        if (ctrl && IsKeyPressed(KEY_A)) { acOpen = false; selOn = true; selL = 0; selC = 0; cl = lineCount - 1; cc = (int)strlen(lines[cl]); caretT = GetTime(); }
        if (ctrl && IsKeyPressed(KEY_X)) {
            acOpen = false;
            char *t = selText();
            if (t) { SetClipboardText(t); free(t); snapshot(0); deleteSel(); setStatusK(T("選んだ所を切り取りました")); }
            else cutLine();
            ensureCaretVisible(TA);
        }
        if (ctrl && IsKeyPressed(KEY_C)) {
            char *t = selText();
            if (t) { SetClipboardText(t); free(t); setStatusK(T("選んだ所をコピーしました")); }
            else { SetClipboardText(lines[cl]); setStatusK(T("この行をコピーしました")); }
        }
        if (ctrl && (IsKeyPressed(KEY_EQUAL) || IsKeyPressed(KEY_KP_ADD))) { if (g_set.codeFont < 36) g_set.codeFont += 2; settings_save(); }
        if (ctrl && (IsKeyPressed(KEY_MINUS) || IsKeyPressed(KEY_KP_SUBTRACT))) { if (g_set.codeFont > 12) g_set.codeFont -= 2; settings_save(); }
        if (IsKeyPressed(KEY_F1)) {
            const ApiDoc *d = apiAtCaret();
            snprintf(helpPage, sizeof helpPage, "api"); snprintf(helpWord, sizeof helpWord, "%s", d ? d->name : "");
            result = CODE_HELP;
        }
        // カーソルが見えるようにスクロール
        if (IsKeyPressed(KEY_UP) || IsKeyPressed(KEY_DOWN) || IsKeyPressed(KEY_ENTER) || IsKeyPressedRepeat(KEY_UP) || IsKeyPressedRepeat(KEY_DOWN) || typed) ensureCaretVisible(TA);
    }

    int errLine = synBad && synErr.line > 0 ? synErr.line - 1 : -1;
    ui_clip_begin(TA.x, TA.y + 1, TA.width, TA.height - 1);
    int first = (int)(scrollY / LH); if (first < 0) first = 0;
    float textX = TA.x + gut + 10 - scrollX;
    float caretX = 0, caretY = 0;
    int bmL0 = -1, bmC0 = 0, bmL1 = -1, bmC1 = 0;
    bool bm = !findOpen && matchBracket(&bmL0, &bmC0, &bmL1, &bmC1);
    for (int i = first; i < lineCount; i++) {
        float y = TA.y + 8 + i * LH - scrollY;
        if (y > TA.y + TA.height) break;
        float ty = y + (LH - FS) / 2 - 3;
        if (i == errLine || i == markLine) DrawRectangle((int)(TA.x + gut), (int)y - 3, (int)(TA.width - gut), (int)LH, (Color){ 0xFD, 0xEC, 0xEE, 255 });
        else if (i == cl) DrawRectangle((int)(TA.x + gut), (int)y - 3, (int)(TA.width - gut), (int)LH, (Color){ 0xF0, 0xF9, 0xFC, 255 });
        char num[16]; snprintf(num, sizeof num, "%d", i + 1);
        float nw = font_measure(num, 14).x;
        font_draw(num, TA.x + gut - 10 - nw, ty + (FS - 14) / 2, 14, i == cl ? K_CYAN : K_SUB);
        // 行の印 (エラー / 注意)
        if (i == errLine || i == markLine) DrawCircle((int)(TA.x + 8), (int)(y + LH / 2 - 3), 4, K_ERR);
        else if (warnAt(i)) DrawCircle((int)(TA.x + 8), (int)(y + LH / 2 - 3), 4, K_WARN);
        // ここから本文: 横にスクロールしても 行番号の上に はみ出さない
        ui_clip_begin(TA.x + gut, TA.y + 1, TA.width - gut, TA.height - 1);
        // 全角文字は背景に色を付けて目立たせる / 知らない命令は波線
        for (int k = 0; k < warnCount; k++) if (warns[k].line == i) {
            float x0 = textX + prefixW(lines[i], warns[k].from), x1 = textX + prefixW(lines[i], warns[k].to);
            if (warns[k].kind == 1) DrawRectangle((int)x0, (int)y - 1, (int)fmaxf(4, x1 - x0), (int)LH - 4, (Color){ 0xFF, 0xD6, 0xDB, 255 });
        }
        if (bm && (i == bmL0 || i == bmL1)) {   // カーソルの所のカッコと、対になるカッコ
            for (int k = 0; k < 2; k++) {
                int L = k ? bmL1 : bmL0, C = k ? bmC1 : bmC0;
                if (L != i) continue;
                float x0 = textX + prefixW(lines[i], C), x1 = textX + prefixW(lines[i], C + 1);
                DrawRectangle((int)x0 - 1, (int)y - 1, (int)(x1 - x0) + 2, (int)LH - 4, (Color){ 0xC9, 0xF0, 0xD4, 255 });
                DrawRectangleLines((int)x0 - 1, (int)y - 1, (int)(x1 - x0) + 2, (int)LH - 4, (Color){ 0x3C, 0xB3, 0x71, 255 });
            }
        }
        {   // 選んだ範囲
            int l0, c0, l1, c1;
            if (selRange(&l0, &c0, &l1, &c1) && i >= l0 && i <= l1) {
                float x0 = textX + (i == l0 ? prefixW(lines[i], c0) : 0);
                float x1 = textX + prefixW(lines[i], i == l1 ? c1 : (int)strlen(lines[i])) + (i < l1 ? FS * 0.4f : 0);
                DrawRectangle((int)x0, (int)y - 1, (int)fmaxf(2, x1 - x0), (int)LH - 4, (Color){ 0xB8, 0xE4, 0xF2, 255 });
            }
        }
        if (findOpen && findBuf[0]) {
            size_t fl = strlen(findBuf);
            for (const char *p = findIn(lines[i], findBuf); p; p = findIn(p + 1, findBuf)) {
                int at = (int)(p - lines[i]);
                float x0 = textX + prefixW(lines[i], at), x1 = textX + prefixW(lines[i], at + (int)fl);
                bool cur = (i == cl && at == cc);
                DrawRectangle((int)x0, (int)y - 1, (int)fmaxf(2, x1 - x0), (int)LH - 4, cur ? (Color){ 0xFF, 0xC8, 0x4A, 255 } : (Color){ 0xFF, 0xEE, 0xA8, 255 });
            }
        }
        drawLineColored(lines[i], textX, ty);
        for (int k = 0; k < warnCount; k++) if (warns[k].line == i && warns[k].kind != 1) {
            float x0 = textX + prefixW(lines[i], warns[k].from), x1 = textX + prefixW(lines[i], warns[k].to);
            wavy(x0, x1, ty + FS + 1, K_WARN);
        }
        if (i == errLine) {
            float x0 = textX, x1 = textX + fmaxf(20, prefixW(lines[i], (int)strlen(lines[i])));
            wavy(x0 + prefixW(lines[i], indentOf(lines[i])), x1, ty + FS + 1, K_ERR);
        }
        if (i == cl) {
            caretX = textX + prefixW(lines[i], cc); caretY = y;
            if (fmod(GetTime() - caretT, 1.0) < 0.55) DrawRectangle((int)caretX, (int)y - 1, 2, (int)LH - 4, K_CYAN);
            if (input) ime_draw(caretX, y - 1, LH - 4, FS);
        }
        ui_clip_end();
    }
    ui_clip_end();
    {   // 横スクロールの調整
        float cx = prefixW(lines[cl], cc);
        float vis = TA.width - gut - 30;
        if (cx - scrollX > vis) scrollX = cx - vis;
        if (cx - scrollX < 0) scrollX = cx;
    }

    // 検索の欄 (右上)。Ctrl+H の時は下に置きかえの欄
    if (findOpen) {
        float bw = fminf(replOpen ? 560 : 460, TA.width - 40), rowH = 40, bh = replOpen ? rowH * 2 + 4 : rowH;
        Rectangle fb = { TA.x + TA.width - bw - 16, TA.y + 8, bw, bh };
        findRect = fb;
        DrawRectangleRounded((Rectangle){ fb.x + 2, fb.y + 3, fb.width, fb.height }, 0.12f, 6, (Color){ 0, 60, 80, 30 });
        DrawRectangleRounded(fb, 0.12f, 6, WHITE);
        DrawRectangleRoundedLinesEx(fb, 0.12f, 6, 1.5f, K_CYAN);
        const char *lF = T("検索:"), *lR = T("置きかえ:");
        float labW = font_measure(lF, 16).x; if (replOpen) labW = fmaxf(labW, font_measure(lR, 16).x);
        float lx = fb.x + 14 + labW + 6;
        int nth = 0, total = findBuf[0] ? findCount(&nth) : 0;
        char cnt[64];
        if (!findBuf[0]) snprintf(cnt, sizeof cnt, "%s", replOpen ? T("Tab: 欄を切りかえ") : T("Enter: 次 / Esc: 閉じる"));
        else if (total == 0) snprintf(cnt, sizeof cnt, "%s", T("見つかりません"));
        else if (nth > 0) snprintf(cnt, sizeof cnt, "%d / %d", nth, total);
        else snprintf(cnt, sizeof cnt, T("%d 件"), total);
        float cw = font_measure(cnt, 14).x;
        // 1段目: 検索
        float fy = fb.y + (rowH - 16) / 2 - 1;
        font_draw(lF, fb.x + 12, fy, 16, K_SUB);
        textFit(findBuf, lx, fy, 16, K_TEXT, fb.x + fb.width - cw - 24 - lx);
        if (!replOpen || findFocus == 0) {
            float tx = lx + fminf(font_measure(findBuf, 16).x, fb.x + fb.width - cw - 24 - lx);
            if (fmod(GetTime() - caretT, 1.0) < 0.6) DrawRectangle((int)tx + 1, (int)fy, 2, 18, K_CYAN);
        }
        font_draw(cnt, fb.x + fb.width - cw - 12, fy + 1, 14, total == 0 && findBuf[0] ? K_ERR : K_SUB);
        if (replOpen) {
            // 2段目: 置きかえ + ボタン
            float ry = fb.y + rowH + 4, ty2 = ry + (rowH - 16) / 2 - 3;
            DrawRectangle((int)fb.x + 8, (int)ry - 2, (int)fb.width - 16, 1, K_BORDER);
            font_draw(lR, fb.x + 12, ty2, 16, K_SUB);
            const char *lOne = T("置きかえ"), *lAll = T("すべて");
            Rectangle bAll = { fb.x + fb.width - 10 - kbw(lAll, 60), ry + 3, kbw(lAll, 60), rowH - 10 };
            Rectangle bOne = { bAll.x - 6 - kbw(lOne, 70), ry + 3, kbw(lOne, 70), rowH - 10 };
            float maxW = bOne.x - 10 - lx;
            textFit(replBuf, lx, ty2, 16, K_TEXT, maxW);
            if (findFocus == 1) {
                float tx = lx + fminf(font_measure(replBuf, 16).x, maxW);
                if (fmod(GetTime() - caretT, 1.0) < 0.6) DrawRectangle((int)tx + 1, (int)ty2, 2, 18, K_CYAN);
            }
            if (kbtn(10, bOne, lOne, false, m, pressed, released, inputBar)) { replaceOne(); ensureCaretVisible(TA); }
            if (kbtn(11, bAll, lAll, false, m, pressed, released, inputBar)) replaceAll();
            if (inputBar && pressed) {   // 欄を押すと、そちらに打てる
                if (CheckCollisionPointRec(m, (Rectangle){ fb.x, fb.y, fb.width, rowH })) findFocus = 0;
                else if (CheckCollisionPointRec(m, (Rectangle){ fb.x, ry, bOne.x - fb.x, rowH })) findFocus = 1;
            }
        }
    } else findRect = (Rectangle){ 0 };
    if (gotoOpen) {
        char lab[64]; snprintf(lab, sizeof lab, T("行へ移動 (1〜%d):"), lineCount);
        float lw = font_measure(lab, 16).x, bw = lw + 120;
        Rectangle gb = { TA.x + TA.width - bw - 16, TA.y + 8, bw, 40 };
        DrawRectangleRounded((Rectangle){ gb.x + 2, gb.y + 3, gb.width, gb.height }, 0.2f, 6, (Color){ 0, 60, 80, 30 });
        DrawRectangleRounded(gb, 0.2f, 6, WHITE);
        DrawRectangleRoundedLinesEx(gb, 0.2f, 6, 1.5f, K_CYAN);
        float gy = gb.y + 11;
        font_draw(lab, gb.x + 12, gy, 16, K_SUB);
        font_draw(gotoBuf, gb.x + 20 + lw, gy, 16, K_TEXT);
        float tx = gb.x + 20 + lw + font_measure(gotoBuf, 16).x;
        if (fmod(GetTime() - caretT, 1.0) < 0.6) DrawRectangle((int)tx + 1, (int)gy, 2, 18, K_CYAN);
    }

    // 入力候補の一覧
    if (acOpen && acCount > 0 && caretY > 0) {
        float iw = 0, ih = fmaxf(26, 16 * ts * 1.6f);
        for (int k = 0; k < acCount; k++) {
            const ApiDoc *d = api_find(acItems[k], -1);
            float w = font_measure(d ? d->sig : acItems[k], 15 * ts).x;
            if (w > iw) iw = w;
        }
        iw = fminf(iw + 30, TA.width - 40);
        float px = fminf(caretX, TA.x + TA.width - iw - 10), py = caretY + LH;
        float ph = acCount * ih + 8;
        if (py + ph > TA.y + TA.height) py = caretY - ph - 4;
        acRect = (Rectangle){ px, py, iw, ph }; acItemH = ih;
        DrawRectangleRounded((Rectangle){ px + 2, py + 3, iw, ph }, 0.08f, 6, (Color){ 0, 60, 80, 30 });
        DrawRectangleRounded(acRect, 0.08f, 6, WHITE);
        DrawRectangleRoundedLinesEx(acRect, 0.08f, 6, 1, K_CYAN);
        for (int k = 0; k < acCount; k++) {
            Rectangle it = { px + 4, py + 4 + k * ih, iw - 8, ih };
            if (k == acSel) DrawRectangleRounded(it, 0.2f, 6, K_LIGHT);
            const ApiDoc *d = api_find(acItems[k], -1);
            textFit(d ? d->sig : acItems[k], it.x + 8, it.y + (ih - 15 * ts) / 2, 15 * ts, k == acSel ? K_CYAN_D : K_TEXT, it.width - 12);
        }
    }

    // エラーのバー
    if (showErrBar) {
        float ey = TA.y + TA.height;
        DrawRectangle((int)A.x, (int)ey, (int)A.width, (int)errH, (Color){ 0xFD, 0xEC, 0xEE, 255 });
        DrawRectangle((int)A.x, (int)ey, (int)A.width, 2, K_ERR);
        char t1[300], t2[1024], line1[400];
        if (synBad) {
            err_text(&synErr, 1, t1, sizeof t1);
            err_text(&synErr, 3, t2, sizeof t2);
            char sug[200]; err_suggest_text(&synErr, sug, sizeof sug);
            if (sug[0]) { size_t n = strlen(t2); snprintf(t2 + n, sizeof t2 - n, "  %s", sug); }
            snprintf(line1, sizeof line1, T("%d 行目: %s"), synErr.line, t1);
        } else {
            snprintf(line1, sizeof line1, T("%d 行目: %s"), markLine + 1, markNote);
            snprintf(t2, sizeof t2, "%s", T("ゲームを動かした時にこの行でエラーが起きました。直して保存すると、ゲームが自動でやり直します"));
        }
        const char *lMore = T("くわしく");
        Rectangle bMore = { A.x + A.width - 12 - kbw(lMore, 80), ey + (errH - 30) / 2, kbw(lMore, 80), 30 };
        float maxW = bMore.x - A.x - 30;
        textFit(line1, A.x + 14, ey + 8, 15 * ts, K_ERR, maxW);
        textFit(t2, A.x + 14, ey + 8 + 22 * ts, 14 * ts, K_TEXT, maxW);
        if (kbtn(6, bMore, lMore, false, m, pressed, released, input)) {
            snprintf(helpPage, sizeof helpPage, "errors"); snprintf(helpWord, sizeof helpWord, "%s", synBad ? synErr.id : "");
            result = CODE_HELP;
        }
        if (input && CheckCollisionPointRec(m, (Rectangle){ A.x, ey, bMore.x - A.x, errH }) && pressed && errLine >= 0) {
            cl = errLine; cc = indentOf(lines[cl]); ensureCaretVisible(TA);   // バーを押したらその行へ
        }
    }

    // 情報バー: 命令の説明 / 注意 / お知らせ
    float yb = A.y + A.height - infoH;
    DrawRectangle((int)A.x, (int)yb, (int)A.width, (int)infoH + 1, (Color){ 0xF7, 0xFB, 0xFC, 255 });
    char pos[64]; snprintf(pos, sizeof pos, T("%d 行目"), cl + 1);
    float fs = 14 * ts, ty = yb + (infoH - fs) / 2 - 1;
    font_draw(pos, A.x + 12, ty, fs, K_SUB);
    float ix = A.x + 24 + fmaxf(70, font_measure(pos, fs).x), iw = A.x + A.width - 12 - ix;
    const Warn *w = warnAt(cl);
    const ApiDoc *d = apiAtCaret();
    if (GetTime() - statusT < 4) textFit(status, ix, ty, fs, K_CYAN_D, iw);
    else if (w) { char wt[400]; warnText(w, wt, sizeof wt); textFit(wt, ix, ty, fs, (Color){ 0xA0, 0x6A, 0x00, 255 }, iw); }
    else if (d) {
        const char *desc = TD("api", d->name);
        char buf[600]; snprintf(buf, sizeof buf, "%s   %s   (F1: %s)", d->sig, desc ? desc : "", T("くわしく"));
        // 説明は最初の1文だけ
        textFit(buf, ix, ty, fs, K_API, iw);
    }
    else if (warnCount > 0) { char wt[200]; snprintf(wt, sizeof wt, T("注意が %d か所あります (黄色の印の行)"), warnCount); textFit(wt, ix, ty, fs, (Color){ 0xA0, 0x6A, 0x00, 255 }, iw); }
    else if (!synBad) textFit(T("書き間違いは見つかりません。命令の上で F1 を押すと説明が出ます"), ix, ty, fs, K_SUB, iw);
    return result;
}
