#include <stdio.h>
#include <string.h>
#include <ctype.h>
#include <stdbool.h>
#include "apidoc.h"
#include "i18n.h"

const ApiDoc API_DOCS[] = {
    // スクリプトの中に書く関数
    { "start", "function start() ... end", "function start()\n  self.x = 100\nend", AC_EVENT },
    { "update", "function update(dt) ... end", "function update(dt)\n  self.x = self.x + 100 * dt\nend", AC_EVENT },
    { "draw", "function draw() ... end", "function draw()\n  text(\"HP: 3\", 10, 10, 24, \"white\")\nend", AC_EVENT },
    { "on_click", "function on_click() ... end", "function on_click()\n  bounce(self)\n  print(\"click!\")\nend", AC_EVENT },
    { "on_mouse_enter", "function on_mouse_enter() / on_mouse_exit()", "function on_mouse_enter()\n  tween(self, { scale = 1.1 }, 0.1)\nend\n\nfunction on_mouse_exit()\n  tween(self, { scale = 1 }, 0.1)\nend", AC_EVENT },
    { "on_drag_start", "function on_drag_start() / on_drag()", "function on_drag_start()\n  self.z = 100\nend", AC_EVENT },
    { "on_drop", "function on_drop(other) ... end", "function on_drop(other)\n  if other and other.name == \"Slot\" then\n    tween(self, { x = other.x, y = other.y }, 0.2)\n  end\nend", AC_EVENT },
    // オブジェクトの値
    { "self", "self", "self.x = self.x + 1", AC_FIELD },
    { "self.x", "self.x / self.y", "self.x = 200\nself.y = 100", AC_FIELD },
    { "self.w", "self.w / self.h", "self.w = self.w * 2", AC_FIELD },
    { "self.visible", "self.visible", "self.visible = false", AC_FIELD },
    { "self.color", "self.color", "self.color = \"red\"", AC_FIELD },
    { "self.rotation", "self.rotation", "self.rotation = self.rotation + 90 * dt", AC_FIELD },
    { "self.text", "self.text / self.size", "self.text = \"Score: \" .. score", AC_FIELD },
    { "self.image", "self.image / self.flip", "self.image = \"images/jump.png\"\nself.flip = true", AC_FIELD },
    { "self.name", "self.name", "print(self.name)", AC_FIELD },
    { "self.scale", "self.scale", "self.scale = 1.5", AC_FIELD },
    { "self.alpha", "self.alpha", "tween(self, { alpha = 0 }, 0.5)", AC_FIELD },
    { "self.z", "self.z", "self.z = 10", AC_FIELD },
    { "self.draggable", "self.draggable / self.dragging", "self.draggable = true", AC_FIELD },
    { "self.hovered", "self.hovered", "if self.hovered then\n  self.color = \"yellow\"\nend", AC_FIELD },
    { "self.light", "self.light / self.light_flicker", "self.light = 200\nself.light_flicker = true", AC_FIELD },
    { "self.trail", "self.trail", "self.trail = true", AC_FIELD },
    { "self.ui", "self.ui", "self.ui = true", AC_FIELD },
    { "self.shadow", "self.shadow / self.border / self.border_width", "self.shadow = true\nself.border = \"black\"\nself.border_width = 3", AC_FIELD },
    { "self.outline", "self.outline", "self.outline = \"black\"", AC_FIELD },
    // 描く
    { "clear", "clear(color)", "clear(\"black\")", AC_DRAW },
    { "rect", "rect(x, y, w, h, color, rotation)", "rect(100, 100, 50, 30, \"red\")", AC_DRAW },
    { "rect_line", "rect_line(x, y, w, h, color, thickness)", "rect_line(100, 100, 50, 30, \"white\", 2)", AC_DRAW },
    { "circle", "circle(x, y, radius, color)", "circle(400, 300, 20, \"yellow\")", AC_DRAW },
    { "circle_line", "circle_line(x, y, radius, color, thickness)", "circle_line(400, 300, 20, \"white\", 2)", AC_DRAW },
    { "ellipse", "ellipse(x, y, rx, ry, color)", "ellipse(400, 300, 60, 25, \"black\")", AC_DRAW },
    { "ellipse_line", "ellipse_line(x, y, rx, ry, color)", "ellipse_line(400, 300, 60, 25, \"white\")", AC_DRAW },
    { "line", "line(x1, y1, x2, y2, color, thickness)", "line(0, 0, 100, 100, \"white\", 3)", AC_DRAW },
    { "text", "text(s, x, y, size, color, outline, font)", "text(\"Hello\", 20, 20, 32, \"white\")\ntext(\"WIN!\", 20, 60, 48, \"yellow\", \"black\")\ntext(\"TITLE\", 20, 120, 64, \"white\", nil, \"fonts/title.ttf\")", AC_DRAW },
    { "text_width", "text_width(s, size, font)", "local w = text_width(\"Hello\", 32)", AC_DRAW },
    { "image", "image(path, x, y, scale, rotation, color)", "image(\"images/player.png\", 100, 200)", AC_DRAW },
    { "triangle", "triangle(x1, y1, x2, y2, x3, y3, color)", "triangle(100, 300, 200, 300, 150, 200, \"orange\")", AC_DRAW },
    { "triangle_line", "triangle_line(x1, y1, x2, y2, x3, y3, color, thickness)", "triangle_line(100, 300, 200, 300, 150, 200, \"white\", 2)", AC_DRAW },
    { "polygon", "polygon({x1, y1, x2, y2, ...}, color)", "polygon({ 300, 400, 500, 400, 460, 300, 340, 300 }, \"#555A61\")  -- trapezoid", AC_DRAW },
    { "polygon_line", "polygon_line({x1, y1, ...}, color, thickness)", "polygon_line({ 100, 100, 200, 120, 150, 200 }, \"white\", 3)", AC_DRAW },
    { "image_part", "image_part(path, sx, sy, sw, sh, x, y, w, h, color)", "-- stretch one column (1 px wide) of a wall picture to height h\nimage_part(\"images/wall.png\", col, 0, 1, 64, x, 360 - h / 2, 2, h)", AC_DRAW },
    { "image_frame", "image_frame(path, frame, frame_w, frame_h, x, y, scale, rotation, color)", "image_frame(\"images/hero.png\", 2, 16, 16, 100, 200, 4)", AC_DRAW },
    { "image_size", "image_size(path)", "local w, h = image_size(\"images/player.png\")", AC_DRAW },
    // 入力
    { "key", "key(name)", "if key(\"right\") then\n  self.x = self.x + 200 * dt\nend", AC_INPUT },
    { "key_pressed", "key_pressed(name)", "if key_pressed(\"space\") then\n  sound(\"sounds/jump.wav\")\nend", AC_INPUT },
    { "key_released", "key_released(name)", "if key_released(\"space\") then print(\"up\") end", AC_INPUT },
    { "mouse_x", "mouse_x() / mouse_y()", "self.x = mouse_x()\nself.y = mouse_y()", AC_INPUT },
    { "mouse_y", "mouse_y()", "self.y = mouse_y()", AC_INPUT },
    { "mouse", "mouse(button)", "if mouse(\"left\") then print(\"down\") end", AC_INPUT },
    { "mouse_pressed", "mouse_pressed(button)", "if mouse_pressed(\"left\") then print(\"click\") end", AC_INPUT },
    { "mouse_over", "mouse_over(obj)", "if mouse_over(self) and mouse_pressed() then\n  remove(self)\nend", AC_INPUT },
    { "touch_count", "touch_count()", "if touch_count() > 0 then print(touch_x(1)) end", AC_INPUT },
    { "touch_x", "touch_x(i) / touch_y(i)", "local x, y = touch_x(1), touch_y(1)", AC_INPUT },
    { "touch_y", "touch_y(i)", "local y = touch_y(1)", AC_INPUT },
    { "touch_id", "touch_id(i)", "for i = 1, touch_count() do\n  if touch_pressed(i) then jump_finger = touch_id(i) end\nend", AC_INPUT },
    { "touch_pressed", "touch_pressed(i)", "if touch_pressed(1) then jump() end", AC_INPUT },
    { "touch_released", "touch_released(id)", "if jump_finger and touch_released(jump_finger) then jump_finger = nil end", AC_INPUT },
    // オブジェクトとシーン
    { "find", "find(name)", "local coin = find(\"Coin\")\nif coin then coin.visible = false end", AC_OBJECT },
    { "find_all", "find_all(name)", "for _, e in ipairs(find_all(\"Enemy\")) do\n  e.x = e.x - 1\nend", AC_OBJECT },
    { "find_group", "find_group(group)", "-- Bat.lua: self.group = \"enemy\"\nfor _, e in ipairs(find_group(\"enemy\")) do\n  if hit(self, e) then remove(e) end\nend", AC_OBJECT },
    { "in_group", "in_group(obj, group)", "function on_hit(other)\n  if in_group(other, \"enemy\") then hp = hp - 1 end\nend", AC_OBJECT },
    { "self.group", "self.group", "self.group = \"enemy\"\n-- self.group = \"enemy boss\"", AC_FIELD },
    { "spawn", "spawn(name, x, y)", "spawn(\"Bullet\", self.x, self.y)", AC_OBJECT },
    { "remove", "remove(obj)", "remove(self)", AC_OBJECT },
    { "hit", "hit(a, b)", "local coin = find(\"Coin\")\nif coin and hit(self, coin) then\n  remove(coin)\nend", AC_OBJECT },
    { "hit_circle", "hit_circle(x1, y1, r1, x2, y2, r2)", "if hit_circle(ax, ay, 10, bx, by, 10) then print(\"hit\") end", AC_OBJECT },
    { "change_scene", "change_scene(name)", "change_scene(\"stage2\")", AC_OBJECT },
    { "current_scene", "current_scene()", "print(current_scene())", AC_OBJECT },
    // 動き
    { "tween", "tween(obj, { name = value }, seconds, how, done)", "tween(self, { x = 400, rotation = 90 }, 0.5, \"back\")", AC_MOTION },
    { "after", "after(seconds, function)", "after(1.5, function()\n  change_scene(\"result\")\nend)", AC_MOTION },
    { "every", "every(seconds, function)", "every(2, function()\n  spawn(\"Enemy\", random(0, 700), -50)\nend)", AC_MOTION },
    { "bounce", "bounce(obj, amount, seconds)", "bounce(self, 0.2)", AC_MOTION },
    { "stop_tweens", "stop_tweens(obj)", "stop_tweens(self)", AC_MOTION },
    { "is_moving", "is_moving(obj)", "if not is_moving(self) then\n  print(\"stopped\")\nend", AC_MOTION },
    { "ease", "ease(how, t)", "local k = ease(\"inout\", 0.5)", AC_MOTION },
    { "lerp", "lerp(a, b, t)", "self.x = lerp(self.x, mouse_x(), 0.1)", AC_MOTION },
    // 画面の演出
    { "screen_effect", "screen_effect(name, strength)", "screen_effect(\"crt\")\n-- screen_effect(\"none\")", AC_EFFECT },
    { "background_effect", "background_effect(name, color1, color2, speed)", "background_effect(\"swirl\", \"#1B7A93\", \"#0B2F45\", 0.6)", AC_EFFECT },
    { "shake", "shake(strength, seconds)", "shake(10, 0.3)", AC_EFFECT },
    { "flash", "flash(color, seconds)", "flash(\"white\", 0.2)", AC_EFFECT },
    { "fade_out", "fade_out(seconds, color, done) / fade_in(seconds, color)", "fade_out(0.5, function()\n  change_scene(\"stage2\")\nend)", AC_EFFECT },
    { "fade_in", "fade_in(seconds, color)", "function start()\n  fade_in(0.5)\nend", AC_EFFECT },
    { "float_text", "float_text(s, x, y, color, size)", "float_text(\"+10\", self.x, self.y, \"yellow\")", AC_EFFECT },
    { "particles", "particles(x, y, kind, color, count)", "particles(self.x, self.y, \"explosion\")", AC_EFFECT },
    { "emitter", "emitter(obj, kind, per_second, color)", "local fire = emitter(self, \"fire\", 30)\n-- fire:stop()", AC_EFFECT },
    { "weather", "weather(kind, amount)", "weather(\"snow\")\n-- weather(\"none\")", AC_EFFECT },
    { "impact", "impact(x, y, power)", "impact(self.x, self.y)", AC_EFFECT },
    { "hit_stop", "hit_stop(seconds)", "hit_stop(0.08)", AC_EFFECT },
    { "hit_flash", "hit_flash(obj, color, seconds)", "hit_flash(self)", AC_EFFECT },
    { "blink", "blink(obj, seconds, interval)", "blink(self, 1)", AC_EFFECT },
    { "dissolve", "dissolve(obj, seconds, done)", "dissolve(self, 0.8)", AC_EFFECT },
    { "shockwave", "shockwave(x, y, size, strength, seconds)", "shockwave(self.x, self.y, 300)", AC_EFFECT },
    { "darkness", "darkness(amount, color)", "darkness(0.9)\n-- darkness(0)", AC_EFFECT },
    { "light", "light(x, y, radius, flicker, brightness)", "function draw()\n  light(mouse_x(), mouse_y(), 150)\nend", AC_EFFECT },
    { "set_alpha", "set_alpha(a)", "set_alpha(0.5)\nrect(0, 0, 100, 100, \"black\")\nset_alpha(1)", AC_EFFECT },
    // カード・並べる・マウス
    { "arrange_hand", "arrange_hand(list, center_x, y, gap, angle)", "arrange_hand(hand, width() / 2, 500, 90, 4)", AC_CARD },
    { "arrange_row", "arrange_row(list, x, y, gap)", "arrange_row(find_all(\"Item\"), 50, 50, 10)", AC_CARD },
    { "arrange_grid", "arrange_grid(list, x, y, columns, gap_x, gap_y)", "arrange_grid(find_all(\"Tile\"), 100, 100, 4, 8, 8)", AC_CARD },
    { "shuffle", "shuffle(list)", "local deck = shuffle({ 1, 2, 3, 4, 5 })", AC_CARD },
    { "pick", "pick(list)", "local c = pick({ \"red\", \"blue\", \"green\" })", AC_CARD },
    { "remove_from", "remove_from(list, item)", "remove_from(hand, card)", AC_CARD },
    { "contains", "contains(list, item)", "if contains(hand, card) then\n  print(\"in hand\")\nend", AC_CARD },
    { "object_at", "object_at(x, y)", "local o = object_at(mouse_x(), mouse_y())", AC_CARD },
    { "dragging_object", "dragging_object()", "if dragging_object() then\n  print(\"dragging\")\nend", AC_CARD },
    { "send", "send(obj_or_name, \"function\", ...)", "send(\"Dealer\", \"play\")", AC_CARD },
    // 2D 物理 (physics.c + prelude)
    { "body", "self.body = \"dynamic\" / \"static\" / \"kinematic\"", "-- scene: { name = \"Ball\", type = \"circle\", ..., body = \"dynamic\", bounce = 0.6 }\n-- script:\nlocal b = spawn(\"Box\", x, y)\nb.body = \"dynamic\"", AC_PHYS },
    { "bounce", "self.bounce / friction / density / shape / fixed_rotation / gravity_scale / bullet / sensor / damping", "-- write them next to body\n{ name = \"Player\", type = \"rect\", ..., body = \"dynamic\",\n  fixed_rotation = true, friction = 0 }", AC_PHYS },
    { "on_hit", "function on_hit(other, info)", "function on_hit(other, info)\n  if other.name == \"Enemy\" then hp = hp - 1 end\n  if info.speed > 300 then sound(\"sounds/hit.wav\") end\nend", AC_PHYS },
    { "push", "push(obj, x, y)", "if self.on_ground and key_pressed(\"space\") then\n  push(self, 0, -600)   -- jump\nend", AC_PHYS },
    { "force", "force(obj, x, y)", "if key(\"right\") then force(self, 1500, 0) end", AC_PHYS },
    { "set_velocity", "set_velocity(obj, vx, vy)", "set_velocity(self, 300, nil)   -- keep vy", AC_PHYS },
    { "get_velocity", "get_velocity(obj)", "local vx, vy, spin = get_velocity(self)", AC_PHYS },
    { "set_spin", "set_spin(obj, degrees_per_second)", "set_spin(self, 360)", AC_PHYS },
    { "physics_gravity", "physics_gravity(x, y)", "physics_gravity(0, 980)   -- normal\nphysics_gravity(0, 0)     -- space", AC_PHYS },
    { "hinge", "hinge(a, b, x, y, motor_speed, power)", "-- pin to the screen and spin\nhinge(self, nil, self.x + self.w / 2, self.y + self.h / 2, 90, 5000)", AC_PHYS },
    { "rope", "rope(a, b, length, spring)", "rope(self, { x = 640, y = 40 })   -- hang from a point\nrope(car, trailer, 80)\nrope(a, b, nil, 4)   -- spring", AC_PHYS },
    { "unjoin", "unjoin(joint)", "local j = rope(self, { x = 640, y = 40 })\n-- later\nunjoin(j)", AC_PHYS },
    { "explode", "explode(x, y, radius, power)", "explode(mx, my, 200, 12)\nimpact(mx, my, 1)", AC_PHYS },
    { "physics_ray", "physics_ray(x1, y1, x2, y2)", "local o, hx, hy = physics_ray(px, py, px + 400, py)\nif o then line(px, py, hx, hy, \"red\", 2) end", AC_PHYS },
    { "physics_at", "physics_at(x, y)", "local o = physics_at(mouse_world())\nif o and mouse_pressed() then remove(o) end", AC_PHYS },
    // 3D・一人称視点 (three.c)
    { "begin_3d", "begin_3d{ x, y, z, yaw, pitch, roll, look_x, look_y, look_z, fov, ortho, near, far, sky, fog, light, ambient, light_color, flat, outline, outline_color }", "begin_3d{ x = px, y = 1.6, z = pz, yaw = yaw, pitch = pitch,\n  sky = { \"#4A90D9\", \"#D8ECF7\", \"#6E9E54\" },\n  fog = { \"#D8ECF7\", 40, 300 } }\ncube(0, 1, -10, 2, 2, 2, \"#0092B8\")\nend_3d()", AC_3D },
    { "end_3d", "end_3d()", "end_3d()", AC_3D },
    { "cube", "cube(x, y, z, w, h, d, color, yaw, pitch, roll)", "cube(0, 1, -10, 2, 2, 2, \"#0092B8\")\ncube(5, 0.5, -8, 2, 1, 4, \"red\", 45)\n-- roof slope\ncube(0, 3, -10, 4, 0.2, 3, \"#C04040\", 0, 0, 30)", AC_3D },
    { "cube_line", "cube_line(x, y, z, w, h, d, color, yaw)", "cube_line(0, 1, -10, 2, 2, 2, \"white\")", AC_3D },
    { "sphere", "sphere(x, y, z, r, color)", "sphere(4, 1, -12, 1, \"red\")", AC_3D },
    { "cylinder", "cylinder(x, y, z, r, h, color, top_r)", "-- a tree: trunk and cone leaves\ncylinder(x, 1, z, 0.3, 2, \"#795548\")\ncylinder(x, 4, z, 2, 4, \"#2E7D32\", 0)", AC_3D },
    { "plane", "plane(x, y, z, w, d, color, color2, tile)", "plane(0, 0, 0, 200, 200, \"#6EAA4E\", \"#66A048\", 10)", AC_3D },
    { "triangle_3d", "triangle_3d(x1, y1, z1, x2, y2, z2, x3, y3, z3, color)", "triangle_3d(-5, 0, -5, 5, 0, -5, 0, 4, -8, \"#8D6E63\")", AC_3D },
    { "line_3d", "line_3d(x1, y1, z1, x2, y2, z2, color)", "line_3d(bx, by, bz, bx - dx * 5, by - dy * 5, bz - dz * 5, \"yellow\")", AC_3D },
    { "billboard", "billboard(path, x, y, z, size, color, frame, frame_w, frame_h)", "billboard(\"images/enemy.png\", ex, 1.2, ez, 1.8)\n-- one frame: billboard(\"images/enemy.png\", ex, 1.2, ez, 1.8, \"white\", 2, 32, 32)", AC_3D },
    { "model", "model(path, x, y, z, scale, yaw, pitch, roll, color)", "model(\"models/car.obj\", x, 0, z, 1, yaw)\nmodel(\"models/arm.obj\", x, 1, z, {1, 4, 1}, 0, 90)   -- 縦だけ 4 倍", AC_3D },
    { "forward_3d", "forward_3d(yaw, pitch)", "local dx, dy, dz = forward_3d(yaw, pitch)\nx = x + dx * speed * dt\nz = z + dz * speed * dt", AC_3D },
    { "right_3d", "right_3d(yaw)", "local rx, rz = right_3d(yaw)\nx = x + rx * 5 * dt   -- side step right", AC_3D },
    { "angle_3d", "angle_3d(x1, y1, z1, x2, y2, z2)", "-- turn the enemy toward the player\nlocal yaw, pitch = angle_3d(e.x, e.y, e.z, p.x, p.y, p.z)\ne.yaw = yaw", AC_3D },
    { "distance_3d", "distance_3d(x1, y1, z1, x2, y2, z2)", "if distance_3d(e.x, e.y, e.z, p.x, p.y, p.z) < 10 then\n  chase = true\nend", AC_3D },
    { "ray_hit_cube", "ray_hit_cube(ox, oy, oz, dx, dy, dz, x, y, z, w, h, d)", "local d = ray_hit_cube(px, 1.6, pz, dx, dy, dz, wx, 1.5, wz, 4, 3, 4)\nif d then print(\"wall at \" .. d) end", AC_3D },
    { "ray_hit_sphere", "ray_hit_sphere(ox, oy, oz, dx, dy, dz, x, y, z, r)", "local dx, dy, dz = forward_3d(yaw, pitch)\nif ray_hit_sphere(px, 1.6, pz, dx, dy, dz, ex, 1.2, ez, 1) then\n  score = score + 100\nend", AC_3D },
    { "hit_cube", "hit_cube(x1, y1, z1, w1, h1, d1, x2, y2, z2, w2, h2, d2)", "if hit_cube(px, 1, pz, 1, 2, 1, bx, 1, bz, 2, 2, 2) then hp = hp - 1 end", AC_3D },
    { "hit_sphere", "hit_sphere(x1, y1, z1, r1, x2, y2, z2, r2)", "if hit_sphere(bx, by, bz, 0.5, ex, ey, ez, 3) then boom() end", AC_3D },
    { "to_screen_3d", "to_screen_3d(x, y, z)", "-- in draw_ui: mark above an enemy\nlocal sx, sy = to_screen_3d(ex, ey + 2, ez)\nif sx then text(\"!\", sx, sy, 32, \"red\") end", AC_3D },
    { "ray_from_screen", "ray_from_screen(sx, sy)", "-- click to pick a box\nif mouse_pressed(\"left\") then\n  local ox, oy, oz, dx, dy, dz = ray_from_screen(mouse_x(), mouse_y())\n  if ox and ray_hit_cube(ox, oy, oz, dx, dy, dz, bx, 1, bz, 2, 2, 2) then picked = true end\nend", AC_3D },
    { "ground_at", "ground_at(sx, sy, height)", "-- click to walk there\nif mouse_pressed(\"left\") then\n  local x, z = ground_at(mouse_x(), mouse_y(), 0)\n  if x then tx, tz = x, z end\nend", AC_3D },
    { "particles_3d", "particles_3d(x, y, z, kind, color, count)", "particles_3d(ex, ey, ez, \"explosion\")\nparticles_3d(x, 0, z, \"dust\", nil, 8)", AC_3D },
    { "float_text_3d", "float_text_3d(s, x, y, z, color, size)", "float_text_3d(\"+100\", ex, ey + 1, ez, \"yellow\", 32)", AC_3D },
    { "shadow_3d", "shadow_3d(x, z, size, darkness, y)", "plane(0, 0, 0, 40, 40, \"#6E9E54\")\nshadow_3d(px, pz, 1.2, 0.5)\ncube(px, 0.6, pz, 1, 1.2, 1, \"#0092B8\")", AC_3D },
    { "glow_3d", "glow_3d(true / false)", "glow_3d(true)\nsphere(0, 5, -10, 0.5, \"#FFEE66\")   -- a lamp\nglow_3d(false)", AC_3D },
    { "mouse_lock", "mouse_lock(true / false)", "if mouse_pressed(\"left\") then mouse_lock(true) end\nif key_pressed(\"escape\") then mouse_lock(false) end", AC_3D },
    { "mouse_move", "mouse_move()", "local mx, my = mouse_move()\nyaw = yaw + mx * 0.12\npitch = pitch - my * 0.12", AC_3D },
    // オンライン対戦 (net.c + prelude)
    { "net_join", "net_join(room, server)", "net_join(\"lobby\")\n-- server comes from online_server in project.lua\nnet_join(\"room1\", \"ws://localhost:8787\")", AC_NET },
    { "net_leave", "net_leave()", "net_leave()", AC_NET },
    { "net_send", "net_send(data, to)", "net_send({ kind = \"pos\", x = self.x, y = self.y })\nnet_send({ kind = \"hit\" }, 2)   -- only to 2P", AC_NET },
    { "on_net_message", "function on_net_message(from, data)", "function on_net_message(from, data)\n  if data.kind == \"pos\" then\n    others[from].x, others[from].y = data.x, data.y\n  end\nend", AC_NET },
    { "on_net_connect", "function on_net_connect(id)", "function on_net_connect(id)\n  print(\"I am \" .. id .. \"P\")\nend", AC_NET },
    { "on_net_join", "function on_net_join(id)", "function on_net_join(id)\n  others[id] = spawn(\"Other\", 0, 0)\nend", AC_NET },
    { "on_net_leave", "function on_net_leave(id)", "function on_net_leave(id)\n  remove(others[id]); others[id] = nil\nend", AC_NET },
    { "on_net_error", "function on_net_error(why)", "function on_net_error(why)\n  if why == \"full\" then print(\"room is full\") end\nend", AC_NET },
    { "net_status", "net_status()", "if net_status() == \"online\" then ... end", AC_NET },
    { "net_id", "net_id()", "local me = net_id()", AC_NET },
    { "net_players", "net_players()", "for _, id in ipairs(net_players()) do print(id) end", AC_NET },
    { "net_is_host", "net_is_host()", "if net_is_host() then\n  -- move the enemies and send them\nend", AC_NET },
    { "json_encode", "json_encode(value) / json_decode(text)", "local s = json_encode({ score = 10 })\nlocal t = json_decode(s)", AC_NET },
    // ゲームの骨組み (タイルマップ・アニメ・カメラ・セーブ)
    { "tilemap", "tilemap{ tile, map / file, tiles, solid }", "local map = tilemap{\n  tile = 32,\n  map = {\n    \"........\",\n    \"..o..o..\",\n    \"########\",\n  },\n  tiles = { [\"#\"] = \"images/ground.png\" },\n  solid = \"#\",\n}", AC_GAME },
    { "map:find", "map:find(char) / map:replace(char, new)", "for _, p in ipairs(map:replace(\"o\", \".\")) do\n  spawn(\"Coin\", p.x, p.y)\nend", AC_GAME },
    { "map:get", "map:get(col, row) / map:set(col, row, char) / map:at(x, y)", "local c, r = map:cell(self.x, self.y + self.h)\nif map:get(c, r) == \"^\" then change_scene(\"main\") end", AC_GAME },
    { "move", "move(obj, dx, dy)", "vy = vy + 2000 * dt\nlocal hx, hy = move(self, vx * dt, vy * dt)\nif hy then vy = 0 end\nif self.on_ground and key_pressed(\"space\") then\n  vy = -800\nend", AC_GAME },
    { "self.on_ground", "self.on_ground / self.solid", "if self.on_ground then print(\"on the floor\") end", AC_GAME },
    { "is_solid_at", "is_solid_at(x, y)", "if is_solid_at(self.x + self.w + 1, self.y) then\n  dir = -dir\nend", AC_GAME },
    { "animate", "animate(obj, frames, fps, loop, done)", "self.frame_w, self.frame_h = 16, 16\nanimate(self, { 1, 2, 3, 4 }, 10)\n-- animate(self, { \"images/a.png\", \"images/b.png\" }, 6)", AC_GAME },
    { "stop_animate", "stop_animate(obj)", "stop_animate(self)\nself.frame = 1", AC_GAME },
    { "self.frame", "self.frame / self.frame_w / self.frame_h", "self.frame_w, self.frame_h = 32, 32\nself.frame = 3", AC_GAME },
    { "camera", "camera.x / camera.y / camera.zoom / camera.rotation", "camera.zoom = 2\ncamera.x, camera.y = 400, 300", AC_GAME },
    { "camera_follow", "camera_follow(obj, smooth)", "camera_follow(self, 0.85)", AC_GAME },
    { "camera_limit", "camera_limit(x, y, w, h) / camera_limit(map)", "camera_limit(map)", AC_GAME },
    { "camera_reset", "camera_reset()", "camera_reset()", AC_GAME },
    { "to_world", "to_world(x, y) / to_screen(x, y) / mouse_world()", "local x, y = mouse_world()\nspawn(\"Star\", x, y)", AC_GAME },
    { "draw_ui", "function draw_ui() ... end", "function draw_ui()\n  text(\"HP 3\", 10, 10, 24, \"black\")\nend", AC_GAME },
    { "save", "save(name, value)", "save(\"best\", score)", AC_GAME },
    { "load_save", "load_save(name, default)", "local best = load_save(\"best\", 0)", AC_GAME },
    { "delete_save", "delete_save(name) / has_save(name)", "if key_pressed(\"r\") then delete_save() end", AC_GAME },
    { "tr", "tr(text, ...)", "text(tr(\"はじめる\"), 100, 100, 32)\ntext(tr(\"スコア {1}\", score), 10, 10, 24)", AC_GAME },
    { "language", "language() / set_language(code) / next_language()", "if key_pressed(\"l\") then next_language() end\ntext(language_name(), 10, 10, 20)", AC_GAME },
    { "languages", "languages() / language_name(code)", "for i, c in ipairs(languages()) do\n  text(language_name(c), 10, i * 30, 20)\nend", AC_GAME },
    { "language_button", "language_button(x, y, size, color, bg)", "if language_button(20, 20, 20) then return end", AC_GAME },
    { "system_language", "system_language()", "print(system_language())  -- \"ja\" / \"en-US\"", AC_OTHER },
    // 音
    { "sound", "sound(path, volume, pitch)", "sound(\"sounds/jump.wav\")\nsound(\"sounds/coin.wav\", 0.8, 1 + combo * 0.1)", AC_SOUND },
    { "music", "music(path, volume)", "music(\"sounds/bgm.ogg\", 0.5)", AC_SOUND },
    { "stop_music", "stop_music()", "stop_music()", AC_SOUND },
    { "pause_music", "pause_music()", "pause_music()   -- 止めた所から resume_music() で続ける", AC_SOUND },
    { "resume_music", "resume_music()", "resume_music()", AC_SOUND },
    { "music_time", "music_time()", "local t = music_time()", AC_SOUND },
    // そのほか
    { "width", "width() / height()", "self.x = width() / 2", AC_OTHER },
    { "height", "height()", "self.y = height() - self.h", AC_OTHER },
    { "time", "time()", "self.y = 100 + math.sin(time()) * 20", AC_OTHER },
    { "fps", "fps()", "text(\"FPS \" .. fps(), 10, 10, 16, \"white\")", AC_OTHER },
    { "random", "random(a, b)", "local n = random(1, 6)", AC_OTHER },
    { "print", "print(...)", "print(\"x =\", self.x)", AC_OTHER },
    { "quit", "quit()", "if key_pressed(\"escape\") then quit() end", AC_OTHER },
    // Lua の基本
    { "if", "if ... then ... elseif ... else ... end", "if score >= 10 then\n  print(\"win\")\nelse\n  print(\"more\")\nend", AC_LUA },
    { "for", "for i = 1, 10 do ... end", "for i = 1, 5 do\n  spawn(\"Star\", i * 100, 50)\nend", AC_LUA },
    { "while", "while ... do ... end", "while self.y > 0 do\n  self.y = self.y - 10\nend", AC_LUA },
    { "local", "local name = value", "local speed = 300", AC_LUA },
    { "function", "function name(args) ... end", "function jump()\n  self.vy = -500\nend", AC_LUA },
    { "math.floor", "math.floor(n)", "local n = math.floor(3.7)  -- 3", AC_LUA },
    { "math.abs", "math.abs(n)", "local d = math.abs(-5)  -- 5", AC_LUA },
    { "math.min", "math.min(a, b) / math.max(a, b)", "self.x = math.max(0, math.min(self.x, width() - self.w))", AC_LUA },
    { "math.sin", "math.sin(r) / math.cos(r)", "self.y = 200 + math.sin(time() * 3) * 50", AC_LUA },
    { "tostring", "tostring(v) / tonumber(s)", "text(\"Score \" .. tostring(score), 10, 10)", AC_LUA },
    { "ipairs", "for i, v in ipairs(list) do ... end", "for i, e in ipairs(find_all(\"Enemy\")) do\n  print(i, e.x)\nend", AC_LUA },
    { "table.insert", "table.insert(list, v) / table.remove(list, i)", "table.insert(items, \"key\")", AC_LUA },
    { "table.sort", "table.sort(list, function(a, b) return a < b end)", "table.sort(scores, function(a, b) return a > b end)  -- high first", AC_LUA },
    { "table.concat", "table.concat(list, sep)", "local s = table.concat({ \"A\", \"B\", \"C\" }, \", \")  -- A, B, C", AC_LUA },
};
const int API_DOC_COUNT = sizeof API_DOCS / sizeof API_DOCS[0];

