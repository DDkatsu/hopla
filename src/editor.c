// Hopla エディタ
// シーンにオブジェクトを並べて、インスペクターで調整し、▶ でゲームを実行する。
// 配色: ホワイト + シアン (DIC 180 ≒ #0092B8)

#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>
#include <math.h>
#include <ctype.h>
#include <stdbool.h>
#include <stdarg.h>
#ifndef _WIN32
#include <sys/stat.h>
#endif

#include "raylib.h"
#include "textfile.h"
#include "lua.h"
#include "lauxlib.h"
#include "lualib.h"
#include "font.h"
#include "platform.h"
#include "editor.h"
#include "runtime.h"
#include "codeedit.h"
#include "i18n.h"
#include "settings.h"
#include "update.h"
#include "errhelp.h"
#include "apidoc.h"
#include "apk.h"
#include "help.h"
#include "rlgl.h"
#include "icon_pixels.h"

// ---- Hopla のアイコン (16x16 のドット絵。にじまないよう最近傍で拡大する) ----
static Texture2D logoTex;
static Image logoImage(int scale) {
    Image img = { .data = (void *)HOPLA_ICON16, .width = 16, .height = 16, .mipmaps = 1,
                  .format = PIXELFORMAT_UNCOMPRESSED_R8G8B8A8 };
    Image c = ImageCopy(img);
    if (scale > 1) ImageResizeNN(&c, 16 * scale, 16 * scale);
    return c;
}
static void logoInit(void) {
    Image icon = logoImage(4);           // 窓とタスクバー用 64x64
    SetWindowIcon(icon);
    UnloadImage(icon);
    Image t = logoImage(1);
    logoTex = LoadTextureFromImage(t);   // 描くときに拡大。フィルタは POINT のまま
    SetTextureFilter(logoTex, TEXTURE_FILTER_POINT);
    UnloadImage(t);
}
// size は 16 の倍数だとドットが揃ってきれい
static void drawLogo(float x, float y, float size) {
    DrawTexturePro(logoTex, (Rectangle){ 0, 0, 16, 16 }, (Rectangle){ floorf(x), floorf(y), size, size },
                   (Vector2){ 0, 0 }, 0, WHITE);
}

// 部品の番号: 各関数の先頭で ID_BASE を決め、その中で ID(n) を使う
#define ID_BASE const int idBase = __LINE__ * 1000
#define ID(n) (idBase + (n))

// ============================================================
// 色
// ============================================================
static const Color C_CYAN       = { 0x00, 0x92, 0xB8, 255 };  // DIC 180
static const Color C_CYAN_DARK  = { 0x00, 0x76, 0x96, 255 };
static const Color C_CYAN_MID   = { 0x9F, 0xD8, 0xE8, 255 };
static const Color C_CYAN_LIGHT = { 0xE4, 0xF5, 0xFA, 255 };
static const Color C_WHITE      = { 255, 255, 255, 255 };
static const Color C_PANEL      = { 0xF7, 0xFB, 0xFC, 255 };
static const Color C_BORDER     = { 0xD3, 0xE4, 0xE9, 255 };
static const Color C_TEXT       = { 0x1F, 0x2D, 0x33, 255 };
static const Color C_SUB        = { 0x6B, 0x80, 0x88, 255 };
static const Color C_DANGER     = { 0xE0, 0x4F, 0x5F, 255 };
static const Color C_VIEWBG     = { 0xEC, 0xF3, 0xF5, 255 };
static const Color C_GRID       = { 0xDA, 0xE7, 0xEB, 255 };

static const Color PALETTE[] = {
    {255,255,255,255}, {31,45,51,255}, {0,146,184,255}, {102,191,255,255},
    {230,41,55,255}, {255,161,0,255}, {253,224,40,255}, {0,200,80,255},
    {160,80,220,255}, {255,109,194,255}, {130,130,130,255}, {127,106,79,255},
};

// ============================================================
// データ
// ============================================================
typedef enum { OT_RECT, OT_CIRCLE, OT_TEXT, OT_IMAGE } ObjType;
static const char *TYPE_KEYS[] = { "rect", "circle", "text", "image" };
static const char *BODY_KEYS[] = { "", "dynamic", "static", "kinematic" };
static const char *TYPE_NAMES[] = { "四角", "丸", "文字", "画像" };

typedef struct {
    char name[128];
    ObjType type;
    float x, y, w, h, rot;
    Color color;
    char image[256];
    char text[4096];                     // セリフなど長い文もそのまま持つ
    float size;
    char script[256];
    char group[128];                     // グループ (find_group 用)。表で書かれていた時は extra のまま
    bool visible, flip;
    bool draggable, shadow, hasBorder;   // マウスでドラッグできる / 影 / ふち
    bool ui; float light;                // 一番手前に表示 (UI) / 光の半径 (0 で光らない)
    int body; float bounce;              // 物理 0 なし 1 dynamic 2 static 3 kinematic / はね (0〜1)
    Color border; float borderW;
    char extra[4096];                    // インスペクターに無い項目 (solid・z・frame_w など) をそのまま残す ", z = 3, solid = true"
    unsigned fitHash; float fitSize;     // 文字の物: 最後に w・h を文字に合わせた時の文字と大きさ (変わった時だけ合わせ直す)
} Obj;

typedef struct {
    char title[128];
    int width, height;
    Color bg;
    char start[64];
    int touchPad;   // 0 自動 1 いつも 2 出さない
    char icon[256]; // 書き出したゲームのアイコン (images/… 空なら images/icon.png、それも無ければ Hopla のアイコン)
} Project;

static char projDir[1024] = "";
static Project proj;
// project.lua の font_pixel・font_base (ゲームの runtime の pixelFor・baseFor と同じ読み方。シーンの文字もゲームと同じ字で描く)
// 数で書くと font.ttf だけ、{ ["fonts/Tile.ttf"] = 16 } のように表で書くとファイルごと
#define ED_MAX_FPX 16
typedef struct { int def, count; char path[ED_MAX_FPX][256]; int val[ED_MAX_FPX]; } EdFontMap;
static EdFontMap projFpx, projFbase;
static int edMapFor(const EdFontMap *m, const char *rel) {
    for (int i = 0; i < m->count; i++) if (strcmp(m->path[i], rel) == 0) return m->val[i];
    return (strcmp(rel, "font.ttf") == 0 || strcmp(rel, "font.otf") == 0) ? m->def : 0;
}
static int projPixelFor(const char *rel) { return edMapFor(&projFpx, rel); }
static int projBaseFor(const char *rel) { return edMapFor(&projFbase, rel); }
// プロジェクトの font.ttf (シーンの文字のいつもの字) の分
static int projGameFont(const EdFontMap *m) { int v = edMapFor(m, "font.ttf"); return v ? v : edMapFor(m, "font.otf"); }
static void readEdFontMap(lua_State *l, const char *key, EdFontMap *m) {
    m->def = 0; m->count = 0;
    lua_getfield(l, -1, key);
    if (lua_isnumber(l, -1)) m->def = (int)lua_tonumber(l, -1);
    else if (lua_istable(l, -1)) {
        lua_pushnil(l);
        while (lua_next(l, -2)) {
            if (lua_type(l, -2) == LUA_TSTRING && lua_isnumber(l, -1) && m->count < ED_MAX_FPX) {
                int v = (int)lua_tonumber(l, -1);
                snprintf(m->path[m->count], sizeof m->path[0], "%s", lua_tostring(l, -2));
                m->val[m->count++] = (v < 0 || v > 256) ? 0 : v;
            }
            lua_pop(l, 1);
        }
    }
    lua_pop(l, 1);
    if (m->def < 0 || m->def > 256) m->def = 0;
}
static char *projExtra = NULL;   // project.lua の、エディタが扱わない項目 (online_server など) を "  key = 値,\n" の形で残す
// 書きまちがいで読めなかったファイルは、空の内容で上書きしないよう保存を止める (直したら自動で読み直す)
static bool projBroken = false, sceneBroken = false;
static long projBrokenT = 0, sceneBrokenT = 0; static double brokenCheckT = 0;
static char sceneBrokenMsg[512] = "";   // 保存を止めている理由 (書きまちがい / 長すぎる項目)
static void showError(const char *msg, bool fromRun, bool precheck);
static char sceneName[64] = "main";
static Obj *objs = NULL; static int objCount = 0, objCap = 0;
static int sel = -1;
static bool dirty = false;

static char **sceneList = NULL; static int sceneCount = 0;
static char **imageList = NULL; static int imageCount = 0;
static char **soundList = NULL; static int soundCount = 0;
static char **fontList = NULL; static int fontCount = 0;   // fonts/ の .ttf・.otf (文字の物のフォント欄)
static char **scriptList = NULL; static int scriptCount = 0;

// 画像キャッシュ
typedef struct { char path[256]; Texture2D tex; long mtime; double checked; } ETex;
static ETex *etex = NULL; static int etexCount = 0, etexCap = 0;

// 元に戻す
#define UNDO_MAX 80
static char *undoStack[UNDO_MAX]; static int undoCount = 0;
static char *redoStack[UNDO_MAX]; static int redoCount = 0;
// それぞれの時点のゲームの設定 (題名・画面の大きさなど)。設定の変更も「元に戻す」で戻せるように
static Project undoProj[UNDO_MAX], redoProj[UNDO_MAX];
static Project projPrev;               // 最後に元に戻す記録をとった時の設定 (設定を変えた直後に、変える前の値として使う)
static bool lastUndoIsProj = false; static double lastProjEdit = -100;

// 画面
static Rectangle viewRect;
static Camera2D cam;
static bool snapOn = true;
#define GRID (g_set.grid)
static float scrW = 1280, scrH = 780;   // 論理座標での画面の大きさ

// メッセージ
static char statusMsg[512] = ""; static double statusTime = -10;
static const char *hintText = "";

// ============================================================
// 小物
// ============================================================
static void setStatus(const char *m) { snprintf(statusMsg, sizeof statusMsg, "%s", m); statusTime = GetTime(); }

static const char *pj(const char *rel) {
    static char buf[4][2048]; static int k = 0;
    k = (k + 1) & 3;
    snprintf(buf[k], sizeof buf[k], "%s/%s", projDir, rel);
    return buf[k];
}

static void openCode(const char *rel) {
    if (!rel || !rel[0]) return;
    code_open(pj(rel), GetFileName(rel));
}

// 同じオブジェクトをすばやく2回押したら true (ダブルクリック)
static bool dblClickOn(int i) {
    static double t = -10; static int last = -1;
    bool d = (i == last && GetTime() - t < 0.4);
    t = d ? -10 : GetTime(); last = i;
    return d;
}
// オブジェクトのスクリプトを開く (無ければ付け方を知らせる)
static void openObjScript(int i) {
    if (i < 0) return;
    if (objs[i].script[0]) openCode(objs[i].script);
    else setStatus(T("スクリプトが付いていません。右の「スクリプト」の「新しく作る」で付けられます"));
}

static void freeList(char ***list, int *count) {
    for (int i = 0; i < *count; i++) free((*list)[i]);
    free(*list); *list = NULL; *count = 0;
}

static int cmpStr(const void *a, const void *b) { return strcmp(*(char * const *)a, *(char * const *)b); }

// フォルダ内の拡張子に合うファイルを「フォルダ/名前」で集める
static void scanFolder(const char *sub, const char *exts, char ***list, int *count, bool stripForScenes) {
    freeList(list, count);
    if (!DirectoryExists(pj(sub))) return;
    FilePathList fl = LoadDirectoryFilesEx(pj(sub), exts, false);
    *list = calloc(fl.count + 1, sizeof(char *));
    for (unsigned i = 0; i < fl.count; i++) {
        if (!IsPathFile(fl.paths[i])) continue;
        char tmp[512];
        if (stripForScenes) snprintf(tmp, sizeof tmp, "%s", GetFileNameWithoutExt(fl.paths[i]));
        else snprintf(tmp, sizeof tmp, "%s/%s", sub, GetFileName(fl.paths[i]));
        (*list)[(*count)++] = strdup(tmp);
    }
    UnloadDirectoryFiles(fl);
    qsort(*list, *count, sizeof(char *), cmpStr);
}

static void scanAssets(void) {
    scanFolder("scenes", ".lua", &sceneList, &sceneCount, true);
    scanFolder("images", ".png;.jpg;.jpeg;.bmp", &imageList, &imageCount, false);
    scanFolder("sounds", ".wav;.ogg;.mp3", &soundList, &soundCount, false);
    scanFolder("scripts", ".lua", &scriptList, &scriptCount, false);
    scanFolder("fonts", ".ttf;.otf", &fontList, &fontCount, false);
}

// 小さな絵 (ドット絵) は、ゲームと同じく拡大してもぼやけないように。大きな写真は縮めた時にきれいなように
static int texFilterFor(Texture2D t) { return (t.width <= 256 && t.height <= 256) ? TEXTURE_FILTER_POINT : TEXTURE_FILTER_BILINEAR; }
static Texture2D *getTex(const char *rel) {
    if (!rel || !rel[0]) return NULL;
    const char *full = pj(rel);
    for (int i = 0; i < etexCount; i++) {
        if (strcmp(etex[i].path, rel) == 0) {
            // ほかのアプリで描き直した画像は読み直す。ただし毎フレーム物ごとにファイルを調べると重い
            // (画像の物 300 個で 1 秒に約 1 万 3 千回。Windows ではさらに遅い) ので、確かめるのは 1 秒に 1 回
            double now = GetTime();
            if (now - etex[i].checked < 1.0) return etex[i].tex.id ? &etex[i].tex : NULL;
            etex[i].checked = now;
            if (FileExists(full) && GetFileModTime(full) != etex[i].mtime) {
                UnloadTexture(etex[i].tex);
                etex[i].tex = LoadTexture(full);
                etex[i].mtime = GetFileModTime(full);
                SetTextureFilter(etex[i].tex, texFilterFor(etex[i].tex));
            }
            return etex[i].tex.id ? &etex[i].tex : NULL;
        }
    }
    if (!FileExists(full)) return NULL;
    if (etexCount == etexCap) { etexCap = etexCap ? etexCap * 2 : 32; etex = realloc(etex, sizeof(ETex) * etexCap); }
    ETex *e = &etex[etexCount++];
    snprintf(e->path, sizeof e->path, "%s", rel);
    e->tex = LoadTexture(full);
    e->mtime = GetFileModTime(full);
    e->checked = GetTime();
    SetTextureFilter(e->tex, texFilterFor(e->tex));
    return e->tex.id ? &e->tex : NULL;
}

static void unloadTexCache(void) {
    for (int i = 0; i < etexCount; i++) UnloadTexture(etex[i].tex);
    etexCount = 0;
}

static void colorToHex(Color c, char *out, size_t n) {
    if (c.a == 255) snprintf(out, n, "#%02X%02X%02X", c.r, c.g, c.b);
    else snprintf(out, n, "#%02X%02X%02X%02X", c.r, c.g, c.b, c.a);
}

static int hexv(char c) {
    if (c >= '0' && c <= '9') return c - '0';
    c = (char)tolower((unsigned char)c);
    if (c >= 'a' && c <= 'f') return c - 'a' + 10;
    return -1;
}

static bool hexToColor(const char *s, Color *out) {
    if (!s || s[0] != '#') return false;
    size_t n = strlen(s + 1);
    if (n != 6 && n != 8) return false;
    unsigned char v[4] = { 0, 0, 0, 255 };
    for (size_t i = 0; i < n / 2; i++) {
        int a = hexv(s[1 + i * 2]), b = hexv(s[2 + i * 2]);
        if (a < 0 || b < 0) return false;
        v[i] = (unsigned char)(a * 16 + b);
    }
    *out = (Color){ v[0], v[1], v[2], v[3] };
    return true;
}

// ============================================================
// 保存・読み込み
// ============================================================
typedef struct { char *buf; size_t len, cap; } SB;
static void sbAdd(SB *b, const char *fmt, ...) {
    va_list ap; char tmp[2048];
    va_start(ap, fmt); int n = vsnprintf(tmp, sizeof tmp, fmt, ap); va_end(ap);
    if (n < 0) return;
    if ((size_t)n >= sizeof tmp) n = sizeof tmp - 1;
    if (b->len + n + 1 > b->cap) { b->cap = (b->len + n + 1) * 2; b->buf = realloc(b->buf, b->cap); }
    memcpy(b->buf + b->len, tmp, n); b->len += n; b->buf[b->len] = 0;
}
// Lua の "..." の形で書く。改行 (\r も) やほかの制御文字をそのまま書くと、そのファイルが読めなくなるので \ で書く
static void sbStrN(SB *b, const char *s, size_t n) {
    sbAdd(b, "\"");
    for (size_t i = 0; i < n; i++) {
        unsigned char c = (unsigned char)s[i];
        if (c == '"') sbAdd(b, "\\\"");
        else if (c == '\\') sbAdd(b, "\\\\");
        else if (c == '\n') sbAdd(b, "\\n");
        else if (c == '\r') sbAdd(b, "\\r");
        else if (c == '\t') sbAdd(b, "\\t");
        else if (c < 32 || c == 127) sbAdd(b, "\\%03d", c);   // 3 けたにして、後ろの数字とつながらないように
        else sbAdd(b, "%c", c);
    }
    sbAdd(b, "\"");
}
static void sbStr(SB *b, const char *s) { sbStrN(b, s, strlen(s)); }

static char sceneExtra[8192] = "";    // シーンの表の objects 以外の項目 (手で書いた music = ... など)
static char sceneHeader[2048] = "";   // シーンのファイルの先頭に手で書いたコメント (保存しても残す)
static char projHeader[2048] = "";    // project.lua の先頭に手で書いたコメント (保存しても残す)
// ファイルの先頭の -- コメントを out に集める (エディタが書く mine の1行は除く)
static void readHeader(const char *t, char *out, size_t cap, const char *mineLine) {
    out[0] = 0; size_t w = 0; size_t ml = strlen(mineLine);
    const char *p = t;
    if ((unsigned char)p[0] == 0xEF && (unsigned char)p[1] == 0xBB && (unsigned char)p[2] == 0xBF) p += 3;
    while (*p) {
        const char *e = strchr(p, '\n'); size_t L = e ? (size_t)(e - p) : strlen(p);
        const char *q = p; while (q < p + L && (*q == ' ' || *q == '\t' || *q == '\r')) q++;
        if (q == p + L) { p += L + (e ? 1 : 0); continue; }   // 空の行はとばす
        if (q[0] != '-' || q[1] != '-') break;                 // コメントでない行 (return {) で終わり
        if (q[2] == '[') break;                                 // --[[ ]] の長いコメントは扱わない
        size_t LL = L; while (LL > 0 && p[LL - 1] == '\r') LL--;
        bool mine = (LL == ml && strncmp(p, mineLine, ml) == 0);
        if (!mine && w + LL + 2 < cap) { memcpy(out + w, p, LL); w += LL; out[w++] = '\n'; out[w] = 0; }
        p += L + (e ? 1 : 0);
    }
}
static void readSceneHeader(const char *t) { readHeader(t, sceneHeader, sizeof sceneHeader, "-- Hopla scene"); }

static char *serializeScene(void) {
    SB b = { 0 };
    if (sceneHeader[0]) sbAdd(&b, "%s", sceneHeader);
    sbAdd(&b, "-- Hopla scene\nreturn {\n");
    if (sceneExtra[0]) sbAdd(&b, "%s", sceneExtra);
    sbAdd(&b, "  objects = {\n");
    for (int i = 0; i < objCount; i++) {
        Obj *o = &objs[i]; char hex[16];
        colorToHex(o->color, hex, sizeof hex);
        sbAdd(&b, "    { name = "); sbStr(&b, o->name);
        sbAdd(&b, ", type = \"%s\", x = %g, y = %g, w = %g, h = %g", TYPE_KEYS[o->type], o->x, o->y, o->w, o->h);
        if (o->type == OT_RECT || o->type == OT_IMAGE) sbAdd(&b, ", rotation = %g", o->rot);
        sbAdd(&b, ", color = \"%s\"", hex);
        if (o->type == OT_TEXT) { sbAdd(&b, ", text = "); sbStr(&b, o->text); sbAdd(&b, ", size = %g", o->size); }
        if (o->type == OT_IMAGE) { sbAdd(&b, ", image = "); sbStr(&b, o->image); sbAdd(&b, ", flip = %s", o->flip ? "true" : "false"); }
        if (o->script[0]) { sbAdd(&b, ", script = "); sbStr(&b, o->script); }
        if (o->group[0] && !strstr(o->extra, ", group = ")) { sbAdd(&b, ", group = "); sbStr(&b, o->group); }
        if (o->draggable) sbAdd(&b, ", draggable = true");
        if (o->ui) sbAdd(&b, ", ui = true");
        if (o->light > 0) sbAdd(&b, ", light = %g", o->light);
        if (o->body > 0 && o->body <= 3) sbAdd(&b, ", body = \"%s\"", BODY_KEYS[o->body]);
        if (o->body > 0 && o->bounce > 0) sbAdd(&b, ", bounce = %g", o->bounce);
        if (o->shadow && (o->type == OT_RECT || o->type == OT_IMAGE)) sbAdd(&b, ", shadow = true");
        if (o->hasBorder && o->type == OT_RECT) { char bh[16]; colorToHex(o->border, bh, sizeof bh); sbAdd(&b, ", border = \"%s\", border_width = %g", bh, o->borderW); }
        if (o->extra[0]) sbAdd(&b, "%s", o->extra);
        sbAdd(&b, ", visible = %s },\n", o->visible ? "true" : "false");
    }
    sbAdd(&b, "  },\n}\n");
    return b.buf;
}

static char *serializeProject(void) {
    SB b = { 0 }; char hex[16];
    colorToHex(proj.bg, hex, sizeof hex);
    if (projHeader[0]) sbAdd(&b, "%s", projHeader);
    sbAdd(&b, "-- Hopla project\nreturn {\n  title = "); sbStr(&b, proj.title);
    sbAdd(&b, ",\n  width = %d,\n  height = %d,\n  background = \"%s\",\n  start = ", proj.width, proj.height, hex);
    sbStr(&b, proj.start);
    sbAdd(&b, ",\n  touch_pad = \"%s\",\n", proj.touchPad == 1 ? "on" : proj.touchPad == 2 ? "off" : "auto");
    if (proj.icon[0]) { sbAdd(&b, "  icon = "); sbStr(&b, proj.icon); sbAdd(&b, ",\n"); }
    if (projExtra) sbAdd(&b, "%s", projExtra);   // 手で書いた項目 (online_server など) を消さない
    sbAdd(&b, "}\n");
    return b.buf;
}

static void addObjRaw(Obj o) {
    if (objCount == objCap) { objCap = objCap ? objCap * 2 : 64; objs = realloc(objs, sizeof(Obj) * objCap); }
    objs[objCount++] = o;
}

// 読み込んだ値が入れ物に入りきらなかった (このまま保存すると切れてしまう) 印
static bool loadTooLong = false;
static void fitField(char *dst, size_t cap, const char *v) {
    if (strlen(v) >= cap) loadTooLong = true;
    snprintf(dst, cap, "%s", v);
}
static const char *getStrField(lua_State *l, const char *k, const char *def) {
    lua_getfield(l, -1, k);
    static char buf[4][8192]; static int n = 0; n = (n + 1) & 3;
    const char *v = lua_isstring(l, -1) ? lua_tostring(l, -1) : def;
    if (strlen(v) >= sizeof buf[n]) loadTooLong = true;
    snprintf(buf[n], sizeof buf[n], "%s", v);
    lua_pop(l, 1);
    return buf[n];
}
static float getNumField(lua_State *l, const char *k, float def) {
    lua_getfield(l, -1, k);
    double d = lua_isnumber(l, -1) ? lua_tonumber(l, -1) : def;
    lua_pop(l, 1);
    // 0/0 や 1e999 のままだと保存した時に nan・inf と書いてしまい、シーンが読めなくなる
    if (d != d) d = def;
    if (d > 1e9) d = 1e9;
    if (d < -1e9) d = -1e9;
    return (float)d;
}
static bool getBoolField(lua_State *l, const char *k, bool def) {
    lua_getfield(l, -1, k);
    bool v = lua_isnil(l, -1) ? def : lua_toboolean(l, -1);
    lua_pop(l, 1);
    return v;
}

// Lua の表として読み込む (中で命令は使えない空の環境)
static bool loadLuaTable(lua_State *l, const char *text, const char *name) {
    if (luaL_loadbufferx(l, text, strlen(text), name, "t") != LUA_OK) return false;
    lua_newtable(l);
    lua_setupvalue(l, -2, 1);
    if (lua_pcall(l, 0, 1, 0) != LUA_OK || !lua_istable(l, -1)) return false;
    return true;
}

// インスペクターで扱う項目。これ以外はシーンを保存しても消さずに残す
static const char *KNOWN_KEYS[] = { "name", "type", "x", "y", "w", "h", "rotation", "color", "image", "text", "size",
    "script", "visible", "flip", "draggable", "ui", "light", "shadow", "border", "border_width",
    "body", "bounce" };
static bool isIdent(const char *k) {
    if (!*k || !(isalpha((unsigned char)*k) || *k == '_')) return false;
    for (; *k; k++) if (!(isalnum((unsigned char)*k) || *k == '_')) return false;
    return true;
}
// 表の項目を決まった順 (番号の小さい順 → 名前の順) に並べる。保存するたびに順番が入れかわらないように
typedef struct { bool num, isInt; lua_Integer i; lua_Number n; const char *s; } KeyRef;
static int keyCmp(const void *pa, const void *pb) {
    const KeyRef *a = pa, *b = pb;
    if (a->num != b->num) return a->num ? -1 : 1;
    if (a->num) return a->n < b->n ? -1 : a->n > b->n ? 1 : 0;
    return strcmp(a->s, b->s);
}
static int sortedKeys(lua_State *l, int idx, KeyRef **out) {
    int n = 0, cap = 16;
    KeyRef *k = malloc(sizeof *k * cap);
    lua_pushnil(l);
    while (lua_next(l, idx)) {
        int kt = lua_type(l, -2);
        if (kt == LUA_TSTRING || kt == LUA_TNUMBER) {
            if (n == cap) { cap *= 2; k = realloc(k, sizeof *k * cap); }
            KeyRef r = { 0 };
            if (kt == LUA_TNUMBER) { r.num = true; r.isInt = lua_isinteger(l, -2); r.i = lua_tointeger(l, -2); r.n = lua_tonumber(l, -2); }
            else r.s = lua_tostring(l, -2);   // 表の中にある文字なので、表がある間は消えない
            k[n++] = r;
        }
        lua_pop(l, 1);
    }
    qsort(k, n, sizeof *k, keyCmp);
    *out = k;
    return n;
}
static void pushKey(lua_State *l, const KeyRef *k) {
    if (!k->num) lua_pushstring(l, k->s);
    else if (k->isInt) lua_pushinteger(l, k->i);
    else lua_pushnumber(l, k->n);
}
// 項目の名前の書き方 ("name = " / "["hp max"] = " / "[3] = ") を b に足す
static void keyText(lua_State *l, const KeyRef *k, SB *b) {
    if (!k->num && isIdent(k->s)) { sbAdd(b, "%s = ", k->s); return; }
    sbAdd(b, "[");
    if (!k->num) sbStr(b, k->s);
    else if (k->isInt) sbAdd(b, "%lld", (long long)k->i);
    else sbAdd(b, "%.17g", k->n);
    sbAdd(b, "] = ");
    (void)l;
}
// スタックの idx の値を Lua の書き方で b に足す。書けない値 (関数など) なら false
static bool luaValText(lua_State *l, int idx, SB *b, int depth) {
    idx = lua_absindex(l, idx);
    switch (lua_type(l, idx)) {
    case LUA_TBOOLEAN: sbAdd(b, "%s", lua_toboolean(l, idx) ? "true" : "false"); return true;
    case LUA_TNUMBER:
        if (lua_isinteger(l, idx)) sbAdd(b, "%lld", (long long)lua_tointeger(l, idx));
        else {   // nan・inf は Lua で読める書き方にする (prelude の save と同じ)
            double d = lua_tonumber(l, idx);
            if (d != d) sbAdd(b, "(0/0)");
            else if (isinf(d)) sbAdd(b, d > 0 ? "1e999" : "-1e999");
            else sbAdd(b, "%.17g", d);
        }
        return true;
    case LUA_TSTRING: { size_t n; const char *s = lua_tolstring(l, idx, &n); sbStrN(b, s, n); return true; }   // 手書きの項目は \0 も残す
    case LUA_TTABLE: {
        if (depth > 8) return false;
        KeyRef *k; int n = sortedKeys(l, idx, &k);
        lua_Integer len = (lua_Integer)lua_rawlen(l, idx);
        sbAdd(b, "{ ");
        bool first = true;
        for (int i = 0; i < n; i++) {
            size_t mark = b->len;
            if (!first) sbAdd(b, ", ");
            // 1, 2, 3 … と続く番号は { 1, 2, 3 } のように番号を書かない
            if (!(k[i].num && k[i].isInt && k[i].i == i + 1 && k[i].i <= len)) keyText(l, &k[i], b);
            pushKey(l, &k[i]); lua_rawget(l, idx);
            if (luaValText(l, -1, b, depth + 1)) first = false;
            else { b->len = mark; b->buf[mark] = 0; }
            lua_pop(l, 1);
        }
        free(k);
        sbAdd(b, " }");
        return true;
    }
    default: return false;
    }
}
// オブジェクトの表 (スタックの一番上) から、知らない項目を ", key = 値" の形で out に集める
static void collectExtra(lua_State *l, char *out, size_t cap) {
    out[0] = 0;
    size_t used = 0;
    int t = lua_gettop(l);
    KeyRef *k; int n = sortedKeys(l, t, &k);
    for (int i = 0; i < n; i++) {
        if (!k[i].num) {
            bool known = false;
            for (size_t j = 0; j < sizeof KNOWN_KEYS / sizeof KNOWN_KEYS[0]; j++) if (strcmp(k[i].s, KNOWN_KEYS[j]) == 0) known = true;
            if (strcmp(k[i].s, "group") == 0) {   // 文字のグループはインスペクターで。表 { "a", "b" } はそのまま残す
                lua_getfield(l, t, "group"); if (lua_type(l, -1) == LUA_TSTRING) known = true; lua_pop(l, 1);
            }
            if (known) continue;
        }
        // ["hp max"] = 3 や [1] = "..." のような名前の項目も消さない
        SB b = { 0 };
        sbAdd(&b, ", "); keyText(l, &k[i], &b);
        pushKey(l, &k[i]); lua_rawget(l, t);
        if (luaValText(l, -1, &b, 0) && used + b.len < cap) { memcpy(out + used, b.buf, b.len + 1); used += b.len; }
        else loadTooLong = true;   // 入りきらない・文字にできない値。保存すると消えるので印を付ける
        lua_pop(l, 1);
        free(b.buf);
    }
    free(k);
}

// シーンの表の objects 以外の項目 (手で書いた music = ... など)。保存しても消さずに "  key = 値,\n" の形で残す
static void collectSceneExtra(lua_State *l) {
    sceneExtra[0] = 0;
    size_t used = 0;
    int t = lua_gettop(l);
    KeyRef *k; int n = sortedKeys(l, t, &k);
    for (int i = 0; i < n; i++) {
        if (!k[i].num && strcmp(k[i].s, "objects") == 0) continue;
        SB b = { 0 };
        sbAdd(&b, "  "); keyText(l, &k[i], &b);
        pushKey(l, &k[i]); lua_rawget(l, t);
        if (luaValText(l, -1, &b, 0) && used + b.len + 2 < sizeof sceneExtra) {
            sbAdd(&b, ",\n"); memcpy(sceneExtra + used, b.buf, b.len + 1); used += b.len;
        } else loadTooLong = true;
        lua_pop(l, 1);
        free(b.buf);
    }
    free(k);
}

// 手で書いた frame_w / frame_h (と frame) があれば、絵をコマに区切って その1コマだけを使う (ゲームと同じ見え方に)
static float extraNum(const Obj *o, const char *key, float def) {
    char pat[40]; snprintf(pat, sizeof pat, ", %s = ", key);
    const char *p = strstr(o->extra, pat);
    float v;
    if (p && sscanf(p + strlen(pat), "%f", &v) == 1) return v;
    return def;
}
// 手で書いた font = "fonts/xx.ttf" があれば、その文字の物はそのフォントで描く・測る (ゲームの text の 7 番目と同じ)
static void objFont(const Obj *o, int on) {
    if (!on) { font_use_game(0); return; }
    const char *p = strstr(o->extra, ", font = \"");
    if (p) {
        char rel[512]; int n = 0; p += 10;
        while (*p && *p != '"' && n < (int)sizeof rel - 1) rel[n++] = *p++;
        rel[n] = 0;
        int idx = n ? font_load_file(pj(rel), projPixelFor(rel), projBaseFor(rel)) : -1;
        if (idx >= 0) { font_use(idx); return; }
    }
    font_use_game(1);
}
// 文字の物の font = "..." を書きかえる (rel が空なら消す)。入りきらない時は false
static bool setObjFont(Obj *o, const char *rel) {
    char buf[sizeof o->extra]; int n = 0;
    const char *p = strstr(o->extra, ", font = \"");
    if (p) {
        const char *q = strchr(p + 11, '"');
        if (!q) return false;
        n = snprintf(buf, sizeof buf, "%.*s%s", (int)(p - o->extra), o->extra, q + 1);
    } else n = snprintf(buf, sizeof buf, "%s", o->extra);
    if (rel[0]) n += snprintf(buf + n, n < (int)sizeof buf ? sizeof buf - n : 0, ", font = \"%s\"", rel);
    if (n >= (int)sizeof buf) return false;
    memcpy(o->extra, buf, n + 1);
    return true;
}
static Rectangle objSrc(const Obj *o, const Texture2D *t) {
    Rectangle src = { 0, 0, (float)t->width, (float)t->height };
    float fw = extraNum(o, "frame_w", 0), fh = extraNum(o, "frame_h", 0);
    if (fw > 0 && fh > 0) {
        int cols = (int)(t->width / fw); if (cols < 1) cols = 1;
        int rows = (int)(t->height / fh); if (rows < 1) rows = 1;
        int n = cols * rows, i = (((int)extraNum(o, "frame", 1) - 1) % n + n) % n;
        src = (Rectangle){ (i % cols) * fw, (i / cols) * fh, fw, fh };
    }
    return src;
}

