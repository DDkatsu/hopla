#ifndef HOPLA_APIDOC_H
#define HOPLA_APIDOC_H
// スクリプトで使える命令の一覧 (ヘルプ・入力候補・「もしかして」に使う)
// 説明文は言語ファイルの api[name] にある
enum { AC_EVENT, AC_FIELD, AC_DRAW, AC_INPUT, AC_OBJECT, AC_MOTION, AC_EFFECT, AC_CARD, AC_GAME, AC_PHYS, AC_3D, AC_NET, AC_SOUND, AC_OTHER, AC_LUA, AC_COUNT };
typedef struct { const char *name, *sig, *example; int cat; } ApiDoc;
extern const ApiDoc API_DOCS[];
extern const int API_DOC_COUNT;
const char *api_cat_name(int cat);              // 分類の名前 (訳した文字)
const ApiDoc *api_find(const char *name, int len);   // まとめて書いた2つ目の名前 (json_decode など) でも見つかる
int api_alias_count(void);                       // その「2つ目の名前」の数と名前 (入力候補用)
const char *api_alias_name(int i);
// 似た名前を探す (つづり間違い用)。見つからなければ NULL
const char *api_similar(const char *name);
int api_name_dist(const char *a, const char *b);   // つづりの近さ (小さいほど近い)
const char *api_similar_in(const char *name, const char *src);   // スクリプト内の名前も候補にする
#endif
