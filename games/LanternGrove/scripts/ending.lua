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

function draw()
  local run = _G.run or { time = 0, total_fireflies = 0 }
  local cx = width() / 2
  local function c(s, y, size, col) text(s, cx - text_width(s, size) / 2, y, size, col, "#101828") end
  c("森に灯りがもどった!", 160, 64, "#FFE08A")
  c(string.format("クリアタイム %d:%04.1f", math.floor(run.time / 60), run.time % 60), 300, 36, "white")
  c("あつめた ほたる " .. run.total_fireflies .. " ひき", 356, 32, "#FFF3A0")
  if new_best then c("ベストタイム更新!", 420, 30, "#FF9AB0") end
  c("あそんでくれて ありがとう", 520, 28, "#C8D4F0")
  c("Enter でタイトルへ", 620, 26, "#AAB6D6")
end
