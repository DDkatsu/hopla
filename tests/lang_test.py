#!/usr/bin/env python3
"""言語 (tr・set_language・language_button) のテスト。

ゲームのフォルダに lang/en.lua を置いたゲームを --test で動かして確かめる:
  1. OS の言語 (HOPLA_LANG) が en なら英語で始まる。知らない言語 (xx) の人は英語、ja なら元の文
  2. tr の {1} {2}、訳の無い文は元のまま (ログに1回だけ知らせる)
  3. 文字のオブジェクトの text は tr を書かなくても訳される
  4. language_button を押すと次の言語に変わり、true を返す
  5. set_language に無い言語を渡すと、呼んだ行を指すエラー
  6. main.lua だけの形 (project.lua なし) でも動く

使い方: python3 tests/lang_test.py [hopla の実行ファイル]   (Linux は xvfb-run などで画面を用意する)
"""
import os, shutil, subprocess, sys, tempfile

exe = os.path.abspath(sys.argv[1] if len(sys.argv) > 1 else os.path.join(os.path.dirname(__file__), "..", "build", "linux", "hopla"))

MAIN = r'''
local frames, clicked = 0, false
function start()
  print("START", language(), table.concat(languages(), ","), language_name())
  print("TR", tr("はじめる"), tr("スコア {1} / {2}", 12, 30), tr("ないもの"), tr("ないもの"))
  print("OBJ", __tr_obj("はじめる"))
  print("EMPTY[" .. tr("") .. "][" .. tr("  ") .. "]")
  local ok, e = pcall(function() set_language("zz") end)
  print("BAD", ok, e)
end
function draw()
  frames = frames + 1
  if language_button(10, 10, 20) then clicked = true end
  if frames == 40 then print("AFTER", language(), clicked) end
end
'''
EN = 'return { ["はじめる"] = "Start", ["スコア {1} / {2}"] = "Score {1} of {2}" }\n'

def run(game, tmp, name, lang, inp="{}"):
    out = os.path.join(tmp, "out_" + name)
    spec = os.path.join(tmp, "spec_" + name + ".lua")
    with open(spec, "w", encoding="utf-8") as f:
        f.write("return { seconds = 1, out = %r, input = %s }\n" % (out.replace("\\", "/"), inp))
    env = dict(os.environ, HOPLA_LANG=lang, HOME=os.path.join(tmp, "home_" + name))
    subprocess.run([exe, "--test", game, spec], timeout=120, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, env=env)
    if not os.path.exists(os.path.join(out, "done.txt")):
        return None, "%s: --test が終わらなかった (画面が用意できていない?)" % name
    err = os.path.join(out, "error.txt")
    if os.path.exists(err):
        return None, "%s: エラーで止まった: %s" % (name, open(err, encoding="utf-8", errors="replace").read()[:300])
    return open(os.path.join(out, "log.txt"), encoding="utf-8", errors="replace").read(), None

def main():
    tmp = tempfile.mkdtemp(prefix="hopla_lang_")
    fails = []
    try:
        g = os.path.join(tmp, "game")
        os.makedirs(os.path.join(g, "lang"))
        open(os.path.join(g, "main.lua"), "w", encoding="utf-8").write(MAIN)
        open(os.path.join(g, "lang", "en.lua"), "w", encoding="utf-8").write(EN)
        checks = [
            ("en", "en-US", "{}", ["START en ja,en English", "TR Start Score 12 of 30 ないもの ないもの", "OBJ Start",
                                  "BAD false", "lang/zz.lua", "AFTER en false", "EMPTY[][  ]"]),
            ("ja", "ja-JP", "{}", ["START ja ja,en 日本語", "TR はじめる スコア 12 / 30 ないもの", "OBJ はじめる"]),
            ("unknown", "xx", "{}", ["START en "]),
            ("button", "en", "{ { at = 0.3, x = 30, y = 20 } }", ["AFTER ja true"]),
        ]
        for name, lang, inp, wants in checks:
            log, err = run(g, tmp, name, lang, inp)
            if err: fails.append(err); continue
            for w in wants:
                if w not in log: fails.append("%s: log に %r が無い: %s" % (name, w, log[:400]))
            notes = [l for l in log.splitlines() if "ないもの" in l and "TR " not in l]   # エンジンの知らせは OS の言語で出る
            if name == "en" and len(notes) != 1:
                fails.append("en: 訳の抜けの知らせが1回ではない: %s" % log[:400])
            if name == "en" and any(("\"\"" in l or "「」" in l or "\"  \"" in l) and "EMPTY" not in l for l in log.splitlines()):
                fails.append("en: 空の文で訳の抜けを知らせた: %s" % log[:400])
            if name == "ja" and any("ないもの" in l and "TR " not in l for l in log.splitlines()):
                fails.append("ja: 元の言語なのに訳の抜けを知らせた")
        # project.lua の language で元の言語を変えられる
        open(os.path.join(g, "project.lua"), "w", encoding="utf-8").write('return { title = "t", width = 320, height = 200, language = "en" }\n')
        os.rename(os.path.join(g, "lang", "en.lua"), os.path.join(g, "lang", "ja.lua"))
        log, err = run(g, tmp, "base_en", "fr")
        if err: fails.append(err)
        elif "START en en,ja English" not in log: fails.append("base_en: 元の言語が en にならない: %s" % log[:300])
    finally:
        shutil.rmtree(tmp, ignore_errors=True)
    for f in fails: print("FAIL", f)
    print("%d failure(s)" % len(fails))
    return 1 if fails else 0

sys.exit(main())
