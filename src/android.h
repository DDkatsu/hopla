// Android 版の準備 (android.c)
#pragma once
const char *android_prepare(void);   // ゲームを内部フォルダに広げて、そのフォルダを返す
const char *android_data_dir(void);  // セーブなどを書く内部フォルダ
const char *android_lang(void);      // 端末の言語 (ja / en / zh-Hans ...)
