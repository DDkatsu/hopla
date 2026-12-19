#ifndef HOPLA_HELP_H
#define HOPLA_HELP_H
#include <stdbool.h>
#include "raylib.h"
// ヘルプの画面 (使い方・命令の一覧・エラーの直し方など)
// page: "start" "screen" "script" "api" "errors" "keys" "faq" "about" (NULL なら前に見ていたページ)
// anchor: そのページの中の項目 (命令の名前やエラーの種類)。NULL ならページの先頭
void help_open(const char *page, const char *anchor);
bool help_is_open(void);
void help_close(void);
// エディタの一番上に描く (座標は論理座標)
void help_draw(float W, float H, Vector2 mouse, bool pressed, bool down, bool released);
#endif
