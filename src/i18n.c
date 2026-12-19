// 多言語の仕組み (説明は i18n.h)
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include "raylib.h"
#include "lua.h"
#include "lauxlib.h"
#include "lualib.h"
#include "i18n.h"
#include "platform.h"
#include "lang.inc"   // LANG_FILES[] : 埋め込みの言語ファイル

#define MAX_LANG 32
static lua_State *LS = NULL;
static int langCount = 0;
static char codes[MAX_LANG][16];
static char names[MAX_LANG][64];
static int cur = -1, fb = -1;   // 今の言語 / 訳が無い時に使う言語 (英語)
static char curCode[16] = "ja";

// 言語の表を読み込んで registry["hopla_lang"][code] に入れる
static void addLang(const char *src, size_t len, const char *chunkname) {
    if (luaL_loadbufferx(LS, src, len, chunkname, "t") != LUA_OK) {
        fprintf(stderr, "lang: %s\n", lua_tostring(LS, -1)); lua_pop(LS, 1); return;
    }
    lua_newtable(LS); lua_setupvalue(LS, -2, 1);   // 空の環境で動かす
    if (lua_pcall(LS, 0, 1, 0) != LUA_OK || !lua_istable(LS, -1)) {
        fprintf(stderr, "lang: %s\n", lua_isstring(LS, -1) ? lua_tostring(LS, -1) : chunkname); lua_pop(LS, 1); return;
    }
    lua_getfield(LS, -1, "code");
    const char *code = lua_tostring(LS, -1);
    if (!code || !code[0] || strlen(code) >= 16) { lua_pop(LS, 2); return; }
    char c[16]; snprintf(c, sizeof c, "%s", code);
    lua_pop(LS, 1);
    int idx = -1;
    for (int i = 0; i < langCount; i++) if (strcmp(codes[i], c) == 0) idx = i;
    lua_getfield(LS, LUA_REGISTRYINDEX, "hopla_lang");
    if (idx >= 0) {
        // 既にある言語: 外部ファイルで訳を上書き・追加する
        lua_getfield(LS, -1, c);           // 既存の表
        const char *secs[] = { "strings", "help", "api", "err" };
        for (int s = 0; s < 4; s++) {
            lua_getfield(LS, -3, secs[s]);  // 新しい表の section
            if (lua_istable(LS, -1)) {
                lua_getfield(LS, -2, secs[s]);
                if (!lua_istable(LS, -1)) { lua_pop(LS, 1); lua_newtable(LS); lua_pushvalue(LS, -1); lua_setfield(LS, -4, secs[s]); }
                lua_pushnil(LS);
                while (lua_next(LS, -3)) { lua_pushvalue(LS, -2); lua_insert(LS, -2); lua_settable(LS, -4); }
                lua_pop(LS, 1);
            }
            lua_pop(LS, 1);
        }
        lua_pop(LS, 3);
        return;
    }
    if (langCount >= MAX_LANG) { lua_pop(LS, 2); return; }
    lua_pushvalue(LS, -2);
    lua_setfield(LS, -2, c);
    lua_pop(LS, 1);
    lua_getfield(LS, -1, "name");
    snprintf(names[langCount], sizeof names[0], "%s", lua_isstring(LS, -1) ? lua_tostring(LS, -1) : c);
    lua_pop(LS, 2);
    snprintf(codes[langCount], sizeof codes[0], "%s", c);
    langCount++;
}

static int findLang(const char *code) {
    for (int i = 0; i < langCount; i++) if (strcmp(codes[i], code) == 0) return i;
    // "pt-BR" → "pt" のように前の部分だけでも探す
    for (int i = 0; i < langCount; i++) {
        size_t n = strlen(codes[i]);
        if (strncmp(codes[i], code, n) == 0 && (code[n] == '-' || code[n] == '_')) return i;
    }
    return -1;
}

const char *i18n_system(void) { return plat_ui_lang(); }

void i18n_set(const char *code) {
    int i = (code && code[0]) ? findLang(code) : -1;
    if (i < 0) i = findLang(i18n_system());
    if (i < 0) i = findLang("en");
    if (i < 0) i = findLang("ja");
    cur = i;
    snprintf(curCode, sizeof curCode, "%s", i >= 0 ? codes[i] : "ja");
}

void i18n_init(const char *code) {
    if (!LS) {
        LS = luaL_newstate();
        lua_newtable(LS); lua_setfield(LS, LUA_REGISTRYINDEX, "hopla_lang");
        for (int i = 0; LANG_FILES[i]; i++) addLang(LANG_FILES[i], strlen(LANG_FILES[i]), "=lang");
        // exe の横の lang フォルダ (訳の追加・修正用)
        char dir[2048]; snprintf(dir, sizeof dir, "%slang", GetApplicationDirectory());
        if (DirectoryExists(dir)) {
            FilePathList fl = LoadDirectoryFilesEx(dir, ".lua", false);
            for (unsigned k = 0; k < fl.count; k++) {
                int size = 0; unsigned char *d = LoadFileData(fl.paths[k], &size);
                if (d) { addLang((const char *)d, (size_t)size, "=lang"); UnloadFileData(d); }
            }
            UnloadDirectoryFiles(fl);
        }
        fb = findLang("en");
    }
    i18n_set(code);
}

const char *i18n_current(void) { return curCode; }
int i18n_count(void) { return langCount; }
const char *i18n_code(int i) { return (i >= 0 && i < langCount) ? codes[i] : ""; }
const char *i18n_name(int i) { return (i >= 0 && i < langCount) ? names[i] : ""; }

// registry.hopla_lang[code][sec][key] を返す (文字列でなければ NULL)
static const char *lookup(int li, const char *sec, const char *key, int part) {
    if (li < 0 || !LS) return NULL;
    int top = lua_gettop(LS);
    const char *r = NULL;
    lua_getfield(LS, LUA_REGISTRYINDEX, "hopla_lang");
    lua_getfield(LS, -1, codes[li]);
    if (lua_istable(LS, -1)) {
        lua_getfield(LS, -1, sec);
        if (lua_istable(LS, -1)) {
            lua_getfield(LS, -1, key);
            if (part > 0 && lua_istable(LS, -1)) lua_rawgeti(LS, -1, part);
            if (lua_type(LS, -1) == LUA_TSTRING) r = lua_tostring(LS, -1);  // 表の中にあるので消えない
        }
    }
    lua_settop(LS, top);
    return r;
}

const char *T(const char *ja) {
    if (!ja || !ja[0] || cur < 0 || strcmp(curCode, "ja") == 0) return ja;
    const char *r = lookup(cur, "strings", ja, 0);
    if (!r && fb >= 0 && fb != cur) r = lookup(fb, "strings", ja, 0);
    if (!r && getenv("HOPLA_I18N_DEBUG")) fprintf(stderr, "missing [%s] %s\n", curCode, ja);
    return r ? r : ja;
}

const char *TD(const char *section, const char *key) {
    const char *r = lookup(cur, section, key, 0);
    if (!r && fb >= 0) r = lookup(fb, section, key, 0);
    if (!r) r = lookup(findLang("ja"), section, key, 0);
    return r;
}

const char *TE(const char *id, int part) {
    const char *r = lookup(cur, "err", id, part);
    if (!r && fb >= 0) r = lookup(fb, "err", id, part);
    if (!r) r = lookup(findLang("ja"), "err", id, part);
    return r ? r : "";
}
