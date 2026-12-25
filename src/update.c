// 新しい版のお知らせ。エディタの起動時に 1 日 1 回だけ、GitHub の Release の一覧を見に行く。
//   releases/latest は pre-release (β版) を返さず、β版しか無い間は 404 になって何も知らせられなかったので、
//   一覧 (新しい順) から「下書きでない・使っている版に合う」いちばん新しい版を選ぶ。
//   正式版を使っている人には β版を知らせない。β版を使っている人には β版も正式版も知らせる。
//   Windows: WinHTTP (別スレッド)。Linux など: curl コマンド (確かめる用)
//   Release がまだ無い・つながらない・読めない ときは何も出さない (黙って終わる)
//   HOPLA_UPDATE_URL で見に行く先を変えられる (確かめる用)
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>
#include "update.h"
#include "runtime.h"

#define DEFAULT_URL "https://api.github.com/repos/DDkatsu/hopla/releases?per_page=10"

static volatile int state = 0;        // 0 まだ 1 調べている 2 終わった
static char newVer[64];               // 新しい版 ("0.14.0")。無ければ空
static char pageUrl[512];             // Release のページ
static char *body = NULL; static size_t bodyLen = 0;

static void addBody(const char *p, size_t n) {
    if (bodyLen + n > 256 * 1024) return;   // 大きすぎる返事は読まない
    char *nb = realloc(body, bodyLen + n + 1);
    if (!nb) return;
    body = nb; memcpy(body + bodyLen, p, n); bodyLen += n; body[bodyLen] = 0;
}

// "key": "value" の value を取り出す (JSON を全部は読まない)
static int jsonStr(const char *js, const char *key, char *out, size_t cap) {
    char pat[64]; snprintf(pat, sizeof pat, "\"%s\"", key);
    const char *p = strstr(js, pat);
    if (!p) return 0;
    p += strlen(pat);
    while (*p == ' ' || *p == '\t' || *p == '\r' || *p == '\n') p++;
    if (*p != ':') return 0;
    p++;
    while (*p == ' ' || *p == '\t' || *p == '\r' || *p == '\n') p++;
    if (*p != '"') return 0;
    p++;
    size_t n = 0;
    while (*p && *p != '"' && n + 1 < cap) { if (*p == '\\' && p[1]) p++; out[n++] = *p++; }
    out[n] = 0;
    return *p == '"';
}

// "v1.2.3" や "1.2.3-beta.4" を数 4 つに (4 つ目はベータの番号、正式版は とても大きい数)。読めなければ 0
static int parseVer(const char *s, int v[4]) {
    if (*s == 'v' || *s == 'V') s++;
    int n = 0;
    if (sscanf(s, "%d.%d.%d%n", &v[0], &v[1], &v[2], &n) < 3) return 0;
    const char *rest = s + n;
    v[3] = 1 << 30;                                  // 正式版は どのベータよりも新しい
    if (*rest == '-') {
        int b = 0;
        if (sscanf(rest, "-beta.%d", &b) == 1) v[3] = b;
        else v[3] = 0;                               // 知らない書き方の試験版は いちばん古い扱い
    }
    return 1;
}
int update_compare(const char *a, const char *b) {
    int x[4], y[4];
    if (!parseVer(a, x) || !parseVer(b, y)) return 0;
    for (int i = 0; i < 4; i++) if (x[i] != y[i]) return x[i] < y[i] ? -1 : 1;
    return 0;
}

// "key": true / false。見つからなければ def
static int jsonBool(const char *js, const char *end, const char *key, int def) {
    char pat[64]; snprintf(pat, sizeof pat, "\"%s\"", key);
    for (const char *p = strstr(js, pat); p && (!end || p < end); p = strstr(p + 1, pat)) {
        const char *q = p + strlen(pat);
        while (*q == ' ' || *q == '\t' || *q == '\r' || *q == '\n') q++;
        if (*q != ':') continue;
        q++;
        while (*q == ' ' || *q == '\t' || *q == '\r' || *q == '\n') q++;
        if (strncmp(q, "true", 4) == 0) return 1;
        if (strncmp(q, "false", 5) == 0) return 0;
    }
    return def;
}
static int safeTag(const char *t) {
    if (!*t) return 0;
    for (; *t; t++) if (!((*t >= '0' && *t <= '9') || (*t >= 'a' && *t <= 'z') || (*t >= 'A' && *t <= 'Z') || *t == '.' || *t == '-' || *t == '_')) return 0;
    return 1;
}

int update_pick(const char *js, const char *current, char *ver, size_t vcap, char *url, size_t ucap) {
    ver[0] = 0; url[0] = 0;
    if (!js) return 0;
    int curBeta = strchr(current, '-') != NULL;
    char best[64] = "";
    // "tag_name" ごとに1つの Release。その Release の draft / prerelease は 次の "tag_name" までにある
    for (const char *p = strstr(js, "\"tag_name\""); p; ) {
        const char *next = strstr(p + 1, "\"tag_name\"");
        char tag[64];
        if (jsonStr(p, "tag_name", tag, sizeof tag) && safeTag(tag)) {
            int draft = jsonBool(p, next, "draft", 0), pre = jsonBool(p, next, "prerelease", 0);
            if (!draft && (!pre || curBeta) && update_compare(tag, current) > 0 && (!best[0] || update_compare(tag, best) > 0))
                snprintf(best, sizeof best, "%s", tag);
        }
        p = next;
    }
    if (!best[0]) return 0;
    const char *t = best; if (*t == 'v' || *t == 'V') t++;
    snprintf(ver, vcap, "%s", t);
    snprintf(url, ucap, "https://github.com/DDkatsu/hopla/releases/tag/%s", best);
    return 1;
}

