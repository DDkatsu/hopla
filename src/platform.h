#ifndef HOPLA_PLATFORM_H
#define HOPLA_PLATFORM_H
// OS ごとの処理 (raylib.h とは別ファイルにして windows.h との衝突を避ける)
// 文字ファイルの先頭の BOM (EF BB BF、メモ帳の「UTF-8 (BOM 付き)」) を取る。
// Lua は BOM を読めず「unexpected symbol near '<\239>'」で止まるため、読んだ文字はここを通す。
#include <string.h>
static inline char *plat_nobom(char *t) {
    if (t && (unsigned char)t[0] == 0xEF && (unsigned char)t[1] == 0xBB && (unsigned char)t[2] == 0xBF)
        memmove(t, t + 3, strlen(t + 3) + 1);
    return t;
}
static inline size_t plat_bom_len(const unsigned char *d, int n) {
    return (d && n >= 3 && d[0] == 0xEF && d[1] == 0xBB && d[2] == 0xBF) ? 3 : 0;
}
const char *plat_self_exe(void);
int plat_spawn_run(const char *exe, const char *dir);   // exe --run dir を別プロセスで起動
void plat_open_path(const char *path);                  // エクスプローラー / 既定のアプリで開く
const char *plat_documents_dir(void);
void plat_after_init(void);                             // 窓を作った直後に呼ぶ
void plat_text_input(int on);                           // 画面キーボードを出す / しまう (iPad)
const char *plat_resource_dir(void);                    // 同梱ファイル (フォントなど) の場所
const char *plat_ui_lang(void);                         // OS の表示言語 (例: "ja", "en", "zh-Hans")
float plat_dpi_scale(void);
// 日本語入力 (IME): 変換中の文字 (無ければ "") と、変換の候補を出す場所 (窓の中の画素)
const char *plat_ime_preedit(void);
void plat_ime_caret(float x, float y, float h);                             // 画面の表示倍率 (Windows の 150% なら 1.5)
// Claude などからの操作 (MCP) 用
int plat_run_wait(const char *const *argv, int timeout_ms);   // 起動して終わるまで待つ。終了コード / -1 起動失敗 / -2 時間切れ (止める)
int plat_shell_wait(const char *cmdline, int timeout_ms);     // Windows: cmd /c、ほか: sh -c で実行して待つ (窓は出さない)
int plat_spawn(const char *const *argv);                      // 起動するだけ (待たない)
const char *plat_temp_dir(void);                              // 一時ファイルの場所 (最後の / なし)
void plat_message_box(const char *title, const char *text);   // Windows: メッセージ窓 / ほか: 端末に表示
void plat_copy_text(const char *text);                        // クリップボードにコピー (Windows のみ)
// 安全な保存: 別名に書いてから入れかえる (失敗しても元のファイルは残る)。成功で 1
#include <stddef.h>
int plat_write_file(const char *path, const void *data, size_t len);
int plat_write_text(const char *path, const char *text);
#endif
