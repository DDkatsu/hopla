// Android 版 (書き出した apk の中で動く)。エディタは無く、いつもゲーム
//   apk の assets/game.hpak (ゲームのファイルを1つにまとめた物) を内部フォルダに広げてから動かす
//   assets/hopla-font.ttf は日本語のフォント。画面の向きは書き出しの時に AndroidManifest.xml に書く
#if defined(__ANDROID__)
#include "android.h"
#include <android/asset_manager.h>
#include <android/native_activity.h>
#include <android/configuration.h>
#include <android/window.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/stat.h>
#include <unistd.h>
#include <android_native_app_glue.h>
#include <jni.h>

struct android_app *GetAndroidApp(void);   // raylib (rcore_android.c)

static char dataDir[1024] = ".";
static char lang[16] = "en";

static unsigned char *readAsset(AAssetManager *am, const char *name, size_t *len) {
    AAsset *a = AAssetManager_open(am, name, AASSET_MODE_BUFFER);
    if (!a) return NULL;
    off_t n = AAsset_getLength(a);
    unsigned char *d = malloc((size_t)n + 1);
    if (d && AAsset_read(a, d, (size_t)n) != n) { free(d); d = NULL; }
    AAsset_close(a);
    if (d) { d[n] = 0; *len = (size_t)n; }
    return d;
}

static void mkdirs(const char *path) {   // path の親フォルダを全部作る
    char p[2048]; snprintf(p, sizeof p, "%s", path);
    for (char *c = p + 1; *c; c++) if (*c == '/') { *c = 0; mkdir(p, 0755); *c = '/'; }
}

static void writeFile(const char *path, const unsigned char *d, size_t n) {
    mkdirs(path);
    FILE *f = fopen(path, "wb");
    if (f) { fwrite(d, 1, n, f); fclose(f); }
}

static uint32_t rd32(const unsigned char *p) { return (uint32_t)p[0] | (uint32_t)p[1] << 8 | (uint32_t)p[2] << 16 | (uint32_t)p[3] << 24; }

// "HPAK" 個数 [名前の長さ(2) 名前 大きさ(4) 中身]...
static void unpack(const unsigned char *d, size_t n, const char *dir) {
    if (n < 8 || memcmp(d, "HPAK", 4) != 0) return;
    uint32_t count = rd32(d + 4);
    size_t p = 8;
    for (uint32_t i = 0; i < count && p + 2 <= n; i++) {
        size_t nl = (size_t)d[p] | (size_t)d[p + 1] << 8; p += 2;
        if (p + nl + 4 > n || nl >= 1000) return;
        char name[1024]; memcpy(name, d + p, nl); name[nl] = 0; p += nl;
        uint32_t sz = rd32(d + p); p += 4;
        if (p + sz > n) return;
        if (!strstr(name, "..")) {
            char path[2100]; snprintf(path, sizeof path, "%s/%s", dir, name);
            writeFile(path, d + p, sz);
        }
        p += sz;
    }
}

const char *android_prepare(void) {
    struct android_app *app = GetAndroidApp();
    if (!app || !app->activity) return "game";
    const char *in = app->activity->internalDataPath;
    if (in) { snprintf(dataDir, sizeof dataDir, "%s", in); mkdir(dataDir, 0755); chdir(dataDir); }
    AAssetManager *am = app->activity->assetManager;
    ANativeActivity_setWindowFlags(app->activity, AWINDOW_FLAG_KEEP_SCREEN_ON | AWINDOW_FLAG_FULLSCREEN, 0);

    // 言語 (ja / en / zh-Hans ...)
    char l[3] = { 0 }, c[3] = { 0 };
    if (app->config) { AConfiguration_getLanguage(app->config, l); AConfiguration_getCountry(app->config, c); }
    if (l[0]) {
        if (strcmp(l, "zh") == 0) snprintf(lang, sizeof lang, (strcmp(c, "TW") == 0 || strcmp(c, "HK") == 0 || strcmp(c, "MO") == 0) ? "zh-Hant" : "zh-Hans");
        else snprintf(lang, sizeof lang, "%s", l);
    }

    size_t n = 0;
    // フォント (無い時と、大きさが変わった時だけ書く)
    char fp[1100]; snprintf(fp, sizeof fp, "%s/hopla-font.ttf", dataDir);
    AAsset *fa = AAssetManager_open(am, "hopla-font.ttf", AASSET_MODE_STREAMING);
    if (fa) {
        struct stat st;
        off_t len = AAsset_getLength(fa);
        AAsset_close(fa);
        if (stat(fp, &st) != 0 || st.st_size != len) {
            unsigned char *d = readAsset(am, "hopla-font.ttf", &n);
            if (d) { writeFile(fp, d, n); free(d); }
        }
    }

    // ゲーム (アプリを更新した時に古いファイルが残らないよう、毎回広げ直す。小さいのですぐ終わる)
    char gd[1100]; snprintf(gd, sizeof gd, "%s/game", dataDir);
    unsigned char *pk = readAsset(am, "game.hpak", &n);
    if (pk) { unpack(pk, n, gd); free(pk); }
    static char ret[1100];
    snprintf(ret, sizeof ret, "%s", gd);
    return ret;
}