static unsigned textHash(const char *t);
static void uniqueName(const char *base, char *out, size_t n);
static void parseSceneText(const char *text) {
    objCount = 0;
    lua_State *l = luaL_newstate();
    sceneExtra[0] = 0;
    if (loadLuaTable(l, text, "=scene")) {
        collectSceneExtra(l);
        lua_getfield(l, -1, "objects");
        if (lua_istable(l, -1)) {
            int n = (int)lua_rawlen(l, -1);
            for (int i = 1; i <= n; i++) {
                lua_rawgeti(l, -1, i);
                if (lua_istable(l, -1)) {
                    Obj o; memset(&o, 0, sizeof o);
                    fitField(o.name, sizeof o.name, getStrField(l, "name", ""));   // 無い時はあとで種類から名前を付ける
                    const char *t = getStrField(l, "type", "rect");
                    o.type = OT_RECT;
                    for (int k = 0; k < 4; k++) if (strcmp(t, TYPE_KEYS[k]) == 0) o.type = (ObjType)k;
                    o.x = getNumField(l, "x", 0); o.y = getNumField(l, "y", 0);
                    o.w = getNumField(l, "w", 64); o.h = getNumField(l, "h", 64);
                    o.rot = getNumField(l, "rotation", 0);
                    if (!hexToColor(getStrField(l, "color", "#FFFFFF"), &o.color)) o.color = WHITE;
                    fitField(o.image, sizeof o.image, getStrField(l, "image", ""));
                    fitField(o.text, sizeof o.text, getStrField(l, "text", ""));
                    o.size = getNumField(l, "size", 24);
                    fitField(o.script, sizeof o.script, getStrField(l, "script", ""));
                    lua_getfield(l, -1, "group");
                    if (lua_type(l, -1) == LUA_TSTRING) fitField(o.group, sizeof o.group, lua_tostring(l, -1));
                    lua_pop(l, 1);
                    o.visible = getBoolField(l, "visible", true);
                    o.flip = getBoolField(l, "flip", false);
                    o.draggable = getBoolField(l, "draggable", false);
                    o.ui = getBoolField(l, "ui", false);
                    o.light = getNumField(l, "light", 0);
                    {
                        const char *bs = getStrField(l, "body", "");
                        o.body = 0;
                        for (int k = 1; k <= 3; k++) if (strcmp(bs, BODY_KEYS[k]) == 0) o.body = k;
                        if (!o.body && getBoolField(l, "body", false)) o.body = 1;
                        o.bounce = getNumField(l, "bounce", 0);
                    }
                    o.shadow = getBoolField(l, "shadow", false);
                    o.hasBorder = hexToColor(getStrField(l, "border", ""), &o.border);
                    if (!o.hasBorder) o.border = (Color){ 40, 50, 60, 255 };
                    o.borderW = getNumField(l, "border_width", 3);
                    collectExtra(l, o.extra, sizeof o.extra);
                    if (o.type == OT_TEXT) {   // w・h が書いてあれば、その値のまま使う (書いていない時だけ文字に合わせる)
                        lua_getfield(l, -1, "w"); bool hw = lua_isnumber(l, -1); lua_pop(l, 1);
                        lua_getfield(l, -1, "h"); bool hh = lua_isnumber(l, -1); lua_pop(l, 1);
                        if (hw && hh) { o.fitHash = textHash(o.text) | 1; o.fitSize = o.size; }
                        if (hw && hh && font_game_loaded()) {
                            // font.ttf のあるプロジェクト: 前の版のエディタはパソコンのフォントで測った w・h を保存していた。
                            // その大きさのまま (手で広げていない) なら、ゲームと同じフォントで合わせ直す
                            const char *ts = o.text[0] ? o.text : " ";
                            Vector2 m0 = font_measure(ts, o.size);
                            if (fabsf(o.w - roundf(m0.x)) < 1.5f && fabsf(o.h - roundf(m0.y)) < 1.5f) {
                                font_use_game(1); Vector2 m1 = font_measure(ts, o.size); font_use_game(0);
                                if (fabsf(m1.x - m0.x) >= 1 || fabsf(m1.y - m0.y) >= 1) o.fitHash = 0;
                            }
                        }
                    }
                    addObjRaw(o);
                }
                lua_pop(l, 1);
            }
        }
    }
    lua_close(l);
    // 名前の無い物 (手で書いたシーン) は、全部「オブジェクト」にせず 四角・丸2 のように重ならない名前を付ける
    for (int i = 0; i < objCount; i++) {
        if (objs[i].name[0]) continue;
        char base[128];
        if (objs[i].type == OT_IMAGE && objs[i].image[0]) snprintf(base, sizeof base, "%s", GetFileNameWithoutExt(objs[i].image));
        else snprintf(base, sizeof base, "%s", objs[i].type == OT_CIRCLE ? T("丸") : objs[i].type == OT_TEXT ? T("文字") : T("四角"));
        char nm[sizeof objs[i].name];   // 自分の欄に直接書くと、自分と同じ名前と見なして終わらないので一度別の所に
        uniqueName(base, nm, sizeof nm);
        snprintf(objs[i].name, sizeof objs[i].name, "%s", nm);
    }
}

static const char *PROJECT_KEYS[] = { "title", "width", "height", "background", "start", "touch_pad", "icon" };
// 表 (スタックの一番上) の中で、エディタが扱わない項目を名前順に書き出す (["my key"] や [1] の項目も消さない)
static char *collectProjectExtra(lua_State *l) {
    int t = lua_gettop(l);
    KeyRef *k; int n = sortedKeys(l, t, &k);
    SB b = { 0 };
    for (int i = 0; i < n; i++) {
        if (!k[i].num) {
            bool known = false;
            for (size_t j = 0; j < sizeof PROJECT_KEYS / sizeof PROJECT_KEYS[0]; j++) if (strcmp(k[i].s, PROJECT_KEYS[j]) == 0) known = true;
            if (known) continue;
        }
        SB v = { 0 };
        sbAdd(&v, "  "); keyText(l, &k[i], &v);
        pushKey(l, &k[i]); lua_rawget(l, t);
        if (luaValText(l, -1, &v, 0)) sbAdd(&b, "%s,\n", v.buf);
        lua_pop(l, 1);
        free(v.buf);
    }
    free(k);
    return b.buf;
}

// 読めなかった時のエラー (Lua の言葉) を、ふだんのエラーカードで見せる
static void showLoadError(lua_State *l, const char *file) {
    const char *e = lua_type(l, -1) == LUA_TSTRING ? lua_tostring(l, -1) : NULL;
    char m[1200];
    if (e) snprintf(m, sizeof m, "%s", e);
    else snprintf(m, sizeof m, "%s: return { ... }", file);
    showError(m, false, false);
    char s[512]; snprintf(s, sizeof s, T("「%s」に書きまちがいがあって読めませんでした。上書きしないよう保存を止めています。直すと自動で読み直します"), file);
    setStatus(s);
}

// ---- ほかのアプリでの書きかえに気づくための記録 (project.lua とシーン) ----
static double otherAppMsgT = -100;   // ほかのアプリの知らせを出した時刻 (すぐ「保存しました」で消さない)
static unsigned textHash(const char *t) { unsigned h = 2166136261u; for (; t && *t; t++) { if (*t == '\r') continue; h = (h ^ (unsigned char)*t) * 16777619u; } return h; }
// project.lua: 最後に読んだ / 書いた時の時刻と中身の指紋、その時のエディタ側の内容の指紋
static long projDiskM = 0; static unsigned projDiskH = 0, projSerH = 0; static double projDiskT = 0;
static void noteProjDisk(const char *text) {
    projDiskM = GetFileModTime(pj("project.lua")); projDiskH = textHash(text); projDiskT = GetTime();
    char *ser = serializeProject(); projSerH = textHash(ser); free(ser);
}

static void loadProjectFile(void) {
    memset(&proj, 0, sizeof proj);
    free(projExtra); projExtra = NULL; projBroken = false; projHeader[0] = 0;
    snprintf(proj.title, sizeof proj.title, "%s", GetFileName(projDir));
    proj.width = 800; proj.height = 600; proj.bg = (Color){ 0xF0, 0xF8, 0xFB, 255 };
    snprintf(proj.start, sizeof proj.start, "main");
    char *text = hopla_load_text(pj("project.lua"));
    if (!text) return;
    lua_State *l = luaL_newstate();
    if (!loadLuaTable(l, text, "=project.lua")) { projBroken = true; projBrokenT = GetFileModTime(pj("project.lua")); showLoadError(l, "project.lua"); }
    else {
        projExtra = collectProjectExtra(l);
        readHeader(text, projHeader, sizeof projHeader, "-- Hopla project");
        snprintf(proj.title, sizeof proj.title, "%s", getStrField(l, "title", proj.title));
        proj.width = (int)getNumField(l, "width", 800);
        proj.height = (int)getNumField(l, "height", 600);
        hexToColor(getStrField(l, "background", "#F0F8FB"), &proj.bg);
        snprintf(proj.start, sizeof proj.start, "%s", getStrField(l, "start", "main"));
        const char *tp = getStrField(l, "touch_pad", "auto");
        proj.touchPad = strcmp(tp, "on") == 0 ? 1 : strcmp(tp, "off") == 0 ? 2 : 0;
        snprintf(proj.icon, sizeof proj.icon, "%s", getStrField(l, "icon", ""));
        readEdFontMap(l, "font_pixel", &projFpx);
        readEdFontMap(l, "font_base", &projFbase);
    }
    lua_close(l);
    if (!projBroken) noteProjDisk(text);
    UnloadFileText(text);
    // ほかのアプリで書きかえられた設定を、元に戻すで古い値に戻してしまわないよう、記録の中の設定もそろえる
    projPrev = proj;
    for (int i = 0; i < undoCount; i++) undoProj[i] = proj;
    for (int i = 0; i < redoCount; i++) redoProj[i] = proj;
}

// ほかのアプリ (MCP で Claude、テキストエディタなど) が project.lua を書きかえたか確かめる。
// 気づかないと、保存のたびに古い中身で上書きして、題名や online_server などを消してしまう。
// 戻り値: 0 変わりなし / 1 読み直した / 2 両方で変えていた (ほかのアプリの内容を予備に残した)
static int pollProjectFile(bool force) {
    if (!projDir[0] || projBroken) return 0;
    if (!force && GetTime() - projDiskT < 1.0) return 0;
    projDiskT = GetTime();
    long m = GetFileModTime(pj("project.lua"));
    if (m == 0 || m == projDiskM) return 0;
    char *t = hopla_load_text(pj("project.lua"));
    if (!t) return 0;
    if (textHash(t) == projDiskH) { projDiskM = m; UnloadFileText(t); return 0; }
    lua_State *l = luaL_newstate();
    bool readable = loadLuaTable(l, t, "=project.lua");
    lua_close(l);
    char *ser = serializeProject(); bool mine = textHash(ser) != projSerH; free(ser);   // エディタ側でも変えたか
    int res = 0;
    if (!mine && readable) {
        loadProjectFile();
        char ti[300]; snprintf(ti, sizeof ti, "Hopla - %s", proj.title); SetWindowTitle(ti);
        setStatus(T("ほかのアプリで project.lua が書きかえられたので、読み直しました")); otherAppMsgT = GetTime();
        res = 1;
    } else if (mine || force) {
        char f[400]; snprintf(f, sizeof f, "%s_project_other_app.lua", GetFileName(projDir));
        bool r = settings_rescue(f, t);
        char msg[600]; snprintf(msg, sizeof msg, "%s%s%s", T("ほかのアプリでも project.lua が書きかえられました。こちらの内容を残します"),
                                 r ? "  " : "", r ? T("ほかのアプリの内容は ドキュメント/Hopla/rescue に残しました") : "");
        setStatus(msg); otherAppMsgT = GetTime();
        projDiskM = m; projDiskH = textHash(t);   // エディタ側の指紋 (projSerH) はそのまま: 次の保存でこちらを書く
        res = 2;
    }
    UnloadFileText(t);
    return res;
}

// 保存できなかった時: 元のファイルは無事 (plat_write_text が別名に書いてから入れかえる)。
// 今の内容は ドキュメント/Hopla/rescue に予備として残し、何が起きたかを知らせる
static double saveFailT = -100;
static void saveFailed(const char *file, const char *text) {
    char name[400]; snprintf(name, sizeof name, "%s_%s", GetFileName(projDir), file);
    bool r = text && settings_rescue(name, text);
    char m[512];
    snprintf(m, sizeof m, "%s%s%s", T("保存できませんでした。ほかのアプリでファイルを開いていないか、書き込めるフォルダかを確かめてください"),
             r ? "  " : "", r ? T("予備を ドキュメント/Hopla/rescue に残しました") : "");
    setStatus(m);
    saveFailT = GetTime();
}

static bool saveProjectFile(void) {
    if (projBroken) { setStatus(T("project.lua に書きまちがいがあるので、保存を止めています。直すと自動で読み直します")); return false; }
    if (pollProjectFile(true) == 1) return true;   // ほかのアプリの内容に読み直した (こちらで変えた所は無い)
    char *t = serializeProject();
    bool ok = plat_write_text(pj("project.lua"), t);
    if (!ok) saveFailed("project.lua", t);
    else noteProjDisk(t);
    free(t);
    return ok;
}

// ---- ほかのアプリ (MCP で Claude、テキストエディタなど) がシーンを書きかえたのに気づく ----
// 気づかないと、古い中身のまま保存 (自動保存も) して、ほかのアプリで足した分を消してしまう
static long sceneDiskM = 0; static unsigned sceneDiskH = 0; static double sceneDiskT = 0;
static void noteSceneDisk(const char *rel, const char *text) { sceneDiskM = GetFileModTime(pj(rel)); sceneDiskH = textHash(text); sceneDiskT = GetTime(); }
static void loadScene(const char *name);
// 戻り値: 0 変わりなし / 1 読み直した / 2 両方で変えていた (ほかのアプリの内容を予備に残した)
static int pollSceneFile(bool force) {
    if (!projDir[0] || sceneBroken) return 0;
    if (!force && GetTime() - sceneDiskT < 1.0) return 0;
    sceneDiskT = GetTime();
    char rel[256]; snprintf(rel, sizeof rel, "scenes/%s.lua", sceneName);
    long m = GetFileModTime(pj(rel));
    if (m == 0 || m == sceneDiskM) return 0;
    char *t = hopla_load_text(pj(rel));
    if (!t) return 0;
    if (textHash(t) == sceneDiskH) { sceneDiskM = m; UnloadFileText(t); return 0; }
    lua_State *l = luaL_newstate();
    bool readable = loadLuaTable(l, t, "=scene");
    lua_close(l);
    int res = 0;
    if (!dirty && readable) {
        // こちらで変えていない → 読み直す (元に戻すで前の中身にも戻れる)
        char *old = serializeScene();
        int keep = sel;
        char nm[64]; snprintf(nm, sizeof nm, "%s", sceneName);
        loadScene(nm);
        if (undoCount < UNDO_MAX) { undoProj[undoCount] = proj; undoStack[undoCount++] = old; } else free(old);
        sel = keep < objCount ? keep : -1;
        if (!sceneBroken) { setStatus(T("ほかのアプリでシーンが書きかえられたので、読み直しました")); otherAppMsgT = GetTime(); }
        res = 1;
    } else if (dirty || force) {
        // 両方で変えていた (またはほかのアプリの内容が書きかけで読めない) → こちらを残し、ほかのアプリの内容を予備に
        char f[400]; snprintf(f, sizeof f, "%s_%s_other_app.lua", GetFileName(projDir), sceneName);
        bool r = settings_rescue(f, t);
        char msg[600]; snprintf(msg, sizeof msg, "%s%s%s", T("ほかのアプリでもシーンが書きかえられました。こちらの内容を残します"),
                                 r ? "  " : "", r ? T("ほかのアプリの内容は ドキュメント/Hopla/rescue に残しました") : "");
        setStatus(msg); otherAppMsgT = GetTime();
        noteSceneDisk(rel, t);
        res = 2;
    }
    // 読めない書きかけで、こちらも変えていない時は 何もせず次に確かめる
    UnloadFileText(t);
    return res;
}

static bool saveScene(void) {
    if (!projDir[0]) return true;
    int other = pollSceneFile(true);   // 書く前に、ほかのアプリの書きかえを確かめる
    if (other == 1) return true;       // 読み直した (こちらに保存する変更は無かった)
    char rel[256]; snprintf(rel, sizeof rel, "scenes/%s.lua", sceneName);
    char *t = serializeScene();
    if (sceneBroken) {   // 読めなかったシーンを、空のまま上書きしない
        char f[400]; snprintf(f, sizeof f, "%s_%s.lua", GetFileName(projDir), sceneName);
        if (dirty) settings_rescue(f, t);   // 開いている間に足した分は予備に残す
        free(t);
        setStatus(sceneBrokenMsg);
        return false;
    }
    MakeDirectory(pj("scenes"));
    bool ok = plat_write_text(pj(rel), t);
    if (!ok) { char f[300]; snprintf(f, sizeof f, "%s.lua", sceneName); saveFailed(f, t); }
    else noteSceneDisk(rel, t);
    free(t);
    if (!saveProjectFile()) ok = false;
    if (ok) dirty = false;   // 失敗したら「まだ保存していない」印 (●) を残す
    return ok;
}

static void clearUndo(void) {
    for (int i = 0; i < undoCount; i++) free(undoStack[i]);
    for (int i = 0; i < redoCount; i++) free(redoStack[i]);
    undoCount = redoCount = 0;
}

static void loadScene(const char *name) {
    snprintf(sceneName, sizeof sceneName, "%s", name);
    char rel[256]; snprintf(rel, sizeof rel, "scenes/%s.lua", name);
    char *t = hopla_load_text(pj(rel));
    objCount = 0; sceneBroken = false;
    if (t) {
        // 先に読めるか確かめる。読めない時は空のシーンで上書きしないよう印を付ける
        lua_State *l = luaL_newstate();
        char chunk[300]; snprintf(chunk, sizeof chunk, "=%s", rel);
        if (!loadLuaTable(l, t, chunk)) {
            sceneBroken = true; sceneBrokenT = GetFileModTime(pj(rel)); showLoadError(l, rel);
            snprintf(sceneBrokenMsg, sizeof sceneBrokenMsg, T("「%s」に書きまちがいがあって読めませんでした。上書きしないよう保存を止めています。直すと自動で読み直します"), rel);
        }
        lua_close(l);
        if (!sceneBroken) {
            loadTooLong = false;
            readSceneHeader(t);
            parseSceneText(t);
            if (loadTooLong) {   // 長すぎる文などをエディタが持ちきれない: 保存すると切れるので止める
                sceneBroken = true; sceneBrokenT = GetFileModTime(pj(rel));
                snprintf(sceneBrokenMsg, sizeof sceneBrokenMsg, T("「%s」にエディタで扱いきれない長い項目があります。切れてしまわないよう、このシーンの保存を止めています"), rel);
                setStatus(sceneBrokenMsg);
            }
        }
        noteSceneDisk(rel, t);
        UnloadFileText(t);
    } else { sceneDiskM = 0; sceneHeader[0] = 0; sceneExtra[0] = 0; }
    sel = -1; dirty = false;
    clearUndo();
}

// 変更の直前に呼ぶ
static double lastChange = 0;
static void checkpoint(void) {
    lastChange = GetTime();
    if (undoCount == UNDO_MAX) { free(undoStack[0]); memmove(undoStack, undoStack + 1, sizeof(char *) * (UNDO_MAX - 1)); memmove(undoProj, undoProj + 1, sizeof(Project) * (UNDO_MAX - 1)); undoCount--; }
    undoProj[undoCount] = proj;
    undoStack[undoCount++] = serializeScene();
    for (int i = 0; i < redoCount; i++) free(redoStack[i]);
    redoCount = 0;
    dirty = true;
    lastUndoIsProj = false;
}

// ゲームの設定を変えた直後に呼ぶ (変える前の設定を元に戻す記録に足してから、project.lua に保存する)。
// 文字を打つ・数を動かす間の細かい変更は 1 秒以内なら 1 回分にまとめる
static bool saveProjectFile(void);
static void projectEdited(void) {
    if (memcmp(&projPrev, &proj, sizeof proj) == 0) { saveProjectFile(); return; }
    if (!(lastUndoIsProj && GetTime() - lastProjEdit < 1.0 && undoCount > 0)) {
        if (undoCount == UNDO_MAX) { free(undoStack[0]); memmove(undoStack, undoStack + 1, sizeof(char *) * (UNDO_MAX - 1)); memmove(undoProj, undoProj + 1, sizeof(Project) * (UNDO_MAX - 1)); undoCount--; }
        undoProj[undoCount] = projPrev;
        undoStack[undoCount++] = serializeScene();
        for (int i = 0; i < redoCount; i++) free(redoStack[i]);
        redoCount = 0;
        lastUndoIsProj = true;
    }
    lastProjEdit = GetTime();
    projPrev = proj;
    saveProjectFile();
}
// 元に戻す・やり直すで設定が変わったら、project.lua にも書く
static void applyUndoProj(const Project *p) {
    lastUndoIsProj = false;
    if (memcmp(p, &proj, sizeof proj) == 0) return;
    proj = *p; projPrev = proj;
    saveProjectFile();
}

static void doUndo(void) {
    if (!undoCount) { setStatus(T("これ以上戻せません")); return; }
    if (redoCount < UNDO_MAX) { redoProj[redoCount] = proj; redoStack[redoCount++] = serializeScene(); }
    char *t = undoStack[--undoCount];
    int keep = sel; parseSceneText(t); free(t);
    applyUndoProj(&undoProj[undoCount]);
    sel = keep < objCount ? keep : -1;
    dirty = true; setStatus(T("元に戻しました"));
}

static void doRedo(void) {
    if (!redoCount) { setStatus(T("やり直せる操作がありません")); return; }
    if (undoCount < UNDO_MAX) { undoProj[undoCount] = proj; undoStack[undoCount++] = serializeScene(); }
    char *t = redoStack[--redoCount];
    int keep = sel; parseSceneText(t); free(t);
    applyUndoProj(&redoProj[redoCount]);
    sel = keep < objCount ? keep : -1;
    dirty = true; setStatus(T("やり直しました"));
}

// ============================================================
// プロジェクトの作成
// ============================================================
static const char *projectsRoot(void) {
    static char buf[1200];
#if defined(HOPLA_IOS)
    snprintf(buf, sizeof buf, "%s", plat_documents_dir());   // 「ファイル」アプリの このiPad内 › Hopla
#else
    snprintf(buf, sizeof buf, "%s/Hopla", plat_documents_dir());
#endif
    return buf;
}

#if defined(HOPLA_IOS)
#define IS_IOS 1
#else
#define IS_IOS 0
#endif

static void writePlayerPng(const char *path) {
    Image img = GenImageColor(64, 64, BLANK);
    ImageDrawCircle(&img, 32, 34, 28, (Color){ 0, 110, 140, 255 });
    ImageDrawCircle(&img, 32, 34, 26, (Color){ 0, 146, 184, 255 });
    ImageDrawCircle(&img, 32, 30, 18, (Color){ 64, 190, 220, 255 });
    ImageDrawCircle(&img, 23, 28, 6, WHITE);
    ImageDrawCircle(&img, 41, 28, 6, WHITE);
    ImageDrawCircle(&img, 24, 29, 3, (Color){ 20, 30, 40, 255 });
    ImageDrawCircle(&img, 42, 29, 3, (Color){ 20, 30, 40, 255 });
    ImageDrawRectangle(&img, 26, 42, 12, 3, WHITE);
    ExportImage(img, path);
    UnloadImage(img);
}

// 新しいスクリプトのひな形 (コメントは今の言語で書く)
static void scriptTemplate(char *buf, size_t n, const char *name) {
    snprintf(buf, n,
        "-- %s\n-- %s\n-- %s\n\nfunction start()\n  -- %s\nend\n\nfunction update(dt)\n  -- %s\nend\n",
        TextFormat(T("「%s」のスクリプト"), name),
        T("self はこのスクリプトを付けたオブジェクトです。"),
        T("self.x / self.y / self.w / self.h / self.visible などを変えると動きます。"),
        T("シーンが始まった時に1回だけ動きます"),
        T("毎フレーム動きます (dt は前のフレームからの秒数)"));
}

// Lua の文字列に入れても安全な形にする ("" と \ を外す)
static const char *luaSafe(const char *s) {
    static char buf[4][256]; static int k = 0; k = (k + 1) & 3;
    size_t w = 0;
    for (; *s && w < sizeof buf[0] - 1; s++) if (*s != '"' && *s != '\\' && *s != '\n') buf[k][w++] = *s;
    buf[k][w] = 0;
    return buf[k];
}

// target: 0 パソコン / 1 スマホ縦 / 2 スマホ横
// 戻り値: 1 作った / 0 同じ名前がもうある / -1 書きこめなかった (空のプロジェクトを開かないように)
static int createProject(const char *name, int target, char *outDir, size_t n) {
    int W = target == 1 ? 720 : 1280, H = target == 1 ? 1280 : 720;
    bool phone = target != 0;
    snprintf(outDir, n, "%s/%s", projectsRoot(), name);
    if (DirectoryExists(outDir)) return 0;
    MakeDirectory(outDir);
    bool ok = true;
    char p[2048];
    const char *subs[] = { "scenes", "scripts", "images", "sounds" };
    for (int i = 0; i < 4; i++) { snprintf(p, sizeof p, "%s/%s", outDir, subs[i]); MakeDirectory(p); }
    snprintf(p, sizeof p, "%s/images/player.png", outDir); writePlayerPng(p);
    // 名前は今の言語で付ける (スクリプトの find とシーンで同じ名前を使う)
    char coin[64], msg[64], floorN[64], player[64];
    snprintf(coin, sizeof coin, "%s", luaSafe(T("コイン")));
    snprintf(msg, sizeof msg, "%s", luaSafe(T("メッセージ")));
    snprintf(floorN, sizeof floorN, "%s", luaSafe(T("床")));
    snprintf(player, sizeof player, "%s", luaSafe(T("プレイヤー")));
    char buf[4096];
    snprintf(buf, sizeof buf,
        "-- %s\n-- %s\n\nlocal speed = 300\n\nfunction update(dt)\n"
        "  if key(\"left\") then self.x = self.x - speed * dt end\n"
        "  if key(\"right\") then self.x = self.x + speed * dt end\n"
        "  if key(\"up\") then self.y = self.y - speed * dt end\n"
        "  if key(\"down\") then self.y = self.y + speed * dt end\n\n"
        "  -- %s\n  local coin = find(\"%s\")\n  if coin and hit(self, coin) then\n    remove(coin)\n    find(\"%s\").text = \"%s\"\n  end\nend\n",
        T("プレイヤーのスクリプト"), T("self はこのオブジェクト。self.x / self.y を変えると動きます。"),
        T("コインに触れたら消す"), coin, msg, luaSafe(T("ゲット!")));
    snprintf(p, sizeof p, "%s/scripts/player.lua", outDir); ok = plat_write_text(p, buf) && ok;
    snprintf(buf, sizeof buf,
        "-- Hopla project\nreturn {\n  title = \"%s\",\n  width = %d,\n  height = %d,\n  background = \"#F0F8FB\",\n  start = \"main\",\n  touch_pad = \"%s\",\n}\n", luaSafe(name), W, H, phone ? "on" : "auto");
    snprintf(p, sizeof p, "%s/project.lua", outDir); ok = plat_write_text(p, buf) && ok;
    snprintf(buf, sizeof buf,
        "-- Hopla scene\nreturn {\n  objects = {\n"
        "    { name = \"%s\", type = \"rect\", x = 0, y = %d, w = %d, h = 100, rotation = 0, color = \"#9FD8E8\", visible = true },\n"
        "    { name = \"%s\", type = \"circle\", x = %d, y = %d, w = 50, h = 50, color = \"#FDE028\", visible = true },\n"
        "    { name = \"%s\", type = \"image\", x = %d, y = %d, w = 80, h = 80, rotation = 0, color = \"#FFFFFF\", image = \"images/player.png\", flip = false, script = \"scripts/player.lua\", visible = true },\n"
        "    { name = \"%s\", type = \"text\", x = 30, y = 30, w = %d, h = 44, color = \"#1F2D33\", text = \"%s\", size = 36, visible = true },\n"
        "  },\n}\n", floorN, H - 100, W, coin, W * 7 / 10, H / 2 - 25, player, W / 4 - 40, H / 2 - 40, msg, W - 60,
        luaSafe(phone ? T("画面の矢印ボタンでコインを取ろう") : T("矢印キーでコインを取ろう")));
    snprintf(p, sizeof p, "%s/scenes/main.lua", outDir); ok = plat_write_text(p, buf) && ok;
    return ok ? 1 : -1;
}

// ============================================================
// UI 基本部品 (即時モード)
// ============================================================
static Vector2 mouse;
static bool mPressed, mDown, mReleased;
static int activeId = 0;          // 押している最中の部品
static int focusId = 0;           // 文字入力中の部品
static char editBuf[4096];   // 長いセリフも切らずに編集できるように (Obj.text と同じ大きさ)
static bool uiInput = true;       // false の間は部品が反応しない (モーダル・ポップアップの裏)
static bool mouseUsed = false;    // このフレームで UI がクリックを使った
static Vector2 dragStart; static float dragStartVal; static bool dragMoved;
static double caretTime = 0;
static char *focusStr = NULL; static int focusCap = 0;          // 編集中の文字の行き先
static float *focusNum = NULL; static float focusMin, focusMax;  // 編集中の数値の行き先
static Rectangle focusRect;
static int lastCommittedId = 0;

// 数値欄の式を計算する (例: 1280/2、100+32、(720-64)*0.5)。+ - * / とかっこ、小数が使える。
// 全角の数字・記号も受けつける。読めない時は false
static const char *exP; static bool exBad;
static double exExpr(void);
static void exSkip(void) { while (*exP == ' ' || *exP == '\t') exP++; }
static double exAtom(void) {
    exSkip();
    if (*exP == '(') { exP++; double v = exExpr(); exSkip(); if (*exP == ')') exP++; else exBad = true; return v; }
    if (*exP == '-') { exP++; return -exAtom(); }
    if (*exP == '+') { exP++; return exAtom(); }
    char *end; double v = strtod(exP, &end);
    if (end == exP) { exBad = true; return 0; }
    exP = end; return v;
}
static double exTerm(void) {
    double v = exAtom();
    for (;;) {
        exSkip();
        if (*exP == '*') { exP++; v *= exAtom(); }
        else if (*exP == '/') { exP++; double d = exAtom(); if (d == 0) exBad = true; else v /= d; }
        else return v;
    }
}
static double exExpr(void) {
    double v = exTerm();
    for (;;) {
        exSkip();
        if (*exP == '+') { exP++; v += exTerm(); }
        else if (*exP == '-') { exP++; v -= exTerm(); }
        else return v;
    }
}
static bool evalNumber(const char *src, float *out) {
    // 全角の ０〜９ ＋ − ー － ＊ × ／ ÷ （ ） ． を半角に
    char buf[256]; size_t n = 0;
    for (const unsigned char *c = (const unsigned char *)src; *c && n < sizeof buf - 2; ) {
        static const struct { const char *z; char h; } map[] = {
            { "＋", '+' }, { "−", '-' }, { "－", '-' }, { "ー", '-' }, { "＊", '*' }, { "×", '*' }, { "／", '/' }, { "÷", '/' },
            { "（", '(' }, { "）", ')' }, { "．", '.' }, { "　", ' ' } };
        bool hit = false;
        if (c[0] == 0xEF && c[1] == 0xBC && c[2] >= 0x90 && c[2] <= 0x99) { buf[n++] = (char)('0' + c[2] - 0x90); c += 3; continue; }
        for (size_t i = 0; i < sizeof map / sizeof map[0]; i++) {
            size_t l = strlen(map[i].z);
            if (strncmp((const char *)c, map[i].z, l) == 0) { buf[n++] = map[i].h; c += l; hit = true; break; }
        }
        if (!hit) buf[n++] = (char)*c++;
    }
    buf[n] = 0;
    // inf / nan などの文字は数として扱わない
    for (char *c = buf; *c; c++) if ((*c >= 'a' && *c <= 'z' && *c != 'e') || (*c >= 'A' && *c <= 'Z' && *c != 'E')) return false;
    exP = buf; exBad = false;
    double v = exExpr();
    exSkip();
    if (exBad || *exP || !isfinite(v)) return false;
    *out = (float)v;
    return true;
}

// 入力中の内容を確定する
static void commitFocus(void) {
    if (!focusId) return;
    if (focusStr) {
        if (strcmp(focusStr, editBuf) != 0) { checkpoint(); snprintf(focusStr, focusCap, "%s", editBuf); lastCommittedId = focusId; }
    } else if (focusNum) {
        float nv;
        if (!evalNumber(editBuf, &nv)) {
            // 読めない時は前の値のまま (0 にしない)
            if (editBuf[0]) setStatus(T("数として読めなかったので、前の値に戻しました (例: 100、1280/2、64*3)"));
            nv = *focusNum;
        }
        if (!isfinite(nv)) nv = *focusNum;   // 1e300 など float に入りきらない数
        if (nv < focusMin) nv = focusMin; if (nv > focusMax) nv = focusMax;
        if (nv != *focusNum) { checkpoint(); *focusNum = nv; lastCommittedId = focusId; }
    }
    focusId = 0; focusStr = NULL; focusNum = NULL;
}

