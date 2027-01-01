#!/usr/bin/env python3
"""『巨影峠』の β5 改善メモで入れた物のテスト。

- 追加フォントの上限 (16 組) を超えると「見つからない」ではなく上限のエラー。同じ組の再利用と、無いファイルのエラーは今までどおり
- font_base: なめらかなフォントの大きい字を、大きな絵から描いてくっきり (中間の色の点が減る)
- model の 5 番目を {横, 縦, 奥行き} で。縦だけ伸ばす・回しても太さはそのまま・2 と {2, 2, 2} が同じ・次の model に残らない
- pause_music・resume_music・music_time (音の装置が無い環境では飛ばす)

使い方: python3 tests/kyoei_feedback_test.py [hopla の実行ファイル]   (Linux は xvfb-run などで画面を用意する)
"""
import os, shutil, subprocess, sys, tempfile

HERE = os.path.dirname(os.path.abspath(__file__))
exe = os.path.abspath(sys.argv[1] if len(sys.argv) > 1 else os.path.join(HERE, "..", "build", "linux", "hopla"))
src = open(os.path.join(HERE, "shake_begin3d_test.py"), encoding="utf-8").read()
ns = {}; exec(compile(src[:src.index("def boxes")], "png", "exec"), ns)
read_png = ns["read_png"]
PIXEL = os.path.join(HERE, "data", "pixel-test.ttf")
SMOOTH = os.path.join(HERE, "..", "assets", "fonts", "BIZUDPGothic-Regular.ttf")
BGM = os.path.join(HERE, "..", "games", "PetalDrop", "sounds", "bgm.ogg")

CUBE_OBJ = """v -0.5 -0.5 -0.5
v 0.5 -0.5 -0.5
v 0.5 0.5 -0.5
v -0.5 0.5 -0.5
v -0.5 -0.5 0.5
v 0.5 -0.5 0.5
v 0.5 0.5 0.5
v -0.5 0.5 0.5
vn 0 0 -1
vn 0 0 1
vn -1 0 0
vn 1 0 0
vn 0 -1 0
vn 0 1 0
f 1//1 4//1 3//1
f 1//1 3//1 2//1
f 5//2 6//2 7//2
f 5//2 7//2 8//2
f 1//3 5//3 8//3
f 1//3 8//3 4//3
f 2//4 3//4 7//4
f 2//4 7//4 6//4
f 1//5 2//5 6//5
f 1//5 6//5 5//5
f 4//6 8//6 7//6
f 4//6 7//6 3//6
"""