static void finish(void) {
    update_pick(body, HOPLA_VERSION, newVer, sizeof newVer, pageUrl, sizeof pageUrl);
    free(body); body = NULL; bodyLen = 0;
    state = 2;
}

static const char *checkUrl(void) {
    const char *u = getenv("HOPLA_UPDATE_URL");
    return (u && *u) ? u : DEFAULT_URL;
}

#if defined(_WIN32)
#include <windows.h>
#include <winhttp.h>
static DWORD WINAPI worker(LPVOID p) {
    (void)p;
    wchar_t wUrl[1024];
    MultiByteToWideChar(CP_UTF8, 0, checkUrl(), -1, wUrl, 1024);
    URL_COMPONENTS uc; memset(&uc, 0, sizeof uc); uc.dwStructSize = sizeof uc;
    wchar_t host[256], path[1024];
    uc.lpszHostName = host; uc.dwHostNameLength = 256; uc.lpszUrlPath = path; uc.dwUrlPathLength = 1024;
    HINTERNET s = NULL, c = NULL, r = NULL;
    if (WinHttpCrackUrl(wUrl, 0, 0, &uc)) {
        s = WinHttpOpen(L"Hopla-update-check", WINHTTP_ACCESS_TYPE_AUTOMATIC_PROXY, NULL, NULL, 0);
        if (!s) s = WinHttpOpen(L"Hopla-update-check", WINHTTP_ACCESS_TYPE_DEFAULT_PROXY, NULL, NULL, 0);
        if (s) { WinHttpSetTimeouts(s, 5000, 5000, 8000, 8000); c = WinHttpConnect(s, host, uc.nPort, 0); }
        if (c) r = WinHttpOpenRequest(c, L"GET", path, NULL, NULL, NULL, uc.nScheme == INTERNET_SCHEME_HTTPS ? WINHTTP_FLAG_SECURE : 0);
        if (r && WinHttpSendRequest(r, L"Accept: application/vnd.github+json\r\n", (DWORD)-1, NULL, 0, 0, 0) && WinHttpReceiveResponse(r, NULL)) {
            DWORD code = 0, sz = sizeof code;
            WinHttpQueryHeaders(r, WINHTTP_QUERY_STATUS_CODE | WINHTTP_QUERY_FLAG_NUMBER, NULL, &code, &sz, NULL);
            if (code == 200) {
                char buf[4096]; DWORD got = 0;
                while (WinHttpReadData(r, buf, sizeof buf, &got) && got > 0) addBody(buf, got);
            }
        }
    }
    if (r) WinHttpCloseHandle(r);
    if (c) WinHttpCloseHandle(c);
    if (s) WinHttpCloseHandle(s);
    finish();
    return 0;
}
static void startWorker(void) {
    HANDLE h = CreateThread(NULL, 0, worker, NULL, 0, NULL);
    if (h) CloseHandle(h); else state = 2;
}
#elif defined(__linux__) && !defined(__ANDROID__)
#include <pthread.h>
static void *worker(void *p) {
    (void)p;
    const char *u = checkUrl();
    if (strchr(u, '\'') == NULL) {
        char cmd[1400];
        snprintf(cmd, sizeof cmd, "curl -fsSL --max-time 8 -H 'Accept: application/vnd.github+json' '%s' 2>/dev/null", u);
        FILE *f = popen(cmd, "r");
        if (f) {
            char buf[4096]; size_t n;
            while ((n = fread(buf, 1, sizeof buf, f)) > 0) addBody(buf, n);
            if (pclose(f) != 0) { free(body); body = NULL; bodyLen = 0; }
        }
    }
    finish();
    return NULL;
}
static void startWorker(void) {
    pthread_t t;
    if (pthread_create(&t, NULL, worker, NULL) == 0) pthread_detach(t); else state = 2;
}
#else
static void startWorker(void) { state = 2; }   // iPad などでは調べない
#endif

void update_check_start(long long *lastCheck) {
    if (state) return;
    long long now = (long long)time(NULL);
    bool forced = getenv("HOPLA_UPDATE_URL") != NULL;
    if (!forced && lastCheck && *lastCheck > 0 && now - *lastCheck < 20 * 3600) { state = 2; return; }   // 1 日 1 回
    if (lastCheck) *lastCheck = now;
    state = 1;
    startWorker();
}

const char *update_new_version(void) { return state == 2 && newVer[0] ? newVer : NULL; }
const char *update_page_url(void) { return pageUrl; }

// 画面に出す形: "1.0.0-beta.1" → "1.0.0 β1"、"0.14.0" → "0.14.0"
const char *update_pretty(const char *v) {
    static char buf[2][80]; static int k = 0;
    k ^= 1;
    const char *b = strstr(v, "-beta.");
    if (b) snprintf(buf[k], sizeof buf[k], "%.*s β%s", (int)(b - v), v, b + 6);
    else snprintf(buf[k], sizeof buf[k], "%s", v);
    return buf[k];
}
