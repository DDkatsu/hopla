-- クリックで攻撃。3回当てると溶けて消える

local hp = 3

function on_click()
  if hp <= 0 then return end
  hp = hp - 1
  local cx, cy = self.x + self.w / 2, self.y + self.h / 2
  impact(cx, cy, 1)
  hit_flash(self)
  float_text("-1", cx, self.y - 10, "#FFD23F")
  if hp == 0 then
    particles(cx, cy, "explosion")
    particles(cx, cy, "smoke")
    shockwave(cx, cy, 400, 1.2)
    shake(14, 0.4)
    dissolve(self, 0.8)
  else
    blink(self, 0.4)
  end
end
