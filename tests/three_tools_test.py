#!/usr/bin/env python3
"""3D の道具と自動テストの道具のテスト (2027-01 に足した分)。

・ray_from_screen / ground_at が to_screen_3d の逆になるか
・particles_3d / float_text_3d / shadow_3d / glow_3d / cube の pitch・roll / begin_3d の light が止まらずに動くか
・sound の 3 番目 (高さ) と、へんな値 (NaN・大きすぎ) で止まらないか (音の装置が無くても通る)
・--test の bot (関数と文字)・speed・長い seconds・129 個以上の input

使い方: python3 tests/three_tools_test.py [hopla の実行ファイル]   (Linux は xvfb-run などで画面を用意する)
"""
import os, shutil, subprocess, sys, tempfile, wave, struct

exe = os.path.abspath(sys.argv[1] if len(sys.argv) > 1 else os.path.join(os.path.dirname(__file__), "..", "build", "linux", "hopla"))

GAME = r'''
config = { width = 480, height = 320, antialias = true }
x, jumps, draws, result = 0, 0, 0, nil
function update(dt)
  if key("right") then x = x + 100 * dt end
  if key_pressed("space") then jumps = jumps + 1 end
  if time() > 0.1 and time() < 0.12 then
    particles_3d(0, 1, 0, "explosion")
    particles_3d(1, 1, 0, "sparks", "red", 5)
    float_text_3d("+100", 0, 2, 0, "yellow", 24)
    sound("sounds/beep.wav", 0.5, 2)
    sound("sounds/beep.wav", 0 / 0, 100)
    sound("sounds/beep.wav")
  end
end
function draw()
  draws = draws + 1
  begin_3d{ x = 1, y = 6, z = 12, yaw = 20, pitch = -25, roll = 5, fov = 60, light = { -1, 0.5, 0.2 }, ambient = 0.3, light_color = "#FFB080" }
  plane(0, 0, 0, 20, 20, "#406030")
  shadow_3d(0, 0, 2, 0.5)
  cube(0, 0.5, 0, 1, 1, 1, "#8080ff", 30, 20, 10)
  cube_line(0, 0.5, 0, 1, 1, 1, "white", 30, 20, 10)
  glow_3d(true) sphere(2, 1, 0, 0.5, "#ffee66") glow_3d(false)
  end_3d()
end
function draw_ui()
  if result then return end
  local out = {}
  for _, p in ipairs{ {2, 0, -3}, {-4, 0, 5}, {0, 1.5, 0} } do
    local sx, sy = to_screen_3d(p[1], p[2], p[3])
    local gx, gz = ground_at(sx, sy, p[2])
    local ox, oy, oz, dx, dy, dz = ray_from_screen(sx, sy)
    local hit = ray_hit_sphere(ox, oy, oz, dx, dy, dz, p[1], p[2], p[3], 0.2)
    out[#out + 1] = (math.abs(gx - p[1]) < 0.01 and math.abs(gz - p[3]) < 0.01 and hit) and "ok" or "bad"
  end
  out[#out + 1] = ground_at(240, 0, 0) == nil and "ok" or "bad"   -- 空を指すと nil
  result = table.concat(out, " ")
end
'''

def run(tmp, name, spec_body):
    out = os.path.join(tmp, "out_" + name).replace("\\", "/")
    spec = os.path.join(tmp, "spec_" + name + ".lua")
    open(spec, "w", encoding="utf-8").write("return { out = %r, %s }\n" % (out, spec_body))
    subprocess.run([exe, "--test", os.path.join(tmp, "game"), spec], timeout=300, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    if not os.path.exists(os.path.join(out, "done.txt")):
        return None, "--test が終わらなかった (画面が用意できていない?)"
    if os.path.exists(os.path.join(out, "error.txt")):
        return None, "エラー: " + open(os.path.join(out, "error.txt"), encoding="utf-8").read()[:400]
    return open(os.path.join(out, "probe.txt"), encoding="utf-8").read(), None

def main():
    tmp = tempfile.mkdtemp(prefix="hopla_3dtools_")
    fails = []
    try:
        g = os.path.join(tmp, "game"); os.makedirs(os.path.join(g, "sounds"))
        open(os.path.join(g, "main.lua"), "w", encoding="utf-8").write(GAME)
        w = wave.open(os.path.join(g, "sounds", "beep.wav"), "wb"); w.setnchannels(1); w.setsampwidth(2); w.setframerate(22050)
        w.writeframes(b"".join(struct.pack("<h", (i * 97) % 4000 - 2000) for i in range(4000))); w.close()

        p, err = run(tmp, "tools", 'seconds = 0.5, probe = "return result"')
        if err: fails.append("3D の道具: " + err)
        elif p.strip() != '"ok ok ok ok"': fails.append("ray_from_screen / ground_at が to_screen_3d の逆にならない: " + p)

        inputs = ", ".join("{ at = %.2f, key = 'space', hold = 0.05 }" % (i * 0.5) for i in range(300))
        p, err = run(tmp, "bot", "seconds = 200, speed = 8, input = { %s }, "
                     "bot = function(t, frame) if x < 300 then bot_key('right') end end, "
                     'probe = "return { x = math.floor(x + 0.5), jumps = jumps, draws = draws }"' % inputs)
        if err: fails.append("bot と speed: " + err)
        else:
            if "x=300" not in p: fails.append("bot の bot_key が効いていない: " + p)
            if "jumps=300" not in p: fails.append("129 個以上の input が効いていない: " + p)
            d = int(p.split("draws=")[1].split("}")[0].split(",")[0])
            if not (1400 <= d <= 1600): fails.append("speed = 8 で描く回数が 1/8 にならない: " + p)

        p, err = run(tmp, "botstr", "seconds = 2, bot = \"if t < 1 then bot_key('right') end\", probe = \"return math.floor(x + 0.5)\"")
        if err: fails.append("文字の bot: " + err)
        elif p.strip() != "100": fails.append("文字の bot が 1 秒だけ右を押していない: " + p)
    finally:
        shutil.rmtree(tmp, ignore_errors=True)
    for f in fails: print("FAIL", f)
    print("%d failure(s)" % len(fails))
    sys.exit(1 if fails else 0)

main()
