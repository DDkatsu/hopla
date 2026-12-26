-- キノコ: 上下にはねる
local vy = 180

function update(dt)
  self.y = self.y + vy * dt
  if self.y < 80 or self.y > 720 - self.h then vy = -vy end
end
