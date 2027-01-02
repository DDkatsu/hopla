// Hopla - 軽くて分かりやすい2Dゲームエンジン
// コア: raylib + Lua 5.4
// ライセンス: MIT

#include <stdio.h>
#include <stdlib.h>
#include <stddef.h>
#include <string.h>
#include <strings.h>
#include <ctype.h>
#include <math.h>
#include <stdbool.h>

#include "raylib.h"
#include "textfile.h"
#include "rlgl.h"
#include "raymath.h"
#include "lua.h"
#include "lauxlib.h"
#include "lualib.h"
#include "font.h"
#include "runtime.h"
#include "prelude.inc"
#include "i18n.h"
#include "settings.h"
#include "errhelp.h"
#include "apidoc.h"
#include "platform.h"
#include "effects.h"
#include "three.h"
#include "physics.h"
#include "net.h"
#if defined(__EMSCRIPTEN__)
#include <emscripten.h>
#endif
#if defined(__ANDROID__)
#include "android.h"
#endif

#define MAX_LOG 8
#define LOG_SHOW_SEC 6.0

// ------------------------------------------------------------
// 状態
// ------------------------------------------------------------
static lua_State *L = NULL;
static char gameDir[1024] = ".";
static char errMsg[4096] = "";
static int hasError = 0;
static int quitRequested = 0;
static Color bgColor = { 20, 20, 30, 255 };
static int gw = 800, gh = 600;          // ゲーム画面の大きさ
static RenderTexture2D gameRT; static int rtReady = 0;
static int embedded = 0;                // エディタの中で動かしているか
static int stopRequested = 0;

typedef struct { char *path; Texture2D tex; } TexEntry;
// 同じ効果音を続けて鳴らしても前の音が切れないよう、音の中身を分けあう「声」(LoadSoundAlias) を持つ
#define SND_VOICES 8
typedef struct { char *path; Sound snd; Sound voice[SND_VOICES]; int voices, next; } SndEntry;
static TexEntry *texs = NULL; static int texCount = 0, texCap = 0;
static SndEntry *snds = NULL; static int sndCount = 0, sndCap = 0;
static Music curMusic; static int musicLoaded = 0, musicPaused = 0; static char musicPath[1024] = "";

// Claude などからの自動テスト (--test)。下の「自動テスト」の節を参照
static int testMode = 0;
static double testClock = 0;
static char tkOut[1024];                       // テストの結果を書くフォルダ
static bool tk_key(int k, int which);          // which 0: 押している 1: 押した瞬間 2: 離した瞬間
static bool tk_mouse(int button, int which, float *mx, float *my);
static void tk_log(const char *s);
static bool tkSkipDraw = false;   // 自動テストの speed で、このフレームを描かない
static void tk_error(const char *msg);

// print() のログ
static char logLines[MAX_LOG][512]; static double logTime[MAX_LOG]; static int logCount = 0;

// 自動リロード用
static long lastScanStamp = 0; static double lastScan = 0;

// ------------------------------------------------------------
// ユーティリティ
// ------------------------------------------------------------
static const char *gamePath(const char *rel) {
    static char buf[2048];
    if (rel[0] == '/' || (rel[0] && rel[1] == ':')) { snprintf(buf, sizeof buf, "%s", rel); return buf; }
    snprintf(buf, sizeof buf, "%s/%s", gameDir, rel);
    return buf;
}

// 画面の下に出す知らせ。自動テスト (--test・MCP の run_game) では log.txt にも書く
static void addLog(const char *s) {
    tk_log(s);
    if (logCount == MAX_LOG) {
        memmove(logLines[0], logLines[1], sizeof(logLines[0]) * (MAX_LOG - 1));
        memmove(&logTime[0], &logTime[1], sizeof(double) * (MAX_LOG - 1));
        logCount--;
    }
    snprintf(logLines[logCount], sizeof logLines[0], "%s", s);
    logTime[logCount] = GetTime();
    logCount++;
}

// ------------------------------------------------------------
// 色
// ------------------------------------------------------------
typedef struct { const char *name; Color c; } NamedColor;
static const NamedColor namedColors[] = {
    {"white",{255,255,255,255}}, {"black",{0,0,0,255}}, {"red",{230,41,55,255}},
    {"green",{0,200,80,255}}, {"blue",{0,121,241,255}}, {"yellow",{253,224,40,255}},
    {"orange",{255,161,0,255}}, {"purple",{160,80,220,255}}, {"pink",{255,109,194,255}},
    {"gray",{130,130,130,255}}, {"grey",{130,130,130,255}}, {"darkgray",{60,60,60,255}},
    {"lightgray",{200,200,200,255}}, {"skyblue",{102,191,255,255}}, {"brown",{127,106,79,255}},
    {"transparent",{0,0,0,0}},
    {"白",{255,255,255,255}}, {"黒",{0,0,0,255}}, {"赤",{230,41,55,255}}, {"緑",{0,200,80,255}},
    {"青",{0,121,241,255}}, {"黄",{253,224,40,255}}, {"橙",{255,161,0,255}}, {"紫",{160,80,220,255}},
    {"桃",{255,109,194,255}}, {"灰",{130,130,130,255}}, {"水色",{102,191,255,255}}, {"茶",{127,106,79,255}},
};

static int hexv(char c) {
    if (c >= '0' && c <= '9') return c - '0';
    c = (char)tolower((unsigned char)c);
    if (c >= 'a' && c <= 'f') return c - 'a' + 10;
    return -1;
}

static Color getColorRaw(lua_State *l, int idx, Color def);
static Color getColor(lua_State *l, int idx, Color def) {
    Color c = getColorRaw(l, idx, def);
    if (fx_alpha < 1) c.a = (unsigned char)(c.a * fx_alpha);
    return c;
}
static Color getColorRaw(lua_State *l, int idx, Color def) {
    if (lua_isnoneornil(l, idx)) return def;
    if (lua_type(l, idx) == LUA_TSTRING) {
        const char *s = lua_tostring(l, idx);
        if (s[0] == '#') {
            size_t n = strlen(s + 1);
            if (n == 3 || n == 4) {   // "#f80" のような短い書き方 (= "#ff8800")
                unsigned char v[4] = {0,0,0,255};
                for (size_t i = 0; i < n; i++) {
                    int h = hexv(s[1 + i]);
                    if (h < 0) luaL_error(l, T("色 \"%s\" の書き方が違います (例: \"#ff8800\")"), s);
                    v[i] = (unsigned char)(h * 17);
                }
                return (Color){ v[0], v[1], v[2], v[3] };
            }
            if (n == 6 || n == 8) {
                unsigned char v[4] = {0,0,0,255};
                for (size_t i = 0; i < n / 2; i++) {
                    int h = hexv(s[1 + i*2]), lo = hexv(s[2 + i*2]);
                    if (h < 0 || lo < 0) luaL_error(l, T("色 \"%s\" の書き方が違います (例: \"#ff8800\")"), s);
                    v[i] = (unsigned char)(h * 16 + lo);
                }
                return (Color){ v[0], v[1], v[2], v[3] };
            }
            luaL_error(l, T("色 \"%s\" の書き方が違います (例: \"#ff8800\")"), s);
        }
        size_t NC = sizeof namedColors / sizeof namedColors[0];
        for (size_t i = 0; i < NC; i++) {
            if (strcmp(namedColors[i].name, s) == 0) return namedColors[i].c;
        }
        // "Red" "WHITE" のような大文字も同じ色にする
        char low[32]; size_t ln = 0;
        for (; s[ln] && ln < sizeof low - 1; ln++) low[ln] = (char)tolower((unsigned char)s[ln]);
        low[ln] = 0;
        if (!s[ln]) for (size_t i = 0; i < NC; i++) if (strcmp(namedColors[i].name, low) == 0) return namedColors[i].c;
        // 打ちまちがい ("redd" "yelow" など) には近い名前を出す
        const char *best = NULL; int bd = 99;
        if (!s[ln] && ln > 0) for (size_t i = 0; i < NC; i++) {
            const char *a2 = namedColors[i].name; int la = (int)strlen(a2), lb = (int)ln;
            if (la > 30 || (unsigned char)a2[0] >= 0x80) continue;
            int prev[32], cur[32];
            for (int j = 0; j <= lb; j++) prev[j] = j;
            for (int i2 = 1; i2 <= la; i2++) {
                cur[0] = i2;
                for (int j = 1; j <= lb; j++) {
                    int c2 = prev[j - 1] + (a2[i2 - 1] != low[j - 1]);
                    if (prev[j] + 1 < c2) c2 = prev[j] + 1;
                    if (cur[j - 1] + 1 < c2) c2 = cur[j - 1] + 1;
                    cur[j] = c2;
                }
                memcpy(prev, cur, sizeof(int) * (lb + 1));
            }
            if (prev[lb] < bd) { bd = prev[lb]; best = a2; }
        }
        int lim = (int)ln / 3; if (lim < 1) lim = 1;
        if (best && bd <= lim)
            luaL_error(l, T("\"%s\" という色は知りません。もしかして \"%s\"?"), s, best);
        luaL_error(l, T("\"%s\" という色は知りません (例: \"red\", \"#ff8800\", {255,128,0})"), s);
    }
    if (lua_istable(l, idx)) {
        int v[4] = {255,255,255,255};
        for (int i = 0; i < 4; i++) {
            lua_rawgeti(l, idx, i + 1);
            if (lua_isnumber(l, -1)) v[i] = (int)lua_tonumber(l, -1);
            lua_pop(l, 1);
            if (v[i] < 0) v[i] = 0; if (v[i] > 255) v[i] = 255;
        }
        return (Color){ (unsigned char)v[0], (unsigned char)v[1], (unsigned char)v[2], (unsigned char)v[3] };
    }
    luaL_error(l, T("色は \"red\" や \"#ff8800\" や {255,128,0} の形で指定してください"));
    return def;
}

static void drawTextU(const char *s, float x, float y, float size, Color c) { font_draw(s, x, y, size, c); }
static Vector2 measureTextU(const char *s, float size) { return font_measure(s, size); }

// ------------------------------------------------------------
// アセットのキャッシュ
// ------------------------------------------------------------
// ファイル名の大文字・小文字を確かめる。Windows は違っていても開けるが、
// スマホ・ブラウザ用 (Web・Android) では見つからなくなるので、本当の名前を real に入れて知らせる。
// 戻り値: 1 = 名前どおりにある / 2 = 大文字・小文字だけ違う名前がある / 0 = 無い
static bool sameCaseless(const char *a, const char *b) {
    for (; *a && *b; a++, b++) {
        unsigned char x = (unsigned char)*a, y = (unsigned char)*b;
        if (x >= 'A' && x <= 'Z') x += 32;
        if (y >= 'A' && y <= 'Z') y += 32;
        if (x != y) return false;
    }
    return *a == *b;
}
static int caseName(const char *rel, char *real, size_t cap) {
    char dir[2048]; snprintf(dir, sizeof dir, "%s", gameDir);
    size_t rl = 0; real[0] = 0;
    int exact = 1;
    const char *p = rel;
    while (*p) {
        const char *e = p; while (*e && *e != '/' && *e != '\\') e++;
        size_t n = (size_t)(e - p);
        if (n == 0 || (n == 1 && p[0] == '.')) { p = *e ? e + 1 : e; continue; }
        char part[512]; if (n >= sizeof part) return 0;
        memcpy(part, p, n); part[n] = 0;
        if (!DirectoryExists(dir)) return 0;
        FilePathList fl = LoadDirectoryFiles(dir);
        const char *hit = NULL, *ihit = NULL;
        for (unsigned int i = 0; i < fl.count; i++) {
            const char *nm = GetFileName(fl.paths[i]);
            if (strcmp(nm, part) == 0) { hit = nm; break; }
            if (!ihit && sameCaseless(nm, part)) ihit = nm;
        }
        const char *use = hit ? hit : ihit;
        if (!use) { UnloadDirectoryFiles(fl); return 0; }
        if (!hit) exact = 0;
        rl += snprintf(real + rl, rl < cap ? cap - rl : 0, "%s%s", rl ? "/" : "", use);
        size_t dl = strlen(dir);
        snprintf(dir + dl, sizeof dir - dl, "/%s", use);
        UnloadDirectoryFiles(fl);
        p = *e ? e + 1 : e;
    }
    return exact ? 1 : 2;
}
// 見つからない時 / 大文字・小文字だけ違う時の知らせ。kind は「画像」「音」「音楽」
static void assetCheck(lua_State *l, const char *kind, const char *path) {
    char real[1024];
    int r = caseName(path, real, sizeof real);
    if (r == 2) {
        char m[1400];
        snprintf(m, sizeof m, T("%s \"%s\" は 大文字・小文字が本当の名前 \"%s\" と違います。Windows では動いても スマホ・ブラウザ用では見つからなくなるので、名前をそろえてください"), kind, path, real);
        if (!FileExists(gamePath(path))) luaL_error(l, "%s", m);
        static char warned[16][256]; static int nw = 0;   // 同じ物は 1 回だけ知らせる
        for (int i = 0; i < nw; i++) if (strcmp(warned[i], path) == 0) return;
        if (nw < 16) snprintf(warned[nw++], sizeof warned[0], "%s", path);
        printf("%s\n", m); fflush(stdout);
        addLog(m);
    }
}

// 画像・音が見つからない時、よくあるまちがい (images/ を書き忘れた・拡張子がちがう) なら正しい場所を探して返す
static const char *nearAsset(const char *path, const char *dir, const char *const *exts) {
    static char cand[600];
    const char *base = strrchr(path, '/'); base = base ? base + 1 : path;
    const char *dot = strrchr(base, '.');
    int stem = dot ? (int)(dot - base) : (int)strlen(base);
    const char *dirs[2] = { dir, "" };
    for (int d = 0; d < 2; d++) {
        // そのままの名前 → 拡張子をかえた名前
        snprintf(cand, sizeof cand, "%s%s%s", dirs[d], dirs[d][0] ? "/" : "", base);
        if (strcmp(cand, path) != 0 && FileExists(gamePath(cand))) return cand;
        for (int e = 0; exts[e]; e++) {
            snprintf(cand, sizeof cand, "%s%s%.*s%s", dirs[d], dirs[d][0] ? "/" : "", stem, base, exts[e]);
            if (strcmp(cand, path) != 0 && FileExists(gamePath(cand))) return cand;
        }
    }
    return NULL;
}
static const char *const IMG_EXTS[] = { ".png", ".jpg", ".jpeg", ".PNG", ".JPG", NULL };
static const char *const SND_EXTS[] = { ".wav", ".ogg", ".mp3", ".WAV", ".OGG", ".MP3", NULL };
static void missingAsset(lua_State *l, const char *kindFmt, const char *path, const char *dir, const char *const *exts) {
    const char *n = nearAsset(path, dir, exts);
    if (n) luaL_error(l, T("「%s」は見つかりません。もしかして \"%s\"? (ゲームのフォルダからの場所で書きます)"), path, n);
    luaL_error(l, kindFmt, path);
}

static Texture2D *getTexture(lua_State *l, const char *path) {
    for (int i = 0; i < texCount; i++) if (strcmp(texs[i].path, path) == 0) return &texs[i].tex;
    assetCheck(l, T("画像"), path);
    const char *full = gamePath(path);
    if (!FileExists(full)) missingAsset(l, T("画像 \"%s\" が見つかりません (ゲームのフォルダからの場所を書いてください。例: images/player.png)"), path, "images", IMG_EXTS);
    Texture2D t = LoadTexture(full);
    if (t.id == 0) luaL_error(l, T("画像 \"%s\" を読み込めません (png か jpg を使ってください)"), path);
    if (texCount == texCap) { texCap = texCap ? texCap * 2 : 32; texs = realloc(texs, sizeof(TexEntry) * texCap); }
    texs[texCount].path = strdup(path); texs[texCount].tex = t;
    return &texs[texCount++].tex;
}

static Sound *getSound(lua_State *l, const char *path) {
    for (int i = 0; i < sndCount; i++) if (strcmp(snds[i].path, path) == 0) return &snds[i].snd;
    assetCheck(l, T("音"), path);
    const char *full = gamePath(path);
    if (!FileExists(full)) missingAsset(l, T("音 \"%s\" が見つかりません"), path, "sounds", SND_EXTS);
    Sound s = LoadSound(full);
    if (s.frameCount == 0) luaL_error(l, T("音 \"%s\" を読み込めません (wav / ogg / mp3 を使ってください)"), path);
    if (sndCount == sndCap) { sndCap = sndCap ? sndCap * 2 : 32; snds = realloc(snds, sizeof(SndEntry) * sndCap); }
    snds[sndCount].path = strdup(path); snds[sndCount].snd = s;
    snds[sndCount].voices = 0; snds[sndCount].next = 0;
    return &snds[sndCount++].snd;
}

