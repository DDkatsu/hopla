// オンライン対戦の通信 (WebSocket)。prelude.lua の「オンライン」から __net_* を呼んで使う。
//   Windows: WinHTTP (ws:// と wss:// の両方)。受け取りは別スレッド
//   ブラウザ: ブラウザの WebSocket
//   Linux など: 自前の小さな ws:// クライアント (確かめる用。wss:// は使えない)
// 届いた物は いったん箱 (キュー) に入れて、__net_poll() で毎フレーム取り出す
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include "lua.h"
#include "lauxlib.h"
#include "net.h"

// ---- 届いた物の箱 (スレッドから入れて、メインで出す) ----
typedef struct { int kind; char *text; } NetEv;   // kind: 1 つながった 2 受け取った 3 切れた 4 エラー
#define QMAX 4096
static NetEv q[QMAX]; static int qHead = 0, qTail = 0;

#if defined(_WIN32)
#define WIN32_LEAN_AND_MEAN
#include <windows.h>
#include <winhttp.h>
static CRITICAL_SECTION qLock; static int qLockReady = 0;
static void lockQ(void) { if (!qLockReady) { InitializeCriticalSection(&qLock); qLockReady = 1; } EnterCriticalSection(&qLock); }
static void unlockQ(void) { LeaveCriticalSection(&qLock); }
#elif !defined(__EMSCRIPTEN__)
#include <pthread.h>
static pthread_mutex_t qLock = PTHREAD_MUTEX_INITIALIZER;
static void lockQ(void) { pthread_mutex_lock(&qLock); }
static void unlockQ(void) { pthread_mutex_unlock(&qLock); }
#else
static void lockQ(void) { }
static void unlockQ(void) { }
#endif

static void push(int kind, const char *text, size_t len) {
    lockQ();
    int next = (qTail + 1) % QMAX;
    if (next != qHead) {
        q[qTail].kind = kind;
        q[qTail].text = malloc(len + 1);
        if (len) memcpy(q[qTail].text, text, len);
        q[qTail].text[len] = 0;
        qTail = next;
    }
    unlockQ();
}
static void pushS(int kind, const char *text) { push(kind, text ? text : "", text ? strlen(text) : 0); }
static void clearQ(void) {
    lockQ();
    while (qHead != qTail) { free(q[qHead].text); qHead = (qHead + 1) % QMAX; }
    unlockQ();
}

static int state = 0;   // 0 つないでいない 1 つないでいる途中 2 つながっている

// ================================================================
#if defined(__EMSCRIPTEN__)
#include <emscripten/websocket.h>
static EMSCRIPTEN_WEBSOCKET_T sock = 0;
static EM_BOOL onOpen(int t, const EmscriptenWebSocketOpenEvent *e, void *u) { (void)t; (void)e; (void)u; state = 2; pushS(1, ""); return EM_TRUE; }
static EM_BOOL onMsg(int t, const EmscriptenWebSocketMessageEvent *e, void *u) {
    (void)t; (void)u;
    if (e->isText) push(2, (const char *)e->data, e->numBytes > 0 ? e->numBytes - 1 : 0);   // 終わりの 0 を除く
    return EM_TRUE;
}
static EM_BOOL onClose(int t, const EmscriptenWebSocketCloseEvent *e, void *u) { (void)t; (void)e; (void)u; if (state) pushS(3, ""); state = 0; return EM_TRUE; }
static EM_BOOL onErr(int t, const EmscriptenWebSocketErrorEvent *e, void *u) { (void)t; (void)e; (void)u; pushS(4, "connect"); return EM_TRUE; }
static int netOpen(const char *url) {
    if (!emscripten_websocket_is_supported()) return 0;
    EmscriptenWebSocketCreateAttributes a;
    emscripten_websocket_init_create_attributes(&a);
    a.url = url; a.protocols = NULL; a.createOnMainThread = EM_TRUE;
    sock = emscripten_websocket_new(&a);
    if (sock <= 0) { sock = 0; return 0; }
    emscripten_websocket_set_onopen_callback(sock, NULL, onOpen);
    emscripten_websocket_set_onmessage_callback(sock, NULL, onMsg);
    emscripten_websocket_set_onclose_callback(sock, NULL, onClose);
    emscripten_websocket_set_onerror_callback(sock, NULL, onErr);
    state = 1;
    return 1;
}
static void netSend(const char *s) { if (sock && state == 2) emscripten_websocket_send_utf8_text(sock, s); }
static void netClose(void) {
    if (sock) { emscripten_websocket_close(sock, 1000, "bye"); emscripten_websocket_delete(sock); sock = 0; }
    state = 0;
}

