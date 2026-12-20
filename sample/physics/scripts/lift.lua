-- kinematic の床: x を動かすと、上に乗った物も一緒に運ばれる
local t = 0
local x0
function start() x0 = self.x end
function update(dt)
  t = t + dt
  self.x = x0 + math.sin(t * 0.8) * 160
end
