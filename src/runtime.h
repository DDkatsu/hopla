#ifndef HOPLA_RUNTIME_H
#define HOPLA_RUNTIME_H
#define HOPLA_VERSION "1.0.0-beta.3"
int run_game(const char *dir);
// AI などからの自動テスト。spec.lua の内容は runtime.c の「自動テスト」の節を参照
int run_game_test(const char *dir, const char *specPath);
// エディタの中でゲームを動かす時用 (iPad など別プロセスを起動できない環境)
int game_begin(const char *dir, int embedded);
int game_frame(void);
void game_end(void);
// InitWindow の代わり。窓 (OpenGL) を作れない時は、ぼかし (MSAA) を切ってもう一度試し、
// それでもだめなら理由と対処を知らせて 0 を返す (落ちずに終われるように)
int hopla_init_window(int w, int h, const char *title, unsigned int flags, int quiet);
const char *hopla_key_name(int i);      // キーの名前の一覧 (範囲外は NULL)
int hopla_key_valid(const char *name);  // key("…") に使える名前なら 1
#endif
