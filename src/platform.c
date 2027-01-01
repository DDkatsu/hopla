#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include "platform.h"

#if defined(__APPLE__) && defined(HOPLA_IOS)
// iPad 版は platform_ios.m にある
#elif defined(_WIN32)
#define WIN32_LEAN_AND_MEAN
#include <windows.h>
#include <shellapi.h>
#include <shlobj.h>
// マニフェストで ANSI コードページを UTF-8 にしているので A 版 API で UTF-8 がそのまま通る

const char *plat_self_exe(void) {
    static char buf[2048];
    GetModuleFileNameA(NULL, buf, sizeof buf);
    return buf;
}

int plat_spawn_run(const char *exe, const char *dir) {
    char cmd[4096];
    snprintf(cmd, sizeof cmd, "\"%s\" --run \"%s\"", exe, dir);
    STARTUPINFOA si; PROCESS_INFORMATION pi;
    memset(&si, 0, sizeof si); si.cb = sizeof si;
    memset(&pi, 0, sizeof pi);
    if (!CreateProcessA(NULL, cmd, NULL, NULL, FALSE, 0, NULL, dir, &si, &pi)) return 0;
    CloseHandle(pi.hThread); CloseHandle(pi.hProcess);
    return 1;
}

void plat_open_path(const char *path) {
    char p[2048]; snprintf(p, sizeof p, "%s", path);
    for (char *c = p; *c; c++) if (*c == '/') *c = '\\';
    ShellExecuteA(NULL, "open", p, NULL, NULL, SW_SHOWNORMAL);
}

const char *plat_documents_dir(void) {
    static char buf[MAX_PATH * 4];
    if (SHGetFolderPathA(NULL, CSIDL_PERSONAL, NULL, 0, buf) != S_OK) snprintf(buf, sizeof buf, "C:/");
    for (char *c = buf; *c; c++) if (*c == '\\') *c = '/';
    return buf;
}

const char *plat_ui_lang(void) {
    LANGID id = GetUserDefaultUILanguage();
    int pri = PRIMARYLANGID(id), sub = SUBLANGID(id);
    switch (pri) {
        case LANG_JAPANESE: return "ja";
        case LANG_KOREAN: return "ko";
        case LANG_CHINESE: return (sub == SUBLANG_CHINESE_SIMPLIFIED || sub == SUBLANG_CHINESE_SINGAPORE) ? "zh-Hans" : "zh-Hant";
        case LANG_SPANISH: return "es";
        case LANG_FRENCH: return "fr";
        case LANG_GERMAN: return "de";
        case LANG_PORTUGUESE: return "pt";
        default: return "en";
    }
}

float plat_dpi_scale(void) {
    // マニフェストで DPI 対応を宣言しているので、実際の倍率が取れる
    HDC dc = GetDC(NULL);
    int dpi = dc ? GetDeviceCaps(dc, LOGPIXELSX) : 96;
    if (dc) ReleaseDC(NULL, dc);
    return dpi > 0 ? dpi / 96.0f : 1.0f;
}

// ---- Claude などからの操作 (MCP) 用 ----
static void appendArg(char *cmd, size_t n, const char *a) {
    size_t w = strlen(cmd);
    if (w && w < n - 1) cmd[w++] = ' ';
    if (w < n - 1) cmd[w++] = '"';
    for (; *a && w < n - 3; a++) { if (*a == '"') cmd[w++] = '\\'; cmd[w++] = *a; }
    if (w < n - 1) cmd[w++] = '"';
    cmd[w] = 0;
}

static int runWait(char *cmd, int timeout_ms) {
    STARTUPINFOA si; PROCESS_INFORMATION pi;
    memset(&si, 0, sizeof si); si.cb = sizeof si;
    memset(&pi, 0, sizeof pi);
    // ハンドルを引き継がない: 子の出力が MCP のやりとり (標準出力) に混ざらないように
    if (!CreateProcessA(NULL, cmd, NULL, NULL, FALSE, CREATE_NO_WINDOW, NULL, NULL, &si, &pi)) return -1;
    CloseHandle(pi.hThread);
    DWORD r = WaitForSingleObject(pi.hProcess, timeout_ms > 0 ? (DWORD)timeout_ms : INFINITE);
    int code;
    if (r == WAIT_TIMEOUT) { TerminateProcess(pi.hProcess, 1); code = -2; }
    else { DWORD c = 0; GetExitCodeProcess(pi.hProcess, &c); code = (int)c; }
    CloseHandle(pi.hProcess);
    return code;
}

