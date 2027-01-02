  help = {
    start = [==[
# Welcome to Hopla
Hopla is a game engine that makes 2D games easy. Place pictures and shapes in a scene, add a few lines of script to make them move, and you have a game you can play.
# Make a game in 5 minutes
- In the project list, type a name and press "Create". You get a sample with a player and a coin.
- Press "▶ Run game" (F5) at the top to play. Move the player with the arrow keys and grab the coin.
- Select the player under "Objects" on the left, then press "Open" in the Inspector on the right to see its script.
- Change speed = 300 to 600 and save (Ctrl+S). The running game gets faster right away.
! A running game restarts automatically every time you save a script. Change a little, save, and check how it moves. That is the trick.
# What to try next
- Add more objects with "＋Box", "＋Circle" and "＋Text"
- Drag images (png / jpg) onto the window to import them, then place them from "Assets" at the bottom
- Attach a new script to an object and write its movement inside update(dt)
- Look up commands in the "Command list". You can copy the examples and use them as they are
- Press "Play sample games" on the start screen to play 8 games made with Hopla and read their scripts
- Make a whole game from start to finish: the "Make your first game" tutorial (docs/TUTORIAL.en.md). The finished version is sample-code/coin-catch
]==],
    screen = [==[
# The editor screen
## Top bar
- Save, Undo, Redo: changes are also saved automatically
- ▶ Run game (F5): saves, then starts the game
- Export: makes a version you can give to other people (an exe plus assets)
- Options: language, interface size, text size and more
- Help (F1): this window
## Left: scenes and objects
- A scene is a "place" in your game (title screen, stage 1, ...). The game starts from the scene marked ★
- Objects are the things in a scene (boxes, circles, text, images). Objects higher in the list are drawn in front
## Middle: the scene view
- Click to select, drag to move, drag the corner squares to resize
- Mouse wheel zooms. Right-drag (or Space + drag) moves the view
- The cyan frame is what the game screen shows
## Right: the Inspector
- Change the selected object's name, position, size, color and so on. You can also drag number fields left and right
- With nothing selected, it shows project settings such as the game title and screen size
## Bottom: assets
- Lists your images, sounds and scripts. Drag files onto the window to import them
]==],
    script = [==[
# What is a script?
A script is a small program that describes how an object moves. Hopla uses a language called Lua. When you attach a script to an object, self inside the script is that object.
# The three functions
> function start()
>   -- runs once when the scene starts
> end
>
> function update(dt)
>   -- runs every frame (about 60 times a second). dt is the seconds since the last frame
>   self.x = self.x + 100 * dt   -- 100 to the right every second
> end
>
> function draw()
>   -- runs every frame when drawing (optional)
> end
# Variables
A variable is a box that holds a value. With local, it can only be used inside that script.
> local speed = 300
> local name = "Hop"
> local alive = true
# If ... then
> if key("right") then
>   self.x = self.x + speed * dt
> elseif key("left") then
>   self.x = self.x - speed * dt
> else
>   -- neither key is pressed
> end
! To compare, use == (two equals signs). A single = means "put into", so using it inside if is an error.
# Repeating (for)
> for i = 1, 5 do
>   spawn("Star", i * 100, 50)
> end
# Making a function
> local function jump()
>   self.vy = -500
> end
# Tables (lists)
> local items = { "key", "map" }
> table.insert(items, "coin")
> print(#items)   -- 3
# Using other objects
> local coin = find("Coin")
> if coin and hit(self, coin) then
>   remove(coin)
> end
! When find finds nothing, it returns nil. Checking first, as in if coin and ..., prevents errors.
]==],
    motion = [==[
# Smooth motion (tween)
With tween you can change a value "over how many seconds, and with what kind of motion". Position, size, rotation, opacity: any number can move.
> tween(self, { x = 500, y = 200 }, 0.5)   -- to (500, 200) in 0.5 seconds
> tween(self, { scale = 1.5, rotation = 90 }, 0.3, "back")
> tween(self, { alpha = 0 }, 1, "in", function()
>   remove(self)   -- remove it once it has faded
> end)
! Motions: "linear" (steady) "in" (speeds up) "out" (slows down, the usual one) "inout" "back" (overshoots a little) "elastic" (springy) "bounce" (bouncy)
## Run something later
> after(1, function() print("1 second passed") end)
> every(0.5, function() spawn("Star", random(0, 800), 0) end)
## Values that change the look
- self.scale: size multiplier (1 is normal). Grows from the center
- self.alpha: opacity (0 is invisible, 1 is normal)
- self.z: drawing order. Bigger values are drawn in front
- self.shadow = true adds a shadow, self.border = "black" adds a border (boxes and images)
- For text, self.outline = "black" adds an outline
# Screen effects
## Effects on the whole screen
> screen_effect("crt")        -- old TV look
> screen_effect("pixel", 2)   -- the second value is the strength
> screen_effect("none")       -- turn it off
! Available: "crt" "pixel" "vignette" (darker edges) "bloom" (bright parts glow) "wave" (wobbly) "rgb" (color split) "gray" (black and white) "sepia" "invert" (inverted colors) "blur" "dither" (dotted, fewer colors) "green4" (four greens) "onebit" (two colors) "vhs" (video tape) "grain" (film grain) "glitch" (broken screen) "hurt" (red when damaged) "night" "ink" (outlines)
## Moving backgrounds
> background_effect("swirl", "#1B7A93", "#0B2F45", 0.6)
! Available: "swirl" "waves" "dots" "stripes" "gradient" "stars" (moving starfield) "fog" "grid" (grid to the horizon) "checker". You choose two colors and the speed
## Make it feel good
> shake(10, 0.3)                  -- shake the screen (strength, seconds)
> flash("white", 0.2)             -- flash the screen for a moment
> float_text("+10", self.x, self.y, "yellow")   -- text that floats up
> bounce(self)                    -- a little bounce
> fade_out(0.5, function() change_scene("stage2") end)
## Write your own shader (advanced)
Make a shaders folder in your project and put a .fs file in it, then use it with screen_effect("shaders/my.fs"). Writing a function called effect is enough.
> vec4 effect(vec4 color, vec2 uv) {
>   return vec4(1.0 - color.rgb, color.a);   // invert the colors
> }
! Values you can use: time (seconds) resolution (screen size) strength. With background_effect you can also use color1 and color2
]==],
    cards = [==[
# Making a card game
Hopla has the things card games often need: laying out a hand, selecting by clicking, moving by dragging and shuffling a deck. Open the card-demo sample too.
## Touching with the mouse
Write these functions in a script and they are called when that object is touched with the mouse.
> function on_click()          -- clicked (pressed and released without moving)
>   self.selected = not self.selected
> end
>
> function on_mouse_enter()    -- the mouse moved onto it
>   tween(self, { scale = 1.1 }, 0.1)
> end
>
> function on_mouse_exit()     -- the mouse left it
>   tween(self, { scale = 1 }, 0.1)
> end
When objects overlap, only the front-most one (the one with the bigger z) reacts.
## Dragging
Tick "Can be dragged with the mouse" in the Inspector, or set self.draggable = true.
> function on_drop(other)      -- dropped. other is the object underneath (nil if none)
>   if other and other.name == "Slot" then
>     tween(self, { x = other.x, y = other.y }, 0.2)
>   end
> end
## Laying out a hand
> arrange_hand(hand, width() / 2, 500, 90, 4)
Give it the center x, y, the gap between cards and the tilt, and it smoothly lays them out in a fan. Cards with selected = true are lifted a little. Use arrange_row for a row and arrange_grid for a grid.
## Making a deck
> local deck = {}
> for n = 1, 10 do table.insert(deck, n) end
> shuffle(deck)                    -- mix it well
> local top = table.remove(deck)   -- draw one card
> local card = spawn("Card", 0, 0) -- copy the model card
> card.number = top
! Put one model card in the scene, untick "Visible", and make more with spawn
## Asking another object
> send("Dealer", "play")   -- calls play() in Dealer's script
Use it when a card's script needs to tell the script that runs the game.
]==],
    genre = [==[
# Effects by genre
Here are effects that games in many genres use a lot. Just combining them gives your game the right feel. In the fx-demo sample, press keys 1 to 5 to switch between them.
## Particles
> particles(self.x, self.y, "explosion")    -- explosion
> particles(x, y, "confetti")               -- confetti
> particles(x, y, "magic", "#7FD8FF", 40)   -- you can pick the color and count
! Kinds: "explosion" "sparks" "smoke" "dust" "confetti" "hit" "magic" (sparkles) "fire" "bubbles" "hearts"
To keep them coming, use emitter.
> local fire = emitter(self, "fire", 30)   -- 30 per second
> fire:stop()                              -- stop it
## Action: making hits feel heavy
> impact(x, y)           -- shake + hit stop + sparks in one go
> hit_flash(enemy)       -- flash the enemy white for a moment
> hit_stop(0.08)         -- freeze the game for a split second
> blink(self, 1)         -- blink for 1 second (invincible after a hit)
> dissolve(enemy, 0.8)   -- melt away and disappear
> shockwave(x, y, 300)   -- a ripple-like shockwave
## Shooting
> background_effect("stars", "white", "#05060F", 2)   -- moving starfield
> self.trail = true                                    -- leave an afterimage
> screen_effect("bloom")                               -- make bright bullets glow
## Horror and exploring
> darkness(0.9)              -- make the screen dark (0 turns it off)
> self.light = 200           -- only the area around this object is bright
> self.light_flicker = true  -- flicker like a flame
> light(x, y, 150)           -- light up a spot (call it every time in update or draw)
> screen_effect("grain")     -- film grain
! You can also set the light radius in the Inspector. Tick "Show on top as UI" for scores and buttons so they don't get dark
## RPG and cozy games
> weather("snow")           -- snow. "rain" "petals" "leaves", "none" stops it
> screen_effect("night")    -- a night-time blue
> screen_effect("sepia")    -- for memory scenes
> background_effect("fog")  -- fog
## Retro
> screen_effect("dither")   -- fewer colors, dotted
> screen_effect("green4")   -- four greens, like an old handheld
> screen_effect("onebit")   -- two colors
> screen_effect("vhs")      -- video tape look
> background_effect("grid", "#FF4FD8", "#2A0A4A")   -- 80s-style grid to the horizon
! Only one screen effect at a time. Calling screen_effect replaces the previous one
]==],
    game = [==[
# Action & RPG basics
Four tools for finishing a whole action game or RPG. The platformer sample uses all of them.
## Tilemap
Each character is one tile. Write the map in the script, or in a text file (e.g. maps/stage1.txt).
> local map = tilemap{
>   tile = 32,                                -- tile size
>   file = "maps/stage1.txt",                 -- or map = { "....", "####" }
>   tiles = {
>     ["#"] = "images/ground.png",            -- image
>     ["="] = "#8B5A2B",                      -- color
>     ["%"] = { image = "images/tiles.png", frame = 2, frame_w = 16, frame_h = 16 },
>   },
>   solid = "#=%",                            -- characters you bump into
> }
! map:replace("o", ".") turns marks in the map into a list of places. Handy for placing coins or enemies.
## Moving with collisions (move)
move stops at solid tiles and at objects with solid = true.
> vy = vy + 2000 * dt                       -- gravity
> local hx, hy = move(self, vx * dt, vy * dt)
> if hy then vy = 0 end
> if self.on_ground and key_pressed("space") then vy = -800 end
! self.on_ground tells you the object is standing on a floor. Use it to decide if you can jump.
## Frame animation
Show several images in turn, or cut one image into frames of the same size.
> animate(self, { "images/walk1.png", "images/walk2.png" }, 8)
> self.frame_w, self.frame_h = 16, 16       -- size of one frame
> animate(self, { 1, 2, 3, 4 }, 10)         -- 1, 2, 3... from the top left
! Calling it every time in update is fine. The same animation does not restart.
## Camera
> camera_follow(self, 0.85)                 -- follow (0 = instantly, closer to 1 = slower)
> camera_limit(map)                         -- never show outside the map
> camera.zoom = 2                           -- 2x bigger
Objects with ui = true and anything drawn in draw_ui stay on the screen, whatever the camera does. Use them for scores and buttons.
## Saving
Saved data stays after the game is closed. It goes to "Documents/Hopla/saves/<game name>.lua".
> local best = load_save("best", 0)         -- 0 if nothing saved
> if score > best then save("best", score) end
> delete_save()                             -- delete everything
! You can save numbers, text, true/false and tables.
## Languages (play in other languages)
Make lang/en.lua (and so on) in the game folder and list "original = translation". Wrap text in tr.
> -- lang/en.lua
> return { ["はじめる"] = "Start", ["スコア {1}"] = "Score {1}" }
> text(tr("はじめる"), 100, 100, 32)
> text(tr("スコア {1}", score), 10, 10, 24)   -- score goes into {1}
> if language_button(20, 20) then return end  -- click for the next language
! The game starts in the OS language, else English, else the original language. The choice is saved. Text objects are translated without tr.
]==],
    physics = [==[
# 2D physics
The engine calculates falling, colliding, bouncing, rolling and stacking for you. The physics sample uses all of it.
## How to use it
Just give an object a body. You can also pick it under "Physics" in the inspector.
- body = "dynamic" : moves. Falls with gravity, bounces and rolls when it hits things (boxes, balls, the player)
- body = "static" : never moves. For floors, walls and platforms
- body = "kinematic" : you move its x, y from a script. Carries whatever stands on it (moving platforms, elevators)
> { name = "Ball", type = "circle", x = 300, y = 0, w = 40, h = 40, body = "dynamic", bounce = 0.7 }
! Circles (type = "circle") collide as circles, everything else as boxes. shape = "circle" makes an image round too.
! Solid tiles of a tilemap become static walls automatically.
## Properties
- bounce : bounciness (0 to 1)
- friction : grip (0 is ice, normal is 0.6)
- density : weight (normal is 1)
- fixed_rotation = true : never rotates (good for the player)
- gravity_scale : how much gravity applies (0 floats, -1 falls upward)
- bullet = true : very fast projectile (won't pass through thin walls)
- sensor = true : passes through things but still reports hits (goals, spikes, items)
- damping : air resistance
## Pushing and moving
> push(self, 0, -600)        -- a quick push upward (jump)
> force(self, 1500, 0)       -- keeps pushing while called every frame (rocket, wind)
> set_velocity(self, 300, nil)  -- set the speed (nil keeps that axis)
> local vx, vy = get_velocity(self)
> set_spin(self, 360)        -- spin (degrees per second)
> explode(x, y, 200, 12)     -- blow things away
! Writing x, y directly teleports the object there (its speed stays).
! self.on_ground tells you whether something is touching its feet.
## When things hit
> function on_hit(other, info)
>   if other.name == "Enemy" then hp = hp - 1 end
>   if info.speed > 300 then sound("sounds/hit.wav") end
> end
! Write on_hit in an object's script. other is what it hit (the map for tilemaps), info.speed is the impact speed. In main.lua you can write on_hit(a, b, info).
## Joining
> hinge(self, nil, cx, cy, 90, 5000)    -- pin to the screen and spin with a motor
> hinge(wheel, car, wheel.x + 20, wheel.y + 20)  -- attach a wheel to a car
> rope(self, { x = 640, y = 40 })       -- hang from a point (pendulum)
> rope(a, b, 80)  /  rope(a, b, nil, 4)  -- rope / spring
! hinge and rope return a joint. unjoin(joint) removes it.
## Looking things up
> local o, hx, hy = physics_ray(x1, y1, x2, y2)  -- first thing along a line
> local o = physics_at(mouse_world())            -- thing at a point
> physics_gravity(0, 0)                          -- zero gravity (normal is 0, 980)
! As a guide, 50 pixels = 1 meter. Very small things (under 5 pixels) or huge things tend to behave oddly.
]==],
    three = [==[
# 3D and first-person view
Make games where you see a 3D world through your own eyes, like racing, FPS and flight shooters. The samples race3d, fps3d and flight3d use all of it.
## Drawing in 3D
Inside draw, everything between begin_3d and end_3d is the 3D world. y is up and 1 means about one meter. The x, y, z of a shape is its center.
> function draw()
>   begin_3d{ x = px, y = 1.6, z = pz, yaw = yaw, pitch = pitch,
>             sky = { "#4A90D9", "#D8ECF7", "#6E9E54" }, fog = { "#D8ECF7", 40, 300 } }
>   plane(0, 0, 0, 200, 200, "#6EAA4E", "#66A048", 10)
>   cube(0, 1, -10, 2, 2, 2, "#0092B8")
>   sphere(4, 1, -12, 1, "red")
>   billboard("images/enemy.png", -4, 1, -12, 2)
>   end_3d()
> end
! The camera is set with yaw (left/right; 0 looks ahead, more turns right), pitch (up/down) and roll (tilt). You can also give look_x, look_y, look_z to aim at a spot.
! sky is the sky colors {top, horizon, ground}; fog is {color, start distance, end distance}. Fading far things into fog makes the world feel big and keeps it fast.
## Shapes
- cube(x, y, z, w, h, d, color, yaw) / cube_line(...)
- sphere(x, y, z, r, color)
- cylinder(x, y, z, r, h, color, top_r)
- plane(x, y, z, w, d, color, color2, tile)
- triangle_3d(x1, y1, z1, x2, y2, z2, x3, y3, z3, color)
- line_3d(...) / billboard(path, x, y, z, size) / model("models/car.obj", x, y, z, scale, yaw, pitch, roll)
! A cylinder with top_r 0 is a cone (tree leaves). plane with color2 and tile is a checker pattern. billboard is a picture that always faces you (enemies, trees). model draws .obj / .glb / .gltf files from the models folder.
## Moving and looking around
> local dx, dy, dz = forward_3d(yaw, pitch)
> x, z = x + dx * speed * dt, z + dz * speed * dt
> local rx, rz = right_3d(yaw)
> if mouse_pressed("left") then mouse_lock(true) end
> local mx, my = mouse_move()
> yaw = yaw + mx * 0.12
! mouse_lock(true) hides the mouse so you can look around. mouse_lock(false) gives it back. Letting the Esc key do that is kind to players.
## Collisions
> local d = ray_hit_sphere(x, 1.6, z, dx, dy, dz, ex, ey, ez, 1)
> local w = ray_hit_cube(x, 1.6, z, dx, dy, dz, wx, wy, wz, 4, 3, 4)
> if d and (not w or d < w) then score = score + 100 end
> if hit_sphere(bx, by, bz, 0.5, ex, ey, ez, 2) then boom() end
> local sx, sy = to_screen_3d(ex, ey, ez)
! Commands starting with ray_hit_ return how far a straight line (a bullet or a look) hits, or nil if it misses. Draw the score and crosshair in draw_ui so they show on top of the 3D.
## Clicking, light and effects
> local x, z = ground_at(mouse_x(), mouse_y(), 0)
> local ox, oy, oz, dx, dy, dz = ray_from_screen(mouse_x(), mouse_y())
! ray_from_screen and ground_at are the reverse of to_screen_3d: they turn a screen point into a 3D place (pick things, walk where you click).
> begin_3d{ x = 0, y = 6, z = 10, pitch = -30, light = { -1, 0.4, 0.2 }, ambient = 0.3, light_color = "#FFB080" }
> shadow_3d(px, pz, 1.2, 0.5)
> particles_3d(ex, ey, ez, "explosion")
> float_text_3d("+100", ex, ey + 1, ez, "yellow")
! light is the direction the light comes from, ambient is how bright the dark sides are. After glow_3d(true), things glow in their own color. cube can also tilt with pitch and roll.
> begin_3d{ x = 20, y = 20, z = 20, look_x = 0, look_y = 0, look_z = 0, ortho = 38, flat = true, outline = 3 }
! ortho gives an orthographic view (good for top-down puzzles and sims; far things don't shrink). flat paints colors with no light shading, and outline draws lines of the same width around objects and on box corners.
## 2D shapes
- triangle(x1, y1, x2, y2, x3, y3, color) / polygon({x1, y1, x2, y2, ...}, color)
- image_part(path, sx, sy, sw, sh, x, y, w, h, color)
! polygon can fill shapes that bend inward (sloped roads, plane bodies). image_part stretches part of a picture to any size (walls in a raycaster).
]==],
    online = [==[
# Online play
Players who join the same "room" can send data to each other. The online sample uses all of it.
## How it works
Games don't connect to each other directly. They talk through a "relay server". The server gives everyone in a room a number (1P, 2P...) and passes the data you send on to the others in the same room.
! To just try it, run node server/relay.js on your computer and start the game twice. server/README.md explains how to put the server on the internet.
## Joining a room
> net_join("lobby")   -- join the room called lobby
! Write the server address as online_server in project.lua (example: online_server = "wss://hopla-relay.yourname.workers.dev"). You can also pass it directly: net_join("lobby", "ws://...").
! Rooms are separate for each game title, so players of different games never mix. A room holds up to 16 players.
## Sending and receiving
> net_send({ kind = "pos", x = self.x, y = self.y })   -- send to everyone
> net_send({ kind = "hit" }, 2)                         -- send only to 2P
> function on_net_message(from, data)
>   if data.kind == "pos" then ... end
> end
! You can send numbers, text, true/false and tables. Objects and functions can't be sent, so send values such as x and y.
! Sending every frame is too much. For positions, 10 to 20 times a second is plenty. Moving toward the received position a little each frame makes it look smooth.
## People coming and going
- on_net_connect(id) : you joined the room. id is your number
- on_net_join(id) : someone arrived (also called for everyone already there when you join)
- on_net_leave(id) : someone left
- on_net_error(why) : couldn't connect or got cut off ("full" means the room is full)
## Checking
> net_status()   -- "offline" / "connecting" / "online" / "full" / "error"
> net_id()       -- your number
> net_players()  -- numbers of everyone in the room (you included)
> net_is_host()  -- is your number the smallest?
! For things one player should move and send to everyone, like enemies or a ball, let the player whose net_is_host() is true handle them so nothing drifts apart.
! The relay server just passes data along and has no cheat protection. It isn't suited to games with prizes or money at stake.
! json_encode(table) and json_decode(text) convert between tables and JSON text.
]==],
    api = [==[
# Command list
These are the commands you can use in scripts. Search with the box at the top. Press "Copy" on an example to paste it as is. In the script editor, press F1 on a command to jump here.
! Colors can be written as "red", "#ff8800" or {255, 128, 0}. Named colors: white black red green blue yellow orange purple pink gray skyblue brown
! Key names: "left" "right" "up" "down" "space" "enter" "escape" "shift" "ctrl" "a"-"z" "0"-"9" "f1"-"f12" "alt" "tab" "backspace" "delete" "home" "end" "pageup" "pagedown", numpad "kp0"-"kp9", symbols like "-" "," "." "/"
]==],
    errors = [==[
# Fixing errors
Errors are nothing to worry about. Hopla shows which file and line had the problem, what happened, and how to fix it. Here are the most common ones.
! Press "Open the script and fix it" on the error card and that line is shown in red. Fix it and save, and the game restarts by itself.
]==],
    keys = [==[
# Shortcuts
## Editor
- Ctrl+S: save
- Ctrl+Z / Ctrl+Y: undo / redo
- Ctrl+D: duplicate the selected object
- Ctrl+C / Ctrl+X / Ctrl+V: copy / cut / paste the selected object (you can paste into another scene too)
- Double-click an object (on the canvas or in the list) / press { } in the list: open its script
- Number fields accept expressions too (e.g. 1280/2, 100+32, (720-64)*0.5)
- Delete: delete the selected object
- Arrow keys: move the selected object by one grid square (by 1 while holding Shift)
- Hold Alt while dragging: don't snap to the grid
- Hold Shift while dragging a corner: keep the proportions
- Wheel: zoom / right-drag, middle-drag, Space + drag: move the view
- F5: run the game / F1: help
## Script editor
- Ctrl+S: save / Ctrl+Z: undo / Ctrl+Y: redo / Ctrl+C: copy line / Ctrl+X: cut line / Ctrl+/: comment or uncomment line / Ctrl+V: paste
- Shift+arrows / Shift+Home, End / Shift+click: select text (Ctrl+A selects all). With a selection, Ctrl+C / Ctrl+X copy or cut it, typing or Delete replaces or removes it, Tab / Shift+Tab indent or unindent the lines, Ctrl+/ comments them. Esc clears the selection
- Ctrl+← / Ctrl+→: move by word (add Shift to select) / double-click: select a word / Ctrl+Backspace: delete the previous word
- Alt+↑ / Alt+↓: move the line (or selected lines) up or down / Ctrl+D: duplicate the line (or selected lines)
- PageUp / PageDown: move one screen up or down / Ctrl+Home / Ctrl+End: go to the start or end of the file (hold Shift to select)
- Ctrl+F: find (type to search / Enter or F3: next / Shift+Enter: previous / Esc: close)
- Ctrl+H: replace (find text on top, replacement below. Tab switches fields / Enter: replace one and go to the next / Ctrl+Enter or "All": replace all. Ctrl+Z undoes it)
- Ctrl+G: go to line (type the number, then Enter)
- Tab or Enter: accept a suggestion / Up and Down: choose / Esc: close suggestions
- Inside find(" / image(" / sound(" / change_scene(" / find_group(", the names of objects, images, sounds, scenes and groups are suggested
- F1: open the explanation of the command under the cursor
- Ctrl + wheel, Ctrl + / Ctrl -: change the text size
## While the game runs
- F5: restart from the beginning
- Esc: stop the game (when it runs inside the editor)
]==],
    faq = [==[
# Troubleshooting
## "Windows protected your PC" appears and it won't start
- Hopla and exported games have no paid code signature, so Windows may stop them the first time
- On the blue screen, press "More info", then "Run anyway". It won't appear again after that
- If "Run anyway" doesn't appear, right-click the zip → "Properties" → check "Unblock" at the bottom → OK, then extract it again
## The game screen is black or empty
- Check that your objects are inside the cyan frame (the game screen)
- Check that "Visible" is ticked in the Inspector and that opacity is not 0
## An image does not show
- Put images in the images folder and write them as "images/name.png". Upper and lower case must match
## Nothing moves when I press keys
- Check that the script is attached to the object ("Script" in the Inspector)
- Check that you change self.x and so on inside update. Multiplying by dt, as in speed * dt, keeps the speed the same on every computer
## Text shows as "?" or boxes
- Your computer may not have a font for that language. Put a font named font.ttf in the project folder and the game will use it for text
## Pixel fonts look blurry / I want a different font for titles
- If font.ttf is a pixel font, write font_pixel = 32 (the height of one letter in dots) in project.lua. Sizes of 32, 64, 96… (its multiples) are scaled up sharply with no blur. Letters the font lacks (such as Japanese) are drawn smooth
- Put other fonts in a folder such as fonts and pass them 7th to text, like "fonts/Tile.ttf". For text objects in a scene, pick it in the inspector's "Font" field (the scene file gets font = "fonts/Tile.ttf")
- If fonts/Tile.ttf is a pixel font too, write it per file: font_pixel = { ["font.ttf"] = 32, ["fonts/Tile.ttf"] = 16 }
- If big headings in a smooth font (like a Mincho/serif font) look blurry, write font_base = { ["fonts/Mincho.otf"] = 160 } (the size the letter images are made at, 16–256; normally 48). It stays smooth, not pixelated, just sharper
## The editor is too small or too large
- Change "Interface size" and "Text size" in "Options"
## I want to give my game to someone
- Press "Export" → "For PC". An exe and the assets appear in the export folder. Give that whole folder (zip it)
- An exported game shows the Hopla icon and "Made with Hopla" for about 2 seconds when it starts (click, press a key or tap to skip; it does not appear when you press F5 in the editor)
- The game icon (Android home screen, browser tab, PC window) is the Hopla icon unless you choose one. Pick an image from images under "Icon" in "Project settings" on the right, or drag an image onto the icon box in the "Export" screen (same as icon = "images/my_icon.png" in project.lua; a square image such as 512×512 looks best)
## I want people to play on their phones
- Press "Export" → "For phones and browsers". A "name-web" folder and a "name-web.zip" appear in the export folder
- Double-click index.html in that folder to try it in a PC browser
- Upload the zip to a site such as itch.io as an HTML game, then open that page on a phone. The on-screen buttons (◀ ▶ A B) appear when touched
! A tap on a phone arrives as a left click, so on_click and mouse_pressed() work as they are
- For two or more fingers (move with the left hand, jump with the right, etc.), touch_count() gives the number of fingers, touch_x(i) / touch_y(i) the position, touch_id(i) the finger's number (same until lifted), touch_pressed(i) when it started touching and touch_released(number) when it was lifted
## Coming from Python or JavaScript
- "Not equal" is ~=, and "and / or / not" are the words and, or, not (!= && || ! do not work)
- if a then … elseif b then … else … end (not elif or { }, but then and end). To count, write for i = 1, 10 do … end
- Tables (lists) are { 1, 2, 3 } and start at 1. The length is #list; add with table.insert(list, v)
- Join text with .. ("Score: " .. score). There is no x += 1, so write x = x + 1
- "Nothing" is nil; true and false are lowercase (null, None and True do not work). Inside an object, the object itself is self
- Instead of waiting (sleep), use after(1, function() … end); to repeat, use every(1, function() … end)
## Getting back something you deleted or overwrote
- If Undo (Ctrl+Z) can't bring it back, look in the Documents/Hopla/rescue folder. It keeps deleted scenes, images and sounds replaced by dragging, files from before Claude (MCP) changed them, and anything that couldn't be saved
- Each file name starts with the project name. Copy the file you want back to its original place in the project folder
]==],
    about = [==[
# About Hopla
Hopla is a lightweight game engine that aims to let beginners make 2D games easily. It is free to use (MIT license).
- Inside: raylib (graphics, sound, input), Lua 5.4 (scripts) and Box2D (2D physics)
- You can share the games you make freely. THIRD_PARTY_LICENSES.txt, which goes with them, lists the licenses of the parts Hopla uses
## Fixing or adding translations
Create a lang folder next to hopla.exe and put a language file (for example en.lua) in it, and that translation will be used. A file for a new language adds it to the language list in Options.
]==],
  },
  api = {
    ["tilemap"] = "Makes a tilemap from a map written with characters. One character is one tile. tiles sets an image or color for each character, and solid sets the characters you bump into. Write the map in map, or in a text file with file.",
    ["map:find"] = "Returns the places (x, y, col, row) where that character is in the map. replace also changes them to a new character. Use it to place coins and enemies.",
    ["map:get"] = "Reads or changes a character by column and row (from 1). at(x, y) gives the character at a world position, and cell(x, y) turns a position into column and row.",
    ["move"] = "Moves an object and stops it at walls: tiles whose character is solid, and objects with solid = true. Returns whether it bumped sideways and whether it bumped up or down.",
    ["self.on_ground"] = "on_ground becomes true after move when the object stands on a floor. Objects with solid = true act as walls and floors for things moved with move.",
    ["is_solid_at"] = "Returns true if that position is a wall (a solid tile or an object with solid = true). Useful for making enemies turn at edges and walls.",
    ["animate"] = "Starts a frame animation. Pass a list of images, or a list of frame numbers (set frame_w and frame_h first). fps is frames per second. With loop = false it plays once and then calls done.",
    ["stop_animate"] = "Stops the animation and keeps the current frame.",
    ["self.frame"] = "Which frame to show when one image is cut into frame_w × frame_h pieces (1, 2, 3... from the top left).",
    ["camera"] = "The camera. x, y is the place shown in the middle of the screen, zoom is the size and rotation is the angle (degrees). If you set nothing it does not move.",
    ["camera_follow"] = "The camera follows an object. smooth = 0 follows instantly, closer to 1 follows more slowly. Pass nil to stop.",
    ["camera_limit"] = "Keeps the camera from showing anything outside this area. Pass a tilemap to use the size of the map.",
    ["camera_reset"] = "Puts the camera back (also stops following, the limit and the zoom).",
    ["to_world"] = "Converts between screen positions and positions in the game world. mouse_world() is the world position under the mouse. Use these when the camera moves.",
    ["draw_ui"] = "Called every frame to draw on the screen, whatever the camera does. Draw things that should stay fixed, like the score or HP.",
    ["save"] = "Saves a value. It stays after the game is closed. You can save numbers, text, true/false and tables. Saves go to Documents/Hopla/saves.",
    ["load_save"] = "Reads a saved value. Returns default if nothing has been saved yet.",
    ["delete_save"] = "Deletes a saved value. Leave out the name to delete everything. has_save returns true if the value is saved.",
    ["tr"] = "Returns the text in the current language. If lang/<code>.lua has no translation, the original text is used (the gap is logged once). {1} {2} are filled with the extra values.",
    ["language"] = "Returns the current game language (\"ja\", \"en\", ...). set_language switches it (saved), next_language goes to the next one.",
    ["languages"] = "Returns the list of languages you can choose (the original language and the ones in lang/). language_name returns a name like \"English\".",
    ["language_button"] = "Draws a button that switches language. When clicked it goes to the next language and returns true, so do nothing else with that click.",
    ["system_language"] = "Returns the language of the OS (browser, phone), like \"ja\" or \"en-US\". Usually use language instead.",
    ["start"] = "Called once when the scene starts. Use it to set the starting position and values.",
    ["update"] = "Called every frame (about 60 times a second). dt is the seconds since the last frame. Write movement here.",
    ["draw"] = "Called every frame after objects are drawn. Use it to draw your own pictures or text, like a score.",
    ["self"] = "The object this script is attached to. Read or change values like self.x.",
    ["self.x"] = "The position of the object's top-left corner. x grows to the right, y grows downward.",
    ["self.w"] = "The width and height of the object.",
    ["self.visible"] = "Set to false to hide the object (hit still works).",
    ["self.color"] = "The color, such as \"red\", \"#ff8800\" or {255, 128, 0}. For images it tints the picture.",
    ["self.rotation"] = "The rotation angle in degrees. Works for boxes and images.",
    ["self.text"] = "The text and size of a text object.",
    ["self.image"] = "The image file of an image object, and whether it is flipped.",
    ["self.name"] = "The object's name. Used when searching with find.",
    ["clear"] = "Fills the screen with one color.",
    ["rect"] = "Draws a box. rotation (degrees) is optional.",
    ["rect_line"] = "Draws the outline of a box.",
    ["circle"] = "Draws a circle. x, y is the center.",
    ["circle_line"] = "Draws the outline of a circle.",
    ["ellipse"] = "Draws an ellipse. x, y is the center; rx is the horizontal radius and ry the vertical one. Handy for shadows.",
    ["ellipse_line"] = "Draws the outline of an ellipse.",
    ["line"] = "Draws a line.",
    ["text"] = "Draws text. size and color are optional. Pass a 6th color to add an outline. Pass a font file 7th to draw with that font (e.g. text(\"Shrine\", 110, 130, 192, \"yellow\", nil, \"fonts/Tile.ttf\")).",
    ["text_width"] = "Returns how wide the text will be. Useful for centering. Pass a font file 3rd to measure with that font.",
    ["image"] = "Draws an image. x, y is the top-left corner. A scale of -1 flips it.",
    ["image_frame"] = "Cuts one image into frame_w × frame_h frames and draws only frame number frame (from 1, counting left to right from the top-left). A scale of -1 flips it.",
    ["triangle"] = "Draws a filled triangle. The points can go either way around.",
    ["triangle_line"] = "Draws the outline of a triangle.",
    ["polygon"] = "Fills the shape made by joining a list of points {x1, y1, x2, y2, ...}. Trapezoids and shapes that bend inward work too.",
    ["polygon_line"] = "Draws the outline of the shape made by joining a list of points.",
    ["image_part"] = "Draws part of an image (sx, sy, sw, sh) stretched into any box (x, y, w, h). A negative w flips it.",
    ["body"] = "Makes the object move with physics. \"dynamic\" falls and collides, \"static\" is a floor or wall that never moves, \"kinematic\" is a platform you move from a script.",
    ["bounce"] = "Physics properties: bounce (0 to 1), friction (grip), density (weight), shape (\"box\" / \"circle\"), fixed_rotation (no rotating), gravity_scale (gravity strength), bullet (fast projectile), sensor (pass through but still report hits), damping (air resistance).",
    ["on_hit"] = "Called when two physics objects start touching. other is what was hit (the map for tilemaps), info.speed is the impact speed, info.nx, info.ny point toward the other object.",
    ["push"] = "Gives a physics object a quick push in that direction. Its speed grows by x, y (jumps, launches).",
    ["force"] = "Keeps pushing a physics object in that direction. Call it every frame (rockets, wind, running).",
    ["set_velocity"] = "Sets the speed of a physics object (pixels per second). Passing nil keeps that axis.",
    ["get_velocity"] = "Returns the speed vx, vy of a physics object and its spin (degrees per second).",
    ["set_spin"] = "Sets how fast a physics object spins (degrees per second).",
    ["physics_gravity"] = "Sets gravity. Normal is 0, 980. 0, 0 is zero gravity, and it can point sideways too.",
    ["hinge"] = "Pins two objects together at point (x, y) so they can rotate. With b = nil it is pinned to the screen. Give motor_speed (degrees per second) to spin it with a motor. Returns the joint.",
    ["rope"] = "Ties two objects with a rope. Pass { x = , y = } as b to hang from that point. Give spring (1 to 10) to make it a spring. Returns the joint.",
    ["unjoin"] = "Removes a joint made by hinge or rope.",
    ["explode"] = "Blows physics objects away from that point. radius is how far it reaches, power is how strong.",
    ["physics_ray"] = "Casts a line from point 1 to point 2 and returns the first physics object hit and the hit point x, y. nil if nothing.",
    ["physics_at"] = "Returns the physics object at that point, or nil.",
    ["net_join"] = "Joins an online room and connects to players with the same room name. Without server, online_server in project.lua is used.",
    ["net_leave"] = "Leaves the room and disconnects.",
    ["net_send"] = "Sends data (numbers, text, true/false, tables) to the players in the room. Give a number as to to send only to that player.",
    ["on_net_message"] = "Called when data arrives from another player. from is the sender's number, data is what arrived.",
    ["on_net_connect"] = "Called when you have joined the room. id is your number.",
    ["on_net_join"] = "Called when someone joins the room. Also called for everyone already there when you join.",
    ["on_net_leave"] = "Called when someone leaves the room.",
    ["on_net_error"] = "Called when you can't connect or get cut off. why is \"full\" when the room is full.",
    ["net_status"] = "Returns \"offline\", \"connecting\", \"online\", \"full\" or \"error\".",
    ["net_id"] = "Returns your number in the room (1, 2, 3... in joining order). nil before you join.",
    ["net_players"] = "Returns the numbers of everyone in the room, smallest first. You are included.",
    ["net_is_host"] = "true if your number is the smallest in the room. Use it for things only one player should do, like moving enemies.",
    ["json_encode"] = "Turns a table into JSON text. json_decode does the reverse and returns nil if the text can't be read.",
    ["begin_3d"] = "Starts drawing the 3D world. x, y, z is where the camera is, yaw is left/right (0 looks ahead, more turns right), pitch is up/down, roll is tilt (degrees). sky is the sky colors {top, horizon, ground}, fog is {color, start distance, end distance}, fov is how wide you see, far is how far you see. light is the direction the light comes from {x, y, z} (where the sun is), ambient is how bright the unlit sides are (0 to 1, normally 0.58), light_color is the light's color. Use them for night or sunsets. ortho = 38 switches to orthographic view (far things stay the same size; the number is how many meters fit the screen height). flat = true paints colors as they are with no light shading, and outline = 3 draws lines of the same width (screen pixels) around objects and on box corners (color outline_color, \"#161616\" by default). Give look_x, look_y, look_z to look at that point instead of using yaw and pitch. near is how close things start to show (default 0.1). A bigger near cuts off close things but can reduce flicker on far ground.",
    ["end_3d"] = "Finishes drawing the 3D world. Use it as a pair with begin_3d.",
    ["cube"] = "Draws a box. x, y, z is the center; w, h, d are width, height and depth. yaw turns it. Each side gets its own brightness so it looks solid. pitch tilts it forward/back and roll tilts it sideways (roof slopes, falling over). The order is the same as model.",
    ["cube_line"] = "Draws the outline of a box.",
    ["sphere"] = "Draws a ball. x, y, z is the center.",
    ["cylinder"] = "Draws a cylinder. x, y, z is the center, h is the height. A top_r (top radius) of 0 makes a cone.",
    ["plane"] = "Draws a flat surface at height y (ground, floor, ceiling, water). With color2 and tile it becomes a checker pattern, which makes speed easy to feel.",
    ["triangle_3d"] = "Draws a 3D triangle. Use it for roads, hills, plane bodies and any shape you like.",
    ["line_3d"] = "Draws a 3D line. Good for bullet trails.",
    ["billboard"] = "Draws a picture that always faces the camera (enemies, trees, items). size is its height. frame, frame_w, frame_h pick one frame.",
    ["model"] = "Draws a 3D model file (.obj / .glb / .gltf). Put it in the models folder. scale is the size; yaw, pitch, roll turn it (degrees). Give scale as a table like {1, 4, 1} to stretch width, height and depth separately (it stretches in the model's own axes before turning, so turning keeps the thickness).",
    ["forward_3d"] = "Returns the forward direction for yaw and pitch as dx, dy, dz (length 1). Use it for moving and shooting.",
    ["right_3d"] = "Returns the right direction for yaw as rx, rz. Use it for side steps.",
    ["angle_3d"] = "Returns the yaw and pitch (degrees) for looking from point 1 to point 2. Use it to turn enemies toward the player or for homing missiles.",
    ["distance_3d"] = "Returns the distance between two points.",
    ["ray_hit_cube"] = "Shoots a straight line from (ox, oy, oz) toward (dx, dy, dz) and returns how far away it hits the box, or nil. For bullets and line of sight.",
    ["ray_hit_sphere"] = "Returns how far away a straight line hits a ball, or nil. For FPS bullets.",
    ["hit_cube"] = "Returns true if two boxes (center plus width, height, depth) overlap.",
    ["hit_sphere"] = "Returns true if two balls overlap.",
    ["to_screen_3d"] = "Returns where a 3D point shows up on the screen as sx, sy (nil if it is behind the camera). It uses the last begin_3d camera, so use it in draw_ui.",
    ["ray_from_screen"] = "Returns the 3D line through a screen point (sx, sy) as ox, oy, oz (start) and dx, dy, dz (direction, length 1). It is the reverse of to_screen_3d. Pass it straight to ray_hit_cube and friends to pick what was clicked. Uses the last begin_3d camera.",
    ["ground_at"] = "Returns where the ground under a screen point (sx, sy) is, as x, z. height is the ground height (0 if omitted). nil when pointing at the sky. Use it to walk to where the player clicked.",
    ["particles_3d"] = "Bursts particles at a 3D spot. Same kinds as particles (\"explosion\" \"sparks\" \"smoke\" \"dust\" \"confetti\" \"hit\" \"magic\" \"fire\" \"bubbles\" \"hearts\"). Color and count are optional. The bits are drawn inside the 3D scene at the next end_3d.",
    ["float_text_3d"] = "Shows text that floats up from a 3D spot and fades away (points, damage). It is drawn on top of the 3D scene.",
    ["glow_3d"] = "After glow_3d(true), things are drawn in their own color without getting darker from the light direction or ambient (glowing things, neon, lamps). glow_3d(false) turns it off. Every begin_3d turns it off again.",
    ["shadow_3d"] = "Draws a round shadow on the ground. size is the diameter, darkness is 0 to 1 (0.5 if omitted), y is the ground height (0 if omitted). Draw it before the object (right after the ground).",
    ["mouse_lock"] = "true hides the mouse and keeps it in the window (for looking around in an FPS). false gives it back.",
    ["mouse_move"] = "Returns how far the mouse moved since the last frame as mx, my. Works while mouse_lock is on.",
    ["image_size"] = "Returns the width and height of an image.",
    ["key"] = "true while the key is held down.",
    ["key_pressed"] = "true only at the moment the key is pressed. Good for jumping or confirming.",
    ["key_released"] = "true only at the moment the key is released.",
    ["mouse_x"] = "Returns the mouse position in game-screen coordinates.",
    ["mouse_y"] = "Returns the mouse y position.",
    ["mouse"] = "true while a mouse button is held. button is \"left\", \"right\" or \"middle\" (left if omitted).",
    ["mouse_pressed"] = "true only at the moment a mouse button is pressed.",
    ["mouse_over"] = "true if the mouse is over the object. Handy for making buttons.",
    ["touch_count"] = "Returns how many fingers are touching the screen.",
    ["touch_x"] = "Returns the position of finger i in game-screen coordinates.",
    ["touch_y"] = "Returns the y position of finger i.",
    ["touch_id"] = "Returns the number of finger i. The same finger keeps the same number until it is lifted (the order i changes when other fingers lift). Use it to tell fingers apart, e.g. move with one finger and jump with another.",
    ["touch_pressed"] = "Returns true only on the frame finger i started touching. A finger that slides while held does not count.",
    ["touch_released"] = "Returns true only on the frame the finger with number id (the number from touch_id) was lifted. Leave out the number to get true when any finger is lifted.",
    ["find"] = "Finds an object by name. Returns nil if there is none.",
    ["find_all"] = "Returns a table of all objects with that name.",
    ["find_group"] = "Returns a table of all objects in that group. Lets you handle objects with different names (a bat and a mushroom) together.",
    ["in_group"] = "Returns true if the object is in that group.",
    ["self.group"] = "The object's group, as text like \"enemy\". Separate with spaces to put it in several groups (\"enemy boss\").",
    ["spawn"] = "Makes a copy of an object (for bullets, enemies and so on). Pass a name or an object.",
    ["remove"] = "Removes an object.",
    ["hit"] = "true if two objects overlap (box collision).",
    ["hit_circle"] = "true if two circles overlap.",
    ["change_scene"] = "Switches to another scene.",
    ["current_scene"] = "Returns the name of the current scene.",
    ["sound"] = "Plays a sound effect. volume is 0 to 1 (1 if omitted). pitch is how high it sounds (1 is normal, 2 is an octave up, 0.5 down). Playing the same sound again does not cut the earlier one; they overlap (up to 9).",
    ["music"] = "Plays music on a loop.",
    ["stop_music"] = "Stops the music.",
    ["pause_music"] = "Pauses the music at its current position. resume_music() continues from there. Changing the same song's volume with music while paused keeps it paused.",
    ["resume_music"] = "Continues the music paused with pause_music() from where it stopped.",
    ["music_time"] = "Returns how many seconds into the current song it is (0 if there is no song). Use it to sync rhythm games or effects to the music.",
    ["width"] = "Returns the width and height of the game screen.",
    ["height"] = "Returns the height of the game screen.",
    ["time"] = "Returns the seconds since the game started.",
    ["fps"] = "Returns frames per second.",
    ["random"] = "Returns a whole number from a to b. random() alone gives a decimal from 0 to 1.",
    ["print"] = "Shows values at the bottom left of the screen and in the log. Handy for checking what happens.",
    ["quit"] = "Ends the game.",
    ["if"] = "Runs code only when the condition is true. Compare with == ~= < > <= >=.",
    ["for"] = "Repeats a set number of times.",
    ["while"] = "Repeats while the condition is true. If it never ends, the game freezes, so be careful.",
    ["local"] = "Makes a variable. With local, it can only be used inside that file.",
    ["function"] = "Makes your own function (command).",
    ["math.floor"] = "Drops the decimal part to make a whole number.",
    ["math.abs"] = "Returns the absolute value (the number without its minus sign).",
    ["math.min"] = "Returns the smaller / larger value. Handy for keeping things on screen.",
    ["math.sin"] = "Use it to make things sway back and forth.",
    ["tostring"] = "Turns a number into text / text into a number.",
    ["ipairs"] = "Goes through the items of a table in order.",
    ["table.insert"] = "Adds to a table / removes from a table.",
    ["table.sort"] = "Sorts a table. The compare function returns true only when a should come first (don't use <=).",
    ["table.concat"] = "Joins the strings and numbers in a table into one string, with sep between them.",
    ["on_click"] = "Called when the object is clicked (pressed and released without moving). Handy for buttons.",
    ["on_mouse_enter"] = "Called when the mouse moves onto / off the object.",
    ["on_drag_start"] = "Called when a drag starts / every frame while dragging. Only for objects with draggable = true.",
    ["on_drop"] = "Called when a dragged object is dropped. other is the object underneath (nil if none).",
    ["self.scale"] = "Size multiplier (1 is normal). Grows and shrinks around the center.",
    ["self.alpha"] = "Opacity. 0 is invisible, 1 is normal.",
    ["self.z"] = "Drawing order. Bigger values are drawn in front and get the mouse first.",
    ["self.draggable"] = "Set to true to drag it with the mouse. dragging is true only while it is being dragged.",
    ["self.hovered"] = "true while the mouse is over it (only for objects that use the mouse).",
    ["self.shadow"] = "Shadow, and border color and width (boxes and images).",
    ["self.outline"] = "Outline color of a text object.",
    ["tween"] = "Changes values smoothly. Seconds, motion (\"out\", \"back\", ...) and the done function are optional.",
    ["after"] = "Runs the function once after the given seconds.",
    ["every"] = "Runs the function again and again every given seconds. Call :stop() on the result to stop it.",
    ["bounce"] = "Makes it bounce with a little pop. Nice feedback for clicks.",
    ["stop_tweens"] = "Stops all tweens on that thing.",
    ["is_moving"] = "true while it is being moved by a tween.",
    ["ease"] = "Just calculates a motion curve (t is 0 to 1).",
    ["lerp"] = "Returns a value between a and b (a when t is 0, b when t is 1).",
    ["screen_effect"] = "Applies an effect to the whole screen: \"crt\" \"pixel\" \"vignette\" \"bloom\" \"wave\" \"rgb\" \"gray\" \"sepia\" \"invert\" \"blur\" \"dither\" \"green4\" \"onebit\" \"vhs\" \"grain\" \"glitch\" \"hurt\" \"night\" \"ink\". \"none\" removes it.",
    ["background_effect"] = "Shows a moving background: \"swirl\" \"waves\" \"dots\" \"stripes\" \"gradient\" \"stars\" \"fog\" \"grid\" \"checker\". \"none\" removes it.",
    ["shake"] = "Shakes the screen. Strength (8) and seconds (0.3) are optional.",
    ["flash"] = "Flashes the screen with that color for a moment.",
    ["fade_out"] = "Fades the screen out / back in. You can pass a function to run when it ends.",
    ["fade_in"] = "Fades in from a dark screen. Good at the start of a scene.",
    ["float_text"] = "Shows text that floats up and fades away. Good for showing points.",
    ["set_alpha"] = "Sets the opacity of what you draw next (0 to 1). Set it back to 1 when done.",
    ["arrange_hand"] = "Lays out cards in a fan. Cards with selected = true are lifted a little.",
    ["arrange_row"] = "Lines things up in a row from the left.",
    ["arrange_grid"] = "Lays things out in a grid.",
    ["shuffle"] = "Mixes up the order of a list (for shuffling a deck).",
    ["pick"] = "Picks one item from a list at random.",
    ["remove_from"] = "Takes that item out of the list.",
    ["contains"] = "true if the item is in the list.",
    ["object_at"] = "Returns the front-most object at that position.",
    ["dragging_object"] = "Returns the object being dragged right now (nil if none).",
    ["send"] = "Calls a function in another object's script.",
    ["particles"] = "Bursts particles at a spot. Kinds: \"explosion\" \"sparks\" \"smoke\" \"dust\" \"confetti\" \"hit\" \"magic\" \"fire\" \"bubbles\" \"hearts\". Color and count are optional.",
    ["emitter"] = "Keeps emitting particles from an object. :stop() stops it. It also stops when the object is removed.",
    ["weather"] = "Makes \"rain\" \"snow\" \"petals\" or \"leaves\" fall over the whole screen. The second value is the amount (1 is normal). \"none\" stops it.",
    ["impact"] = "Shake, hit stop and sparks in one go. A bigger power also adds a shockwave.",
    ["hit_stop"] = "Freezes the game for the given seconds so a hit feels heavy (about 0.05 to 0.1).",
    ["hit_flash"] = "Flashes an object white (or the color you give) for a moment.",
    ["blink"] = "Makes an object blink. Good for being invincible after a hit.",
    ["dissolve"] = "The object melts away and is removed. If you pass a function, it is called at the end instead of removing.",
    ["shockwave"] = "A ripple-like shockwave spreads from a spot. You can set the size, strength and seconds.",
    ["darkness"] = "Darkens the screen (0 to 1, 0 turns it off). The second value is the color of the dark. Only spots with light or self.light stay bright.",
    ["light"] = "Lights up a spot for one frame. Call it every time in update or draw. Set flicker to 1 to flicker like a flame.",
    ["self.light"] = "Light radius. With darkness, the area around this object is bright. light_flicker = true makes it flicker.",
    ["self.trail"] = "true (or a number to keep) leaves an afterimage behind as it moves.",
    ["self.ui"] = "true draws it above darkness and makes it front-most for the mouse too. For scores and buttons.",
  },
  err = {
    fullwidth = { "Full-width characters slipped in", "A full-width space or full-width symbol (such as （ ） ＝ ”) is where a command or symbol should be. Lua can only read half-width characters.", "Retype the full-width spaces or symbols on that line as normal half-width ones. The script editor shows full-width characters with a red background." },
    call_nil_global = { "There is no command called \"{name}\"", "You called {name}(...), but no function has that name. A typo or a difference in upper/lower case is the usual cause.", "Check the spelling. If it is your own function, check that function {name}() ... end is written above the place you call it." },
    call_nil_field = { "There is no function called \"{name}\"", "You called something.{name}(...), but there is no function {name} in it.", "Check the spelling, the difference between . and :, and whether the object really has that function." },
    call_nil = { "You called something empty (nil)", "The thing you called as a function was nil (empty).", "Check the spelling of the name you call and that the function exists." },
    call_value = { "You called something that is not a function", "You put ( ) after a number, text or something else that is not a function.", "Check that a variable and a function don't share the same name." },
    index_nil = { "\"{name}\" is empty (nil)", "You tried to take something out of {name}, as in {name}.xxx, but {name} holds nothing (nil). This often happens when find finds nothing.", "Make sure {name} has a value. When you use find, use the result only if it was found: if {name} then ... end." },
    index_nil_result = { "You tried to take something out of nil", "You wrote something like find(\"Name\").text, but no object with that name was found, so it was nil.", "Check that the object's name in the scene matches the name in find exactly (case and spaces too)." },
    find_nil = { "No object named \"{name}\" was found", "find(\"{name}\") found no object with that name in the current scene, so it returned nil, and then the code tried to use it.", "Check that the name in find matches the \"Objects\" list on the left exactly (upper/lower case and spaces too). If the object can disappear, only use it when it is found: if obj then ... end." },
    index_value = { "You tried to take something out of a non-table", "You used .xxx or [ ] on a number or text.", "Use print to show what the variable holds." },
    arith_nil = { "You did math with an empty (nil) value", "One of the values in an addition or multiplication was nil (empty). This often happens with a variable that has no value yet, or one with a misspelled name.", "Put a number into the variable first, for example in start() (local speed = 300). Also check the spelling." },
    arith_string = { "You did math with text", "You are calculating with text such as \"10\" as if it were a number.", "Turn it into a number first with tonumber(\"10\"). To join text, use .. instead of +." },
    arith_other = { "You did math with a value that can't be calculated", "You are adding (or similar) with a table or with true / false.", "Check what the variables in the calculation hold." },
    concat = { "You tried to join something that can't be joined with ..", "A value you joined with .. was nil or a table.", "Only numbers and text can be joined. If you're not sure, tostring(value) is safe." },
    compare = { "You compared things that can't be compared", "You used < or > between a number and nil, or a number and text.", "Check that both values are numbers. If one is nil, give it a number first." },
    compare_nil = { "You compared an empty (nil) value", "Among the values compared here with < or > ({name}), one was nil (empty). This often happens with a variable that has no value yet, or a misspelled name.", "Give it a number before comparing (for example self.hp = 3 in start()). Also check the spelling. Showing the values with print tells you which one is nil." },
    length = { "You used # on something without a length", "The thing you measured with # was nil or a number.", "# works on tables and text. Check that it has a value." },
    end_missing_at = { "An end is missing", "The function / if / for that starts on line {name} has no end to close it.", "Write end at the close of the block that starts on line {name}. You need one end for each function, if, for and while." },
    end_missing = { "An end is missing", "A function / if / for has no end to close it.", "Write end at the close of the block. You need one end for each function, if, for and while. Lining up the indentation makes it easier to spot." },
    end_extra = { "There are too many ends", "There is an end with nothing to close.", "Delete the end on that line, or check whether an if / function is missing above it." },
    eof_expected = { "There is something extra", "Something is written where the script should already be over. Usually there are too many ends.", "Look over the ends and symbols around that line." },
    op_assign = { "Lua has no {name}", "\"{name}\" is from other languages and does not work in Lua.", "Instead of x {name} 1, write x = x + 1 (the same goes for - * /)." },
    op_incr = { "Lua has no ++", "Adding 1 with \"++\" does not work in Lua.", "Write x = x + 1 instead of x++." },
    op_neq = { "\"Not equal\" is written ~=", "\"!=\" is from other languages and does not work in Lua.", "Change if a != b then to if a ~= b then." },
    op_eq3 = { "\"Equal\" is written ==", "\"===\" is from other languages and does not work in Lua.", "Change if a === b then to if a == b then." },
    op_ternary = { "Lua has no ? :", "\"condition ? A : B\" is from other languages and does not work in Lua.", "Write x = condition and A or B (e.g. x = hp > 0 and \"OK\" or \"NG\"). If A can be nil or false, use if … then … else … end." },
    trailing_comma = { "There is an extra comma before )", "A comma comes after the last value, as in f(a, b,). Inside Lua parentheses the last value can't have a comma.", "Remove the last comma: f(a, b). Inside a table { } a last comma is fine." },
    op_brace = { "Lua does not use { } for blocks", "Other languages wrap blocks in { }, but Lua uses \"then ... end\", \"do ... end\" and \"function ... end\". { } is only for making tables.", "Change function update(dt) { ... } to function update(dt) ... end, and if a then { ... } to if a then ... end." },
    else_if = { "else if is written as one word: elseif", "Writing else if as two words starts a new if inside the else, so one end is missing.", "Change else if to elseif (no space)." },
    op_and = { "\"And\" is written and", "\"&&\" is from other languages and does not work in Lua.", "Change if a && b then to if a and b then." },
    op_or = { "\"Or\" is written or", "\"||\" is from other languages and does not work in Lua.", "Change if a || b then to if a or b then." },
    op_not = { "\"Not\" is written not", "\"!\" is from other languages and does not work in Lua.", "Change if !a then to if not a then." },
    index_key_nil = { "The table key is nil", "In table[key] = value, the key is nil (nothing).", "Check that the variable used as the key has a value. A typo in its name also makes it nil." },
    index_nan = { "The table key is NaN (not a number)", "In table[key] = value, the key is NaN, which comes from a calculation like 0/0. NaN cannot be a key.", "Check the expression that computes the key. Look for a division by 0, such as dividing by a width or size that is still 0 (e.g. size in grid[math.floor(x / size)])." },
    div_zero = { "Dividing by 0", "You tried to divide by 0 with // or %. That is not possible.", "Before dividing, check with if that the number is not 0." },
    then_eq = { "Use == to compare", "You used = inside if. = means \"put into\", == means \"compare\".", "Change if a = 1 then to if a == 1 then." },
    then_missing = { "A then is missing", "if and elseif need then after the condition.", "Check that it looks like if condition then ... end." },
    do_missing = { "A do is missing", "for and while need do after them.", "Check that it looks like for i = 1, 10 do ... end." },
    unfinished_string = { "A text string is not closed", "Text that starts with \" is not closed before the end of the line.", "Put \" at the end of the text. Also check that it isn't a full-width ”." },
    paren_missing = { "A ) is missing", "A bracket opened with ( is not closed.", "Check that the number of ( and ) match." },
    brace_missing = { "A } is missing", "A table started with { is not closed.", "Check that the number of { and } match. Separate the items inside with ,." },
    eq_expected = { "Something is written wrong", "Something else appears where = should follow a name. A misspelled command or forgotten ( ) is the usual cause.", "Check the spelling of the command on that line and whether it has ( )." },
    func_args = { "A function call is missing its ( )", "A function call has no ( ).", "Put ( ) after the name. Example: jump() instead of self:jump" },
    name_expected = { "A name should be here", "local and function must be followed by a name. Names can't start with a digit or contain symbols.", "Start names with a letter or _ (e.g. speed, enemy_count)." },
    malformed_number = { "A number is written wrong", "It can't be read as a number, for example because digits and letters are stuck together.", "Write numbers like 1.5 or 100. Names can't start with a digit." },
    unexpected_symbol = { "Something is written oddly", "A symbol or word appears where it shouldn't.", "Look over the brackets and symbols on that line and the line before it. Also check for full-width characters." },
    elif = { "Lua has no elif", "Python's elif is written elseif in Lua (one word, with no space between else and if).", "Change elif to elseif. Example: if a then ... elseif b then ... end" },
    slash_comment = { "// comments do not work in Lua", "In Lua, // is floor division (divide and drop the decimals). So the words after // were read as a variable, which caused the error.", "Lua comments start with --. Example: x = 1 -- explanation here" },
    square_list = { "Lists are made with { }, not [ ]", "Writing [1, 2, 3] is a list in other languages. In Lua, tables are made with { }.", "Write it with { } like { 1, 2, 3 }. To take a value out, use [ ] like list[1] (counting starts at 1)." },
    return_last = { "Something is written after return", "In Lua, return must be the last thing in its block (a function or an if). Something comes after the return, so Lua expected an end there.", "Move return to the last line, or wrap it in an if to leave early: if condition then return end" },
    stack_overflow = { "A function keeps calling itself", "A function kept calling itself again and again and never stopped.", "Check whether the function calls itself, and that there is a condition that stops it." },
    bad_escape = { "A \\ in text is used wrong", "Inside \"...\", \\ starts a special code such as \\n (new line). Writing \"C:\\Users\" makes Lua stop at a code it does not know.", "Write two of them (\\\\), or use / instead (for example \"images/player.png\")." },
    unfinished_long = { "A [[ or --[[ is not closed", "A long string started with [[, or a long comment started with --[[, has no closing ]].", "Add the matching ]] for the [[ that starts at the line shown." },
    break_outside = { "break is outside a loop", "break leaves a for or while loop early, but here it is not inside a loop.", "To leave a function early, use return. To leave a loop, put break inside for ... end." },
    no_int = { "A decimal was given where a whole number is needed", "A value such as 1.5 is used where a whole number is required, such as a count or a position.", "Round it down with math.floor(value), or change the calculation so it gives a whole number." },
    too_many_locals = { "Too many local variables", "One function (or the outer level of a file) can have at most 200 locals.", "Put related values in a table (for example local enemy = { x = 0, y = 0, hp = 3 }), and split long code into functions." },
    const_assign = { "Tried to change the constant \"{name}\"", "A local marked <const> cannot be changed later.", "Remove <const> if you want to change the value." },
    concat_list = { "table.concat got a {name}", "table.concat can only join strings and numbers. Tables, nil and true/false cannot be joined.", "Check the contents first. For a list of objects, build a table of just the names and pass that (e.g. names[#names+1] = o.name)." },
    sort_order = { "The compare function for table.sort is wrong", "The compare function must return true only when a should come before b. Using <= or >=, or always returning true, makes the order impossible and gives this error.", "Compare with < or >, like function(a, b) return a.score > b.score end (so equal values return false)." },
    insert_args = { "Wrong number of values for table.insert", "table.insert only takes (table, value) or (table, position, value). Passing two or more values at once, or only the table, gives this error.", "Insert one at a time (e.g. table.insert(list, a) table.insert(list, b)). To store x and y together, wrap them: table.insert(list, { x = 1, y = 2 })." },
    pos_bounds = { "The position for {name} is outside the table", "For table.insert the position must be 1 to length+1, and for table.remove 1 to length. A larger number or 0 gives this error.", "To add at the end, leave out the position: table.insert(list, v). Check the length with #list before removing." },
    bad_arg_nil = { "\"{name}\" is missing a value", "Value number {arg} passed to {name}(...) is nil (nothing stored yet) or missing. A misspelled variable name, or using a variable before giving it a value, is the usual cause.", "Check how to write {name} in the Command list and pass every value it needs." },
    bad_arg = { "\"{name}\" got the wrong kind of value", "{name}(...) got a value of the wrong kind, for example text where a number should be.", "Check how to write {name} in the Command list." },
    bad_arg_range = { "A value passed to \"{name}\" is out of range", "Value number {arg} passed to {name}(...) is the right kind (a number, for example), but it is outside the range that can be used (a negative number, or one that is too big).", "Check what the value is with print, and keep it inside the range that can be used." },
    for_number = { "The numbers in for are wrong", "In for i = a, b do, a or b is not a number (for example nil).", "Check that the values used in for are numbers." },
    for_syntax = { "This for is written the wrong way", "Lua's for is not written like for i = 1 to 10, for (i = 0; i < 10; i++), 1..10, or for i in 10 from other languages.", "To count, write for i = 1, 10 do … end (start, end with a comma). To go through a table, write for i, v in ipairs(list) do … end." },
    for_table = { "A table was put directly after in", "In for _, o in find_all(\"Coin\") do, the table (the result of find_all or find_group, etc.) is written right after in, so Lua cannot take its items one by one.", "Wrap it in ipairs( ): for _, o in ipairs(find_all(\"Coin\")) do. Always add ipairs when going through the items of a table." },
    for_nil = { "The table after in is nil", "In for _, v in ipairs(list) do (or pairs), list has nothing in it yet (nil). Usually the table was never created, or the variable name is misspelled.", "Create the table before using it: local list = {} . If you use the result of find_all(\"Name\"), also check the spelling of the name." },
    local_fn_self = { "A local function cannot call itself", "When you write local {name} = function() ... end, the name {name} only exists after the end. So calling {name}() inside the function calls a {name} that has nothing in it yet (nil).", "Write it as local function {name}() ... end instead. Then the function can call {name} from inside too." },
    for_count = { "A table was used as a for number", "In for i = 1, b do, b is a table (such as the result of find_all) instead of a number.", "Use # to get the number of items: for i = 1, #list do. To go through the items, for _, o in ipairs(list) do is easier." },
    plus_string = { "+ was used with text", "In Lua, + only adds numbers. You cannot join text and a number with +, as in \"Score: \" + score.", "Use .. to join text: \"Score: \" .. score. If you meant to add numbers, check that no text got in (tonumber converts text to a number)." },
    random_empty = { "The random range is reversed", "In random(a, b), a is larger than b (e.g. random(10, 1)), so there is no number to pick.", "Put the smaller number first: random(1, 10). If you use variables, check that a does not go over b." },
    method_global = { "{name} is not called with :", "You wrote obj:{name}(...), but {name} is a regular command, not a function inside the object.", "Pass the object as the first value: {name}(obj) instead of obj:{name}()." },
    endless_loop = { "This loop never ends", "A while or repeat loop kept running for 5 seconds, so the game was stopped (otherwise the window would freeze).", "Check that the variable in the loop condition changes inside the loop (for example x = x + 1 inside while x < 10 do). For movement that should advance a little each frame, write it in update(dt) instead of a loop." },
    user_error = { "Your script stopped with error", "", "An error(\"...\") (or assert) written in your script was called. The text above is the message you wrote. If you did not mean to stop here, check the condition and the values just before that line." },
    engine = { "A game command reported a problem", "", "Read the message and check the file name or value. Write image and sound paths from the project folder (e.g. images/player.png)." },
  },