// 戻る・ホームのボタンの帯 (ナビゲーションバー) や カメラの切り欠き で隠れる幅を調べる。
//   窓がその下まで広がる端末 (Xperia など) では、画面ボタンを帯の下に置くと押せなかった
//   Java の View.getRootWindowInsets() を JNI で読む (読むだけなので UI の糸でなくてよい)。1 秒ごとに調べ直す
static float insL, insT, insR, insB;
static int insWait = 0;

static int callInt(JNIEnv *env, jobject o, const char *name) {
    jclass c = (*env)->GetObjectClass(env, o);
    jmethodID m = (*env)->GetMethodID(env, c, name, "()I");
    int v = 0;
    if (m && !(*env)->ExceptionCheck(env)) v = (*env)->CallIntMethod(env, o, m);
    if ((*env)->ExceptionCheck(env)) { (*env)->ExceptionClear(env); v = 0; }
    (*env)->DeleteLocalRef(env, c);
    return v;
}
static jobject callObj(JNIEnv *env, jobject o, const char *name, const char *sig) {
    if (!o) return NULL;
    jclass c = (*env)->GetObjectClass(env, o);
    jmethodID m = (*env)->GetMethodID(env, c, name, sig);
    jobject r = NULL;
    if (m && !(*env)->ExceptionCheck(env)) r = (*env)->CallObjectMethod(env, o, m);
    if ((*env)->ExceptionCheck(env)) { (*env)->ExceptionClear(env); r = NULL; }
    (*env)->DeleteLocalRef(env, c);
    return r;
}
static float maxf(float a, float b) { return a > b ? a : b; }

static void queryInsets(void) {
    struct android_app *app = GetAndroidApp();
    if (!app || !app->activity || !app->activity->vm) return;
    JavaVM *vm = app->activity->vm; JNIEnv *env = NULL; int attached = 0;
    if ((*vm)->GetEnv(vm, (void **)&env, JNI_VERSION_1_6) != JNI_OK) {
        if ((*vm)->AttachCurrentThread(vm, &env, NULL) != JNI_OK) return;
        attached = 1;
    }
    jobject win = callObj(env, app->activity->clazz, "getWindow", "()Landroid/view/Window;");
    jobject decor = callObj(env, win, "getDecorView", "()Landroid/view/View;");
    jobject ins = callObj(env, decor, "getRootWindowInsets", "()Landroid/view/WindowInsets;");
    if (ins) {
        // 帯が出ている時の幅 (System) と、隠れていても出てくる時の幅 (Stable) の大きい方。上は帯を隠しているので System だけ
        float l = maxf(callInt(env, ins, "getSystemWindowInsetLeft"), callInt(env, ins, "getStableInsetLeft"));
        float t = callInt(env, ins, "getSystemWindowInsetTop");
        float r = maxf(callInt(env, ins, "getSystemWindowInsetRight"), callInt(env, ins, "getStableInsetRight"));
        float b = maxf(callInt(env, ins, "getSystemWindowInsetBottom"), callInt(env, ins, "getStableInsetBottom"));
        jobject cut = callObj(env, ins, "getDisplayCutout", "()Landroid/view/DisplayCutout;");   // Android 9 から
        if (cut) {
            l = maxf(l, callInt(env, cut, "getSafeInsetLeft")); t = maxf(t, callInt(env, cut, "getSafeInsetTop"));
            r = maxf(r, callInt(env, cut, "getSafeInsetRight")); b = maxf(b, callInt(env, cut, "getSafeInsetBottom"));
            (*env)->DeleteLocalRef(env, cut);
        }
        insL = l; insT = t; insR = r; insB = b;
        (*env)->DeleteLocalRef(env, ins);
    }
    if (decor) (*env)->DeleteLocalRef(env, decor);
    if (win) (*env)->DeleteLocalRef(env, win);
    if (attached) (*vm)->DetachCurrentThread(vm);
}

void android_safe_insets(float sw, float sh, float *l, float *t, float *r, float *b) {
    if (insWait-- <= 0) { insWait = 60; queryInsets(); }
    // 窓の画素 → raylib の画面の点 (ふつうは同じ)
    struct android_app *app = GetAndroidApp();
    float kx = 1, ky = 1;
    if (app && app->window) {
        int ww = ANativeWindow_getWidth(app->window), wh = ANativeWindow_getHeight(app->window);
        if (ww > 0 && wh > 0) { kx = sw / ww; ky = sh / wh; }
    }
    *l = insL * kx; *r = insR * kx; *t = insT * ky; *b = insB * ky;
}

const char *android_data_dir(void) { return dataDir; }
const char *android_lang(void) { return lang; }
#endif
