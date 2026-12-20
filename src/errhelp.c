// Lua のエラーを、初心者にも分かる言葉 (題名・何が起きたか・直し方) に変える
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <ctype.h>
#include "raylib.h"
#include "errhelp.h"
#include "apidoc.h"
#include "i18n.h"

// s の中の 'xxx' を取り出す (pat の後ろにある最初のもの)
static bool quoted(const char *s, const char *pat, char *out, size_t n) {
    const char *p = strstr(s, pat);
    if (!p) return false;
    p += strlen(pat);
    const char *q = strchr(p, '\'');
    if (!q) return false;
    const char *e = strchr(q + 1, '\'');
    if (!e) return false;
    size_t len = (size_t)(e - q - 1);
    if (len >= n) len = n - 1;
    memcpy(out, q + 1, len); out[len] = 0;
    return true;
}

// "scripts/a.lua:12: ..." の場所を取り出す。成功したら本文の始まりを返す
static const char *splitLoc(const char *s, char *file, size_t fn, int *line) {
    const char *c = s;
    while (*c && *c != '\n') {
        if (*c == ':' && isdigit((unsigned char)c[1])) {
            const char *d = c + 1; int ln = 0;
            while (isdigit((unsigned char)*d)) ln = ln * 10 + (*d++ - '0');
            if (*d == ':') {
                size_t len = (size_t)(c - s); if (len >= fn) len = fn - 1;
                memcpy(file, s, len); file[len] = 0;
                *line = ln;
                d++; while (*d == ' ') d++;
                return d;
            }
        }
        c++;
    }
    return NULL;
}

static bool userFile(const char *f) {
    return f[0] && strcmp(f, "hopla") != 0 && strncmp(f, "[", 1) != 0 && strcmp(f, "=hopla") != 0;
}

// 行の中の、文字列とコメントの外にある全角文字を探す
static bool findWide(const char *s, char *out, size_t n) {
    bool inStr = false; char q = 0;
    for (int i = 0; s[i]; i++) {
        unsigned char c = (unsigned char)s[i];
        if (!inStr && s[i] == '-' && s[i + 1] == '-') return false;
        if (!inStr && (s[i] == '"' || s[i] == '\'')) { inStr = true; q = s[i]; continue; }
        if (inStr) { if (s[i] == '\\' && s[i + 1]) i++; else if (s[i] == q) inStr = false; continue; }
        if (c >= 0x80) {
            int sz = 0; GetCodepointNext(s + i, &sz); if (sz < 1) sz = 1;
            if ((size_t)sz >= n) sz = (int)n - 1;
            memcpy(out, s + i, sz); out[sz] = 0;
            return true;
        }
    }
    return false;
}

// ほかの言語 (C・JavaScript・Python など) の書き方で、Lua に無い演算子を探す。
// 見つかったら説明の種類を返し、op にその記号を入れる
static const char *otherLangOp(const char *msg, const char *code, char *op, size_t n) {
    bool syntax = strstr(msg, "syntax error near") || strstr(msg, "unexpected symbol near") || strstr(msg, "expected near");
    if (!syntax) return NULL;
    // 文字列とコメントを除いた行で探す
    char c[512]; size_t w = 0; bool inStr = false; char q = 0;
    for (int i = 0; code[i] && w + 1 < sizeof c; i++) {
        if (!inStr && code[i] == '-' && code[i + 1] == '-') break;
        if (!inStr && (code[i] == '"' || code[i] == '\'')) { inStr = true; q = code[i]; continue; }
        if (inStr) { if (code[i] == '\\' && code[i + 1]) i++; else if (code[i] == q) inStr = false; continue; }
        c[w++] = code[i];
    }
    c[w] = 0;
    static const struct { const char *op, *id; } T_[] = {
        { "+=", "op_assign" }, { "-=", "op_assign" }, { "*=", "op_assign" }, { "/=", "op_assign" },
        { "++", "op_incr" }, { "!=", "op_neq" }, { "&&", "op_and" }, { "||", "op_or" }, { "!", "op_not" },
    };
    for (size_t i = 0; i < sizeof T_ / sizeof T_[0]; i++)
        if (strstr(c, T_[i].op)) { snprintf(op, n, "%s", T_[i].op); return T_[i].id; }
    // { } でかこむ書き方 (function f() { や if a then { / } など)。Lua の表 { } とまちがえないよう、行の終わりの { と } だけの行を見る
    size_t e = w; while (e > 0 && (c[e - 1] == ' ' || c[e - 1] == '\t' || c[e - 1] == '\r')) e--;
    size_t b = 0; while (b < e && (c[b] == ' ' || c[b] == '\t')) b++;
    if (strstr(msg, "'{'") || strstr(msg, "'}'")) {
        if ((e > 0 && c[e - 1] == '{' && !strchr(c + b, '=')) || (e > b && c[b] == '}')) { snprintf(op, n, "%s", "{ }"); return "op_brace"; }
    }
    return NULL;
}

