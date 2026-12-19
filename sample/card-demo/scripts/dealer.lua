-- 配る係: 山札を作って、手札を並べて、出したカードの点数を数える

local deck = {}
local hand = {}
local score = 0
local effects = { "none", "crt", "pixel", "vignette", "bloom", "gray" }
local effect_no = 1
local backs = { "swirl", "waves", "dots", "stripes", "gradient" }
local back_no = 1

local function new_deck()
  deck = {}
  for n = 1, 10 do
    for _, c in ipairs({ "red", "blue", "green", "orange" }) do
      table.insert(deck, { number = n, suit = c })
    end
  end
  shuffle(deck)
end

function relayout()
  arrange_hand(hand, width() / 2, height() - 230, 95, 3)
end

local function deal(count)
  for i = 1, count do
    if #deck == 0 then new_deck() end
    local d = table.remove(deck)
    local c = spawn("Card", width() + 50, height() / 2)
    c.number = d.number
    c.suit = d.suit
    c.rotation = 30
    table.insert(hand, c)
  end
  relayout()
end

-- ドラッグで動かしたら、横の位置の順に並べ直す
function sort_by_x()
  table.sort(hand, function(a, b) return a.x < b.x end)
  relayout()
end

function play()
  local chosen = {}
  for _, c in ipairs(hand) do
    if c.selected then table.insert(chosen, c) end
  end
  if #chosen == 0 then
    float_text("カードを選んでね", width() / 2, height() / 2, "white", 30)
    return
  end
  local sum = 0
  for i, c in ipairs(chosen) do
    sum = sum + c.number
    remove_from(hand, c)
    c.z = 100 + i
    -- 真ん中へ集めてから消す
    tween(c, { x = width() / 2 - 260 + i * 90, y = 220, rotation = 0, scale = 1.1 }, 0.3, "back")
    after(0.6 + i * 0.08, function()
      float_text("+" .. c.number, c.x + c.w / 2, c.y, c.suit, 34)
      tween(c, { alpha = 0, scale = 0.6 }, 0.25, "in", function() remove(c) end)
    end)
  end
  local points = sum * #chosen
  after(1.0, function()
    score = score + points
    find("Score").text = "スコア " .. score
    float_text(sum .. " × " .. #chosen .. " = " .. points, width() / 2, 330, "#FFD23F", 48)
    shake(10, 0.35)
    flash("white", 0.2)
    sound("sounds/pickup.wav")
    bounce(find("Score"), 0.3)
  end)
  relayout()
  after(1.3, function() deal(#chosen) end)
end

function start()
  background_effect(backs[back_no], "#1B7A93", "#0B2F45", 0.6)
  new_deck()
  deal(7)
end

function update(dt)
  if key_pressed("c") then
    effect_no = effect_no % #effects + 1
    screen_effect(effects[effect_no])
    float_text(effects[effect_no], width() / 2, 150, "white", 30)
  end
  if key_pressed("b") then
    back_no = back_no % #backs + 1
    background_effect(backs[back_no], "#1B7A93", "#0B2F45", 0.6)
    float_text(backs[back_no], width() / 2, 150, "white", 30)
  end
end
