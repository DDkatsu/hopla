-- もりの門: たどりつけばステージクリア
local active = false
function start()
  active = self.visible
  if active then self.light = 200 end
end

function update(dt)
  if not active then return end
  local run = _G.run
  if run.cleared or run.over then return end
  local p = find("Player")
  if hit(p.x, p.y, 30, 44, self.x + 8, self.y + 10, self.w - 16, self.h - 10) then
    run.cleared = true
    stop_music()
    sound("sounds/clear.wav", 0.7)
    particles(self.x + 24, self.y + 40, "confetti")
    particles(self.x + 24, self.y + 40, "magic")
    float_text(tr("ステージクリア!"), self.x + 24, self.y - 30, "#FFE9A8", 44)
  end
end