static void analyze(const char *msg, const char *rootDir, const char *srcText, ErrInfo *e);
void err_analyze(const char *msg, const char *rootDir, ErrInfo *e) { analyze(msg, rootDir, NULL, e); }
void err_analyze_text(const char *msg, const char *srcText, ErrInfo *e) { analyze(msg, NULL, srcText, e); }

static void lineOf(const char *t, int line, char *out, size_t n) {
    const char *p = t; int ln = 1;
    while (*p && ln < line) { if (*p == '\n') ln++; p++; }
    const char *q = p; while (*q && *q != '\n' && *q != '\r') q++;
    size_t len = (size_t)(q - p); if (len >= n) len = n - 1;
    memcpy(out, p, len); out[len] = 0;
}

static void analyze(const char *msg, const char *rootDir, const char *srcText, ErrInfo *e) {
    memset(e, 0, sizeof *e);
    if (!msg) msg = "";
    // 1行目 (traceback の前) が本文
    const char *nl = strchr(msg, '\n');
    size_t l1 = nl ? (size_t)(nl - msg) : strlen(msg);
    if (l1 >= sizeof e->raw) l1 = sizeof e->raw - 1;
    memcpy(e->raw, msg, l1); e->raw[l1] = 0;

    char file[256] = ""; int line = 0;
    const char *body = splitLoc(e->raw, file, sizeof file, &line);
    if (!body) body = e->raw;
    if (userFile(file)) { snprintf(e->file, sizeof e->file, "%s", file); e->line = line; }
    else {
        // エンジンの中で起きた時は、traceback からスクリプトの場所を探す
        const char *p = nl;
        while (p && *p) {
            p++;
            while (*p == '\t' || *p == ' ') p++;
            char f2[256]; int ln2 = 0;
            if (splitLoc(p, f2, sizeof f2, &ln2) && userFile(f2)) { snprintf(e->file, sizeof e->file, "%s", f2); e->line = ln2; break; }
            p = strchr(p, '\n');
        }
    }
    snprintf(e->message, sizeof e->message, "%s", body);

    // その行のコード
    char *loaded = NULL;
    if (!srcText && e->file[0] && rootDir) {
        char path[2048]; snprintf(path, sizeof path, "%s/%s", rootDir, e->file);
        if (FileExists(path)) loaded = LoadFileText(path);
        srcText = loaded;
    }
    if (srcText && e->line > 0) lineOf(srcText, e->line, e->code, sizeof e->code);

    const char *m = body;
    char nm[64] = "";
    #define ID(x) snprintf(e->id, sizeof e->id, "%s", x)
    #define HAS(x) (strstr(m, x) != NULL)
    char wide[8];
    if (e->code[0] && findWide(e->code, wide, sizeof wide) && (HAS("unexpected symbol") || HAS("expected near") || HAS("malformed"))) {
        ID("fullwidth");
        if (strcmp(wide, "\xE3\x80\x80") == 0) snprintf(e->name, sizeof e->name, "%s", T("全角スペース"));
        else snprintf(e->name, sizeof e->name, "%s", wide);
    }
    else if (HAS("near '<\\") && (HAS("unexpected symbol") || HAS("expected"))) ID("fullwidth");
    else if (e->code[0] && otherLangOp(m, e->code, nm, sizeof nm)) { ID(otherLangOp(m, e->code, nm, sizeof nm)); snprintf(e->name, sizeof e->name, "%s", nm); }
    else if (HAS("table index is nil")) ID("index_key_nil");
    else if (HAS("attempt to divide by zero") || HAS("attempt to perform 'n%%0'")) ID("div_zero");
    else if (HAS("attempt to call a nil value")) {
        if (quoted(m, "(global", nm, sizeof nm)) { ID("call_nil_global"); snprintf(e->name, sizeof e->name, "%s", nm); }
        else if (quoted(m, "(method", nm, sizeof nm) || quoted(m, "(field", nm, sizeof nm)) { ID("call_nil_field"); snprintf(e->name, sizeof e->name, "%s", nm); }
        else ID("call_nil");
    }
    else if (HAS("attempt to call a")) ID("call_value");
    else if (HAS("attempt to index a nil value")) {
        if (quoted(m, "(global", nm, sizeof nm) || quoted(m, "(local", nm, sizeof nm) || quoted(m, "(field", nm, sizeof nm) || quoted(m, "(upvalue", nm, sizeof nm)) snprintf(e->name, sizeof e->name, "%s", nm);
        ID(e->name[0] ? "index_nil" : "index_nil_result");
    }
    else if (HAS("attempt to index a")) ID("index_value");
    else if (HAS("attempt to perform arithmetic on a nil value")) {
        if (quoted(m, "(", nm, sizeof nm)) snprintf(e->name, sizeof e->name, "%s", nm);
        ID("arith_nil");
    }
    else if (HAS("attempt to perform arithmetic on a string value")) ID("arith_string");
    else if (HAS("attempt to perform arithmetic")) ID("arith_other");
    else if (HAS("attempt to concatenate")) { if (quoted(m, "(", nm, sizeof nm)) snprintf(e->name, sizeof e->name, "%s", nm); ID("concat"); }
    else if (HAS("attempt to compare")) ID("compare");
    else if (HAS("attempt to get length")) ID("length");
    else if (HAS("'end' expected") && srcText && strstr(srcText, "else if ")) ID("else_if");   // else if と2語に分けると end が1つ足りなくなる
    else if (HAS("'end' expected")) {
        const char *p = strstr(m, "at line ");
        if (p) snprintf(e->name, sizeof e->name, "%d", atoi(p + 8));
        ID(p ? "end_missing_at" : "end_missing");
    }
    else if (HAS("<eof> expected near 'end'")) ID("end_extra");
    else if (HAS("<eof> expected")) ID("eof_expected");
    else if (HAS("'then' expected near '='")) ID("then_eq");
    else if (HAS("'then' expected")) ID("then_missing");
    else if (HAS("'do' expected")) ID("do_missing");
    else if (HAS("unfinished string")) ID("unfinished_string");
    else if (HAS("')' expected")) ID("paren_missing");
    else if (HAS("'}' expected")) ID("brace_missing");
    else if (HAS("'=' expected")) ID("eq_expected");
    else if (HAS("function arguments expected")) ID("func_args");
    else if (HAS("<name> expected")) ID("name_expected");
    else if (HAS("malformed number")) ID("malformed_number");
    else if (HAS("unexpected symbol")) ID("unexpected_symbol");
    else if (HAS("stack overflow")) ID("stack_overflow");
    else if (HAS("bad argument")) {
        if (quoted(m, " to ", nm, sizeof nm)) snprintf(e->name, sizeof e->name, "%s", nm);
        ID(HAS("got nil") || HAS("got no value") ? "bad_arg_nil" : "bad_arg");
    }
    else if (HAS("'for' initial value") || HAS("'for' limit") || HAS("'for' step")) ID("for_number");
    else if (strstr(msg, "hopla:") == msg || (file[0] && !userFile(file))) ID("engine");
    else ID("engine");   // エンジンが出す、もともと分かりやすいメッセージ
    // find("名前") の結果が nil だった時は、見つからなかった名前を出す
    if ((strcmp(e->id, "index_nil") == 0 || strcmp(e->id, "index_nil_result") == 0 || strcmp(e->id, "call_nil_field") == 0) && strstr(e->code, "find(\"")) {
        const char *p = strstr(e->code, "find(\"") + 6;
        const char *q = strchr(p, '"');
        if (q && q > p && (size_t)(q - p) < sizeof e->name) {
            snprintf(e->name, sizeof e->name, "%.*s", (int)(q - p), p);
            ID("find_nil");
        }
    }
    #undef ID
    #undef HAS

    // つづり間違いの候補
    if (e->name[0] && (strcmp(e->id, "call_nil_global") == 0 || strcmp(e->id, "index_nil") == 0 || strcmp(e->id, "arith_nil") == 0 || strcmp(e->id, "call_nil_field") == 0)) {
        const char *s = api_similar_in(e->name, srcText);
        if (s) snprintf(e->suggest, sizeof e->suggest, "%s", s);
    }
    if (loaded) UnloadFileText(loaded);
}

// {name} {suggest} {line} を置きかえる
static void fill(const char *tmpl, const ErrInfo *e, char *out, size_t n) {
    size_t w = 0;
    for (const char *p = tmpl; *p && w + 1 < n; ) {
        const char *rep = NULL; size_t skip = 0;
        if (strncmp(p, "{name}", 6) == 0) { rep = e->name; skip = 6; }
        else if (strncmp(p, "{suggest}", 9) == 0) { rep = e->suggest; skip = 9; }
        if (rep) { size_t L = strlen(rep); if (w + L >= n) L = n - 1 - w; memcpy(out + w, rep, L); w += L; p += skip; }
        else out[w++] = *p++;
    }
    out[w] = 0;
}

void err_text(const ErrInfo *e, int part, char *out, size_t n) {
    const char *t = TE(e->id, part);
    if (part == 2 && strcmp(e->id, "engine") == 0) { snprintf(out, n, "%s", e->message); return; }
    fill(t, e, out, n);
}

void err_suggest_text(const ErrInfo *e, char *out, size_t n) {
    out[0] = 0;
    if (!e->suggest[0]) return;
    fill(T("もしかして「{suggest}」のことですか?"), e, out, n);
}
