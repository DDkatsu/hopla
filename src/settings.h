#ifndef HOPLA_SETTINGS_H
#define HOPLA_SETTINGS_H
#include <stdbool.h>
// エディタのオプション (ドキュメント/Hopla/settings.lua に保存)
typedef struct {
    char lang[16];        // "" = OS の言語に合わせる
    float uiScale;        // 0 = 自動 (画面の表示倍率に合わせる)
    float textScale;      // 文字の大きさ 0.9 〜 1.3
    int codeFont;         // スクリプトエディタの文字の大きさ
    int grid;             // マス目の大きさ
    bool autosave;        // 自動保存
    bool showTips;        // 下にヒントを出す
    bool checkBeforeRun;  // 実行の前に書き間違いを調べる
    bool autocomplete;    // スクリプトの入力候補
    bool welcomeDone;     // 初回の案内を見た
    bool checkUpdate;     // 新しい版が出たら知らせる
    long long updateChecked; // 最後に新しい版を調べた時刻 (秒)
    char recent[8][1024]; // ドキュメント/Hopla の外で開いたプロジェクト (新しい順)。起動画面の一覧に出す
    int recentN;
} Settings;
extern Settings g_set;
const char *settings_dir(void);   // ドキュメント/Hopla
// 保存できなかった時の予備: ドキュメント/Hopla/rescue/<name> に書く。成功で 1
int settings_rescue(const char *name, const char *text);
void settings_load(void);
void settings_save(void);
float settings_ui_scale(void);
void settings_add_recent(const char *dir);   // 外のプロジェクトを開いた時に呼ぶ (先頭に足して保存)    // 自動のときは実際の倍率を返す
#endif

// ---- 画面の大きさ (UI の拡大率) ----
// エディタは「論理座標」で描き、描く直前に g_uiScale 倍する
extern float g_uiScale;
void ui_apply_scale(void);                               // BeginDrawing / EndMode2D の後に呼ぶ
void ui_clip_begin(float x, float y, float w, float h);  // 入れ子にできる切り抜き (論理座標)
void ui_clip_end(void);
