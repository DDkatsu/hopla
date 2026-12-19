-- カード1枚 (数字と色は配る係が決める)

function on_mouse_enter()
  tween(self, { scale = 1.08 }, 0.12)
end

function on_mouse_exit()
  tween(self, { scale = 1 }, 0.12)
end

function on_click()
  self.selected = not self.selected
  send("Dealer", "relayout")
end

function on_drop(other)
  send("Dealer", "sort_by_x")
end

function draw()
  if not self.number then return end   -- 配る前のお手本のカード
  local s = self.scale or 1
  local w, h = self.w * s, self.h * s
  local x = self.x + (self.w - w) / 2
  local y = self.y + (self.h - h) / 2
  if self.selected then rect_line(x - 3, y - 3, w + 6, h + 6, "#FFD23F", 4) end
  text(self.number, x + 10 * s, y + 6 * s, 34 * s, self.suit)
  circle(x + w / 2, y + h / 2 + 8 * s, 22 * s, self.suit)
end
