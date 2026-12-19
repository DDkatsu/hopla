#ifndef HOPLA_I18N_H
#define HOPLA_I18N_H
// 多言語の仕組み
// 画面の文字は日本語の文をそのまま鍵にして T("保存") のように書く。
// 訳は lang/<言語>.lua にあり、ビルド時に exe に埋め込まれる。
// exe の横の lang フォルダに .lua を置くと、言語の追加や訳の上書きができる。

void i18n_init(const char *code);         // code が NULL / "" ならシステムの言語
void i18n_set(const char *code);
const char *i18n_current(void);           // 例: "ja", "en", "zh-Hans"
const char *i18n_system(void);
int i18n_count(void);
const char *i18n_code(int i);
const char *i18n_name(int i);              // その言語自身での名前 (例: "English", "한국어")
const char *T(const char *ja);              // 画面の文字
const char *TD(const char *section, const char *key);       // help / api などの長い文 (無ければ NULL)
const char *TE(const char *id, int part);  // エラーの説明 err[id][part] (1 題名, 2 何が起きたか, 3 直し方)
#endif