const char *api_cat_name(int cat) {
    static const char *n[AC_COUNT] = { "スクリプトに書く関数", "オブジェクトの値 (self)", "描く", "キー・マウス・タッチ", "オブジェクトとシーン", "なめらかに動かす", "画面の演出", "カード・並べる・マウス", "ゲームの骨組み (地図・アニメ・カメラ・セーブ)", "2D 物理 (落ちる・ぶつかる・はねる)", "3D・一人称視点 (レース・FPS・フライト)", "オンライン対戦 (同じ部屋の人とつながる)", "音", "画面・時間・そのほか", "Lua の基本" };
    return (cat >= 0 && cat < AC_COUNT) ? T(n[cat]) : "";
}

// 1つの項目にまとめて書いた2つ目以降の命令 ("json_encode(value) / json_decode(text)" の json_decode など)。
// 書き方の中の「/ 名前(」を拾う (前に . が付く math.max などは除く)
#define MAX_ALIAS 48
static char aliasName[MAX_ALIAS][32];
static const ApiDoc *aliasDoc[MAX_ALIAS];
static int aliasCount = -1;
static void aliasInit(void) {
    if (aliasCount >= 0) return;
    aliasCount = 0;
    for (int i = 0; i < API_DOC_COUNT; i++) {
        const char *p = API_DOCS[i].sig;
        while ((p = strstr(p, "/ ")) != NULL) {
            p += 2;
            const char *b = p;
            while (isalnum((unsigned char)*p) || *p == '_') p++;
            if (p == b || *p != '(' || p - b >= 32 || aliasCount >= MAX_ALIAS) continue;
            int n = (int)(p - b);
            bool known = false;
            for (int k = 0; k < API_DOC_COUNT && !known; k++) known = (int)strlen(API_DOCS[k].name) == n && strncmp(API_DOCS[k].name, b, n) == 0;
            for (int k = 0; k < aliasCount && !known; k++) known = (int)strlen(aliasName[k]) == n && strncmp(aliasName[k], b, n) == 0;
            if (known) continue;
            memcpy(aliasName[aliasCount], b, n); aliasName[aliasCount][n] = 0;
            aliasDoc[aliasCount++] = &API_DOCS[i];
        }
    }
}
int api_alias_count(void) { aliasInit(); return aliasCount; }
const char *api_alias_name(int i) { aliasInit(); return (i >= 0 && i < aliasCount) ? aliasName[i] : NULL; }

