#ifndef HOPLA_NET_H
#define HOPLA_NET_H
#include "lua.h"
// オンライン対戦の通信 (WebSocket)。net.c
void net_register(lua_State *l);
void net_reset(void);   // ゲームの読み直し・終わりで 切る
#endif