static void stopMusicInternal(void) {
    if (musicLoaded) { StopMusicStream(curMusic); UnloadMusicStream(curMusic); musicLoaded = 0; musicPath[0] = 0; }
    musicPaused = 0;
}

static void unloadAssets(void) {
    for (int i = 0; i < texCount; i++) { UnloadTexture(texs[i].tex); free(texs[i].path); }
    texCount = 0;
    for (int i = 0; i < sndCount; i++) {
        for (int v = 0; v < snds[i].voices; v++) UnloadSoundAlias(snds[i].voice[v]);   // 声を先に
        UnloadSound(snds[i].snd); free(snds[i].path);
    }
    sndCount = 0;
    stopMusicInternal();
}

// ------------------------------------------------------------
// キー名
// ------------------------------------------------------------
typedef struct { const char *name; int key; } KeyName;
static const KeyName keyNames[] = {
    {"left",KEY_LEFT},{"right",KEY_RIGHT},{"up",KEY_UP},{"down",KEY_DOWN},
    {"space",KEY_SPACE},{"enter",KEY_ENTER},{"return",KEY_ENTER},{"escape",KEY_ESCAPE},{"esc",KEY_ESCAPE},
    {"shift",KEY_LEFT_SHIFT},{"rshift",KEY_RIGHT_SHIFT},{"ctrl",KEY_LEFT_CONTROL},{"rctrl",KEY_RIGHT_CONTROL},
    {"alt",KEY_LEFT_ALT},{"tab",KEY_TAB},{"backspace",KEY_BACKSPACE},{"delete",KEY_DELETE},
    {"f1",KEY_F1},{"f2",KEY_F2},{"f3",KEY_F3},{"f4",KEY_F4},{"f6",KEY_F6},{"f7",KEY_F7},{"f8",KEY_F8},
    {"f9",KEY_F9},{"f10",KEY_F10},{"f11",KEY_F11},{"f12",KEY_F12},
    {"lshift",KEY_LEFT_SHIFT},{"lctrl",KEY_LEFT_CONTROL},{"lalt",KEY_LEFT_ALT},{"ralt",KEY_RIGHT_ALT},
    {"home",KEY_HOME},{"end",KEY_END},{"pageup",KEY_PAGE_UP},{"pagedown",KEY_PAGE_DOWN},{"insert",KEY_INSERT},
    // テンキー
    {"kp0",KEY_KP_0},{"kp1",KEY_KP_1},{"kp2",KEY_KP_2},{"kp3",KEY_KP_3},{"kp4",KEY_KP_4},
    {"kp5",KEY_KP_5},{"kp6",KEY_KP_6},{"kp7",KEY_KP_7},{"kp8",KEY_KP_8},{"kp9",KEY_KP_9},
    {"kpenter",KEY_KP_ENTER},{"kp+",KEY_KP_ADD},{"kp-",KEY_KP_SUBTRACT},{"kp*",KEY_KP_MULTIPLY},{"kp/",KEY_KP_DIVIDE},{"kp.",KEY_KP_DECIMAL},
    // 記号 (英語配列のキーの場所。日本語配列でも同じ場所のキー)
    {"-",KEY_MINUS},{"minus",KEY_MINUS},{"=",KEY_EQUAL},{",",KEY_COMMA},{"comma",KEY_COMMA},{".",KEY_PERIOD},{"period",KEY_PERIOD},
    {"/",KEY_SLASH},{"slash",KEY_SLASH},{";",KEY_SEMICOLON},{"'",KEY_APOSTROPHE},{"[",KEY_LEFT_BRACKET},{"]",KEY_RIGHT_BRACKET},
    {"\\",KEY_BACKSLASH},{"`",KEY_GRAVE},
};

// キーの名前の一覧 (スクリプトエディタの候補・まちがいの印に使う)。i が範囲外なら NULL
const char *hopla_key_name(int i) {
    return (i >= 0 && i < (int)(sizeof keyNames / sizeof keyNames[0])) ? keyNames[i].name : NULL;
}
// key("…") に使える名前か (大文字・小文字は区別しない、1文字の英数字も可)
int hopla_key_valid(const char *n) {
    char low[32]; size_t i = 0;
    for (; n[i] && i < sizeof low - 1; i++) low[i] = (char)tolower((unsigned char)n[i]);
    if (n[i]) return 0;
    low[i] = 0;
    if (i == 1 && ((low[0] >= 'a' && low[0] <= 'z') || (low[0] >= '0' && low[0] <= '9'))) return 1;
    for (size_t k = 0; k < sizeof keyNames / sizeof keyNames[0]; k++) if (strcmp(keyNames[k].name, low) == 0) return 1;
    return 0;
}

static int keyFromName(lua_State *l, const char *n) {
    char low[32]; size_t i = 0;
    for (; n[i] && i < sizeof low - 1; i++) low[i] = (char)tolower((unsigned char)n[i]);
    low[i] = 0;
    if (strlen(low) == 1) {
        char c = low[0];
        if (c >= 'a' && c <= 'z') return KEY_A + (c - 'a');
        if (c >= '0' && c <= '9') return KEY_ZERO + (c - '0');
    }
    for (size_t k = 0; k < sizeof keyNames / sizeof keyNames[0]; k++)
        if (strcmp(keyNames[k].name, low) == 0) return keyNames[k].key;
    luaL_error(l, T("\"%s\" というキーは知りません (例: \"left\", \"space\", \"a\", \"enter\")"), n);
    return 0;
}

static int mouseFromName(lua_State *l, int idx) {
    const char *n = luaL_optstring(l, idx, "left");
    if (strcasecmp(n, "left") == 0) return MOUSE_BUTTON_LEFT;     // "Left" のような大文字も同じ
    if (strcasecmp(n, "right") == 0) return MOUSE_BUTTON_RIGHT;
    if (strcasecmp(n, "middle") == 0) return MOUSE_BUTTON_MIDDLE;
    luaL_error(l, T("マウスのボタンは \"left\" / \"right\" / \"middle\" のどれかです"));
    return 0;
}

// ------------------------------------------------------------
// Lua API
// ------------------------------------------------------------
static float num(lua_State *l, int i) { return (float)luaL_checknumber(l, i); }
// 数の引数を 1 番目から順に確かめる。C では { num(l,1), num(l,2) } や関数の引数の中で、どれが先に
// 読まれるか決まっていないため、値をいくつも省いた時に「4 番目が nil」のように後ろの番号で知らせていた
static void needNums(lua_State *l, int from, int to) { for (int i = from; i <= to; i++) luaL_checknumber(l, i); }

static int l_parse_color(lua_State *l) { bgColor = getColor(l, 1, bgColor); return 0; }
// __check_color(色) : 色として読めなければエラー (prelude が、あとで描く色をその場で確かめる用)
static int l_check_color(lua_State *l) { getColorRaw(l, 1, WHITE); return 0; }
static int l_clear(lua_State *l) { ClearBackground(getColor(l, 1, bgColor)); return 0; }

static int l_rect(lua_State *l) {
    float x = num(l,1), y = num(l,2), w = num(l,3), h = num(l,4), r = (float)luaL_optnumber(l, 6, 0);
    Color c = getColor(l, 5, WHITE);
    if (r == 0) DrawRectangleRec((Rectangle){ x, y, w, h }, c);
    else DrawRectanglePro((Rectangle){ x + w / 2, y + h / 2, w, h }, (Vector2){ w / 2, h / 2 }, r, c);
    return 0;
}
static int l_ellipse(lua_State *l) {
    needNums(l, 1, 4);
    DrawEllipse((int)num(l,1), (int)num(l,2), num(l,3), num(l,4), getColor(l, 5, WHITE));
    return 0;
}
// __image_box(path, x, y, w, h, rot, color, flip): 指定の大きさに合わせて描く
static Texture2D *getTexture(lua_State *l, const char *path);
static int l_image_box(lua_State *l) {
    Texture2D *t = getTexture(l, luaL_checkstring(l, 1));
    float x = num(l,2), y = num(l,3), w = num(l,4), h = num(l,5), rot = (float)luaL_optnumber(l, 6, 0);
    Color c = getColor(l, 7, WHITE);
    int flip = lua_toboolean(l, 8);
    Rectangle src = { 0, 0, (float)t->width, (float)t->height };
    // コマ送り: frame (1から), frame_w, frame_h を渡すと、画像を左上から横に区切った1コマだけを描く
    int frame = (int)luaL_optinteger(l, 9, 0);
    float fw = (float)luaL_optnumber(l, 10, 0), fh = (float)luaL_optnumber(l, 11, 0);
    if (frame > 0 && fw > 0 && fh > 0) {
        int cols = (int)(t->width / fw); if (cols < 1) cols = 1;
        int rows = (int)(t->height / fh); if (rows < 1) rows = 1;
        int i = (frame - 1) % (cols * rows);
        src = (Rectangle){ (i % cols) * fw, (i / cols) * fh, fw, fh };
    }
    if (flip) src.width = -src.width;
    DrawTexturePro(*t, src, (Rectangle){ x + w / 2, y + h / 2, w, h }, (Vector2){ w / 2, h / 2 }, rot, c);
    return 0;
}

// カメラ: __camera_push(中心x, 中心y, 倍率, 回転) 〜 __camera_pop()
static int l_camera_push(lua_State *l) {
    needNums(l, 1, 2);
    Camera2D cam = { 0 };
    cam.offset = (Vector2){ gw / 2.0f, gh / 2.0f };
    cam.target = (Vector2){ num(l,1), num(l,2) };
    cam.zoom = (float)luaL_optnumber(l, 3, 1); if (cam.zoom <= 0.01f) cam.zoom = 0.01f;
    cam.rotation = (float)luaL_optnumber(l, 4, 0);
    rlPushMatrix();
    rlMultMatrixf(MatrixToFloat(GetCameraMatrix2D(cam)));
    return 0;
}
static int l_camera_pop(lua_State *l) { (void)l; rlPopMatrix(); return 0; }

// __read_text(相対パス) : ゲームフォルダのテキストファイルを読む (無ければ nil)
static const char *gamePath(const char *rel);
static int l_read_text(lua_State *l) {
    const char *full = gamePath(luaL_checkstring(l, 1));
    if (!FileExists(full)) { lua_pushnil(l); return 1; }
    char *t = hopla_load_text(full);
    if (!t) { lua_pushnil(l); return 1; }
    lua_pushstring(l, t); UnloadFileText(t);
    return 1;
}

// セーブ: ドキュメント/Hopla/saves/<ゲーム名>.lua に書く
static const char *savePath(const char *name) {
    static char buf[2048];
    char safe[200]; int j = 0;
    for (const char *p = name; *p && j < (int)sizeof safe - 1; p++) {
        unsigned char c = (unsigned char)*p;
        safe[j++] = (c < 32 || strchr("\\/:*?\"<>|", c)) ? '_' : (char)c;
    }
    safe[j] = 0;
    if (!safe[0]) snprintf(safe, sizeof safe, "game");
    if (testMode) {   // 自動テストでは本物のセーブを読まない・こわさない (毎回まっさらから)
        snprintf(buf, sizeof buf, "%s/saves", tkOut); MakeDirectory(buf);
        snprintf(buf, sizeof buf, "%s/saves/%s.lua", tkOut, safe);
        return buf;
    }
    snprintf(buf, sizeof buf, "%s/Hopla", plat_documents_dir()); MakeDirectory(buf);
    snprintf(buf, sizeof buf, "%s/Hopla/saves", plat_documents_dir()); MakeDirectory(buf);
    snprintf(buf, sizeof buf, "%s/Hopla/saves/%s.lua", plat_documents_dir(), safe);
    return buf;
}
static int l_save_read(lua_State *l) {
    const char *p = savePath(luaL_checkstring(l, 1));
    if (!FileExists(p)) { lua_pushnil(l); return 1; }
    char *t = hopla_load_text(p);
    if (!t) { lua_pushnil(l); return 1; }
    lua_pushstring(l, t); UnloadFileText(t);
    return 1;
}
static int l_save_write(lua_State *l) {
    const char *p = savePath(luaL_checkstring(l, 1));
    const char *text = luaL_checkstring(l, 2);
    // いったん別名で書いてから置きかえる (途中で落ちてもセーブが壊れないように)。
    // ブラウザでは中で IndexedDB にも書き戻す (ページを閉じた時に消えないように)
    lua_pushboolean(l, plat_write_text(p, text));
    return 1;
}
static int l_save_path(lua_State *l) { lua_pushstring(l, savePath(luaL_checkstring(l, 1))); return 1; }
static const char *gamePath(const char *rel);
// __scene_names() -> { "main", "stage1", ... } (scenes/ の .lua。change_scene のまちがいを知らせる時に使う)
static int l_scene_names(lua_State *l) {
    lua_newtable(l);
    const char *dir = gamePath("scenes");
    if (!DirectoryExists(dir)) return 1;
    FilePathList fl = LoadDirectoryFiles(dir);
    int n = 0;
    for (unsigned int i = 0; i < fl.count; i++) {
        if (!IsFileExtension(fl.paths[i], ".lua")) continue;
        lua_pushstring(l, GetFileNameWithoutExt(fl.paths[i]));
        lua_rawseti(l, -2, ++n);
    }
    UnloadDirectoryFiles(fl);
    return 1;
}
static int l_file_exists(lua_State *l) { lua_pushboolean(l, FileExists(gamePath(luaL_checkstring(l, 1)))); return 1; }
// Shift-JIS など UTF-8 でない文字コードで保存したファイルを知らせる (日本語が「?」に化けるので)。1 ファイル 1 回
static void encodingCheck(const char *rel, const char *src) {
    if (!src || hopla_is_utf8(src)) return;
    static char warned[16][256]; static int nw = 0;
    for (int i = 0; i < nw; i++) if (strcmp(warned[i], rel) == 0) return;
    if (nw < 16) snprintf(warned[nw++], sizeof warned[0], "%s", rel);
    char m[1400];
    snprintf(m, sizeof m, T("注意: %s は UTF-8 でない文字コード (Shift-JIS など) で保存されているようです。日本語の文字が「?」に化けます。メモ帳なら「名前を付けて保存」で文字コードを「UTF-8」にして保存し直してください"), rel);
    printf("%s\n", m); fflush(stdout);
    addLog(m);
}
// ほかの言語の言葉 (True・False・null・None・undefined) や ture・flase・nill のような打ちまちがいを書くと、何も入っていない nil になるだけで
// エラーにならない (alive = True が「うそ」になる)。文字列とコメントを除いて探し、1 ファイル 1 語 1 回だけ知らせる。
// 自分で作った名前 (local None = 0、x.True、{ null = 1 } など) には何も言わない
static void otherLangWords(const char *rel, const char *src) {
    static const char *const W[][2] = { { "True", "true" }, { "False", "false" }, { "TRUE", "true" }, { "FALSE", "false" },
        { "null", "nil" }, { "NULL", "nil" }, { "None", "nil" }, { "undefined", "nil" }, { "nullptr", "nil" },
        { "Nil", "nil" }, { "NIL", "nil" }, { "nill", "nil" }, { "ture", "true" }, { "treu", "true" }, { "flase", "false" }, { "fasle", "false" } };
    enum { NW = (int)(sizeof W / sizeof W[0]) };
    if (!src) return;
    static char warned[64][300]; static int nwarn = 0;
    int firstLine[NW] = { 0 }; bool defined[NW] = { false };
    int line = 1; const char *p = src; char prevTok[16] = "";
    bool fnPending = false, inParams = false;   // function f(a, b) の a・b は自分で作った名前
    while (*p) {
        char c = *p;
        if (c == '\n') { line++; p++; continue; }
        if (c == '-' && p[1] == '-') {   // コメント (--[[ ]] も)
            p += 2;
            if (*p == '[') { const char *q = p + 1; int eq = 0; while (*q == '=') { eq++; q++; }
                if (*q == '[') { char end[16] = "]"; for (int i = 0; i < eq && i < 12; i++) strcat(end, "="); strcat(end, "]");
                    const char *e = strstr(q + 1, end); const char *stop = e ? e + strlen(end) : q + strlen(q);
                    for (const char *r = p; r < stop; r++) if (*r == '\n') line++;
                    p = stop; continue; } }
            while (*p && *p != '\n') p++;
            continue;
        }
        if (c == '"' || c == '\'') {
            p++; while (*p && *p != c && *p != '\n') { if (*p == '\\' && p[1]) { if (p[1] == '\n') line++; p++; } p++; }
            if (*p == c) p++;
            prevTok[0] = 0; continue;
        }
        if (c == '[' && (p[1] == '[' || p[1] == '=')) {   // [[ 長い文字列 ]]
            const char *q = p + 1; int eq = 0; while (*q == '=') { eq++; q++; }
            if (*q == '[') { char end[16] = "]"; for (int i = 0; i < eq && i < 12; i++) strcat(end, "="); strcat(end, "]");
                const char *e = strstr(q + 1, end); const char *stop = e ? e + strlen(end) : q + strlen(q);
                for (const char *r = p; r < stop; r++) if (*r == '\n') line++;
                p = stop; prevTok[0] = 0; continue; }
        }
        if (isalpha((unsigned char)c) || c == '_') {
            const char *b = p; while (isalnum((unsigned char)*p) || *p == '_') p++;
            int len = (int)(p - b);
            const char *a = p; while (*a == ' ' || *a == '\t') a++;
            bool assign = *a == '=' && a[1] != '=';
            bool field = prevTok[0] == '.' || prevTok[0] == ':' || (b > src && (b[-1] == '.' || b[-1] == ':'));
            for (int i = 0; i < NW; i++) if ((int)strlen(W[i][0]) == len && memcmp(b, W[i][0], len) == 0) {
                if (field) break;
                if (assign && (prevTok[0] == '{' || prevTok[0] == ',') && !prevTok[1]) break;   // { null = 1 } の鍵
                if (assign || strcmp(prevTok, "local") == 0 || strcmp(prevTok, "function") == 0 || strcmp(prevTok, "for") == 0 || inParams) defined[i] = true;
                else if (!firstLine[i]) firstLine[i] = line;
                break;
            }
            if (len == 8 && memcmp(b, "function", 8) == 0) fnPending = true;
            snprintf(prevTok, sizeof prevTok, "%.*s", len < 15 ? len : 15, b);
            continue;
        }
        if (c == '(' && fnPending) { inParams = true; fnPending = false; }
        else if (c == ')') inParams = false;
        else if (c != '.' && c != ':' && c != ' ' && c != '\t' && c != '\r' && c != '(') fnPending = false;
        if (c != ' ' && c != '\t' && c != '\r') { prevTok[0] = c; prevTok[1] = 0; }
        p++;
    }
    for (int i = 0; i < NW; i++) {
        if (!firstLine[i] || defined[i]) continue;
        char key[300]; snprintf(key, sizeof key, "%s|%s", rel, W[i][0]);
        bool seen = false; for (int k = 0; k < nwarn; k++) if (strcmp(warned[k], key) == 0) seen = true;
        if (seen) continue;
        if (nwarn < 64) snprintf(warned[nwarn++], sizeof warned[0], "%s", key);
        char m[700];
        snprintf(m, sizeof m, T("注意: %s の %d 行目の「%s」は Lua にはありません (何も入っていない nil になります)。「%s」のことですか?"), rel, firstLine[i], W[i][0], W[i][1]);
        printf("%s\n", m); fflush(stdout);
        addLog(m);
    }
}
// __load_chunk(relpath [, env]) : ゲームフォルダのファイルを "@relpath" という名前で読み込む
static int l_load_chunk(lua_State *l) {
    const char *rel = luaL_checkstring(l, 1);
    const char *full = gamePath(rel);
    if (!FileExists(full)) return luaL_error(l, T("ファイル \"%s\" が見つかりません"), rel);
    char *src = hopla_load_text(full);
    char name[1100]; snprintf(name, sizeof name, "@%s", rel);
    encodingCheck(rel, src);
    otherLangWords(rel, src);
    int st = luaL_loadbufferx(l, src ? src : "", src ? strlen(src) : 0, name, "t");
    if (src) UnloadFileText(src);
    if (st != LUA_OK) return lua_error(l);
    if (!lua_isnoneornil(l, 2)) {
        lua_pushvalue(l, 2);
        if (!lua_setupvalue(l, -2, 1)) lua_pop(l, 1);
    }
    return 1;
}
static int l_rect_line(lua_State *l) {
    needNums(l, 1, 4);
    DrawRectangleLinesEx((Rectangle){ num(l,1), num(l,2), num(l,3), num(l,4) }, (float)luaL_optnumber(l, 6, 1), getColor(l, 5, WHITE));
    return 0;
}
static int l_circle(lua_State *l) { needNums(l, 1, 3); DrawCircleV((Vector2){ num(l,1), num(l,2) }, num(l,3), getColor(l, 4, WHITE)); return 0; }
static int l_circle_line(lua_State *l) {
    needNums(l, 1, 3);
    float r = num(l,3), t = (float)luaL_optnumber(l, 5, 1);
    DrawRing((Vector2){ num(l,1), num(l,2) }, r - t, r, 0, 360, 48, getColor(l, 4, WHITE));
    return 0;
}
static int l_line(lua_State *l) {
    needNums(l, 1, 4);
    DrawLineEx((Vector2){ num(l,1), num(l,2) }, (Vector2){ num(l,3), num(l,4) }, (float)luaL_optnumber(l, 6, 1), getColor(l, 5, WHITE));
    return 0;
}

