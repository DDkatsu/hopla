-- どくきのこ: 左右に歩いて、壁やがけの手前で向きを変える。上からふめば倒せる
local dir = -1
local vy = 0
local active = false
local dying = false

function start()
  active = self.visible   -- シーンに置いた見本 (見えない) は動かさない
  if not active then return end
  self.frame_w, self.frame_h = 16, 16
  animate(self, { 1, 2 }, 4)
end

function update(dt)
  if not active or dying then return end
  local run = _G.run
  if run.over or run.cleared then return end
  self.light = _G.lg_near(self) and 58 or 0   -- どくきのこは自分でぼんやり光る
  vy = math.min(vy + 2300 * dt, 900)
  local hx, hy = move(self, dir * 70 * dt, vy * dt)
  if hy then vy = 0 end
  -- 前が壁か、足もとの先が空なら向きを変える
  local fx = dir > 0 and self.x + self.w + 2 or self.x - 2
  if hx or (self.on_ground and not is_solid_at(fx, self.y + self.h + 4)) then dir = -dir end
  self.flip = dir > 0

  local p = find("Player")
  if hit(p.x, p.y, 30, 44, self.x + 6, self.y + 14, self.w - 12, self.h - 14) then
    if send(p, "stomp_check", self) then
      dying = true
      self.light = 0
      sound("sounds/stomp.wav", 0.5)
      particles(self.x + 24, self.y + 30, "hit"); particles(self.x + 24, self.y + 30, "magic", nil, 14)   -- 灰色の煙は夜の森で灰色の円に見えたので、光の粒に
      stop_animate(self)
      tween(self, { h = 12, y = self.y + 36 }, 0.12)
      dissolve(self, 0.5)
    else
      send(p, "hurt", self.x + 24)
    end
  end
end
