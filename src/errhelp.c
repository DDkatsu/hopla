// Lua のエラーを、初心者にも分かる言葉 (題名・何が起きたか・直し方) に変える
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <ctype.h>
#include "raylib.h"
#include "textfile.h"
#include "errhelp.h"
#include "apidoc.h"
#include "i18n.h"
#include "platform.h"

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
// code の中に、ことば w が (前後が名前の文字でない形で) あるか。文字列の中は見ない
static bool codeHasWord(const char *code, const char *w) {
    size_t L = strlen(w); bool inStr = false; char q = 0;
    for (const char *p = code; *p; p++) {
        if (inStr) { if (*p == '\\' && p[1]) p++; else if (*p == q) inStr = false; continue; }
        if (*p == '"' || *p == '\'') { inStr = true; q = *p; continue; }
        if (p[0] == '-' && p[1] == '-') break;   // ここから先はコメント
        if (strncmp(p, w, L) == 0 && (p == code || !(isalnum((unsigned char)p[-1]) || p[-1] == '_')) && !(isalnum((unsigned char)p[L]) || p[L] == '_')) return true;
    }
    return false;
}
// 「// 説明」のように、ほかの言語のコメントを書いた (Lua の // は割り算なので、後ろの言葉が変数として読まれる)
static bool slashComment(const char *code) {
    bool inStr = false; char q = 0;
    for (const char *p = code; *p; p++) {
        if (inStr) { if (*p == '\\' && p[1]) p++; else if (*p == q) inStr = false; continue; }
        if (*p == '"' || *p == '\'') { inStr = true; q = *p; continue; }
        if (p[0] == '-' && p[1] == '-') return false;
        if (p[0] == '/' && p[1] == '/') {
            const char *r = p + 2; while (*r == ' ' || *r == '\t') r++;
            return isalpha((unsigned char)*r) || (unsigned char)*r >= 0x80 || *r == 0;
        }
    }
    return false;
}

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
        { "++", "op_incr" }, { "===", "op_eq3" }, { "!=", "op_neq" }, { "?", "op_ternary" }, { "&&", "op_and" }, { "||", "op_or" }, { "!", "op_not" },
    };
    for (size_t i = 0; i < sizeof T_ / sizeof T_[0]; i++)
        if (strstr(c, T_[i].op)) { snprintf(op, n, "%s", T_[i].op); return T_[i].id; }
    // f(a, b,) のように、カッコを閉じる前に余ったカンマ (ほかの言語では書ける)
    for (size_t i = 0; i < w; i++) if (c[i] == ',') {
        size_t j = i + 1; while (j < w && (c[j] == ' ' || c[j] == '\t')) j++;
        if (j < w && c[j] == ')') { snprintf(op, n, "%s", ",)"); return "trailing_comma"; }
    }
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