// ---- フォント (font_pixel・font_base・text の 7 番目) ----
// config.font_pixel = 32 (ゲームのフォント font.ttf) か { ["font.ttf"] = 32, ["fonts/Tile.ttf"] = 16 } (ファイルごと)
// config.font_base も同じ書き方で、なめらかな字の絵を作る大きさ (大きい見出しをくっきり。いつもは 48)
#define MAX_FPX 16
typedef struct { int def, count; char path[MAX_FPX][256]; int val[MAX_FPX]; } FontMap;
static FontMap fpx, fbase;
static int gameFontIdx = -1;   // font_pixel・font_base の時の font.ttf の組 (-1 = いつもの組)
static int mapFor(const FontMap *m, const char *rel) {   // 数で書いた時は font.ttf / font.otf だけ。ほかのファイルは表で名前を書く
    for (int i = 0; i < m->count; i++) if (strcmp(m->path[i], rel) == 0) return m->val[i];
    return (strcmp(rel, "font.ttf") == 0 || strcmp(rel, "font.otf") == 0) ? m->def : 0;
}
static int pixelFor(const char *rel) { return mapFor(&fpx, rel); }
static int baseFor(const char *rel) { return mapFor(&fbase, rel); }
// text の fontArg 番目 (ファイルの名前) を読んで組の番号を返す。省いた時はゲームのいつもの組
static int textFont(lua_State *l, int arg) {
    if (lua_isnoneornil(l, arg)) return gameFontIdx;
    const char *rel = luaL_checkstring(l, arg);
    int idx = font_load_file(gamePath(rel), pixelFor(rel), baseFor(rel));
    if (idx == FONT_ERR_MISSING) luaL_error(l, T("フォントのファイルが見つかりません: %s (ゲームのフォルダからの場所で書きます。例: \"fonts/title.ttf\")"), rel);
    if (idx == FONT_ERR_LIMIT) luaL_error(l, T("フォントは %d 組までです: %s (ファイルと font_pixel・font_base の大きさの組ごとに 1 組。同じ組は何度でも使えます)"), MAX_XFONTS, rel);
    if (idx < 0) luaL_error(l, T("フォントを読めませんでした: %s (.ttf か .otf のファイルか確かめてください)"), rel);
    return idx;
}
static void readFontMap(lua_State *Ls, const char *key, FontMap *m) {   // config が一番上にある時に呼ぶ
    m->def = 0; m->count = 0;
    lua_getfield(Ls, -1, key);
    if (lua_isnumber(Ls, -1)) m->def = (int)lua_tonumber(Ls, -1);
    else if (lua_istable(Ls, -1)) {
        lua_pushnil(Ls);
        while (lua_next(Ls, -2)) {
            if (lua_type(Ls, -2) == LUA_TSTRING && lua_isnumber(Ls, -1) && m->count < MAX_FPX) {
                snprintf(m->path[m->count], sizeof m->path[0], "%s", lua_tostring(Ls, -2));
                m->val[m->count++] = (int)lua_tonumber(Ls, -1);
            }
            lua_pop(Ls, 1);
        }
    }
    lua_pop(Ls, 1);
    if (m->def < 0 || m->def > 256) m->def = 0;
    for (int i = 0; i < m->count; i++) if (m->val[i] < 0 || m->val[i] > 256) m->val[i] = 0;
}
static void readFontPixel(lua_State *Ls) { readFontMap(Ls, "font_pixel", &fpx); readFontMap(Ls, "font_base", &fbase); }

static int l_text(lua_State *l) {
    bool outline = lua_gettop(l) >= 6 && !lua_isnil(l, 6);
    // luaL_tolstring は文字を一番上に積むので、1番目と入れかえる (積んだままだと、
    // 大きさや色を省いた時に、その文字が大きさ・色として読まれてエラーになっていた)
    luaL_tolstring(l, 1, NULL); lua_replace(l, 1);
    const char *s = lua_tostring(l, 1);
    float x = num(l,2), y = num(l,3), size = (float)luaL_optnumber(l, 4, 20);
    Color c = getColor(l, 5, WHITE), oc = outline ? getColor(l, 6, BLACK) : BLACK;
    font_use(textFont(l, 7));   // 7 番目: フォントのファイル (見出しだけ別のフォントなど)。エラーはここまでに出る
    if (outline) {   // 6番目に色を渡すと縁取りする
        float o = fmaxf(1, size / 14);
        for (int i = 0; i < 8; i++) {
            float a = i * PI / 4;
            drawTextU(s, x + cosf(a) * o, y + sinf(a) * o, size, oc);
        }
    }
    drawTextU(s, x, y, size, c);
    font_use(-1);
    return 0;
}
static int l_text_width(lua_State *l) {
    luaL_tolstring(l, 1, NULL); lua_replace(l, 1);   // l_text と同じ (大きさを省くと文字が大きさとして読まれていた)
    const char *s = lua_tostring(l, 1);
    float size = (float)luaL_optnumber(l, 2, 20);
    font_use(textFont(l, 3));
    lua_pushnumber(l, measureTextU(s, size).x);
    font_use(-1);
    return 1;
}

// image(path, x, y [, scale [, rotation [, color]]])  x,y は左上 / 回転は中心まわり(度)
static int l_image(lua_State *l) {
    Texture2D *t = getTexture(l, luaL_checkstring(l, 1));
    float x = num(l,2), y = num(l,3);
    float sc = (float)luaL_optnumber(l, 4, 1), rot = (float)luaL_optnumber(l, 5, 0);
    Color c = getColor(l, 6, WHITE);
    float w = t->width * fabsf(sc), h = t->height * fabsf(sc);
    Rectangle src = { 0, 0, (float)t->width * (sc < 0 ? -1 : 1), (float)t->height };
    Rectangle dst = { x + w / 2, y + h / 2, w, h };
    DrawTexturePro(*t, src, dst, (Vector2){ w / 2, h / 2 }, rot, c);
    return 0;
}
// image_frame(path, frame, frame_w, frame_h, x, y [, scale [, rotation [, color]]])
// 1枚の絵を frame_w × frame_h で区切り、左上から横に数えて frame 番目 (1から) のコマだけを描く
static int l_image_frame(lua_State *l) {
    Texture2D *t = getTexture(l, luaL_checkstring(l, 1));
    int frame = (int)luaL_checkinteger(l, 2);
    float fw = num(l,3), fh = num(l,4), x = num(l,5), y = num(l,6);
    if (fw <= 0 || fh <= 0) return luaL_error(l, T("image_frame の コマの幅・高さ (3番目と4番目) は 0 より大きい数にします"));
    float sc = (float)luaL_optnumber(l, 7, 1), rot = (float)luaL_optnumber(l, 8, 0);
    Color c = getColor(l, 9, WHITE);
    int cols = (int)(t->width / fw); if (cols < 1) cols = 1;
    int rows = (int)(t->height / fh); if (rows < 1) rows = 1;
    int n = cols * rows, i = ((frame - 1) % n + n) % n;
    float w = fw * fabsf(sc), h = fh * fabsf(sc);
    Rectangle src = { (i % cols) * fw, (i / cols) * fh, fw * (sc < 0 ? -1 : 1), fh };
    DrawTexturePro(*t, src, (Rectangle){ x + w / 2, y + h / 2, w, h }, (Vector2){ w / 2, h / 2 }, rot, c);
    return 0;
}
// ellipse(x, y, rx, ry, color)  x, y は中心 / ellipse_line は枠だけ
static int l_ellipse_line(lua_State *l) {
    needNums(l, 1, 4);
    DrawEllipseLines((int)num(l,1), (int)num(l,2), num(l,3), num(l,4), getColor(l, 5, WHITE));
    return 0;
}
// image_part(path, sx, sy, sw, sh, x, y, w, h [, color])  絵の一部 (sx,sy,sw,sh) を 好きな四角 (x,y,w,h) に引きのばして描く
static int l_image_part(lua_State *l) {
    needNums(l, 2, 9);
    Texture2D *t = getTexture(l, luaL_checkstring(l, 1));
    Rectangle src = { num(l,2), num(l,3), num(l,4), num(l,5) };
    Rectangle dst = { num(l,6), num(l,7), num(l,8), num(l,9) };
    if (dst.width < 0) { dst.x += dst.width; dst.width = -dst.width; src.width = -src.width; }     // 幅がマイナスなら左右反転
    if (dst.height < 0) { dst.y += dst.height; dst.height = -dst.height; src.height = -src.height; }
    DrawTexturePro(*t, src, dst, (Vector2){ 0, 0 }, 0, getColor(l, 10, WHITE));
    return 0;
}
// triangle(x1, y1, x2, y2, x3, y3, color)  三角形 (点の順番はどちら回りでもよい)
static void triFill(Vector2 a, Vector2 b, Vector2 c, Color col) {
    float cr = (b.x - a.x) * (c.y - a.y) - (b.y - a.y) * (c.x - a.x);
    if (cr > 0) DrawTriangle(a, c, b, col); else DrawTriangle(a, b, c, col);   // raylib は左回りが表
}
static int l_triangle(lua_State *l) {
    needNums(l, 1, 6);
    triFill((Vector2){ num(l,1), num(l,2) }, (Vector2){ num(l,3), num(l,4) }, (Vector2){ num(l,5), num(l,6) }, getColor(l, 7, WHITE));
    return 0;
}
static int l_triangle_line(lua_State *l) {
    needNums(l, 1, 6);
    float th = (float)luaL_optnumber(l, 8, 1);
    Color c = getColor(l, 7, WHITE);
    Vector2 p[3] = { { num(l,1), num(l,2) }, { num(l,3), num(l,4) }, { num(l,5), num(l,6) } };
    for (int i = 0; i < 3; i++) DrawLineEx(p[i], p[(i + 1) % 3], th, c);
    return 0;
}
// polygon({x1, y1, x2, y2, ...}, color)  多角形 (へこんだ形でもよい。耳を切り取る方法で三角形に分ける)
#define POLY_MAX 512
static int polyPoints(lua_State *l, Vector2 *p) {
    if (!lua_istable(l, 1)) luaL_error(l, T("polygon には {x1, y1, x2, y2, ...} のように 3つ以上の点の表を渡します"));
    int n = (int)lua_rawlen(l, 1) / 2;
    if (n < 3) luaL_error(l, T("polygon には {x1, y1, x2, y2, ...} のように 3つ以上の点の表を渡します"));
    if (n > POLY_MAX) n = POLY_MAX;
    for (int i = 0; i < n; i++) {
        lua_rawgeti(l, 1, i * 2 + 1); lua_rawgeti(l, 1, i * 2 + 2);
        p[i] = (Vector2){ (float)lua_tonumber(l, -2), (float)lua_tonumber(l, -1) };
        lua_pop(l, 2);
    }
    return n;
}
static float cross2(Vector2 o, Vector2 a, Vector2 b) { return (a.x - o.x) * (b.y - o.y) - (a.y - o.y) * (b.x - o.x); }
static int l_polygon(lua_State *l) {
    static Vector2 p[POLY_MAX]; static int idx[POLY_MAX];
    int n = polyPoints(l, p);
    Color c = getColor(l, 2, WHITE);
    float area = 0;
    for (int i = 0; i < n; i++) { Vector2 a = p[i], b = p[(i + 1) % n]; area += a.x * b.y - b.x * a.y; }
    for (int i = 0; i < n; i++) idx[i] = area > 0 ? i : n - 1 - i;   // 向きをそろえる
    int m = n, guard = 0;
    while (m > 3 && guard++ < POLY_MAX * POLY_MAX) {
        bool cut = false;
        for (int i = 0; i < m; i++) {
            Vector2 a = p[idx[(i + m - 1) % m]], b = p[idx[i]], d = p[idx[(i + 1) % m]];
            if (cross2(a, b, d) <= 0) continue;   // へこんだ角は耳にならない
            bool inside = false;
            for (int j = 0; j < m && !inside; j++) {
                int k = idx[j];
                if (k == idx[(i + m - 1) % m] || k == idx[i] || k == idx[(i + 1) % m]) continue;
                Vector2 q = p[k];
                if (cross2(a, b, q) >= 0 && cross2(b, d, q) >= 0 && cross2(d, a, q) >= 0) inside = true;
            }
            if (inside) continue;
            triFill(a, b, d, c);
            memmove(idx + i, idx + i + 1, sizeof(int) * (m - i - 1)); m--;
            cut = true; break;
        }
        if (!cut) break;   // 自分と交わる形など: 残りは扇形で描く
    }
    for (int i = 1; i + 1 < m; i++) triFill(p[idx[0]], p[idx[i]], p[idx[i + 1]], c);
    return 0;
}
static int l_polygon_line(lua_State *l) {
    static Vector2 p[POLY_MAX];
    int n = polyPoints(l, p);
    Color c = getColor(l, 2, WHITE);
    float th = (float)luaL_optnumber(l, 3, 1);
    for (int i = 0; i < n; i++) DrawLineEx(p[i], p[(i + 1) % n], th, c);
    return 0;
}
static int l_image_size(lua_State *l) {
    Texture2D *t = getTexture(l, luaL_checkstring(l, 1));
    lua_pushinteger(l, t->width); lua_pushinteger(l, t->height);
    return 2;
}