// 文字欄のカーソル位置 (editBuf の中のバイト位置) と「全部選択」
static int editCaret = 0, caretOwner = -1;
static bool editSelAll = false;
static float editScroll = 0;
static bool ctrlDown(void) { return IsKeyDown(KEY_LEFT_CONTROL) || IsKeyDown(KEY_RIGHT_CONTROL); }
static bool keyHit(int k) { return IsKeyPressed(k) || IsKeyPressedRepeat(k); }
// 入力欄が切り替わったら、カーソルは最後へ (数値欄は全部選択して、打てばそのまま置き換わる)
static void caretSync(void) {
    int len = (int)strlen(editBuf);
    if (caretOwner != focusId) { caretOwner = focusId; editCaret = len; editSelAll = focusNum != NULL; editScroll = 0; }
    if (editCaret < 0) editCaret = 0;
    if (editCaret > len) editCaret = len;
}
static int utf8Prev(const char *s, int i) { if (i <= 0) return 0; do { i--; } while (i > 0 && ((unsigned char)s[i] & 0xC0) == 0x80); return i; }
static int utf8Next(const char *s, int i) { int len = (int)strlen(s); if (i >= len) return len; do { i++; } while (i < len && ((unsigned char)s[i] & 0xC0) == 0x80); return i; }
// 選択中なら消してから入れる
static void editInsert(const char *u, int sz, int cap) {
    if (editSelAll) { editBuf[0] = 0; editCaret = 0; editSelAll = false; }
    int len = (int)strlen(editBuf);
    if (len + sz >= cap - 1 || len + sz >= (int)sizeof editBuf - 1) return;
    memmove(editBuf + editCaret + sz, editBuf + editCaret, len - editCaret + 1);
    memcpy(editBuf + editCaret, u, sz);
    editCaret += sz;
}
static void editErase(int from, int to) {
    if (to <= from) return;
    memmove(editBuf + from, editBuf + to, strlen(editBuf + to) + 1);
    editCaret = from;
}

static void editKeys(int cap) {
    caretSync();
    int c;
    while ((c = GetCharPressed()) > 0) {
        int sz = 0; const char *u = CodepointToUTF8(c, &sz);
        editInsert(u, sz, cap);
        caretTime = GetTime();
    }
    int len = (int)strlen(editBuf);
    if (keyHit(KEY_BACKSPACE)) {
        if (editSelAll) { editBuf[0] = 0; editCaret = 0; editSelAll = false; }
        else editErase(utf8Prev(editBuf, editCaret), editCaret);
        caretTime = GetTime();
    }
    if (keyHit(KEY_DELETE)) {
        if (editSelAll) { editBuf[0] = 0; editCaret = 0; editSelAll = false; }
        else editErase(editCaret, utf8Next(editBuf, editCaret));
        caretTime = GetTime();
    }
    if (keyHit(KEY_LEFT))  { editCaret = editSelAll ? 0 : utf8Prev(editBuf, editCaret); editSelAll = false; caretTime = GetTime(); }
    if (keyHit(KEY_RIGHT)) { editCaret = editSelAll ? len : utf8Next(editBuf, editCaret); editSelAll = false; caretTime = GetTime(); }
    if (IsKeyPressed(KEY_HOME)) { editCaret = 0; editSelAll = false; caretTime = GetTime(); }
    if (IsKeyPressed(KEY_END))  { editCaret = (int)strlen(editBuf); editSelAll = false; caretTime = GetTime(); }
    if (ctrlDown() && IsKeyPressed(KEY_A)) { editSelAll = true; editCaret = (int)strlen(editBuf); }
    if (ctrlDown() && IsKeyPressed(KEY_C) && editSelAll) SetClipboardText(editBuf);
    if (ctrlDown() && IsKeyPressed(KEY_X) && editSelAll) { SetClipboardText(editBuf); editBuf[0] = 0; editCaret = 0; editSelAll = false; }
    if (ctrlDown() && IsKeyPressed(KEY_V)) {
        const char *cb = GetClipboardText();
        if (cb) for (const char *p = cb; *p; p++) {
            if (*p == '\n' || *p == '\r') continue;
            editInsert(p, 1, cap);
        }
        caretTime = GetTime();
    }
    if (IsKeyPressed(KEY_ENTER) || IsKeyPressed(KEY_KP_ENTER) || IsKeyPressed(KEY_TAB)) commitFocus();
    else if (IsKeyPressed(KEY_ESCAPE)) { focusId = 0; focusStr = NULL; focusNum = NULL; }
}

// 文字の大きさ (オプションの「文字の大きさ」をかける)
// uiMul: 画面ごとに部品全体を大きくする倍率 (起動画面で使う)
static float uiMul = 1;
static float TS(float size) { return size * g_set.textScale * uiMul; }
// 文字の幅
static float tw(const char *s, float size) { return font_measure(s, TS(size)).x; }

// 大きくした分だけ上にずらして、行の真ん中に来るようにする
static void txt(const char *s, float x, float y, float size, Color c) { font_draw(s, x, y - (TS(size) - size * uiMul) / 2, TS(size), c); }

static void txtCenter(const char *s, Rectangle r, float size, Color c) {
    Vector2 m = font_measure(s, TS(size));
    font_draw(s, r.x + (r.width - m.x) / 2, r.y + (r.height - m.y) / 2, TS(size), c);
}

// 枠に入りきらない時は文字を小さくする (翻訳で長くなった時用)
static void txtCenterFit(const char *s, Rectangle r, float size, Color c) {
    float sz = TS(size);
    float w = font_measure(s, sz).x;
    if (w > r.width - 10) sz = fmaxf(10, sz * (r.width - 10) / w);
    Vector2 m = font_measure(s, sz);
    font_draw(s, r.x + (r.width - m.x) / 2, r.y + (r.height - m.y) / 2, sz, c);
}

static void drawEditBox(Rectangle r, const char *show, bool focused, bool h) {
    DrawRectangleRounded(r, 0.2f, 6, C_WHITE);
    DrawRectangleRoundedLinesEx(r, 0.2f, 6, focused ? 2 : 1, focused ? C_CYAN : (h ? C_CYAN_MID : C_BORDER));
    ui_clip_begin(r.x + 2, r.y, r.width - 4, r.height);
    float w = tw(show, 16);
    float ox = r.x + 8;
    if (focused && show == editBuf) {
        caretSync();
        float room = r.width - 18;
        // クリックした所にカーソルを置く
        if (h && mPressed) {
            float best = 1e9f; int at = 0;
            for (int i = 0;; i = utf8Next(editBuf, i)) {
                char t[sizeof editBuf]; memcpy(t, editBuf, i); t[i] = 0;
                float d = fabsf(r.x + 8 - editScroll + tw(t, 16) - mouse.x);
                if (d < best) { best = d; at = i; }
                if (!editBuf[i]) break;
            }
            editCaret = at; editSelAll = false; caretTime = GetTime(); mouseUsed = true;
        }
        char pre[sizeof editBuf]; memcpy(pre, editBuf, editCaret); pre[editCaret] = 0;
        float cw = tw(pre, 16);
        // カーソルが枠からはみ出さないように横にずらす
        if (cw - editScroll > room) editScroll = cw - room;
        if (cw - editScroll < 0) editScroll = cw;
        if (w - editScroll < room) editScroll = fmaxf(0, w - room);
        ox = r.x + 8 - editScroll;
        if (editSelAll && show[0]) DrawRectangle((int)ox - 1, (int)r.y + 5, (int)w + 3, (int)r.height - 10, C_CYAN_MID);
        txt(show, ox, r.y + (r.height - 16 * uiMul) / 2 - 1, 16, C_TEXT);
        if (fmod(GetTime() - caretTime, 1.0) < 0.55) DrawRectangle((int)(ox + cw), (int)r.y + 6, 2, (int)r.height - 12, C_CYAN);
        ime_draw(ox + cw, r.y + 4, r.height - 8, TS(16));
    } else {
        txt(show, ox, r.y + (r.height - 16 * uiMul) / 2 - 1, 16, C_TEXT);
    }
    ui_clip_end();
}

// はみ出す文字を「…」で切る
static void txtFit(const char *s, float x, float y, float size, Color c, float maxW) {
    if (tw(s, size) <= maxW) { txt(s, x, y, size, c); return; }
    char buf[512]; snprintf(buf, sizeof buf, "%s", s);
    int len = (int)strlen(buf);
    while (len > 0) {
        do { len--; } while (len > 0 && ((unsigned char)buf[len] & 0xC0) == 0x80);
        buf[len] = 0;
        char t[520]; snprintf(t, sizeof t, "%s…", buf);
        if (tw(t, size) <= maxW) { txt(t, x, y, size, c); return; }
    }
}

static Rectangle uiClip = { -1e6f, -1e6f, 2e6f, 2e6f };
static bool hover(Rectangle r) { return uiInput && CheckCollisionPointRec(mouse, r) && CheckCollisionPointRec(mouse, uiClip); }

static void tip(Rectangle r, const char *h) { if (hover(r)) hintText = h; }

enum { BS_NORMAL, BS_PRIMARY, BS_DANGER, BS_GHOST, BS_TAB_ON, BS_TAB_OFF };

static bool button(int id, Rectangle r, const char *label, int style) {
    bool h = hover(r);
    if (h && mPressed) { activeId = id; mouseUsed = true; }
    bool clicked = false;
    if (activeId == id && mReleased) { if (h) clicked = true; activeId = 0; }
    bool down = activeId == id && h;
    Color bg = C_WHITE, fg = C_TEXT, bd = C_BORDER;
    switch (style) {
        case BS_PRIMARY: bg = down ? C_CYAN_DARK : (h ? (Color){ 0, 0x84, 0xA6, 255 } : C_CYAN); fg = C_WHITE; bd = bg; break;
        case BS_DANGER:  bg = h ? (Color){ 0xFD, 0xEC, 0xEE, 255 } : C_WHITE; fg = C_DANGER; bd = h ? C_DANGER : C_BORDER; break;
        case BS_GHOST:   bg = h ? C_CYAN_LIGHT : (Color){ 0, 0, 0, 0 }; fg = C_TEXT; bd = bg; break;
        case BS_TAB_ON:  bg = C_WHITE; fg = C_CYAN_DARK; bd = C_WHITE; break;
        case BS_TAB_OFF: bg = h ? C_CYAN_LIGHT : C_PANEL; fg = C_SUB; bd = bg; break;
        default:         bg = down ? C_CYAN_MID : (h ? C_CYAN_LIGHT : C_WHITE); fg = C_TEXT; bd = h ? C_CYAN : C_BORDER; break;
    }
    if (style == BS_TAB_ON || style == BS_TAB_OFF) {
        DrawRectangleRec(r, bg);
        if (style == BS_TAB_ON) DrawRectangle((int)r.x, (int)(r.y + r.height - 3), (int)r.width, 3, C_CYAN);
    } else {
        DrawRectangleRounded(r, 0.25f, 6, bg);
        if (bd.a) DrawRectangleRoundedLinesEx(r, 0.25f, 6, 1, bd);
    }
    txtCenterFit(label, r, 16, fg);
    return clicked;
}

// 文字入力。確定したら true (buf は入力中もずっと有効な場所であること)
static bool textField(int id, Rectangle r, char *buf, int cap) {
    bool h = hover(r);
    if (lastCommittedId == id) { lastCommittedId = 0; drawEditBox(r, buf, false, h); return true; }
    if (h && mPressed && focusId != id) {
        commitFocus();
        focusId = id; focusStr = buf; focusCap = cap; focusNum = NULL;
        snprintf(editBuf, sizeof editBuf, "%s", buf);
        caretTime = GetTime();
        mouseUsed = true;
    }
    bool focused = focusId == id;
    if (focused) { focusRect = r; focusStr = buf; editKeys(cap); }
    focused = focusId == id;
    bool committed = lastCommittedId == id;
    if (committed) lastCommittedId = 0;
    drawEditBox(r, focused ? editBuf : buf, focused, h);
    return committed;
}

// 数値入力: 左右にドラッグで変更 / クリックで直接入力
static bool numberField(int id, Rectangle r, float *v, float step, float minV, float maxV) {
    bool h = hover(r);
    bool changed = false;
    if (lastCommittedId == id) { lastCommittedId = 0; changed = true; }
    if (focusId == id) {
        focusRect = r; focusNum = v;
        editKeys(32);
        drawEditBox(r, focusId == id ? editBuf : "", focusId == id, h);
        if (lastCommittedId == id) { lastCommittedId = 0; changed = true; }
        return changed;
    }
    if (h) { SetMouseCursor(MOUSE_CURSOR_RESIZE_EW); hintText = T("左右にドラッグで数値を変更、クリックで直接入力できます"); }
    if (h && mPressed) { activeId = id; dragStart = mouse; dragStartVal = *v; dragMoved = false; mouseUsed = true; }
    if (activeId == id) {
        float dx = mouse.x - dragStart.x;
        if (!dragMoved && fabsf(dx) > 3) { dragMoved = true; checkpoint(); }
        if (dragMoved) {
            float nv = dragStartVal + roundf(dx / 2) * step;
            if (nv < minV) nv = minV; if (nv > maxV) nv = maxV;
            if (nv != *v) { *v = nv; changed = true; }
        }
        if (mReleased) {
            activeId = 0;
            if (!dragMoved) { commitFocus(); focusId = id; focusNum = v; focusStr = NULL; focusMin = minV; focusMax = maxV; focusRect = r; snprintf(editBuf, sizeof editBuf, "%g", *v); caretTime = GetTime(); }
        }
    }
    DrawRectangleRounded(r, 0.2f, 6, activeId == id ? C_CYAN_LIGHT : C_WHITE);
    DrawRectangleRoundedLinesEx(r, 0.2f, 6, 1, (h || activeId == id) ? C_CYAN : C_BORDER);
    char s[64]; snprintf(s, sizeof s, "%g", roundf(*v * 100) / 100);
    txt(s, r.x + 8, r.y + (r.height - 16) / 2 - 1, 16, C_TEXT);
    // ドラッグできる印
    DrawTriangle((Vector2){ r.x + r.width - 14, r.y + r.height / 2 }, (Vector2){ r.x + r.width - 9, r.y + r.height / 2 + 4 }, (Vector2){ r.x + r.width - 9, r.y + r.height / 2 - 4 }, C_CYAN_MID);
    DrawTriangle((Vector2){ r.x + r.width - 4, r.y + r.height / 2 }, (Vector2){ r.x + r.width - 7, r.y + r.height / 2 - 4 }, (Vector2){ r.x + r.width - 7, r.y + r.height / 2 + 4 }, C_CYAN_MID);
    return changed;
}

static bool noUndo = false;   // オプション画面などシーンと関係ない所では true
static bool checkbox(int id, float x, float y, bool *v, const char *label) {
    Rectangle box = { x, y, 20, 20 };
    Rectangle all = { x, y, 28 + tw(label, 16), 20 };
    bool h = hover(all);
    if (h && mPressed) { activeId = id; mouseUsed = true; }
    bool changed = false;
    if (activeId == id && mReleased) { activeId = 0; if (h) { if (!noUndo) checkpoint(); *v = !*v; changed = true; } }
    DrawRectangleRounded(box, 0.3f, 6, *v ? C_CYAN : C_WHITE);
    DrawRectangleRoundedLinesEx(box, 0.3f, 6, 1, *v ? C_CYAN : (h ? C_CYAN : C_BORDER));
    if (*v) {
        DrawLineEx((Vector2){ x + 5, y + 10 }, (Vector2){ x + 9, y + 14 }, 2.5f, C_WHITE);
        DrawLineEx((Vector2){ x + 9, y + 14 }, (Vector2){ x + 15, y + 6 }, 2.5f, C_WHITE);
    }
    txt(label, x + 28, y + 1, 16, C_TEXT);
    return changed;
}

// ---- ドロップダウン (一覧は最後に一番上へ描く) ----
static int ddOpen = 0; static Rectangle ddRect; static char **ddItems = NULL; static int ddCount = 0;
static int ddResultId = 0, ddResult = -1; static float ddScroll = 0; static bool ddJustOpened = false;

static void ddFree(void) { for (int i = 0; i < ddCount; i++) free(ddItems[i]); free(ddItems); ddItems = NULL; ddCount = 0; }

static bool dropdown(int id, Rectangle r, const char *current, const char **items, int n, int *chosen) {
    if (ddResultId == id) { *chosen = ddResult; ddResultId = 0; return true; }
    bool h = hover(r);
    if (h && mPressed) {
        mouseUsed = true;
        ddFree();
        ddOpen = id; ddRect = r; ddCount = n; ddScroll = 0; ddJustOpened = true;
        ddItems = calloc(n + 1, sizeof(char *));
        for (int i = 0; i < n; i++) ddItems[i] = strdup(items[i]);
    }
    DrawRectangleRounded(r, 0.2f, 6, C_WHITE);
    DrawRectangleRoundedLinesEx(r, 0.2f, 6, 1, (h || ddOpen == id) ? C_CYAN : C_BORDER);
    txtFit(current, r.x + 8, r.y + (r.height - 16) / 2 - 1, 16, current[0] ? C_TEXT : C_SUB, r.width - 30);
    float cx = r.x + r.width - 14, cy = r.y + r.height / 2;
    DrawTriangle((Vector2){ cx - 5, cy - 2 }, (Vector2){ cx, cy + 4 }, (Vector2){ cx + 5, cy - 2 }, C_CYAN);
    return false;
}

static void dropdownOverlay(void) {
    if (!ddOpen) return;
    float itemH = 30;
    float hgt = fminf(ddCount * itemH + 8, 320);
    Rectangle box = { ddRect.x, ddRect.y + ddRect.height + 4, ddRect.width, hgt };
    if (box.y + box.height > scrH - 8) box.y = ddRect.y - hgt - 4;
    DrawRectangleRounded((Rectangle){ box.x + 2, box.y + 3, box.width, box.height }, 0.06f, 6, (Color){ 0, 60, 80, 30 });
    DrawRectangleRounded(box, 0.06f, 6, C_WHITE);
    DrawRectangleRoundedLinesEx(box, 0.06f, 6, 1, C_CYAN_MID);
    bool inBox = CheckCollisionPointRec(mouse, box);
    if (inBox) {
        ddScroll -= GetMouseWheelMove() * 30;
        float maxS = fmaxf(0, ddCount * itemH + 8 - hgt);
        if (ddScroll < 0) ddScroll = 0; if (ddScroll > maxS) ddScroll = maxS;
    }
    ui_clip_begin((int)box.x, (int)box.y + 4, (int)box.width, (int)box.height - 8);
    for (int i = 0; i < ddCount; i++) {
        Rectangle it = { box.x + 4, box.y + 4 + i * itemH - ddScroll, box.width - 8, itemH };
        bool h = inBox && CheckCollisionPointRec(mouse, it);
        if (h) DrawRectangleRounded(it, 0.2f, 6, C_CYAN_LIGHT);
        txtFit(strchr(ddItems[i], '/') ? GetFileName(ddItems[i]) : ddItems[i], it.x + 8, it.y + 6, 16, h ? C_CYAN_DARK : C_TEXT, it.width - 12);
        if (h && mPressed) { ddResultId = ddOpen; ddResult = i; }
    }
    ui_clip_end();
    if (mPressed && !ddJustOpened) { ddOpen = 0; mouseUsed = true; }
    ddJustOpened = false;
}

// ============================================================
// オブジェクト操作
// ============================================================
static void uniqueName(const char *base, char *out, size_t n) {
    snprintf(out, n, "%s", base);
    for (int k = 2; ; k++) {
        bool used = false;
        for (int i = 0; i < objCount; i++) if (strcmp(objs[i].name, out) == 0) { used = true; break; }
        if (!used) return;
        snprintf(out, n, "%s%d", base, k);
    }
}

static Vector2 viewCenterWorld(void) {
    return GetScreenToWorld2D((Vector2){ viewRect.x + viewRect.width / 2, viewRect.y + viewRect.height / 2 }, cam);
}

static float snapv(float v) { return (snapOn && !IsKeyDown(KEY_LEFT_ALT)) ? roundf(v / GRID) * GRID : roundf(v); }

static void addObject(ObjType t, Vector2 at, const char *image) {
    checkpoint();
    Obj o; memset(&o, 0, sizeof o);
    o.type = t; o.visible = true; o.size = 32; o.color = WHITE;
    switch (t) {
        case OT_RECT:   o.w = 96; o.h = 96; o.color = C_CYAN; uniqueName(T("四角"), o.name, sizeof o.name); break;
        case OT_CIRCLE: o.w = 80; o.h = 80; o.color = (Color){ 253, 224, 40, 255 }; uniqueName(T("丸"), o.name, sizeof o.name); break;
        case OT_TEXT:   o.color = C_TEXT; snprintf(o.text, sizeof o.text, "%s", T("テキスト")); o.w = 128; o.h = 32; uniqueName(T("文字"), o.name, sizeof o.name); break;
        case OT_IMAGE: {
            snprintf(o.image, sizeof o.image, "%s", image ? image : "");
            Texture2D *tx = getTex(o.image);
            o.w = tx ? (float)tx->width : 64; o.h = tx ? (float)tx->height : 64;
            uniqueName(GetFileNameWithoutExt(o.image), o.name, sizeof o.name);
        } break;
    }
    o.x = snapv(at.x - o.w / 2); o.y = snapv(at.y - o.h / 2);
    addObjRaw(o);
    sel = objCount - 1;
}

static void deleteSelected(void) {
    if (sel < 0 || sel >= objCount) return;
    checkpoint();
    memmove(&objs[sel], &objs[sel + 1], sizeof(Obj) * (objCount - sel - 1));
    objCount--;
    if (sel >= objCount) sel = objCount - 1;
    setStatus(T("オブジェクトを削除しました (Ctrl+Z で戻せます)"));
}

// 同じ名前にならないよう、末尾の数字を外してから番号を振る
static void renameCopy(Obj *o) {
    char base[128]; snprintf(base, sizeof base, "%s", o->name);
    int L2 = (int)strlen(base); while (L2 > 0 && isdigit((unsigned char)base[L2 - 1])) base[--L2] = 0;
    if (!base[0]) snprintf(base, sizeof base, "%s", T("オブジェクト"));
    uniqueName(base, o->name, sizeof o->name);
}

static void duplicateSelected(void) {
    if (sel < 0) return;
    checkpoint();
    Obj o = objs[sel];
    renameCopy(&o);
    o.x += GRID; o.y += GRID;
    addObjRaw(o);
    sel = objCount - 1;
}

// コピー・貼り付け (Ctrl+C / Ctrl+X / Ctrl+V)。別のシーンにも貼れる
static Obj clipObj; static bool hasClip = false; static char clipScene[64] = "";
static void copySelected(bool cut) {
    if (sel < 0 || sel >= objCount) return;
    clipObj = objs[sel]; hasClip = true;
    snprintf(clipScene, sizeof clipScene, "%s", sceneName);
    if (cut) { deleteSelected(); setStatus(T("切り取りました (Ctrl+V で貼り付け。別のシーンにも貼れます)")); }
    else setStatus(T("コピーしました (Ctrl+V で貼り付け。別のシーンにも貼れます)"));
}
static void pasteClip(void) {
    if (!hasClip) return;
    checkpoint();
    Obj o = clipObj;
    bool sameScene = strcmp(clipScene, sceneName) == 0;
    bool taken = false;
    for (int i = 0; i < objCount; i++) if (strcmp(objs[i].name, o.name) == 0) taken = true;
    if (taken) renameCopy(&o);
    if (sameScene && taken) { o.x += GRID; o.y += GRID; clipObj.x = o.x; clipObj.y = o.y; }   // 続けて貼ると少しずつずれる
    addObjRaw(o);
    sel = objCount - 1;
    setStatus(T("貼り付けました"));
}

static void moveSelected(int dir) {
    int to = sel + dir;
    if (sel < 0 || to < 0 || to >= objCount) return;
    checkpoint();
    Obj t = objs[sel]; objs[sel] = objs[to]; objs[to] = t; sel = to;
}

// 文字の物の w・h (クリックや当たりの範囲) を文字に合わせる。文字か大きさを変えた時だけ。
// 毎フレーム合わせると、手で広げた当たりの範囲 (ボタンにする文字など) が保存のたびに縮んでしまう
static void updateTextSizes(void) {
    for (int i = 0; i < objCount; i++) if (objs[i].type == OT_TEXT) {
        unsigned h = textHash(objs[i].text) | 1;   // 0 は「まだ合わせていない」
        if (objs[i].fitHash == h && objs[i].fitSize == objs[i].size) continue;
        objFont(&objs[i], 1);
        Vector2 m = font_measure(objs[i].text[0] ? objs[i].text : " ", objs[i].size);
        objFont(&objs[i], 0);
        objs[i].w = roundf(m.x); objs[i].h = roundf(m.y);
        objs[i].fitHash = h; objs[i].fitSize = objs[i].size;
    }
}

// プロジェクトのフォント (font.ttf) を入れかえた時: 文字の物のうち、w・h が前のフォントの文字の大きさのまま
// (手で広げていない) ものだけ、新しいフォントで合わせ直す
static void refontProject(void) {
    bool *fitted = calloc(objCount + 1, sizeof(bool));
    for (int i = 0; i < objCount; i++) {
        fitted[i] = false;
        if (objs[i].type != OT_TEXT) continue;
        font_use_game(1);
        Vector2 m = font_measure(objs[i].text[0] ? objs[i].text : " ", objs[i].size);
        font_use_game(0);
        fitted[i] = fabsf(objs[i].w - roundf(m.x)) < 1.5f && fabsf(objs[i].h - roundf(m.y)) < 1.5f;
    }
    font_game_init(projDir, i18n_current(), projGameFont(&projFpx), projGameFont(&projFbase));
    for (int i = 0; i < objCount; i++) if (fitted[i]) objs[i].fitHash = 0;
    free(fitted);
}

// ============================================================
// 実行・書き出し
// ============================================================
static bool playing = false;
static bool swallowMouse = false;  // 停止ボタンを押した指を離すまでクリックを無視
static bool embedRun(void) {
#if defined(HOPLA_IOS)
    return true;
#else
    return getenv("HOPLA_EMBED") != NULL;
#endif
}

// ============================================================
// エラーの案内 (ゲームで起きたエラーや書き間違いを、分かる言葉で出す)
// ============================================================
static bool errShow = false;
static ErrInfo errInfo;
static bool errFromRun = false;   // ゲームの実行中に起きたもの (直ったら自動で消す)
static bool errPrecheck = false;  // 実行の前のチェックで見つかったもの
static long errFileTime = 0;
static double errCheckTime = 0;

static const char *errFilePath(void) { return pj(".hopla_error.txt"); }

static void showError(const char *msg, bool fromRun, bool precheck) {
    err_analyze(msg, projDir, &errInfo);
    if (strcmp(errInfo.id, "find_nil") == 0) {   // シーンのオブジェクトの名前から、近いものを「もしかして」に出す
        int bd = 99; const char *best = NULL;
        for (int i = 0; i < objCount; i++) {
            if (strcmp(objs[i].name, errInfo.name) == 0) continue;
            int d = api_name_dist(errInfo.name, objs[i].name);
            if (d < bd) { bd = d; best = objs[i].name; }
        }
        int lim = (int)strlen(errInfo.name) / 2; if (lim < 2) lim = 2;
        if (best && bd <= lim) snprintf(errInfo.suggest, sizeof errInfo.suggest, "%s", best);
    }
    errShow = true; errFromRun = fromRun; errPrecheck = precheck;
}

// 書きまちがいで読めなかった project.lua / シーンを見張り、直されたら読み直す
static void pollBrokenFiles(void) {
    if (!(projBroken || sceneBroken) || !projDir[0] || GetTime() - brokenCheckT < 1.0) return;
    brokenCheckT = GetTime();
    bool fixed = false;
    if (projBroken && GetFileModTime(pj("project.lua")) != projBrokenT) {
        loadProjectFile();
        if (!projBroken) { fixed = true; char t[300]; snprintf(t, sizeof t, "Hopla - %s", proj.title); SetWindowTitle(t); }
    }
    char rel[256]; snprintf(rel, sizeof rel, "scenes/%s.lua", sceneName);
    if (sceneBroken && GetFileModTime(pj(rel)) != sceneBrokenT) {
        if (dirty) saveScene();   // 読み直す前に、今の内容を予備に残す (rescue)
        char nm[64]; snprintf(nm, sizeof nm, "%s", sceneName);
        loadScene(nm);
        if (!sceneBroken) fixed = true;
    }
    if (fixed && !projBroken && !sceneBroken) { errShow = false; setStatus(T("直ったので読み直しました")); }
}

// ゲームが書き出したエラーのファイルを見張る
static void pollErrorFile(void) {
    if (GetTime() - errCheckTime < 0.4) return;
    errCheckTime = GetTime();
    const char *p = errFilePath();
    if (FileExists(p)) {
        long t = GetFileModTime(p);
        if (t != errFileTime) {
            errFileTime = t;
            char *tx = hopla_load_text(p);
            if (tx) { showError(tx, true, false); UnloadFileText(tx); }
        }
    } else if (errFileTime) {
        errFileTime = 0;
        if (errShow && errFromRun) { errShow = false; setStatus(T("エラーが直りました!")); }
    }
}

// スクリプトの書き間違いを調べる (見つかったら true)
static bool checkScripts(void) {
    lua_State *l = luaL_newstate();
    bool bad = false;
    const char *files[260]; int n = 0;
    if (FileExists(pj("main.lua"))) files[n++] = "main.lua";
    for (int i = 0; i < scriptCount && n < 260; i++) files[n++] = scriptList[i];
    for (int i = 0; i < n && !bad; i++) {
        char *t = hopla_load_text(pj(files[i]));
        if (!t) continue;
        char name[300]; snprintf(name, sizeof name, "@%s", files[i]);
        if (luaL_loadbufferx(l, t, strlen(t), name, "t") != LUA_OK) { showError(lua_tostring(l, -1), false, true); bad = true; }
        lua_settop(l, 0);
        UnloadFileText(t);
    }
    lua_close(l);
    // 付けたスクリプトのファイルが無い
    for (int i = 0; i < objCount && !bad; i++) {
        if (objs[i].script[0] && !FileExists(pj(objs[i].script))) {
            char m[600]; snprintf(m, sizeof m, T("「%s」に付いているスクリプト %s が見つかりません"), objs[i].name, objs[i].script);
            showError(m, false, true); bad = true;
        }
    }
    return bad;
}

static void runGameEx(bool force) {
    code_save();
    saveScene();
    scanAssets();
    if (!force && g_set.checkBeforeRun && checkScripts()) { setStatus(T("実行する前に直したほうがいい所が見つかりました")); return; }
    errShow = false;
    remove(errFilePath()); errFileTime = 0;
    if (embedRun()) {
        commitFocus();
        game_begin(projDir, 1);
        playing = true;
        return;
    }
    if (plat_spawn_run(plat_self_exe(), projDir)) setStatus(T("ゲームを起動しました (ゲームの画面を閉じると終わります)"));
    else setStatus(T("ゲームを起動できませんでした"));
}
static void runGame(void) { runGameEx(false); }

// 写せたら true。別名に書いてから入れかえるので、失敗しても前のファイルは壊れない
// (Windows で、書き出したゲームを起動したままだと exe を入れかえられずに失敗する)
static bool copyFile(const char *src, const char *dst) {
    int size = 0; unsigned char *d = LoadFileData(src, &size);
    if (!d) return FileExists(src) && GetFileLength(src) == 0 && plat_write_file(dst, "", 0);   // 空のファイルも写す
    bool ok = plat_write_file(dst, d, (size_t)size);
    UnloadFileData(d);
    return ok;
}

// プロジェクトのファイルの一覧 (export フォルダと . で始まる物は除く)。rel は projDir からの場所
typedef struct { char full[2048]; char rel[1024]; } PFile;
static PFile *projectFiles(int *count) {
    FilePathList fl = LoadDirectoryFilesEx(projDir, NULL, true);
    PFile *list = malloc(sizeof(PFile) * (fl.count + 1));
    int n = 0;
    size_t pl = strlen(projDir);
    for (unsigned i = 0; i < fl.count; i++) {
        const char *rel = fl.paths[i] + pl;
        while (*rel == '/' || *rel == '\\') rel++;
        if (strncmp(rel, "export", 6) == 0 && (rel[6] == '/' || rel[6] == '\\' || rel[6] == 0)) continue;
        bool hidden = rel[0] == '.' || strstr(rel, "/.") || strstr(rel, "\\.");
        if (hidden || !rel[0]) continue;
        snprintf(list[n].full, sizeof list[n].full, "%s", fl.paths[i]);
        snprintf(list[n].rel, sizeof list[n].rel, "%s", rel);
        for (char *c = list[n].rel; *c; c++) if (*c == '\\') *c = '/';
        n++;
    }
    UnloadDirectoryFiles(fl);
    *count = n;
    return list;
}

static char exportDir[2048] = "";   // 最後に書き出したフォルダ
static void exportSafeName(char *safe, size_t cap) {
    snprintf(safe, cap, "%s", proj.title[0] ? proj.title : "game");
    for (char *c = safe; *c; c++) if (strchr("\\/:*?\"<>|", *c) || (unsigned char)*c < 32) *c = '_';
    // Windows で使えない名前を避ける: 終わりの空白・点 (".." だとプロジェクトのフォルダに書いてしまう)、CON・NUL など
    size_t n = strlen(safe);
    while (n > 0 && (safe[n - 1] == ' ' || safe[n - 1] == '.')) safe[--n] = 0;
    char *b = safe; while (*b == ' ') b++;
    if (b != safe) memmove(safe, b, strlen(b) + 1);
    if (!safe[0]) snprintf(safe, cap, "game");
    static const char *RES[] = { "CON", "PRN", "AUX", "NUL", "COM1", "COM2", "COM3", "COM4", "COM5", "COM6", "COM7", "COM8", "COM9",
                                 "LPT1", "LPT2", "LPT3", "LPT4", "LPT5", "LPT6", "LPT7", "LPT8", "LPT9" };
    char stem[16]; size_t k = 0;
    for (; safe[k] && safe[k] != '.' && k < sizeof stem - 1; k++) stem[k] = (char)toupper((unsigned char)safe[k]);
    stem[k] = 0;
    for (size_t i = 0; i < sizeof RES / sizeof RES[0]; i++)
        if (strcmp(stem, RES[i]) == 0 && strlen(safe) + 2 < cap) { memmove(safe + 1, safe, strlen(safe) + 1); safe[0] = '_'; break; }
}

