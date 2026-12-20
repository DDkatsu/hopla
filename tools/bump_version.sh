#!/bin/sh
# バージョン X.Y.Z を上げる (運用ルール: 改良を入れたら Y、バグ修正だけなら Z)
#   tools/bump_version.sh        → 0.1.0 → 0.2.0 (Y を1つ上げて Z を 0 に)
#   tools/bump_version.sh fix    → 0.2.0 → 0.2.1 (Z を1つ上げる)
#   tools/bump_version.sh 1.0.0-beta.1 → 指定した番号にする
# ベータ版 (1.0.0-beta.1 のように -beta.N が付いている) の間は、改良でも修正でも N を1つ上げる
#   1.0.0-beta.1 → 1.0.0-beta.2。正式版にするときは tools/bump_version.sh 1.0.0
# 番号の元は src/runtime.h の HOPLA_VERSION。ほかの場所もここで書き換える
set -e
ROOT=$(cd "$(dirname "$0")/.." && pwd)
OLD=$(sed -n 's/^#define HOPLA_VERSION "\(.*\)"/\1/p' "$ROOT/src/runtime.h")
case "$1" in
  ""|fix)
    case "$OLD" in
      *-beta.*) NEW=$(echo "$OLD" | awk -F'-beta.' '{ printf "%s-beta.%d", $1, $2 + 1 }') ;;
      *) if [ "$1" = fix ]; then NEW=$(echo "$OLD" | awk -F. '{ printf "%d.%d.%d", $1, $2, $3 + 1 }')
         else NEW=$(echo "$OLD" | awk -F. '{ printf "%d.%d.0", $1, $2 + 1 }'); fi ;;
    esac ;;
  *) NEW=$1 ;;
esac
CORE=${NEW%%-*}                                  # 1.0.0-beta.1 → 1.0.0 (数字だけが要る所に使う)
BETA=$(echo "$NEW" | sed -n 's/.*-beta\.\([0-9]*\)$/\1/p')
COMMA=$(echo "$CORE" | awk -F. '{ printf "%d,%d,%d,%d", $1, $2, $3, '"${BETA:-0}"' }')
V='[0-9A-Za-z.-]*'
sed -i "s/^#define HOPLA_VERSION \".*\"/#define HOPLA_VERSION \"$NEW\"/" "$ROOT/src/runtime.h"
sed -i "s/MACOSX_BUNDLE_SHORT_VERSION_STRING \"$V\"/MACOSX_BUNDLE_SHORT_VERSION_STRING \"$CORE\"/" "$ROOT/CMakeLists.txt"
sed -i "1s/^# Hopla v$V/# Hopla v$NEW/" "$ROOT/README.md" "$ROOT/README.en.md"
sed -i "s/placeholder: v$V/placeholder: v$NEW/" "$ROOT/.github/ISSUE_TEMPLATE/bug_report.yml"
# exe のプロパティに出る版
sed -i "s/^FILEVERSION .*/FILEVERSION $COMMA/; s/^PRODUCTVERSION .*/PRODUCTVERSION $COMMA/" "$ROOT/src/hopla.rc"
sed -i "s/VALUE \"FileVersion\", \".*\"/VALUE \"FileVersion\", \"$NEW\"/; s/VALUE \"ProductVersion\", \".*\"/VALUE \"ProductVersion\", \"$NEW\"/" "$ROOT/src/hopla.rc"
echo "$NEW"