int plat_run_wait(const char *const *argv, int timeout_ms) {
    static char cmd[8192]; cmd[0] = 0;
    for (int i = 0; argv[i]; i++) appendArg(cmd, sizeof cmd, argv[i]);
    return runWait(cmd, timeout_ms);
}

int plat_shell_wait(const char *cmdline, int timeout_ms) {
    static char cmd[8192];
    char comspec[MAX_PATH] = "cmd.exe";
    GetEnvironmentVariableA("ComSpec", comspec, sizeof comspec);
    snprintf(cmd, sizeof cmd, "\"%s\" /d /s /c \"%s\"", comspec, cmdline);
    return runWait(cmd, timeout_ms);
}

int plat_spawn(const char *const *argv) {
    static char cmd[8192]; cmd[0] = 0;
    for (int i = 0; argv[i]; i++) appendArg(cmd, sizeof cmd, argv[i]);
    STARTUPINFOA si; PROCESS_INFORMATION pi;
    memset(&si, 0, sizeof si); si.cb = sizeof si;
    memset(&pi, 0, sizeof pi);
    if (!CreateProcessA(NULL, cmd, NULL, NULL, FALSE, 0, NULL, NULL, &si, &pi)) return 0;
    CloseHandle(pi.hThread); CloseHandle(pi.hProcess);
    return 1;
}

const char *plat_temp_dir(void) {
    static char buf[MAX_PATH * 4];
    DWORD n = GetTempPathA(sizeof buf, buf);
    if (n == 0 || n >= sizeof buf) snprintf(buf, sizeof buf, "C:/Windows/Temp");
    for (char *c = buf; *c; c++) if (*c == '\\') *c = '/';
    size_t l = strlen(buf); while (l > 3 && buf[l - 1] == '/') buf[--l] = 0;
    return buf;
}

void plat_message_box(const char *title, const char *text) {
    MessageBoxA(NULL, text, title, MB_OK | MB_ICONINFORMATION);
}

void plat_copy_text(const char *text) {
    int wn = MultiByteToWideChar(CP_UTF8, 0, text, -1, NULL, 0);
    if (wn <= 0 || !OpenClipboard(NULL)) return;
    EmptyClipboard();
    HGLOBAL h = GlobalAlloc(GMEM_MOVEABLE, (SIZE_T)wn * sizeof(WCHAR));
    if (h) {
        WCHAR *w = (WCHAR *)GlobalLock(h);
        MultiByteToWideChar(CP_UTF8, 0, text, -1, w, wn);
        GlobalUnlock(h);
        if (!SetClipboardData(CF_UNICODETEXT, h)) GlobalFree(h);
    }
    CloseClipboard();
}

