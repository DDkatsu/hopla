#ifndef HOPLA_ERRHELP_H
#define HOPLA_ERRHELP_H
#include <stddef.h>
// Lua のエラーを調べて、初心者向けの説明を作る
typedef struct {
    char id[32];          // エラーの種類 (言語ファイルの err[id])
    char file[256];       // 起きたファイル (例: scripts/player.lua)。分からなければ ""
    int line;             // 行 (分からなければ 0)
    char name[64];        // 関係する名前 (変数名など)
    char suggest[64];     // つづり間違いの候補
    char code[256];       // その行のコード
    char message[1024];   // 場所を除いたもとのメッセージ
    char raw[1024];       // もとのメッセージの1行目
} ErrInfo;
// rootDir: ゲームのフォルダ (その行のコードを読むため。NULL でもよい)
void err_analyze(const char *msg, const char *rootDir, ErrInfo *e);
// srcText: そのファイルの中身 (スクリプトエディタで書いている途中の文など)
void err_analyze_text(const char *msg, const char *srcText, ErrInfo *e);
// part 1: 題名 2: 何が起きたか 3: 直し方
void err_text(const ErrInfo *e, int part, char *out, size_t n);
void err_suggest_text(const ErrInfo *e, char *out, size_t n);
#endif