// 前の書き出しで Hopla が置いたファイルの一覧 (書き出し先の .hopla_export)。
// 今回のプロジェクトに無いもの (消した画像やシーン) だけを消す。自分で足したファイルには さわらない
static void exportPrune(const char *out, char **keep, int nkeep) {
    char mf[2200]; snprintf(mf, sizeof mf, "%s/.hopla_export", out);
    char *old = hopla_load_text(mf);
    if (old) {
        char *save = NULL;
        for (char *line = strtok_r(old, "\r\n", &save); line; line = strtok_r(NULL, "\r\n", &save)) {
            if (!line[0] || line[0] == '/' || line[0] == '\\' || strchr(line, ':') || strstr(line, "..")) continue;   // 書き出し先の外は さわらない
            bool still = false;
            for (int i = 0; i < nkeep && !still; i++) still = strcmp(keep[i], line) == 0;
            if (!still) { char f[3300]; snprintf(f, sizeof f, "%s/%s", out, line); if (FileExists(f)) remove(f); }
        }
        UnloadFileText(old);
    }
    SB b = { 0 };
    for (int i = 0; i < nkeep; i++) sbAdd(&b, "%s\n", keep[i]);
    plat_write_text(mf, b.buf ? b.buf : "");
    free(b.buf);
}

// Windows 用: exe と素材のフォルダ
static void exportGame(void) {
    saveScene();
    char safe[128]; exportSafeName(safe, sizeof safe);
    char out[2048]; snprintf(out, sizeof out, "%s/export/%s", projDir, safe);
    MakeDirectory(out);
    int n = 0, failed = 0; PFile *fs = projectFiles(&n);   // maps・models など、どのフォルダも持っていく
    for (int i = 0; i < n; i++) {
        char d[3100]; snprintf(d, sizeof d, "%s/%s", out, fs[i].rel);
        MakeDirectory(GetDirectoryPath(d));
        if (!copyFile(fs[i].full, d)) failed++;
    }
    const char *self = plat_self_exe();
    char exeDst[2048];
#ifdef _WIN32
    snprintf(exeDst, sizeof exeDst, "%s/%s.exe", out, safe);
#else
    snprintf(exeDst, sizeof exeDst, "%s/%s", out, safe);
#endif
    bool exeOk = copyFile(self, exeDst);
#ifndef _WIN32
    if (exeOk) chmod(exeDst, 0755);   // 実行できるように
#endif
    char lic[2048]; snprintf(lic, sizeof lic, "%sTHIRD_PARTY_LICENSES.txt", GetApplicationDirectory());
    if (FileExists(lic)) { char d[2048]; snprintf(d, sizeof d, "%s/THIRD_PARTY_LICENSES.txt", out); copyFile(lic, d); }
    char mk[2048]; snprintf(mk, sizeof mk, "%s/hopla_play.txt", out);
    // この印が無いと、配った exe がゲームではなくエディタとして開いてしまうので、書けなかったら失敗に数える
    if (!plat_write_text(mk, "If this file exists, the exe in this folder starts the game instead of the editor.\nこのファイルがあると、同じフォルダの exe はエディタではなくゲームとして起動します。\nMade with Hopla\n")) failed++;
    char rd[2100]; snprintf(rd, sizeof rd, "%s/README.txt", out);
    SaveFileText(rd,
        "Made with Hopla\n"
        "\n"
        "- 遊び方: exe をダブルクリックします。\n"
        "- 青い画面で「Windows によって PC が保護されました」と出たら、「詳細情報」→「実行」を押してください。\n"
        "  (有料の電子署名を付けていないため、初めての時だけ出ます。「実行」が出ない時は、zip を右クリック →\n"
        "  「プロパティ」→「許可する」にチェック → OK のあと、展開し直してください)\n"
        "\n"
        "- How to play: double-click the exe.\n"
        "- If a blue \"Windows protected your PC\" screen appears, press \"More info\" then \"Run anyway\".\n"
        "  (It appears only the first time, because the game has no paid code signature. If \"Run anyway\" is missing,\n"
        "  right-click the zip -> Properties -> check \"Unblock\" -> OK, then extract it again.)\n");
    {   // 前の書き出しの残り (今は無い素材やシーン) を消す。配るフォルダに消したはずの物が残らないように
        char **keep = malloc(sizeof(char *) * (n + 4)); int nk = 0;
        for (int i = 0; i < n; i++) keep[nk++] = fs[i].rel;
        keep[nk++] = (char *)GetFileName(exeDst);
        keep[nk++] = "THIRD_PARTY_LICENSES.txt"; keep[nk++] = "hopla_play.txt"; keep[nk++] = "README.txt";
        exportPrune(out, keep, nk);
        free(keep);
    }
    free(fs);
    snprintf(exportDir, sizeof exportDir, "%s", out);
    if (!exeOk) setStatus(T("ゲームの exe を書き出せませんでした。前に書き出したゲームを起動したままなら、閉じてからもう一度書き出してください"));
    else if (failed) { char m[512]; snprintf(m, sizeof m, T("%d 個のファイルを書き出せませんでした。書き出し先のファイルをほかのアプリで開いていないか確かめて、もう一度書き出してください"), failed); setStatus(m); }
    else setStatus(T("書き出しました。開いたフォルダごと配布できます"));
    plat_open_path(out);
}

// ---- スマホ・ブラウザ用 (Web) ----
typedef struct { unsigned char *d; size_t len, cap; } Buf;
static void bufPut(Buf *b, const void *p, size_t n) {
    if (b->len + n > b->cap) { b->cap = (b->len + n) * 2 + 4096; b->d = realloc(b->d, b->cap); }
    memcpy(b->d + b->len, p, n); b->len += n;
}
static void bufU16(Buf *b, unsigned v) { unsigned char c[2] = { (unsigned char)v, (unsigned char)(v >> 8) }; bufPut(b, c, 2); }
static void bufU32(Buf *b, unsigned v) { unsigned char c[4] = { (unsigned char)v, (unsigned char)(v >> 8), (unsigned char)(v >> 16), (unsigned char)(v >> 24) }; bufPut(b, c, 4); }

// ゲームのファイルを1つにまとめる (web/index.html が広げる形: "HPAK" 個数 [名前の長さ 名前 大きさ 中身]...)
static Buf packProject(void) {
    Buf b = { 0 };
    int n = 0; PFile *fs = projectFiles(&n);
    bufPut(&b, "HPAK", 4); bufU32(&b, (unsigned)n);
    for (int i = 0; i < n; i++) {
        int size = 0; unsigned char *d = LoadFileData(fs[i].full, &size);
        size_t nl = strlen(fs[i].rel);
        bufU16(&b, (unsigned)nl); bufPut(&b, fs[i].rel, nl);
        bufU32(&b, (unsigned)(d ? size : 0));
        if (d) { bufPut(&b, d, (size_t)size); UnloadFileData(d); }
    }
    free(fs);
    return b;
}

static char *base64(const unsigned char *d, size_t n) {
    static const char T64[] = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/";
    char *o = malloc((n + 2) / 3 * 4 + 1), *p = o;
    for (size_t i = 0; i < n; i += 3) {
        unsigned v = (unsigned)d[i] << 16 | (i + 1 < n ? (unsigned)d[i + 1] << 8 : 0) | (i + 2 < n ? d[i + 2] : 0);
        *p++ = T64[v >> 18 & 63]; *p++ = T64[v >> 12 & 63];
        *p++ = i + 1 < n ? T64[v >> 6 & 63] : '=';
        *p++ = i + 2 < n ? T64[v & 63] : '=';
    }
    *p = 0;
    return o;
}

// 圧縮しない zip (itch.io などにそのまま上げられる)
static unsigned crc32b(const unsigned char *d, size_t n) {
    static unsigned t[256]; static int ready = 0;
    if (!ready) { for (unsigned i = 0; i < 256; i++) { unsigned c = i; for (int k = 0; k < 8; k++) c = c & 1 ? 0xEDB88320u ^ (c >> 1) : c >> 1; t[i] = c; } ready = 1; }
    unsigned c = 0xFFFFFFFFu;
    for (size_t i = 0; i < n; i++) c = t[(c ^ d[i]) & 255] ^ (c >> 8);
    return c ^ 0xFFFFFFFFu;
}
static bool writeZip(const char *zipPath, const char *dir, const char **names, int n) {
    Buf z = { 0 }, cd = { 0 };
    for (int i = 0; i < n; i++) {
        char p[2300]; snprintf(p, sizeof p, "%s/%s", dir, names[i]);
        int size = 0; unsigned char *d = LoadFileData(p, &size);
        if (!d) continue;
        unsigned crc = crc32b(d, (size_t)size), off = (unsigned)z.len;
        size_t nl = strlen(names[i]);
        bufU32(&z, 0x04034b50); bufU16(&z, 20); bufU16(&z, 0x0800); bufU16(&z, 0); bufU16(&z, 0); bufU16(&z, 0x21);
        bufU32(&z, crc); bufU32(&z, (unsigned)size); bufU32(&z, (unsigned)size); bufU16(&z, (unsigned)nl); bufU16(&z, 0);
        bufPut(&z, names[i], nl); bufPut(&z, d, (size_t)size);
        bufU32(&cd, 0x02014b50); bufU16(&cd, 20); bufU16(&cd, 20); bufU16(&cd, 0x0800); bufU16(&cd, 0); bufU16(&cd, 0); bufU16(&cd, 0x21);
        bufU32(&cd, crc); bufU32(&cd, (unsigned)size); bufU32(&cd, (unsigned)size); bufU16(&cd, (unsigned)nl);
        bufU16(&cd, 0); bufU16(&cd, 0); bufU16(&cd, 0); bufU16(&cd, 0); bufU32(&cd, 0); bufU32(&cd, off);
        bufPut(&cd, names[i], nl);
        UnloadFileData(d);
    }
    unsigned cdOff = (unsigned)z.len, cdLen = (unsigned)cd.len;
    bufPut(&z, cd.d, cd.len);
    bufU32(&z, 0x06054b50); bufU16(&z, 0); bufU16(&z, 0); bufU16(&z, (unsigned)n); bufU16(&z, (unsigned)n);
    bufU32(&z, cdLen); bufU32(&z, cdOff); bufU16(&z, 0);
    bool ok = plat_write_file(zipPath, z.d, z.len);
    free(z.d); free(cd.d);
    return ok;
}

// 書き出したゲームのアイコンの画像: project.lua の icon、無ければ images/icon.png。どちらも無ければ false (Hopla のアイコン)
static bool projIconFile(char *out, size_t n) {
    if (proj.icon[0]) { snprintf(out, n, "%s/%s", projDir, proj.icon); if (FileExists(out)) return true; }
    snprintf(out, n, "%s/images/icon.png", projDir);
    return FileExists(out);
}
// アイコンを px 四方に: 縦横の比はそのままで収め、余りは透明にする。小さいドット絵は にじませずに拡大
static bool iconImage(const char *path, int px, Image *out) {
    Image src = LoadImage(path);
    if (!src.data || src.width <= 0 || src.height <= 0) { if (src.data) UnloadImage(src); return false; }
    ImageFormat(&src, PIXELFORMAT_UNCOMPRESSED_R8G8B8A8);
    int big = src.width > src.height ? src.width : src.height;
    int w = src.width * px / big, h = src.height * px / big;
    if (w < 1) w = 1; if (h < 1) h = 1;
    if (big <= 64) ImageResizeNN(&src, w, h); else ImageResize(&src, w, h);
    if (w != px || h != px) ImageResizeCanvas(&src, px, px, (px - w) / 2, (px - h) / 2, BLANK);
    *out = src;
    return true;
}

// アイコンの見本を r に描く (選んだ画像、無ければ Hopla のアイコン)
static void drawIconPreview(Rectangle r) {
    DrawRectangleRounded(r, 0.2f, 6, C_WHITE);
    char icp[2300]; bool has = projIconFile(icp, sizeof icp);
    Texture2D *it = has ? getTex(proj.icon[0] && FileExists(pj(proj.icon)) ? proj.icon : "images/icon.png") : NULL;
    float in = r.width - 4;
    if (it && it->width > 0 && it->height > 0) {
        float sc = in / (it->width > it->height ? it->width : it->height);
        float iw = it->width * sc, ih = it->height * sc;
        DrawTexturePro(*it, (Rectangle){ 0, 0, (float)it->width, (float)it->height }, (Rectangle){ r.x + (r.width - iw) / 2, r.y + (r.height - ih) / 2, iw, ih }, (Vector2){ 0, 0 }, 0, WHITE);
    } else if (logoTex.id) { float ls = floorf(in / 16) * 16; if (ls < 16) ls = in; drawLogo(r.x + (r.width - ls) / 2, r.y + (r.height - ls) / 2, ls); }
    DrawRectangleRoundedLinesEx(r, 0.2f, 6, 1, C_BORDER);
}
// アイコンの欄 (プロジェクト設定と書き出しの画面) の場所。ここに画像をドロップするとアイコンになる
static Rectangle iconDropRect; static double iconDropT = -1;
static void noteIconDrop(Rectangle r) { iconDropRect = r; iconDropT = GetTime(); }
static bool overIconDrop(void) { return GetTime() - iconDropT < 0.25 && CheckCollisionPointRec(GetMousePosition(), iconDropRect); }

// スマホ・ブラウザ用: index.html を開くと遊べるフォルダと、Web に上げる用の zip を作る
static void exportWeb(void) {
    saveScene();
    char web[2048]; snprintf(web, sizeof web, "%sweb", GetApplicationDirectory());
    char rt[2300]; snprintf(rt, sizeof rt, "%s/hopla.js", web);
    if (!FileExists(rt)) { setStatus(T("hopla.exe の横に web フォルダがありません。Hopla の zip を展開し直してください")); return; }
    char safe[128]; exportSafeName(safe, sizeof safe);
    char out[2048]; snprintf(out, sizeof out, "%s/export/%s-web", projDir, safe);
    MakeDirectory(out);
    char p[2300], d[2300];
    // 1) ページ: <title> にゲームの名前を入れる (< > & は書きかえる)
    snprintf(p, sizeof p, "%s/index.html", web);
    char *html = hopla_load_text(p);
    if (!html) { setStatus(T("hopla.exe の横に web フォルダがありません。Hopla の zip を展開し直してください")); return; }
    char title[600] = ""; size_t tl = 0;
    for (const char *c = proj.title[0] ? proj.title : "Hopla Game"; *c && tl < sizeof title - 6; c++) {
        const char *rep = *c == '<' ? "&lt;" : *c == '>' ? "&gt;" : *c == '&' ? "&amp;" : NULL;
        if (rep) { size_t rl = strlen(rep); memcpy(title + tl, rep, rl); tl += rl; } else title[tl++] = *c;
    }
    title[tl] = 0;
    const char *mark = "<title>Hopla Game</title>";
    char *at = strstr(html, mark);
    Buf hb = { 0 };
    if (at) {
        bufPut(&hb, html, (size_t)(at - html));
        bufPut(&hb, "<title>", 7); bufPut(&hb, title, strlen(title)); bufPut(&hb, "</title>", 8);
        bufPut(&hb, at + strlen(mark), strlen(at + strlen(mark)));
    } else bufPut(&hb, html, strlen(html));
    UnloadFileText(html);
    // アイコンがあれば、ブラウザのタブとホーム画面に置いた時の絵にする (</head> の前に入れる)
    char icp[2300]; Image ic;
    if (projIconFile(icp, sizeof icp) && iconImage(icp, 192, &ic)) {
        int psz = 0; unsigned char *png = ExportImageToMemory(ic, ".png", &psz);
        UnloadImage(ic);
        int bl = 0; char *b64 = png ? EncodeDataBase64(png, psz, &bl) : NULL;
        if (png) MemFree(png);
        size_t off = hb.len;   // hb は 0 で終わらないので strstr は使わない
        for (size_t k = 0; b64 && k + 7 <= hb.len; k++) if (memcmp(hb.d + k, "</head>", 7) == 0) { off = k; break; }
        if (b64 && off < hb.len) {
            Buf nb = { 0 };
            bufPut(&nb, hb.d, off);
            static const char *const rels[2] = { "icon", "apple-touch-icon" };
            for (int k = 0; k < 2; k++) {
                char tagA[64]; snprintf(tagA, sizeof tagA, "<link rel=\"%s\" href=\"data:image/png;base64,", rels[k]);
                bufPut(&nb, tagA, strlen(tagA));
                bufPut(&nb, b64, strlen(b64));
                bufPut(&nb, "\">\n", 3);
            }
            bufPut(&nb, hb.d + off, hb.len - off);
            free(hb.d); hb = nb;
        }
        if (b64) MemFree(b64);
    }
    // 書けなかったファイルを数える (古い書き出しが残ったまま「できました」と出さないように)
    int failed = 0;
    snprintf(d, sizeof d, "%s/index.html", out);
    if (!plat_write_file(d, hb.d, (int)hb.len)) failed++;
    free(hb.d);
    // 2) エンジンとフォント (hopla.js と font-data.js は無いと動かない)
    const char *rtFiles[] = { "hopla.js", "font-data.js", "OFL-BIZUDPGothic.txt" };
    for (int i = 0; i < 3; i++) {
        snprintf(p, sizeof p, "%s/%s", web, rtFiles[i]);
        snprintf(d, sizeof d, "%s/%s", out, rtFiles[i]);
        if (FileExists(p)) { if (!copyFile(p, d)) failed++; }
        else if (i < 2) failed++;
    }
    char lic[2048]; snprintf(lic, sizeof lic, "%sTHIRD_PARTY_LICENSES.txt", GetApplicationDirectory());
    snprintf(d, sizeof d, "%s/THIRD_PARTY_LICENSES.txt", out);
    if (FileExists(lic)) copyFile(lic, d);
    // 3) ゲームのファイルを base64 で game-data.js に
    Buf pack = packProject();
    char *b64 = base64(pack.d, pack.len);
    free(pack.d);
    Buf gd = { 0 };
    bufPut(&gd, "window.HOPLA_GAME=\"", 19); bufPut(&gd, b64, strlen(b64)); bufPut(&gd, "\";\n", 3);
    free(b64);
    snprintf(d, sizeof d, "%s/game-data.js", out);
    if (!plat_write_file(d, gd.d, (int)gd.len)) failed++;
    free(gd.d);
    // 4) 説明
    snprintf(d, sizeof d, "%s/README-web.txt", out);
    SaveFileText(d,
        "スマホ・ブラウザ用に書き出したゲーム (Made with Hopla)\n"
        "\n"
        "- パソコンで試す: index.html をダブルクリックするとブラウザで遊べます。\n"
        "- スマホで遊んでもらう: 一つ上のフォルダにある「-web.zip」を itch.io などのゲーム投稿サイトに\n"
        "  アップロードして (種類は HTML)、出てきたページのアドレスをスマホで開きます。\n"
        "  自分の Web サーバーに置く時は、このフォルダの中身をそのまま置いてください。\n"
        "- セーブはブラウザの中に残ります (同じブラウザ・同じアドレスの時だけ)。\n"
        "\n"
        "Game exported for phones and browsers (Made with Hopla)\n"
        "\n"
        "- Try it on a PC: double-click index.html.\n"
        "- Play on a phone: upload the \"-web.zip\" next to this folder to a site such as itch.io\n"
        "  (kind: HTML) and open the page on the phone. On your own web server, upload this folder as is.\n"
        "- Saves stay inside the browser (same browser and same address only).\n");
    // 5) itch.io などに上げる zip
    const char *zipNames[] = { "index.html", "hopla.js", "font-data.js", "game-data.js", "OFL-BIZUDPGothic.txt", "THIRD_PARTY_LICENSES.txt", "README-web.txt" };
    const char *have[8]; int hn = 0;
    for (int i = 0; i < 7; i++) { snprintf(p, sizeof p, "%s/%s", out, zipNames[i]); if (FileExists(p)) have[hn++] = zipNames[i]; }
    char zp[2300]; snprintf(zp, sizeof zp, "%s/export/%s-web.zip", projDir, safe);
    if (failed) {
        // 中途半端な zip は作らない
        char m[512]; snprintf(m, sizeof m, T("%d 個のファイルを書き出せませんでした。書き出し先のファイルをほかのアプリで開いていないか確かめて、もう一度書き出してください"), failed);
        setStatus(m);
        return;
    }
    if (!writeZip(zp, out, have, hn)) {
        setStatus(T("-web.zip を作れませんでした。zip をほかのアプリで開いていないか確かめて、もう一度書き出してください"));
        snprintf(exportDir, sizeof exportDir, "%s", out);
        plat_open_path(out);
        return;
    }
    snprintf(exportDir, sizeof exportDir, "%s", out);
    setStatus(T("スマホ・ブラウザ用に書き出しました。index.html で試せます。-web.zip を itch.io などに上げるとスマホで遊べます"));
    plat_open_path(out);
}

// ---- Android 用 (apk) ----
// hopla.exe の横の android/hopla-template.apk (エンジンだけの空のアプリ) にゲームを詰めて、署名した apk を作る
// 署名のかぎは ドキュメント/Hopla/android-key.bin。同じかぎで署名しないと、前の版の上から入れられない
static bool cliMode = false, exportOk = false;   // コマンドで書き出す時 (hopla --export-apk)
static void exportAndroid(void) {
    exportOk = false;
    if (!cliMode) saveScene();
    char tp[2300]; snprintf(tp, sizeof tp, "%sandroid/hopla-template.apk", GetApplicationDirectory());
    int tl = 0; unsigned char *tmpl = FileExists(tp) ? LoadFileData(tp, &tl) : NULL;
    if (!tmpl) { setStatus(T("hopla.exe の横に android フォルダがありません。Hopla の zip を展開し直してください")); return; }
    Buf pack = packProject();
    // アイコン: project.lua の icon (無ければ images/icon.png、それも無ければ Hopla のアイコン)
    static const char *ICON_DIRS[5] = { "mdpi", "hdpi", "xhdpi", "xxhdpi", "xxxhdpi" };
    static const int ICON_PX[5] = { 48, 72, 96, 144, 192 };
    ApkFile add[8]; int an = 0;
    char iconNames[5][64]; unsigned char *iconData[5] = { 0 };
    add[an++] = (ApkFile){ "assets/game.hpak", pack.d, pack.len };
    char ip[2300];
    if (projIconFile(ip, sizeof ip)) {
        for (int i = 0; i < 5; i++) {
            Image im;
            if (!iconImage(ip, ICON_PX[i], &im)) break;
            int sz = 0; iconData[i] = ExportImageToMemory(im, ".png", &sz);
            UnloadImage(im);
            if (iconData[i]) {
                snprintf(iconNames[i], sizeof iconNames[i], "res/mipmap-%s-v4/ic_launcher.png", ICON_DIRS[i]);
                add[an++] = (ApkFile){ iconNames[i], iconData[i], (size_t)sz };
            }
        }
    }
    char pkg[128]; apk_package_from_title(proj.title[0] ? proj.title : sceneName, pkg, sizeof pkg);
    char key[2300]; snprintf(key, sizeof key, "%s/Hopla", plat_documents_dir()); MakeDirectory(key);
    snprintf(key, sizeof key, "%s/Hopla/android-key.bin", plat_documents_dir());
    int orient = proj.width >= proj.height ? 6 : 7;   // 横長のゲームは横、縦長は縦で固定 (傾けると上下は入れかわる)
    unsigned char *apk = NULL; size_t apkLen = 0; char err[512] = "";
    bool ok = apk_build(tmpl, (size_t)tl, add, an, proj.title[0] ? proj.title : "Hopla Game", pkg, orient, 0, key, &apk, &apkLen, err, sizeof err);
    UnloadFileData(tmpl); free(pack.d);
    for (int i = 0; i < 5; i++) if (iconData[i]) MemFree(iconData[i]);
    if (!ok) { char m[700]; snprintf(m, sizeof m, "%s: %s", T("apk を作れませんでした"), err); setStatus(m); return; }
    char safe[128]; exportSafeName(safe, sizeof safe);
    char out[2048]; snprintf(out, sizeof out, "%s/export", projDir); MakeDirectory(out);
    char ap[2300]; snprintf(ap, sizeof ap, "%s/%s.apk", out, safe);
    bool saved = SaveFileData(ap, apk, (int)apkLen);
    free(apk);
    if (!saved) { setStatus(T("apk を保存できませんでした。ほかのアプリで開いていないか確かめてください")); return; }
    char rd[2300]; snprintf(rd, sizeof rd, "%s/README-android.txt", out);
    SaveFileText(rd,
        "Android 用に書き出したゲーム (Made with Hopla)\n"
        "\n"
        "- 入れ方: .apk をスマホに送り (USB・Google ドライブ・メールなど)、スマホで開いてインストールします。\n"
        "  「提供元不明のアプリ」の許可を聞かれたら、開いたアプリ (ファイルやドライブ) に許可してください。\n"
        "- 上書き: 同じパソコンで書き出した apk なら、前の版の上からそのまま入れられます。\n"
        "  署名のかぎは ドキュメント/Hopla/android-key.bin です (同じ物を android-key.bin.backup にも置いています)。\n"
        "  消すと上書きできなくなるので、パソコンを替える時は この2つも持っていってください。\n"
        "- アプリの ID はゲームの題名から作ります。題名を変えると別のアプリになります。\n"
        "\n"
        "Game exported for Android (Made with Hopla)\n"
        "\n"
        "- Install: send the .apk to the phone (USB, Google Drive, mail...) and open it there.\n"
        "  If asked about unknown apps, allow the app you opened it with.\n"
        "- Updates: an apk exported on the same PC installs over the older version.\n"
        "  The signing key is Documents/Hopla/android-key.bin (a copy is kept as android-key.bin.backup).\n"
        "  Keep them safe and take both to a new PC: without the key you cannot update the app.\n"
        "- The app ID comes from the game title. Changing the title makes it a different app.\n");
    snprintf(exportDir, sizeof exportDir, "%s", out);
    setStatus(T("Android 用の apk を書き出しました。スマホに送って開くとインストールできます"));
    exportOk = true;
    if (cliMode) printf("%s\n", ap); else plat_open_path(out);
}

// ============================================================
// モーダル (ダイアログ)
// ============================================================
enum { MD_NONE, MD_NEW_SCENE, MD_DELETE_SCENE, MD_NEW_SCRIPT, MD_OPTIONS, MD_WELCOME, MD_EXPORT, MD_RENAME_REFS };
static int modal = MD_NONE;
static char modalBuf[128] = "";
static char modalErr[256] = "";

// ---- オブジェクトの名前を変えた時、スクリプトの find("古い名前") なども直す ----
// 直さないと find が nil を返し、ゲームが止まったり何も起きなくなったりする
static char renOld[128], renNew[128]; static int renCount = 0;
static char renFiles[8][256]; static int renFileN = 0;
// text の中の find("old") / find_all / spawn / send を数える。out があれば new に書きかえた文を返す (呼んだ側で free)
static int renameRefs(const char *text, const char *old, const char *nw, char **out) {
    static const char *FN[] = { "find", "find_all", "spawn", "send" };
    size_t ol = strlen(old), nl = nw ? strlen(nw) : 0, tl = strlen(text);
    char *o = out ? malloc(tl * 2 + 64 + (nl > ol ? (nl - ol) * 64 : 0)) : NULL; size_t w = 0, cap = out ? tl * 2 + 64 + (nl > ol ? (nl - ol) * 64 : 0) : 0;
    int count = 0;
    for (size_t i = 0; i < tl; ) {
        bool hit = false; size_t nameAt = 0;
        if (i == 0 || !(isalnum((unsigned char)text[i - 1]) || text[i - 1] == '_' || text[i - 1] == '.')) {
            for (int f = 0; f < 4 && !hit; f++) {
                size_t fl = strlen(FN[f]);
                if (strncmp(text + i, FN[f], fl) != 0) continue;
                size_t j = i + fl;
                if (isalnum((unsigned char)text[j]) || text[j] == '_') continue;
                while (text[j] == ' ') j++;
                if (text[j] != '(') continue;
                j++; while (text[j] == ' ') j++;
                char q = text[j];
                if (q != '"' && q != '\'') continue;
                if (strncmp(text + j + 1, old, ol) == 0 && text[j + 1 + ol] == q) { hit = true; nameAt = j + 1; }
            }
        }
        if (hit) {
            count++;
            if (o) {
                if (w + (nameAt - i) + nl + 8 >= cap) { cap = (w + (nameAt - i) + nl + 8) * 2; o = realloc(o, cap); }
                memcpy(o + w, text + i, nameAt - i); w += nameAt - i;
                memcpy(o + w, nw, nl); w += nl;
            }
            i = nameAt + ol;
        } else {
            if (o) { if (w + 2 >= cap) { cap = cap * 2 + 16; o = realloc(o, cap); } o[w++] = text[i]; }
            i++;
        }
    }
    if (o) { o[w] = 0; *out = o; }
    return count;
}
// プロジェクトのスクリプト (main.lua と scripts/) を数える / 書きかえる。戻り値は か所の数 (書きかえ失敗は -1)
static int renameInScripts(const char *old, const char *nw, bool apply) {
    const char *files[260]; int n = 0;
    if (FileExists(pj("main.lua"))) files[n++] = "main.lua";
    for (int i = 0; i < scriptCount && n < 260; i++) files[n++] = scriptList[i];
    int total = 0; bool fail = false;
    if (!apply) renFileN = 0;
    for (int i = 0; i < n; i++) {
        char *t = hopla_load_text(pj(files[i]));
        if (!t) continue;
        char *nt = NULL;
        int c = renameRefs(t, old, nw, apply ? &nt : NULL);
        if (c > 0) {
            total += c;
            if (!apply && renFileN < 8) snprintf(renFiles[renFileN++], sizeof renFiles[0], "%s", files[i]);
            if (apply) {
                char bk[400]; snprintf(bk, sizeof bk, "%s_%s_before_rename.lua", GetFileName(projDir), GetFileNameWithoutExt(files[i]));
                settings_rescue(bk, t);   // 前の中身を予備に
                if (!plat_write_text(pj(files[i]), nt)) fail = true;
            }
        }
        free(nt);
        UnloadFileText(t);
    }
    return fail ? -1 : total;
}

static void openModal(int m, const char *init) {
    commitFocus();
    modal = m; snprintf(modalBuf, sizeof modalBuf, "%s", init ? init : ""); modalErr[0] = 0;
    focusId = 0;
}

// Windows でファイル名・フォルダ名に使えない名前 (con・nul・com1 など。大文字・小文字は問わない)
static bool winReserved(const char *s) {
    static const char *bad[] = { "con", "prn", "aux", "nul" };
    char low[16]; size_t n = strlen(s);
    if (n == 0 || n >= sizeof low) return false;
    for (size_t i = 0; i <= n; i++) low[i] = (char)((s[i] >= 'A' && s[i] <= 'Z') ? s[i] + 32 : s[i]);
    for (int i = 0; i < 4; i++) if (strcmp(low, bad[i]) == 0) return true;
    if (n == 4 && (strncmp(low, "com", 3) == 0 || strncmp(low, "lpt", 3) == 0) && low[3] >= '1' && low[3] <= '9') return true;
    return false;
}

static bool validName(const char *s) {
    if (!s[0]) return false;
    for (const char *c = s; *c; c++) if (strchr("\\/:*?\"<>|.", *c)) return false;
    if (s[strlen(s) - 1] == ' ') return false;   // 終わりの空白は Windows が消してしまい、名前がずれる
    if (winReserved(s)) return false;
    return true;
}

static void switchScene(const char *name) {
    if (strcmp(name, sceneName) == 0) return;
    saveScene();
    loadScene(name);
    char m[160]; snprintf(m, sizeof m, T("シーン「%s」を開きました"), name); setStatus(m);
}

static bool createScript(const char *name, bool assign) {
    char rel[256]; snprintf(rel, sizeof rel, "scripts/%s.lua", name);
    MakeDirectory(pj("scripts"));
    if (!FileExists(pj(rel))) {
        char buf[2048]; scriptTemplate(buf, sizeof buf, name);
        // 書けなかった時は、無いファイルをオブジェクトに付けない (実行するとエラーになるため)
        if (!plat_write_text(pj(rel), buf)) {
            setStatus(T("スクリプトを作れませんでした。プロジェクトのフォルダに書きこめるか確かめてください"));
            return false;
        }
    }
    scanAssets();
    if (assign && sel >= 0) { checkpoint(); snprintf(objs[sel].script, sizeof objs[sel].script, "%s", rel); }
    openCode(rel);
    setStatus(T("スクリプトを作って開きました"));
    return true;
}

// 横に並んだ切りかえボタン。押されたら番号を返す (押されなければ -1)
static int segmented(int idBase2, Rectangle r, const char **items, int n, int cur) {
    float w = r.width / n; int res = -1;
    for (int i = 0; i < n; i++) {
        Rectangle b = { r.x + i * w + (i ? 2 : 0), r.y, w - (i ? 2 : 0), r.height };
        if (button(idBase2 + i, b, items[i], i == cur ? BS_PRIMARY : BS_NORMAL)) res = i;
    }
    return res;
}

// 言語を変えた時: 文字と、文字の形 (フォント) を入れかえる
static void applyLanguage(void) {
    i18n_set(g_set.lang);
    font_free();
    font_init(NULL, 48, i18n_current());
    if (projDir[0]) font_game_init(projDir, i18n_current(), projGameFont(&projFpx), projGameFont(&projFbase));
    settings_save();
}

