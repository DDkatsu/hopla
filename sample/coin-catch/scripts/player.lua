-- プレイヤー: 左右に動いて、落ちてくるコインを受け止める
local speed = 400
local score, time_left, over, best

function start()
  score = 0
  time_left = 30
  over = false
  best = load_save("best", 0)
  self.y = 540   -- 床の上に立たせる
end

function update(dt)
  local msg = find("メッセージ")

  if over then   -- おしまいの後は Enter を待つだけ
    if key_pressed("enter") then change_scene("main") end
    return
  end

  if key("left") then self.x = self.x - speed * dt end
  if key("right") then self.x = self.x + speed * dt end
  self.x = math.max(0, math.min(1280 - self.w, self.x))   -- 画面の外に出ない

  local coin = find("コイン")
  if coin and hit(self, coin) then
    score = score + 1
    float_text("+1", coin.x, coin.y, "orange")
    coin.y = -60                       -- 消さずに上へ戻す
    coin.x = math.random(0, 1230)
  end

  time_left = time_left - dt
  if time_left <= 0 then
    over = true
    if score > best then best = score; save("best", best) end
    msg.text = "おしまい! " .. score .. " 枚 (ベスト " .. best .. " 枚)  Enter でもう一度"
  else
    msg.text = "コイン " .. score .. " 枚   のこり " .. math.ceil(time_left) .. " 秒"
  end
end