// ---- 日本語入力 (IME) ----
// GLFW は変換中の文字を教えてくれないので、窓の処理を横取りして WM_IME_COMPOSITION を読む
// 変換中の文字は エディタが自分でカーソルの所に描く (Windows の小さな窓は出さない)
#include <imm.h>
void *GetWindowHandle(void);   // raylib (windows.h と raylib.h は一緒に読めないので ここで宣言)
static WNDPROC imeOld = NULL;
static HWND imeWnd = NULL;
static char imePre[1024] = "";
static int imeX = 0, imeY = 0, imeH = 20, imeHave = 0;
static void imePlace(HWND w) {
    if (!imeHave) return;
    HIMC c = ImmGetContext(w);
    if (!c) return;
    COMPOSITIONFORM cf = { 0 };
    cf.dwStyle = CFS_POINT; cf.ptCurrentPos.x = imeX; cf.ptCurrentPos.y = imeY;
    ImmSetCompositionWindow(c, &cf);
    CANDIDATEFORM cd = { 0 };
    cd.dwIndex = 0; cd.dwStyle = CFS_EXCLUDE;
    cd.ptCurrentPos.x = imeX; cd.ptCurrentPos.y = imeY;
    cd.rcArea.left = imeX; cd.rcArea.top = imeY; cd.rcArea.right = imeX + 2; cd.rcArea.bottom = imeY + imeH;
    ImmSetCandidateWindow(c, &cd);
    ImmReleaseContext(w, c);
}
static LRESULT CALLBACK imeProc(HWND w, UINT m, WPARAM wp, LPARAM lp) {
    switch (m) {
    case WM_IME_SETCONTEXT:
        lp &= ~(LPARAM)ISC_SHOWUICOMPOSITIONWINDOW;   // 変換中の文字は自分で描く
        break;
    case WM_IME_STARTCOMPOSITION:
        imePre[0] = 0; imePlace(w);
        return 0;
    case WM_IME_COMPOSITION:
        if (lp & GCS_COMPSTR) {
            HIMC c = ImmGetContext(w);
            if (c) {
                WCHAR ws[512];
                LONG n = ImmGetCompositionStringW(c, GCS_COMPSTR, ws, sizeof ws - sizeof(WCHAR));
                int k = n > 0 ? WideCharToMultiByte(CP_UTF8, 0, ws, n / (int)sizeof(WCHAR), imePre, sizeof imePre - 1, NULL, NULL) : 0;
                imePre[k > 0 ? k : 0] = 0;
                ImmReleaseContext(w, c);
            }
        }
        if (lp & GCS_RESULTSTR) imePre[0] = 0;
        imePlace(w);
        break;   // 決まった文字は 元の処理が WM_CHAR にして GLFW に届ける
    case WM_IME_ENDCOMPOSITION:
        imePre[0] = 0;
        break;
    }
    return CallWindowProcW(imeOld, w, m, wp, lp);
}
static void imeHook(void) {
    HWND w = (HWND)GetWindowHandle();
    if (!w || imeOld) return;
    imeWnd = w;
    imeOld = (WNDPROC)SetWindowLongPtrW(w, GWLP_WNDPROC, (LONG_PTR)imeProc);
}
const char *plat_ime_preedit(void) { return imePre; }
void plat_ime_caret(float x, float y, float h) {
    int nx = (int)x, ny = (int)y, nh = (int)h;
    if (imeHave && nx == imeX && ny == imeY && nh == imeH) return;
    imeX = nx; imeY = ny; imeH = nh; imeHave = 1;
    if (imeWnd && imePre[0]) imePlace(imeWnd);
}

#elif defined(__ANDROID__)
// Android 版 (apk)。セーブは アプリの内部フォルダ (アプリを消すと一緒に消える)
#include "android.h"
const char *plat_self_exe(void) { return ""; }
int plat_spawn_run(const char *exe, const char *dir) { (void)exe; (void)dir; return 0; }
void plat_open_path(const char *path) { (void)path; }
const char *plat_documents_dir(void) { return android_data_dir(); }
const char *plat_ui_lang(void) { return android_lang(); }
float plat_dpi_scale(void) { return 1.0f; }
#include <android/log.h>
void plat_message_box(const char *title, const char *text) { __android_log_print(ANDROID_LOG_ERROR, "hopla", "%s: %s", title, text); }

#elif defined(__EMSCRIPTEN__)
// Web 版 (スマホ・パソコンのブラウザ)。ゲームは /game、セーブは /save (ブラウザの IndexedDB に残る)
#include <emscripten.h>
const char *plat_self_exe(void) { return ""; }
int plat_spawn_run(const char *exe, const char *dir) { (void)exe; (void)dir; return 0; }
void plat_open_path(const char *path) { (void)path; }
const char *plat_documents_dir(void) { return "/save"; }
const char *plat_ui_lang(void) {
    static char buf[16];
    char *l = (char *)EM_ASM_PTR({
        var s = (navigator.language || "en");
        return stringToNewUTF8(s);
    });
    if (strncmp(l, "zh", 2) == 0) snprintf(buf, sizeof buf, "%s", (strstr(l, "TW") || strstr(l, "HK") || strstr(l, "Hant")) ? "zh-Hant" : "zh-Hans");
    else snprintf(buf, sizeof buf, "%.2s", l);
    free(l);
    return buf;
}
float plat_dpi_scale(void) { return 1.0f; }
void plat_message_box(const char *title, const char *text) { printf("%s: %s\n", title, text); }   // ブラウザの開発者ツールに出る
#else
#include <unistd.h>
#include <sys/wait.h>
#include <sys/types.h>