// ---- 画面のボタン (タッチ端末用の仮想パッド) ----
// 方向キー → left/right/up/down、A → space、B → enter
enum { VK_LEFT, VK_RIGHT, VK_UP, VK_DOWN, VK_A, VK_B, VK_COUNT };
static const int vkKeys[VK_COUNT] = { KEY_LEFT, KEY_RIGHT, KEY_UP, KEY_DOWN, KEY_SPACE, KEY_ENTER };
static bool vkNow[VK_COUNT], vkPrev[VK_COUNT];
static int padMode = 0;          // 0: 自動 (触ったら出す) 1: いつも出す 2: 出さない
static bool padVisible = false;

static int vkIndex(int key) { for (int i = 0; i < VK_COUNT; i++) if (vkKeys[i] == key) return i; return -1; }
static bool keyDownV(int k) { int i = vkIndex(k); return IsKeyDown(k) || (i >= 0 && vkNow[i]) || tk_key(k, 0); }
static bool keyPressedV(int k) { int i = vkIndex(k); return IsKeyPressed(k) || (i >= 0 && vkNow[i] && !vkPrev[i]) || tk_key(k, 1); }
static bool keyReleasedV(int k) { int i = vkIndex(k); return IsKeyReleased(k) || (i >= 0 && !vkNow[i] && vkPrev[i]) || tk_key(k, 2); }

static int l_key(lua_State *l) { lua_pushboolean(l, keyDownV(keyFromName(l, luaL_checkstring(l, 1)))); return 1; }
static int l_key_pressed(lua_State *l) { lua_pushboolean(l, keyPressedV(keyFromName(l, luaL_checkstring(l, 1)))); return 1; }
static int l_key_released(lua_State *l) { lua_pushboolean(l, keyReleasedV(keyFromName(l, luaL_checkstring(l, 1)))); return 1; }

// タッチ (ゲーム画面の座標で返す)。指の一覧は毎フレーム touchPoll で取り直す (窓の座標)
#define MAX_TP 10
static Rectangle touchDst; static float touchScale = 1;
static int tpN = 0, tpId[MAX_TP]; static Vector2 tpPos[MAX_TP];
static int tpPrevN = 0, tpPrevId[MAX_TP];   // 1 つ前のフレームの指 (touch_pressed で新しい指を見分ける)
static int l_touch_count(lua_State *l) { lua_pushinteger(l, tpN); return 1; }
// touch_id(i): i 番目の指の番号。同じ指は離すまで同じ番号 (順番 i は ほかの指を離すと変わる)
static int l_touch_id(lua_State *l) {
    int i = (int)luaL_optinteger(l, 1, 1) - 1;
    if (i >= 0 && i < tpN) lua_pushinteger(l, tpId[i]); else lua_pushnil(l);
    return 1;
}
// touch_pressed(i): i 番目の指が このフレームで触れ始めたなら true
static int l_touch_pressed(lua_State *l) {
    int i = (int)luaL_optinteger(l, 1, 1) - 1;
    bool fresh = i >= 0 && i < tpN;
    for (int k = 0; fresh && k < tpPrevN; k++) if (tpPrevId[k] == tpId[i]) fresh = false;
    lua_pushboolean(l, fresh);
    return 1;
}
// touch_released(id): 番号 id の指 (touch_id で覚えた番号) が このフレームで離れたなら true。
//   番号を省くと、どれかの指が離れたら true
static int l_touch_released(lua_State *l) {
    bool any = lua_isnoneornil(l, 1);
    int id = any ? 0 : (int)luaL_checkinteger(l, 1);
    bool gone = false;
    for (int k = 0; k < tpPrevN && !gone; k++) {
        if (!any && tpPrevId[k] != id) continue;
        bool still = false;
        for (int i = 0; i < tpN; i++) if (tpId[i] == tpPrevId[k]) still = true;
        if (!still) gone = true;
    }
    lua_pushboolean(l, gone);
    return 1;
}
static int l_touch_x(lua_State *l) {
    int i = (int)luaL_optinteger(l, 1, 1) - 1;
    lua_pushnumber(l, i >= 0 && i < tpN ? (tpPos[i].x - touchDst.x) / touchScale : 0);
    return 1;
}
static int l_touch_y(lua_State *l) {
    int i = (int)luaL_optinteger(l, 1, 1) - 1;
    lua_pushnumber(l, i >= 0 && i < tpN ? (tpPos[i].y - touchDst.y) / touchScale : 0);
    return 1;
}
#if defined(__EMSCRIPTEN__) || defined(__ANDROID__)
// スマホ (ブラウザと Android): 画面ボタン (仮想パッド) を押していない指を 左クリックとして扱う
//   raylib はタッチを全部マウスとしても数えるので、指で触ったあとは raylib のマウスを使わない
//   (画面ボタンを押しただけで mouse_pressed になって、弾が出たりメニューが閉じたりしていた)
static bool tapNow = false, tapPrev = false, touchSeen = false;
static int tapId = -1;
static Vector2 tapWin = { -10000, -10000 }, tapDelta = { 0, 0 };   // タップの指の位置 (窓の座標) と 1 フレームの動き
static bool mouseDownW(int b) { if (touchSeen) return b == MOUSE_BUTTON_LEFT && tapNow; return IsMouseButtonDown(b); }
static bool mousePressedW(int b) { if (touchSeen) return b == MOUSE_BUTTON_LEFT && tapNow && !tapPrev; return IsMouseButtonPressed(b); }
static float mouseXW(void) { return touchSeen ? (tapWin.x - touchDst.x) / touchScale : (float)GetMouseX(); }
static float mouseYW(void) { return touchSeen ? (tapWin.y - touchDst.y) / touchScale : (float)GetMouseY(); }
#else
#define mouseDownW IsMouseButtonDown
#define mousePressedW IsMouseButtonPressed
#define mouseXW() ((float)GetMouseX())
#define mouseYW() ((float)GetMouseY())
#endif
static int l_mouse_x(lua_State *l) { float x, y; if (tk_mouse(-1, 0, &x, &y)) { lua_pushnumber(l, x); return 1; } lua_pushnumber(l, mouseXW()); return 1; }
static int l_mouse_y(lua_State *l) { float x, y; if (tk_mouse(-1, 0, &x, &y)) { lua_pushnumber(l, y); return 1; } lua_pushnumber(l, mouseYW()); return 1; }
static int l_mouse(lua_State *l) { int b = mouseFromName(l, 1); lua_pushboolean(l, mouseDownW(b) || tk_mouse(b, 1, NULL, NULL)); return 1; }
static int l_mouse_pressed(lua_State *l) { int b = mouseFromName(l, 1); lua_pushboolean(l, mousePressedW(b) || tk_mouse(b, 2, NULL, NULL)); return 1; }

static int l_sound(lua_State *l) {
    // 音を出す装置が無いPC (スピーカー無しなど) では、止めずに何もしない
    if (!IsAudioDeviceReady()) { const char *p = luaL_checkstring(l, 1); assetCheck(l, T("音"), p); if (!FileExists(gamePath(p))) missingAsset(l, T("音 \"%s\" が見つかりません"), p, "sounds", SND_EXTS); return 0; }
    float vol = (float)luaL_optnumber(l, 2, 1), pitch = (float)luaL_optnumber(l, 3, 1);
    if (!(vol >= 0)) vol = 0;   // NaN も 0 に
    if (!(pitch > 0.1f)) pitch = 0.1f; if (pitch > 4) pitch = 4;
    Sound *base = getSound(l, luaL_checkstring(l, 1));
    SndEntry *e = (SndEntry *)((char *)base - offsetof(SndEntry, snd));
    // 鳴っていない声を探す。無ければ声を足す (8 つまで)。それも一杯なら一番古い声を鳴らし直す
    Sound *s = NULL;
    if (!IsSoundPlaying(e->snd)) s = &e->snd;
    for (int v = 0; !s && v < e->voices; v++) if (!IsSoundPlaying(e->voice[v])) s = &e->voice[v];
    if (!s && e->voices < SND_VOICES) { e->voice[e->voices] = LoadSoundAlias(e->snd); s = &e->voice[e->voices++]; }
    if (!s) { s = e->next == 0 ? &e->snd : &e->voice[e->next - 1]; e->next = (e->next + 1) % (e->voices + 1); }
    SetSoundVolume(*s, vol);
    SetSoundPitch(*s, pitch);
    PlaySound(*s);
    return 0;
}
static int l_music(lua_State *l) {
    const char *p = luaL_checkstring(l, 1);
    float vol = (float)luaL_optnumber(l, 2, 1);
    if (musicLoaded && strcmp(musicPath, p) == 0) { SetMusicVolume(curMusic, vol); return 0; }
    stopMusicInternal();
    assetCheck(l, T("音楽"), p);
    const char *full = gamePath(p);
    if (!FileExists(full)) missingAsset(l, T("音楽 \"%s\" が見つかりません"), p, "sounds", SND_EXTS);
    if (!IsAudioDeviceReady()) return 0;
    curMusic = LoadMusicStream(full);
    if (curMusic.frameCount == 0) luaL_error(l, T("音楽 \"%s\" を読み込めません (ogg / mp3 / wav を使ってください)"), p);
    curMusic.looping = true;
    SetMusicVolume(curMusic, vol);
    PlayMusicStream(curMusic);
    musicLoaded = 1; snprintf(musicPath, sizeof musicPath, "%s", p);
    return 0;
}
static int l_stop_music(lua_State *l) { (void)l; stopMusicInternal(); return 0; }
// pause_music(): 今の位置で止める。resume_music() でそこから続ける (止めている間に music で同じ曲の音量を変えても止まったまま)
static int l_pause_music(lua_State *l) { (void)l; if (musicLoaded && !musicPaused) { PauseMusicStream(curMusic); musicPaused = 1; } return 0; }
static int l_resume_music(lua_State *l) { (void)l; if (musicLoaded && musicPaused) { ResumeMusicStream(curMusic); musicPaused = 0; } return 0; }
// music_time(): 今の曲の何秒目か (曲が無い時は 0)。リズムゲームや演出を曲に合わせる時に
static int l_music_time(lua_State *l) { lua_pushnumber(l, musicLoaded ? GetMusicTimePlayed(curMusic) : 0); return 1; }

static int l_width(lua_State *l) { lua_pushinteger(l, gw); return 1; }
static int l_height(lua_State *l) { lua_pushinteger(l, gh); return 1; }
static int l_time(lua_State *l) { lua_pushnumber(l, testMode ? testClock : GetTime()); return 1; }
static int l_fps(lua_State *l) { lua_pushinteger(l, GetFPS()); return 1; }
// OS (ブラウザ・スマホ) の表示言語 ("ja" "en" "zh-Hans" など)。ゲームの言語を最初に決める時に使う。
// HOPLA_LANG があればそれを返す (ほかの言語での見た目を手元で試す用)
static int l_system_language(lua_State *l) {
    const char *e = getenv("HOPLA_LANG");
    lua_pushstring(l, e && e[0] ? e : plat_ui_lang());
    return 1;
}
static int l_quit(lua_State *l) { (void)l; quitRequested = 1; return 0; }

static Rectangle objRect(lua_State *l, int idx) {
    Rectangle r = { 0, 0, 0, 0 };
    const char *k[4] = { "x", "y", "w", "h" };
    float *v[4] = { &r.x, &r.y, &r.width, &r.height };
    for (int i = 0; i < 4; i++) { lua_getfield(l, idx, k[i]); *v[i] = (float)lua_tonumber(l, -1); lua_pop(l, 1); }
    return r;
}
static int l_hit(lua_State *l) {
    if (lua_istable(l, 1)) {
        luaL_checktype(l, 2, LUA_TTABLE);
        lua_pushboolean(l, CheckCollisionRecs(objRect(l, 1), objRect(l, 2)));
        return 1;
    }
    needNums(l, 1, 8);
    Rectangle a = { num(l,1), num(l,2), num(l,3), num(l,4) };
    Rectangle b = { num(l,5), num(l,6), num(l,7), num(l,8) };
    lua_pushboolean(l, CheckCollisionRecs(a, b));
    return 1;
}
static int l_hit_circle(lua_State *l) {
    needNums(l, 1, 6);
    lua_pushboolean(l, CheckCollisionCircles((Vector2){ num(l,1), num(l,2) }, num(l,3), (Vector2){ num(l,4), num(l,5) }, num(l,6)));
    return 1;
}
static int l_random(lua_State *l) {
    // random(a, b): a〜b の整数 / random(): 0〜1 の小数
    if (lua_isnoneornil(l, 1)) { lua_pushnumber(l, (double)GetRandomValue(0, 1000000) / 1000000.0); return 1; }
    int a = (int)luaL_checkinteger(l, 1), b = (int)luaL_checkinteger(l, 2);
    if (a > b) { int t = a; a = b; b = t; }
    lua_pushinteger(l, GetRandomValue(a, b));
    return 1;
}

static int l_T(lua_State *l) { lua_pushstring(l, T(luaL_checkstring(l, 1))); return 1; }

static int l_print(lua_State *l) {
    int n = lua_gettop(l);
    luaL_Buffer b; luaL_buffinit(l, &b);
    for (int i = 1; i <= n; i++) {
        size_t len; const char *s = luaL_tolstring(l, i, &len);
        if (i > 1) luaL_addchar(&b, ' ');
        luaL_addlstring(&b, s, len);
        lua_pop(l, 1);
    }
    luaL_pushresult(&b);
    const char *msg = lua_tostring(l, -1);
    printf("%s\n", msg); fflush(stdout);
    addLog(msg);
    return 0;
}

static const luaL_Reg api[] = {
    {"clear", l_clear}, {"rect", l_rect}, {"rect_line", l_rect_line}, {"circle", l_circle},
    {"circle_line", l_circle_line}, {"line", l_line}, {"text", l_text}, {"text_width", l_text_width},
    {"image", l_image}, {"image_size", l_image_size},
    {"key", l_key}, {"key_pressed", l_key_pressed}, {"key_released", l_key_released},
    {"touch_count", l_touch_count}, {"touch_x", l_touch_x}, {"touch_y", l_touch_y},
    {"touch_id", l_touch_id}, {"touch_pressed", l_touch_pressed}, {"touch_released", l_touch_released},
    {"mouse_x", l_mouse_x}, {"mouse_y", l_mouse_y}, {"mouse", l_mouse}, {"mouse_pressed", l_mouse_pressed},
    {"sound", l_sound}, {"music", l_music}, {"stop_music", l_stop_music},
    {"pause_music", l_pause_music}, {"resume_music", l_resume_music}, {"music_time", l_music_time},
    {"width", l_width}, {"height", l_height}, {"time", l_time}, {"fps", l_fps}, {"system_language", l_system_language}, {"quit", l_quit},
    {"hit", l_hit}, {"__ellipse", l_ellipse}, {"ellipse", l_ellipse}, {"ellipse_line", l_ellipse_line}, {"image_frame", l_image_frame}, {"image_part", l_image_part},
    {"triangle", l_triangle}, {"triangle_line", l_triangle_line}, {"polygon", l_polygon}, {"polygon_line", l_polygon_line}, {"__image_box", l_image_box},
    {"__camera_push", l_camera_push}, {"__camera_pop", l_camera_pop}, {"__read_text", l_read_text},
    {"__save_read", l_save_read}, {"__save_write", l_save_write}, {"__save_path", l_save_path},
    {"__file_exists", l_file_exists}, {"__scene_names", l_scene_names}, {"__check_color", l_check_color}, {"__load_chunk", l_load_chunk}, {"hit_circle", l_hit_circle}, {"random", l_random}, {"print", l_print}, {"__T", l_T},
    {NULL, NULL}
};

// ------------------------------------------------------------
// エラー表示 (初心者向けにヒントを付ける)
// ------------------------------------------------------------
static ErrInfo errInfo;
static int exportedGame = 0;   // 書き出したゲーム (エラーのファイルは書かない)

static const char *errFile(void) {
    static char buf[1100]; snprintf(buf, sizeof buf, "%s/.hopla_error.txt", gameDir); return buf;
}

