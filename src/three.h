#ifndef HOPLA_THREE_H
#define HOPLA_THREE_H
#include "raylib.h"
#include "lua.h"
// 3D の描画 (begin_3d 〜 end_3d)。three.c
void three_register(lua_State *l, Texture2D *(*tex)(lua_State *, const char *), Color (*color)(lua_State *, int, Color),
                    const char *(*path)(const char *), void (*size)(int *, int *));
void three_frame_end(void);   // end_3d を忘れていても 描き終わりで閉じる
void three_reset(void);
extern float three_mouse_scale;   // 窓の点 → ゲーム画面の点 (runtime が毎フレーム入れる)       // ゲームの終わり・読み直しで 3Dモデルを片付ける
// スマホ: 指で触っている間は mouse_move に タップの指の動き (窓の点) を返す (runtime が毎フレーム入れる)
extern int three_touch_on;
extern float three_touch_dx, three_touch_dy;
#endif
