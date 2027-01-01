// Hopla - Claude などの AI から Hopla を操作するための MCP サーバー
//   hopla.exe --mcp        … MCP サーバーとして動く (標準入出力で JSON-RPC。Claude Code などが起動する)
//   hopla.exe --mcp-setup  … Claude Code に「hopla」を登録する (初心者向け。ダブルクリック用の bat から呼ぶ)
// やりとりの中身 (ツールの一覧や JSON) は src/mcp.lua にある。ここは Lua から使う OS まわりの小さな関数だけ。
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <math.h>
#include "raylib.h"
#include "lua.h"
#include "lauxlib.h"
#include "lualib.h"
#include "runtime.h"
#include "i18n.h"
#include "settings.h"
#include "errhelp.h"
#include "apidoc.h"
#include "platform.h"
#include "mcp.h"
#include "mcp.inc"
#if defined(_WIN32)
#include <io.h>
#include <fcntl.h>
#endif

static const char *projectsRoot(void) {
    static char buf[1200];
    snprintf(buf, sizeof buf, "%s/Hopla", plat_documents_dir());
    return buf;
}

// ---- 標準入出力 ----
static int l_readline(lua_State *l) {
    luaL_Buffer b; luaL_buffinit(l, &b);
    int c, any = 0;
    while ((c = getchar()) != EOF) {
        any = 1;
        if (c == '\n') break;
        if (c != '\r') luaL_addchar(&b, (char)c);
    }
    if (!any) { lua_pushnil(l); return 1; }
    luaL_pushresult(&b);
    return 1;
}

static int l_send(lua_State *l) {
    size_t n; const char *s = luaL_checklstring(l, 1, &n);
    fwrite(s, 1, n, stdout); fputc('\n', stdout); fflush(stdout);
    return 0;
}

static int l_debug(lua_State *l) { fprintf(stderr, "hopla-mcp: %s\n", luaL_checkstring(l, 1)); fflush(stderr); return 0; }

// ---- ファイル ----
static int l_home(lua_State *l) { lua_pushstring(l, projectsRoot()); return 1; }
static int l_exe(lua_State *l) { lua_pushstring(l, plat_self_exe()); return 1; }
static int l_tmp(lua_State *l) { lua_pushstring(l, plat_temp_dir()); return 1; }
static int l_isdir(lua_State *l) { lua_pushboolean(l, DirectoryExists(luaL_checkstring(l, 1))); return 1; }
static int l_isfile(lua_State *l) { const char *p = luaL_checkstring(l, 1); lua_pushboolean(l, FileExists(p) && !DirectoryExists(p)); return 1; }
static int l_mkdir(lua_State *l) { lua_pushboolean(l, MakeDirectory(luaL_checkstring(l, 1)) == 0); return 1; }
static int l_remove(lua_State *l) { lua_pushboolean(l, remove(luaL_checkstring(l, 1)) == 0); return 1; }
// 書きこみ: 一時ファイルに書いてから入れかえる (途中で止まっても元のファイルが半分にならない)
static int l_write(lua_State *l) {
    size_t n; const char *d = luaL_checklstring(l, 2, &n);
    lua_pushboolean(l, plat_write_file(luaL_checkstring(l, 1), d, n) != 0);
    return 1;
}
static int l_mtime(lua_State *l) { lua_pushinteger(l, GetFileModTime(luaL_checkstring(l, 1))); return 1; }

// フォルダの中身: { {name=, dir=true/false, size=}, ... } (名前順)
static int l_ls(lua_State *l) {
    const char *p = luaL_checkstring(l, 1);
    lua_newtable(l);
    if (!DirectoryExists(p)) return 1;
    FilePathList fl = LoadDirectoryFiles(p);
    for (unsigned i = 0; i < fl.count; i++) {
        lua_newtable(l);
        lua_pushstring(l, GetFileName(fl.paths[i])); lua_setfield(l, -2, "name");
        int dir = DirectoryExists(fl.paths[i]);
        lua_pushboolean(l, dir); lua_setfield(l, -2, "dir");
        lua_pushinteger(l, dir ? 0 : GetFileLength(fl.paths[i])); lua_setfield(l, -2, "size");
        lua_rawseti(l, -2, (lua_Integer)i + 1);
    }
    UnloadDirectoryFiles(fl);
    return 1;
}