const ApiDoc *api_find(const char *name, int len) {
    if (len < 0) len = (int)strlen(name);
    for (int i = 0; i < API_DOC_COUNT; i++)
        if ((int)strlen(API_DOCS[i].name) == len && strncmp(API_DOCS[i].name, name, len) == 0) return &API_DOCS[i];
    aliasInit();
    for (int i = 0; i < aliasCount; i++)   // まとめて書いた方の名前なら、その項目を返す
        if ((int)strlen(aliasName[i]) == len && strncmp(aliasName[i], name, len) == 0) return aliasDoc[i];
    return NULL;
}

// 文字の入れ替え・抜け・余分・大文字小文字を数える (レーベンシュタイン距離)
static int dist(const char *a, const char *b) {
    int la = (int)strlen(a), lb = (int)strlen(b);
    if (la > 40 || lb > 40) return 99;
    int d[41][41];
    for (int i = 0; i <= la; i++) d[i][0] = i;
    for (int j = 0; j <= lb; j++) d[0][j] = j;
    for (int i = 1; i <= la; i++) for (int j = 1; j <= lb; j++) {
        int c = tolower((unsigned char)a[i - 1]) == tolower((unsigned char)b[j - 1]) ? 0 : 1;
        int v = d[i - 1][j] + 1;
        if (d[i][j - 1] + 1 < v) v = d[i][j - 1] + 1;
        if (d[i - 1][j - 1] + c < v) v = d[i - 1][j - 1] + c;
        // となり同士の入れ替え
        if (i > 1 && j > 1 && tolower((unsigned char)a[i - 1]) == tolower((unsigned char)b[j - 2]) && tolower((unsigned char)a[i - 2]) == tolower((unsigned char)b[j - 1]) && d[i - 2][j - 2] + 1 < v) v = d[i - 2][j - 2] + 1;
        d[i][j] = v;
    }
    return d[la][lb];
}

