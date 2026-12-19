#include <stdio.h>
#include <string.h>
#include <ctype.h>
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
    { "text", "text(s, x, y, size, color, outline)", "text(\"Hello\", 20, 20, 32, \"white\")\ntext(\"WIN!\", 20, 60, 48, \"yellow\", \"black\")", AC_DRAW },
    { "text_width", "text_width(s, size)", "local w = text_width(\"Hello\", 32)", AC_DRAW },
    { "image", "image(path, x, y, scale, rotation, color)", "image(\"images/player.png\", 100, 200)", AC_DRAW },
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
    // オブジェクトとシーン
    { "find", "find(name)", "local coin = find(\"Coin\")\nif coin then coin.visible = false end", AC_OBJECT },
    { "find_all", "find_all(name)", "for _, e in ipairs(find_all(\"Enemy\")) do\n  e.x = e.x - 1\nend", AC_OBJECT },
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
    // 音
    { "sound", "sound(path, volume)", "sound(\"sounds/jump.wav\")", AC_SOUND },
    { "music", "music(path, volume)", "music(\"sounds/bgm.ogg\", 0.5)", AC_SOUND },
    { "stop_music", "stop_music()", "stop_music()", AC_SOUND },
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
};
const int API_DOC_COUNT = sizeof API_DOCS / sizeof API_DOCS[0];

const char *api_cat_name(int cat) {
    static const char *n[AC_COUNT] = { "スクリプトに書く関数", "オブジェクトの値 (self)", "描く", "キー・マウス・タッチ", "オブジェクトとシーン", "なめらかに動かす", "画面の演出", "カード・並べる・マウス", "ゲームの骨組み (地図・アニメ・カメラ・セーブ)", "音", "画面・時間・そのほか", "Lua の基本" };
    return (cat >= 0 && cat < AC_COUNT) ? T(n[cat]) : "";
}

const ApiDoc *api_find(const char *name, int len) {
    if (len < 0) len = (int)strlen(name);
    for (int i = 0; i < API_DOC_COUNT; i++)
        if ((int)strlen(API_DOCS[i].name) == len && strncmp(API_DOCS[i].name, name, len) == 0) return &API_DOCS[i];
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
