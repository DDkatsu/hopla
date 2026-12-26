-- プレイヤー: 矢印キーで動く。
-- 敵は名前が「コウモリ」と「キノコ」でちがうけれど、どちらにも group = "enemy" が付いているので
-- find_group("enemy") でまとめて当たりを調べられる (名前ごとに find_all を書かなくてよい)
local speed = 360
local got, hits = 0, 0

function start()
  got, hits = 0, 0
end

function update(dt)
  if key("left") then self.x = self.x - speed * dt end
  if key("right") then self.x = self.x + speed * dt end
  if key("up") then self.y = self.y - speed * dt end
  if key("down") then self.y = self.y + speed * dt end
  self.x = math.max(0, math.min(1280 - self.w, self.x))
  self.y = math.max(70, math.min(720 - self.h, self.y))

  -- 拾える物 (ほし・ハート) は group = "item"
  for _, it in ipairs(find_group("item")) do
    if hit(self, it) then
      got = got + 1
      float_text("+1", it.x, it.y, "orange")
      remove(it)
    end
  end

  -- 敵 (コウモリ・キノコ) は group = "enemy"
  for _, e in ipairs(find_group("enemy")) do
    if hit(self, e) then
      hits = hits + 1
      shake(6, 0.2)
      self.x, self.y = 600, 600   -- はじめの場所にもどす
    end
  end

  local left = #find_group("item")
  local msg = find("メッセージ")
  if left == 0 then
    msg.text = "ぜんぶ拾った! 当たった回数: " .. hits .. "   Enter でもう一度"
    if key_pressed("enter") then change_scene("main") end
  else
    msg.text = "拾った: " .. got .. "   のこり: " .. left .. "   当たった: " .. hits
  end
end
