#ifndef HOPLA_UPDATE_H
#define HOPLA_UPDATE_H
#include <stdbool.h>
// 新しい版のお知らせ (GitHub の Release を 1 日 1 回見に行く)
void update_check_start(long long *lastCheck);   // 前に調べた時刻 (秒)。調べたら今の時刻に書きかえる
const char *update_new_version(void);            // 新しい版があれば "0.14.0" など。無ければ NULL
const char *update_page_url(void);               // ダウンロードのページ
int update_compare(const char *a, const char *b); // a<b で -1, 同じ 0, a>b で 1
const char *update_pretty(const char *v);      // "1.0.0-beta.1" → "1.0.0 β1"
#endif