def run(tmp, name, main, files=(), spec="seconds = 0.3, shots = { 0.2 }"):
    game = os.path.join(tmp, name); os.makedirs(os.path.join(game, "fonts")); os.makedirs(os.path.join(game, "models"))
    for dst, srcf in files:
        os.makedirs(os.path.dirname(os.path.join(game, dst)), exist_ok=True)
        if srcf == "obj": open(os.path.join(game, dst), "w").write(CUBE_OBJ)
        else: shutil.copy(srcf, os.path.join(game, dst))
    open(os.path.join(game, "main.lua"), "w", encoding="utf-8").write(main)
    out = os.path.join(tmp, "out_" + name).replace("\\", "/")
    sp = os.path.join(tmp, "spec_" + name + ".lua")
    open(sp, "w", encoding="utf-8").write("return { %s, out = %r }\n" % (spec, out))
    subprocess.run([exe, "--test", game, sp], timeout=180, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    if not os.path.exists(os.path.join(out, "done.txt")):
        raise SystemExit("FAIL %s: 動かなかった (画面が用意できていない?)" % name)
    rd = lambda f: open(os.path.join(out, f), encoding="utf-8").read() if os.path.exists(os.path.join(out, f)) else ""
    return out, rd("error.txt"), rd("log.txt"), rd("probe.txt").strip().strip('"')

def pixels(out):
    w, h, rows, bpp = read_png(os.path.join(out, "shot1.png"))
    return w, h, lambda x, y: tuple(rows[y][x * bpp:x * bpp + 3])

def bbox(w, h, px, test):
    pts = [(x, y) for y in range(h) for x in range(w) if test(px(x, y))]
    if not pts: return (0, 0)
    xs = [p[0] for p in pts]; ys = [p[1] for p in pts]
    return (max(xs) - min(xs) + 1, max(ys) - min(ys) + 1)

HEAD = 'config = { width = 400, height = 300, background = "#000000"%s }\n'

def main():
    tmp = tempfile.mkdtemp(prefix="hopla_kyoei_")
    fails = []
    try:
        # ---- 1. 追加フォントの上限 ----
        n = 17
        files = [("fonts/%d.ttf" % i, PIXEL) for i in range(1, n + 1)]
        main_lua = HEAD % "" + '''result = {}
function draw()
  if #result > 0 then return end
  for i = 1, %d do
    local ok, e = pcall(text_width, "A", 32, "fonts/" .. i .. ".ttf")
    result[#result + 1] = ok and "ok" or tostring(e)
  end
  local ok = pcall(text_width, "A", 32, "fonts/1.ttf")   -- 一杯のあとでも、読んだ組は使える
  result[#result + 1] = ok and "reuse-ok" or "reuse-ng"
end
''' % n
        _, err, _, probe = run(tmp, "limit", main_lua, files, 'seconds = 0.3, probe = "return table.concat(result, \'|\')"')
        parts = probe.split("|")
        print("フォント 17 組: %s" % [p[:40] for p in parts][-3:])
        if len(parts) != n + 1 or any(p != "ok" for p in parts[:16]): fails.append("16 組目までに読めないフォントがある: %s" % probe[:300])
        elif "16" not in parts[16] or "見つかりません" in parts[16] or "not found" in parts[16]: fails.append("17 組目が上限のエラーになっていない: %s" % parts[16][:200])
        elif parts[17] != "reuse-ok": fails.append("一杯のあとで 1 組目を使い直せない")
        _, err, _, _ = run(tmp, "missing", HEAD % "" + 'function draw() text("A", 0, 0, 20, "white", nil, "fonts/nai.ttf") end\n')
        if "fonts/nai.ttf" not in err or ("見つかりません" not in err and "not found" not in err): fails.append("無いフォントのエラーが変わった: %s" % err[:200])

        # ---- 4. font_base ----
        def blur(base):
            cfg = ', font_base = { ["fonts/mincho.ttf"] = %d }' % base if base else ""
            out, err, _, _ = run(tmp, "base%d" % base, HEAD % cfg + 'function draw() text("巨影", 10, 60, 146, "#FFFFFF", nil, "fonts/mincho.ttf") end\n', [("fonts/mincho.ttf", SMOOTH)])
            if err: fails.append("font_base %d でエラー: %s" % (base, err[:200])); return 0, 0
            w, h, px = pixels(out)
            mid = sum(1 for y in range(h) for x in range(w) if 40 < px(x, y)[0] < 215)
            full = sum(px(x, y)[0] for y in range(h) for x in range(w)) // 255   # 字の量 (白の明るさの合計)
            return mid, full
        m0, f0 = blur(0); m1, f1 = blur(160)
        print("146 の字のふちの中間色の点: font_base なし %d / 160 で %d (字の量 %d / %d)" % (m0, m1, f0, f1))
        if not (m1 < m0 * 0.75): fails.append("font_base = 160 でも大きい字のふちがくっきりしない (%d → %d)" % (m0, m1))
        if abs(f1 - f0) > f0 * 0.2: fails.append("font_base で字の太さ・大きさが大きく変わった (%d → %d)" % (f0, f1))

        # font_base のフォントで字をたくさん (漢字 1500 字) 描いても、文字の絵が大きくなりすぎて止まらない
        # (前は 8192 四方の絵を作り直し続けて「ループが終わりません」で止まっていた。今は 4096 四方に収まるよう字の絵を小さくする)
        many = "".join(chr(c) for c in range(0x4E00, 0x4E00 + 1500))
        lines = [many[i:i + 25] for i in range(0, 1500, 25)]   # 1 行 25 字の文を 60 行 (説明文やセリフの多いゲーム)
        main_lua = HEAD % ', font_base = { ["fonts/m.ttf"] = 160 }' + 'local L = { %s }\nfunction draw() for i, s in ipairs(L) do text(s, 0, i * 5, 4, "white", nil, "fonts/m.ttf") end end\n' % ", ".join('"%s"' % l for l in lines)
        # 速さで決まるテスト (この環境で 前 5.6 秒で止まる / 今 1.8 秒) なので、遅い CI の機械では飛ばす
        if os.environ.get("CI"): print("font_base で漢字 1500 字: CI では飛ばしました (速さで決まるため)")
        else:
            _, err, _, _ = run(tmp, "many", main_lua, [("fonts/m.ttf", SMOOTH)], 'seconds = 0.5, shots = { 0.4 }')
            print("font_base で漢字 1500 字: %s" % ("OK" if not err else err.splitlines()[0]))
            if err: fails.append("font_base のフォントで字をたくさん描くと止まる: " + err[:200])

        # ---- 3. model の軸ごとの大きさ ----
        def model_box(arg, rot, extra=""):
            main_lua = HEAD % "" + '''function draw()
  begin_3d{ x = 0, y = 0, z = 20, look_x = 0, look_y = 0, look_z = 0, ortho = 12, flat = true }
  %s
  model("models/cube.obj", 0, 0, 0, %s, 0, 0, %s, "#FF0000")
  end_3d()
end
''' % (extra, arg, rot)
            out, err, _, _ = run(tmp, "m%d" % len(os.listdir(tmp)), main_lua, [("models/cube.obj", "obj")])
            if err: fails.append("model %s でエラー: %s" % (arg, err[:200])); return None
            w, h, px = pixels(out)
            return bbox(w, h, px, lambda c: c[0] > 150 and c[1] < 90)
        base = model_box("1", 0)
        tall = model_box("{1, 4, 1}", 0)
        side = model_box("{1, 4, 1}", 90)
        two_n = model_box("2", 0); two_t = model_box("{2, 2, 2}", 0)
        named = model_box("{ x = 1, y = 4, z = 1 }", 0)
        after = model_box("1", 0, 'model("models/cube.obj", 100, 0, 0, {1, 4, 1})')   # 前に別の大きさで描いても残らない
        print("model: 1=%s {1,4,1}=%s 回して=%s 2=%s {2,2,2}=%s 名前=%s 後=%s" % (base, tall, side, two_n, two_t, named, after))
        if base and tall and (abs(tall[0] - base[0]) > 2 or abs(tall[1] - base[1] * 4) > 4): fails.append("{1, 4, 1} で縦だけ 4 倍にならない: %s → %s" % (base, tall))
        if base and side and (abs(side[1] - base[1]) > 2 or abs(side[0] - base[0] * 4) > 4): fails.append("{1, 4, 1} を 90 度回すと太さが変わる: %s" % (side,))
        if two_n != two_t: fails.append("2 と {2, 2, 2} の大きさが違う: %s / %s" % (two_n, two_t))
        if named != tall: fails.append("{ x=1, y=4, z=1 } が {1, 4, 1} と違う: %s / %s" % (named, tall))
        if after != base: fails.append("前の model の大きさが次の model に残った: %s / %s" % (after, base))
        _, err, _, _ = run(tmp, "mbad", HEAD % "" + 'function draw() begin_3d{} model("models/cube.obj", 0, 0, 0, {1, "a", 1}) end_3d() end\n', [("models/cube.obj", "obj")])
        if "main.lua:2" not in err or "{1, 4, 1}" not in err: fails.append("model の表のまちがいのエラーが分かりにくい: %s" % err[:200])

        # ---- 6. 音楽の一時停止 ----
        main_lua = HEAD % "" + '''t0 = 0; log = {}
function start() music("sounds/bgm.ogg", 0) end
function update(dt)
  t0 = t0 + dt
  if t0 > 0.6 and not p then p = true; pause_music(); log[#log+1] = music_time() end
  if t0 > 0.7 and not v then v = true; music("sounds/bgm.ogg", 0.2) end   -- 止めている間に音量を変えても止まったまま
  if t0 > 1.3 and not r then r = true; log[#log+1] = music_time(); resume_music() end
  if t0 > 1.9 and not e then e = true; log[#log+1] = music_time() end
end
'''
        _, err, log, probe = run(tmp, "music", main_lua, [("sounds/bgm.ogg", BGM)], 'seconds = 2.1, probe = "return table.concat(log, \' \')"')
        if err: fails.append("音楽でエラー: " + err[:200])
        else:
            vals = [float(v) for v in probe.split()] if probe.strip() else []
            print("music_time (止めた時 / 止めて 0.6 秒後 / 続けて 0.6 秒後): %s" % vals)
            if not vals or vals[0] == 0: print("  (音の装置が無いので音楽のテストは飛ばしました)")
            elif len(vals) != 3 or abs(vals[1] - vals[0]) > 0.05 or vals[2] - vals[1] < 0.3: fails.append("pause_music / resume_music で曲の位置が思ったとおりにならない: %s" % vals)
    finally:
        shutil.rmtree(tmp, ignore_errors=True)
    for f in fails: print("FAIL", f)
    print("%d failure(s)" % len(fails))
    sys.exit(1 if fails else 0)

main()
