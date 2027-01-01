-- いしどうろう: さわると灯りがついて、やられた時にここから やり直せる
local active = false
local lit = false

function start()
  active = self.visible
  if not active then return end
  self.frame_w, self.frame_h = 16, 16
  self.frame = 1
end

function update(dt)
  if not active or lit then return end
  self.light = _G.lg_near(self) and 64 or 0   -- 消えていても残り火で場所が分かる
  self.light_flicker = true
  local p = find("Player")
  if hit(p.x, p.y, 30, 44, self.x, self.y, self.w, self.h) then
    lit = true
    self.frame = 2
    self.light = 230
    self.light_flicker = true
    emitter({ x = self.x + 24, y = self.y + 14 }, "magic", 3, { "#FFE08A", "#FFB458" })   -- 丸い炎のかたまりに見えたので、少ない小さな火の粉に
    local run = _G.run
    run.checkpoint = { x = self.x + 9, y = self.y + 4 }
    run.hearts = math.min(3, run.hearts + 1)
    sound("sounds/lantern.wav", 0.6)
    float_text(tr("灯りがついた!"), self.x + 24, self.y - 20, "#FFE08A", 26)
  end
end
