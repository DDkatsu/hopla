-- コウモリ: 左右に飛んで、画面のはしで向きを変える
local vx = 220

function update(dt)
  self.x = self.x + vx * dt
  if self.x < 0 or self.x > 1280 - self.w then vx = -vx end
end
