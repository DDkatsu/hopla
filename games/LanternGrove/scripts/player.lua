-- ともり: 走る・跳ぶ・敵をふむ。ぶつかり判定はこの四角 (30×44)、絵は PlayerSprite に描く
local SPEED, ACCEL, JUMP, GRAVITY, MAXFALL = 330, 2600, 860, 2300, 900
local vx, vy = 0, 0
local coyote, buffer = 0, 0
local inv = 0            -- やられた後の無敵時間
local dead_t = 0
local sprite
local facing = 1
local clear_t = 0

function start()
  sprite = find("PlayerSprite")
  sprite.frame_w, sprite.frame_h = 16, 16
  -- 手もちのランタンの光。ぶつかり判定の四角は見えない物なので、光は絵 (PlayerSprite) の方に付ける
  sprite.light = 260
  sprite.light_flicker = true
end

local function respawn()
  local run = _G.run
  self.x, self.y = run.checkpoint.x, run.checkpoint.y
  vx, vy = 0, 0
  inv = 1.5
  blink(sprite, 1.5, 0.1)
end

function hurt(from_x)
  local run = _G.run
  if inv > 0 or dead_t > 0 or run.cleared or run.over then return end
  run.hearts = run.hearts - 1
  sound("sounds/hurt.wav", 0.6)
  shake(8, 0.25)
  flash("#FF4060", 0.2)
  if run.hearts <= 0 then
    run.over = true
    stop_music()
    sound("sounds/over.wav", 0.7)
    dead_t = 99
    vy = -600
    return
  end
  inv = 1.5
  blink(sprite, 1.5, 0.1)
  vy = -520
  vx = (self.x < (from_x or self.x)) and -320 or 320
end

local function fall_out()
  local run = _G.run
  if run.over then return end
  run.hearts = run.hearts - 1
  sound("sounds/hurt.wav", 0.6)
  if run.hearts <= 0 then
    run.over = true; stop_music(); sound("sounds/over.wav", 0.7); dead_t = 99
    return
  end
  respawn()
end

function update(dt)
  local run = _G.run
  inv = math.max(0, inv - dt)

  if run.over then
    -- やられた: 少し跳ねて落ちる。Enter でステージを最初から
    vy = vy + GRAVITY * dt
    self.y = self.y + vy * dt
    animate(sprite, { 5 }, 1)
    sprite.x, sprite.y = self.x - 9, self.y - 4
    if key_pressed("enter") then change_scene("stage") end
    return
  end

  if run.cleared then
    clear_t = clear_t + dt
    vx = 0
    vy = math.min(vy + GRAVITY * dt, MAXFALL)
    local _, hy = move(self, 0, vy * dt)
    if hy then vy = 0 end
    animate(sprite, { 1 }, 1)
    sprite.x, sprite.y = self.x - 9, self.y - 4
    if clear_t > 2.6 then
      if run.stage < 3 then run.stage = run.stage + 1; change_scene("stage")
      else change_scene("ending") end
    end
    return
  end

  -- 左右 (なめらかに加速)
  local want = 0
  if key("left") then want = -SPEED; facing = -1 end
  if key("right") then want = SPEED; facing = 1 end
  if vx < want then vx = math.min(want, vx + ACCEL * dt) elseif vx > want then vx = math.max(want, vx - ACCEL * dt) end

  -- ジャンプ (少し遅れて押しても・床から落ちた直後でも跳べる)
  if self.on_ground then coyote = 0.1 else coyote = coyote - dt end
  if key_pressed("space") or key_pressed("up") or key_pressed("z") then buffer = 0.12 else buffer = buffer - dt end
  if buffer > 0 and coyote > 0 then
    vy = -JUMP
    buffer, coyote = 0, 0
    sound("sounds/jump.wav", 0.35)
    particles(self.x + 15, self.y + 44, "dust", "#C8B090", 6)
  end
  -- ボタンを早く離すと低く跳ぶ
  if vy < -300 and not (key("space") or key("up") or key("z")) then vy = vy + GRAVITY * 1.6 * dt end
  vy = math.min(vy + GRAVITY * dt, MAXFALL)

  local hx, hy = move(self, vx * dt, vy * dt)
  if hx then vx = 0 end
  if hy then
    if vy > 600 then particles(self.x + 15, self.y + 44, "dust", "#C8B090", 5) end
    vy = 0
  end

  -- トゲ
  for _, s in ipairs(run.spikes) do
    if hit(self.x + 4, self.y + 10, 22, 34, s.x + 6, s.y + 26, 36, 22) then hurt(s.x + 24) end
  end
  -- 下に落ちた
  if self.y > run.map.height + 100 then fall_out() end

  -- 見た目
  sprite.flip = facing < 0
  if not self.on_ground then animate(sprite, { 4 }, 1)
  elseif math.abs(vx) > 20 then animate(sprite, { 2, 1, 3, 1 }, 10)
  else animate(sprite, { 1 }, 1) end
  sprite.x, sprite.y = self.x - 9, self.y - 4
end

-- 敵から呼ばれる: ふんだかどうか
function stomp_check(e)
  if vy > 0 and self.y + 44 < e.y + e.h * 0.6 then
    vy = (key("space") or key("up") or key("z")) and -760 or -520
    return true
  end
  return false
end