static void languageDropdown(int id, Rectangle r) {
    const char *items[40]; int n = 0;
    static char autoLabel[128];
    snprintf(autoLabel, sizeof autoLabel, "%s", T("自動 (パソコンの設定に合わせる)"));
    items[n++] = autoLabel;
    for (int i = 0; i < i18n_count() && n < 40; i++) items[n++] = i18n_name(i);
    const char *cur = autoLabel;
    for (int i = 0; i < i18n_count(); i++) if (g_set.lang[0] && strcmp(i18n_code(i), g_set.lang) == 0) cur = i18n_name(i);
    int ch;
    if (dropdown(id, r, cur, items, n, &ch) && ch >= 0) {
        if (ch == 0) g_set.lang[0] = 0; else snprintf(g_set.lang, sizeof g_set.lang, "%s", i18n_code(ch - 1));
        applyLanguage();
    }
}

static void drawOptions(Rectangle box) {
    ID_BASE;
    noUndo = true;
    float x = box.x + 28, y = box.y + 20, w = box.width - 56;
    float lw = 200, fx = x + lw, fw = w - lw;
    txt(T("オプション"), x, y, 22, C_TEXT);
    y += 52;
    #define ROWLABEL(s) txt(s, x, y + 8, 15, C_SUB)
    ROWLABEL(T("言語 / Language"));
    languageDropdown(ID(1), (Rectangle){ fx, y, fw, 34 });
    y += 46;

    ROWLABEL(T("画面の大きさ"));
    {
        static const float sc[] = { 0, 0.75f, 0.9f, 1.0f, 1.1f, 1.25f, 1.5f, 1.75f, 2.0f };
        const char *items[9]; static char lab[9][96];
        snprintf(lab[0], sizeof lab[0], T("自動 (いまは %d%%)"), (int)roundf(settings_ui_scale() * 100));
        items[0] = lab[0];
        for (int i = 1; i < 9; i++) { snprintf(lab[i], sizeof lab[i], "%d%%", (int)roundf(sc[i] * 100)); items[i] = lab[i]; }
        int cur = 0;
        for (int i = 1; i < 9; i++) if (fabsf(g_set.uiScale - sc[i]) < 0.01f) cur = i;
        int ch;
        if (dropdown(ID(2), (Rectangle){ fx, y, fw, 34 }, items[cur], items, 9, &ch) && ch >= 0) { g_set.uiScale = sc[ch]; settings_save(); }
        tip((Rectangle){ fx, y, fw, 34 }, T("ボタンや文字など、エディタ全体の大きさを変えます"));
    }
    y += 46;

    ROWLABEL(T("文字の大きさ"));
    {
        static const float ts[] = { 0.9f, 1.0f, 1.1f, 1.2f };
        const char *items[] = { T("小さめ"), T("ふつう"), T("大きめ"), T("とても大きい") };
        int cur = 1; for (int i = 0; i < 4; i++) if (fabsf(g_set.textScale - ts[i]) < 0.01f) cur = i;
        int r = segmented(ID(10), (Rectangle){ fx, y, fw, 34 }, items, 4, cur);
        if (r >= 0) { g_set.textScale = ts[r]; settings_save(); }
    }
    y += 46;

    ROWLABEL(T("スクリプトの文字"));
    {
        static const int cs[] = { 14, 16, 18, 20, 24, 28 };
        const char *items[] = { "14", "16", "18", "20", "24", "28" };
        int cur = 2; for (int i = 0; i < 6; i++) if (g_set.codeFont == cs[i]) cur = i;
        int r = segmented(ID(20), (Rectangle){ fx, y, fw, 34 }, items, 6, cur);
        if (r >= 0) { g_set.codeFont = cs[r]; settings_save(); }
        tip((Rectangle){ fx, y, fw, 34 }, T("スクリプトエディタの文字の大きさです (Ctrl + ホイールでも変えられます)"));
    }
    y += 46;

    ROWLABEL(T("マス目の大きさ"));
    {
        static const int gs[] = { 8, 16, 32, 64 };
        const char *items[] = { "8", "16", "32", "64" };
        int cur = 1; for (int i = 0; i < 4; i++) if (g_set.grid == gs[i]) cur = i;
        int r = segmented(ID(30), (Rectangle){ fx, y, fw, 34 }, items, 4, cur);
        if (r >= 0) { g_set.grid = gs[r]; settings_save(); }
        tip((Rectangle){ fx, y, fw, 34 }, T("オブジェクトを動かす時に吸着するマス目の大きさです"));
    }
    y += 52;

    DrawRectangle((int)x, (int)y - 6, (int)w, 1, C_BORDER);
    y += 6;
    if (checkbox(ID(40), x, y, &g_set.autosave, T("変更を自動で保存する"))) settings_save();
    y += 32;
    if (checkbox(ID(41), x, y, &g_set.showTips, T("下のバーにヒントを表示する"))) settings_save();
    y += 32;
    if (checkbox(ID(42), x, y, &g_set.checkBeforeRun, T("実行の前にスクリプトの書き間違いを調べる"))) settings_save();
    y += 32;
    if (checkbox(ID(43), x, y, &g_set.autocomplete, T("スクリプトを書く時に入力候補を出す"))) settings_save();
    y += 32;
    if (checkbox(ID(44), x, y, &g_set.checkUpdate, T("新しい版が出たら起動画面で知らせる"))) settings_save();
    tip((Rectangle){ x, y, w, 26 }, T("1 日に 1 回、GitHub に新しい版が出ていないか調べます"));
    y += 44;

    Rectangle again = { x, y, fminf(w, tw(T("はじめの案内をもう一度見る"), 16) + 40), 34 };
    if (button(ID(50), again, T("はじめの案内をもう一度見る"), BS_NORMAL)) { modal = MD_WELCOME; noUndo = false; return; }

    Rectangle ok = { box.x + box.width - 24 - 120, box.y + box.height - 24 - 38, 120, 38 };
    if (button(ID(51), ok, T("閉じる"), BS_PRIMARY) || IsKeyPressed(KEY_ESCAPE)) { modal = MD_NONE; settings_save(); }
    noUndo = false;
    #undef ROWLABEL
}

static void drawWelcome(Rectangle box) {
    ID_BASE;
    float x = box.x + 32, y = box.y + 26, w = box.width - 64;
    drawLogo(x, y + 2, 32);
    txt(T("Hopla へようこそ!"), x + 46, y + 4, 26, C_CYAN_DARK);
    y += 64;
    txt(T("言語 / Language"), x, y + 8, 15, C_SUB);
    languageDropdown(ID(1), (Rectangle){ x + 200, y, w - 200, 34 });
    y += 58;
    const char *steps[] = {
        T("プロジェクトを作る (名前を入れて「作る」を押すだけ)"),
        T("シーンに四角や画像を置いて、スクリプトで動きを付ける"),
        T("「▶ ゲームを実行」で遊んでみる"),
    };
    for (int i = 0; i < 3; i++) {
        DrawCircle((int)x + 14, (int)y + 14, 14, C_CYAN_LIGHT);
        char n[4]; snprintf(n, sizeof n, "%d", i + 1);
        txtCenter(n, (Rectangle){ x, y, 28, 28 }, 16, C_CYAN_DARK);
        float h = font_draw_wrapped(steps[i], x + 42, y + 4, w - 42, TS(16), TS(16) * 1.5f, C_TEXT, true);
        y += fmaxf(40, h + 14);
    }
    y += 8;
    float h = font_draw_wrapped(T("困った時は、右上の「ヘルプ」をいつでも開けます。エラーが出た時は、何が起きたかと直し方を分かる言葉で案内します。"), x, y, w, TS(15), TS(15) * 1.6f, C_SUB, true);
    y += h + 10;
    (void)y;
    Rectangle ok = { box.x + box.width - 24 - 150, box.y + box.height - 24 - 40, 150, 40 };
    Rectangle hp = { ok.x - 12 - 170, ok.y, 170, 40 };
    if (button(ID(2), ok, T("はじめる"), BS_PRIMARY) || IsKeyPressed(KEY_ESCAPE)) { modal = MD_NONE; g_set.welcomeDone = true; settings_save(); }
    if (button(ID(3), hp, T("使い方を見る"), BS_NORMAL)) { modal = MD_NONE; g_set.welcomeDone = true; settings_save(); help_open("start", NULL); }
}

static void drawModal(void) {
    ID_BASE;
    if (modal == MD_NONE) return;
    DrawRectangle(0, 0, (int)scrW + 1, (int)scrH + 1, (Color){ 10, 40, 50, 90 });
    float w = 440, h = 210;
    if (modal == MD_OPTIONS) { w = 640; h = 632; }
    if (modal == MD_WELCOME) { w = 640; h = 430; }
    if (modal == MD_EXPORT) { w = 600; h = 580; }
    if (modal == MD_NEW_SCENE || modal == MD_NEW_SCRIPT) h = 250;
    if (modal == MD_RENAME_REFS) { w = 560; h = 260; }   // まちがいの知らせが 2 行になっても ボタンに重ならない
    if (h > scrH - 20) h = scrH - 20;
    Rectangle box = { (scrW - w) / 2, (scrH - h) / 2, w, h };
    DrawRectangleRounded((Rectangle){ box.x + 2, box.y + 4, box.width, box.height }, 0.04f, 8, (Color){ 0, 60, 80, 30 });
    DrawRectangleRounded(box, 0.04f, 8, C_WHITE);
    DrawRectangleRoundedLinesEx(box, 0.04f, 8, 1, C_CYAN_MID);
    if (modal == MD_OPTIONS) { drawOptions(box); return; }
    if (modal == MD_WELCOME) { font_set_bold(1); drawWelcome(box); font_set_bold(0); return; }
    DrawRectangle((int)box.x + 20, (int)box.y + 52, (int)box.width - 40, 2, C_CYAN_LIGHT);
    float x = box.x + 24, y = box.y + 18;
    Rectangle ok = { box.x + box.width - 24 - 120, box.y + box.height - 24 - 38, 120, 38 };
    Rectangle cancel = { ok.x - 12 - 110, ok.y, 110, 38 };
    bool enter = IsKeyPressed(KEY_ENTER) || IsKeyPressed(KEY_KP_ENTER);
    if (modal == MD_NEW_SCENE || modal == MD_NEW_SCRIPT) {
        bool isScene = modal == MD_NEW_SCENE;
        txt(isScene ? T("新しいシーン") : T("新しいスクリプト"), x, y, 22, C_TEXT);
        txt(isScene ? T("シーンの名前 (例: title, stage1)") : T("スクリプトの名前 (例: enemy)"), x, y + 50, 16, C_SUB);
        Rectangle f = { x, y + 76, box.width - 48, 36 };
        const int FID = 900001;
        if (focusId == 0) { focusId = FID; focusStr = modalBuf; focusCap = sizeof modalBuf; focusNum = NULL; snprintf(editBuf, sizeof editBuf, "%s", modalBuf); }
        if (IsKeyPressed(KEY_ESCAPE)) { focusId = 0; modal = MD_NONE; return; }
        bool go = enter;
        textField(FID, f, modalBuf, sizeof modalBuf);
        if (modalErr[0]) font_draw_wrapped(modalErr, x, y + 120, box.width - 48, 15 * uiMul, 20 * uiMul, C_DANGER, true);
        if (button(ID(1), ok, T("作る"), BS_PRIMARY)) go = true;
        if (button(ID(2), cancel, T("やめる"), BS_NORMAL)) { focusId = 0; modal = MD_NONE; return; }
        if (go) {
            if (focusId == FID) { snprintf(modalBuf, sizeof modalBuf, "%s", editBuf); focusId = 0; focusStr = NULL; }
            char rel[256]; snprintf(rel, sizeof rel, isScene ? "scenes/%s.lua" : "scripts/%s.lua", modalBuf);
            if (winReserved(modalBuf)) snprintf(modalErr, sizeof modalErr, "%s", T("この名前は Windows で使えません (con・prn・aux・nul・com1〜9・lpt1〜9)。別の名前にしてください"));
            else if (!validName(modalBuf)) snprintf(modalErr, sizeof modalErr, "%s", T("名前に使えない文字が入っています"));
            else if (isScene && FileExists(pj(rel))) snprintf(modalErr, sizeof modalErr, "%s", T("同じ名前のシーンがもうあります"));
            else {
                if (isScene) {
                    saveScene();
                    objCount = 0; snprintf(sceneName, sizeof sceneName, "%s", modalBuf);
                    sel = -1; clearUndo(); saveScene(); scanAssets();
                    char m[200]; snprintf(m, sizeof m, T("シーン「%s」を作りました"), modalBuf); setStatus(m);
                } else if (!createScript(modalBuf, true)) {
                    snprintf(modalErr, sizeof modalErr, "%s", T("スクリプトを作れませんでした。プロジェクトのフォルダに書きこめるか確かめてください"));
                    return;
                }
                modal = MD_NONE;
            }
        }
    } else if (modal == MD_EXPORT) {
        // 書き出し先を選ぶ: パソコン (exe) / スマホ・ブラウザ (Web)
        txt(T("書き出し"), x, y, 22, C_TEXT);
        float cw = box.width - 48;
        const char *head[3] = { T("パソコン用 (Windows)"), T("スマホ・ブラウザ用 (Web)"), T("Android 用 (apk)") };
        const char *body[3] = { T("exe と素材のフォルダを作ります。フォルダごと配れば、そのまま遊べます"),
                                T("ブラウザで遊べる形にします。できた zip を itch.io などに上げると、スマホでも遊べます"),
                                T("Android のスマホに入れられるアプリ (apk) を作ります。スマホに送って開くとインストールできます") };
        for (int i = 0; i < 3; i++) {
            Rectangle c = { x, y + 70 + i * 104, cw, 92 };
            bool h2 = hover(c);
            DrawRectangleRounded(c, 0.12f, 8, h2 ? C_CYAN_LIGHT : C_WHITE);
            DrawRectangleRoundedLinesEx(c, 0.12f, 8, h2 ? 2 : 1, h2 ? C_CYAN : C_BORDER);
            txt(head[i], c.x + 18, c.y + 14, 19, C_CYAN);
            font_draw_wrapped(body[i], c.x + 18, c.y + 46, c.width - 36, 15 * uiMul, 20 * uiMul, C_SUB, true);
            if (h2 && mPressed) {
                mouseUsed = true; modal = MD_NONE;
                if (i == 0) exportGame(); else if (i == 1) exportWeb(); else exportAndroid();
                return;
            }
        }
        {
            // アイコン: 見本と、画像のドロップ・選ぶ欄 (プロジェクト設定の「アイコン」と同じ)
            Rectangle ib = { x, y + 380, cw, 80 };
            bool over = CheckCollisionPointRec(GetMousePosition(), ib);
            DrawRectangleRounded(ib, 0.12f, 8, over ? C_CYAN_LIGHT : C_PANEL);
            DrawRectangleRoundedLinesEx(ib, 0.12f, 8, over ? 2 : 1, over ? C_CYAN : C_BORDER);
            noteIconDrop(ib);
            drawIconPreview((Rectangle){ ib.x + 10, ib.y + 10, 60, 60 });
            char icp[2300], m[600];
            if (projIconFile(icp, sizeof icp)) snprintf(m, sizeof m, T("アイコン: %s"), proj.icon[0] ? proj.icon : "images/icon.png");
            else snprintf(m, sizeof m, "%s", T("アイコン: Hopla のアイコン"));
            float ddw = 170, tx = ib.x + 84, tw2 = ib.width - 84 - ddw - 20;
            txtFit(m, tx, ib.y + 14, 16, C_TEXT, tw2);
            font_draw_wrapped(T("画像をここにドラッグすると、そのゲームのアイコンになります"), tx, ib.y + 40, tw2, 13 * uiMul, 17 * uiMul, C_SUB, true);
            const char *items[257]; int n = 0;
            items[n++] = T("Hopla のアイコン");
            for (int i = 0; i < imageCount && n < 257; i++) items[n++] = imageList[i];
            int ch;
            if (dropdown(ID(6), (Rectangle){ ib.x + ib.width - ddw - 10, ib.y + 23, ddw, 34 }, T("画像を選ぶ"), items, n, &ch) && ch >= 0) {
                if (ch == 0) proj.icon[0] = 0; else snprintf(proj.icon, sizeof proj.icon, "%s", imageList[ch - 1]);
                projectEdited();
            }
        }
        if (button(ID(5), (Rectangle){ box.x + box.width - 24 - 110, box.y + box.height - 24 - 38, 110, 38 }, T("やめる"), BS_NORMAL) || IsKeyPressed(KEY_ESCAPE)) modal = MD_NONE;
    } else if (modal == MD_RENAME_REFS) {
        txt(T("スクリプトの名前も直しますか?"), x, y, 22, C_TEXT);
        char files[600] = "";
        for (int i = 0; i < renFileN; i++) { if (i) strncat(files, ", ", sizeof files - strlen(files) - 1); strncat(files, GetFileName(renFiles[i]), sizeof files - strlen(files) - 1); }
        char m[1200]; snprintf(m, sizeof m, T("スクリプトに find(\"%s\") などが %d か所あります (%s)。「%s」に書きかえますか? 書きかえないと、find で見つからなくなります。"), renOld, renCount, files, renNew);
        font_draw_wrapped(m, x, y + 56, box.width - 48, 16 * uiMul, 22 * uiMul, C_TEXT, true);
        if (button(ID(3), ok, T("書きかえる"), BS_PRIMARY)) {   // Enter では決めない (名前の欄の Enter で すぐ書きかわらないように)
            int c = renameInScripts(renOld, renNew, true);
            modal = MD_NONE;
            char st[300];
            if (c < 0) snprintf(st, sizeof st, "%s", T("スクリプトを書きかえられませんでした。ほかのアプリでファイルを開いていないか確かめてください"));
            else snprintf(st, sizeof st, T("スクリプトの %d か所を「%s」に書きかえました (前の中身は ドキュメント/Hopla/rescue に)"), c, renNew);
            setStatus(st);
            return;
        }
        if (button(ID(4), cancel, T("そのまま"), BS_NORMAL) || IsKeyPressed(KEY_ESCAPE)) modal = MD_NONE;
    } else if (modal == MD_DELETE_SCENE) {
        txt(T("シーンを削除しますか?"), x, y, 22, C_TEXT);
        char m[256]; snprintf(m, sizeof m, T("「%s」を削除します。中身は ドキュメント/Hopla/rescue に残すので、あとで取り出せます。"), sceneName);
        font_draw_wrapped(m, x, y + 56, box.width - 48, 16 * uiMul, 22 * uiMul, C_TEXT, true);
        if (button(ID(3), ok, T("削除する"), BS_DANGER)) {
            char rel[256]; snprintf(rel, sizeof rel, "scenes/%s.lua", sceneName);
            // 消す前に 中身を ドキュメント/Hopla/rescue に残す (手で書いた行もあるので、あとで取り出せるように)。
            // 残せなかった時は 消さない
            char *old = hopla_load_text(pj(rel));
            bool kept = true;
            if (old) {
                time_t now = time(NULL); struct tm *tm = localtime(&now);
                char stamp[32]; strftime(stamp, sizeof stamp, "%Y%m%d-%H%M%S", tm);
                char name[400]; snprintf(name, sizeof name, "%s_%s_deleted_%s.lua", GetFileName(projDir), sceneName, stamp);
                kept = settings_rescue(name, old);
                UnloadFileText(old);
            }
            if (!kept) {
                modal = MD_NONE;
                setStatus(T("シーンの予備を残せなかったので、削除をやめました (ドキュメント フォルダに書きこめるか確かめてください)"));
                return;
            }
            remove(pj(rel));
            scanAssets();
            const char *next = sceneCount > 0 ? sceneList[0] : "main";
            if (strcmp(proj.start, sceneName) == 0) snprintf(proj.start, sizeof proj.start, "%s", next);
            char nb[64]; snprintf(nb, sizeof nb, "%s", next);
            loadScene(nb);
            if (sceneCount == 0) saveScene();
            saveProjectFile(); scanAssets();
            projPrev = proj;   // 最初のシーンを付けかえた後の設定を基準に (元に戻すで消したシーンに戻さないように)
            modal = MD_NONE;
            setStatus(T("シーンを削除しました (中身は ドキュメント/Hopla/rescue に残しています)"));
        }
        if (button(ID(4), cancel, T("やめる"), BS_NORMAL) || IsKeyPressed(KEY_ESCAPE)) modal = MD_NONE;
    }
}

// ============================================================
// 各パネル
// ============================================================
static void panelBg(Rectangle r) { DrawRectangleRec(r, C_PANEL); }

static void sectionTitle(const char *s, float x, float y) {
    DrawRectangle((int)x, (int)(y + 3 * uiMul), (int)(4 * uiMul), (int)(16 * uiMul), C_CYAN);
    txt(s, x + 10 * uiMul, y, 18, C_TEXT);
}

// 文字に合わせた幅のボタン (翻訳で長さが変わっても入るように)
static float bw(const char *label, float minW) { return fmaxf(minW * uiMul, tw(label, 16) + 26 * uiMul); }

static void drawToolbar(float W) {
    ID_BASE;
    Rectangle bar = { 0, 0, W, 52 };
    DrawRectangleRec(bar, C_WHITE);
    DrawRectangle(0, 51, (int)W, 1, C_BORDER);
    // ロゴ
    drawLogo(12, 10, 32);
    txt("Hopla", 52, 13, 24, C_CYAN_DARK);

    // 左: 保存・戻す・やり直す
    float x = 130;
    Rectangle r;
    const char *lSave = T("保存"), *lUndo = T("元に戻す"), *lRedo = T("やり直す");
    r = (Rectangle){ x, 9, bw(lSave, 64), 34 }; if (button(ID(0), r, lSave, BS_NORMAL)) { if (saveScene() && GetTime() - otherAppMsgT > 8) setStatus(T("保存しました")); } tip(r, T("シーンとプロジェクトを保存します (Ctrl+S)")); x += r.width + 8;
    r = (Rectangle){ x, 9, bw(lUndo, 80), 34 }; if (button(ID(1), r, lUndo, BS_NORMAL)) doUndo(); tip(r, T("ひとつ前の状態に戻します (Ctrl+Z)")); x += r.width + 8;
    r = (Rectangle){ x, 9, bw(lRedo, 80), 34 }; if (button(ID(2), r, lRedo, BS_NORMAL)) doRedo(); tip(r, T("戻した操作をやり直します (Ctrl+Y)")); x += r.width + 16;

    // 右: 実行・書き出し・一覧・設定・ヘルプ
    float rx = W - 12;
    const char *lHelp = T("ヘルプ"), *lOpt = T("オプション"), *lList = T("プロジェクト一覧"), *lExp = T("書き出し"), *lRun = T("▶  ゲームを実行");
    r = (Rectangle){ rx - bw(lHelp, 70), 9, bw(lHelp, 70), 34 }; if (button(ID(6), r, lHelp, BS_GHOST)) help_open(NULL, NULL); tip(r, T("使い方・命令の一覧・よくあるエラーを見られます (F1)")); rx -= r.width + 4;
    r = (Rectangle){ rx - bw(lOpt, 70), 9, bw(lOpt, 70), 34 }; if (button(ID(7), r, lOpt, BS_GHOST)) openModal(MD_OPTIONS, NULL); tip(r, T("言語・画面の大きさ・文字の大きさなどを変えます")); rx -= r.width + 4;
    r = (Rectangle){ rx - bw(lList, 100), 9, bw(lList, 100), 34 }; if (button(ID(3), r, lList, BS_GHOST)) { bool ok = code_close(); if (saveScene() && ok) { projDir[0] = 0; errShow = false; } else if (!ok) setStatus(code_status()); } tip(r, T("保存して、プロジェクトの選択画面に戻ります")); rx -= r.width + 8;
    if (!IS_IOS) { r = (Rectangle){ rx - bw(lExp, 80), 9, bw(lExp, 80), 34 }; if (button(ID(4), r, lExp, BS_NORMAL)) openModal(MD_EXPORT, NULL); tip(r, T("配布できる形 (パソコン用の exe、スマホ・ブラウザ用、Android の apk) に書き出します")); rx -= r.width + 8; }
    r = (Rectangle){ rx - bw(lRun, 140), 7, bw(lRun, 140), 38 }; if (button(ID(5), r, lRun, BS_PRIMARY)) runGame(); tip(r, T("保存してゲームを起動します (F5)")); rx -= r.width + 16;

    // 真ん中: プロジェクト名 / シーン名
    char t[200]; snprintf(t, sizeof t, "%s  /  %s%s", proj.title, sceneName, dirty ? "  ●" : "");
    if (rx - x > 40) txtFit(t, x, 17, 16, C_SUB, rx - x);
}

// エラーの案内のカード (シーン画面の左下に出す)
static Rectangle errCardRect;
static void drawErrorPanel(Rectangle V) {
    ID_BASE;
    if (!errShow || code_is_open()) return;
    float w = fminf(600, V.width - 32), x = V.x + 16;
    float pad = 18, iw = w - pad * 2;
    char title[256], what[1024], fix[1024], sug[256], loc[400];
    err_text(&errInfo, 1, title, sizeof title);
    err_text(&errInfo, 2, what, sizeof what);
    err_text(&errInfo, 3, fix, sizeof fix);
    err_suggest_text(&errInfo, sug, sizeof sug);
    loc[0] = 0;
    if (errInfo.file[0] && errInfo.line > 0) snprintf(loc, sizeof loc, T("場所: %s の %d 行目"), errInfo.file, errInfo.line);
    else if (errInfo.file[0]) snprintf(loc, sizeof loc, T("場所: %s"), errInfo.file);
    float fs = TS(15), lh = fs * 1.5f;
    // 高さを先に測る
    float h = pad + 30 + (loc[0] ? 24 : 0) + (errInfo.code[0] ? 36 : 0);
    h += 24 + font_draw_wrapped(what, 0, 0, iw, fs, lh, C_TEXT, false) + 8;
    if (sug[0]) h += 28;
    h += 24 + font_draw_wrapped(fix, 0, 0, iw, fs, lh, C_TEXT, false) + 8;
    h += 22 + 50;
    float maxH = V.height - 32;
    if (h > maxH) h = maxH;
    float y0 = V.y + V.height - 16 - h;
    Rectangle card = { x, y0, w, h };
    errCardRect = card;
    DrawRectangleRounded((Rectangle){ x + 2, y0 + 4, w, h }, 0.04f, 8, (Color){ 0, 40, 60, 40 });
    DrawRectangleRounded(card, 0.04f, 8, C_WHITE);
    DrawRectangleRoundedLinesEx(card, 0.04f, 8, 1.5f, C_DANGER);
    ui_clip_begin(x, y0, w, h);
    float y = y0 + pad, tx = x + pad;
    DrawCircle((int)tx + 11, (int)y + 11, 11, C_DANGER);
    txtCenter("!", (Rectangle){ tx, y, 22, 22 }, 16, C_WHITE);
    txtFit(title, tx + 32, y + 1, 18, C_DANGER, iw - 70);
    Rectangle bx = { x + w - 40, y0 + 10, 28, 28 };
    if (button(ID(1), bx, "×", BS_GHOST)) errShow = false;
    y += 30;
    if (errPrecheck) { txtFit(T("実行の前のチェックで見つかりました"), tx + 32, y - 6, 13, C_SUB, iw - 32); y += 12; }
    if (loc[0]) { txtFit(loc, tx, y, 14, C_SUB, iw); y += 24; }
    if (errInfo.code[0]) {
        Rectangle cb = { tx, y, iw, 30 };
        DrawRectangleRounded(cb, 0.2f, 6, (Color){ 0xFD, 0xF1, 0xF2, 255 });
        const char *c = errInfo.code; while (*c == ' ' || *c == '\t') c++;
        txtFit(c, tx + 10, y + 7, 15, C_TEXT, iw - 20);
        y += 36;
    }
    txt(T("何が起きた?"), tx, y, 14, C_CYAN_DARK); y += 22;
    y += font_draw_wrapped(what, tx, y, iw, fs, lh, C_TEXT, true) + 8;
    if (sug[0]) { txtFit(sug, tx, y, 15, C_CYAN_DARK, iw); y += 28; }
    txt(T("直し方"), tx, y, 14, C_CYAN_DARK); y += 22;
    y += font_draw_wrapped(fix, tx, y, iw, fs, lh, C_TEXT, true) + 8;
    txtFit(errInfo.raw, tx, y, 12, C_SUB, iw);
    ui_clip_end();
    // ボタン (いつも下に)
    float by = y0 + h - 46, bx2 = tx;
    if (errInfo.file[0] && FileExists(pj(errInfo.file))) {
        const char *l = T("スクリプトを開いて直す");
        Rectangle b = { bx2, by, bw(l, 120), 34 };
        if (button(ID(2), b, l, BS_PRIMARY)) {
            openCode(errInfo.file);
            code_goto(errInfo.line, title);
        }
        bx2 += b.width + 8;
    }
    {
        const char *l = T("くわしく");
        Rectangle b = { bx2, by, bw(l, 80), 34 };
        if (button(ID(3), b, l, BS_NORMAL)) help_open("errors", errInfo.id);
        bx2 += b.width + 8;
    }
    if (errPrecheck) {
        const char *l = T("それでも実行");
        Rectangle b = { bx2, by, bw(l, 90), 34 };
        if (button(ID(4), b, l, BS_GHOST)) runGameEx(true);
    }
}