static void setError(const char *msg) {
    hasError = 1;
    // エンジン内部の行 (hopla: や [C]) は初心者には不要なので外す
    errMsg[0] = 0;
    const char *p = msg ? msg : T("(不明なエラー)");
    while (*p) {
        const char *nl = strchr(p, '\n');
        size_t len = nl ? (size_t)(nl - p + 1) : strlen(p);
        const char *q = p; while (*q == '\t' || *q == ' ') q++;
        bool internal = strncmp(q, "hopla:", 6) == 0 || strncmp(q, "[C]", 3) == 0 || strncmp(q, "(...tail calls...)", 18) == 0;
        if (!internal) { size_t n = strlen(errMsg); if (n + len < sizeof errMsg) { memcpy(errMsg + n, p, len); errMsg[n + len] = 0; } }
        p += len;
    }
    err_analyze(msg ? msg : "", gameDir, &errInfo);
    if (L && strcmp(errInfo.id, "find_nil") == 0) {   // 今のシーンのオブジェクトの名前から、近いものを「もしかして」に出す
        int top = lua_gettop(L);
        lua_getglobal(L, "__object_names");
        if (lua_isfunction(L, -1) && lua_pcall(L, 0, 1, 0) == LUA_OK && lua_istable(L, -1)) {
            int bd = 99; char best[64] = "";
            for (lua_Integer i = 1; ; i++) {
                if (lua_rawgeti(L, -1, i) != LUA_TSTRING) { lua_pop(L, 1); break; }
                const char *nm = lua_tostring(L, -1);
                if (strcmp(nm, errInfo.name) != 0) { int d = api_name_dist(errInfo.name, nm); if (d < bd) { bd = d; snprintf(best, sizeof best, "%s", nm); } }
                lua_pop(L, 1);
            }
            int lim = (int)strlen(errInfo.name) / 2; if (lim < 2) lim = 2;
            if (best[0] && bd <= lim) snprintf(errInfo.suggest, sizeof errInfo.suggest, "%s", best);
        }
        lua_settop(L, top);
    }
    tk_error(msg ? msg : errMsg);
    fprintf(stderr, "%s\n", errMsg);
    // エディタが「どこで・なぜ」を案内できるように、ファイルにも書いておく
    if (!exportedGame) SaveFileText(errFile(), (char *)(msg ? msg : errMsg));
}

static int traceback(lua_State *l) {
    const char *m = lua_tostring(l, 1);
    if (!m) m = luaL_tolstring(l, 1, NULL);
    // エンジンの中 (hopla:…) で止まった時は、物の x や w に数でない値が入っていないか確かめて、そちらを知らせる
    if (m && strncmp(m, "hopla:", 6) == 0) {
        lua_getglobal(l, "__explain_bad_values");
        if (lua_isfunction(l, -1) && lua_pcall(l, 0, 1, 0) == LUA_OK && lua_isstring(l, -1)) m = lua_tostring(l, -1);
        else lua_pop(l, 1);
    }
    luaL_traceback(l, l, m, 1);
    return 1;
}

// 終わらないループの見張り: スクリプトが 1 回の呼び出し (update・draw・start など) の中で
// 長く動き続けたら、その行でエラーにして止める (前はゲームの窓が固まり、閉じるしかなかった)。
// ふだんはフックを付けない (付けると Lua が 2〜3 倍遅くなる)。別スレッドが時間を見て、
// 長すぎた時だけ lua_sethook で付ける (lua_sethook は別のところから呼んでよい作り)。
// 注意: 付けるのは L (いつもの流れ) だけなので、自分で作った coroutine の中のループは止められない
static volatile int watchDepth = 0, watchArmed = 0; static volatile double watchT0 = 0, watchLimit = 5;
static void watchHook(lua_State *l, lua_Debug *ar) {
    (void)ar;
    lua_sethook(l, NULL, 0, 0);
    watchArmed = 0;
    if (watchDepth > 0 && GetTime() - watchT0 > watchLimit) {
        luaL_where(l, 0);   // フックの中では 0 が今動いている関数 (ループのある行)
        lua_pushstring(l, T("ループが終わらず、ゲームが止まっています"));
        lua_concat(l, 2);
        lua_error(l);
    }
}
static void watchTick(void) {   // 別スレッドから 0.25 秒ごと
    lua_State *l = L;
    if (l && watchDepth > 0 && !watchArmed && GetTime() - watchT0 > watchLimit) {
        watchArmed = 1;
        lua_sethook(l, watchHook, LUA_MASKCOUNT, 1);
    }
}
static void watchBegin(double limit) {
    static int started = 0;
    if (!started) { started = 1; plat_ticker(watchTick, 250); }
    if (watchDepth++ == 0) { watchT0 = GetTime(); watchLimit = limit; }
}
static void watchEnd(void) { if (watchDepth > 0) watchDepth--; }
static int callGlobal(const char *name, int nargs) {
    // スタック: 引数 nargs 個
    if (hasError || !L) { lua_settop(L, 0); return 0; }
    lua_getglobal(L, name);
    if (!lua_isfunction(L, -1)) { lua_pop(L, 1 + nargs); return 0; }
    lua_insert(L, -(nargs + 1));
    lua_pushcfunction(L, traceback);
    lua_insert(L, -(nargs + 2));
    int base = lua_gettop(L) - nargs - 1;
    watchBegin(strcmp(name, "__hopla_start") == 0 ? 10 : 5);   // 始めは画像などの読み込みもあるので長めに
    int st = lua_pcall(L, nargs, 0, base);
    watchEnd();
    if (st != LUA_OK) { setError(lua_tostring(L, -1)); lua_settop(L, 0); return 0; }
    lua_remove(L, base);
    return 1;
}

// ---- ギザギザを減らす (config.antialias = true) ----
// ゲームの絵は gameRT (RenderTexture) に描くので、窓の MSAA は効かない。パソコン版 (OpenGL 3.3) では
// 多重サンプルの描き先 (FBO) に描いて、フレームの終わりに gameRT へ写す。ブラウザ・Android (ES2) では何もしない
#if !defined(__EMSCRIPTEN__) && !defined(__ANDROID__) && !defined(HOPLA_IOS)
#if defined(_WIN32)
#define MS_API __stdcall
#define MS_WEAK
#else
#define MS_API
#define MS_WEAK __attribute__((weak))
#endif
// raylib の中の glad が持つ OpenGL の関数 (GL 3.3 で作った時だけある。無い時は NULL)
extern MS_WEAK void (MS_API *glad_glGenFramebuffers)(int, unsigned *);
extern MS_WEAK void (MS_API *glad_glDeleteFramebuffers)(int, const unsigned *);
extern MS_WEAK void (MS_API *glad_glBindFramebuffer)(unsigned, unsigned);
extern MS_WEAK void (MS_API *glad_glGenRenderbuffers)(int, unsigned *);
extern MS_WEAK void (MS_API *glad_glDeleteRenderbuffers)(int, const unsigned *);
extern MS_WEAK void (MS_API *glad_glBindRenderbuffer)(unsigned, unsigned);
extern MS_WEAK void (MS_API *glad_glRenderbufferStorageMultisample)(unsigned, int, unsigned, int, int);
extern MS_WEAK void (MS_API *glad_glFramebufferRenderbuffer)(unsigned, unsigned, unsigned, unsigned);
extern MS_WEAK unsigned (MS_API *glad_glCheckFramebufferStatus)(unsigned);
extern MS_WEAK void (MS_API *glad_glBlitFramebuffer)(int, int, int, int, int, int, int, int, unsigned, unsigned);
extern MS_WEAK void (MS_API *glad_glGetIntegerv)(unsigned, int *);
static unsigned msFbo = 0, msColor = 0, msDepth = 0; static int msW = 0, msH = 0;
static void msaaFree(void) {
    if (msFbo) glad_glDeleteFramebuffers(1, &msFbo);
    if (msColor) glad_glDeleteRenderbuffers(1, &msColor);
    if (msDepth) glad_glDeleteRenderbuffers(1, &msDepth);
    msFbo = msColor = msDepth = 0; msW = msH = 0;
}
static void msaaSetup(int on, int w, int h) {
    if (!on) { msaaFree(); return; }
    if (msFbo && msW == w && msH == h) return;
    msaaFree();
    if (rlGetVersion() < RL_OPENGL_33 || rlGetVersion() == RL_OPENGL_ES_20) return;
#if !defined(_WIN32)
    if (!&glad_glBlitFramebuffer || !&glad_glRenderbufferStorageMultisample || !&glad_glGetIntegerv) return;   // GL 3.3 でない raylib
#endif
    if (!glad_glBlitFramebuffer || !glad_glRenderbufferStorageMultisample || !glad_glGetIntegerv) return;
    int maxS = 0; glad_glGetIntegerv(0x8D57 /* GL_MAX_SAMPLES */, &maxS);
    int samples = maxS < 4 ? maxS : 4;
    if (samples < 2) return;
    glad_glGenFramebuffers(1, &msFbo);
    glad_glBindFramebuffer(0x8D40, msFbo);
    glad_glGenRenderbuffers(1, &msColor);
    glad_glBindRenderbuffer(0x8D41, msColor);
    glad_glRenderbufferStorageMultisample(0x8D41, samples, 0x8058 /* RGBA8 */, w, h);
    glad_glFramebufferRenderbuffer(0x8D40, 0x8CE0, 0x8D41, msColor);
    glad_glGenRenderbuffers(1, &msDepth);
    glad_glBindRenderbuffer(0x8D41, msDepth);
    glad_glRenderbufferStorageMultisample(0x8D41, samples, 0x88F0 /* DEPTH24_STENCIL8 */, w, h);
    glad_glFramebufferRenderbuffer(0x8D40, 0x821A, 0x8D41, msDepth);
    int ok = glad_glCheckFramebufferStatus(0x8D40) == 0x8CD5;
    glad_glBindRenderbuffer(0x8D41, 0);
    glad_glBindFramebuffer(0x8D40, 0);
    if (!ok) { msaaFree(); return; }
    msW = w; msH = h;
}
// BeginTextureMode(gameRT) のすぐあと: 描き先を多重サンプルの方へ
static void msaaBegin(void) { if (msFbo) glad_glBindFramebuffer(0x8D40, msFbo); }
// EndTextureMode() の前: 描いた絵を gameRT へ写す
static void msaaEnd(unsigned rtId) {
    if (!msFbo) return;
    rlDrawRenderBatchActive();
    glad_glBindFramebuffer(0x8CA8 /* READ */, msFbo);
    glad_glBindFramebuffer(0x8CA9 /* DRAW */, rtId);
    glad_glBlitFramebuffer(0, 0, msW, msH, 0, 0, msW, msH, 0x4000 /* COLOR */, 0x2600 /* NEAREST */);
    glad_glBindFramebuffer(0x8D40, rtId);
}
#endif
// 今ゲームの絵を描いている先 (three.c の輪郭線で、3D を別に描いたあと戻る所)
unsigned int hopla_draw_target(void) {
#if !defined(__EMSCRIPTEN__) && !defined(__ANDROID__) && !defined(HOPLA_IOS)
    if (msFbo) return msFbo;
#endif
    return gameRT.id;
}
#if defined(__EMSCRIPTEN__) || defined(__ANDROID__) || defined(HOPLA_IOS)
static void msaaSetup(int on, int w, int h) { (void)on; (void)w; (void)h; }
static void msaaBegin(void) { }
static void msaaEnd(unsigned rtId) { (void)rtId; }
static void msaaFree(void) { }
#endif

// ------------------------------------------------------------
// ゲームの読み込み
// ------------------------------------------------------------
static long scanStamp(void) {
    long s = 0;
    FilePathList list = LoadDirectoryFilesEx(gameDir, ".lua", true);
    for (unsigned i = 0; i < list.count; i++) s = s * 31 + GetFileModTime(list.paths[i]) + (long)i;
    UnloadDirectoryFiles(list);
    return s;
}

static int intField(const char *k, int def) {
    lua_getfield(L, -1, k);
    int v = lua_isnumber(L, -1) ? (int)lua_tointeger(L, -1) : def;
    lua_pop(L, 1);
    return v;
}

// シェーダーなどのファイルを文字列で読む (次に呼ぶまで有効)
static void gameSize(int *w, int *h) { *w = gw; *h = gh; }
static const char *readGameFile(const char *rel) {
    static char *last = NULL;
    if (last) { UnloadFileText(last); last = NULL; }
    const char *full = gamePath(rel);
    if (!FileExists(full)) return NULL;
    last = hopla_load_text(full);
    return last;
}

// ---- 起動画面 (書き出したゲームの最初に Hopla のアイコンと名前を出す) ----
#include "icon_pixels.h"
#define SPLASH_LEN 2.0
#define SPLASH_FADE 0.35
static int splashOn = 0; static double splashT0 = 0, splashEnd = 0;
static Texture2D splashIcon = { 0 };
static int callGlobal(const char *name, int nargs);
static void splashBegin(void) {
    if (!splashIcon.id) {
        Image img = { (void *)HOPLA_ICON16, 16, 16, 1, PIXELFORMAT_UNCOMPRESSED_R8G8B8A8 };
        splashIcon = LoadTextureFromImage(img);
        SetTextureFilter(splashIcon, TEXTURE_FILTER_POINT);   // ドット絵はくっきり
    }
    splashOn = 1; splashT0 = GetTime(); splashEnd = splashT0 + SPLASH_LEN;
}
static void splashFinish(void) {
    splashOn = 0;
    if (splashIcon.id) { UnloadTexture(splashIcon); splashIcon.id = 0; }
    if (!hasError) callGlobal("__hopla_start", 0);
}
// 1 フレーム描く。終わったら 0
static int splashFrame(void) {
    double now = GetTime(), t = now - splashT0;
    // クリック・キー・タッチで飛ばせる (すぐ押した時の取りこぼしを避けて 0.3 秒から)
    if (t > 0.3 && splashEnd - now > SPLASH_FADE &&
        (GetKeyPressed() != 0 || IsMouseButtonPressed(MOUSE_BUTTON_LEFT) || GetTouchPointCount() > 0))
        splashEnd = now + SPLASH_FADE;
    if (now >= splashEnd) { splashFinish(); return 0; }
    float a = 1;
    if (t < SPLASH_FADE) a = (float)(t / SPLASH_FADE);
    if (splashEnd - now < SPLASH_FADE) a = (float)((splashEnd - now) / SPLASH_FADE);
    float W = (float)GetScreenWidth(), H = (float)GetScreenHeight();
    float u = fminf(W, H) / 720.0f; if (u < 0.35f) u = 0.35f;
    float icon = floorf(160 * u / 16) * 16; if (icon < 32) icon = 32;   // 16 の倍数で拡大してドットをそろえる
    // ぴょんと 1 回はねて止まる
    float hop = 0;
    if (t < 0.7) { float k = (float)(t / 0.7); hop = -sinf(k * PI) * 36 * u * (1 - k); }
    float wordSize = 64 * u, subSize = 20 * u, gap = 18 * u;
    float total = subSize + gap + icon + gap + wordSize;
    float y0 = (H - total) / 2 + subSize + gap;   // アイコンの上の端 (その上に「Made with」)
    Color bg = { 255, 255, 255, 255 }, cyan = { 0x00, 0x92, 0xB8, 255 }, sub = { 0x6B, 0x80, 0x88, 255 };
    BeginDrawing();
    ClearBackground(bg);
    DrawTexturePro(splashIcon, (Rectangle){ 0, 0, 16, 16 }, (Rectangle){ floorf((W - icon) / 2), floorf(y0 + hop), icon, icon },
                   (Vector2){ 0, 0 }, 0, WHITE);
    font_set_bold(1);
    Vector2 m = font_measure("Hopla", wordSize);
    font_draw("Hopla", (W - m.x) / 2, y0 + icon + gap, wordSize, cyan);
    font_set_bold(0);
    Vector2 ms = font_measure("Made with", subSize);
    font_draw("Made with", (W - ms.x) / 2, y0 - gap - subSize, subSize, sub);
    // 白から始まり白で終わる (ゲームの背景色へは消えたあとに切りかわる)
    DrawRectangle(0, 0, (int)W + 1, (int)H + 1, (Color){ 255, 255, 255, (unsigned char)((1 - a) * 255) });
    EndDrawing();
    return 1;
}

