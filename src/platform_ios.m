// iPad 版の OS ごとの処理
#import <Foundation/Foundation.h>
#import <UIKit/UIKit.h>
#include "SDL.h"
#include "platform.h"

const char *plat_self_exe(void) {
    static char buf[2048];
    snprintf(buf, sizeof buf, "%s", [[[NSBundle mainBundle] executablePath] UTF8String]);
    return buf;
}

// iPad では別のプロセスを起動できないので、エディタの中でゲームを動かす
int plat_spawn_run(const char *exe, const char *dir) { (void)exe; (void)dir; return 0; }

// iPad ではフォルダを開けない。代わりに「ファイル」アプリの Hopla フォルダを使ってもらう
void plat_open_path(const char *path) { (void)path; }

const char *plat_documents_dir(void) {
    static char buf[2048];
    NSArray *paths = NSSearchPathForDirectoriesInDomains(NSDocumentDirectory, NSUserDomainMask, YES);
    snprintf(buf, sizeof buf, "%s", [[paths firstObject] UTF8String]);
    // Documents 直下を「ファイル」アプリで見せるので、末尾の Hopla は付けない (editor 側で付く)
    return buf;
}

const char *plat_resource_dir(void) {
    static char buf[2048];
    snprintf(buf, sizeof buf, "%s/", [[[NSBundle mainBundle] resourcePath] UTF8String]);
    return buf;
}

void plat_after_init(void) {
    // 指のタッチをマウスのクリックとしても受け取る (エディタはマウス前提で作られている)
    SDL_SetHint(SDL_HINT_TOUCH_MOUSE_EVENTS, "1");
    SDL_StopTextInput();
    // 画面を消さない (ゲーム中に暗くならないように)
    [UIApplication sharedApplication].idleTimerDisabled = YES;
}

void plat_text_input(int on) {
    static int cur = -1;
    if (on == cur) return;
    cur = on;
    if (on) SDL_StartTextInput(); else SDL_StopTextInput();
}

// (iPad 版は休止中) 言語と倍率
const char *plat_ui_lang(void) {
    static char buf[16];
    NSString *l = [[NSLocale preferredLanguages] firstObject];
    if (!l) return "en";
    if ([l hasPrefix:@"zh-Hans"]) return "zh-Hans";
    if ([l hasPrefix:@"zh"]) return "zh-Hant";
    snprintf(buf, sizeof buf, "%.2s", [l UTF8String]);
    return buf;
}
float plat_dpi_scale(void) { return 1.0f; }

// 日本語入力の変換中表示は iPad では OS が出すので、何もしない
const char *plat_ime_preedit(void) { return ""; }
void plat_ime_caret(float x, float y, float h) { (void)x; (void)y; (void)h; }
void plat_message_box(const char *title, const char *text) { NSLog(@"%s: %s", title, text); }   // iPad 版は休止中 (形だけ)
