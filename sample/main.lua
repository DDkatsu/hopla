-- ほしあつめ (Hopla サンプル)
-- ← → で動いて、黄色い星をあつめよう。赤いブロックに当たるとゲームオーバー。

config = {
  width = 800,
  height = 600,
  title = "ほしあつめ",
  background = "#14141e",
}

function start()
  player = { x = 380, y = 520, w = 48, h = 48, speed = 360 }
  stars = {}
  blocks = {}
  score = 0
  timer = 0
  gameover = false
end

function update(dt)
  if gameover then
    if key_pressed("space") then start() end
    return
  end

  -- 自機を動かす
  if key("left") then player.x = player.x - player.speed * dt end
  if key("right") then player.x = player.x + player.speed * dt end
  player.x = math.max(0, math.min(width() - player.w, player.x))

  -- 0.5秒ごとに何かを降らせる
  timer = timer + dt
  if timer > 0.5 then
    timer = 0
    if random(1, 3) == 1 then
      table.insert(blocks, { x = random(0, width() - 40), y = -40, speed = random(200, 320) })
    else
      table.insert(stars, { x = random(20, width() - 20), y = -20, speed = random(120, 240) })
    end
  end

  -- 星
  for i = #stars, 1, -1 do
    local s = stars[i]
    s.y = s.y + s.speed * dt
    if hit_circle(s.x, s.y, 14, player.x + 24, player.y + 24, 24) then
      score = score + 1
      sound("pickup.wav", 0.5)
      table.remove(stars, i)
    elseif s.y > height() + 20 then
      table.remove(stars, i)
    end
  end

  -- ブロック
  for i = #blocks, 1, -1 do
    local b = blocks[i]
    b.y = b.y + b.speed * dt
    if hit(b.x, b.y, 40, 40, player.x + 6, player.y + 6, player.w - 12, player.h - 12) then
      gameover = true
    elseif b.y > height() then
      table.remove(blocks, i)
    end
  end
end

function draw()
  for _, s in ipairs(stars) do
    circle(s.x, s.y, 14, "yellow")
  end
  for _, b in ipairs(blocks) do
    rect(b.x, b.y, 40, 40, "red")
  end

  image("player.png", player.x, player.y)

  text("スコア: " .. score, 16, 16, 28, "white")

  if gameover then
    local msg = "ゲームオーバー"
    text(msg, (width() - text_width(msg, 56)) / 2, 220, 56, "orange")
    local sub = "スペースキーでもう一回"
    text(sub, (width() - text_width(sub, 24)) / 2, 300, 24, "lightgray")
  end
end
