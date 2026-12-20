#ifndef HOPLA_EFFECTS_H
#define HOPLA_EFFECTS_H
#include <stdbool.h>
#include "raylib.h"
#include "lua.h"
extern float fx_alpha;   // これから描く物の透明度 (getColor が掛ける)
void fx_register(lua_State *l, const char *(*readFile)(const char *), Color (*getColor)(lua_State *, int, Color));
void fx_reset(void);
void fx_update(float dt);
void fx_draw_background(int w, int h);
void fx_begin_shake(void);
void fx_end_shake(void);
void fx_shake_offset(float *x, float *y);   // このフレームの揺れ (3D のカメラも揺らすため)
bool fx_post_begin(int w, int h);
void fx_post_end(void);
void fx_end_frame(void);   // 描き終わりの後片付け
Texture2D fx_apply_waves(Texture2D src, int w, int h);   // 衝撃波があれば歪めた絵を返す
#endif
