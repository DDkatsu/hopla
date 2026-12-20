# Make your first game (Coin Catch)

[日本語](TUTORIAL.md) | English

You'll make a game where coins fall from the top and you move left and right to catch them. You get 30 seconds, and your best score is saved.

It takes about 20 minutes from start to finish. The finished game is in `sample-code/coin-catch` (with Japanese names; this page uses the English names the editor gives when it's set to English).

What you'll learn:
- Move an object with `self.x`
- Find other objects with `find`, and check for collisions with `hit`
- Keep a count and show it as text
- Count down the time, end the game, and restart with Enter
- Keep a best score with `save` / `load_save`

---

## 1. Create a project

1. Open `hopla.exe` (if the editor is in another language, choose English in "Options")
2. Type `CoinCatch` under "Create a new project", choose "PC" and press "Create"
3. Press "▶ Run game" at the top

The scene already has a Player, a Coin, a Floor and a Message, and you can move with the arrow keys. We'll change it bit by bit from here. Close the game window and go back to the editor.

## 2. Make the player move only left and right

1. Click the blue player in the scene view
2. Press "Open" next to "Script" in the Inspector on the right
3. Delete everything and replace it with this:

```lua
-- Player: move left and right and catch the falling coin
local speed = 400

function start()
  self.y = 540   -- stand on the floor
end

function update(dt)
  if key("left") then self.x = self.x - speed * dt end
  if key("right") then self.x = self.x + speed * dt end
  self.x = math.max(0, math.min(1280 - self.w, self.x))   -- stay on screen
end
```

4. Save with Ctrl+S and press "▶ Run game"

- `start()` runs once when the scene begins
- `update(dt)` runs about 60 times a second. `dt` is the number of seconds since the last time. Using `speed * dt` keeps the speed the same on fast and slow computers
- `math.max` and `math.min` keep x between 0 and `1280 - width`

## 3. Make the coin fall

Now give the coin a script too.

1. Click the yellow coin
2. Press "＋ New" next to "Script" in the Inspector and name it `coin`
3. Write this in the script that opens:

```lua
-- Coin: falls from the top, and goes back up when it reaches the bottom
local fall = 250

function update(dt)
  self.y = self.y + fall * dt
  if self.y > 720 then
    self.y = -60
    self.x = math.random(0, 1230)
  end
end
```

4. Save with Ctrl+S and run

y gets bigger as you go down. When the coin passes the bottom of the screen (720), it goes back above the top (-60), and `math.random` picks a new place across the screen.

## 4. Count the coins you catch

Go back to the player's script and add 1 each time you touch the coin.

```lua
-- Player: move left and right and catch the falling coin
local speed = 400
local score

function start()
  score = 0
  self.y = 540
end

function update(dt)
  if key("left") then self.x = self.x - speed * dt end
  if key("right") then self.x = self.x + speed * dt end
  self.x = math.max(0, math.min(1280 - self.w, self.x))

  local coin = find("Coin")
  if coin and hit(self, coin) then
    score = score + 1
    float_text("+1", coin.x, coin.y, "orange")
    coin.y = -60                       -- send it back to the top instead of removing it
    coin.x = math.random(0, 1230)
  end

  find("Message").text = "Coins: " .. score
end
```

- `find("Coin")` looks for the object named "Coin". The name must match "Name" in the Inspector
- `hit(self, coin)` is true while this object and the coin overlap
- `float_text` shows text that floats up and fades away
- `..` joins text together: `"Coins: " .. 3` becomes "Coins: 3"

## 5. End the game after 30 seconds

Count down the time and end the game at 0. After that, Enter restarts the scene from the beginning.

```lua
local speed = 400
local score, time_left, over

function start()
  score = 0
  time_left = 30
  over = false
  self.y = 540
end

function update(dt)
  local msg = find("Message")

  if over then   -- after time is up, just wait for Enter
    if key_pressed("enter") then change_scene("main") end
    return
  end

  if key("left") then self.x = self.x - speed * dt end
  if key("right") then self.x = self.x + speed * dt end
  self.x = math.max(0, math.min(1280 - self.w, self.x))

  local coin = find("Coin")
  if coin and hit(self, coin) then
    score = score + 1
    float_text("+1", coin.x, coin.y, "orange")
    coin.y = -60
    coin.x = math.random(0, 1230)
  end

  time_left = time_left - dt
  if time_left <= 0 then
    over = true
    msg.text = "Time's up! " .. score .. " coins  Press Enter to play again"
  else
    msg.text = "Coins: " .. score .. "   Time left: " .. math.ceil(time_left)
  end
end
```

- `key` is true the whole time a key is held, `key_pressed` only at the moment it's pressed
- `change_scene("main")` starts the current scene again from the beginning (and `start()` runs again)
- `math.ceil` rounds up (29.3 → 30)
- `return` ends `update` right there

## 6. Save the best score

Keep your best score even after you close the game. Here is the finished player script:

```lua
-- Player: move left and right and catch the falling coin
local speed = 400
local score, time_left, over, best

function start()
  score = 0
  time_left = 30
  over = false
  best = load_save("best", 0)   -- 0 if nothing is saved yet
  self.y = 540                  -- stand on the floor
end

function update(dt)
  local msg = find("Message")

  if over then   -- after time is up, just wait for Enter
    if key_pressed("enter") then change_scene("main") end
    return
  end

  if key("left") then self.x = self.x - speed * dt end
  if key("right") then self.x = self.x + speed * dt end
  self.x = math.max(0, math.min(1280 - self.w, self.x))   -- stay on screen

  local coin = find("Coin")
  if coin and hit(self, coin) then
    score = score + 1
    float_text("+1", coin.x, coin.y, "orange")
    coin.y = -60                       -- send it back to the top instead of removing it
    coin.x = math.random(0, 1230)
  end

  time_left = time_left - dt
  if time_left <= 0 then
    over = true
    if score > best then best = score; save("best", best) end
    msg.text = "Time's up! " .. score .. " coins (best " .. best .. ")  Press Enter to play again"
  else
    msg.text = "Coins: " .. score .. "   Time left: " .. math.ceil(time_left)
  end
end
```

`save("best", best)` keeps a number under the name "best", and `load_save("best", 0)` reads it back (0 if there's nothing yet). Saves go in "Documents\Hopla\saves".

## 7. Let other people play

1. Press "Export" at the top
2. "For PC (Windows)" puts an exe and the assets in the project's `export` folder. Give someone that whole folder and they can play without Hopla
3. "For phones and browsers (Web)" makes a version that runs in a browser. Upload the zip to a site like itch.io and people can play on their phones too

## Ideas to make it better

- Make the coin faster over time (increase `fall` in `coin.lua` a little every time it goes back up)
- Add a bomb that takes away 3 (press "Copy" on the coin, change its color and name, and check `find("Bomb")` in the player's script)
- Play a sound (drag a wav or ogg into the editor, then `sound("sounds/coin.wav")`)
- Use `particles(coin.x, coin.y, "sparks")` to make sparks when you catch a coin

The full list of commands is in "Help" (F1). When something doesn't work, read the "How to fix" part of the error screen.
