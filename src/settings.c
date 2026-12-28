// エディタのオプションの読み書き
#include <stdio.h>
#include <string.h>
#include <ctype.h>
#include <stdbool.h>
#include <math.h>
#include "raylib.h"
#include "lua.h"
#include "lauxlib.h"
#include "lualib.h"
#include "settings.h"
#include "platform.h"

Settings g_set = { "", 0, 1.0f, 18, 16, true, true, true, true, false, true, 0 };

const char *settings_dir(void) {
    static char buf[1200];
#if defined(HOPLA_IOS)
    snprintf(buf, sizeof buf, "%s", plat_documents_dir());
#else
    snprintf(buf, sizeof buf, "%s/Hopla", plat_documents_dir());
#endif
    return buf;
}

int settings_rescue(const char *name, const char *text) {
    char dir[1300], p[1600], safe[256];
    snprintf(dir, sizeof dir, "%s/rescue", settings_dir());
    MakeDirectory(settings_dir()); MakeDirectory(dir);
    // フォルダの区切りや使えない文字は _ にする
    size_t n = 0;
    for (const char *c = name; *c && n < sizeof safe - 1; c++)
        safe[n++] = (strchr("/\\:*?\"<>|", *c) ? '_' : *c);
    safe[n] = 0;
    snprintf(p, sizeof p, "%s/%s", dir, safe[0] ? safe : "unsaved.lua");
    return plat_write_text(p, text);
}

static const char *path(void) {
    static char buf[1300];
    snprintf(buf, sizeof buf, "%s/settings.lua", settings_dir());
    return buf;
}

// 0/0 は a にする (nan のまま保存すると settings.lua が読めなくなり、オプションが全部消える)
static float clampf(float v, float a, float b) { return v != v ? a : v < a ? a : v > b ? b : v; }

void settings_load(void) {
    char *text = LoadFileText(path());
    if (!text) return;
    lua_State *l = luaL_newstate();
    if (luaL_loadbufferx(l, text, strlen(text), "=settings", "t") == LUA_OK) {
        lua_newtable(l); lua_setupvalue(l, -2, 1);
        if (lua_pcall(l, 0, 1, 0) == LUA_OK && lua_istable(l, -1)) {
            lua_getfield(l, -1, "language");
            if (lua_isstring(l, -1)) {   // 言語の名前に使う文字だけ (" などを書き戻してファイルを壊さないように)
                const char *v = lua_tostring(l, -1); bool okLang = v[0] != 0;
                for (const char *c = v; *c; c++) if (!isalnum((unsigned char)*c) && *c != '-' && *c != '_') okLang = false;
                if (okLang) snprintf(g_set.lang, sizeof g_set.lang, "%s", v);
            }
            lua_pop(l, 1);
#define NUM(k, dst, a, b) lua_getfield(l, -1, k); if (lua_isnumber(l, -1) && lua_tonumber(l, -1) == lua_tonumber(l, -1)) dst = clampf((float)lua_tonumber(l, -1), a, b); lua_pop(l, 1);
#define BOOL(k, dst) lua_getfield(l, -1, k); if (lua_isboolean(l, -1)) dst = lua_toboolean(l, -1); lua_pop(l, 1);
            NUM("ui_scale", g_set.uiScale, 0, 3);
            if (g_set.uiScale > 0 && g_set.uiScale < 0.75f) g_set.uiScale = 0.75f;
            NUM("text_scale", g_set.textScale, 0.8f, 1.4f);
            float cf = (float)g_set.codeFont; NUM("code_font", cf, 12, 36); g_set.codeFont = (int)cf;
            float gr = (float)g_set.grid; NUM("grid", gr, 4, 128); g_set.grid = (int)gr;
            BOOL("autosave", g_set.autosave);
            BOOL("show_tips", g_set.showTips);
            BOOL("check_before_run", g_set.checkBeforeRun);
            BOOL("autocomplete", g_set.autocomplete);
            BOOL("welcome_done", g_set.welcomeDone);
            BOOL("check_update", g_set.checkUpdate);
            g_set.recentN = 0;
            lua_getfield(l, -1, "recent");
            if (lua_istable(l, -1)) {
                int n = (int)lua_rawlen(l, -1);
                for (int i = 1; i <= n && g_set.recentN < 8; i++) {
                    lua_rawgeti(l, -1, i);
                    if (lua_type(l, -1) == LUA_TSTRING && lua_rawlen(l, -1) < sizeof g_set.recent[0] && lua_rawlen(l, -1) > 0)
                        snprintf(g_set.recent[g_set.recentN++], sizeof g_set.recent[0], "%s", lua_tostring(l, -1));
                    lua_pop(l, 1);
                }
            }
            lua_pop(l, 1);
            lua_getfield(l, -1, "update_checked"); if (lua_isnumber(l, -1) && lua_tonumber(l, -1) == lua_tonumber(l, -1) && fabs(lua_tonumber(l, -1)) < 1e15) g_set.updateChecked = (long long)lua_tonumber(l, -1); lua_pop(l, 1);
        }
    }
    lua_close(l);
    UnloadFileText(text);
}

