#ifndef HOPLA_PHYSICS_H
#define HOPLA_PHYSICS_H
#include "lua.h"
// 2D 物理 (Box2D)。physics.c
void physics_register(lua_State *l);
void physics_reset(void);   // ゲームの読み直し・終わり・シーン切りかえで 世界を片付ける
#endif
