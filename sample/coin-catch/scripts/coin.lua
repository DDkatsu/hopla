-- コイン: 上から落ちてきて、下まで行ったら上に戻る
local fall = 250

function update(dt)
  self.y = self.y + fall * dt
  if self.y > 720 then
    self.y = -60
    self.x = math.random(0, 1230)
  end
end