static int l_b64file(lua_State *l) {
    int n = 0;
    unsigned char *d = LoadFileData(luaL_checkstring(l, 1), &n);
    if (!d) { lua_pushnil(l); return 1; }
    static const char T64[] = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/";
    luaL_Buffer b; luaL_buffinit(l, &b);
    for (int i = 0; i < n; i += 3) {
        unsigned v = (unsigned)d[i] << 16 | (i + 1 < n ? (unsigned)d[i + 1] << 8 : 0) | (i + 2 < n ? d[i + 2] : 0);
        luaL_addchar(&b, T64[v >> 18 & 63]); luaL_addchar(&b, T64[v >> 12 & 63]);
        luaL_addchar(&b, i + 1 < n ? T64[v >> 6 & 63] : '=');
        luaL_addchar(&b, i + 2 < n ? T64[v & 63] : '=');
    }
    UnloadFileData(d);
    luaL_pushresult(&b);
    return 1;
}

// ---- Hopla の起動 ----
// __test(ゲームのフォルダ, spec.lua, 待つ秒数) → 終了コード (-2 は時間切れ)
static int l_test(lua_State *l) {
    const char *argv[] = { plat_self_exe(), "--test", luaL_checkstring(l, 1), luaL_checkstring(l, 2), NULL };
    lua_pushinteger(l, plat_run_wait(argv, (int)(luaL_optnumber(l, 3, 60) * 1000)));
    return 1;
}

// __open(フォルダ, "edit" / "play"): 人が見るための窓を開く
static int l_open(lua_State *l) {
    const char *dir = luaL_checkstring(l, 1), *mode = luaL_optstring(l, 2, "edit");
    const char *a1[] = { plat_self_exe(), dir, NULL };
    const char *a2[] = { plat_self_exe(), "--run", dir, NULL };
    lua_pushboolean(l, plat_spawn(strcmp(mode, "play") == 0 ? a2 : a1));
    return 1;
}

// ---- Lua の確認とエラーの説明 ----
static int l_check(lua_State *l) {
    size_t n; const char *s = luaL_checklstring(l, 1, &n);
    const char *name = luaL_optstring(l, 2, "=?");
    lua_State *t = luaL_newstate();
    size_t bom = plat_bom_len((const unsigned char *)s, (int)n);
    int st = luaL_loadbufferx(t, s + bom, n - bom, name, "t");
    if (st == LUA_OK) lua_pushnil(l); else lua_pushstring(l, lua_tostring(t, -1));
    lua_close(t);
    return 1;
}

// __explain(エラーの文, ゲームのフォルダ) → { title, what, fix, suggest, file, line, code, message }
static int l_explain(lua_State *l) {
    static ErrInfo e; static char buf[1300];
    err_analyze(luaL_checkstring(l, 1), luaL_optstring(l, 2, NULL), &e);
    lua_newtable(l);
    const char *keys[] = { "", "title", "what", "fix" };
    for (int p = 1; p <= 3; p++) { err_text(&e, p, buf, sizeof buf); lua_pushstring(l, buf); lua_setfield(l, -2, keys[p]); }
    err_suggest_text(&e, buf, sizeof buf); lua_pushstring(l, buf); lua_setfield(l, -2, "suggest");
    lua_pushstring(l, e.file); lua_setfield(l, -2, "file");
    lua_pushinteger(l, e.line); lua_setfield(l, -2, "line");
    lua_pushstring(l, e.code); lua_setfield(l, -2, "code");
    lua_pushstring(l, e.message); lua_setfield(l, -2, "message");
    return 1;
}

