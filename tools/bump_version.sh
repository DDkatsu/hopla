#!/bin/sh
# バージョン X.Y.Z の Y を1つ上げて Z を 0 に戻す (定期改良で GitHub に入れるたびに使う)
#   tools/bump_version.sh        → 0.1.0 → 0.2.0 のように上げて、新しい番号を表示
#   tools/bump_version.sh 1.0.0  → 指定した番号にする
# 番号の元は src/runtime.h の HOPLA_VERSION。ほかの場所もここで書き換える
set -e
ROOT=$(cd "$(dirname "$0")/.." && pwd)
OLD=$(sed -n 's/^#define HOPLA_VERSION "\(.*\)"/\1/p' "$ROOT/src/runtime.h")
if [ -n "$1" ]; then NEW=$1
else NEW=$(echo "$OLD" | awk -F. '{ printf "%d.%d.0", $1, $2 + 1 }'); fi
sed -i "s/^#define HOPLA_VERSION \".*\"/#define HOPLA_VERSION \"$NEW\"/" "$ROOT/src/runtime.h"
sed -i "s/MACOSX_BUNDLE_SHORT_VERSION_STRING \"[0-9.]*\"/MACOSX_BUNDLE_SHORT_VERSION_STRING \"$NEW\"/" "$ROOT/CMakeLists.txt"
sed -i "1s/^# Hopla v[0-9.]*/# Hopla v$NEW/" "$ROOT/README.md"
sed -i "s/placeholder: v[0-9.]*/placeholder: v$NEW/" "$ROOT/.github/ISSUE_TEMPLATE/bug_report.yml"
echo "$NEW"
