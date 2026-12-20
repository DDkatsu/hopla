-- sensor = true の物は すり抜けるが、on_hit で入ったことが分かる
local count = 0
function start() find("Score").text = "ゴールに入った数: 0" end
function on_hit(other, info)
  if other.name == "Box" or other.name == "Ball" then
    count = count + 1
    find("Score").text = "ゴールに入った数: " .. count
    float_text("+1", other.x + 20, other.y, "#22C55E")
  end
end
