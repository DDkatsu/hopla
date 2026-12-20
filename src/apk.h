// Android の apk を作る (ひな形の apk にゲームを詰めて、名前を変えて、署名する)
#pragma once
#include <stddef.h>
#include <stdbool.h>

typedef struct { const char *name; const unsigned char *data; size_t len; } ApkFile;

// tmpl: ひな形の apk の中身。add: 足す・差しかえるファイル (同じ名前があれば差しかえ)
// label: ホーム画面に出る名前 / package: アプリの ID (例 com.hopla.game.mygame)
// orientation: 6 = 横 (sensorLandscape) / 7 = 縦 (sensorPortrait) / -1 = そのまま。versionCode: 0 ならそのまま
// keyPath: 署名のかぎのファイル。無ければ作って保存する (同じかぎで署名しないと上書きインストールできない)
// 成功すると *out に apk の中身 (free で解放) を入れて true
bool apk_build(const unsigned char *tmpl, size_t tmplLen, const ApkFile *add, int addN,
               const char *label, const char *package, int orientation, int versionCode, const char *keyPath,
               unsigned char **out, size_t *outLen, char *err, size_t errCap);

// 題名から アプリの ID を作る (英数字以外は落とす)
void apk_package_from_title(const char *title, char *out, size_t cap);
