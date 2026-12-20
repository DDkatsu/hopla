-- 物理のサンプル: 箱と玉を 撃つ・爆発させる・積む
-- オブジェクトに body = "dynamic" と書くと 落ちてぶつかる。 static は動かない床、kinematic は決まった動きの床
function start()
  self.text = "クリック: 玉を撃つ  /  スペース: マウスの所で爆発  /  B: 箱を落とす  /  R: やり直し"
  -- 箱を積む
  for row = 0, 5 do
    for col = 0, 5 - row do
      local b = spawn("Box", 860 + col * 50 + row * 25, 420 - row * 49)
      b.body = "dynamic"
    end
  end
end

function update(dt)
  local cannon = find("Cannon")
  local mx, my = mouse_world()
  local cx, cy = cannon.x + 35, cannon.y + 17
  cannon.rotation = math.deg(math.atan(my - cy, mx - cx))
  if mouse_pressed() then
    local a = math.atan(my - cy, mx - cx)
    local ball = spawn("Ball", cx + math.cos(a) * 50 - 18, cy + math.sin(a) * 50 - 18)
    ball.body = "dynamic"
    ball.bounce = 0.4
    ball.density = 4
    ball.bullet = true
    push(ball, math.cos(a) * 1100, math.sin(a) * 1100)
    sound("sounds/pop.wav")
  end
  if key_pressed("space") then
    explode(mx, my, 220, 14)
    impact(mx, my, 1)
  end
  if key_pressed("b") then
    local b = spawn("Box", mx - 24, my - 24)
    b.body = "dynamic"
    b.rotation = math.random(0, 90)
  end
  if key_pressed("r") then change_scene("main") end
  -- 画面の外に落ちた物は消す
  for _, o in ipairs(objects) do
    if o.body == "dynamic" and o.y > 900 then remove(o) end
  end
end