const char *plat_self_exe(void) {
    static char buf[2048];
    ssize_t n = readlink("/proc/self/exe", buf, sizeof buf - 1);
    buf[n > 0 ? n : 0] = 0;
    return buf;
}

int plat_spawn_run(const char *exe, const char *dir) {
    pid_t p = fork();
    if (p == 0) {
        if (fork() == 0) { execl(exe, exe, "--run", dir, (char *)NULL); _exit(1); }
        _exit(0);
    }
    if (p > 0) waitpid(p, NULL, 0);
    return p > 0;
}

void plat_open_path(const char *path) {
    pid_t p = fork();
    if (p == 0) {
        if (fork() == 0) { execlp("xdg-open", "xdg-open", path, (char *)NULL); _exit(1); }
        _exit(0);
    }
    if (p > 0) waitpid(p, NULL, 0);
}

const char *plat_documents_dir(void) {
    static char buf[1024];
    const char *h = getenv("HOME");
    snprintf(buf, sizeof buf, "%s/Documents", h ? h : ".");
    return buf;
}

const char *plat_ui_lang(void) {
    static char buf[16];
    const char *e = getenv("LC_ALL"); if (!e || !e[0]) e = getenv("LC_MESSAGES"); if (!e || !e[0]) e = getenv("LANG");
    if (!e || !e[0] || strcmp(e, "C") == 0 || strncmp(e, "C.", 2) == 0 || strcmp(e, "POSIX") == 0) return "en";
    if (strncmp(e, "zh", 2) == 0) return (strstr(e, "TW") || strstr(e, "HK") || strstr(e, "Hant")) ? "zh-Hant" : "zh-Hans";
    snprintf(buf, sizeof buf, "%.2s", e);
    return buf;
}

float plat_dpi_scale(void) {
    const char *e = getenv("HOPLA_SCALE");
    float s = e ? (float)atof(e) : 1.0f;
    return s > 0.5f ? s : 1.0f;
}

// ---- Claude などからの操作 (MCP) 用 ----
#include <signal.h>
#include <fcntl.h>
#include <time.h>
static int waitChild(pid_t p, int timeout_ms) {
    struct timespec ts = { 0, 10 * 1000000 };
    int waited = 0, st = 0;
    for (;;) {
        pid_t r = waitpid(p, &st, WNOHANG);
        if (r == p) return WIFEXITED(st) ? WEXITSTATUS(st) : 128 + (WIFSIGNALED(st) ? WTERMSIG(st) : 0);
        if (r < 0) return -1;
        if (timeout_ms > 0 && waited >= timeout_ms) { kill(p, SIGKILL); waitpid(p, &st, 0); return -2; }
        nanosleep(&ts, NULL); waited += 10;
    }
}

static void quietChild(void) {
    // 子の出力が MCP のやりとり (標準出力) に混ざらないように
    int fd = open("/dev/null", O_RDWR);
    if (fd >= 0) { dup2(fd, 0); dup2(fd, 1); dup2(fd, 2); if (fd > 2) close(fd); }
}

int plat_run_wait(const char *const *argv, int timeout_ms) {
    pid_t p = fork();
    if (p < 0) return -1;
    if (p == 0) { quietChild(); execv(argv[0], (char *const *)argv); _exit(127); }
    return waitChild(p, timeout_ms);
}

int plat_shell_wait(const char *cmdline, int timeout_ms) {
    pid_t p = fork();
    if (p < 0) return -1;
    if (p == 0) { quietChild(); execl("/bin/sh", "sh", "-c", cmdline, (char *)NULL); _exit(127); }
    return waitChild(p, timeout_ms);
}

int plat_spawn(const char *const *argv) {
    pid_t p = fork();
    if (p == 0) {
        if (fork() == 0) { quietChild(); setsid(); execv(argv[0], (char *const *)argv); _exit(1); }
        _exit(0);
    }
    if (p > 0) waitpid(p, NULL, 0);
    return p > 0;
}

const char *plat_temp_dir(void) {
    const char *t = getenv("TMPDIR");
    return (t && t[0]) ? t : "/tmp";
}

