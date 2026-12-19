-- マウスについていく

function update(dt)
  self.x = lerp(self.x, mouse_x() - self.w / 2, math.min(1, dt * 8))
  self.y = lerp(self.y, mouse_y() - self.h / 2, math.min(1, dt * 8))
end
