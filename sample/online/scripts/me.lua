-- 自分の丸: 動かして 位置を みんなに送る
local SPEED = 320
local send_timer = 0

function update(dt)
  local dx, dy = 0, 0
  if key("left") or key("a") then dx = dx - 1 end
  if key("right") or key("d") then dx = dx + 1 end
  if key("up") or key("w") then dy = dy - 1 end
  if key("down") or key("s") then dy = dy + 1 end
  -- 画面を押している間は その場所へ向かう (スマホ用)
  if mouse() then
    local mx, my = mouse_world()
    local vx, vy = mx - (self.x + 32), my - (self.y + 32)
    if math.abs(vx) > 8 then dx = vx > 0 and 1 or -1 end
    if math.abs(vy) > 8 then dy = vy > 0 and 1 or -1 end
  end
  if dx ~= 0 and dy ~= 0 then dx, dy = dx * 0.707, dy * 0.707 end
  self.x = math.max(0, math.min(1280 - 64, self.x + dx * SPEED * dt))
  self.y = math.max(90, math.min(720 - 64, self.y + dy * SPEED * dt))

  -- 1秒に15回 位置を送る (毎フレーム送ると多すぎる)
  send_timer = send_timer - dt
  if send_timer <= 0 then
    send_timer = 1 / 15
    net_send({ kind = "pos", x = math.floor(self.x), y = math.floor(self.y) })
  end

  if key_pressed("space") then
    net_send({ kind = "wave" })
    float_text("やあ!", self.x + 32, self.y - 10)
    bounce(self)
  end
end