int api_name_dist(const char *a, const char *b) { return dist(a, b); }

const char *api_similar(const char *name) {
    static const char *extra[] = { "self", "math", "string", "table", "pairs", "ipairs", "tostring", "tonumber", "type",
        "true", "false", "nil", "and", "or", "not", "then", "end", "else", "elseif", "function", "local", "return", "while", "for", "repeat", "until", NULL };
    if (!name || !name[0]) return NULL;
    const char *best = NULL; int bd = 99;
    int lim = strlen(name) <= 3 ? 1 : 2;
    for (int i = 0; i < API_DOC_COUNT; i++) {
        const char *n = API_DOCS[i].name;
        if (strchr(n, '.') || strcmp(n, name) == 0) continue;
        int dd = dist(name, n);
        if (dd < bd) { bd = dd; best = n; }
    }
    aliasInit();
    for (int i = 0; i < aliasCount; i++) {
        if (strcmp(aliasName[i], name) == 0) continue;
        int dd = dist(name, aliasName[i]);
        if (dd < bd) { bd = dd; best = aliasName[i]; }
    }
    for (int i = 0; extra[i]; i++) {
        if (strcmp(extra[i], name) == 0) continue;
        int dd = dist(name, extra[i]);
        if (dd < bd) { bd = dd; best = extra[i]; }
    }
    return bd <= lim ? best : NULL;
}