// シーンにあるオブジェクトの名前を "\0" 区切りで集める (最後は "\0\0")。free で返す
static char *sceneObjNames(const char *rootDir) {
    char dir[2048]; snprintf(dir, sizeof dir, "%s/scenes", rootDir);
    if (!DirectoryExists(dir)) return NULL;
    FilePathList fl = LoadDirectoryFilesEx(dir, ".lua", false);
    size_t cap = 256, len = 0; char *out = malloc(cap);
    if (!out) { UnloadDirectoryFiles(fl); return NULL; }
    for (unsigned i = 0; i < fl.count; i++) {
        char *t = hopla_load_text(fl.paths[i]); if (!t) continue;
        for (const char *q = strstr(t, "name = \""); q; q = strstr(q + 1, "name = \"")) {
            const char *b0 = q + 8, *e0 = strchr(b0, '"');
            if (!e0 || e0 - b0 >= 63) continue;
            size_t L = (size_t)(e0 - b0);
            if (len + L + 2 > cap) { cap = (len + L + 2) * 2; char *nb = realloc(out, cap); if (!nb) break; out = nb; }
            memcpy(out + len, b0, L); out[len + L] = 0; len += L + 1;
        }
        UnloadFileText(t);
    }
    UnloadDirectoryFiles(fl);
    out[len] = 0;
    if (len == 0) { free(out); return NULL; }
    return out;
}
static bool hasName(const char *names, const char *s, int n) {
    for (const char *p = names; *p; p += strlen(p) + 1) if ((int)strlen(p) == n && memcmp(p, s, n) == 0) return true;
    return false;
}
static int editDist(const char *a, const char *b) {
    int la = (int)strlen(a), lb = (int)strlen(b);
    if (la > 62 || lb > 62) return 99;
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
static const char *closestName(const char *names, const char *s) {
    const char *best = NULL; int bd = 99;
    for (const char *p = names; *p; p += strlen(p) + 1) { int d = editDist(p, s); if (d < bd) { bd = d; best = p; } }
    int lim = (int)strlen(s) / 3; if (lim < 1) lim = 1;
    return bd <= lim ? best : NULL;
}

// if a < b then のような行から、< > <= >= で比べている名前 (数そのものや文字列は除く) を「a・b」の形で集める
static bool compareOperands(const char *code, char *out, size_t n) {
    char t[256]; snprintf(t, sizeof t, "%s", code);
    // 文字列とコメントは空白にしておく
    char q = 0;
    for (int i = 0; t[i]; i++) {
        if (q) { if (t[i] == '\\' && t[i + 1]) { t[i] = ' '; t[++i] = ' '; } else if (t[i] == q) { q = 0; t[i] = ' '; } else t[i] = ' '; continue; }
        if (t[i] == '-' && t[i + 1] == '-') { t[i] = 0; break; }
        if (t[i] == '"' || t[i] == '\'') { q = t[i]; t[i] = ' '; }
    }
    char names[3][64]; int cnt = 0;
    #define IDC(c) (isalnum((unsigned char)(c)) || (c) == '_' || (c) == '.' || (unsigned char)(c) >= 0x80)
    for (int i = 0; t[i] && cnt < 3; i++) {
        if (t[i] != '<' && t[i] != '>') continue;
        if (t[i + 1] == t[i]) { i++; continue; }   // << >> は比べるのではない
        int opEnd = i + (t[i + 1] == '=' ? 2 : 1);
        for (int side = 0; side < 2 && cnt < 3; side++) {
            int a, b;
            if (side == 0) { b = i; while (b > 0 && t[b - 1] == ' ') b--; a = b; while (a > 0 && IDC(t[a - 1])) a--; }
            else { a = opEnd; while (t[a] == ' ') a++; b = a; while (t[b] && IDC(t[b])) b++; }
            if (b <= a || b - a >= 63) continue;
            if (isdigit((unsigned char)t[a]) || t[a] == '.') continue;   // 数そのもの
            int c2 = b; while (t[c2] == ' ') c2++;
            if (side == 1 && t[c2] == '(') continue;   // 呼び出しの結果は名前が分からない
            char w[64]; memcpy(w, t + a, b - a); w[b - a] = 0;
            if (!strcmp(w, "nil") || !strcmp(w, "true") || !strcmp(w, "false") || !strcmp(w, "and") || !strcmp(w, "or") || !strcmp(w, "not") || !strcmp(w, "if") || !strcmp(w, "then")) continue;
            bool dup = false; for (int k = 0; k < cnt; k++) if (!strcmp(names[k], w)) dup = true;
            if (!dup) snprintf(names[cnt++], 64, "%s", w);
        }
        i = opEnd - 1;
    }
    #undef IDC
    if (!cnt) return false;
    out[0] = 0;
    for (int k = 0; k < cnt; k++) {
        size_t L = strlen(out);
        snprintf(out + L, n - L, "%s%s", k ? "\xE3\x83\xBB" : "", names[k]);   // ・ でつなぐ
    }
    return true;
}

// traceback の一番上が「[C]: in function 'error'」(か assert) で、そのすぐ下がスクリプトの行なら、
// スクリプトが自分で error を呼んで止めた (エンジンの命令が error を呼んだ時は、すぐ下が hopla:… になる)
static bool calledErrorFromUser(const char *msg) {
    const char *tb = strstr(msg, "stack traceback:");
    if (!tb) return false;
    const char *p = strchr(tb, '\n');
    if (!p) return false;
    p++; while (*p == '\t' || *p == ' ') p++;
    if (strncmp(p, "[C]: in function 'error'", 24) != 0 && strncmp(p, "[C]: in function 'assert'", 25) != 0) return false;
    p = strchr(p, '\n');
    if (!p) return false;
    p++; while (*p == '\t' || *p == ' ') p++;
    char f[256]; int ln = 0;
    return splitLoc(p, f, sizeof f, &ln) && userFile(f);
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
        if (FileExists(path)) loaded = hopla_load_text(path);
        srcText = loaded;
    }
    if (srcText && e->line > 0) lineOf(srcText, e->line, e->code, sizeof e->code);

    const char *m = body;
    char nm[64] = "";
    #define ID(x) snprintf(e->id, sizeof e->id, "%s", x)
    #define HAS(x) (strstr(m, x) != NULL)
    char wide[8];
    if (HAS(T("ループが終わらず、ゲームが止まっています")) || HAS("loop never ends")) ID("endless_loop");
    else if (e->code[0] && findWide(e->code, wide, sizeof wide) && (HAS("unexpected symbol") || HAS("expected near") || HAS("malformed"))) {
        ID("fullwidth");
        if (strcmp(wide, "\xE3\x80\x80") == 0) snprintf(e->name, sizeof e->name, "%s", T("全角スペース"));
        else snprintf(e->name, sizeof e->name, "%s", wide);
    }
    else if (HAS("near '<\\") && (HAS("unexpected symbol") || HAS("expected"))) ID("fullwidth");
    else if (e->code[0] && otherLangOp(m, e->code, nm, sizeof nm)) { ID(otherLangOp(m, e->code, nm, sizeof nm)); snprintf(e->name, sizeof e->name, "%s", nm); }
    else if (e->code[0] && codeHasWord(e->code, "elif") && (HAS("syntax error") || HAS("expected near") || HAS("unexpected symbol"))) ID("elif");   // Python の elif
    else if (e->code[0] && slashComment(e->code) && (HAS("attempt to perform arithmetic") || HAS("unexpected symbol") || HAS("syntax error") || HAS("expected near"))) ID("slash_comment");   // // で書いたコメント
    else if (HAS("unexpected symbol near '['")) ID("square_list");   // [1, 2] のような、ほかの言語のリスト
    else if (HAS("'end' expected near") && !HAS("(to close") && e->code[0] && codeHasWord(e->code, "return") && !codeHasWord(e->code, "if")) ID("return_last");   // return のあとに文を書いた
    else if (HAS("table index is nil")) ID("index_key_nil");
    else if (HAS("table index is NaN")) ID("index_nan");   // grid[x / 0] など、0/0 になった数を鍵にした
    else if (HAS("attempt to divide by zero") || HAS("attempt to perform 'n%%0'")) ID("div_zero");
    else if (HAS("attempt to call a nil value")) {
        if (quoted(m, "(global", nm, sizeof nm)) { ID("call_nil_global"); snprintf(e->name, sizeof e->name, "%s", nm); }
        else if (quoted(m, "(method", nm, sizeof nm) || quoted(m, "(field", nm, sizeof nm)) { ID("call_nil_field"); snprintf(e->name, sizeof e->name, "%s", nm); }
        else ID("call_nil");
    }
    // for i = 1 to 10 do / for (i = 0; i < 10; i++) / for i = 1..10 / for i in 10 など、ほかの言語の for の書き方
    else if (e->code[0] && codeHasWord(e->code, "for") &&
             (HAS("',' expected near 'to'") || HAS("',' expected near ';'") || HAS("'=' or 'in' expected") ||
              HAS("<name> expected near '('") || (HAS("malformed number near") && HAS("..")) ||
              HAS("attempt to call a number value (for iterator"))) ID("for_syntax");
    else if (HAS("attempt to call a table value (for iterator")) ID("for_table");   // for _, o in find_all("…") do (ipairs を忘れた)
    // for _, o in ipairs(enemies) do の enemies が nil (作り忘れ・名前ちがい)。pairs は「bad argument #1 to 'for iterator'」、
    // ipairs は場所のない「attempt to index a nil value」と traceback の「in for iterator」になる
    else if ((HAS("to 'for iterator'") && (HAS("got nil") || HAS("got no value"))) ||
             (strcmp(m, "attempt to index a nil value") == 0 && strstr(msg, "in for iterator"))) ID("for_nil");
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
    // "score: " + 3 のように、数にならない文字で計算した時 (Lua 5.4 の文字の計算の言い方)
    else if (HAS("attempt to add a 'string'") || HAS("attempt to add a 'number' with a 'string'")) ID("plus_string");
    else if ((HAS("attempt to sub") || HAS("attempt to mul") || HAS("attempt to div") || HAS("attempt to mod") || HAS("attempt to pow") || HAS("attempt to unm") || HAS("attempt to idiv"))
             && HAS("'string'")) ID("arith_string");
    else if (HAS("attempt to perform arithmetic")) ID("arith_other");
    else if (HAS("attempt to concatenate")) { if (quoted(m, "(", nm, sizeof nm)) snprintf(e->name, sizeof e->name, "%s", nm); ID("concat"); }
    else if (HAS("attempt to compare") && HAS("nil") && e->code[0] && compareOperands(e->code, e->name, sizeof e->name)) ID("compare_nil");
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
    else if (HAS("unfinished long string") || HAS("unfinished long comment")) ID("unfinished_long");
    else if (HAS("invalid escape sequence")) ID("bad_escape");   // "C:\Users\..." のような Windows の場所
    else if (HAS("break outside loop") || HAS("break outside a loop")) ID("break_outside");
    else if (HAS("too many local variables")) ID("too_many_locals");
    else if (HAS("attempt to assign to const variable")) { if (quoted(m, "variable ", nm, sizeof nm)) snprintf(e->name, sizeof e->name, "%s", nm); ID("const_assign"); }
    else if (HAS("invalid value (") && HAS("in table for 'concat'")) {   // table.concat の中に表や nil がある
        const char *q = strstr(m, "invalid value (") + 15; size_t n = 0;
        while (q[n] && q[n] != ')' && n + 1 < sizeof e->name) n++;
        snprintf(e->name, sizeof e->name, "%.*s", (int)n, q);
        ID("concat_list");
    }
    else if (HAS("invalid order function for sorting")) ID("sort_order");   // table.sort の比べる関数が <= など
    else if (HAS("')' expected")) ID("paren_missing");
    else if (HAS("'}' expected")) ID("brace_missing");
    else if (HAS("'=' expected")) ID("eq_expected");
    else if (HAS("function arguments expected")) ID("func_args");
    else if (HAS("<name> expected")) ID("name_expected");
    else if (HAS("malformed number")) ID("malformed_number");
    else if (HAS("unexpected symbol") || HAS("syntax error near")) ID("unexpected_symbol");
    else if (HAS("stack overflow")) ID("stack_overflow");
    else if (HAS("bad argument") && HAS("'random'") && HAS("interval is empty")) ID("random_empty");   // random(10, 1)
    else if (HAS("number has no integer representation")) ID("no_int");   // 整数が要る所に 1.5 など
    else if (HAS("wrong number of arguments to 'insert'")) ID("insert_args");   // table.insert(t, a, b) など
    else if (HAS("bad argument") && HAS("position out of bounds")) { if (quoted(m, " to ", nm, sizeof nm)) snprintf(e->name, sizeof e->name, "%s", nm); ID("pos_bounds"); }   // table.insert(t, 10, v) で 10 が長さ+1 より大きい
    else if (HAS("bad argument")) {
        if (quoted(m, " to ", nm, sizeof nm)) snprintf(e->name, sizeof e->name, "%s", nm);
        if (HAS("got nil") || HAS("got no value") || HAS("(value expected)")) ID("bad_arg_nil");   // tostring() のように何も渡していない時も
        else if (HAS("out of range")) ID("bad_arg_range");   // utf8.char(-1)・select(-5, …)・tonumber("12", 99) など、種類は合っていて大きさが外
        else ID("bad_arg");
    }
    else if ((HAS("'for' limit") || HAS("'for' initial value")) && HAS("got table")) ID("for_count");   // for i = 1, find_all("…") do (# を忘れた)
    else if (HAS("'for' initial value") || HAS("'for' limit") || HAS("'for' step")) ID("for_number");
    else if (strstr(msg, "hopla:") == msg || (file[0] && !userFile(file))) ID("engine");
    // 上のどれにも当てはまらない Lua の書き方のエラー (「<name> or '...' expected」など) を、ゲームの命令のせいにしない
    else if (HAS(" expected near ") || HAS(" expected (to close")) ID("unexpected_symbol");
    else if (calledErrorFromUser(msg)) ID("user_error");   // スクリプトに書いた error("…") / assert(…) で止めた
    else ID("engine");   // エンジンが出す、もともと分かりやすいメッセージ
    // obj:remove() のように、ふつうの命令をオブジェクトの : で呼んだ時 (remove(obj) と書く)
    if (strcmp(e->id, "call_nil_field") == 0 && strstr(e->message, "(method '") && e->name[0]) {
        const ApiDoc *d = api_find(e->name, (int)strlen(e->name));
        if (d && d->cat != AC_FIELD && d->cat != AC_EVENT && d->cat != AC_LUA && strchr(d->sig, '(')) ID("method_global");
    }
    // find("名前") の結果が nil だった時は、見つからなかった名前を出す
    if ((strcmp(e->id, "index_nil") == 0 || strcmp(e->id, "index_nil_result") == 0 || strcmp(e->id, "call_nil_field") == 0) && strstr(e->code, "find(\"")) {
        // 1行に find がいくつかある時は、シーンに無い名前のほうを出す。近い名前があれば「もしかして」も
        char *names = rootDir ? sceneObjNames(rootDir) : NULL;
        const char *pick = NULL, *pickEnd = NULL;
        for (const char *p = strstr(e->code, "find(\""); p; p = strstr(p + 1, "find(\"")) {
            if (p > e->code && (isalnum((unsigned char)p[-1]) || p[-1] == '_' || p[-1] == '.' || p[-1] == ':')) continue;
            const char *b0 = p + 6, *q = strchr(b0, '"');
            if (!q || q == b0 || (size_t)(q - b0) >= sizeof e->name) continue;
            if (!pick) { pick = b0; pickEnd = q; }
            if (names && !hasName(names, b0, (int)(q - b0))) { pick = b0; pickEnd = q; break; }
        }
        // obj:jump() のように find は見つかっていて関数が無いだけの時は、find のせいにしない
        if (pick && strcmp(e->id, "call_nil_field") == 0 && names && hasName(names, pick, (int)(pickEnd - pick))) pick = NULL;
        if (pick) {
            snprintf(e->name, sizeof e->name, "%.*s", (int)(pickEnd - pick), pick);
            ID("find_nil");
            if (names && !hasName(names, pick, (int)(pickEnd - pick))) {
                const char *s = closestName(names, e->name);
                if (s) snprintf(e->suggest, sizeof e->suggest, "%s", s);
            }
        }
        free(names);
    }
    // local f = function() … f() … end のように、自分の中で自分を呼んだ時。local の名前は = の右が終わってから
    // 使えるので、中の f はまだ global の f (= nil) になる。local function f() と書けば中でも使える
    if (strcmp(e->id, "call_nil_global") == 0 && e->name[0] && srcText && e->line > 0) {
        char want[96], ln[256];
        snprintf(want, sizeof want, "local %s", e->name);
        for (int L = e->line; L >= 1 && L >= e->line - 300; L--) {
            lineOf(srcText, L, ln, sizeof ln);
            const char *p = strstr(ln, want);
            if (!p || (p > ln && (isalnum((unsigned char)p[-1]) || p[-1] == '_'))) continue;
            const char *q = p + strlen(want);
            while (*q == ' ' || *q == '\t') q++;
            if (*q != '=' || q[1] == '=') continue;
            q++; while (*q == ' ' || *q == '\t') q++;
            if (strncmp(q, "function", 8) == 0 && !(isalnum((unsigned char)q[8]) || q[8] == '_')) { ID("local_fn_self"); e->suggest[0] = 0; }
            break;
        }
    }
    // local c = find("名前") … c.x = 1 のように、前の行で find した変数が nil だった時も、その名前を出す
    if (strcmp(e->id, "index_nil") == 0 && e->name[0] && srcText && e->line > 1) {
        int vl = (int)strlen(e->name);
        char ln[256];
        for (int L = e->line - 1; L >= 1 && L >= e->line - 300; L--) {
            lineOf(srcText, L, ln, sizeof ln);
            const char *hit = NULL;
            bool isLocal = strstr(e->message, "(local '") != NULL;
            for (const char *p = strstr(ln, e->name); p; p = strstr(p + 1, e->name)) {
                if (p > ln && (isalnum((unsigned char)p[-1]) || p[-1] == '_')) continue;
                const char *q = p + vl; while (*q == ' ' || *q == '\t') q++;
                if (*q != '=' || q[1] == '=') continue;
                hit = q + 1; break;
            }
            if (!hit) { if (isLocal && strstr(ln, "function")) break; continue; }   // local は自分の関数の中だけ探す
            while (*hit == ' ' || *hit == '\t') hit++;
            if (strncmp(hit, "find(\"", 6) == 0) {   // いちばん近い代入が find("…") の時だけ
                const char *b0 = hit + 6, *q = strchr(b0, '"');
                if (q && q > b0 && (size_t)(q - b0) < sizeof e->name && (q[1] == ')')) {
                    char nm2[64]; snprintf(nm2, sizeof nm2, "%.*s", (int)(q - b0), b0);
                    snprintf(e->name, sizeof e->name, "%s", nm2);
                    ID("find_nil");
                    char *names = rootDir ? sceneObjNames(rootDir) : NULL;
                    if (names && !hasName(names, nm2, (int)strlen(nm2))) { const char *sg = closestName(names, nm2); if (sg) snprintf(e->suggest, sizeof e->suggest, "%s", sg); }
                    free(names);
                }
            }
            break;
        }
    }
    #undef ID
    #undef HAS

    // つづり間違いの候補。ほかの言語の名前 (this・len・console.log・t.push など) は、似た綴りではなく Lua の書き方を出す
    if (e->name[0] && (strcmp(e->id, "call_nil_global") == 0 || strcmp(e->id, "index_nil") == 0 || strcmp(e->id, "arith_nil") == 0 || strcmp(e->id, "call_nil_field") == 0)) {
        bool isField = strstr(e->message, "(field '") || strstr(e->message, "(method '");
        static const struct { const char *name, *lua; bool field; } FOREIGN[] = {
            { "this", "self", false }, { "len", "#list", false }, { "str", "tostring(x)", false }, { "int", "math.floor(x)", false },
            { "float", "tonumber(x)", false }, { "parseInt", "tonumber(s)", false }, { "parseFloat", "tonumber(s)", false },
            { "console", "print(x)", false }, { "echo", "print(x)", false }, { "puts", "print(x)", false }, { "alert", "print(x)", false },
            { "printf", "print(string.format(\"%d\", n))", false }, { "Math", "math", false }, { "abs", "math.abs(x)", false },
            { "floor", "math.floor(x)", false }, { "ceil", "math.ceil(x)", false }, { "sqrt", "math.sqrt(x)", false },
            { "range", "for i = 1, 10 do", false }, { "sleep", "after(1, function() ... end)", false },
            { "wait", "after(1, function() ... end)", false }, { "delay", "after(1, function() ... end)", false },
            { "setTimeout", "after(1, function() ... end)", false }, { "setInterval", "every(1, function() ... end)", false },
            { "randint", "random(1, 6)", false }, { "randrange", "random(1, 6)", false },
            { "max", "math.max(a, b)", false }, { "min", "math.min(a, b)", false }, { "round", "math.floor(x + 0.5)", false },
            { "push", "table.insert(list, v)", true }, { "append", "table.insert(list, v)", true },
            { "pop", "table.remove(list)", true }, { "length", "#list", true },
            { "toUpperCase", "s:upper()", true }, { "toLowerCase", "s:lower()", true }, { "toString", "tostring(x)", true },
            { "join", "table.concat(list, \", \")", true }, { "indexOf", "s:find(\"abc\", 1, true)", true },
            { "substring", "s:sub(i, j)", true }, { "charAt", "s:sub(i, i)", true }, { "trim", "s:match(\"^%s*(.-)%s*$\")", true },
        };
        bool done = false;
        for (size_t i = 0; i < sizeof FOREIGN / sizeof FOREIGN[0]; i++)
            if (FOREIGN[i].field == isField && strcmp(e->name, FOREIGN[i].name) == 0) { snprintf(e->suggest, sizeof e->suggest, "%s", FOREIGN[i].lua); done = true; break; }
        if (!done) {
            const char *s = api_similar_in(e->name, srcText);
            if (s) snprintf(e->suggest, sizeof e->suggest, "%s", s);
        }
    }
    if (loaded) UnloadFileText(loaded);
}

