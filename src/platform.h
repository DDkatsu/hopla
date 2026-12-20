#ifndef HOPLA_PLATFORM_H
#define HOPLA_PLATFORM_H
// OS ごとの処理 (raylib.h とは別ファイルにして windows.h との衝突を避ける)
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
#endif
