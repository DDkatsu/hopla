-- 全部クリアした画面
local best, new_best
function start()
  darkness(0)
  background_effect("stars", "#2A3A6A", "#0A0F20", 0.5)
  weather("petals", 0.6)
  music("sounds/bgm.ogg", 0.25)
  local run = _G.run or { time = 0, total_fireflies = 0 }
  best = load_save("best_time")
  if not best or run.time < best then best = run.time; new_best = true; save("best_time", best) end
  local bf = load_save("best_fireflies", 0)
  if run.total_fireflies > bf then save("best_fireflies", run.total_fireflies) end
  every(0.6, function() particles(random(100, width() - 100), random(100, 400), "confetti") end)
end

function update(dt)
  if key_pressed("enter") then change_scene("title") end
end

-- 背景の松 (三角を3段重ねる)
local function pine(x, base, h, col)
  for k = 0, 2 do
    local w = h * (0.42 - k * 0.09)
    local y = base - h * (0.18 + k * 0.27)
    triangle(x, y - h * 0.42, x - w, y, x + w, y, col)
  end
  rect(x - h * 0.03, base - h * 0.2, h * 0.06, h * 0.2, col)
end

function draw()
  local run = _G.run or { time = 0, total_fireflies = 0 }
  local W, H = width(), height()
  local cx = W / 2
  local t = time()
  local function c(s, y, size, col) text(s, cx - text_width(s, size) / 2, y, size, col, "#101828") end
  -- 奥の森と地面。灯りのもどった森なので、ランタンが地面にならぶ
  for i = 0, 22 do pine(i * 62 + 10, 580 - (i * 37 % 5) * 6, 150 + (i * 53 % 7) * 12, "#162038") end
  for i = 0, 15 do pine(i * 92 - 30, 580, 190 + (i * 71 % 5) * 18, "#0F172B") end
  rect(0, 560, W, H - 560, "#0E1424"); rect(0, 560, W, 6, "#1C3328"); rect(0, 560, W, 2, "#2E5240")
  for i = 0, 5 do
    local lx = 120 + i * 208
    for k = 1, 8 do set_alpha(0.03); circle(lx + 24, 530, 18 + k * 12, "#FFB45A") end
    set_alpha(1)
    image("images/lantern_lit.png", lx, 496, 4)
  end
  image("images/hero_stand.png", cx - 32, 496, 4)
  -- ほたるが舞う
  for i = 1, 20 do
    local fx = (i * 173 + t * (10 + i % 5 * 4)) % (W + 40) - 20
    local fy = 200 + (i * 97 % 320) + math.sin(t * 1.3 + i) * 18
    local a = 0.5 + 0.5 * math.sin(t * 2.5 + i * 1.7)
    set_alpha(0.18 * a); circle(fx, fy, 10, "#D8FF7A")
    set_alpha(0.4 + 0.6 * a); circle(fx, fy, 3, "#F6FF9E")
  end
  set_alpha(1)
  c(tr("森に灯りがもどった!"), 80, 64, "#FFE08A")
  -- 結果の札
  local bw, bh, by = 520, new_best and 190 or 150, 190
  set_alpha(0.8); rect(cx - bw / 2 + 16, by, bw - 32, bh, "#0B1222"); rect(cx - bw / 2, by + 16, bw, bh - 32, "#0B1222")
  circle(cx - bw / 2 + 16, by + 16, 16, "#0B1222"); circle(cx + bw / 2 - 16, by + 16, 16, "#0B1222")
  circle(cx - bw / 2 + 16, by + bh - 16, 16, "#0B1222"); circle(cx + bw / 2 - 16, by + bh - 16, 16, "#0B1222")
  set_alpha(1)
  c(tr("クリアタイム {1}", string.format("%d:%04.1f", math.floor(run.time / 60), run.time % 60)), by + 24, 36, "white")
  local ff = tr("あつめた ほたる {1} ひき", run.total_fireflies)
  local fw = text_width(ff, 32)
  for k = 0, 3 do set_alpha(0.12); circle(cx - fw / 2 - 24, by + 98, 16 - k * 3, "#D8FF7A") end
  set_alpha(1); circle(cx - fw / 2 - 24, by + 98, 5, "#F6FF9E")
  c(ff, by + 80, 32, "#FFF3A0")
  if new_best then c(tr("ベストタイム更新!"), by + 134, 30, "#FF9AB0") end
  c(tr("あそんでくれて ありがとう"), 410, 28, "#C8D4F0")
  if math.floor(t * 2) % 2 == 0 then c(tr("Enter でタイトルへ"), 630, 26, "#AAB6D6") end
end
