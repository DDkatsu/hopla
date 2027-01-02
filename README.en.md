# Hopla v1.0.0-beta.5

**English** | [日本語](README.md)

A light, easy-to-learn, free 2D game engine for Windows, scripted in Lua.
Website: https://ddkatsu.github.io/hopla/
It comes with an editor: place objects in a scene, tweak them in the Inspector, and press ▶ to play.
Everything runs from a single `hopla.exe` (about 2.5 MB). No installation needed.

## Download, bug reports and support

- **Download**: get `hopla-…-windows.zip` from [Releases](../../releases/latest)
- **Bug reports and requests**: use [Issues](../../issues/new/choose). Just fill in what you know, that's fine
- **Support (donations)**: Hopla is free. If you like it, backing it on [GitHub Sponsors](https://github.com/sponsors/DDkatsu) helps keep development going (the "♡ Sponsor" button at the top of this page opens it too)

If Windows says "Windows protected your PC", click "More info" → "Run anyway". It shows up because the exe isn't signed.

Hopla is made in Japan, so some sample games, code comments and the CHANGELOG are in Japanese. The editor itself, its help and error messages are fully available in English (and 7 other languages).

## Sample games you can play right away

The `games` folder in the zip has 8 games made with Hopla (falling-block puzzle, one-stroke paint puzzle, side-scrolling action, RPG, top-down racing, cockpit-view racing, first-person shooter, 3D flight shooter). Press "Play sample games" on the start screen to see the list. Pick one and it gets copied to "Documents\Hopla" and opened (the original stays untouched). You can read their scripts too. The list is in [games/README.md](games/README.md) (Japanese).

## Getting started

1. Unzip anywhere you like and double-click `hopla.exe`
   - If a blue screen says "Windows protected your PC", click "More info" → "Run anyway" (it only appears the first time, because there's no paid code signature). If "Run anyway" doesn't show up, right-click the zip → "Properties" → check "Unblock" → OK, then unzip it again
2. Type a name under "Create a new project", choose "PC", "Phone (tall)" or "Phone (wide)", and press "Create" (this sets the screen size and whether on-screen arrow buttons appear; you can change it later)
3. A sample scene opens (a player, coins, a floor and a message)
4. Press "▶ Run game" at the top to play (move with the arrow keys and collect the coins)

Projects are saved in the "Documents\Hopla" folder.

New to this? [Make your first game (Coin Catch)](docs/TUTORIAL.en.md) walks you through a complete game in about 20 minutes (the finished version is `sample-code/coin-catch`).

If you get stuck, press "Help" at the top right (F1). It covers getting started, the editor screen, script basics, the command list, fixing errors, shortcuts and FAQ.

## Options

Change these from "Options" at the top right (saved to "Documents\Hopla\settings.lua").

- Language: 日本語 / English / 简体中文 / 繁體中文 / 한국어 / Español / Français / Deutsch / Português (starts out matching your Windows language)
- Interface size: Auto (follows Windows display scaling) / 75–200%
- Text size: Small / Normal / Large / Very large
- Script text size, grid size
- Autosave, hints at the bottom, error check before running, input suggestions: each can be turned on or off
- New version notice: once a day Hopla checks GitHub Releases, and if there's a new version it shows up next to "Hopla" on the start screen (click it to open the download page). You can turn this off

### Fixing or adding translations

Make a `lang` folder next to `hopla.exe` and put a language file (e.g. `en.lua`) in it, and Hopla will use that one instead.
Add a file for a new language and it appears in the language list in Options. The source files are in `lang/` in the source code.

## The editor screen

| Area | What you can do |
|---|---|
| Top left "Scenes" | Switch, add and delete scenes (screens). ★ marks the scene that opens when the game starts |
| Left "Objects" | Place rectangles, circles and text. Select from the list, change draw order with ↑↓, duplicate, delete |
| Center "Scene view" | Drag to move, drag the corner squares to resize. Mouse wheel zooms, right-drag pans |
| Script editing | Press "Open" in the Inspector to write scripts inside the editor. Syntax colors, line numbers and input helper buttons |
| Right "Inspector" | Adjust name, position, size, rotation, color, text, image and script. With nothing selected: game title and screen size |
| Bottom "Assets" | Click an image to place it in the scene (or drag it where you want). Sounds can be previewed. Drag a script onto an object to attach it |

- Just drag image (png / jpg) and sound (wav / ogg / mp3) files onto the editor window to import them
- Changes are saved automatically. Ctrl+Z undoes
- Press "Export" to get a folder ready to share (GameName.exe plus assets). Hand out the whole folder and people can play
- An exported game shows the Hopla icon and "Made with Hopla" for about 2 seconds when it starts (click, press a key or tap to skip)

Text fields: ←→ moves the cursor / Home and End jump to start and end / click to place the cursor / Ctrl+A selects all (typing then replaces it) / Ctrl+C, Ctrl+X, Ctrl+V / Delete removes the character to the right. Clicking a number field selects all of it, so you can just type a new number

Shortcuts: Ctrl+Z undo / Ctrl+Y redo / Ctrl+S save / Ctrl+D duplicate / Delete delete / arrow keys move one grid step / F5 run / hold Alt while dragging to skip grid snapping

## Writing scripts

Press "＋ New" in the Inspector to create a script for the object.
Inside a script, `self` is that object.

```lua
local speed = 300

function start()        -- once, when the scene starts
  self.text = "Start!"
end

function update(dt)     -- every frame (dt is seconds since the last frame)
  if key("right") then self.x = self.x + speed * dt end

  local coin = find("Coin")             -- find an object by name
  if coin and hit(self, coin) then      -- if they overlap
    remove(coin)                        -- remove it
    sound("sounds/coin.wav")
  end
end
```

On touch screens, a d-pad and A / B buttons appear on screen (`key("left")` and friends, `key("space")` (A) and `key("enter")` (B) work as they are).

What you can change on `self`: `x` `y` `w` `h` `rotation` `color` `visible` `text` `size` `image` `flip`

### Scene and object commands
| Command | Description |
|---|---|
| `find("name")` | Find one object by name |
| `find_all("name")` | Collect every object with that name |
| `spawn("name", x, y)` | Duplicate an object and place it (for bullets, enemies and so on) |
| `remove(obj)` | Remove an object |
| `hit(a, b)` | true if two objects overlap |
| `mouse_over(obj)` | true if the mouse is over the object |
| `change_scene("name")` | Switch to another scene |
| `current_scene()` | Name of the current scene |

## Code-only games (advanced)

You can also skip the editor and write everything in `main.lua`.
Drag and drop a folder containing `main.lua` onto `hopla.exe` to run it.
The bundled `sample-code` folder ("Hoshi Atsume") is an example.

What `main.lua` looks like:

```lua
config = { width = 800, height = 600, title = "My first game", background = "black" }

function start() x = 100 end
function update(dt) if key("right") then x = x + 200 * dt end end
function draw()
  circle(x, 300, 20, "yellow")
  text("Hello!", 20, 20, 32, "white")
end
```

## Commands

### Drawing
| Command | Description |
|---|---|
| `rect(x, y, w, h, color, rotation)` | Rectangle (filled) |
| `rect_line(x, y, w, h, color, thickness)` | Rectangle (outline) |
| `circle(x, y, radius, color)` | Circle (filled) |
| `circle_line(x, y, radius, color, thickness)` | Circle (outline) |
| `ellipse(x, y, radius_x, radius_y, color)` / `ellipse_line(...)` | Ellipse (filled / outline). x, y is the center |
| `line(x1, y1, x2, y2, color, thickness)` | Line |
| `text(text, x, y, size, color)` | Text (Japanese and other scripts OK) |
| `text_width(text, size)` | Returns the width of the text (handy for centering) |
| `image(file, x, y, scale, angle, color)` | Image (png / jpg). A negative scale flips it horizontally |
| `triangle(x1, y1, x2, y2, x3, y3, color)` / `triangle_line(..., color, thickness)` | Triangle (filled / outline) |
| `polygon({x1, y1, x2, y2, ...}, color)` / `polygon_line(points, color, thickness)` | Polygon. Trapezoids and concave shapes fill fine too |
| `image_part(file, src_x, src_y, src_w, src_h, x, y, w, h, color)` | Draw part of an image, stretched into any rectangle |
| `image_frame(file, frame, frame_w, frame_h, x, y, scale, angle, color)` | Split one image into frames and draw just one (frames start at 1, counted left to right from the top left) |
| `image_size(file)` | Returns the image's width and height |
| `clear(color)` | Fill the screen |

Colors can be a name like `"red"`, Japanese like `"赤"`, `"#ff8800"`, or `{255, 128, 0}`.
Color names: white black red green blue yellow orange purple pink gray darkgray lightgray skyblue brown transparent / 白 黒 赤 緑 青 黄 橙 紫 桃 灰 水色 茶

### Input
| Command | Description |
|---|---|
| `key("left")` | true while the key is held |
| `key_pressed("space")` | true only on the frame it's pressed |
| `key_released("space")` | true only on the frame it's released |
| `mouse_x()` `mouse_y()` | Mouse position |
| `mouse("left")` / `mouse_pressed("left")` | Mouse buttons (left / right / middle) |

Key names: `left right up down space enter escape shift ctrl alt tab backspace delete`, `a`–`z`, `0`–`9`, `f1`–`f12` (F5 is used for reloading)

### Sound
| Command | Description |
|---|---|
| `sound(file, volume)` | Play a sound effect (wav / ogg / mp3, volume 0–1) |
| `music(file, volume)` | Loop background music |
| `stop_music()` | Stop the music |

### Handy stuff
| Command | Description |
|---|---|
| `hit(ax, ay, aw, ah, bx, by, bw, bh)` | true if two rectangles overlap (`hit(a, b)` works for objects too) |
| `hit_circle(x1, y1, r1, x2, y2, r2)` | true if two circles overlap |
| `random(1, 6)` | Integer from 1 to 6. `random()` gives a decimal from 0 to 1 |
| `width()` `height()` | Screen size |
| `time()` | Seconds since start |
| `fps()` | Current FPS |
| `print(...)` | Shows text at the bottom left for a few seconds (for debugging) |
| `touch_count()` | Number of fingers on the screen |
| `touch_x(n)` `touch_y(n)` | Position of finger n (in game screen coordinates) |
| `quit()` | Quit the game |

To split code into files, `require("enemy")` loads `enemy.lua` from the same folder.

## Smooth motion, screen effects and card games

There are commands for making games that feel good to touch, like card games and puzzles. See the editor's help ("Motion and effects", "Making a card game") for details.

- Smooth movement: `tween(self, { x = 500, scale = 1.2 }, 0.3, "back")` (easing: linear / in / out / inout / back / elastic / bounce), `after` `every` `bounce`
- Full-screen effects: `screen_effect("crt")` (crt / pixel / vignette / bloom / wave / rgb / gray / sepia / invert / blur / dither / green4 / onebit / vhs / grain / glitch / hurt / night / ink). You can also write your own shader as `shaders/name.fs`
- Moving backgrounds: `background_effect("swirl", color1, color2, speed)` (swirl / waves / dots / stripes / gradient / stars / fog / grid / checker)
- Game feel: `shake` `flash` `fade_out` `fade_in` `float_text` (floating text)
- Visual properties: `self.scale` `self.alpha` `self.z` (draw order) `self.shadow` `self.border` `self.outline`
- Mouse: write `on_click` `on_mouse_enter` `on_mouse_exit` `on_drag_start` `on_drop(other)` in a script and they get called. Check "Can be dragged with the mouse" in the Inspector to make an object draggable
- Cards: `arrange_hand` (fanned hand) `arrange_row` `arrange_grid` `shuffle` `pick` `remove_from` `contains` `object_at` `send`

`sample-code/card-demo` is a small card sample using these. Drag the folder onto the editor window to open it.

`sample-code/group-demo` shows how to give differently named objects (a bat and a mushroom, say) the same group in the Inspector and check them all at once with `find_group("enemy")`.

### Effects by genre

Effects commonly used in action, shooters, horror, RPGs, retro games and more. See "Effects by genre" in the help for details.

- Particles: `particles(x, y, "explosion")` (explosion / sparks / smoke / dust / confetti / hit / magic / fire / bubbles / hearts). For a continuous stream, `emitter(self, "fire", 30)`
- Hit feedback: `impact(x, y)` (shake + hit stop + sparks), `hit_stop` `hit_flash` `blink` `dissolve` (melt away) `shockwave`
- Light and darkness: `darkness(0.9)` darkens the screen, and only spots with `self.light = 200` (or "Light radius" in the Inspector) or `light(x, y, 150)` stay lit. Check "Show on top as UI" on scores and buttons so they don't get darkened
- Weather: `weather("rain")` (rain / snow / petals / leaves)
- Afterimages: `self.trail = true`

In `sample-code/fx-demo`, press keys 1–5 to see combinations for each genre.

## Action and RPG basics (tilemaps, animation, camera, saving)

The `sample-code/platformer` sample (`sample/platformer` in the source) uses all of these. See "Action & RPG basics" in the help for details.

```lua
-- Tilemap: one character is one tile. Can also be written in a text file
local map = tilemap{ tile = 48, file = "maps/stage1.txt",
  tiles = { ["#"] = "images/ground.png", ["="] = "#C86E46" }, solid = "#=" }
for _, p in ipairs(map:replace("o", ".")) do spawn("Coin", p.x, p.y) end

-- Move with collisions (stops at walls; self.on_ground is true when standing on a floor)
vy = vy + 2000 * dt
local hx, hy = move(self, vx * dt, vy * dt)
if hy then vy = 0 end

-- Frame animation (a list of images, or frame numbers in one image split into frame_w × frame_h)
self.frame_w, self.frame_h = 16, 16
animate(self, { 1, 2, 3, 4 }, 10)

-- Camera (objects with ui = true and anything drawn in draw_ui stay fixed on screen)
camera_follow(self, 0.85)
camera_limit(map)

-- Saving (stored in Documents/Hopla/saves/GameName.lua)
local best = load_save("best", 0)
if score > best then save("best", score) end
```

## 2D physics (fall, collide, bounce)

Just add `body` to an object and it falls with gravity, collides, bounces and rolls (powered by Box2D). You can also pick it under "Physics" in the Inspector. Sample: `sample-code/physics`. See "2D physics" in the help for details.

```lua
-- In a scene: dynamic = moves / static = fixed floors and walls / kinematic = platforms moved by script
{ name = "Ball", type = "circle", x = 300, y = 0, w = 40, h = 40, body = "dynamic", bounce = 0.7 }
-- Other properties: friction density shape fixed_rotation gravity_scale bullet sensor damping

push(self, 0, -600)                 -- a quick push (jump)
force(self, 1500, 0)                -- keep pushing (every frame)
set_velocity(self, 300, nil)        -- set the velocity / get_velocity(self)
explode(x, y, 200, 12)              -- blast things away
hinge(self, nil, cx, cy, 90, 5000)  -- pin it and spin it with a motor
rope(self, { x = 640, y = 40 })     -- hang it (for a spring: rope(a, b, nil, 4))
local o, hx, hy = physics_ray(x1, y1, x2, y2)
physics_gravity(0, 0)               -- zero gravity

function on_hit(other, info)        -- called when a collision starts (info.speed is the speed)
  if other.name == "Enemy" then hp = hp - 1 end
end
```

Solid tiles in a tilemap automatically become fixed walls.

## 3D and first-person view (racing, FPS, flight)

Anything between `begin_3d{...}` and `end_3d()` is drawn in a 3D world. y is up, and 1 unit is about 1 meter. Samples: `sample-code/race3d` (first-person racing), `sample-code/fps3d` (FPS), `sample-code/flight3d` (cockpit-view flight shooter). See "3D and first-person view" in the help for details.

```lua
function draw()
  begin_3d{ x = px, y = 1.6, z = pz, yaw = yaw, pitch = pitch, roll = 0, fov = 70,
            sky = { "#4A90D9", "#D8ECF7", "#6E9E54" },   -- sky (top, horizon, ground)
            fog = { "#D8ECF7", 40, 300 } }               -- fog (color, start, end)
  plane(0, 0, 0, 200, 200, "#6EAA4E", "#66A048", 10)     -- ground (checkered)
  cube(0, 1, -10, 2, 2, 2, "#0092B8", 45)                -- box (x, y, z is the center, last is the angle)
  sphere(4, 1, -12, 1, "red")
  cylinder(-4, 2, -12, 1.5, 4, "#2E7D32", 0)             -- top radius 0 makes a cone
  triangle_3d(-5, 0, -20, 5, 0, -20, 0, 6, -24, "#8D6E63")
  billboard("images/enemy.png", 2, 1, -6, 1.8)           -- an image that always faces the camera
  model("models/car.obj", 0, 0, -15, 1, 90)              -- .obj / .glb / .gltf
  end_3d()
end

-- Moving and looking around
local dx, dy, dz = forward_3d(yaw, pitch)
local rx, rz = right_3d(yaw)
local eyaw, epitch = angle_3d(ex, ey, ez, px, 1.6, pz)   -- angle to turn an enemy toward the player
local dist = distance_3d(ex, ey, ez, px, 1.6, pz)
if mouse_pressed("left") then mouse_lock(true) end
local mx, my = mouse_move()

-- Hit tests (ray_hit_ returns the hit distance or nil)
local d = ray_hit_sphere(px, 1.6, pz, dx, dy, dz, ex, ey, ez, 1)
local w = ray_hit_cube(px, 1.6, pz, dx, dy, dz, wx, wy, wz, 4, 3, 4)
if hit_sphere(bx, by, bz, 0.5, ex, ey, ez, 2) then boom() end
local sx, sy = to_screen_3d(ex, ey, ez)   -- mark a 3D position from draw_ui
```

## Online multiplayer (connect with people in the same room)

People who join the same "room" can send data to each other. Windows, phones and browsers can all join the same room. The `online` sample uses all of this.

```lua
function start()
  net_join("lobby")                 -- join the room called lobby
end

function update(dt)
  net_send({ x = self.x, y = self.y })   -- send to everyone (10–20 times a second is plenty)
end

function on_net_message(from, data)     -- something arrived from someone
  others[from].x, others[from].y = data.x, data.y
end
```

- Players coming and going: `on_net_connect(id)` `on_net_join(id)` `on_net_leave(id)` `on_net_error(why)`
- `net_id()` (your number) `net_players()` (people in the room) `net_is_host()` (the lowest number; good for running enemies) `net_status()` `net_leave()`
- Games connect through a "relay server". To try it out, just run `node server/relay.js`. How to put it online (Cloudflare's free tier) is in [server/README.md](server/README.md) (Japanese)
- Set the server address in `project.lua` with `online_server = "wss://…"`
- The relay server only passes data along. It has nothing to prevent cheating

## Phones and browsers (Web export)

In the editor, "Export" → "For phones and browsers (Web)" creates a `name-web` folder and `name-web.zip` in the export folder.

- Double-click `index.html` to try it right away in your PC's browser
- Upload the zip to a site like [itch.io](https://itch.io/) as an HTML game, and people can play by opening the page on their phone
- Taps on phones arrive as left clicks. If `touch_pad` is `auto` or `on`, on-screen buttons (◀ ▶ ▲ ▼ A B) appear too
- Saves stay in the browser (only for the same browser and the same address)
- Under the hood it's `web/hopla.js` (the engine compiled to WebAssembly) and the Japanese font BIZ UDPGothic (`web/font-data.js`). About 8.5 MB in total

When you change the engine, install Emscripten and rebuild `web/hopla.js` with `tools/build_web.sh`.

## Android phones (apk export, experimental)

In the editor, "Export" → "For Android (apk)" creates `name.apk` in the export folder. You don't need Android Studio or the SDK.

- Send the apk to your phone (USB, Google Drive, email, etc.) and open it there to install. If asked to allow "unknown apps", allow it for the app you opened it with
- Wide games run in landscape, tall games in portrait. Taps arrive as left clicks, and if `touch_pad` is `auto` or `on`, on-screen buttons appear
- Choose the icon under "Icon" in "Project settings" on the right (`icon = "images/my_icon.png"` in project.lua). It is used for the Android home screen, the browser tab and the PC window. If none is chosen, `images/icon.png` is used, or the Hopla icon if that is missing too
- The signing key is created at `Documents/Hopla/android-key.bin`. An apk exported with the same key installs over the previous version. A copy is kept as `android-key.bin.backup`, and if one of them breaks it is restored from the other. Take both to a new PC
- The app ID is made from the game title (e.g. `com.hopla.game.mygame`). Changing the title makes it a different app
- Runs on Android 7.0 and up (arm64 and x86_64). Online play currently only supports `ws://` servers (`wss://` is coming)
- You can also export without opening the editor: `hopla --export-apk <project folder>`

When you change the engine, install the Android NDK and SDK and rebuild `android/hopla-template.apk` with `tools/build_android.sh`.

## When something goes wrong

The game doesn't crash. Instead, an error screen shows which file and line, what happened, and how to fix it.
For typos it suggests candidates, like "Did you mean speed?".
The editor shows the same info as a card, and pressing "Open the script and fix it" highlights that line in red.
Fix the script and save, and the game restarts automatically while it's still open.

There's more to keep errors from getting in your way:

- Before running, every script is checked for mistakes (can be turned off in Options)
- In the script editor, syntax errors get a red squiggly line, and unknown commands and full-width characters are flagged in yellow and pink
- As you type a command, suggestions and usage appear (Tab / Enter to insert). Press F1 on a command to open its description

## Fonts

Hopla automatically uses fonts installed in Windows that match the language (Meiryo / Yu Gothic for Japanese, Microsoft YaHei / JhengHei for Chinese, Malgun Gothic for Korean, Segoe UI for English and others).
Characters missing from one font are filled in from other fonts automatically.
To use a font you like, drag the font file (ttf / otf) onto the editor (it goes into the project as `font.ttf`).
Check the font's license before distributing your game.

## Requirements

- Windows 10 / 11 (64-bit). Graphics with OpenGL 3.3 support (almost any PC from the last 10 years)
- Exported phone/browser games: a modern browser with WebGL (Safari / Chrome on iPhone and Android, Chrome / Edge / Firefox on PC, etc.)
- The editor stays sharp at Windows display scaling such as 125% or 150%

## License

MIT License. You're free to distribute and sell the games you make.
Hopla uses raylib (zlib license), Lua (MIT license) and Box2D (MIT license).