static float leftScroll = 0;
static void drawLeftPanel(Rectangle P) {
    ID_BASE;
    panelBg(P);
    DrawRectangle((int)(P.x + P.width - 1), (int)P.y, 1, (int)P.height, C_BORDER);
    float x = P.x + 14, y = P.y + 14, w = P.width - 28;

    // --- シーン ---
    sectionTitle(T("シーン"), x, y);
    Rectangle addS = { x + w - 30, y - 4, 30, 28 };
    if (button(ID(0), addS, "＋", BS_NORMAL)) openModal(MD_NEW_SCENE, "");
    tip(addS, T("新しいシーンを作ります"));
    y += 32;
    // 見えるのは 5 行まで。それより多い時はホイールで送る (今のシーンはいつも見えるようにする)
    static int sceneTop = 0;
    static char lastScene[64] = "";
    const int rows = 5;
    float sceneH = fminf(sceneCount, rows) * 32;
    int maxTop = sceneCount > rows ? sceneCount - rows : 0;
    if (strcmp(lastScene, sceneName) != 0) {
        snprintf(lastScene, sizeof lastScene, "%s", sceneName);
        for (int i = 0; i < sceneCount; i++) if (strcmp(sceneList[i], sceneName) == 0) {
            if (i < sceneTop) sceneTop = i;
            if (i >= sceneTop + rows) sceneTop = i - rows + 1;
        }
    }
    Rectangle sceneArea = { x, y, w, sceneH };
    if (sceneCount > rows && hover(sceneArea)) {
        float wh = GetMouseWheelMove();
        if (wh < 0) sceneTop++; else if (wh > 0) sceneTop--;
    }
    if (sceneTop > maxTop) sceneTop = maxTop;
    if (sceneTop < 0) sceneTop = 0;
    float sbw = sceneCount > rows ? 10 : 0;   // スクロールバーの幅
    for (int r = 0; r < rows && sceneTop + r < sceneCount; r++) {
        int i = sceneTop + r;
        Rectangle it = { x, y + r * 32, w - sbw, 30 };
        bool cur = strcmp(sceneList[i], sceneName) == 0;
        bool h = hover(it);
        if (cur) DrawRectangleRounded(it, 0.2f, 6, C_CYAN_LIGHT);
        else if (h) DrawRectangleRounded(it, 0.2f, 6, (Color){ 0xEE, 0xF7, 0xFA, 255 });
        bool isStart = strcmp(sceneList[i], proj.start) == 0;
        txt(isStart ? "★" : T("・"), it.x + 8, it.y + 6, 16, isStart ? (Color){ 0xF0, 0xA0, 0x00, 255 } : C_SUB);
        txtFit(sceneList[i], it.x + 30, it.y + 6, 16, cur ? C_CYAN_DARK : C_TEXT, it.width - 36);
        if (h) hintText = isStart ? T("★ はゲームを始めたときに最初に開くシーンです") : T("クリックでこのシーンを編集します");
        if (h && sceneCount > rows) hintText = T("シーンが多い時は、ここでホイールを回すと ほかのシーンも出てきます");
        if (h && mPressed) { mouseUsed = true; switchScene(sceneList[i]); }
    }
    if (sceneCount > rows) {
        // スクロールバー (つまみを押すとその位置へ)
        Rectangle bar = { x + w - 6, y + 2, 5, sceneH - 6 };
        DrawRectangleRounded(bar, 1, 4, (Color){ 0xE4, 0xEE, 0xF2, 255 });
        float th = fmaxf(16, bar.height * rows / sceneCount);
        float ty = bar.y + (bar.height - th) * (maxTop ? (float)sceneTop / maxTop : 0);
        DrawRectangleRounded((Rectangle){ bar.x, ty, bar.width, th }, 1, 4, C_CYAN_MID);
        Rectangle grab = { bar.x - 6, bar.y, bar.width + 8, bar.height };
        if (hover(grab) && IsMouseButtonDown(MOUSE_BUTTON_LEFT)) {
            mouseUsed = true;
            float t = (mouse.y - bar.y - th / 2) / fmaxf(1, bar.height - th);
            sceneTop = (int)roundf(fminf(1, fmaxf(0, t)) * maxTop);
        }
    }
    y += sceneH + 4;
    Rectangle bStart = { x, y, (w - 8) * 0.62f, 30 };
    Rectangle bDel = { x + bStart.width + 8, y, w - bStart.width - 8, 30 };
    if (button(ID(1), bStart, T("★ 最初のシーンに"), BS_NORMAL)) { snprintf(proj.start, sizeof proj.start, "%s", sceneName); projectEdited(); setStatus(T("ゲームを始めたときにこのシーンが開きます")); }
    tip(bStart, T("今のシーンを、ゲームを始めたときに最初に開くシーンにします"));
    if (button(ID(2), bDel, T("削除"), BS_DANGER)) { if (sceneCount <= 1) setStatus(T("シーンが1つしかないので削除できません")); else openModal(MD_DELETE_SCENE, NULL); }
    tip(bDel, T("今のシーンを削除します"));
    y += 46;

    // --- オブジェクト ---
    sectionTitle(T("オブジェクト"), x, y);
    y += 32;
    float bw = (w - 16) / 3;
    Rectangle b1 = { x, y, bw, 30 }, b2 = { x + bw + 8, y, bw, 30 }, b3 = { x + (bw + 8) * 2, y, bw, 30 };
    if (button(ID(3), b1, T("＋四角"), BS_NORMAL)) addObject(OT_RECT, viewCenterWorld(), NULL);
    if (button(ID(4), b2, T("＋丸"), BS_NORMAL)) addObject(OT_CIRCLE, viewCenterWorld(), NULL);
    if (button(ID(5), b3, T("＋文字"), BS_NORMAL)) addObject(OT_TEXT, viewCenterWorld(), NULL);
    tip(b1, T("四角形をシーンの真ん中に置きます")); tip(b2, T("丸をシーンの真ん中に置きます")); tip(b3, T("文字をシーンの真ん中に置きます"));
    y += 38;
    txtFit(T("画像は下の「素材」から置けます"), x, y, 13, C_SUB, w);
    y += 22;

    float listBottom = P.y + P.height - 50;
    Rectangle list = { x, y, w, listBottom - y };
    DrawRectangleRounded(list, 0.03f, 6, C_WHITE);
    DrawRectangleRoundedLinesEx(list, 0.03f, 6, 1, C_BORDER);
    float itemH = 30;
    if (hover(list)) {
        leftScroll -= GetMouseWheelMove() * 40;
    }
    float maxS = fmaxf(0, objCount * itemH + 8 - list.height);
    if (leftScroll > maxS) leftScroll = maxS; if (leftScroll < 0) leftScroll = 0;
    ui_clip_begin((int)list.x + 1, (int)list.y + 1, (int)list.width - 2, (int)list.height - 2);
    if (objCount == 0) txt(T("まだ何もありません"), list.x + 12, list.y + 12, 15, C_SUB);
    // 上にあるものほど手前に描かれるよう、リストは「手前 → 奥」の順に表示
    for (int k = 0; k < objCount; k++) {
        int i = objCount - 1 - k;
        Rectangle it = { list.x + 4, list.y + 4 + k * itemH - leftScroll, list.width - 8, itemH - 2 };
        if (it.y + it.height < list.y || it.y > list.y + list.height) continue;
        bool h = hover(it) && CheckCollisionPointRec(mouse, list);
        if (i == sel) DrawRectangleRounded(it, 0.2f, 6, C_CYAN_LIGHT);
        else if (h) DrawRectangleRounded(it, 0.2f, 6, (Color){ 0xF0, 0xF8, 0xFA, 255 });
        // 種類のアイコン
        float ix = it.x + 14, iy = it.y + it.height / 2;
        Color oc = objs[i].type == OT_TEXT ? C_SUB : objs[i].color;
        if (oc.a < 60) oc = C_SUB;
        switch (objs[i].type) {
            case OT_RECT: DrawRectangle((int)ix - 7, (int)iy - 7, 14, 14, oc); DrawRectangleLines((int)ix - 7, (int)iy - 7, 14, 14, C_BORDER); break;
            case OT_CIRCLE: DrawCircle((int)ix, (int)iy, 7, oc); break;
            case OT_TEXT: txt("A", ix - 5, iy - 9, 16, C_CYAN_DARK); break;
            case OT_IMAGE: { Texture2D *tx = getTex(objs[i].image);
                if (tx) DrawTexturePro(*tx, objSrc(&objs[i], tx), (Rectangle){ ix - 9, iy - 9, 18, 18 }, (Vector2){ 0, 0 }, 0, WHITE);
                else DrawRectangleLines((int)ix - 8, (int)iy - 8, 16, 16, C_SUB); } break;
        }
        txtFit(objs[i].name, it.x + 30, it.y + 6, 16, objs[i].visible ? (i == sel ? C_CYAN_DARK : C_TEXT) : C_SUB, it.width - 56);
        Rectangle br = { it.x + it.width - 32, it.y, 32, it.height };   // { } を押すとスクリプトを開く
        bool hb = objs[i].script[0] && h && CheckCollisionPointRec(mouse, br);
        if (objs[i].script[0]) {
            if (hb) DrawRectangleRounded((Rectangle){ br.x + 2, br.y + 3, br.width - 4, br.height - 6 }, 0.3f, 6, C_CYAN_MID);
            txt("{ }", it.x + it.width - 26, it.y + 7, 13, C_CYAN);
            if (hb) tip(br, T("スクリプトを開きます (オブジェクトをダブルクリックでも開けます)"));
        }
        if (h && mPressed) {
            sel = i; mouseUsed = true;
            if (hb || dblClickOn(i)) openObjScript(i);
        }
    }
    ui_clip_end();

    // 並べ替え・複製・削除
    float by = P.y + P.height - 42;
    float qw = (w - 24) / 4;
    Rectangle u = { x, by, qw, 30 }, d = { x + qw + 8, by, qw, 30 }, cp = { x + (qw + 8) * 2, by, qw, 30 }, del = { x + (qw + 8) * 3, by, qw, 30 };
    if (button(ID(6), u, "↑", BS_NORMAL)) moveSelected(+1);
    if (button(ID(7), d, "↓", BS_NORMAL)) moveSelected(-1);
    if (button(ID(8), cp, T("複製"), BS_NORMAL)) duplicateSelected();
    if (button(ID(9), del, T("削除"), BS_DANGER)) deleteSelected();
    tip(u, T("選んだオブジェクトを手前に出します")); tip(d, T("選んだオブジェクトを奥に下げます"));
    tip(cp, T("選んだオブジェクトを複製します (Ctrl+D)")); tip(del, T("選んだオブジェクトを削除します (Delete)"));
}

// 入力欄の左の見出し。長い言語では文字を小さくして欄に収める
static void fieldLabel(const char *s, float x, float y) {
    float sz = 15, maxW = 78;
    while (sz > 11 && tw(s, sz) > maxW) sz -= 0.5f;
    if (tw(s, sz) <= maxW) { txt(s, x, y + 8 + (15 - sz) / 2, sz, C_SUB); return; }
    txtFit(s, x, y + 8 + (15 - sz) / 2, sz, C_SUB, maxW);
}

static void drawInspectorBody(Rectangle P, float *yp);
static void drawInspector(Rectangle P) {
    panelBg(P);
    DrawRectangle((int)P.x, (int)P.y, 1, (int)P.height, C_BORDER);
    // 縦に入りきらない時はホイールでスクロール
    static float inspScroll = 0, inspContentH = 0;
    if (uiInput && CheckCollisionPointRec(mouse, P) && !ddOpen) inspScroll -= GetMouseWheelMove() * 40;
    float maxS = fmaxf(0, inspContentH - P.height + 20);
    if (inspScroll > maxS) inspScroll = maxS; if (inspScroll < 0) inspScroll = 0;
    uiClip = P;
    ui_clip_begin((int)P.x + 1, (int)P.y, (int)P.width - 1, (int)P.height);
    float y0 = P.y + 14 - inspScroll;
    float y = y0;
    drawInspectorBody(P, &y);
    ui_clip_end();
    uiClip = (Rectangle){ -1e6f, -1e6f, 2e6f, 2e6f };
    inspContentH = y - y0 + 14;
    if (maxS > 0) {
        float bh = P.height * P.height / (inspContentH + 20);
        float by = P.y + (P.height - bh) * (inspScroll / maxS);
        DrawRectangleRounded((Rectangle){ P.x + P.width - 6, by, 4, bh }, 1, 4, C_CYAN_MID);
    }
}

static void drawInspectorBody(Rectangle P, float *yp) {
    ID_BASE;
    float x = P.x + 16, y = *yp, w = P.width - 32;
    float lw = 84; // ラベル幅
    float fx = x + lw, fw = w - lw;

    if (sel < 0 || sel >= objCount) {
        sectionTitle(T("プロジェクト設定"), x, y); y += 36;
        txt(T("オブジェクトを選ぶと、ここで調整できます"), x, y, 14, C_SUB); y += 30;
        fieldLabel(T("ゲーム名"), x, y);
        if (textField(ID(0), (Rectangle){ fx, y, fw, 34 }, proj.title, sizeof proj.title)) projectEdited();
        y += 44;
        fieldLabel(T("画面の幅"), x, y);
        static float pw, ph;
        if (focusId != ID(1) && activeId != ID(1)) pw = (float)proj.width;
        if (focusId != ID(2) && activeId != ID(2)) ph = (float)proj.height;
        if (numberField(ID(1), (Rectangle){ fx, y, fw, 34 }, &pw, 8, 160, 3840)) { proj.width = (int)pw; projectEdited(); }
        y += 44;
        fieldLabel(T("画面の高さ"), x, y);
        if (numberField(ID(2), (Rectangle){ fx, y, fw, 34 }, &ph, 8, 120, 2160)) { proj.height = (int)ph; projectEdited(); }
        y += 44;
        // よく使うサイズ
        const char *sizes[] = { "800×600", "1280×720", "720×1280", "1920×1080" };
        int sw[] = { 800, 1280, 720, 1920 }, sh[] = { 600, 720, 1280, 1080 };
        float bw = (fw - 8) / 2;
        for (int i = 0; i < 4; i++) {
            Rectangle b = { fx + (i % 2) * (bw + 8), y + (i / 2) * 36, bw, 30 };
            if (button(ID(10 + i), b, sizes[i], BS_NORMAL)) { proj.width = sw[i]; proj.height = sh[i]; dirty = true; projectEdited(); }
            tip(b, T("よく使う画面サイズにします (720×1280 はスマホの縦画面)"));
        }
        y += 82;
        fieldLabel(T("背景の色"), x, y);
        static char hex[16]; if (focusId != ID(3) && lastCommittedId != ID(3)) colorToHex(proj.bg, hex, sizeof hex);
        if (textField(ID(3), (Rectangle){ fx + 44, y, fw - 44, 34 }, hex, sizeof hex)) { Color c; if (hexToColor(hex, &c)) { proj.bg = c; projectEdited(); } }
        DrawRectangleRounded((Rectangle){ fx, y, 36, 34 }, 0.2f, 6, proj.bg);
        DrawRectangleRoundedLinesEx((Rectangle){ fx, y, 36, 34 }, 0.2f, 6, 1, C_BORDER);
        y += 42;
        float pw2 = (fw - 5 * 6) / 6;
        for (int i = 0; i < 12; i++) {
            Rectangle s = { fx + (i % 6) * (pw2 + 6), y + (i / 6) * (pw2 + 6), pw2, pw2 };
            DrawRectangleRounded(s, 0.25f, 6, PALETTE[i]);
            DrawRectangleRoundedLinesEx(s, 0.25f, 6, hover(s) ? 2 : 1, hover(s) ? C_CYAN : C_BORDER);
            if (hover(s) && mPressed) { proj.bg = PALETTE[i]; projectEdited(); mouseUsed = true; }
        }
        y += (pw2 + 6) * 2 + 16;
        fieldLabel(T("画面ボタン"), x, y);
        {
            const char *opts[] = { T("自動 (タッチしたら出す)"), T("いつも出す"), T("出さない") };
            int ch;
            if (dropdown(ID(14), (Rectangle){ fx, y, fw, 34 }, opts[proj.touchPad], opts, 3, &ch) && ch >= 0) { proj.touchPad = ch; projectEdited(); }
            tip((Rectangle){ fx, y, fw, 34 }, T("iPad などで遊ぶ時に、画面に矢印とA・Bボタンを出します (A=スペース、B=エンター)"));
        }
        y += 48;
        fieldLabel(T("アイコン"), x, y);
        {
            // 書き出したゲームのアイコン (Android のホーム画面・ブラウザのタブ・パソコン版の窓)。images の画像から選ぶ
            const char *items[257]; int n = 0;
            items[n++] = T("Hopla のアイコン");
            for (int i = 0; i < imageCount && n < 257; i++) items[n++] = imageList[i];
            char icp[2300]; bool has = projIconFile(icp, sizeof icp);
            const char *cur = proj.icon[0] ? GetFileName(proj.icon) : has ? "icon.png" : T("Hopla のアイコン");
            Rectangle pv = { fx, y, 34, 34 };
            Rectangle fr = { fx + 42, y, fw - 42, 34 };
            int ch;
            if (dropdown(ID(15), fr, cur, items, n, &ch) && ch >= 0) {
                if (ch == 0) proj.icon[0] = 0; else snprintf(proj.icon, sizeof proj.icon, "%s", imageList[ch - 1]);
                projectEdited();
            }
            drawIconPreview(pv);
            noteIconDrop((Rectangle){ fx, y, fw, 34 });
            tip(fr, T("書き出したゲームのアイコンです (Android のホーム画面・ブラウザのタブ・パソコン版の窓)。画像をここにドラッグしても変えられます。正方形の画像 (512×512 など) がきれいです"));
        }
        y += 48;
        txt(T("ゲームを始めたときのシーン:"), x, y, 14, C_SUB);
        char st[100]; snprintf(st, sizeof st, "★ %s", proj.start);
        txt(st, x, y + 22, 16, C_TEXT);
        *yp = y + 44;
        return;
    }

    Obj *o = &objs[sel];
    char ttl[128]; snprintf(ttl, sizeof ttl, T("インスペクター  (%s)"), T(TYPE_NAMES[o->type]));
    sectionTitle(ttl, x, y); y += 38;

    fieldLabel(T("名前"), x, y);
    char nameBefore[128]; snprintf(nameBefore, sizeof nameBefore, "%s", o->name);
    if (textField(ID(20), (Rectangle){ fx, y, fw, 34 }, o->name, sizeof o->name) && nameBefore[0] && o->name[0] && strcmp(nameBefore, o->name) != 0) {
        // 同じ名前の物がまだシーンにあれば、find はそちらを見つけるので何もしない
        bool still = false;
        for (int i = 0; i < objCount; i++) if (i != sel && strcmp(objs[i].name, nameBefore) == 0) still = true;
        if (!still) {
            code_save();   // 開いているスクリプトの書きかけを先にファイルへ
            int c = renameInScripts(nameBefore, o->name, false);
            if (c > 0) {
                snprintf(renOld, sizeof renOld, "%s", nameBefore); snprintf(renNew, sizeof renNew, "%s", o->name); renCount = c;
                openModal(MD_RENAME_REFS, NULL);
            }
        }
    }
    tip((Rectangle){ fx, y, fw, 34 }, T("スクリプトから find(\"名前\") でこのオブジェクトを探せます"));
    y += 44;
    if (!strstr(o->extra, ", group = ")) {   // シーンに表 { "a", "b" } で書いてある時は、ここには出さない (そのまま残す)
        fieldLabel(T("グループ"), x, y);
        Rectangle gr = { fx, y, fw, 34 };
        textField(ID(52), gr, o->group, sizeof o->group);
        if (!o->group[0] && focusId != ID(52)) txt(T("例: enemy"), gr.x + 10, gr.y + 8, 15, (Color){ 0x9F, 0xC4, 0xD0, 255 });
        tip(gr, T("同じグループの物は find_group(\"enemy\") でまとめて探せます。空白で区切るといくつでも (enemy boss)"));
        y += 44;
    }

    float hw = (fw - 8) / 2;
    fieldLabel(T("位置"), x, y);
    txt("X", fx - 14, y + 9, 13, C_SUB);
    numberField(ID(21), (Rectangle){ fx, y, hw, 34 }, &o->x, 1, -100000, 100000);
    txt("Y", fx + hw + 8, y + 9, 13, C_SUB);
    numberField(ID(22), (Rectangle){ fx + hw + 22, y, hw - 14, 34 }, &o->y, 1, -100000, 100000);
    y += 44;

    if (o->type != OT_TEXT) {
        fieldLabel(T("大きさ"), x, y);
        txt("W", fx - 14, y + 9, 13, C_SUB); txt("H", fx + hw + 8, y + 9, 13, C_SUB);
        numberField(ID(23), (Rectangle){ fx, y, hw, 34 }, &o->w, 1, 1, 100000);
        numberField(ID(24), (Rectangle){ fx + hw + 22, y, hw - 14, 34 }, &o->h, 1, 1, 100000);
        y += 44;
    }
    if (o->type == OT_RECT || o->type == OT_IMAGE) {
        fieldLabel(T("回転"), x, y);
        numberField(ID(25), (Rectangle){ fx, y, hw, 34 }, &o->rot, 1, -3600, 3600);
        txt(T("度"), fx + hw + 8, y + 9, 15, C_SUB);
        y += 44;
    }
    if (o->type == OT_TEXT) {
        fieldLabel(T("文字"), x, y);
        textField(ID(26), (Rectangle){ fx, y, fw, 34 }, o->text, sizeof o->text);
        y += 44;
        fieldLabel(T("文字サイズ"), x, y);
        numberField(ID(27), (Rectangle){ fx, y, hw, 34 }, &o->size, 1, 6, 400);
        y += 44;
        {   // 手で広げた当たりの範囲 (w・h) を、文字の大きさに戻す
            Rectangle fit = { fx, y, fw, 30 };
            if (button(ID(53), fit, T("大きさを文字に合わせる"), BS_NORMAL)) {
                objFont(o, 1);
                Vector2 m = font_measure(o->text[0] ? o->text : " ", o->size);
                objFont(o, 0);
                if (roundf(m.x) != o->w || roundf(m.y) != o->h) { checkpoint(); o->w = roundf(m.x); o->h = roundf(m.y); }
                o->fitHash = textHash(o->text) | 1; o->fitSize = o->size;
            }
            tip(fit, T("クリックや当たりの範囲 (幅・高さ) を、今の文字の大きさに戻します"));
            y += 40;
        }
        {   // フォント: fonts/ の .ttf・.otf から選ぶ (ゲームの text の 7 番目と同じ。シーンには font = "fonts/xx.ttf" と書く)
            char cur[512] = ""; const char *p = strstr(o->extra, ", font = \"");
            if (p) { int n = 0; p += 10; while (*p && *p != '"' && n < (int)sizeof cur - 1) cur[n++] = *p++; cur[n] = 0; }
            const char *items[257]; int n = 0;
            items[n++] = T("(ゲームのいつもの字)");
            for (int i = 0; i < fontCount && n < 257; i++) items[n++] = fontList[i];
            fieldLabel(T("フォント"), x, y);
            Rectangle fr = { fx, y, fw, 34 };
            int ch;
            if (dropdown(ID(54), fr, cur[0] ? cur : items[0], items, n, &ch) && ch >= 0 && ch < n) {
                const char *rel = ch == 0 ? "" : items[ch];
                if (strcmp(rel, cur) != 0) {
                    // 今の w・h が前のフォントの文字の大きさのまま (手で広げていない) なら、新しいフォントで合わせ直す
                    objFont(o, 1);
                    Vector2 m = font_measure(o->text[0] ? o->text : " ", o->size);
                    objFont(o, 0);
                    bool fitted = fabsf(o->w - roundf(m.x)) < 1.5f && fabsf(o->h - roundf(m.y)) < 1.5f;
                    Obj keep = *o;
                    checkpoint();
                    if (setObjFont(o, rel)) { if (fitted) o->fitHash = 0; }
                    else { *o = keep; setStatus(T("手で書いた項目が多すぎて、フォントを書きこめませんでした")); }
                }
            }
            tip(fr, fontCount ? T("プロジェクトの fonts フォルダの .ttf・.otf から選べます (ゲームの text の 7 番目と同じ)")
                              : T("プロジェクトに fonts フォルダを作って .ttf・.otf を入れると、ここで選べます"));
            y += 44;
        }
    }
    if (o->type == OT_IMAGE) {
        fieldLabel(T("画像"), x, y);
        const char *items[256]; int n = 0;
        for (int i = 0; i < imageCount && n < 256; i++) items[n++] = imageList[i];
        int ch;
        if (dropdown(ID(28), (Rectangle){ fx, y, fw, 34 }, o->image[0] ? GetFileName(o->image) : T("(選んでください)"), items, n, &ch) && ch >= 0 && ch < imageCount) {
            checkpoint(); snprintf(o->image, sizeof o->image, "%s", imageList[ch]);
            Texture2D *tx = getTex(o->image); if (tx) { o->w = (float)tx->width; o->h = (float)tx->height; }
        }
        y += 44;
        Rectangle real = { fx, y, fw, 30 };
        if (button(ID(29), real, T("元の大きさに戻す"), BS_NORMAL)) { Texture2D *tx = getTex(o->image); if (tx) { checkpoint(); o->w = (float)tx->width; o->h = (float)tx->height; } }
        y += 40;
        checkbox(ID(30), fx, y, &o->flip, T("左右反転"));
        y += 32;
    }

    // 色
    fieldLabel(o->type == OT_IMAGE ? T("色味") : T("色"), x, y);
    static char hex[16]; if (focusId != ID(31) && lastCommittedId != ID(31)) colorToHex(o->color, hex, sizeof hex);
    DrawRectangleRounded((Rectangle){ fx, y, 36, 34 }, 0.2f, 6, o->color);
    DrawRectangleRoundedLinesEx((Rectangle){ fx, y, 36, 34 }, 0.2f, 6, 1, C_BORDER);
    if (textField(ID(31), (Rectangle){ fx + 44, y, fw - 44, 34 }, hex, sizeof hex)) { Color c; if (hexToColor(hex, &c)) o->color = c; }
    y += 42;
    float pw2 = (fw - 5 * 6) / 6;
    for (int i = 0; i < 12; i++) {
        Rectangle s = { fx + (i % 6) * (pw2 + 6), y + (i / 6) * (pw2 + 6), pw2, pw2 };
        DrawRectangleRounded(s, 0.25f, 6, PALETTE[i]);
        DrawRectangleRoundedLinesEx(s, 0.25f, 6, hover(s) ? 2 : 1, hover(s) ? C_CYAN : C_BORDER);
        if (hover(s) && mPressed) { checkpoint(); unsigned char a = o->color.a; o->color = PALETTE[i]; o->color.a = a; mouseUsed = true; }
    }
    y += (pw2 + 6) * 2 + 6;
    fieldLabel(T("不透明度"), x, y);
    static float a; if (focusId != ID(32) && activeId != ID(32) && lastCommittedId != ID(32)) a = o->color.a;
    if (numberField(ID(32), (Rectangle){ fx, y, hw, 34 }, &a, 1, 0, 255)) o->color.a = (unsigned char)a;
    txt("0〜255", fx + hw + 8, y + 9, 14, C_SUB);
    y += 44;

    checkbox(ID(33), fx, y, &o->visible, T("表示する"));
    y += 32;
    checkbox(ID(37), fx, y, &o->draggable, T("マウスでドラッグできる"));
    tip((Rectangle){ fx, y, fw, 20 }, T("ゲーム中にマウスでつかんで動かせます (スクリプトの on_drop で置いた時の処理を書けます)"));
    y += 32;
    checkbox(ID(60), fx, y, &o->ui, T("UI として表示"));
    tip((Rectangle){ fx, y, fw, 20 }, T("スコアやボタンなど。画面を暗くした時 (darkness) も暗くならずに見えます"));
    y += 32;
    fieldLabel(T("光の半径"), x, y);
    numberField(ID(61), (Rectangle){ fx, y, hw, 34 }, &o->light, 1, 0, 2000);
    txt(T("0 = 光らない"), fx + hw + 8, y + 9, 14, C_SUB);
    tip((Rectangle){ fx, y, hw, 34 }, T("darkness で画面を暗くした時、この物のまわりが明るくなります"));
    y += 44;
    {
        // 物理: body = "dynamic" などを選ぶだけで 落ちる・ぶつかる
        fieldLabel(T("物理"), x, y);
        const char *items[4] = { T("なし"), T("動く (落ちる・はねる)"), T("動かない (床・壁)"), T("決まった動き (動く床)") };
        int ch;
        if (dropdown(ID(62), (Rectangle){ fx, y, fw, 34 }, items[o->body >= 0 && o->body <= 3 ? o->body : 0], items, 4, &ch) && ch >= 0 && ch <= 3) {
            checkpoint(); o->body = ch;
        }
        tip((Rectangle){ fx, y, fw, 34 }, T("「動く」にすると、ゲームを始めた時に重力で落ちて、ほかの物理の物とぶつかります"));
        y += 44;
        if (o->body == 1) {
            fieldLabel(T("はね"), x, y);
            numberField(ID(63), (Rectangle){ fx, y, hw, 34 }, &o->bounce, 0.1f, 0, 1);
            txt("0〜1", fx + hw + 8, y + 9, 14, C_SUB);
            tip((Rectangle){ fx, y, hw, 34 }, T("0 ははねない、1 に近いほど よくはねます"));
            y += 44;
        }
    }
    if (o->type == OT_RECT || o->type == OT_IMAGE) {
        checkbox(ID(38), fx, y, &o->shadow, T("影をつける"));
        y += 32;
    }
    if (o->type == OT_RECT) {
        if (checkbox(ID(39), fx, y, &o->hasBorder, T("ふちをつける")) && o->hasBorder && o->borderW <= 0) o->borderW = 3;
        y += 32;
        if (o->hasBorder) {
            fieldLabel(T("ふちの色"), x, y);
            static char bhex[16]; if (focusId != ID(40) && lastCommittedId != ID(40)) colorToHex(o->border, bhex, sizeof bhex);
            DrawRectangleRounded((Rectangle){ fx, y, 36, 34 }, 0.2f, 6, o->border);
            DrawRectangleRoundedLinesEx((Rectangle){ fx, y, 36, 34 }, 0.2f, 6, 1, C_BORDER);
            if (textField(ID(40), (Rectangle){ fx + 44, y, fw - 44, 34 }, bhex, sizeof bhex)) { Color c; if (hexToColor(bhex, &c)) o->border = c; }
            y += 44;
            fieldLabel(T("ふちの太さ"), x, y);
            numberField(ID(41), (Rectangle){ fx, y, hw, 34 }, &o->borderW, 1, 0, 100);
            y += 44;
        }
    }
    y += 4;

    // スクリプト
    DrawRectangle((int)x, (int)y, (int)w, 1, C_BORDER); y += 12;
    sectionTitle(T("スクリプト"), x, y); y += 32;
    {
        const char *items[257]; int n = 0;
        items[n++] = T("(なし)");
        for (int i = 0; i < scriptCount && n < 257; i++) items[n++] = scriptList[i];
        int ch;
        if (dropdown(ID(34), (Rectangle){ x, y, w, 34 }, o->script[0] ? GetFileName(o->script) : T("(なし)"), items, n, &ch)) {
            checkpoint();
            if (ch <= 0) o->script[0] = 0; else snprintf(o->script, sizeof o->script, "%s", scriptList[ch - 1]);
        }
        y += 42;
        float hb = (w - 8) / 2;
        Rectangle bn = { x, y, hb, 32 }, bo = { x + hb + 8, y, hb, 32 };
        if (button(ID(35), bn, T("＋ 新しく作る"), BS_NORMAL)) {
            char base[64]; snprintf(base, sizeof base, "%s", o->name);
            for (char *c = base; *c; c++) if (strchr("\\/:*?\"<>|. ", *c)) *c = '_';
            openModal(MD_NEW_SCRIPT, base);
        }
        tip(bn, T("このオブジェクト用のスクリプトを作って開きます"));
        if (button(ID(36), bo, T("開く"), BS_NORMAL)) { if (o->script[0]) openCode(o->script); else setStatus(T("スクリプトが付いていません")); }
        tip(bo, T("スクリプトを開いて編集します"));
        y += 42;
        txt(T("スクリプトの中では self.x などで"), x, y, 14, C_SUB);
        txt(T("このオブジェクトを動かせます"), x, y + 18, 14, C_SUB);
        y += 40;
    }
    *yp = y;
}

// 素材パネル
static int assetTab = 0;
static float assetScroll = 0;
static int dragAssetKind = -1; static char dragAsset[256]; static bool dragAssetMoved = false; static Vector2 dragAssetStart;
static Sound previewSnd; static bool previewLoaded = false;

static void drawAssets(Rectangle P) {
    ID_BASE;
    DrawRectangleRec(P, C_WHITE);
    DrawRectangle((int)P.x, (int)P.y, (int)P.width, 1, C_BORDER);
    // タブ
    const char *tabs[] = { T("画像"), T("音"), T("スクリプト") };
    float tx = P.x + 10;
    for (int i = 0; i < 3; i++) {
        Rectangle t = { tx, P.y + 1, 96, 32 };
        if (button(ID(i), t, tabs[i], assetTab == i ? BS_TAB_ON : BS_TAB_OFF)) { assetTab = i; assetScroll = 0; }
        tx += 100;
    }
    // 右側のボタンは右端から詰めて並べ、タブと重なる時は小さくする
    float rx = P.x + P.width - 10;
    if (assetTab == 2) {
        float w = fminf(bw(T("＋ 新しいスクリプト"), 110), fmaxf(60, (rx - tx) / 2 - 6));
        Rectangle ns = { rx - w, P.y + 4, w, 26 };
        if (button(ID(6), ns, T("＋ 新しいスクリプト"), BS_GHOST)) openModal(MD_NEW_SCRIPT, "script");
        rx -= w + 8;
    }
    const char *sub = assetTab == 0 ? "images" : assetTab == 1 ? "sounds" : "scripts";
    if (!IS_IOS && rx - tx > 60) {
        float w = fminf(bw(T("フォルダを開く"), 100), rx - tx - 4);
        Rectangle openF = { rx - w, P.y + 4, w, 26 };
        if (button(ID(5), openF, T("フォルダを開く"), BS_GHOST)) { MakeDirectory(pj(sub)); plat_open_path(pj(sub)); }
        tip(openF, T("素材のフォルダをエクスプローラーで開きます"));
        rx -= w + 10;
    }
    if (rx - tx > tw(T("素材"), 15) + 8) txt(T("素材"), rx - tw(T("素材"), 15), P.y + 9, 15, C_SUB);
    DrawRectangle((int)P.x, (int)P.y + 33, (int)P.width, 1, C_BORDER);

    Rectangle area = { P.x, P.y + 34, P.width, P.height - 34 };
    if (hover(area)) assetScroll -= GetMouseWheelMove() * 60;
    if (assetScroll < 0) assetScroll = 0;
    ui_clip_begin((int)area.x, (int)area.y, (int)area.width, (int)area.height);
    float x = area.x + 12 - assetScroll, y = area.y + 10;
    if (assetTab == 0) {
        if (imageCount == 0) txt(IS_IOS ? T("「ファイル」アプリで、このプロジェクトの images フォルダに画像を入れると使えます") : T("画像 (png / jpg) をこのウィンドウにドラッグすると取り込めます"), area.x + 14, y + 20, 16, C_SUB);
        for (int i = 0; i < imageCount; i++) {
            Rectangle c = { x + i * 92, y, 84, area.height - 20 };
            bool h = hover(c) && CheckCollisionPointRec(mouse, area);
            DrawRectangleRounded(c, 0.1f, 6, h ? C_CYAN_LIGHT : C_PANEL);
            DrawRectangleRoundedLinesEx(c, 0.1f, 6, 1, h ? C_CYAN : C_BORDER);
            Texture2D *t = getTex(imageList[i]);
            if (t) {
                float s = fminf(64.0f / t->width, 64.0f / t->height);
                float dw = t->width * s, dh = t->height * s;
                DrawTexturePro(*t, (Rectangle){ 0, 0, (float)t->width, (float)t->height }, (Rectangle){ c.x + (84 - dw) / 2, c.y + 6 + (64 - dh) / 2, dw, dh }, (Vector2){ 0, 0 }, 0, WHITE);
            }
            txtFit(GetFileName(imageList[i]), c.x + 6, c.y + c.height - 22, 13, C_TEXT, c.width - 12);
            if (h) hintText = T("クリックでシーンの真ん中に置く / シーンへドラッグして好きな場所に置く");
            if (h && mPressed) { dragAssetKind = 0; snprintf(dragAsset, sizeof dragAsset, "%s", imageList[i]); dragAssetMoved = false; dragAssetStart = mouse; mouseUsed = true; }
        }
    } else if (assetTab == 1) {
        if (soundCount == 0) txt(IS_IOS ? T("「ファイル」アプリで、このプロジェクトの sounds フォルダに音を入れると使えます") : T("音 (wav / ogg / mp3) をこのウィンドウにドラッグすると取り込めます"), area.x + 14, y + 20, 16, C_SUB);
        for (int i = 0; i < soundCount; i++) {
            Rectangle c = { x + (i % 4) * 250, y + (i / 4) * 40, 240, 34 };
            bool h = hover(c) && CheckCollisionPointRec(mouse, area);
            DrawRectangleRounded(c, 0.2f, 6, h ? C_CYAN_LIGHT : C_PANEL);
            txt("♪", c.x + 10, c.y + 7, 16, C_CYAN);
            txtFit(GetFileName(soundList[i]), c.x + 32, c.y + 8, 15, C_TEXT, c.width - 40);
            if (h) hintText = T("クリックで試し聴き。スクリプトで sound(\"sounds/名前\") と書くと鳴ります");
            if (h && mPressed) {
                mouseUsed = true;
                if (previewLoaded) UnloadSound(previewSnd);
                previewSnd = LoadSound(pj(soundList[i])); previewLoaded = previewSnd.frameCount > 0;
                if (previewLoaded) PlaySound(previewSnd);
                SetClipboardText(TextFormat("sound(\"%s\")", soundList[i]));
                setStatus(T("試し聴き中。sound(...) の書き方をクリップボードにコピーしました"));
            }
        }
    } else {
        if (scriptCount == 0) txt(T("スクリプトはまだありません。インスペクターの「＋ 新しく作る」から作れます"), area.x + 14, y + 20, 16, C_SUB);
        for (int i = 0; i < scriptCount; i++) {
            Rectangle c = { x + (i % 4) * 250, y + (i / 4) * 40, 240, 34 };
            bool h = hover(c) && CheckCollisionPointRec(mouse, area);
            DrawRectangleRounded(c, 0.2f, 6, h ? C_CYAN_LIGHT : C_PANEL);
            txt("{ }", c.x + 8, c.y + 8, 14, C_CYAN);
            txtFit(GetFileName(scriptList[i]), c.x + 36, c.y + 8, 15, C_TEXT, c.width - 44);
            if (h) hintText = T("クリックで開く / オブジェクトにドラッグすると付けられます");
            if (h && mPressed) { dragAssetKind = 2; snprintf(dragAsset, sizeof dragAsset, "%s", scriptList[i]); dragAssetMoved = false; dragAssetStart = mouse; mouseUsed = true; }
        }
    }
    ui_clip_end();
}