// Lua の "..." の形で書く (Windows の場所の \ や、変な文字でファイルを壊さないように)
static void putStr(char *out, size_t cap, const char *v) {
    size_t n = strlen(out);
    if (n + 2 >= cap) return;
    out[n++] = '"';
    for (const unsigned char *c = (const unsigned char *)v; *c && n + 6 < cap; c++) {
        if (*c == '"' || *c == '\\') { out[n++] = '\\'; out[n++] = (char)*c; }
        else if (*c < 32 || *c == 127) n += (size_t)snprintf(out + n, cap - n, "\\%03d", *c);
        else out[n++] = (char)*c;
    }
    out[n++] = '"'; out[n] = 0;
}

void settings_add_recent(const char *dir) {
    if (!dir || !dir[0] || strlen(dir) >= sizeof g_set.recent[0]) return;
    char keep[8][1024]; int k = 0;
    snprintf(keep[k++], sizeof keep[0], "%s", dir);
    for (int i = 0; i < g_set.recentN && k < 8; i++) if (strcmp(g_set.recent[i], dir) != 0) snprintf(keep[k++], sizeof keep[0], "%s", g_set.recent[i]);
    if (k == g_set.recentN && strcmp(g_set.recent[0], dir) == 0) return;   // もう先頭にある
    memcpy(g_set.recent, keep, sizeof keep); g_set.recentN = k;
    settings_save();
}

void settings_save(void) {
    MakeDirectory(settings_dir());
    char buf[12288];
    snprintf(buf, sizeof buf,
        "-- Hopla のオプション / Hopla options\n"
        "return {\n"
        "  language = \"%s\",\n  ui_scale = %g,\n  text_scale = %g,\n  code_font = %d,\n  grid = %d,\n"
        "  autosave = %s,\n  show_tips = %s,\n  check_before_run = %s,\n  autocomplete = %s,\n  welcome_done = %s,\n"
        "  check_update = %s,\n  update_checked = %.0f,\n",
        g_set.lang, g_set.uiScale, g_set.textScale, g_set.codeFont, g_set.grid,
        g_set.autosave ? "true" : "false", g_set.showTips ? "true" : "false", g_set.checkBeforeRun ? "true" : "false",
        g_set.autocomplete ? "true" : "false", g_set.welcomeDone ? "true" : "false",
        g_set.checkUpdate ? "true" : "false", (double)g_set.updateChecked);
    strcat(buf, "  recent = {");
    for (int i = 0; i < g_set.recentN; i++) { strcat(buf, i ? ", " : " "); putStr(buf, sizeof buf - 8, g_set.recent[i]); }
    strcat(buf, g_set.recentN ? " },\n}\n" : "},\n}\n");
    plat_write_text(path(), buf);
}

float settings_ui_scale(void) {
    if (g_set.uiScale > 0) return g_set.uiScale;
    float s = plat_dpi_scale();
    return s < 1 ? 1 : s > 3 ? 3 : s;
}

// ---- 画面の大きさ ----
#include "rlgl.h"
float g_uiScale = 1.0f;
void ui_apply_scale(void) { rlScalef(g_uiScale, g_uiScale, 1); }

#define CLIP_MAX 16
static Rectangle clipStack[CLIP_MAX]; static int clipN = 0;
static void applyClip(Rectangle r) {
    float s = g_uiScale;
    int x = (int)(r.x * s), y = (int)(r.y * s), w = (int)(r.width * s + 0.5f), h = (int)(r.height * s + 0.5f);
    if (w < 0) w = 0; if (h < 0) h = 0;
    BeginScissorMode(x, y, w, h);
}
void ui_clip_begin(float x, float y, float w, float h) {
    Rectangle r = { x, y, w, h };
    if (clipN > 0) {   // 外側の切り抜きと重なる部分だけにする
        Rectangle o = clipStack[clipN - 1];
        float x0 = fmaxf(r.x, o.x), y0 = fmaxf(r.y, o.y);
        float x1 = fminf(r.x + r.width, o.x + o.width), y1 = fminf(r.y + r.height, o.y + o.height);
        r = (Rectangle){ x0, y0, fmaxf(0, x1 - x0), fmaxf(0, y1 - y0) };
    }
    if (clipN < CLIP_MAX) clipStack[clipN++] = r;
    applyClip(r);
}
void ui_clip_end(void) {
    if (clipN > 0) clipN--;
    if (clipN > 0) applyClip(clipStack[clipN - 1]);
    else EndScissorMode();
}
