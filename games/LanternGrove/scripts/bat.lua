-- よるコウモリ: 8の字のように ふわふわ飛ぶ。上からふめば倒せる
local active = false
local ox, oy, t = 0, 0, 0
local dying = false

function start()
  active = self.visible
  if not active then return end
  ox, oy = self.x, self.y
  t = random() * 6
  self.frame_w, self.frame_h = 16, 16
  animate(self, { 1, 2 }, 6)
end

function update(dt)
  if not active or dying then return end
  local run = _G.run
  if run.over or run.cleared then return end
  t = t + dt
  self.light = _G.lg_near(self) and 52 or 0
  local nx = ox + math.sin(t * 0.9) * 130
  self.flip = nx > self.x
  self.x = nx
  self.y = oy + math.sin(t * 1.8) * 40
  local p = find("Player")
  if hit(p.x, p.y, 30, 44, self.x + 8, self.y + 8, self.w - 16, self.h - 20) then
    if send(p, "stomp_check", self) then
      dying = true
      self.light = 0
      sound("sounds/stomp.wav", 0.5)
      particles(self.x + 24, self.y + 20, "hit"); particles(self.x + 24, self.y + 20, "magic", nil, 14)   -- 灰色の煙は夜の森で灰色の円に見えたので、光の粒に
      stop_animate(self)
      tween(self, { y = self.y + 300, rotation = 180 }, 0.8, "in", function() remove(self) end)
    else
      send(p, "hurt", self.x + 24)
    end
  end
end