void plat_message_box(const char *title, const char *text) { printf("%s\n\n%s\n", title, text); }
void plat_copy_text(const char *text) { (void)text; }
#endif

#if !(defined(__APPLE__) && defined(HOPLA_IOS))
#if defined(_WIN32)
void plat_after_init(void) { imeHook(); }
#else
void plat_after_init(void) { }
const char *plat_ime_preedit(void) { const char *t = getenv("HOPLA_TEST_PREEDIT"); return t ? t : ""; }   // 見た目の確認用
void plat_ime_caret(float x, float y, float h) { (void)x; (void)y; (void)h; }
#endif
void plat_text_input(int on) { (void)on; }
#if defined(__EMSCRIPTEN__)
const char *plat_resource_dir(void) { return "/"; }   // hopla-font.ttf を / に置く
#else
const char *plat_resource_dir(void) { return ""; }
#endif
#endif

// ---- 安全な保存 ----
// いったん「名前.tmp」に書き、書けたことを確かめてから本物と入れかえる。
// 途中で失敗しても (ディスクがいっぱい・ほかのアプリが開いている・書き込めない場所)、元のファイルは無事なまま残る。
#if defined(_WIN32)
static int replaceFile(const char *tmp, const char *dst) {
    WCHAR wt[2048], wd[2048];
    if (!MultiByteToWideChar(CP_UTF8, 0, tmp, -1, wt, 2048) || !MultiByteToWideChar(CP_UTF8, 0, dst, -1, wd, 2048)) return 0;
    return MoveFileExW(wt, wd, MOVEFILE_REPLACE_EXISTING | MOVEFILE_WRITE_THROUGH) != 0;
}
#else
static int replaceFile(const char *tmp, const char *dst) { return rename(tmp, dst) == 0; }   // 同じフォルダ内なら一度に入れかわる
#endif

int plat_write_file(const char *path, const void *data, size_t len) {
    if (!path || !path[0]) return 0;
    char tmp[2100];
    if (snprintf(tmp, sizeof tmp, "%s.tmp", path) >= (int)sizeof tmp) return 0;
    FILE *f = fopen(tmp, "wb");
    if (!f) return 0;
    int ok = (len == 0 || fwrite(data, 1, len, f) == len);
    if (fflush(f) != 0) ok = 0;
    if (fclose(f) != 0) ok = 0;
    if (ok) ok = replaceFile(tmp, path);
    if (!ok) remove(tmp);
#if defined(__EMSCRIPTEN__)
    if (ok) EM_ASM({ if (typeof FS !== "undefined" && FS.syncfs) FS.syncfs(false, function () {}); });
#endif
    return ok;
}

int plat_write_text(const char *path, const char *text) { return plat_write_file(path, text, text ? strlen(text) : 0); }

// ---- 見張り用の小さなスレッド: ms ごとに fn を呼ぶ (終わらないループの見張り) ----
#if !defined(__EMSCRIPTEN__)
static void (*tickFn)(void); static int tickMs;
#endif
#if defined(_WIN32)
static DWORD WINAPI tickMain(LPVOID a) { (void)a; for (;;) { Sleep((DWORD)tickMs); tickFn(); } return 0; }
int plat_ticker(void (*fn)(void), int ms) {
    tickFn = fn; tickMs = ms;
    HANDLE h = CreateThread(NULL, 0, tickMain, NULL, 0, NULL);
    if (!h) return 0;
    CloseHandle(h);
    return 1;
}
#elif defined(__EMSCRIPTEN__)
int plat_ticker(void (*fn)(void), int ms) { (void)fn; (void)ms; return 0; }   // ブラウザは別スレッドなし
#else
#include <pthread.h>
#include <time.h>
static void *tickMain(void *a) {
    (void)a;
    struct timespec ts = { tickMs / 1000, (long)(tickMs % 1000) * 1000000L };
    for (;;) { nanosleep(&ts, NULL); tickFn(); }
    return NULL;
}
int plat_ticker(void (*fn)(void), int ms) {
    tickFn = fn; tickMs = ms;
    pthread_t t;
    if (pthread_create(&t, NULL, tickMain, NULL) != 0) return 0;
    pthread_detach(t);
    return 1;
}
#endif