// 説明文を指定の言語で取る (AI には英語で渡す。使い終わったら元の言語に戻す)
static char prevLang[16];
static void langPush(lua_State *l, int idx) {
    snprintf(prevLang, sizeof prevLang, "%s", i18n_current());
    i18n_set(luaL_optstring(l, idx, prevLang));
}
static void langPop(void) { i18n_set(prevLang); }

// __help(topic, lang) → ヘルプの文 (無ければ nil)
static int l_help(lua_State *l) {
    langPush(l, 2);
    const char *d = TD("help", luaL_checkstring(l, 1));
    if (d) lua_pushstring(l, d); else lua_pushnil(l);
    langPop();
    return 1;
}

// __api(lang) → { {name, sig, example, category, desc}, ... }
static int l_api(lua_State *l) {
    langPush(l, 1);
    lua_newtable(l);
    for (int i = 0; i < API_DOC_COUNT; i++) {
        const ApiDoc *a = &API_DOCS[i];
        lua_newtable(l);
        lua_pushstring(l, a->name); lua_setfield(l, -2, "name");
        lua_pushstring(l, a->sig); lua_setfield(l, -2, "sig");
        lua_pushstring(l, a->example); lua_setfield(l, -2, "example");
        lua_pushstring(l, api_cat_name(a->cat)); lua_setfield(l, -2, "category");
        const char *d = TD("api", a->name);
        lua_pushstring(l, d ? d : ""); lua_setfield(l, -2, "desc");
        lua_rawseti(l, -2, i + 1);
    }
    langPop();
    return 1;
}

// ---- 素材づくり ----
// __save_png(パス, 幅, 高さ, RGBA の文字列, 拡大率)
static int l_save_png(lua_State *l) {
    const char *path = luaL_checkstring(l, 1);
    int w = (int)luaL_checkinteger(l, 2), h = (int)luaL_checkinteger(l, 3);
    size_t n; const char *px = luaL_checklstring(l, 4, &n);
    int sc = (int)luaL_optinteger(l, 5, 1);
    if (w <= 0 || h <= 0 || w > 4096 || h > 4096 || n != (size_t)w * h * 4) return luaL_error(l, "bad image size");
    if (sc < 1) sc = 1; if (sc > 32) sc = 32;
    Image img = GenImageColor(w, h, BLANK);
    memcpy(img.data, px, n);
    if (sc > 1) ImageResizeNN(&img, w * sc, h * sc);
    bool ok = ExportImage(img, path);
    UnloadImage(img);
    lua_pushboolean(l, ok);
    return 1;
}

