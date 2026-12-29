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
  -- 4段の色段 (外ほど薄い)。ぼかしにせず、ドット絵らしい段にする
  local BANDS = { { 150, 0.05, "#FFB458" }, { 110, 0.07, "#FFAA48" }, { 72, 0.09, "#FFBE5C" }, { 40, 0.1, "#FFD27A" } }
  for _, b in ipairs(BANDS) do
    set_alpha(b[2]); circle(lx, ly, b[1] * f, b[3])
  end
  set_alpha(1)
end