// ================================================================
#elif defined(_WIN32)
static HINTERNET hSes = NULL, hCon = NULL, hReq = NULL, hWs = NULL;
static HANDLE thr = NULL;
static volatile LONG stopping = 0;
static wchar_t wUrl[2048];

static void closeHandles(void) {
    if (hWs) { WinHttpCloseHandle(hWs); hWs = NULL; }
    if (hReq) { WinHttpCloseHandle(hReq); hReq = NULL; }
    if (hCon) { WinHttpCloseHandle(hCon); hCon = NULL; }
    if (hSes) { WinHttpCloseHandle(hSes); hSes = NULL; }
}

// つなぐ所から受け取りまで、全部このスレッドでやる (つなぐのに時間がかかってもゲームが止まらない)
static DWORD WINAPI worker(LPVOID p) {
    (void)p;
    URL_COMPONENTS uc; memset(&uc, 0, sizeof uc); uc.dwStructSize = sizeof uc;
    wchar_t host[512], path[1536];
    uc.lpszHostName = host; uc.dwHostNameLength = 512;
    uc.lpszUrlPath = path; uc.dwUrlPathLength = 1536;
    wchar_t extra[512]; uc.lpszExtraInfo = extra; uc.dwExtraInfoLength = 512;
    if (!WinHttpCrackUrl(wUrl, 0, 0, &uc)) { pushS(4, "url"); state = 0; return 0; }
    wchar_t full[2048]; _snwprintf(full, 2048, L"%ls%ls", path[0] ? path : L"/", extra); full[2047] = 0;
    BOOL secure = uc.nScheme == INTERNET_SCHEME_HTTPS;
    hSes = WinHttpOpen(L"Hopla", WINHTTP_ACCESS_TYPE_AUTOMATIC_PROXY, NULL, NULL, 0);
    if (!hSes) hSes = WinHttpOpen(L"Hopla", WINHTTP_ACCESS_TYPE_DEFAULT_PROXY, NULL, NULL, 0);
    if (hSes) hCon = WinHttpConnect(hSes, host, uc.nPort, 0);
    if (hCon) hReq = WinHttpOpenRequest(hCon, L"GET", full, NULL, NULL, NULL, secure ? WINHTTP_FLAG_SECURE : 0);
    BOOL ok = hReq != NULL;
    if (ok) ok = WinHttpSetOption(hReq, WINHTTP_OPTION_UPGRADE_TO_WEB_SOCKET, NULL, 0);
    if (ok) ok = WinHttpSendRequest(hReq, WINHTTP_NO_ADDITIONAL_HEADERS, 0, NULL, 0, 0, 0);
    if (ok) ok = WinHttpReceiveResponse(hReq, NULL);
    if (ok) {
        DWORD code = 0, sz = sizeof code;
        WinHttpQueryHeaders(hReq, WINHTTP_QUERY_STATUS_CODE | WINHTTP_QUERY_FLAG_NUMBER, NULL, &code, &sz, NULL);
        ok = code == 101;
    }
    if (ok) hWs = WinHttpWebSocketCompleteUpgrade(hReq, 0);
    if (!hWs || stopping) { if (!stopping) pushS(4, "connect"); state = 0; return 0; }
    WinHttpCloseHandle(hReq); hReq = NULL;
    state = 2; pushS(1, "");
    size_t cap = 65536, len = 0; char *buf = malloc(cap);
    while (!stopping) {
        DWORD got = 0; WINHTTP_WEB_SOCKET_BUFFER_TYPE type;
        if (len + 4096 > cap) { cap *= 2; buf = realloc(buf, cap); }
        DWORD r = WinHttpWebSocketReceive(hWs, buf + len, (DWORD)(cap - len - 1), &got, &type);
        if (r != NO_ERROR || type == WINHTTP_WEB_SOCKET_CLOSE_BUFFER_TYPE) break;
        len += got;
        if (type == WINHTTP_WEB_SOCKET_UTF8_MESSAGE_BUFFER_TYPE || type == WINHTTP_WEB_SOCKET_BINARY_MESSAGE_BUFFER_TYPE) {
            if (type == WINHTTP_WEB_SOCKET_UTF8_MESSAGE_BUFFER_TYPE) push(2, buf, len);
            len = 0;
        }
        if (len > 1024 * 1024) len = 0;   // 大きすぎる物は捨てる
    }
    free(buf);
    if (!stopping) pushS(3, "");
    state = 0;
    return 0;
}