// スクリプトの中で使われている名前 (変数・関数) から近いものを探す。無ければ api_similar
const char *api_similar_in(const char *name, const char *src) {
    static char best[64];
    if (!name || !name[0]) return NULL;
    int bd = 99, lim = strlen(name) <= 3 ? 1 : 2;
    best[0] = 0;
    if (src) {
        const char *p = src;
        while (*p) {
            if (p[0] == '-' && p[1] == '-') { while (*p && *p != '\n') p++; continue; }   // コメント
            if (*p == '"' || *p == '\'') { char q = *p++; while (*p && *p != q && *p != '\n') { if (*p == '\\' && p[1]) p++; p++; } if (*p) p++; continue; }
            if (isalpha((unsigned char)*p) || *p == '_') {
                const char *b = p;
                while (isalnum((unsigned char)*p) || *p == '_') p++;
                size_t len = (size_t)(p - b);
                if (len < sizeof best && (b == src || b[-1] != '.')) {
                    char id[64]; memcpy(id, b, len); id[len] = 0;
                    if (strcmp(id, name) != 0) {
                        int dd = dist(name, id);
                        if (dd < bd) { bd = dd; snprintf(best, sizeof best, "%s", id); }
                    }
                }
                continue;
            }
            p++;
        }
    }
    if (bd <= lim) return best;
    return api_similar(name);
}