// {name} {suggest} {arg} を置きかえる ({arg} は「bad argument #2」の 2。無ければ ?)
static void fill(const char *tmpl, const ErrInfo *e, char *out, size_t n) {
    size_t w = 0;
    char arg[16] = "?";
    const char *hp = strstr(e->message, "bad argument #");
    if (hp) { int k = atoi(hp + 14); if (k > 0) snprintf(arg, sizeof arg, "%d", k); }
    for (const char *p = tmpl; *p && w + 1 < n; ) {
        const char *rep = NULL; size_t skip = 0;
        if (strncmp(p, "{name}", 6) == 0) { rep = e->name; skip = 6; }
        else if (strncmp(p, "{suggest}", 9) == 0) { rep = e->suggest; skip = 9; }
        else if (strncmp(p, "{arg}", 5) == 0) { rep = arg; skip = 5; }
        if (rep) { size_t L = strlen(rep); if (w + L >= n) L = n - 1 - w; memcpy(out + w, rep, L); w += L; p += skip; }
        else out[w++] = *p++;
    }
    out[w] = 0;
}

// 命令の名前から書き方 (例: text(s, x, y, size, color, outline)) を探す。命令でなければ NULL
static const char *apiSig(const char *name, int len) {
    if (len <= 0) return NULL;
    const ApiDoc *d = api_find(name, len);
    if (!d || d->cat == AC_FIELD || d->cat == AC_EVENT || !strchr(d->sig, '(')) return NULL;
    return d->sig;
}