// ============================================================
// シーン画面
// ============================================================
static int dragMode = 0; // 0 なし 1 移動 2 リサイズ 3 パン
static int dragHandle = -1;
static Vector2 dragWorldStart; static Obj dragObjStart; static bool dragChanged = false;

static Rectangle objRect(const Obj *o) { return (Rectangle){ o->x, o->y, o->w, o->h }; }

static void drawObjWorld(const Obj *o, bool editorDim) {
    Color c = o->color;
    if (!o->visible) c.a = (unsigned char)(c.a * 0.3f);
    (void)editorDim;
    if (o->shadow && (o->type == OT_RECT || o->type == OT_IMAGE))
        DrawRectanglePro((Rectangle){ o->x + 6 + o->w / 2, o->y + 8 + o->h / 2, o->w, o->h }, (Vector2){ o->w / 2, o->h / 2 }, o->rot, (Color){ 0, 0, 0, (unsigned char)(c.a * 0.35f) });
    if (o->hasBorder && o->type == OT_RECT && o->borderW > 0) {
        float b = o->borderW; Color bc = o->border; if (!o->visible) bc.a = (unsigned char)(bc.a * 0.3f);
        DrawRectanglePro((Rectangle){ o->x + o->w / 2, o->y + o->h / 2, o->w + b * 2, o->h + b * 2 }, (Vector2){ o->w / 2 + b, o->h / 2 + b }, o->rot, bc);
    }
    switch (o->type) {
        case OT_RECT:
            if (o->rot == 0) DrawRectangleRec(objRect(o), c);
            else DrawRectanglePro((Rectangle){ o->x + o->w / 2, o->y + o->h / 2, o->w, o->h }, (Vector2){ o->w / 2, o->h / 2 }, o->rot, c);
            break;
        case OT_CIRCLE:
            DrawEllipse((int)(o->x + o->w / 2), (int)(o->y + o->h / 2), o->w / 2, o->h / 2, c);
            break;
        case OT_TEXT:
            objFont(o, 1);   // ゲームと同じフォントで (font = "..." があればそのフォント)
            font_draw(o->text, o->x, o->y, o->size, c);
            objFont(o, 0);
            break;
        case OT_IMAGE: {
            Texture2D *t = getTex(o->image);
            if (t) {
                Rectangle src = objSrc(o, t);
                if (o->flip) src.width = -src.width;
                DrawTexturePro(*t, src, (Rectangle){ o->x + o->w / 2, o->y + o->h / 2, o->w, o->h }, (Vector2){ o->w / 2, o->h / 2 }, o->rot, c);
            } else {
                DrawRectangleLinesEx(objRect(o), 2, C_DANGER);
                font_draw(T("画像なし"), o->x + 4, o->y + 4, 14, C_DANGER);
            }
        } break;
    }
}

static Rectangle handleRect(const Obj *o, int k) {
    float hs = 10 / cam.zoom;
    float hx = (k == 0 || k == 3) ? o->x : o->x + o->w;
    float hy = (k == 0 || k == 1) ? o->y : o->y + o->h;
    return (Rectangle){ hx - hs / 2, hy - hs / 2, hs, hs };
}

static void sceneView(Rectangle V) {
    ID_BASE;
    viewRect = V;
    DrawRectangleRec(V, C_VIEWBG);
    bool inView = uiInput && CheckCollisionPointRec(mouse, V) && !mouseUsed;
    Vector2 wm = GetScreenToWorld2D(mouse, cam);

    // ズーム
    if (inView && activeId == 0) {
        float wheel = GetMouseWheelMove();
        if (wheel != 0) {
            Vector2 before = GetScreenToWorld2D(mouse, cam);
            cam.zoom *= wheel > 0 ? 1.1f : 1 / 1.1f;
            if (cam.zoom < 0.1f) cam.zoom = 0.1f; if (cam.zoom > 8) cam.zoom = 8;
            Vector2 after = GetScreenToWorld2D(mouse, cam);
            cam.target.x += before.x - after.x; cam.target.y += before.y - after.y;
        }
    }
    // 2本指: ピンチでズーム、そのまま動かして画面移動 (iPad など)
    static bool pinching = false; static float pinchDist = 0; static Vector2 pinchCenter;
    if (GetTouchPointCount() >= 2) {
        Vector2 a = GetTouchPosition(0), b = GetTouchPosition(1);
        a.x /= g_uiScale; a.y /= g_uiScale; b.x /= g_uiScale; b.y /= g_uiScale;
        Vector2 c = { (a.x + b.x) / 2, (a.y + b.y) / 2 };
        float d = sqrtf((a.x - b.x) * (a.x - b.x) + (a.y - b.y) * (a.y - b.y));
        if (!pinching && CheckCollisionPointRec(c, V) && uiInput) {
            pinching = true; pinchDist = d; pinchCenter = c;
            // 1本目の指で始まった移動は取り消す
            if ((dragMode == 1 || dragMode == 2) && sel >= 0) {
                if (dragChanged) { objs[sel] = dragObjStart; if (undoCount) free(undoStack[--undoCount]); }
                dragMode = 0;
            }
            dragAssetKind = -1;
        }
        if (pinching && d > 10 && pinchDist > 10) {
            Vector2 before = GetScreenToWorld2D(c, cam);
            cam.zoom *= d / pinchDist;
            if (cam.zoom < 0.1f) cam.zoom = 0.1f; if (cam.zoom > 8) cam.zoom = 8;
            Vector2 after = GetScreenToWorld2D(c, cam);
            cam.target.x += before.x - after.x; cam.target.y += before.y - after.y;
            cam.target.x -= (c.x - pinchCenter.x) / cam.zoom; cam.target.y -= (c.y - pinchCenter.y) / cam.zoom;
            pinchDist = d; pinchCenter = c;
        }
        mPressed = mReleased = false; mDown = false;
        inView = false;
    } else if (pinching) {
        pinching = false;
        mPressed = mReleased = false;
        inView = false;
    }

    // パン
    if (inView && (IsMouseButtonPressed(MOUSE_BUTTON_RIGHT) || IsMouseButtonPressed(MOUSE_BUTTON_MIDDLE) || (IsKeyDown(KEY_SPACE) && mPressed && focusId == 0))) dragMode = 3;
    if (dragMode == 3) {
        Vector2 d = GetMouseDelta(); d.x /= g_uiScale; d.y /= g_uiScale;
        cam.target.x -= d.x / cam.zoom; cam.target.y -= d.y / cam.zoom;
        if (!IsMouseButtonDown(MOUSE_BUTTON_RIGHT) && !IsMouseButtonDown(MOUSE_BUTTON_MIDDLE) && !mDown) dragMode = 0;
    }

    // 左クリック: ハンドル → オブジェクト → 空き
    if (inView && mPressed && dragMode == 0 && !IsKeyDown(KEY_SPACE) && activeId == 0) {
        bool got = false;
        if (sel >= 0 && objs[sel].type != OT_TEXT) {
            for (int k = 0; k < 4; k++) {
                Rectangle hr = handleRect(&objs[sel], k);
                hr.x -= 3 / cam.zoom; hr.y -= 3 / cam.zoom; hr.width += 6 / cam.zoom; hr.height += 6 / cam.zoom;
                if (CheckCollisionPointRec(wm, hr)) { dragMode = 2; dragHandle = k; got = true; break; }
            }
        }
        if (!got) {
            int hitI = -1;
            for (int i = objCount - 1; i >= 0; i--) if (CheckCollisionPointRec(wm, objRect(&objs[i]))) { hitI = i; break; }
            sel = hitI;
            if (hitI >= 0) dragMode = 1;
            if (hitI >= 0 && dblClickOn(hitI)) { dragMode = 0; openObjScript(hitI); }   // ダブルクリックでスクリプトを開く
        }
        if (dragMode == 1 || dragMode == 2) { dragWorldStart = wm; dragObjStart = objs[sel]; dragChanged = false; }
        mouseUsed = true;
    }
    if ((dragMode == 1 || dragMode == 2) && sel >= 0) {
        float dx = wm.x - dragWorldStart.x, dy = wm.y - dragWorldStart.y;
        if (!dragChanged && (fabsf(dx) * cam.zoom > 2 || fabsf(dy) * cam.zoom > 2)) {
            // 変更前の状態を元に戻す用に保存
            Obj now = objs[sel]; objs[sel] = dragObjStart; checkpoint(); objs[sel] = now;
            dragChanged = true;
        }
        if (dragChanged) {
            Obj *o = &objs[sel];
            if (dragMode == 1) {
                o->x = snapv(dragObjStart.x + dx); o->y = snapv(dragObjStart.y + dy);
            } else {
                float x0 = dragObjStart.x, y0 = dragObjStart.y, x1 = x0 + dragObjStart.w, y1 = y0 + dragObjStart.h;
                if (dragHandle == 0 || dragHandle == 3) x0 = snapv(x0 + dx); else x1 = snapv(x1 + dx);
                if (dragHandle == 0 || dragHandle == 1) y0 = snapv(y0 + dy); else y1 = snapv(y1 + dy);
                if (x1 - x0 < 4) { if (dragHandle == 0 || dragHandle == 3) x0 = x1 - 4; else x1 = x0 + 4; }
                if (y1 - y0 < 4) { if (dragHandle == 0 || dragHandle == 1) y0 = y1 - 4; else y1 = y0 + 4; }
                // Shift で縦横比を保つ
                if (IsKeyDown(KEY_LEFT_SHIFT) && dragObjStart.w > 0 && dragObjStart.h > 0) {
                    float ratio = dragObjStart.w / dragObjStart.h;
                    float nh = (x1 - x0) / ratio;
                    if (dragHandle == 0 || dragHandle == 1) y0 = y1 - nh; else y1 = y0 + nh;
                }
                o->x = x0; o->y = y0; o->w = x1 - x0; o->h = y1 - y0;
            }
        }
        if (!mDown) dragMode = 0;
    }

    // 素材のドロップ
    if (dragAssetKind >= 0) {
        if (!dragAssetMoved && (fabsf(mouse.x - dragAssetStart.x) > 5 || fabsf(mouse.y - dragAssetStart.y) > 5)) dragAssetMoved = true;
        if (mReleased) {
            bool overView = CheckCollisionPointRec(mouse, V);
            if (dragAssetKind == 0) {
                if (!dragAssetMoved) addObject(OT_IMAGE, viewCenterWorld(), dragAsset);
                else if (overView) addObject(OT_IMAGE, wm, dragAsset);
            } else if (dragAssetKind == 2) {
                if (!dragAssetMoved) openCode(dragAsset);
                else if (overView) {
                    int hitI = -1;
                    for (int i = objCount - 1; i >= 0; i--) if (CheckCollisionPointRec(wm, objRect(&objs[i]))) { hitI = i; break; }
                    if (hitI >= 0) {
                        checkpoint(); snprintf(objs[hitI].script, sizeof objs[hitI].script, "%s", dragAsset); sel = hitI;
                        char m[300]; snprintf(m, sizeof m, T("「%s」にスクリプトを付けました"), objs[hitI].name); setStatus(m);
                    } else setStatus(T("スクリプトはオブジェクトの上で離すと付けられます"));
                }
            }
            dragAssetKind = -1;
        }
    }

    // ---- 描画 ----
    ui_clip_begin((int)V.x, (int)V.y, (int)V.width, (int)V.height);
    {   // 画面の拡大率をカメラに入れて描く
        Camera2D dc = cam; dc.offset.x *= g_uiScale; dc.offset.y *= g_uiScale; dc.zoom *= g_uiScale;
        BeginMode2D(dc);
    }
    // マス目
    Vector2 tl = GetScreenToWorld2D((Vector2){ V.x, V.y }, cam), br = GetScreenToWorld2D((Vector2){ V.x + V.width, V.y + V.height }, cam);
    int step = GRID; while (step * cam.zoom < 12) step *= 2;
    for (float gx = floorf(tl.x / step) * step; gx <= br.x; gx += step)
        DrawLineEx((Vector2){ gx, tl.y }, (Vector2){ gx, br.y }, 1 / cam.zoom, ((int)gx % (step * 4) == 0) ? (Color){ 0xC9, 0xDD, 0xE3, 255 } : C_GRID);
    for (float gy = floorf(tl.y / step) * step; gy <= br.y; gy += step)
        DrawLineEx((Vector2){ tl.x, gy }, (Vector2){ br.x, gy }, 1 / cam.zoom, ((int)gy % (step * 4) == 0) ? (Color){ 0xC9, 0xDD, 0xE3, 255 } : C_GRID);
    // ゲーム画面
    Rectangle game = { 0, 0, (float)proj.width, (float)proj.height };
    DrawRectangleRec((Rectangle){ 4 / cam.zoom, 6 / cam.zoom, game.width, game.height }, (Color){ 0, 60, 80, 25 });
    DrawRectangleRec(game, proj.bg);
    for (int i = 0; i < objCount; i++) drawObjWorld(&objs[i], false);
    DrawRectangleLinesEx((Rectangle){ -2 / cam.zoom, -2 / cam.zoom, game.width + 4 / cam.zoom, game.height + 4 / cam.zoom }, 2 / cam.zoom, C_CYAN);
    // ホバー
    if (inView && dragMode == 0) {
        for (int i = objCount - 1; i >= 0; i--) if (CheckCollisionPointRec(wm, objRect(&objs[i]))) {
            if (i != sel) DrawRectangleLinesEx(objRect(&objs[i]), 1.5f / cam.zoom, C_CYAN_MID);
            hintText = T("クリックで選ぶ、ドラッグで動かす");
            break;
        }
    }
    // 選択枠
    if (sel >= 0 && sel < objCount) {
        Obj *o = &objs[sel];
        DrawRectangleLinesEx(objRect(o), 2 / cam.zoom, C_CYAN);
        if (o->type != OT_TEXT) for (int k = 0; k < 4; k++) {
            Rectangle hr = handleRect(o, k);
            DrawRectangleRec(hr, C_WHITE);
            DrawRectangleLinesEx(hr, 1.5f / cam.zoom, C_CYAN);
            if (inView && CheckCollisionPointRec(wm, hr)) { SetMouseCursor((k == 0 || k == 2) ? MOUSE_CURSOR_RESIZE_NWSE : MOUSE_CURSOR_RESIZE_NESW); hintText = T("ドラッグで大きさを変える (Shift で縦横比を保つ)"); }
        }
    }
    EndMode2D();
    ui_apply_scale();
    // 画面左上: ゲーム画面の大きさ
    Vector2 o0 = GetWorldToScreen2D((Vector2){ 0, 0 }, cam);
    char gs[64]; snprintf(gs, sizeof gs, T("ゲーム画面 %d×%d"), proj.width, proj.height);
    txt(gs, o0.x, o0.y - 22, 14, C_CYAN_DARK);
    ui_clip_end();

    // ズーム表示・吸着
    char zs[32]; snprintf(zs, sizeof zs, "%d%%", (int)roundf(cam.zoom * 100));
    Rectangle zb = { V.x + V.width - 70, V.y + 10, 60, 28 };
    if (button(ID(0), zb, zs, BS_NORMAL)) {
        // 全体が見えるように
        float z = fminf((V.width - 80) / proj.width, (V.height - 80) / proj.height);
        cam.zoom = z; cam.offset = (Vector2){ V.x + V.width / 2, V.y + V.height / 2 };
        cam.target = (Vector2){ proj.width / 2.0f, proj.height / 2.0f };
    }
    tip(zb, T("クリックでゲーム画面全体が見えるようにします"));
    float cbw = 28 + tw(T("マス目に吸着"), 16);
    float cx = zb.x - 18 - cbw;
    DrawRectangleRounded((Rectangle){ cx - 8, V.y + 10, cbw + 16, 28 }, 0.3f, 6, (Color){ 255, 255, 255, 220 });
    checkbox(ID(1), cx, V.y + 14, &snapOn, T("マス目に吸着"));

    // ドラッグ中の素材
    if (dragAssetKind >= 0 && dragAssetMoved) {
        if (dragAssetKind == 0) {
            Texture2D *t = getTex(dragAsset);
            if (t) {
                float w = t->width * cam.zoom, h = t->height * cam.zoom;
                DrawTexturePro(*t, (Rectangle){ 0, 0, (float)t->width, (float)t->height }, (Rectangle){ mouse.x - w / 2, mouse.y - h / 2, w, h }, (Vector2){ 0, 0 }, 0, (Color){ 255, 255, 255, 160 });
            }
        } else {
            DrawRectangleRounded((Rectangle){ mouse.x + 10, mouse.y + 6, 160, 28 }, 0.3f, 6, C_CYAN);
            txtFit(GetFileName(dragAsset), mouse.x + 18, mouse.y + 12, 14, C_WHITE, 146);
        }
    }
}

// ============================================================
// プロジェクト選択画面
// ============================================================
static char newProjName[128] = "";
static int newTarget = 0;   // 作るゲームの種類: 0 パソコン / 1 スマホ縦 / 2 スマホ横
static char pickErr[256] = "";
static char **projList = NULL; static int projCount = 0; static double projScanTime = -10;

// 一覧に出す情報 (画面の大きさと最後に触った時刻)
typedef struct { int w, h; long t; } ProjInfo;
static ProjInfo *projInfo = NULL;
static float projScroll = 0;

static long newestTime(const char *dir) {
    char p[2048]; snprintf(p, sizeof p, "%s/project.lua", dir);
    long t = GetFileModTime(p);
    const char *subs[] = { "scenes", "scripts" };
    for (int s = 0; s < 2; s++) {
        snprintf(p, sizeof p, "%s/%s", dir, subs[s]);
        if (!DirectoryExists(p)) continue;
        FilePathList fl = LoadDirectoryFiles(p);
        for (unsigned i = 0; i < fl.count; i++) { long m = GetFileModTime(fl.paths[i]); if (m > t) t = m; }
        UnloadDirectoryFiles(fl);
    }
    return t;
}

static int readIntField(const char *text, const char *key, int def) {
    const char *q = text;
    size_t kl = strlen(key);
    while ((q = strstr(q, key)) != NULL) {
        const char *r = q + kl;
        bool word = (q == text || !(isalnum((unsigned char)q[-1]) || q[-1] == '_'));
        while (*r == ' ' || *r == '\t') r++;
        if (word && *r == '=') return atoi(r + 1);
        q = r;
    }
    return def;
}

// 場所を比べる。/ と \ は同じ、Windows では大文字・小文字も同じに見る。n < 0 なら全部
static bool pathEq(const char *a, const char *b, int n) {
    for (int i = 0; n < 0 || i < n; i++) {
        int ca = (unsigned char)a[i], cb = (unsigned char)b[i];
        if (ca == '\\') ca = '/'; if (cb == '\\') cb = '/';
#ifdef _WIN32
        ca = tolower(ca); cb = tolower(cb);
#endif
        if (ca != cb) return false;
        if (!ca) return true;
    }
    return true;
}

// ドキュメント/Hopla の中のフォルダか
static bool insideRoot(const char *dir) {
    const char *root = projectsRoot(); size_t rl = strlen(root);
    return strlen(dir) > rl && pathEq(dir, root, (int)rl) && (dir[rl] == '/' || dir[rl] == '\\');
}

static void scanProjects(void) {
    freeList(&projList, &projCount);
    MakeDirectory(projectsRoot());
    FilePathList fl = LoadDirectoryFiles(projectsRoot());
    projList = calloc(fl.count + 1, sizeof(char *));
    free(projInfo); projInfo = calloc(fl.count + 1, sizeof(ProjInfo));
    for (unsigned i = 0; i < fl.count; i++) {
        if (IsPathFile(fl.paths[i])) continue;
        char p[2048]; snprintf(p, sizeof p, "%s/project.lua", fl.paths[i]);
        if (!FileExists(p)) continue;
        ProjInfo in = { 800, 600, newestTime(fl.paths[i]) };
        char *txtp = hopla_load_text(p);
        if (txtp) { in.w = readIntField(txtp, "width", 800); in.h = readIntField(txtp, "height", 600); UnloadFileText(txtp); }
        projInfo[projCount] = in;
        projList[projCount++] = strdup(fl.paths[i]);
    }
    UnloadDirectoryFiles(fl);
    // ドキュメント/Hopla の外で開いたプロジェクトも並べる (まだあって、一覧に無いものだけ)
    projList = realloc(projList, sizeof(char *) * (projCount + 9));
    projInfo = realloc(projInfo, sizeof(ProjInfo) * (projCount + 9));
    for (int r = 0; r < g_set.recentN; r++) {
        char p[2048]; snprintf(p, sizeof p, "%s/project.lua", g_set.recent[r]);
        if (!FileExists(p)) continue;
        bool dup = false;
        for (int i = 0; i < projCount; i++) if (pathEq(projList[i], g_set.recent[r], -1)) dup = true;
        if (dup) continue;
        ProjInfo in = { 800, 600, newestTime(g_set.recent[r]) };
        char *txtp = hopla_load_text(p);
        if (txtp) { in.w = readIntField(txtp, "width", 800); in.h = readIntField(txtp, "height", 600); UnloadFileText(txtp); }
        projInfo[projCount] = in;
        projList[projCount++] = strdup(g_set.recent[r]);
    }
    // 最近さわった順 (同じなら名前順)
    for (int i = 1; i < projCount; i++)
        for (int j = i; j > 0; j--) {
            bool sw = projInfo[j].t > projInfo[j - 1].t || (projInfo[j].t == projInfo[j - 1].t && strcmp(projList[j], projList[j - 1]) < 0);
            if (!sw) break;
            ProjInfo ti = projInfo[j]; projInfo[j] = projInfo[j - 1]; projInfo[j - 1] = ti;
            char *tp = projList[j]; projList[j] = projList[j - 1]; projList[j - 1] = tp;
        }
}

// ---- 見本ゲーム (hopla.exe の横の games フォルダ) ----
// 開く時は「ドキュメント/Hopla」にコピーしてから開く (元は書きかえない)
typedef struct { char dir[1024]; char name[128]; char title[128]; int w, h; } SampleGame;
static SampleGame *games = NULL; static int gameCount = 0; static bool pickGames = false;
static void readStrField(const char *text, const char *key, char *out, size_t cap) {
    const char *q = strstr(text, key);
    if (!q) return;
    q = strchr(q + strlen(key), '"');
    if (!q) return;
    q++;
    size_t n = 0;
    while (*q && *q != '"' && n + 1 < cap) out[n++] = *q++;
    out[n] = 0;
}
static const char *gamesRoot(void) {
    static char buf[2048];
    snprintf(buf, sizeof buf, "%sgames", GetApplicationDirectory());
    return buf;
}
static void scanGames(void) {
    free(games); games = NULL; gameCount = 0;
    if (IS_IOS || !DirectoryExists(gamesRoot())) return;
    FilePathList fl = LoadDirectoryFiles(gamesRoot());
    games = calloc(fl.count + 1, sizeof(SampleGame));
    for (unsigned i = 0; i < fl.count; i++) {
        char p[2048]; snprintf(p, sizeof p, "%s/project.lua", fl.paths[i]);
        if (IsPathFile(fl.paths[i]) || !FileExists(p)) continue;
        SampleGame *g = &games[gameCount++];
        snprintf(g->dir, sizeof g->dir, "%s", fl.paths[i]);
        snprintf(g->name, sizeof g->name, "%s", GetFileName(fl.paths[i]));
        snprintf(g->title, sizeof g->title, "%s", g->name);
        g->w = 800; g->h = 600;
        char *t = hopla_load_text(p);
        if (t) { readStrField(t, "title", g->title, sizeof g->title); g->w = readIntField(t, "width", 800); g->h = readIntField(t, "height", 600); UnloadFileText(t); }
    }
    UnloadDirectoryFiles(fl);
    for (int i = 1; i < gameCount; i++)   // 名前順
        for (int j = i; j > 0 && strcmp(games[j].name, games[j - 1].name) < 0; j--) { SampleGame tg = games[j]; games[j] = games[j - 1]; games[j - 1] = tg; }
}
// 見本ゲームを「ドキュメント/Hopla/<名前>」にコピーする (もうあればそのまま)。できたら true
static bool copySampleGame(const SampleGame *g, char *out, size_t cap) {
    snprintf(out, cap, "%s/%s", projectsRoot(), g->name);
    char chk[2100]; snprintf(chk, sizeof chk, "%s/project.lua", out);
    if (FileExists(chk)) return true;
    FilePathList fl = LoadDirectoryFilesEx(g->dir, NULL, true);
    size_t pl = strlen(g->dir);
    for (unsigned i = 0; i < fl.count; i++) {
        const char *rel = fl.paths[i] + pl;
        while (*rel == '/' || *rel == '\\') rel++;
        if (!rel[0] || rel[0] == '.' || strstr(rel, "/.") || strstr(rel, "\\.")) continue;
        char d[3200]; snprintf(d, sizeof d, "%s/%s", out, rel);
        MakeDirectory(GetDirectoryPath(d));
        copyFile(fl.paths[i], d);
    }
    UnloadDirectoryFiles(fl);
    return FileExists(chk);
}

static void openProject(const char *dir) {
    code_close_anyway();
    snprintf(projDir, sizeof projDir, "%s", dir);
    size_t l = strlen(projDir);
    while (l > 1 && (projDir[l - 1] == '/' || projDir[l - 1] == '\\')) projDir[--l] = 0;
    {   // ドキュメント/Hopla の外のプロジェクトは、次に起動した時も一覧から開けるように覚える
        if (!insideRoot(projDir) && FileExists(pj("project.lua"))) settings_add_recent(projDir);
    }
    unloadTexCache();
    projFpx.def = projFpx.count = 0; projFbase.def = projFbase.count = 0;
    font_free_files();   // 前のプロジェクトの font = "..." のフォント
    loadProjectFile();
    font_game_init(projDir, i18n_current(), projGameFont(&projFpx), projGameFont(&projFbase));   // シーンの文字はゲームと同じ font.ttf で描いて測る (font_pixel を読んでから)
    scanAssets();
    char st[128]; snprintf(st, sizeof st, "%s", proj.start);
    char rel[256]; snprintf(rel, sizeof rel, "scenes/%s.lua", st);
    if (!FileExists(pj(rel)) && sceneCount > 0) snprintf(st, sizeof st, "%s", sceneList[0]);
    loadScene(st);
    if (sceneCount == 0) { saveScene(); scanAssets(); }
    cam.zoom = 0; // 次のフレームで全体表示にする
    char t[300]; snprintf(t, sizeof t, "Hopla - %s", proj.title); SetWindowTitle(t);
    if (!projBroken && !sceneBroken) setStatus(T("プロジェクトを開きました。困ったら右上の「ヘルプ」を見てください"));
}

