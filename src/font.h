#ifndef HOPLA_FONT_H
#define HOPLA_FONT_H
#include "raylib.h"
// 使われた文字だけを都度アトラスにするフォント (日本語・中国語・韓国語なども混ぜて表示できる)
// lang: 字形を優先する言語 ("ja", "zh-Hans", "ko" など)。NULL なら日本語
void font_init(const char *gameDir, int baseSize, const char *lang);
void font_draw(const char *s, float x, float y, float size, Color c);
void ime_draw(float x, float y, float h, float size);   // 日本語入力の変換中の文字を描く
void font_set_bold(int on);
Vector2 font_measure(const char *s, float size);
void font_prepare(const char *s);   // 長い文章を描く前に、使う字をまとめて覚えさせる (速くなるだけ)
void font_free(void);
// エディタ用: シーンの文字をゲームと同じプロジェクトのフォント (font.ttf) で描く・測る
void font_game_init(const char *gameDir, const char *lang, int pixel, int base);   // pixel: font_pixel、base: font_base (0 = いつも)
void font_use_game(int on);
int font_game_loaded(void);
// ゲームが使う ほかのフォントのファイル (text の 7 番目)。pixel > 0 ならドットフォント (em = pixel 点、にじませない)
//   base (16〜256) は なめらかな字の絵を作る大きさ (大きい見出しをくっきり。0 = いつもの 48)
//   返す番号を font_use に渡すと その組で描く・測る (-1 でいつもの組)。エラーは下の FONT_ERR_*
#define MAX_XFONTS 16
#define FONT_ERR_READ (-1)
#define FONT_ERR_MISSING (-2)
#define FONT_ERR_LIMIT (-3)
int font_load_file(const char *path, int pixel, int base);
void font_use(int idx);
void font_free_files(void);   // ゲームの終わりに
#include <stdbool.h>
// 幅 maxW で折り返して描く (draw=false なら測るだけ)。使った高さを返す
float font_draw_wrapped(const char *s, float x, float y, float maxW, float size, float lineH, Color c, bool draw);
#endif
