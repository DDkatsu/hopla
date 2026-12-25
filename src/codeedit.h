#ifndef HOPLA_CODEEDIT_H
#define HOPLA_CODEEDIT_H
#include <stdbool.h>
#include "raylib.h"
enum { CODE_NONE, CODE_SAVED, CODE_CLOSED, CODE_EXTERNAL, CODE_HELP };
bool code_open(const char *file, const char *name);
bool code_is_open(void);
const char *code_path(void);
bool code_close(void);        // 保存できなかった時は false (開いたまま)
const char *code_status(void);
void code_close_anyway(void);   // 別のプロジェクトを開く時など  // 最後に出した知らせ
void code_save(void);
// その行へ移って赤く印を付ける (ゲームで起きたエラーの場所)
void code_goto(int line, const char *note);
// CODE_HELP の時に開くヘルプのページと言葉
const char *code_help_page(void);
const char *code_help_word(void);
// エディタの領域 A に描いて入力を処理する。戻り値は CODE_*
// find("…") / image("…") / sound("…") / change_scene("…") の中で出す候補 (kind: 0 オブジェクト 1 画像 2 音 3 シーン 4 すべてのシーンの物の名前 5 グループ)。
// code_draw の前に毎回渡す (名前は code_draw の中で写して使う)
void code_set_names(int kind, const char *const *names, int n);
int code_draw(Rectangle A, Vector2 mouse, bool pressed, bool down, bool released, bool input, bool allowExternal);
#endif
