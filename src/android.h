// Android 版の準備 (android.c)
#pragma once
const char *android_prepare(void);   // ゲームを内部フォルダに広げて、そのフォルダを返す
const char *android_data_dir(void);  // セーブなどを書く内部フォルダ
const char *android_lang(void);      // 端末の言語 (ja / en / zh-Hans ...)
void android_safe_insets(float sw, float sh, float *l, float *t, float *r, float *b);   // 戻る・ホームの帯や切り欠きで隠れる幅 (画面の点)