static void netClose(void) {
    if (thr) {
        InterlockedExchange(&stopping, 1);
        if (hWs) WinHttpWebSocketClose(hWs, WINHTTP_WEB_SOCKET_SUCCESS_CLOSE_STATUS, NULL, 0);
        closeHandles();   // 受け取り待ちも これで終わる
        WaitForSingleObject(thr, 3000);
        CloseHandle(thr); thr = NULL;
    }
    closeHandles();
    state = 0;
}
static int netOpen(const char *url) {
    netClose();
    // WinHTTP は ws:// wss:// を知らないので http:// https:// として分解する
    char u[2048];
    if (strncmp(url, "wss://", 6) == 0) snprintf(u, sizeof u, "https://%s", url + 6);
    else if (strncmp(url, "ws://", 5) == 0) snprintf(u, sizeof u, "http://%s", url + 5);
    else snprintf(u, sizeof u, "%s", url);
    if (!MultiByteToWideChar(CP_UTF8, 0, u, -1, wUrl, 2048)) return 0;
    InterlockedExchange(&stopping, 0);
    state = 1;
    thr = CreateThread(NULL, 0, worker, NULL, 0, NULL);
    if (!thr) { state = 0; return 0; }
    return 1;
}
static void netSend(const char *s) {
    if (state == 2 && hWs) WinHttpWebSocketSend(hWs, WINHTTP_WEB_SOCKET_UTF8_MESSAGE_BUFFER_TYPE, (PVOID)s, (DWORD)strlen(s));
}

// ================================================================
#else
// Linux など: ws:// だけの小さなクライアント
#include <unistd.h>
#include <netdb.h>
#include <sys/socket.h>
#include <netinet/in.h>
#include <netinet/tcp.h>
#include <time.h>
static int fd = -1;
static pthread_t thr; static int thrOn = 0;
static volatile int stopping = 0;
static char host[512], path[1536]; static int port = 80;
static pthread_mutex_t sendLock = PTHREAD_MUTEX_INITIALIZER;

static int sendAll(const unsigned char *p, size_t n) {
    while (n > 0) { ssize_t w = send(fd, p, n, MSG_NOSIGNAL); if (w <= 0) return 0; p += w; n -= (size_t)w; }
    return 1;
}
static int recvAll(unsigned char *p, size_t n) {
    while (n > 0) { ssize_t r = recv(fd, p, n, 0); if (r <= 0) return 0; p += r; n -= (size_t)r; }
    return 1;
}
static void sendFrame(int op, const char *data, size_t n) {
    unsigned char h[14]; size_t hl = 0;
    h[hl++] = (unsigned char)(0x80 | op);
    if (n < 126) h[hl++] = (unsigned char)(0x80 | n);
    else if (n < 65536) { h[hl++] = 0x80 | 126; h[hl++] = (unsigned char)(n >> 8); h[hl++] = (unsigned char)n; }
    else { h[hl++] = 0x80 | 127; for (int i = 7; i >= 0; i--) h[hl++] = (unsigned char)((unsigned long long)n >> (i * 8)); }
    unsigned char m[4]; for (int i = 0; i < 4; i++) m[i] = (unsigned char)(rand() & 255);
    memcpy(h + hl, m, 4); hl += 4;
    unsigned char *b = malloc(n + 1);
    for (size_t i = 0; i < n; i++) b[i] = (unsigned char)data[i] ^ m[i & 3];
    pthread_mutex_lock(&sendLock);
    if (fd >= 0) { sendAll(h, hl); sendAll(b, n); }
    pthread_mutex_unlock(&sendLock);
    free(b);
}

