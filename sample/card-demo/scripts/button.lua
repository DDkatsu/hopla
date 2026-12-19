-- 「出す」ボタン

function on_mouse_enter()
  tween(self, { scale = 1.06 }, 0.1)
end

function on_mouse_exit()
  tween(self, { scale = 1 }, 0.1)
end

function on_click()
  bounce(self, 0.15)
  send("Dealer", "play")
end
