// Hopla - 起動の振り分け
//   hopla.exe                 → エディタ
//   hopla.exe --run <フォルダ> → ゲームを実行
//   hopla.exe --export-apk <フォルダ> → 画面を出さずに Android の apk を書き出す (export/ に)
//   hopla.exe <フォルダ>       → project.lua があればエディタで開く / なければ実行
//   hopla.exe --mcp           → Claude などの AI から操作するための MCP サーバー (src/mcp.c)
//   hopla.exe --mcp-setup     → Claude Code に Hopla を登録する
//   hopla.exe --test <フォルダ> <spec.lua> → 窓を出さずに決まった秒数だけ動かして結果を書く (MCP が使う)
//   exe と同じフォルダに hopla_play.txt があれば、そのフォルダのゲームを実行 (書き出したゲーム用)
//   Web 版 (ブラウザ) はいつもゲーム。ページの JavaScript が /game にファイルを置いてから呼ぶ
//   Android 版 (apk) もいつもゲーム
#include <stdio.h>
#include <string.h>
#include "raylib.h"
#include "runtime.h"
#if defined(__EMSCRIPTEN__)

int main(int argc, char **argv) {
    return run_game(argc > 2 ? argv[2] : "/game");
}

#elif defined(__ANDROID__)
#include "android.h"
// Android 版 (apk) もいつもゲーム。apk の中のゲームを内部フォルダに広げて動かす
int main(int argc, char **argv) {
    (void)argc; (void)argv;
    return run_game(android_prepare());
}

#else
#include "editor.h"
#if !defined(HOPLA_IOS)
#include "mcp.h"
#endif
#if defined(HOPLA_IOS)
#include "SDL.h"   // iPad では SDL が main を用意する (SDL_main)
#endif

int main(int argc, char **argv) {
#if defined(HOPLA_IOS)
    (void)argc; (void)argv;
    return run_editor(NULL);
#endif
    char dir[2048];
    if (argc > 2 && strcmp(argv[1], "--run") == 0) return run_game(argv[2]);
    if (argc > 1 && strcmp(argv[1], "--mcp") == 0) return run_mcp();
    if (argc > 1 && strcmp(argv[1], "--mcp-setup") == 0) return run_mcp_setup();
    if (argc > 3 && strcmp(argv[1], "--test") == 0) return run_game_test(argv[2], argv[3]);
    if (argc > 2 && strcmp(argv[1], "--export-apk") == 0) { SetTraceLogLevel(LOG_WARNING); return editor_export_apk(argv[2]); }

    const char *app = GetApplicationDirectory();
    char marker[2048];
    snprintf(marker, sizeof marker, "%shopla_play.txt", app);
    if (FileExists(marker)) return run_game(app);

    if (argc > 1) {
        snprintf(dir, sizeof dir, "%s", argv[1]);
        if (IsPathFile(dir)) snprintf(dir, sizeof dir, "%s", GetDirectoryPath(argv[1]));
        char p[2100];
        snprintf(p, sizeof p, "%s/project.lua", dir);
        if (FileExists(p)) return run_editor(dir);
        return run_game(dir);
    }
    return run_editor(NULL);
}
#endif