static void *worker(void *p) {
    (void)p;
    struct addrinfo hints, *res = NULL; memset(&hints, 0, sizeof hints);
    hints.ai_family = AF_UNSPEC; hints.ai_socktype = SOCK_STREAM;
    char ps[16]; snprintf(ps, sizeof ps, "%d", port);
    if (getaddrinfo(host, ps, &hints, &res) != 0 || !res) { pushS(4, "connect"); state = 0; return NULL; }
    int s = -1;
    for (struct addrinfo *a = res; a; a = a->ai_next) {
        s = socket(a->ai_family, a->ai_socktype, a->ai_protocol);
        if (s < 0) continue;
        if (connect(s, a->ai_addr, a->ai_addrlen) == 0) break;
        close(s); s = -1;
    }
    freeaddrinfo(res);
    if (s < 0 || stopping) { if (s >= 0) close(s); if (!stopping) pushS(4, "connect"); state = 0; return NULL; }
    int one = 1; setsockopt(s, IPPROTO_TCP, TCP_NODELAY, &one, sizeof one);
    fd = s;
    char req[2600];
    snprintf(req, sizeof req, "GET %s HTTP/1.1\r\nHost: %s:%d\r\nUpgrade: websocket\r\nConnection: Upgrade\r\n"
             "Sec-WebSocket-Key: SG9wbGFIb3BsYUhvcGxhIQ==\r\nSec-WebSocket-Version: 13\r\n\r\n", path, host, port);
    sendAll((const unsigned char *)req, strlen(req));
    // 返事のヘッダーを最後 (\r\n\r\n) まで読む
    char hdr[4096]; size_t hl = 0;
    while (hl < sizeof hdr - 1) {
        if (recv(fd, hdr + hl, 1, 0) != 1) break;
        hl++; hdr[hl] = 0;
        if (hl >= 4 && memcmp(hdr + hl - 4, "\r\n\r\n", 4) == 0) break;
    }
    if (!strstr(hdr, " 101")) { pushS(4, "connect"); close(fd); fd = -1; state = 0; return NULL; }
    state = 2; pushS(1, "");
    char *msg = NULL; size_t mlen = 0;
    while (!stopping) {
        unsigned char h2[2];
        if (!recvAll(h2, 2)) break;
        int fin = h2[0] & 0x80, op = h2[0] & 0x0f;
        unsigned long long n = h2[1] & 0x7f;
        if (n == 126) { unsigned char e[2]; if (!recvAll(e, 2)) break; n = (e[0] << 8) | e[1]; }
        else if (n == 127) { unsigned char e[8]; if (!recvAll(e, 8)) break; n = 0; for (int i = 0; i < 8; i++) n = (n << 8) | e[i]; }
        if (n > 4 * 1024 * 1024) break;
        char *d = malloc((size_t)n + 1);
        if (n && !recvAll((unsigned char *)d, (size_t)n)) { free(d); break; }
        if (op == 8) { free(d); break; }
        if (op == 9) { sendFrame(10, d, (size_t)n); free(d); continue; }
        if (op == 1 || op == 0) {
            msg = realloc(msg, mlen + (size_t)n + 1);
            memcpy(msg + mlen, d, (size_t)n); mlen += (size_t)n;
            if (fin) { push(2, msg, mlen); mlen = 0; }
        }
        free(d);
    }
    free(msg);
    if (!stopping) pushS(3, "");
    state = 0;
    return NULL;
}

static void netClose(void) {
    if (thrOn) {
        stopping = 1;
        if (fd >= 0) { sendFrame(8, "", 0); shutdown(fd, SHUT_RDWR); }
        pthread_join(thr, NULL);
        thrOn = 0;
    }
    if (fd >= 0) { close(fd); fd = -1; }
    state = 0;
}
static int netOpen(const char *url) {
    netClose();
    if (strncmp(url, "wss://", 6) == 0) { pushS(4, "wss"); return 0; }
    const char *p = strncmp(url, "ws://", 5) == 0 ? url + 5 : url;
    const char *slash = strchr(p, '/');
    size_t hl = slash ? (size_t)(slash - p) : strlen(p);
    if (hl >= sizeof host) return 0;
    memcpy(host, p, hl); host[hl] = 0;
    snprintf(path, sizeof path, "%s", slash ? slash : "/");
    port = 80;
    char *colon = strrchr(host, ':');
    if (colon) { port = atoi(colon + 1); *colon = 0; }
    stopping = 0; state = 1;
    if (pthread_create(&thr, NULL, worker, NULL) != 0) { state = 0; return 0; }
    thrOn = 1;
    return 1;
}
static void netSend(const char *s) { if (state == 2) sendFrame(1, s, strlen(s)); }
#endif

// ================================================================
// Lua から使う
static int l_open(lua_State *l) {
    clearQ();
    lua_pushboolean(l, netOpen(luaL_checkstring(l, 1)));
    return 1;
}
static int l_send(lua_State *l) { netSend(luaL_checkstring(l, 1)); return 0; }
static int l_close(lua_State *l) { (void)l; netClose(); clearQ(); return 0; }
static int l_state(lua_State *l) { lua_pushinteger(l, state); return 1; }
// __net_poll() -> { kind, text, kind, text, ... }
static int l_poll(lua_State *l) {
    lua_newtable(l);
    int n = 0;
    lockQ();
    while (qHead != qTail && n < 2000) {
        lua_pushinteger(l, q[qHead].kind); lua_rawseti(l, -2, ++n);
        lua_pushstring(l, q[qHead].text); lua_rawseti(l, -2, ++n);
        free(q[qHead].text);
        qHead = (qHead + 1) % QMAX;
    }
    unlockQ();
    return 1;
}

void net_reset(void) { netClose(); clearQ(); }

void net_register(lua_State *l) {
    static const luaL_Reg fns[] = {
        { "__net_open", l_open }, { "__net_send", l_send }, { "__net_close", l_close },
        { "__net_state", l_state }, { "__net_poll", l_poll }, { NULL, NULL } };
    for (const luaL_Reg *f = fns; f->name; f++) lua_register(l, f->name, f->func);
}
