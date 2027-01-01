-- ランタンのあたたかい光: 人や地面の上から、色段で橙色をのせる
-- (この後に暗さが重なるので、光の外はちゃんと暗いまま)
function start()
  self.z = 500
end

function draw()
  local sp = find("PlayerSprite")
  if not sp or sp.visible == false then return end
  local lx = sp.x + sp.w / 2 + (sp.flip and -12 or 12)
  local ly = sp.y + sp.h * 0.6
  local f = 1 + math.sin(time() * 9) * 0.02
  -- うすい円を半径を少しずつ変えて重ね、なだらかに弱くする (前の4段は輪の板に見えた)
  for k = 0, 11 do
    set_alpha(0.028); circle(lx, ly, (160 - k * 12) * f, k < 6 and "#FFAA48" or "#FFC468")
  end
  set_alpha(0.22); circle(lx, ly, 12 * f, "#FFE6A8")   -- 明るい芯
  -- 足元の地面にも暖色の光
  for k = 0, 3 do set_alpha(0.05); ellipse(lx, sp.y + sp.h, (40 + k * 18) * f, (6 + k * 3) * f, "#FFB458") end
  set_alpha(1)
end
