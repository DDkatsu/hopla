-- ほたる: ふわふわ光る。さわると集まる
local active = false
local bx, by, t = 0, 0, 0

function start()
  active = self.visible
  if not active then return end
  bx, by = self.x, self.y
  t = random() * 6
  self.light = 70
  self.light_flicker = true
end

function update(dt)
  if not active then return end
  t = t + dt
  self.x = bx + math.sin(t * 1.7) * 4
  self.y = by + math.sin(t * 2.3) * 6
  self.alpha = 0.75 + math.sin(t * 6) * 0.25
  local p = find("Player")
  if hit(p.x, p.y, 30, 44, self.x - 4, self.y - 4, self.w + 8, self.h + 8) then
    local run = _G.run
    run.got = run.got + 1
    run.total_fireflies = run.total_fireflies + 1
    sound("sounds/firefly.wav", 0.35)
    particles(self.x + 8, self.y + 8, "sparks", "#FFF3A0", 8)
    remove(self)
  end
end
