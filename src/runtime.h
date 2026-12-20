#ifndef HOPLA_RUNTIME_H
#define HOPLA_RUNTIME_H
#define HOPLA_VERSION "0.12.0"
int run_game(const char *dir);
// エディタの中でゲームを動かす時用 (iPad など別プロセスを起動できない環境)
int game_begin(const char *dir, int embedded);
int game_frame(void);
void game_end(void);
#endif
