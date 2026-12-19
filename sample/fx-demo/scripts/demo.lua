-- ジャンルごとの演出を切りかえる

local modes = {
  { "アクション", function()
      background_effect("gradient", "#2A4A6A", "#0E1A28")
      screen_effect("vignette", 0.6)
    end },
  { "シューティング", function()
      background_effect("stars", "white", "#05060F", 2)
      screen_effect("bloom", 1)
    end },
  { "ホラー", function()
      background_effect("fog", "#3A4450", "#0A0D12")
      screen_effect("grain", 1)
      darkness(0.92)
      weather("rain")
    end },
  { "ほのぼのRPG", function()
      background_effect("gradient", "#BFE9FF", "#FFE7F0")
      weather("petals")
    end },
  { "レトロ", function()
      background_effect("grid", "#FF4FD8", "#2A0A4A")
      screen_effect("dither", 1)
    end },
}

local function set_mode(i)
  screen_effect("none"); background_effect("none"); darkness(0); weather("none")
  modes[i][2]()
  find("Title").text = i .. ". " .. modes[i][1]
  local ink = (i == 4) and "#30404A" or "#FFFFFF"
  find("Title").color = ink
  find("Help").color = ink
  local p = find("Player")
  p.light = (i == 3) and 220 or 0
  p.light_flicker = true
  p.trail = (i == 2 or i == 1) and 10 or nil
  fade_in(0.3)
end

function start()
  set_mode(1)
end

function update(dt)
  for i = 1, #modes do
    if key_pressed(tostring(i)) then set_mode(i) end
  end
  if mouse_pressed("right") then
    particles(mouse_x(), mouse_y(), "magic")
    shockwave(mouse_x(), mouse_y(), 220, 0.8)
  end
end
