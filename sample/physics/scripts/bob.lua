-- ふりこ: 上の点とひもでつなぐ
function start()
  rope(self, { x = 330, y = 50 })
  set_velocity(self, -500, 0)
end
function draw()
  line(330, 50, self.x + self.w / 2, self.y + self.h / 2, "#1F2D33", 3)
end