static void loadGame(int firstTime) {
    if (L) { lua_close(L); L = NULL; }
    unloadAssets();
    hasError = 0; errMsg[0] = 0; quitRequested = 0;

    L = luaL_newstate();
    watchDepth = 0; watchArmed = 0;
    luaL_openlibs(L);
    for (const luaL_Reg *r = api; r->name; r++) { lua_pushcfunction(L, r->func); lua_setglobal(L, r->name); }
    fx_reset();
    fx_register(L, readGameFile, getColor);
    three_reset();
    three_register(L, getTexture, getColor, gamePath, gameSize);
    physics_reset();
    physics_register(L);
    net_reset();
    net_register(L);
    lua_pushstring(L, HOPLA_VERSION); lua_setglobal(L, "HOPLA_VERSION");

    // require がゲームフォルダを探すようにする
    lua_getglobal(L, "package");
    lua_pushfstring(L, "%s/?.lua;%s/?/init.lua", gameDir, gameDir);
    lua_setfield(L, -2, "path");
    lua_pop(L, 1);

    // シーンの仕組み (prelude) を読み込む
    lua_pushcfunction(L, traceback);
    if (luaL_loadbufferx(L, PRELUDE, sizeof PRELUDE - 1, "=hopla", "t") != LUA_OK || lua_pcall(L, 0, 0, 1) != LUA_OK)
        setError(lua_tostring(L, -1));
    lua_settop(L, 0);

    char mainPath[2048]; snprintf(mainPath, sizeof mainPath, "%s", gamePath("main.lua"));
    int hasProject = FileExists(gamePath("project.lua"));
    if (!hasError && !FileExists(mainPath) && !hasProject) {
        char m[2048];
        snprintf(m, sizeof m, T("main.lua が見つかりません。\n\n探した場所: %s\n\nHoplaのエディタでプロジェクトを作るか、\nmain.lua の入ったフォルダを hopla.exe にドラッグ&ドロップしてください。"), mainPath);
        setError(m);
    }
    if (!hasError && FileExists(mainPath)) {
        lua_pushcfunction(L, traceback);
        char *src = hopla_load_text(mainPath);
        encodingCheck("main.lua", src);
        otherLangWords("main.lua", src);
        int st = luaL_loadbufferx(L, src ? src : "", src ? strlen(src) : 0, "@main.lua", "t");
        if (src) UnloadFileText(src);
        if (st == LUA_OK) { watchBegin(10); st = lua_pcall(L, 0, 0, 1); watchEnd(); }
        if (st != LUA_OK) setError(lua_tostring(L, -1));
        lua_settop(L, 0);
    }

    // config = { width, height, title, background, fps }
    int w = 800, h = 600, fps = 60; char title[256] = "Hopla Game";
    int wantAA = 0; char iconRel[256] = "";
    fpx.def = fpx.count = 0; fbase.def = fbase.count = 0;
    bgColor = (Color){ 20, 20, 30, 255 };
    lua_getglobal(L, "config");
    if (lua_istable(L, -1)) {
        w = intField("width", w); h = intField("height", h); fps = intField("fps", fps);
        lua_getfield(L, -1, "touch_pad");
        if (lua_isstring(L, -1)) {
            const char *tp = lua_tostring(L, -1);
            padMode = strcmp(tp, "on") == 0 ? 1 : strcmp(tp, "off") == 0 ? 2 : 0;
        } else padMode = 0;
        lua_pop(L, 1);
        lua_getfield(L, -1, "antialias");
        wantAA = lua_toboolean(L, -1);
        lua_pop(L, 1);
        readFontPixel(L);
        lua_getfield(L, -1, "title");
        if (lua_isstring(L, -1)) snprintf(title, sizeof title, "%s", lua_tostring(L, -1));
        lua_pop(L, 1);
        lua_getfield(L, -1, "icon");   // 窓とタスクバーのアイコン (Android・Web は書き出す時にエディタが入れる)
        if (lua_type(L, -1) == LUA_TSTRING) snprintf(iconRel, sizeof iconRel, "%s", lua_tostring(L, -1));
        lua_pop(L, 1);
        lua_getfield(L, -1, "background");
        if (!lua_isnil(L, -1)) {
            lua_pushcfunction(L, l_parse_color);
            lua_insert(L, -2);
            if (lua_pcall(L, 1, 0, 0) != LUA_OK) setError(lua_tostring(L, -1));
        }
        lua_settop(L, 0);
    }
    lua_settop(L, 0);
    if (w < 64) w = 64; if (h < 64) h = 64; if (fps < 1) fps = 60;
    if (iconRel[0] && firstTime && !FileExists(gamePath(iconRel)))
        addLog(TextFormat(T("注意: アイコンの画像「%s」が見つかりません (設定の icon)"), iconRel));
    // font_pixel: ゲームのフォント (font.ttf) をドットフォントとして読む (にじませない)
    font_free_files(); gameFontIdx = -1;
    for (int i = 0; i < 2 && gameFontIdx < 0; i++) {
        const char *nm = i == 0 ? "font.ttf" : "font.otf";
        int px = pixelFor(nm), bs = baseFor(nm);
        if ((px > 0 || bs >= 16) && FileExists(gamePath(nm))) gameFontIdx = font_load_file(gamePath(nm), px, bs);
    }

    if (!rtReady || w != gw || h != gh) {
        if (rtReady) UnloadRenderTexture(gameRT);
        gameRT = LoadRenderTexture(w, h);
        SetTextureFilter(gameRT.texture, TEXTURE_FILTER_BILINEAR);
        rtReady = 1;
    }
    gw = w; gh = h;
    msaaSetup(wantAA, w, h);
#if defined(__EMSCRIPTEN__)
    EM_ASM({ document.title = UTF8ToString($0); }, title);
    if (0) {
#elif defined(__ANDROID__)
    (void)title;
    if (0) {
#else
    if (!embedded) {
#endif
        SetWindowTitle(title);
        // 書き出しと同じく、icon が無ければ images/icon.png を使う (Android と Web はもともとそう)
        const char *icRel = iconRel[0] && FileExists(gamePath(iconRel)) ? iconRel : !iconRel[0] && FileExists(gamePath("images/icon.png")) ? "images/icon.png" : NULL;
        if (icRel && firstTime) {
            Image ic = LoadImage(gamePath(icRel));
            if (ic.data) { ImageFormat(&ic, PIXELFORMAT_UNCOMPRESSED_R8G8B8A8); SetWindowIcon(ic); UnloadImage(ic); }
        }
        // 画面の表示倍率 (Windows の 150% など) に合わせて窓を大きくする。画面からはみ出さないようにする
        int m = GetCurrentMonitor(), mw = GetMonitorWidth(m), mh = GetMonitorHeight(m);
        float sc = plat_dpi_scale(); if (sc < 1) sc = 1;
        if (mw > 0 && mh > 0) { float fit = fminf(mw * 0.9f / w, mh * 0.85f / h); if (sc > fit) sc = fit; }
        int ww = (int)(w * sc), wh = (int)(h * sc);
        if (firstTime || GetScreenWidth() != ww || GetScreenHeight() != wh) {
            SetWindowSize(ww, wh);
            SetWindowPosition((mw - ww) / 2, (mh - wh) / 2);
        }
    }
#if !defined(__EMSCRIPTEN__)
    SetTargetFPS(fps);   // ブラウザでは画面の更新に合わせる (待つと半分の速さになる)
#else
    (void)fps;
#endif

    // 書き出したゲームは、最初に Hopla の起動画面を出してから始める (start や音楽は起動画面のあと)
    if (firstTime && exportedGame && !embedded && !testMode && !hasError) splashBegin();
    else if (!hasError) callGlobal("__hopla_start", 0);
    if (!hasError && !exportedGame) remove(errFile());   // 直ったのでエディタの案内を消す
    lastScanStamp = scanStamp();
}

// ------------------------------------------------------------
// メイン
// ------------------------------------------------------------
// 折り返して描く。使った高さを返す
static float wrapText(const char *t, float x, float y, float w, float size, Color c) {
    return font_draw_wrapped(t, x, y, w, size, size * 1.5f, c, true);
}

static void drawErrorScreen(void) {
    ClearBackground((Color){ 24, 30, 38, 255 });
    // ゲーム画面の大きさに合わせて文字の大きさを決める
    float k = fminf(gw / 800.0f, gh / 600.0f); if (k < 0.6f) k = 0.6f; if (k > 2) k = 2;
    float x = 28 * k, y = 22 * k, w = gw - 56 * k;
    char t1[300], t2[1200], t3[1200], sug[200], loc[400];
    err_text(&errInfo, 1, t1, sizeof t1);
    err_text(&errInfo, 2, t2, sizeof t2);
    err_text(&errInfo, 3, t3, sizeof t3);
    err_suggest_text(&errInfo, sug, sizeof sug);
    Color red = { 255, 120, 130, 255 }, sub = { 160, 175, 190, 255 }, cyan = { 90, 205, 235, 255 }, txt = { 235, 240, 245, 255 };
    DrawCircle((int)(x + 14 * k), (int)(y + 16 * k), 14 * k, red);
    Vector2 em = measureTextU("!", 20 * k);
    drawTextU("!", x + 14 * k - em.x / 2, y + 16 * k - em.y / 2, 20 * k, (Color){ 24, 30, 38, 255 });
    y += wrapText(t1, x + 40 * k, y, w - 40 * k, 24 * k, red) + 6 * k;
    if (errInfo.file[0]) {
        if (errInfo.line > 0) snprintf(loc, sizeof loc, T("場所: %s の %d 行目"), errInfo.file, errInfo.line);
        else snprintf(loc, sizeof loc, T("場所: %s"), errInfo.file);
        drawTextU(loc, x, y, 16 * k, sub); y += 26 * k;
    }
    if (errInfo.code[0]) {
        const char *c = errInfo.code; while (*c == ' ' || *c == '\t') c++;
        DrawRectangleRounded((Rectangle){ x, y, w, 32 * k }, 0.2f, 6, (Color){ 50, 30, 40, 255 });
        drawTextU(c, x + 12 * k, y + 7 * k, 17 * k, txt);
        y += 44 * k;
    }
    drawTextU(T("何が起きた?"), x, y, 15 * k, cyan); y += 22 * k;
    y += wrapText(t2, x, y, w, 17 * k, txt) + 8 * k;
    if (sug[0]) { drawTextU(sug, x, y, 17 * k, cyan); y += 28 * k; }
    drawTextU(T("直し方"), x, y, 15 * k, cyan); y += 22 * k;
    y += wrapText(t3, x, y, w, 17 * k, txt) + 12 * k;
    if (y < gh - 70 * k) wrapText(errInfo.raw, x, y, w, 13 * k, sub);
    const char *foot = exportedGame ? T("ゲームの中でエラーが起きました。作った人に知らせてください") : T("スクリプトを直して保存すると自動でやり直します (F5 でも再読み込み)");
    drawTextU(foot, x, (float)gh - 30 * k, 14 * k, sub);
}

// 長い知らせは画面の幅で折り返す。s の先頭から 1 行に入るバイト数を返す (UTF-8 の文字の途中では切らない)
static int logFit(const char *s, float maxw) {
    char buf[512]; int n = (int)strlen(s), best = 0;
    if (measureTextU(s, 16).x <= maxw) return n;   // ふつうは 1 行に入る
    for (int i = 1; i <= n; i++) {
        if (i < n && ((unsigned char)s[i] & 0xC0) == 0x80) continue;
        memcpy(buf, s, (size_t)i); buf[i] = 0;
        if (measureTextU(buf, 16).x > maxw && best > 0) break;
        best = i;
    }
    return best > 0 ? best : n;
}
static void drawLog(void) {
    double now = GetTime();
    float maxw = (float)gw - 24;
    int rows = 0;
    for (int i = 0; i < logCount; i++) {
        if (now - logTime[i] > LOG_SHOW_SEC) continue;
        for (const char *p = logLines[i]; *p; ) { p += logFit(p, maxw); while (*p == ' ') p++; rows++; }
        if (!logLines[i][0]) rows++;
    }
    float y = (float)gh - 24 - (hasError ? 32 : 0) - 20 * (rows - 1);
    for (int i = 0; i < logCount; i++) {
        if (now - logTime[i] > LOG_SHOW_SEC) continue;
        const char *p = logLines[i];
        do {
            char part[512]; int k = logFit(p, maxw);
            memcpy(part, p, (size_t)k); part[k] = 0;
            Vector2 sz = measureTextU(part, 16);
            DrawRectangle(4, (int)y - 2, (int)sz.x + 8, 20, (Color){ 0, 0, 0, 160 });
            drawTextU(part, 8, y, 16, (Color){ 220, 255, 220, 255 });
            y += 20;
            p += k; while (*p == ' ') p++;
        } while (*p);
    }
}

// 窓の中で 隠れずに触れる場所 (窓の座標)。
//   Android: 戻る・ホームのボタンの帯 (ナビゲーションバー) や カメラの切り欠き を除く
//   ブラウザ: iPhone の切り欠きなど (CSS の safe-area-inset) を除く
static Rectangle safeArea(void) {
    float sw = (float)GetScreenWidth(), sh = (float)GetScreenHeight();
    float l = 0, t = 0, r = 0, b = 0;
#if defined(__ANDROID__)
    android_safe_insets(sw, sh, &l, &t, &r, &b);
#elif defined(__EMSCRIPTEN__)
    l = (float)EM_ASM_DOUBLE({ return Module.hoplaSafe ? Module.hoplaSafe(0) : 0; });
    t = (float)EM_ASM_DOUBLE({ return Module.hoplaSafe ? Module.hoplaSafe(1) : 0; });
    r = (float)EM_ASM_DOUBLE({ return Module.hoplaSafe ? Module.hoplaSafe(2) : 0; });
    b = (float)EM_ASM_DOUBLE({ return Module.hoplaSafe ? Module.hoplaSafe(3) : 0; });
#endif
    if (l + r > sw * 0.5f || t + b > sh * 0.5f) l = t = r = b = 0;   // おかしな値は使わない
    return (Rectangle){ l, t, sw - l - r, sh - t - b };
}

// 画面ボタンなどの大きさの倍率。ブラウザは細かい画素 (devicePixelRatio) で描くので、その分大きくする
static float uiScale(void) {
#if defined(__EMSCRIPTEN__)
    float k = (float)EM_ASM_DOUBLE({ return Module.hoplaDpr || 1; });
    return k < 1 ? 1 : k;
#else
    return 1;
#endif
}

// 仮想パッドの位置 (窓の座標)。隠れずに触れる場所の中に置く
static void padRects(Rectangle *r) {
    Rectangle sa = safeArea();
    float k = uiScale(), m = 24 * k;
    float u = fminf(sa.width, sa.height) * 0.09f; if (u < 48 * k) u = 48 * k; if (u > 96 * k) u = 96 * k;
    float left = sa.x, right = sa.x + sa.width, bottom = sa.y + sa.height;
    float cx = left + m + u * 1.5f, cy = bottom - m - u * 1.5f;
    r[VK_LEFT]  = (Rectangle){ cx - u * 1.5f, cy - u / 2, u, u };
    r[VK_RIGHT] = (Rectangle){ cx + u * 0.5f, cy - u / 2, u, u };
    r[VK_UP]    = (Rectangle){ cx - u / 2, cy - u * 1.5f, u, u };
    r[VK_DOWN]  = (Rectangle){ cx - u / 2, cy + u * 0.5f, u, u };
    r[VK_A]     = (Rectangle){ right - m - u * 1.2f, bottom - m - u * 1.9f, u * 1.2f, u * 1.2f };
    r[VK_B]     = (Rectangle){ right - m - u * 2.6f, bottom - m - u * 1.0f, u * 1.1f, u * 1.1f };
}

// 今 画面に触れている指を取り直す (窓の座標)
static void touchPoll(void) {
    tpPrevN = tpN; memcpy(tpPrevId, tpId, sizeof tpId);
#if defined(__EMSCRIPTEN__)
    // raylib のブラウザ版は 離した指も次のタッチまで数えてしまうので、ページで数えた一覧を使う (run_game で用意)
    float buf[MAX_TP * 3];
    tpN = EM_ASM_INT({ return Module.hoplaTouchPoll ? Module.hoplaTouchPoll($0, $1) : 0; }, buf, MAX_TP);
    for (int i = 0; i < tpN; i++) { tpPos[i] = (Vector2){ buf[i * 3], buf[i * 3 + 1] }; tpId[i] = (int)buf[i * 3 + 2]; }
    touchSeen = EM_ASM_INT({ return Module.hoplaLastInput === 1 ? 1 : 0; });   // 最後に使ったのが指なら 1 (マウスを動かすと 0)
#else
    tpN = GetTouchPointCount(); if (tpN > MAX_TP) tpN = MAX_TP;
    for (int i = 0; i < tpN; i++) { tpPos[i] = GetTouchPosition(i); tpId[i] = GetTouchPointId(i); }
#if defined(__ANDROID__)
    if (tpN > 0) touchSeen = true;
#endif
#endif
}

static void padUpdate(void) {
    memcpy(vkPrev, vkNow, sizeof vkNow);
    memset(vkNow, 0, sizeof vkNow);
    touchPoll();
    int n = tpN;
    if (padMode == 0 && n > 0) padVisible = true;
    if (padMode == 1) padVisible = true;
    if (padMode == 2) padVisible = false;
    Rectangle r[VK_COUNT]; padRects(r);
    float slop = 10 * uiScale();
#if defined(__EMSCRIPTEN__) || defined(__ANDROID__)
    tapPrev = tapNow;
    tapNow = false;
    int same = -1, first = -1;   // 画面ボタンに乗っていない指: 前のフレームと同じ指 / 最初の指
#endif
    for (int t = 0; t < n; t++) {
        Vector2 p = tpPos[t];
        bool onPad = false;
        for (int i = 0; padVisible && i < VK_COUNT; i++) {
            Rectangle hr = { r[i].x - slop, r[i].y - slop, r[i].width + slop * 2, r[i].height + slop * 2 };
            if (CheckCollisionPointRec(p, hr)) { vkNow[i] = true; onPad = true; }
        }
#if defined(__EMSCRIPTEN__) || defined(__ANDROID__)
        if (!onPad) { if (tpId[t] == tapId) same = t; else if (first < 0) first = t; }
#else
        (void)onPad;
#endif
    }
#if defined(__EMSCRIPTEN__) || defined(__ANDROID__)
    // 画面ボタンを押したまま 別の指で画面をタップしても、タップとして数える
    int k = same >= 0 ? same : first;
    if (k >= 0) {
        tapNow = true;
        tapDelta = same >= 0 ? (Vector2){ tpPos[k].x - tapWin.x, tpPos[k].y - tapWin.y } : (Vector2){ 0, 0 };
        tapWin = tpPos[k]; tapId = tpId[k];
    } else { tapId = -1; tapDelta = (Vector2){ 0, 0 }; }
    three_touch_on = touchSeen; three_touch_dx = tapDelta.x; three_touch_dy = tapDelta.y;
#endif
}

static void padDraw(void) {
    if (!padVisible) return;
    Rectangle r[VK_COUNT]; padRects(r);
    const char *lab[VK_COUNT] = { "◀", "▶", "▲", "▼", "A", "B" };
    for (int i = 0; i < VK_COUNT; i++) {
        Color bg = vkNow[i] ? (Color){ 0, 146, 184, 170 } : (Color){ 255, 255, 255, 90 };
        if (i >= VK_A) DrawCircle((int)(r[i].x + r[i].width / 2), (int)(r[i].y + r[i].height / 2), r[i].width / 2, bg);
        else DrawRectangleRounded(r[i], 0.3f, 6, bg);
        Vector2 ms = measureTextU(lab[i], r[i].height * 0.4f);
        drawTextU(lab[i], r[i].x + (r[i].width - ms.x) / 2, r[i].y + (r[i].height - ms.y) / 2, r[i].height * 0.4f, (Color){ 20, 40, 50, 200 });
    }
}

// ゲーム画面を (隠れずに見える場所の) 中央に、比率を保って拡大縮小して置く
static Rectangle gameDest(void) {
    Rectangle sa = safeArea();
    float sc = fminf(sa.width / gw, sa.height / gh);
    float w = gw * sc, h = gh * sc;
    return (Rectangle){ floorf(sa.x + (sa.width - w) / 2), floorf(sa.y + (sa.height - h) / 2), w, h };
}

int game_begin(const char *dir, int isEmbedded) {
    snprintf(gameDir, sizeof gameDir, "%s", dir);
    size_t gl = strlen(gameDir);
    while (gl > 1 && (gameDir[gl-1] == '/' || gameDir[gl-1] == '\\')) gameDir[--gl] = 0;
    embedded = isEmbedded; stopRequested = 0; quitRequested = 0;
    padVisible = false; memset(vkNow, 0, sizeof vkNow); memset(vkPrev, 0, sizeof vkPrev);
    logCount = 0;
    loadGame(!embedded);
    return 1;
}

// 1フレーム進めて描く。終わったら 0 を返す
int game_frame(void) {
    // 停止ボタン (エディタの中で動かしている時) は窓の座標で判定する
    SetMouseOffset(0, 0); SetMouseScale(1, 1);
    Rectangle stopBtn = { (float)GetScreenWidth() - 112, 10, 100, 40 };
    if (embedded) {
        if (IsKeyPressed(KEY_ESCAPE)) stopRequested = 1;
        if (IsMouseButtonPressed(MOUSE_BUTTON_LEFT) && CheckCollisionPointRec(GetMousePosition(), stopBtn)) stopRequested = 1;
    }
#if defined(__EMSCRIPTEN__)
    if (stopRequested || quitRequested) return 0;   // ブラウザでは WindowShouldClose を呼ばない (止まってしまう)
    (void)lastScan; (void)lastScanStamp;            // 保存で読み直す仕組みは使わない
#else
    if (stopRequested || quitRequested || (!embedded && WindowShouldClose())) return 0;
#endif

    if (splashOn && splashFrame()) return 1;

    Rectangle dst = gameDest();
    float sc = dst.width / gw;
    touchDst = dst; touchScale = sc;
    padUpdate();
    SetMouseOffset((int)-dst.x, (int)-dst.y);
    SetMouseScale(1 / sc, 1 / sc);
    three_mouse_scale = 1 / sc;

    // 保存したら自動で再読み込み / F5 で手動再読み込み
    if (testMode) { }
    else if (IsKeyPressed(KEY_F5)) loadGame(0);
#if !defined(__EMSCRIPTEN__) && !defined(__ANDROID__)
    else if (GetTime() - lastScan > 0.5) {
        lastScan = GetTime();
        if (scanStamp() != lastScanStamp) { addLog(T("保存されたので再読み込みしました")); loadGame(0); }
    }
#elif defined(__ANDROID__)
    (void)lastScan;
#endif

    if (musicLoaded) UpdateMusicStream(curMusic);

    if (!hasError) {
        float dt = testMode ? 1.0f / 60 : GetFrameTime();
        fx_update(dt);
        lua_pushnumber(L, dt);
        callGlobal("__hopla_update", 1);
    }

    if (hasError && IsCursorHidden()) EnableCursor();   // mouse_lock 中にエラーになってもマウスを戻す
    if (tkSkipDraw && !hasError) return 1;   // 自動テストの speed: このフレームは描かない
    BeginTextureMode(gameRT);
    if (!hasError) msaaBegin();
    if (hasError) drawErrorScreen();
    else {
        ClearBackground(bgColor);
        fx_draw_background(gw, gh);
        fx_begin_shake();
        callGlobal("__hopla_draw", 0);
        three_frame_end();
        fx_end_shake();
        fx_end_frame();
        fx_alpha = 1;
        msaaEnd(gameRT.id);
    }
    drawLog();
    EndTextureMode();

    Texture2D shown = hasError ? gameRT.texture : fx_apply_waves(gameRT.texture, gw, gh);
    BeginDrawing();
    ClearBackground(BLACK);
    bool post = !hasError && fx_post_begin(gw, gh);
    DrawTexturePro(shown, (Rectangle){ 0, 0, (float)gw, (float)-gh }, dst, (Vector2){ 0, 0 }, 0, WHITE);
    if (post) fx_post_end();
    padDraw();
    if (embedded) {
        Vector2 m = { (float)GetMouseX() * sc + dst.x, (float)GetMouseY() * sc + dst.y };
        bool h = CheckCollisionPointRec(m, stopBtn);
        DrawRectangleRounded(stopBtn, 0.3f, 6, h ? (Color){ 0, 118, 150, 240 } : (Color){ 0, 146, 184, 220 });
        DrawRectangle((int)stopBtn.x + 16, (int)stopBtn.y + 14, 12, 12, WHITE);
        drawTextU(T("停止"), stopBtn.x + 38, stopBtn.y + 10, 18, WHITE);
    }
    EndDrawing();
    return 1;
}

void game_end(void) {
    if (splashOn) { splashOn = 0; if (splashIcon.id) { UnloadTexture(splashIcon); splashIcon.id = 0; } }
    if (L) { lua_close(L); L = NULL; }
    font_free_files(); gameFontIdx = -1;
    msaaFree();
    fx_reset();
    three_reset();
    physics_reset();
    net_reset();
    EnableCursor();
    unloadAssets();
    if (rtReady) { UnloadRenderTexture(gameRT); rtReady = 0; }
    SetMouseOffset(0, 0); SetMouseScale(1, 1);
    hasError = 0;
}

#if defined(__EMSCRIPTEN__)
// ブラウザ版の下ごしらえ (ページの JavaScript 側に置く物)
//   hoplaDpr: 描く画素の倍率 (devicePixelRatio、重くなりすぎないよう 3 まで)
//   hoplaTouchPoll: 今触れている指の一覧 (すぐ離したタップも 1 フレームは残す)
//   hoplaLastInput: 最後に使ったのが 指=1 / マウス=0
//   hoplaSafe: iPhone の切り欠きなどで隠れる幅 (キャンバスの画素)
EM_JS(void, webSetup, (void), {
    var dpr = function () { return Math.min(Math.max(window.devicePixelRatio || 1, 1), 3); };
    Module.hoplaDpr = dpr();
    var c = Module.canvas, now = {}, fresh = {};
    // マウスの位置は GLFW.active の大きさで計算される。窓の大きさを変えた後に古いままだと、
    //   クリックが左上へずれてボタンが押せない。キャンバスの画素の大きさとそろえる (resize の時と 0.25 秒ごと)
    var syncSize = function () {
        if (typeof GLFW === "undefined" || !GLFW.active || !c.width || !c.height) return;
        if (GLFW.active.width !== c.width || GLFW.active.height !== c.height) { GLFW.active.width = c.width; GLFW.active.height = c.height; }
    };
    window.addEventListener("resize", function () { Module.hoplaDpr = dpr(); setTimeout(syncSize, 0); });
    setInterval(syncSize, 250);
    Module.hoplaLastInput = 0;
    var onTouch = function (e) {
        Module.hoplaLastInput = 1;
        now = {};
        for (var i = 0; i < e.touches.length; i++) { var t = e.touches[i]; now[t.identifier] = [t.clientX, t.clientY]; }
        if (e.type === "touchstart") for (var j = 0; j < e.changedTouches.length; j++) { var u = e.changedTouches[j]; fresh[u.identifier] = [u.clientX, u.clientY]; }
    };
    ["touchstart", "touchmove", "touchend", "touchcancel"].forEach(function (n) { c.addEventListener(n, onTouch, { passive: true }); });
    c.addEventListener("mousemove", function (e) { if (e.movementX || e.movementY) Module.hoplaLastInput = 0; });
    c.addEventListener("mousedown", function () { Module.hoplaLastInput = 0; });
    window.addEventListener("blur", function () { now = {}; fresh = {}; });
    Module.hoplaTouchPoll = function (buf, max) {
        var r = c.getBoundingClientRect(), sx = r.width ? c.width / r.width : 1, sy = r.height ? c.height / r.height : 1;
        var all = {}, k, n = 0;
        for (k in fresh) all[k] = fresh[k];
        for (k in now) all[k] = now[k];
        fresh = {};
        for (k in all) {
            if (n >= max) break;
            HEAPF32[(buf >> 2) + n * 3] = (all[k][0] - r.left) * sx;
            HEAPF32[(buf >> 2) + n * 3 + 1] = (all[k][1] - r.top) * sy;
            HEAPF32[(buf >> 2) + n * 3 + 2] = +k;
            n++;
        }
        return n;
    };
    var probe = document.createElement("div"), safe = [0, 0, 0, 0], safeAt = -1e9;
    probe.style.cssText = "position:fixed;left:0;top:0;width:0;height:0;visibility:hidden;pointer-events:none;" +
        "padding:env(safe-area-inset-top) env(safe-area-inset-right) env(safe-area-inset-bottom) env(safe-area-inset-left)";
    document.body.appendChild(probe);
    Module.hoplaSafe = function (side) {
        var t = performance.now();
        if (t - safeAt > 500) {   // 毎フレーム調べると重いので 0.5 秒ごと
            safeAt = t;
            var cs = getComputedStyle(probe), k = c.width / (c.getBoundingClientRect().width || c.width || 1);
            safe = [cs.paddingLeft, cs.paddingTop, cs.paddingRight, cs.paddingBottom].map(function (v) { return (parseFloat(v) || 0) * k; });
        }
        return safe[side];
    };
});

static void webFrame(void) {
    if (!game_frame()) { game_end(); emscripten_cancel_main_loop(); }
}
#endif

int hopla_init_window(int w, int h, const char *title, unsigned int flags, int quiet) {
    SetConfigFlags(flags);
    InitWindow(w, h, title);
    if (IsWindowReady()) return 1;
    // 古いグラフィックや仮想マシンでは、ぼかし (MSAA) が使えずに窓を作れないことがある
    if (flags & FLAG_MSAA_4X_HINT) {
        SetConfigFlags(flags & ~FLAG_MSAA_4X_HINT);
        InitWindow(w, h, title);
        if (IsWindowReady()) return 1;
    }
    const char *m = T("画面を作れませんでした (OpenGL 3.3 が使えません)。グラフィックのドライバーを新しくするか、別のパソコンで試してください。リモートデスクトップや一部の仮想マシンでは動かないことがあります");
    if (quiet) fprintf(stderr, "%s\n", m);
    else plat_message_box("Hopla", m);
    return 0;
}

int run_game(const char *dir) {
    SetTraceLogLevel(LOG_WARNING);
    settings_load();
    i18n_init(g_set.lang);
    {   // 書き出したゲーム (exe の横に hopla_play.txt がある) か
        char mk[2100]; snprintf(mk, sizeof mk, "%shopla_play.txt", GetApplicationDirectory());
        exportedGame = FileExists(mk);
    }
#if defined(__EMSCRIPTEN__)
    exportedGame = 1;
    webSetup();
    // 画面いっぱいのキャンバス。ブラウザの窓の大きさが変わったら付いていく
    //   スマホの細かい画素 (devicePixelRatio) で描く: キャンバスの中身は 見た目の大きさ×倍率 (raylib に当てた変更、patch_raylib.cmake)
    SetConfigFlags(FLAG_WINDOW_RESIZABLE | FLAG_MSAA_4X_HINT);
    InitWindow(EM_ASM_INT({ return Math.round(window.innerWidth * Module.hoplaDpr); }), EM_ASM_INT({ return Math.round(window.innerHeight * Module.hoplaDpr); }), "Hopla");
    SetExitKey(KEY_NULL);
    InitAudioDevice();
    font_init(dir, 48, i18n_current());
    game_begin(dir, 0);
    emscripten_set_main_loop(webFrame, 0, 1);
    return 0;
#elif defined(__ANDROID__)
    exportedGame = 1;
    InitWindow(0, 0, "Hopla");   // 画面いっぱい
    SetExitKey(KEY_BACK);        // 戻るボタンで終わる
    InitAudioDevice();
    font_init(dir, 48, i18n_current());
    game_begin(dir, 0);
    while (game_frame()) { }
    game_end();
    font_free();
    CloseAudioDevice();
    CloseWindow();
    return 0;
#endif
    if (!hopla_init_window(800, 600, "Hopla", FLAG_WINDOW_HIDDEN | FLAG_VSYNC_HINT | FLAG_MSAA_4X_HINT, 0)) return 1;
    SetExitKey(KEY_NULL);
    InitAudioDevice();
    font_init(dir, 48, i18n_current());

    game_begin(dir, 0);
    ClearWindowState(FLAG_WINDOW_HIDDEN);
    while (game_frame()) { }
    game_end();

    font_free();
    CloseAudioDevice();
    CloseWindow();
    return 0;
}

// ------------------------------------------------------------
// 自動テスト (hopla --test <ゲームのフォルダ> <spec.lua>)
//   Claude などの AI が「動かしてみて、画面とエラーを確かめる」ための実行方法。
//   窓は出さず、決まった秒数だけ 1/60 秒刻みで進めて、結果をファイルに書く。
//   spec.lua の例:
//     return { seconds = 3, out = "C:/tmp/hopla-test",
//              input = { { at = 0.5, key = "left", hold = 0.2 }, { at = 1, x = 300, y = 200 } },
//              shots = { 1, 2.5 }, probe = "return find('Player').x",
//              speed = 8,   -- 8 フレームに 1 回だけ描いて速く進める (ゲームの時間と update はそのまま)
//              bot = function(t, frame) if t > 1 then bot_key("right") end end }   -- 毎フレーム update の前に呼ぶ
//   bot はゲームの中で動くので、find や自分のグローバル変数が使える (spec の local 変数は使えない)。
//   文字 (Lua のコード) でも書ける: bot = "bot_key('space')"。中では bot_key(名前) と bot_mouse(x, y [, 押す]) が使える
//   out のフォルダに log.txt (print) / error.txt / state.txt (オブジェクト) / probe.txt / shot1.png... (screen_effect をかけたあとの画面) / done.txt
// ------------------------------------------------------------
#define TK_MAX 4096   // input の数の上限 (前は 128)
#define TK_MAX_SECONDS 1800   // 動かす長さの上限 (前は 120 秒)
typedef struct { double t0, t1; int key; int button; float x, y; } TkEvent;
static TkEvent tkEv[TK_MAX]; static int tkCount = 0;
static bool tkNow[512], tkPrev[512];
static bool tmNow[3], tmPrev[3]; static float tmX = 0, tmY = 0; static bool tmUsed = false;
static FILE *tkLogFile = NULL;

static bool tk_key(int k, int which) {
    if (!testMode || k < 0 || k >= 512) return false;
    if (which == 0) return tkNow[k];
    if (which == 1) return tkNow[k] && !tkPrev[k];
    return !tkNow[k] && tkPrev[k];
}

static bool tk_mouse(int button, int which, float *mx, float *my) {
    if (!testMode || !tmUsed) return false;
    if (button < 0) { *mx = tmX; *my = tmY; return true; }
    if (button > 2) return false;
    if (which == 1) return tmNow[button];
    return tmNow[button] && !tmPrev[button];
}

static void tk_log(const char *s) { if (testMode && tkLogFile) { fprintf(tkLogFile, "[%.2f] %s\n", testClock, s); fflush(tkLogFile); } }

static const char *tkPath(const char *name) {
    static char buf[1200]; snprintf(buf, sizeof buf, "%s/%s", tkOut, name); return buf;
}

static void tk_error(const char *msg) {
    if (!testMode) return;
    FILE *f = fopen(tkPath("error.txt"), "wb");
    if (f) { fprintf(f, "%s", msg); fclose(f); }
}

static void tkInputUpdate(void) {
    memcpy(tkPrev, tkNow, sizeof tkNow); memset(tkNow, 0, sizeof tkNow);
    memcpy(tmPrev, tmNow, sizeof tmNow); memset(tmNow, 0, sizeof tmNow);
    for (int i = 0; i < tkCount; i++) {
        TkEvent *e = &tkEv[i];
        if (testClock + 1e-6 < e->t0) continue;
        if (e->button >= 0) { tmX = e->x; tmY = e->y; tmUsed = true; }   // 位置は離した後も残す
        if (testClock + 1e-6 >= e->t1) continue;
        if (e->key >= 0 && e->key < 512) tkNow[e->key] = true;
        if (e->button >= 0 && e->button < 3) tmNow[e->button] = true;
    }
}

static double tkShots[16]; static int tkShotCount = 0;
static int tkSpeed = 1;
static char *tkBot = NULL; static size_t tkBotLen = 0; static int tkBotIsCode = 0;   // bot (バイトコードか Lua の文字)
static int tkBotWriter(lua_State *l, const void *p, size_t sz, void *ud) {
    (void)l; (void)ud;
    char *b = realloc(tkBot, tkBotLen + sz + 1);
    if (!b) return 1;
    memcpy(b + tkBotLen, p, sz); tkBot = b; tkBotLen += sz; tkBot[tkBotLen] = 0;
    return 0;
}
static int tkDumpBot(lua_State *l) {
    free(tkBot); tkBot = NULL; tkBotLen = 0; tkBotIsCode = 0;
    lua_dump(l, tkBotWriter, NULL, 0);
    return 0;
}
// bot_key("left") : このフレームだけ そのキーを押している
static int l_bot_key(lua_State *l) {
    int k = keyFromName(l, luaL_checkstring(l, 1));
    if (k >= 0 && k < 512) tkNow[k] = true;
    return 0;
}
// bot_mouse(x, y [, 押す]) : マウスをその場所へ (押す が true なら左ボタンを押している)
static int l_bot_mouse(lua_State *l) {
    tmX = (float)luaL_checknumber(l, 1); tmY = (float)luaL_checknumber(l, 2); tmUsed = true;
    if (lua_toboolean(l, 3)) tmNow[0] = true;
    return 0;
}
// 毎フレーム update の前に bot を呼ぶ (エラーはゲームのエラーと同じに扱う)
static void tkRunBot(double t, int frame) {
    if (!tkBot || !L || hasError) return;
    lua_getglobal(L, "__tk_bot");
    if (!lua_isfunction(L, -1)) {
        lua_pop(L, 1);
        lua_register(L, "bot_key", l_bot_key); lua_register(L, "bot_mouse", l_bot_mouse);
        int st;
        if (tkBotIsCode) {   // 文字のコード: function(t, frame) ... end として包む
            size_t n = tkBotLen + 64; char *w = malloc(n);
            snprintf(w, n, "local t, frame = ...\n%s", tkBot);
            st = luaL_loadbufferx(L, w, strlen(w), "=bot", "t");
            free(w);
        } else st = luaL_loadbufferx(L, tkBot, tkBotLen, "=bot", "b");
        if (st != LUA_OK) { setError(lua_tostring(L, -1)); lua_settop(L, 0); return; }
        lua_pushglobaltable(L);
        if (!lua_setupvalue(L, -2, 1)) lua_pop(L, 1);   // _ENV をゲームのグローバルに
        lua_pushvalue(L, -1); lua_setglobal(L, "__tk_bot");
    }
    lua_pushnumber(L, t); lua_pushinteger(L, frame);
    lua_pushcfunction(L, traceback); lua_insert(L, -4);
    int base = lua_gettop(L) - 3;
    watchBegin(5);
    int st = lua_pcall(L, 2, 0, base);
    watchEnd();
    if (st != LUA_OK) setError(lua_tostring(L, -1));
    lua_settop(L, 0);
}
static double tkSeconds = 3;
static char tkProbe[8192];

static double tkNum(lua_State *l, int idx, const char *k, double def) {
    lua_getfield(l, idx, k); double v = lua_isnumber(l, -1) ? lua_tonumber(l, -1) : def; lua_pop(l, 1); return v;
}

// spec のテーブルを読む (知らないキー名などは Lua のエラーにする)
static int tkParse(lua_State *l) {
    luaL_checktype(l, 1, LUA_TTABLE);
    tkSeconds = tkNum(l, 1, "seconds", 3);
    if (tkSeconds < 0.05) tkSeconds = 0.05; if (tkSeconds > TK_MAX_SECONDS) tkSeconds = TK_MAX_SECONDS;
    tkSpeed = (int)tkNum(l, 1, "speed", 1); if (tkSpeed < 1) tkSpeed = 1; if (tkSpeed > 64) tkSpeed = 64;
    tkBotLen = 0;
    lua_getfield(l, 1, "bot");
    if (lua_isfunction(l, -1)) {   // 関数はバイトコードにしてゲームの中で読み直す (upvalue は _ENV だけ使える)
        lua_pushcfunction(l, tkDumpBot); lua_insert(l, -2); lua_call(l, 1, 0);
    } else if (lua_isstring(l, -1)) {
        size_t n; const char *src = lua_tolstring(l, -1, &n);
        char *b = malloc(n + 1); memcpy(b, src, n + 1); free(tkBot); tkBot = b; tkBotLen = n; tkBotIsCode = 1;
        lua_pop(l, 1);
    } else if (!lua_isnil(l, -1)) luaL_error(l, "bot must be a function or Lua code (a string)");
    else lua_pop(l, 1);
    lua_getfield(l, 1, "out"); snprintf(tkOut, sizeof tkOut, "%s", luaL_checkstring(l, -1)); lua_pop(l, 1);
    lua_getfield(l, 1, "probe"); snprintf(tkProbe, sizeof tkProbe, "%s", lua_isstring(l, -1) ? lua_tostring(l, -1) : ""); lua_pop(l, 1);
    lua_getfield(l, 1, "input");
    if (lua_istable(l, -1)) {
        int n = (int)luaL_len(l, -1);
        for (int i = 1; i <= n && tkCount < TK_MAX; i++) {
            lua_rawgeti(l, -1, i);
            if (lua_istable(l, -1)) {
                TkEvent e = { 0 };
                e.t0 = tkNum(l, -1, "at", 0);
                e.t1 = e.t0 + tkNum(l, -1, "hold", 0.1);
                e.key = -1; e.button = -1;
                lua_getfield(l, -1, "key");
                if (lua_isstring(l, -1)) e.key = keyFromName(l, lua_tostring(l, -1));
                lua_pop(l, 1);
                lua_getfield(l, -1, "x");
                if (lua_isnumber(l, -1)) {
                    e.x = (float)lua_tonumber(l, -1); e.y = (float)tkNum(l, -2, "y", 0);
                    lua_getfield(l, -2, "button"); e.button = mouseFromName(l, lua_gettop(l)); lua_pop(l, 1);
                }
                lua_pop(l, 1);
                tkEv[tkCount++] = e;
            }
            lua_pop(l, 1);
        }
    }
    lua_pop(l, 1);
    lua_getfield(l, 1, "shots");
    if (lua_istable(l, -1)) {
        int n = (int)luaL_len(l, -1);
        for (int i = 1; i <= n && tkShotCount < 15; i++) { lua_rawgeti(l, -1, i); tkShots[tkShotCount++] = lua_tonumber(l, -1); lua_pop(l, 1); }
    }
    lua_pop(l, 1);
    return 0;
}

static void tkWrite(const char *name, const char *text) {
    FILE *f = fopen(tkPath(name), "wb");
    if (f) { fputs(text ? text : "", f); fclose(f); }
}

static void tkShot(int n) {
    // 画面に出るのと同じ絵を撮る: shockwave の歪みと screen_effect (crt・ぼかしなど) をかけたあと
    Image img;
    Texture2D shown = hasError ? gameRT.texture : fx_apply_waves(gameRT.texture, gw, gh);
    RenderTexture2D rt = LoadRenderTexture(gw, gh);
    if (rt.id) {
        BeginTextureMode(rt);
        ClearBackground(BLACK);
        bool post = !hasError && fx_post_begin(gw, gh);
        DrawTexturePro(shown, (Rectangle){ 0, 0, (float)gw, (float)-gh }, (Rectangle){ 0, 0, (float)gw, (float)gh }, (Vector2){ 0, 0 }, 0, WHITE);
        if (post) fx_post_end();
        EndTextureMode();
        img = LoadImageFromTexture(rt.texture);
        UnloadRenderTexture(rt);
    } else img = LoadImageFromTexture(gameRT.texture);
    ImageFlipVertical(&img);
    char name[32]; snprintf(name, sizeof name, "shot%d.png", n);
    ExportImage(img, tkPath(name));
    UnloadImage(img);
}

// 終わった時のオブジェクトの様子と probe の結果 (Lua で文字にする)
static const char *TK_DUMP =
    "local function ser(v, d)\n"
    "  d = d or 0\n"
    "  if type(v) == 'string' then return string.format('%q', v) end\n"
    "  if type(v) == 'number' then return (math.type(v) == 'integer' or v ~= math.floor(v)) and tostring(v) or string.format('%d', v) end\n"
    "  if type(v) ~= 'table' then return tostring(v) end\n"
    "  if d >= 3 then return '{...}' end\n"
    "  local parts, n = {}, 0\n"
    "  for k, x in pairs(v) do\n"
    "    if not (type(k) == 'string' and k:sub(1, 2) == '__') and type(x) ~= 'function' then\n"
    "      n = n + 1; if n > 40 then parts[#parts + 1] = '...'; break end\n"
    "      parts[#parts + 1] = (type(k) == 'string' and k or '[' .. tostring(k) .. ']') .. '=' .. ser(x, d + 1)\n"
    "    end\n"
    "  end\n"
    "  return '{' .. table.concat(parts, ', ') .. '}'\n"
    "end\n"
    "__tk_ser = ser\n"
    "local out = { 'scene: ' .. tostring(current_scene and current_scene()) }\n"
    "local keys = { 'type', 'x', 'y', 'w', 'h', 'visible', 'text', 'color', 'image', 'rotation', 'scale', 'alpha', 'z' }\n"
    "local list = objects or {}\n"
    "out[#out + 1] = 'objects: ' .. #list\n"
    "for i, o in ipairs(list) do\n"
    "  if i > 300 then out[#out + 1] = '...'; break end\n"
    "  if not o.__removed then\n"
    "    local p = {}\n"
    "    for _, k in ipairs(keys) do local v = rawget(o, k); if v ~= nil then\n"
    "      if type(v) == 'number' then v = (v == math.floor(v)) and string.format('%d', v) or string.format('%.1f', v)\n"
    "      elseif type(v) == 'string' then v = string.format('%q', v) else v = tostring(v) end\n"
    "      p[#p + 1] = k .. '=' .. v end end\n"
    "    out[#out + 1] = string.format('%d. %s  %s', i, tostring(o.name), table.concat(p, ' '))\n"
    "  end\n"
    "end\n"
    "return table.concat(out, '\\n')\n";

int run_game_test(const char *dir, const char *specPath) {
    SetTraceLogLevel(LOG_ERROR);
    settings_load();
    i18n_init(g_set.lang);
    lua_State *sl = luaL_newstate();
    luaL_openlibs(sl);
    int ok = luaL_dofile(sl, specPath) == LUA_OK;
    if (ok) { lua_pushcfunction(sl, tkParse); lua_insert(sl, -2); ok = lua_pcall(sl, 1, 0, 0) == LUA_OK; }
    if (!ok) {
        fprintf(stderr, "hopla --test: %s\n", lua_tostring(sl, -1));
        if (tkOut[0]) tkWrite("error.txt", lua_tostring(sl, -1));
        lua_close(sl);
        return 2;
    }
    lua_close(sl);
    MakeDirectory(tkOut);
    const char *old[] = { "log.txt", "error.txt", "state.txt", "probe.txt", "done.txt" };
    for (int i = 0; i < 5; i++) remove(tkPath(old[i]));
    for (int i = 1; i <= 16; i++) { char n[32]; snprintf(n, sizeof n, "shot%d.png", i); remove(tkPath(n)); }
    if (DirectoryExists(tkPath("saves"))) {   // 前のテストのセーブを消す
        FilePathList fl = LoadDirectoryFiles(tkPath("saves"));
        for (unsigned i = 0; i < fl.count; i++) remove(fl.paths[i]);
        UnloadDirectoryFiles(fl);
    }
    tkLogFile = fopen(tkPath("log.txt"), "wb");
    testMode = 1; testClock = 0;

    if (!hopla_init_window(800, 600, "Hopla test", FLAG_WINDOW_HIDDEN | FLAG_MSAA_4X_HINT, 1)) { if (tkLogFile) fclose(tkLogFile); return 3; }
    SetExitKey(KEY_NULL);
    font_init(dir, 48, i18n_current());
    game_begin(dir, 0);
    SetTargetFPS(0);

    int frames = (int)(tkSeconds * 60 + 0.5), shotN = 0, quitEarly = 0;
    bool shotDone[16] = { 0 };
    for (int f = 0; f < frames; f++) {
        testClock = f / 60.0;
        tkInputUpdate();
        tkRunBot(testClock, f);
        // speed: N フレームに 1 回だけ描く (画面写真を撮るフレームと最後のフレームは必ず描く)
        bool shotSoon = f == frames - 1;
        for (int s2 = 0; s2 < tkShotCount; s2++) if (!shotDone[s2] && testClock + 1.0 / 60 >= tkShots[s2] - 1e-6) shotSoon = true;
        tkSkipDraw = tkSpeed > 1 && !shotSoon && (f % tkSpeed) != 0;
        if (!game_frame()) { quitEarly = 1; break; }
        for (int s = 0; s < tkShotCount; s++)
            if (!shotDone[s] && testClock + 1.0 / 60 >= tkShots[s] - 1e-6) { shotDone[s] = true; tkShot(++shotN); }
    }
    tkShot(++shotN);
    testClock += 1.0 / 60;

    // 終わった時の様子
    if (L) {
        lua_settop(L, 0);
        if (luaL_dostring(L, TK_DUMP) == LUA_OK) tkWrite("state.txt", lua_tostring(L, -1));
        else tkWrite("state.txt", lua_tostring(L, -1));
        lua_settop(L, 0);
        if (tkProbe[0]) {
            lua_getglobal(L, "__tk_ser");
            int st = luaL_loadbufferx(L, tkProbe, strlen(tkProbe), "=probe", "t");
            if (st == LUA_OK) st = lua_pcall(L, 0, 1, 0);
            if (st == LUA_OK && lua_isfunction(L, 1)) { lua_pcall(L, 1, 1, 0); tkWrite("probe.txt", lua_tostring(L, -1)); }
            else tkWrite("probe.txt", TextFormat("probe error: %s", lua_tostring(L, -1)));
            lua_settop(L, 0);
        }
    }
    tkWrite("done.txt", TextFormat("frames=%d seconds=%.2f shots=%d quit=%d error=%d", (int)(testClock * 60 + 0.5), testClock, shotN, quitEarly, hasError));
    if (tkLogFile) { fclose(tkLogFile); tkLogFile = NULL; }
    tkSkipDraw = false;
    free(tkBot); tkBot = NULL; tkBotLen = 0;
    game_end();
    font_free();
    CloseWindow();
    return 0;
}