static void drawPickerBody(float W, float H) {
    ID_BASE;
    ClearBackground(C_PANEL);
    if (GetTime() - projScanTime > 2) { scanProjects(); projScanTime = GetTime(); }
    const float k = uiMul;
    const Color SUB = { 0x45, 0x58, 0x60, 255 };   // 起動画面の説明文 (読みやすいよう少し濃く)
    float cw = 640 * k, ch = 640 * k;
    Rectangle card = { floorf((W - cw) / 2), floorf((H - ch) / 2), cw, ch };
    DrawRectangleRounded((Rectangle){ card.x + 3, card.y + 5, card.width, card.height }, 0.04f, 8, (Color){ 0, 60, 80, 20 });
    DrawRectangleRounded(card, 0.04f, 8, C_WHITE);
    float x = card.x + 40 * k, y = card.y + 36 * k;
    drawLogo(x - 4 * k, y, 48 * k);
    txt("Hopla", x + 52 * k, y, 40, C_CYAN_DARK);
    {
        const char *sub = TextFormat("%s  v%s", T("かんたん・かるい 2D ゲームエンジン"), update_pretty(HOPLA_VERSION));
        txt(sub, x + 54 * k, y + 48 * k, 16, SUB);
        const char *nv = update_new_version();
        if (nv) {   // 新しい版が出ている: 押すとダウンロードのページを開く
            char lb[160]; snprintf(lb, sizeof lb, T("新しい版 v%s"), update_pretty(nv));
            // 「Hopla」の右、オプションのボタンの左に出す。入らない時は版の番号だけ
            float px = x + 52 * k + tw("Hopla", 40) + 16 * k;
            float right = card.x + cw - 24 * k - bw(T("ヘルプ"), 70) - 6 * k - bw(T("オプション"), 70) - 10 * k;
            if (px + tw(lb, 14) + 22 * k > right) snprintf(lb, sizeof lb, "v%s", update_pretty(nv));
            Rectangle pr = { px, y + 10 * k, fminf(tw(lb, 14) + 22 * k, fmaxf(0, right - px)), 26 * k };
            bool h = hover(pr);
            DrawRectangleRounded(pr, 0.5f, 8, h ? C_CYAN_DARK : C_CYAN);
            ui_clip_begin(pr.x, pr.y, pr.width, pr.height);
            txt(lb, pr.x + 11 * k, pr.y + (pr.height - 14 * k) / 2 - 1, 14, C_WHITE);
            ui_clip_end();
            if (h) { hintText = T("押すとダウンロードのページを開きます"); }
            if (h && mPressed) { mouseUsed = true; OpenURL(update_page_url()); }
        }
    }
    {   // 右上: ヘルプ・オプション
        float rx = card.x + cw - 24 * k;
        const char *lh = T("ヘルプ"), *lo = T("オプション");
        Rectangle b1 = { rx - bw(lh, 70), card.y + 20 * k, bw(lh, 70), 34 * k }; rx -= b1.width + 6 * k;
        Rectangle b2 = { rx - bw(lo, 70), card.y + 20 * k, bw(lo, 70), 34 * k };
        if (button(ID(10), b1, lh, BS_GHOST)) help_open(NULL, NULL);
        if (button(ID(11), b2, lo, BS_GHOST)) openModal(MD_OPTIONS, NULL);
    }
    y += 100 * k;

    sectionTitle(T("新しいプロジェクトを作る"), x, y); y += 36 * k;
    Rectangle f = { x, y, cw - 80 * k - 130 * k, 46 * k };
    const int FID = 900002;
    bool enter = focusId == FID && (IsKeyPressed(KEY_ENTER) || IsKeyPressed(KEY_KP_ENTER));
    textField(FID, f, newProjName, sizeof newProjName);
    if (!newProjName[0] && focusId != FID) txt(T("プロジェクトの名前 (例: はじめてのゲーム)"), f.x + 10 * k, f.y + (f.height - 16 * k) / 2 - 1, 16, (Color){ 0x6F, 0xB4, 0xC8, 255 });
    Rectangle mk = { f.x + f.width + 10 * k, y, 120 * k, f.height };
    if (button(ID(1), mk, T("作る"), BS_PRIMARY) || enter) {
        if (focusId == FID) commitFocus();
        char dir[2048]; int made = 0;
        if (winReserved(newProjName)) snprintf(pickErr, sizeof pickErr, "%s", T("この名前は Windows で使えません (con・prn・aux・nul・com1〜9・lpt1〜9)。別の名前にしてください"));
        else if (!validName(newProjName)) snprintf(pickErr, sizeof pickErr, "%s", T("名前を入れてください (\\ / : * ? \" < > | . は使えません)"));
        else if ((made = createProject(newProjName, newTarget, dir, sizeof dir)) == 0) snprintf(pickErr, sizeof pickErr, "%s", T("同じ名前のプロジェクトがもうあります"));
        else if (made < 0) snprintf(pickErr, sizeof pickErr, "%s", T("プロジェクトを作れませんでした (ドキュメント フォルダに書きこめるか確かめてください)"));
        else { pickErr[0] = 0; newProjName[0] = 0; openProject(dir); return; }
    }
    y += f.height + 10 * k;
    {   // 作るゲームの種類 (画面の大きさ・向き・画面ボタンが決まる)
        const char *labels[3] = { T("パソコン"), T("スマホ 縦向き"), T("スマホ 横向き") };
        const char *tips[3] = { T("1280×720 の横長の画面。キーボードとマウスで遊ぶゲーム"),
                                T("720×1280 の縦長の画面。画面に矢印ボタンが出ます"),
                                T("1280×720 の横長の画面。画面に矢印ボタンが出ます") };
        float gap = 10 * k, chipW = (cw - 80 * k - gap * 2) / 3, chipH = 42 * k;
        for (int i = 0; i < 3; i++) {
            Rectangle r = { x + i * (chipW + gap), y, chipW, chipH };
            bool h = hover(r), on = newTarget == i;
            if (h && mPressed) { newTarget = i; mouseUsed = true; }
            if (h) hintText = tips[i];
            DrawRectangleRounded(r, 0.25f, 6, on ? C_CYAN_LIGHT : (h ? (Color){ 0xF2, 0xFA, 0xFC, 255 } : C_WHITE));
            DrawRectangleRoundedLinesEx(r, 0.25f, 6, on ? 2.5f : 1, on ? C_CYAN : (h ? C_CYAN_MID : C_BORDER));
            // 機械の絵
            float ix = r.x + 14 * k, cy = r.y + chipH / 2;
            Color ic = on ? C_CYAN : C_SUB;
            float iw, ih;
            if (i == 0) { iw = 26 * k; ih = 17 * k; }
            else if (i == 1) { iw = 13 * k; ih = 22 * k; }
            else { iw = 22 * k; ih = 13 * k; }
            float iy = cy - ih / 2 - (i == 0 ? 3 * k : 0);
            float bx = ix + (26 * k - iw) / 2;
            DrawRectangleRoundedLinesEx((Rectangle){ bx, iy, iw, ih }, 0.25f, 4, 2 * k, ic);
            if (i == 0) DrawRectangle((int)(ix + 9 * k), (int)(iy + ih + 2 * k), (int)(8 * k), (int)(3 * k), ic);
            float tx = ix + 34 * k;
            // 翻訳で長い時は「…」で切らずに文字を少し小さくする
            float avail = r.x + r.width - tx - 8 * k, fs = 17, lw = tw(labels[i], fs);
            if (lw > avail) fs = fmaxf(11, fs * avail / lw);
            txtFit(labels[i], tx, cy - fs * k / 2 - 1, fs, on ? C_CYAN_DARK : C_TEXT, avail);
        }
        y += chipH + 6 * k;
        txtFit(T("画面の大きさと向きが決まります (あとからインスペクターで変えられます)"), x, y, 14, SUB, cw - 80 * k);
        y += 22 * k;
    }
    if (pickErr[0]) txtFit(pickErr, x, y, 15, C_DANGER, cw - 80 * k);
    y += 24 * k;

    { static double gScan = -10; if (GetTime() - gScan > 5) { scanGames(); gScan = GetTime(); } }   // 見本ゲームの一覧
    if (gameCount == 0) pickGames = false;
    sectionTitle(pickGames ? T("見本ゲーム") : T("プロジェクトを開く"), x, y);
    {
        const char *lb = T("保存場所を開く");
        Rectangle of = { card.x + cw - 40 * k - bw(lb, 150), y - 5 * k, bw(lb, 150), 32 * k };
        if (!IS_IOS && !pickGames && button(ID(2), of, lb, BS_GHOST)) plat_open_path(projectsRoot());
        if (gameCount > 0) {   // 見本ゲームの一覧と切りかえる
            const char *lg = pickGames ? T("自分のプロジェクトに戻る") : T("見本ゲームを遊ぶ");
            Rectangle gb = { pickGames ? of.x + of.width - bw(lg, 120) : of.x - 6 * k - bw(lg, 120), y - 5 * k, bw(lg, 120), 32 * k };
            if (button(ID(3), gb, lg, pickGames ? BS_GHOST : BS_PRIMARY)) { pickGames = !pickGames; projScroll = 0; }
            if (hover(gb) && !pickGames) hintText = T("Hopla で作ったゲームを遊んだり、中のスクリプトを読んだりできます");
        }
    }
    y += 36 * k;
    Rectangle list = { x, y, cw - 80 * k, card.y + ch - 74 * k - y };
    DrawRectangleRounded(list, 0.03f, 6, C_PANEL);
    ui_clip_begin((int)list.x, (int)list.y, (int)list.width, (int)list.height);
    float rowH = 44 * k;
    if (pickGames) {   // 見本ゲーム: 押すとコピーして開く
        float maxScroll = fmaxf(0, gameCount * rowH + 12 * k - list.height);
        if (hover(list)) projScroll -= GetMouseWheelMove() * rowH;
        projScroll = fminf(fmaxf(projScroll, 0), maxScroll);
        for (int i = 0; i < gameCount; i++) {
            Rectangle it = { list.x + 6 * k, list.y + 6 * k + i * rowH - projScroll, list.width - 18 * k, rowH - 4 * k };
            if (it.y + it.height < list.y || it.y > list.y + list.height) continue;
            bool h = hover(it) && CheckCollisionPointRec(mouse, list);
            if (h) { DrawRectangleRounded(it, 0.2f, 6, C_CYAN_LIGHT); hintText = T("押すと「ドキュメント」の Hopla フォルダにコピーして開きます (元のゲームはそのまま残ります)"); }
            DrawRectangleRounded((Rectangle){ it.x + 10 * k, it.y + (it.height - 22 * k) / 2, 22 * k, 22 * k }, 0.3f, 6, C_CYAN);
            txt(">", it.x + 17 * k, it.y + (it.height - 15 * k) / 2 - 1, 15, C_WHITE);
            float nw = tw(games[i].name, 14);
            txt(games[i].name, it.x + it.width - nw - 10 * k, it.y + (it.height - 14 * k) / 2 - 1, 14, SUB);
            txtFit(games[i].title, it.x + 42 * k, it.y + (it.height - 17 * k) / 2 - 1, 17, h ? C_CYAN_DARK : C_TEXT, it.width - 64 * k - nw);
            if (h && mPressed) {
                mouseUsed = true;
                char d[2048];
                if (copySampleGame(&games[i], d, sizeof d)) { pickGames = false; openProject(d); setStatus(T("見本ゲームを開きました。「▶ ゲームを実行」で遊べます")); ui_clip_end(); return; }
                snprintf(pickErr, sizeof pickErr, "%s", T("見本ゲームをコピーできませんでした"));
            }
        }
        ui_clip_end();
        goto pickerFooter;
    }
    if (projCount == 0) txtFit(T("まだプロジェクトがありません。上で名前を入れて「作る」を押してください"), list.x + 14 * k, list.y + 14 * k, 15, SUB, list.width - 28 * k);
    {   // たくさんある時はホイールで送る
        float maxScroll = fmaxf(0, projCount * rowH + 12 * k - list.height);
        if (hover(list)) projScroll -= GetMouseWheelMove() * rowH;
        projScroll = fminf(fmaxf(projScroll, 0), maxScroll);
        if (maxScroll > 0) {   // スクロールバー
            float bh = fmaxf(30 * k, list.height * list.height / (list.height + maxScroll));
            float by = list.y + (list.height - bh) * projScroll / maxScroll;
            DrawRectangleRounded((Rectangle){ list.x + list.width - 8 * k, by + 2, 5 * k, bh - 4 }, 1, 6, C_CYAN_MID);
        }
    }
    for (int i = 0; i < projCount; i++) {
        Rectangle it = { list.x + 6 * k, list.y + 6 * k + i * rowH - projScroll, list.width - 18 * k, rowH - 4 * k };
        if (it.y + it.height < list.y || it.y > list.y + list.height) continue;
        bool h = hover(it) && CheckCollisionPointRec(mouse, list);
        if (h) DrawRectangleRounded(it, 0.2f, 6, C_CYAN_LIGHT);
        // 画面の形の絵 (縦長ならスマホ、横長なら画面)
        int pw = projInfo[i].w, ph = projInfo[i].h;
        float box = 22 * k, iw, ih;
        if (ph > pw) { ih = box; iw = fmaxf(8 * k, box * pw / ph); } else { iw = box; ih = fmaxf(8 * k, box * ph / pw); }
        float icx = it.x + 10 * k + (box - iw) / 2, icy = it.y + (it.height - ih) / 2;
        DrawRectangleRounded((Rectangle){ icx, icy, iw, ih }, 0.25f, 4, C_CYAN);
        DrawRectangleRounded((Rectangle){ icx + 2 * k, icy + 2 * k, iw - 4 * k, ih - 4 * k }, 0.25f, 4, h ? C_CYAN_LIGHT : C_PANEL);
        const char *sz = TextFormat("%d×%d", pw, ph);
        float szw = tw(sz, 14);
        txt(sz, it.x + it.width - szw - 10 * k, it.y + (it.height - 14 * k) / 2 - 1, 14, SUB);
        float nameW = it.width - 64 * k - szw;
        if (!insideRoot(projList[i])) {   // ドキュメント/Hopla の外: 入っているフォルダの名前を薄く添えて、場所をヒントに出す
            static char hb[1400];
            const char *par = GetFileName(GetPrevDirectoryPath(projList[i]));
            const char *nm = GetFileName(projList[i]);
            float used = fminf(tw(nm, 17), nameW * 0.6f) + 12 * k;
            if (par[0] && nameW - used > 40 * k) { txtFit(TextFormat("(%s)", par), it.x + 42 * k + used, it.y + (it.height - 14 * k) / 2 - 1, 14, SUB, nameW - used); nameW = used - 6 * k; }
            if (h) {   // 長い場所は、大事な終わりの方 (プロジェクトの名前) が見えるように先頭を「…」で縮める
                const char *pp = projList[i]; float avail = cw - 80 * k;
                snprintf(hb, sizeof hb, T("ドキュメント/Hopla の外にあるプロジェクト: %s"), pp);
                while (tw(hb, 15) > avail && strlen(pp) > 8) {
                    do pp++; while ((*pp & 0xC0) == 0x80);
                    char tail[1100]; snprintf(tail, sizeof tail, "…%s", pp);
                    snprintf(hb, sizeof hb, T("ドキュメント/Hopla の外にあるプロジェクト: %s"), tail);
                }
                hintText = hb;
            }
        }
        txtFit(GetFileName(projList[i]), it.x + 42 * k, it.y + (it.height - 17 * k) / 2 - 1, 17, h ? C_CYAN_DARK : C_TEXT, nameW);
        if (h && mPressed) { mouseUsed = true; char d[2048]; snprintf(d, sizeof d, "%s", projList[i]); openProject(d); ui_clip_end(); return; }
    }
    ui_clip_end();
pickerFooter:
    // 一覧の上にマウスがある時は、その説明 (外のプロジェクトの場所など) をここに出す
    if (hintText[0]) txtFit(hintText, x, card.y + ch - 56 * k, 15, C_CYAN_DARK, cw - 80 * k);
    else txtFit(IS_IOS ? T("画像や音は「ファイル」アプリから各プロジェクトのフォルダに入れられます") : T("プロジェクトのフォルダをこの画面にドラッグしても開けます"), x, card.y + ch - 56 * k, 15, SUB, cw - 80 * k);
    char loc[1300];
    if (IS_IOS) snprintf(loc, sizeof loc, "%s", T("保存場所: 「ファイル」アプリ › このiPad内 › Hopla"));
    else snprintf(loc, sizeof loc, T("保存場所: %s"), projectsRoot());
    txtFit(loc, x, card.y + ch - 30 * k, 14, SUB, cw - 80 * k);
}

// 起動画面: 文字とボタンを大きく・太くして見やすくする (ウィンドウに収まる範囲で最大 1.3 倍)
static void drawPicker(float W, float H) {
    float k = fminf((W - 40) / 640, (H - 30) / 640);
    uiMul = fmaxf(0.85f, fminf(1.3f, k));
    font_set_bold(1);
    drawPickerBody(W, H);
    font_set_bold(0);
    uiMul = 1;
}

// ============================================================
// ファイルのドロップ
// ============================================================
// 同じ名前のファイルを入れかえる前に、前の中身を ドキュメント/Hopla/rescue に残す。
// 戻り値: 0 そのまま書いてよい (無い・同じ中身) / 1 予備を残した / -1 予備を残せなかった (書かない)
static int keepBeforeDrop(const char *src, const char *dst, char *kept, size_t kn) {
    kept[0] = 0;
    if (!FileExists(dst)) return 0;
    int an = 0, bn = 0;
    unsigned char *a = LoadFileData(src, &an), *b = LoadFileData(dst, &bn);
    int same = a && b && an == bn && memcmp(a, b, (size_t)an) == 0;
    if (a) UnloadFileData(a);
    if (same) { if (b) UnloadFileData(b); return 0; }
    char dir[1400]; snprintf(dir, sizeof dir, "%s/rescue", settings_dir());
    MakeDirectory(settings_dir()); MakeDirectory(dir);
    time_t now = time(NULL); struct tm *tm = localtime(&now);
    char stamp[32]; strftime(stamp, sizeof stamp, "%Y%m%d-%H%M%S", tm);
    snprintf(kept, kn, "%s/%s_%s_before_drop_%s%s", dir, GetFileName(projDir), GetFileNameWithoutExt(dst), stamp, GetFileExtension(dst));
    bool ok = plat_write_file(kept, b ? b : (unsigned char *)"", (size_t)(b ? bn : 0));
    if (b) UnloadFileData(b);
    if (!ok) { kept[0] = 0; return -1; }
    return 1;
}

static void handleDropList(FilePathList fl);
static void handleDrops(void) {
    // 試験用: 環境変数 HOPLA_TEST_DROP にファイルの場所を入れて F9 を押すと、そのファイルをマウスの場所にドロップしたことにする
    // (Xvfb+xdotool ではファイルのドラッグができないため)
    const char *td = getenv("HOPLA_TEST_DROP");
    if (td && td[0] && IsKeyPressed(KEY_F9)) {
        char one[2048]; snprintf(one, sizeof one, "%s", td);
        char *paths[1] = { one };
        FilePathList tl = { .capacity = 1, .count = 1, .paths = paths };
        handleDropList(tl);
        return;
    }
    if (!IsFileDropped()) return;
    FilePathList fl = LoadDroppedFiles();
    handleDropList(fl);
    UnloadDroppedFiles(fl);
}
static void handleDropList(FilePathList fl) {
    int added = 0, replaced = 0, failed = 0; char lastKept[1600] = ""; bool iconSet = false;
    for (unsigned i = 0; i < fl.count; i++) {
        const char *p = fl.paths[i];
        if (!IsPathFile(p)) {
            char pl[2048]; snprintf(pl, sizeof pl, "%s/project.lua", p);
            if (FileExists(pl)) { if (projDir[0]) saveScene(); char d[2048]; snprintf(d, sizeof d, "%s", p); openProject(d); break; }
            continue;
        }
        if (!projDir[0]) {
            if (strcmp(GetFileName(p), "project.lua") == 0) { char d[2048]; snprintf(d, sizeof d, "%s", GetDirectoryPath(p)); openProject(d); break; }
            continue;
        }
        const char *sub = NULL;
        if (IsFileExtension(p, ".png;.jpg;.jpeg;.bmp")) sub = "images";
        else if (IsFileExtension(p, ".wav;.ogg;.mp3")) sub = "sounds";
        else if (IsFileExtension(p, ".lua")) sub = "scripts";
        else if (IsFileExtension(p, ".ttf;.otf")) {
            char fdst[2048]; snprintf(fdst, sizeof fdst, "%s", pj("font.ttf"));
            char kept[1600]; int k = keepBeforeDrop(p, fdst, kept, sizeof kept);
            if (k < 0 || !copyFile(p, fdst)) { failed++; continue; }
            if (k > 0) { replaced++; snprintf(lastKept, sizeof lastKept, "%s", kept); }
            refontProject();
            setStatus(T("フォントを font.ttf として取り込みました (ゲームの文字に使われます)"));
            continue;
        }
        if (!sub) continue;
        MakeDirectory(pj(sub));
        char dst[2048]; snprintf(dst, sizeof dst, "%s/%s/%s", projDir, sub, GetFileName(p));
        // 同じ名前があれば入れかえる (絵を描き直した時など)。ただし前の中身は予備に残す
        char kept[1600]; int k = keepBeforeDrop(p, dst, kept, sizeof kept);
        if (k < 0 || !copyFile(p, dst)) { failed++; continue; }
        if (k > 0) { replaced++; snprintf(lastKept, sizeof lastKept, "%s", kept); }
        added++;
        // アイコンの欄 (書き出しの画面・プロジェクト設定) に落とした画像は、そのままアイコンにする
        if (strcmp(sub, "images") == 0 && !iconSet && (modal == MD_EXPORT || overIconDrop())) {
            snprintf(proj.icon, sizeof proj.icon, "images/%s", GetFileName(p));
            iconSet = true;
        }
        if (strcmp(sub, "images") == 0) assetTab = 0; else if (strcmp(sub, "sounds") == 0) assetTab = 1; else assetTab = 2;
    }
    if (added) scanAssets();
    if (iconSet) {
        projectEdited();   // 元に戻すで前のアイコンに戻せる
        if (!failed && !replaced) { char m[600]; snprintf(m, sizeof m, T("アイコンを %s にしました (元に戻すで戻せます)"), proj.icon); setStatus(m); return; }
    }
    if (failed) { char m[300]; snprintf(m, sizeof m, T("%d 個のファイルを取り込めませんでした。プロジェクトのフォルダに書きこめるか確かめてください"), failed); setStatus(m); }
    else if (replaced) { char m[2000]; snprintf(m, sizeof m, T("同じ名前の %d 個を入れかえました。前の中身は %s に残してあります"), replaced, lastKept); setStatus(m); }
    else if (added) { char m[128]; snprintf(m, sizeof m, T("%d 個のファイルを取り込みました"), added); setStatus(m); }
}

// ============================================================
// メインループ
// ============================================================
static void shortcuts(void) {
    if (focusId || modal != MD_NONE || code_is_open()) return;
    bool ctrl = IsKeyDown(KEY_LEFT_CONTROL) || IsKeyDown(KEY_RIGHT_CONTROL);
    if (ctrl && IsKeyPressed(KEY_Z)) { if (IsKeyDown(KEY_LEFT_SHIFT)) doRedo(); else doUndo(); }
    if (ctrl && IsKeyPressed(KEY_Y)) doRedo();
    if (ctrl && IsKeyPressed(KEY_S)) { if (saveScene() && GetTime() - otherAppMsgT > 8) setStatus(T("保存しました")); }
    if (ctrl && IsKeyPressed(KEY_D)) duplicateSelected();
    if (ctrl && IsKeyPressed(KEY_C)) copySelected(false);
    if (ctrl && IsKeyPressed(KEY_X)) copySelected(true);
    if (ctrl && IsKeyPressed(KEY_V)) pasteClip();
    if (IsKeyPressed(KEY_F5)) runGame();
    if (IsKeyPressed(KEY_DELETE) || (IsKeyPressed(KEY_BACKSPACE) && sel >= 0)) deleteSelected();
    if (IsKeyPressed(KEY_ESCAPE)) sel = -1;
    if (sel >= 0 && !ctrl) {
        float st = IsKeyDown(KEY_LEFT_SHIFT) ? 1 : (float)GRID;
        int dx = 0, dy = 0;
        if (IsKeyPressed(KEY_LEFT) || IsKeyPressedRepeat(KEY_LEFT)) dx = -1;
        if (IsKeyPressed(KEY_RIGHT) || IsKeyPressedRepeat(KEY_RIGHT)) dx = 1;
        if (IsKeyPressed(KEY_UP) || IsKeyPressedRepeat(KEY_UP)) dy = -1;
        if (IsKeyPressed(KEY_DOWN) || IsKeyPressedRepeat(KEY_DOWN)) dy = 1;
        if (dx || dy) { checkpoint(); objs[sel].x += dx * st; objs[sel].y += dy * st; }
    }
}

// 画面の拡大率を決める (小さい画面で配置が崩れないように上限をかける)
static void updateScale(void) {
    float s = settings_ui_scale();
    float maxS = fminf(GetScreenWidth() / 960.0f, GetScreenHeight() / 600.0f);
    if (s > maxS) s = maxS;
    if (s < 0.5f) s = 0.5f;
    g_uiScale = s;
}

// 画面を出さずに apk を書き出す: hopla --export-apk <プロジェクトのフォルダ>
int editor_export_apk(const char *dir) {
    cliMode = true;
    snprintf(projDir, sizeof projDir, "%s", dir);
    size_t l = strlen(projDir);
    while (l > 1 && (projDir[l - 1] == '/' || projDir[l - 1] == '\\')) projDir[--l] = 0;
    loadProjectFile();
    exportAndroid();
    if (!exportOk) fprintf(stderr, "%s\n", statusMsg);
    return exportOk ? 0 : 1;
}

int run_editor(const char *projectDir) {
    SetTraceLogLevel(LOG_WARNING);
    settings_load();
    i18n_init(g_set.lang);
    if (g_set.checkUpdate) {   // 新しい版が出ていないか (1 日 1 回、裏で調べる)
        long long before = g_set.updateChecked;
        update_check_start(&g_set.updateChecked);
        if (g_set.updateChecked != before) settings_save();
    }
#if defined(HOPLA_IOS)
    SetConfigFlags(FLAG_WINDOW_RESIZABLE | FLAG_VSYNC_HINT | FLAG_MSAA_4X_HINT);
    InitWindow(0, 0, "Hopla");      // iPad は画面いっぱい
#else
    if (!hopla_init_window(1280, 780, "Hopla", FLAG_WINDOW_RESIZABLE | FLAG_VSYNC_HINT | FLAG_MSAA_4X_HINT, 0)) return 1;
#endif
    plat_after_init();
    logoInit();
    {   // 画面の表示倍率に合わせて窓の大きさを決める。小さい画面なら最大化
        float s = settings_ui_scale();
        int m = GetCurrentMonitor(), mw = GetMonitorWidth(m), mh = GetMonitorHeight(m);
        SetWindowMinSize((int)(960 * fminf(s, 1.0f)), (int)(600 * fminf(s, 1.0f)));
        if (mw > 0 && mh > 0) {
            int ww = (int)(1280 * s), wh = (int)(780 * s);
            if (mw < ww + 80 || mh < wh + 100) MaximizeWindow();
            else { SetWindowSize(ww, wh); SetWindowPosition((mw - ww) / 2, (mh - wh) / 2); }
        }
    }
    SetExitKey(KEY_NULL);
    InitAudioDevice();
    SetTargetFPS(60);
    font_init(NULL, 48, i18n_current());
    cam.zoom = 1;
    if (!g_set.welcomeDone) modal = MD_WELCOME;

    if (projectDir) openProject(projectDir);
    double lastAssetScan = 0;

    double lastInput = 0; int curFps = 60;
    while (!WindowShouldClose()) {
        if (!playing) {   // しばらく何も触っていない時と、ほかの窓を使っている時は 描く回数を減らしてパソコンを軽くする
            bool input = IsFileDropped() || GetMouseWheelMove() != 0 || GetMouseDelta().x != 0 || GetMouseDelta().y != 0;
            for (int b = 0; b < 3 && !input; b++) if (IsMouseButtonDown(b)) input = true;
            for (int k = 32; k < 349 && !input; k++) if (IsKeyDown(k)) input = true;
            if (input) lastInput = GetTime();
            // 触ってから 3 秒で 30 回、10 秒で 10 回。ほかの窓を使っている時 (F5 のゲームを遊んでいる時も) は 10 回
            double idle = GetTime() - lastInput;
            int want = !IsWindowFocused() ? 10 : (idle > 10 ? 10 : idle > 3 ? 30 : 60);
            if (want != curFps) { SetTargetFPS(want); curFps = want; }
        }
        if (playing) {
            plat_text_input(0);
            if (!game_frame()) { game_end(); playing = false; swallowMouse = true; SetTargetFPS(60); curFps = 60; lastInput = GetTime(); scanAssets(); setStatus(T("ゲームを止めました")); }
            continue;
        }
        updateScale();
        float W = GetScreenWidth() / g_uiScale, H = GetScreenHeight() / g_uiScale;
        scrW = W; scrH = H;
        mouse = GetMousePosition();
        mouse.x /= g_uiScale; mouse.y /= g_uiScale;
        mPressed = IsMouseButtonPressed(MOUSE_BUTTON_LEFT);
        mDown = IsMouseButtonDown(MOUSE_BUTTON_LEFT);
        mReleased = IsMouseButtonReleased(MOUSE_BUTTON_LEFT);
        if (swallowMouse) { if (!mDown) swallowMouse = false; mPressed = mDown = mReleased = false; }
        mouseUsed = false;
        hintText = "";
        SetMouseCursor(MOUSE_CURSOR_DEFAULT);
        if (mPressed && focusId && !CheckCollisionPointRec(mouse, focusRect)) commitFocus();
        bool helpOpen = help_is_open();
        if (!helpOpen) handleDrops();
        plat_text_input(focusId != 0 || (code_is_open() && projDir[0]));
        if (IsKeyPressed(KEY_F1) && !helpOpen && !code_is_open()) { help_open(NULL, NULL); helpOpen = true; }

        BeginDrawing();
        ui_apply_scale();
        if (!projDir[0]) {
            uiInput = !helpOpen && modal == MD_NONE;
            drawPicker(W, H);
            uiInput = !helpOpen && !ddOpen;
            drawModal();
            uiInput = !helpOpen;
            dropdownOverlay();
            if (helpOpen) help_draw(W, H, mouse, mPressed, mDown, mReleased);
            if (mReleased && activeId && !mDown) activeId = 0;
            EndDrawing();
            continue;
        }

        if (GetTime() - lastAssetScan > 1.5) { scanAssets(); lastAssetScan = GetTime(); }
        pollErrorFile();
        pollBrokenFiles();
        if (!playing) { pollSceneFile(false); pollProjectFile(false); }
        updateTextSizes();
        if (!helpOpen) shortcuts();
        // こまめに自動保存 (操作が落ち着いてから)
        if (g_set.autosave && dirty && activeId == 0 && focusId == 0 && dragMode == 0 && GetTime() - lastChange > 1.5 && GetTime() - saveFailT > 10) saveScene();   // 失敗したら10秒おいて試し直す

        ClearBackground(C_WHITE);
        bool blocked = modal != MD_NONE || ddOpen != 0 || helpOpen;

        float top = 52, statusH = 28, leftW = 260, rightW = 320, assetH = 150;
        Rectangle V = { leftW, top, W - leftW - rightW, H - top - statusH - assetH };
        if (cam.zoom == 0 || (cam.offset.x == 0 && cam.offset.y == 0)) {
            float z = fminf((V.width - 80) / proj.width, (V.height - 80) / proj.height);
            cam.zoom = z > 0 ? z : 1;
            cam.target = (Vector2){ proj.width / 2.0f, proj.height / 2.0f };
        }
        cam.offset = (Vector2){ V.x + V.width / 2, V.y + V.height / 2 };

        // パネルを先に描いてクリックを使わせ、シーン画面は残ったクリックだけ受ける
        uiInput = !blocked;
        Rectangle LP = { 0, top, leftW, H - top - statusH };
        Rectangle RP = { W - rightW, top, rightW, H - top - statusH };
        Rectangle AP = { leftW, top + V.height, W - leftW - rightW, assetH };

        bool overPanel = CheckCollisionPointRec(mouse, LP) || CheckCollisionPointRec(mouse, RP) || CheckCollisionPointRec(mouse, AP) || mouse.y < top;
        if (overPanel && mPressed) mouseUsed = true;
        if (code_is_open()) {
            Rectangle CA = { leftW, top, W - leftW, H - top - statusH };
            mouseUsed = false;
            drawLeftPanel(LP);
            bool allowExt =
#if defined(HOPLA_IOS)
                false;
#else
                true;
#endif
            {   // 文字列の中の入力候補: シーンのオブジェクトの名前・画像・音・シーン
                static const char **onames = NULL; static int ocap = 0;
                if (ocap < objCount) { ocap = objCount + 64; onames = realloc(onames, sizeof(char *) * ocap); }
                for (int i = 0; i < objCount; i++) onames[i] = objs[objCount - 1 - i].name;   // 左の一覧と同じ順
                code_set_names(0, onames, objCount);
                code_set_names(1, (const char *const *)imageList, imageCount);
                code_set_names(2, (const char *const *)soundList, soundCount);
                code_set_names(3, (const char *const *)sceneList, sceneCount);
                // まちがいの印用: すべてのシーンのオブジェクトの名前 (ファイルから。開いているシーンは今の中身)
                static char **fileNames = NULL; static int fileN = 0; static long sig = -1; static double sigT = 0;
                static char fileGroups[2048] = "";   // ほかのシーンの group = "…" (空白区切り)
                if (GetTime() - sigT > 2.0) {
                    sigT = GetTime();
                    long sg = sceneCount;
                    for (int i = 0; i < sceneCount; i++) { char rel[256]; snprintf(rel, sizeof rel, "scenes/%s.lua", sceneList[i]); sg = sg * 31 + GetFileModTime(pj(rel)); }
                    sg = sg * 31 + GetFileModTime(code_path());   // 今のスクリプトを保存したら group = "…" を読み直す
                    if (sg != sig) {
                        sig = sg;
                        for (int i = 0; i < fileN; i++) free(fileNames[i]);
                        fileN = 0; fileGroups[0] = 0;
                        for (int i = 0; i < sceneCount; i++) {
                            if (strcmp(sceneList[i], sceneName) == 0) continue;
                            char rel[256]; snprintf(rel, sizeof rel, "scenes/%s.lua", sceneList[i]);
                            char *t = hopla_load_text(pj(rel)); if (!t) continue;
                            for (const char *q = strstr(t, "name = \""); q; q = strstr(q + 1, "name = \"")) {
                                const char *b0 = q + 8, *e0 = strchr(b0, '"');
                                if (!e0 || e0 - b0 >= 128) continue;
                                fileNames = realloc(fileNames, sizeof(char *) * (fileN + 1));
                                fileNames[fileN] = malloc(e0 - b0 + 1); memcpy(fileNames[fileN], b0, e0 - b0); fileNames[fileN][e0 - b0] = 0; fileN++;
                            }
                            for (const char *q = strstr(t, "group = \""); q; q = strstr(q + 1, "group = \"")) {
                                const char *b0 = q + 9, *e0 = strchr(b0, '"');
                                size_t L = strlen(fileGroups);
                                if (e0 && L + (e0 - b0) + 2 < sizeof fileGroups) { memcpy(fileGroups + L, b0, e0 - b0); fileGroups[L + (e0 - b0)] = ' '; fileGroups[L + (e0 - b0) + 1] = 0; }
                            }
                            UnloadFileText(t);
                        }
                        // スクリプトの中で self.group = "…" と付けたグループも (印を付けまちがえないように)
                        FilePathList sf = LoadDirectoryFilesEx(pj("scripts"), ".lua", true);
                        for (unsigned fi = 0; fi < sf.count; fi++) {
                            char *t = hopla_load_text(sf.paths[fi]); if (!t) continue;
                            for (const char *q = strstr(t, "group"); q; q = strstr(q + 1, "group")) {
                                const char *b0 = q + 5; while (*b0 == ' ') b0++;
                                if (*b0 != '=' || b0[1] == '=') continue;
                                b0++; while (*b0 == ' ') b0++;
                                if (*b0 != '"' && *b0 != '\'') continue;
                                char qc = *b0++; const char *e0 = strchr(b0, qc);
                                size_t L = strlen(fileGroups);
                                if (e0 && e0 - b0 < 128 && !memchr(b0, '\n', e0 - b0) && L + (e0 - b0) + 2 < sizeof fileGroups) { memcpy(fileGroups + L, b0, e0 - b0); fileGroups[L + (e0 - b0)] = ' '; fileGroups[L + (e0 - b0) + 1] = 0; }
                            }
                            UnloadFileText(t);
                        }
                        UnloadDirectoryFiles(sf);
                    }
                }
                static const char **allNames = NULL; static int allCap = 0;
                if (allCap < fileN + objCount + 1) { allCap = fileN + objCount + 64; allNames = realloc(allNames, sizeof(char *) * allCap); }
                int an = 0;
                for (int i = 0; i < objCount; i++) allNames[an++] = objs[i].name;
                for (int i = 0; i < fileN; i++) allNames[an++] = fileNames[i];
                code_set_names(4, allNames, an);
                {   // find_group("…") の候補: グループの名前 (今のシーンとほかのシーンから、重ならないように)
                    static char gbuf[4096]; static const char *glist[128]; int gn = 0; size_t gw = 0;
                    for (int i = -1; i < objCount && gn < 128; i++) {
                        const char *src = i < 0 ? fileGroups : objs[i].group;
                        const char *p = src;
                        while (*p && gn < 128) {
                            while (*p == ' ' || *p == ',') p++;
                            const char *e = p; while (*e && *e != ' ' && *e != ',') e++;
                            size_t L = (size_t)(e - p);
                            if (L > 0 && gw + L + 1 < sizeof gbuf) {
                                bool dup = false;
                                for (int k = 0; k < gn; k++) if (strlen(glist[k]) == L && strncmp(glist[k], p, L) == 0) dup = true;
                                if (!dup) { memcpy(gbuf + gw, p, L); gbuf[gw + L] = 0; glist[gn++] = gbuf + gw; gw += L + 1; }
                            }
                            p = e;
                        }
                    }
                    code_set_names(5, glist, gn);
                }
            }
            int r = code_draw(CA, mouse, mPressed, mDown, mReleased, !blocked && focusId == 0, allowExt);
            if (r == CODE_EXTERNAL) plat_open_path(code_path());
            if (r == CODE_SAVED) setStatus(T("スクリプトを保存しました"));
            if (r == CODE_HELP) help_open(code_help_page(), code_help_word());
        } else {
            // エラーのカードの上のクリックはシーン画面に渡さない
            if (errShow && CheckCollisionPointRec(mouse, errCardRect)) mouseUsed = true;
            sceneView(V);
            drawLeftPanel(LP);
            drawInspector(RP);
            drawAssets(AP);
            drawErrorPanel(V);
        }
        drawToolbar(W);

        // ステータスバー
        DrawRectangle(0, (int)(H - statusH), (int)W + 1, (int)statusH + 1, C_WHITE);
        DrawRectangle(0, (int)(H - statusH), (int)W + 1, 1, C_BORDER);
        if (g_set.showTips) {
            const char *st = hintText[0] ? hintText : T("ヒント: オブジェクトをクリックで選び、ドラッグで動かせます。ホイールでズーム、右ドラッグで画面移動");
            txtFit(st, 12, H - statusH + 6, 14, C_SUB, W - 460);
        }
        if (GetTime() - statusTime < 5) {
            float mw = tw(statusMsg, 14);
            DrawRectangleRounded((Rectangle){ W - mw - 36, H - statusH + 3, mw + 24, statusH - 6 }, 0.4f, 6, C_CYAN_LIGHT);
            txt(statusMsg, W - mw - 24, H - statusH + 6, 14, C_CYAN_DARK);
        }

        uiInput = !helpOpen && !ddOpen;
        drawModal();
        uiInput = !helpOpen;
        dropdownOverlay();
        if (helpOpen) help_draw(W, H, mouse, mPressed, mDown, mReleased);

        if (lastCommittedId && !focusId) { /* 描かれなかった欄の確定通知は捨てる */ static int age = 0; if (++age > 1) { lastCommittedId = 0; age = 0; } }
        // マウスを離した時に押し状態を解除
        if (mReleased && activeId && !mDown) activeId = 0;
        EndDrawing();
    }

    if (playing) game_end();
    bool codeOk = code_close();
    if ((projDir[0] && !saveScene()) || !codeOk)
        plat_message_box("Hopla", statusMsg[0] ? statusMsg : T("保存できませんでした。ほかのアプリでファイルを開いていないか、書き込めるフォルダかを確かめてください"));
    unloadTexCache();
    if (previewLoaded) UnloadSound(previewSnd);
    font_free();
    UnloadTexture(logoTex);
    CloseAudioDevice();
    CloseWindow();
    return 0;
}