void err_text(const ErrInfo *e, int part, char *out, size_t n) {
    const char *t = TE(e->id, part);
    if (part == 2 && (strcmp(e->id, "engine") == 0 || strcmp(e->id, "user_error") == 0)) { snprintf(out, n, "%s", e->message); return; }
    if (part == 3) {
        // 命令に渡す値がおかしい時は、その命令の書き方も出す
        const char *sig = NULL; char nm[64] = "";
        if (strcmp(e->id, "bad_arg") == 0 || strcmp(e->id, "bad_arg_nil") == 0 || strcmp(e->id, "bad_arg_range") == 0 || strcmp(e->id, "method_global") == 0) { sig = apiSig(e->name, (int)strlen(e->name)); snprintf(nm, sizeof nm, "%s", e->name); }
        else if (strcmp(e->id, "engine") == 0) {   // 「tween の2番目には…」のように命令の名前で始まるメッセージ
            int L = 0; while (L < 63 && (isalnum((unsigned char)e->message[L]) || e->message[L] == '_')) L++;
            if (L > 0 && (e->message[L] == ' ' || e->message[L] == '(')) { sig = apiSig(e->message, L); snprintf(nm, sizeof nm, "%.*s", L, e->message); }
        }
        if (sig) {
            char a[600] = "";
            if (strcmp(e->id, "engine") == 0) snprintf(a, sizeof a, T("「命令の一覧」で %s の書き方を確かめてください。"), nm);
            else fill(t, e, a, sizeof a);
            snprintf(out, n, "%s %s", a, TextFormat(T("書き方: %s"), sig));
            return;
        }
    }
    // 画像や音と関係ないエンジンのエラー (色・シーン・値など) には、画像の場所の案内を出さない
    if (part == 3 && strcmp(e->id, "engine") == 0) {
        static const char *const fileHints[] = { ".png", ".jpg", ".jpeg", ".wav", ".ogg", ".mp3", ".obj", ".glb", ".gltf", ".txt", "images/", "sounds/", "maps/", "models/", NULL };
        bool fileErr = false;
        for (int i = 0; fileHints[i]; i++) if (strstr(e->message, fileHints[i])) fileErr = true;
        if (!fileErr) { snprintf(out, n, "%s", T("メッセージを読んで、書いた名前や値を確かめてください。")); return; }
    }
    fill(t, e, out, n);
}

void err_suggest_text(const ErrInfo *e, char *out, size_t n) {
    out[0] = 0;
    if (!e->suggest[0]) return;
    fill(T("もしかして「{suggest}」のことですか?"), e, out, n);
}
