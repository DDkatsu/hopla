#!/bin/sh
# Web 版 (スマホ・ブラウザ) のエンジンを作り直して web/hopla.js に置く。Emscripten (emcc) が要る
#   エンジンの C や prelude.lua を変えたら実行して、web/hopla.js もコミットする
#   (GitHub の自動ビルドには Emscripten が無いので、出来上がりをリポジトリに入れておく)
set -e
ROOT=$(cd "$(dirname "$0")/.." && pwd)
command -v emcc >/dev/null || { echo "emcc がありません (emsdk の emsdk_env.sh を読み込んでください)"; exit 1; }
cd "$ROOT"
./build.sh web
cp build/web/hopla.js web/hopla.js
ls -la web/hopla.js