// __make_sound(パス, 種類, 長さの倍率, 高さの倍率, 乱数の種): 短い効果音を作って .wav に書く
static unsigned sfxSeed = 1;
static float sfxRand(void) { sfxSeed = sfxSeed * 1103515245u + 12345u; return ((sfxSeed >> 8) & 0xFFFF) / 65535.0f; }
static int l_make_sound(lua_State *l) {
    const char *path = luaL_checkstring(l, 1), *kind = luaL_checkstring(l, 2);
    float lenMul = (float)luaL_optnumber(l, 3, 1), pitch = (float)luaL_optnumber(l, 4, 1);
    sfxSeed = (unsigned)luaL_optinteger(l, 5, 1) * 2654435761u + 1;
    if (lenMul < 0.2f) lenMul = 0.2f; if (lenMul > 5) lenMul = 5;
    if (pitch < 0.25f) pitch = 0.25f; if (pitch > 4) pitch = 4;
    // 種類ごとの決まり: 波形 (0 矩形 1 のこぎり 2 三角 3 ノイズ)、長さ、始まりと終わりの高さ、2段目の高さ
    struct { const char *name; int wave; float len, f0, f1, f2; float vib; } K[] = {
        { "coin",      0, 0.30f,  988, 988, 1319, 0 },
        { "jump",      0, 0.25f,  300, 700,    0, 0 },
        { "hit",       3, 0.18f,  900, 200,    0, 0 },
        { "explosion", 3, 0.70f,  400,  40,    0, 0 },
        { "blip",      0, 0.07f,  880, 880,    0, 0 },
        { "select",    2, 0.12f,  660, 990,    0, 0 },
        { "powerup",   0, 0.55f,  330, 990,    0, 10 },
        { "laser",     1, 0.22f, 1400, 200,    0, 0 },
        { "lose",      2, 0.80f,  440, 110,    0, 6 },
        { "clear",     0, 0.45f,  523, 523, 1047, 0 },
        { "drop",      2, 0.10f,  220,  90,    0, 0 },
    };
    int k = -1;
    for (int i = 0; i < (int)(sizeof K / sizeof K[0]); i++) if (strcmp(K[i].name, kind) == 0) k = i;
    if (k < 0) return luaL_error(l, "unknown sound kind");
    const int rate = 44100;
    float len = K[k].len * lenMul;
    int n = (int)(rate * len);
    short *data = (short *)malloc(sizeof(short) * n);
    float ph = 0, noise = 0, lp = 0; int noiseCount = 0;
    for (int i = 0; i < n; i++) {
        float t = (float)i / n;
        float f = K[k].f0 + (K[k].f1 - K[k].f0) * t;
        if (K[k].f2 > 0 && t > 0.35f) f = K[k].f2;
        if (strcmp(kind, "clear") == 0) f = t < 0.25f ? 523 : t < 0.5f ? 659 : t < 0.75f ? 784 : 1047;
        if (strcmp(kind, "powerup") == 0) f *= 1 + 0.5f * (float)((int)(t * 8) % 2);
        if (K[k].vib > 0) f *= 1 + 0.03f * sinf(2 * PI * K[k].vib * t * len);
        f *= pitch;
        ph += f / rate; if (ph >= 1) ph -= 1;
        float v;
        switch (K[k].wave) {
            case 0: v = ph < 0.5f ? 0.6f : -0.6f; break;
            case 1: v = (ph * 2 - 1) * 0.6f; break;
            case 2: v = (ph < 0.5f ? ph * 4 - 1 : 3 - ph * 4) * 0.8f; break;
            default: {
                int period = (int)(rate / (f > 1 ? f : 1)); if (period < 1) period = 1;
                if (noiseCount-- <= 0) { noise = sfxRand() * 2 - 1; noiseCount = period / 8; }
                lp += (noise - lp) * 0.5f; v = lp * 0.9f;
            }
        }
        float env = (t < 0.02f ? t / 0.02f : 1) * powf(1 - t, K[k].wave == 3 ? 2.0f : 1.2f);
        data[i] = (short)(v * env * 32767 * 0.7f);
    }
    Wave w = { .frameCount = (unsigned)n, .sampleRate = rate, .sampleSize = 16, .channels = 1, .data = data };
    bool ok = ExportWave(w, path);
    free(data);
    lua_pushboolean(l, ok);
    return 1;
}

static int l_lang(lua_State *l) { lua_pushstring(l, i18n_current()); return 1; }

static const luaL_Reg mcpApi[] = {
    {"__readline", l_readline}, {"__send", l_send}, {"__debug", l_debug},
    {"__home", l_home}, {"__exe", l_exe}, {"__tmp", l_tmp},
    {"__isdir", l_isdir}, {"__isfile", l_isfile}, {"__mkdir", l_mkdir}, {"__remove", l_remove}, {"__mtime", l_mtime}, {"__write", l_write},
    {"__ls", l_ls}, {"__b64file", l_b64file},
    {"__test", l_test}, {"__open", l_open},
    {"__check", l_check}, {"__explain", l_explain}, {"__api", l_api}, {"__help", l_help},
    {"__save_png", l_save_png}, {"__make_sound", l_make_sound}, {"__lang", l_lang},
    {NULL, NULL}
};

