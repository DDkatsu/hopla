#ifndef HOPLA_RUNTIME_H
#define HOPLA_RUNTIME_H
#define HOPLA_VERSION "1.0.0-beta.1"
int run_game(const char *dir);
// エディタの中でゲームを動かす時用 (iPad など別プロセスを起動できない環境)
int game_begin(const char *dir, int embedded);
int game_frame(void);
void game_end(void);
#endif