int run_mcp(void) {
#if defined(_WIN32)
    _setmode(_fileno(stdin), _O_BINARY);
    _setmode(_fileno(stdout), _O_BINARY);
#endif
    SetTraceLogLevel(LOG_NONE);   // raylib の表示が標準出力に混ざらないように
    settings_load();
    i18n_init(g_set.lang);
    lua_State *l = luaL_newstate();
    luaL_openlibs(l);
    for (const luaL_Reg *r = mcpApi; r->name; r++) { lua_pushcfunction(l, r->func); lua_setglobal(l, r->name); }
    lua_pushstring(l, HOPLA_VERSION); lua_setglobal(l, "HOPLA_VERSION");
    int st = luaL_loadbufferx(l, MCP_LUA, sizeof MCP_LUA - 1, "=mcp", "t");
    if (st == LUA_OK) st = lua_pcall(l, 0, 0, 0);
    if (st != LUA_OK) fprintf(stderr, "hopla-mcp: %s\n", lua_tostring(l, -1));
    lua_close(l);
    return st == LUA_OK ? 0 : 1;
}

// ---- Claude Code への登録 (hopla.exe --mcp-setup) ----
int run_mcp_setup(void) {
    settings_load();
    i18n_init(g_set.lang);
    int ja = strcmp(i18n_current(), "ja") == 0;
    const char *exe = plat_self_exe();
    char out[1200], cmd[4096], manual[2400], msg[4096];
    snprintf(out, sizeof out, "%s/hopla-mcp-setup.txt", plat_temp_dir());
    snprintf(manual, sizeof manual, "claude mcp add --scope user hopla -- \"%s\" --mcp", exe);
    // 前の登録 (古い場所の hopla.exe など) を消してから登録し直す
    snprintf(cmd, sizeof cmd, "claude mcp remove hopla --scope user >nul 2>&1 & %s > \"%s\" 2>&1", manual, out);
#if !defined(_WIN32)
    snprintf(cmd, sizeof cmd, "claude mcp remove hopla --scope user >/dev/null 2>&1; %s > \"%s\" 2>&1", manual, out);
#endif
    int code = plat_shell_wait(cmd, 60000);
    char *log = LoadFileText(out);
    remove(out);
    if (code == 0) {
        snprintf(msg, sizeof msg, ja
            ? "Claude Code に Hopla をつなぎました。\n\nClaude Code を開き直してから、たとえば\n「Hopla でブロック崩しを作って」\nと頼んでみてください。\n\n(つないだ hopla.exe: %s)\n\nhopla.exe を別の場所に動かしたら、もう一度これを実行してください。"
            : "Hopla is now connected to Claude Code.\n\nRestart Claude Code, then try asking:\n\"Make a breakout game with Hopla\"\n\n(Connected hopla.exe: %s)\n\nIf you move hopla.exe, run this again.", exe);
        plat_message_box(ja ? "Hopla と Claude をつなぐ" : "Connect Hopla to Claude", msg);
    } else {
        plat_copy_text(manual);
        snprintf(msg, sizeof msg, ja
            ? "自動でつなげませんでした。\n\nClaude Code (コマンドの claude) が見つからないか、エラーになりました。\n\n次の文をクリップボードにコピーしました。Claude Code に貼り付けて\n「このコマンドを実行して」と頼めば、Claude がつないでくれます。\n\n%s\n\n(くわしいこと: %.600s)"
            : "Could not connect automatically.\n\nClaude Code (the claude command) was not found or returned an error.\n\nThe command below was copied to the clipboard. Paste it into Claude Code\nand ask \"run this command\" — Claude will set it up for you.\n\n%s\n\n(Details: %.600s)", manual, log ? log : "");
        plat_message_box(ja ? "Hopla と Claude をつなぐ" : "Connect Hopla to Claude", msg);
    }
    if (log) UnloadFileText(log);
    return code == 0 ? 0 : 1;
}
