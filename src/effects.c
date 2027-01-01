// 画面演出: 画面全体のエフェクト (シェーダー)、動く背景、画面の揺れ、透明度
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <strings.h>
#include <math.h>
#include "raylib.h"
#include "rlgl.h"
#include "lua.h"
#include "lauxlib.h"
#include "effects.h"
#include "i18n.h"
#include "apidoc.h"

float fx_alpha = 1.0f;

// ---- シェーダーの共通部分 (OpenGL 3.3 と OpenGL ES 2 で書き方が違う所をそろえる) ----
static const char *HEAD_GL33 =
    "#version 330\n"
    "in vec2 fragTexCoord;\nin vec4 fragColor;\n"
    "uniform sampler2D texture0;\nuniform vec4 colDiffuse;\n"
    "uniform float time;\nuniform vec2 resolution;\nuniform float strength;\n"
    "uniform vec4 color1;\nuniform vec4 color2;\n"
    "out vec4 finalColor;\n"
    "#define TEX texture\n#define OUT finalColor\n";
static const char *HEAD_ES2 =
    "#version 100\n#ifdef GL_FRAGMENT_PRECISION_HIGH\nprecision highp float;\n#else\nprecision mediump float;\n#endif\n"
    "varying vec2 fragTexCoord;\nvarying vec4 fragColor;\n"
    "uniform sampler2D texture0;\nuniform vec4 colDiffuse;\n"
    "uniform float time;\nuniform vec2 resolution;\nuniform float strength;\n"
    "uniform vec4 color1;\nuniform vec4 color2;\n"
    "#define TEX texture2D\n#define OUT gl_FragColor\n";

// よく使う部品: 乱数 (rnd) と 4x4 の網目 (bayer4, ドット絵風の点描に使う)
#define RND "float rnd(vec2 p){ vec3 q = fract(vec3(p.xyx) * 0.1031); q += dot(q, q.yzx + 33.33); return fract((q.x + q.y) * q.z); }"
#define BAYER "float bayer2(vec2 a){ a = mod(floor(a), 2.0); return fract(dot(a, vec2(0.5, a.y * 0.75))); }" \
              "float bayer4(vec2 a){ return bayer2(0.5 * a) * 0.25 + bayer2(a); }"

// 画面全体にかけるエフェクト (uv = 画面の中の位置 0〜1)
typedef struct { const char *name; const char *body; } FxSrc;
static const FxSrc POST[] = {
    { "gray",
      "void main(){ vec4 c = TEX(texture0, fragTexCoord); float g = dot(c.rgb, vec3(0.299, 0.587, 0.114));"
      " OUT = vec4(mix(c.rgb, vec3(g), clamp(strength, 0.0, 1.0)), c.a); }" },
    { "pixel",
      "void main(){ float px = max(1.0, 4.0 * strength); vec2 p = (floor(fragTexCoord * resolution / px) + 0.5) * px / resolution;"
      " OUT = TEX(texture0, p); }" },
    { "vignette",
      "void main(){ vec4 c = TEX(texture0, fragTexCoord); float d = distance(fragTexCoord, vec2(0.5));"
      " c.rgb *= 1.0 - smoothstep(0.3, 0.85, d) * 0.85 * strength; OUT = c; }" },
    { "crt",
      "void main(){ vec2 cc = fragTexCoord * 2.0 - 1.0; cc *= 1.0 + (cc.yx * cc.yx) * 0.07 * strength;"
      " vec2 u = cc * 0.5 + 0.5;"
      " if (u.x < 0.0 || u.x > 1.0 || u.y < 0.0 || u.y > 1.0) { OUT = vec4(0.0, 0.0, 0.0, 1.0); return; }"
      " vec4 c = TEX(texture0, u);"
      " float o = 0.0015 * strength; c.r = TEX(texture0, u + vec2(o, 0.0)).r; c.b = TEX(texture0, u - vec2(o, 0.0)).b;"
      " float scan = 0.82 + 0.18 * sin(u.y * resolution.y * 3.14159);"
      " c.rgb *= mix(1.0, scan, clamp(strength, 0.0, 1.0));"
      " c.rgb *= 1.0 - smoothstep(0.45, 1.0, length(cc)) * 0.5 * strength; OUT = vec4(c.rgb, 1.0); }" },
    { "wave",
      "void main(){ vec2 u = fragTexCoord; u.x += sin(u.y * 18.0 + time * 3.0) * 0.006 * strength;"
      " u.y += sin(u.x * 14.0 + time * 2.3) * 0.004 * strength; OUT = TEX(texture0, u); }" },
    { "rgb",
      "void main(){ float o = 0.004 * strength; vec4 c = TEX(texture0, fragTexCoord);"
      " c.r = TEX(texture0, fragTexCoord + vec2(o, 0.0)).r; c.b = TEX(texture0, fragTexCoord - vec2(o, 0.0)).b; OUT = c; }" },
    { "bloom",
      "void main(){ vec4 c = TEX(texture0, fragTexCoord); vec3 s = vec3(0.0); vec2 px = 2.5 / resolution;"
      " for (int i = -2; i <= 2; i++) for (int j = -2; j <= 2; j++) {"
      "  vec3 t = TEX(texture0, fragTexCoord + vec2(float(i), float(j)) * px).rgb;"
      "  s += max(t - vec3(0.6), vec3(0.0)); }"
      " OUT = vec4(c.rgb + s / 25.0 * 2.5 * strength, c.a); }" },
    { "sepia",
      "void main(){ vec4 c = TEX(texture0, fragTexCoord);"
      " vec3 s = vec3(dot(c.rgb, vec3(0.393, 0.769, 0.189)), dot(c.rgb, vec3(0.349, 0.686, 0.168)), dot(c.rgb, vec3(0.272, 0.534, 0.131)));"
      " OUT = vec4(mix(c.rgb, min(s, vec3(1.0)), clamp(strength, 0.0, 1.0)), c.a); }" },
    { "invert",
      "void main(){ vec4 c = TEX(texture0, fragTexCoord); OUT = vec4(mix(c.rgb, vec3(1.0) - c.rgb, clamp(strength, 0.0, 1.0)), c.a); }" },
    { "blur",
      "void main(){ vec3 s = vec3(0.0); vec2 px = 1.5 * strength / resolution;"
      " for (int i = -2; i <= 2; i++) for (int j = -2; j <= 2; j++) s += TEX(texture0, fragTexCoord + vec2(float(i), float(j)) * px).rgb;"
      " OUT = vec4(s / 25.0, 1.0); }" },
    { "dither",
      BAYER
      "void main(){ float px = max(1.0, floor(2.0 * strength)); vec2 cell = floor(fragTexCoord * resolution / px);"
      " vec4 c = TEX(texture0, (cell + 0.5) * px / resolution);"
      " vec3 q = floor(c.rgb * 3.0 + bayer4(cell)) / 3.0; OUT = vec4(q, 1.0); }" },
    { "green4",
      BAYER
      "vec3 pal(float i){ if (i < 0.5) return vec3(0.06, 0.22, 0.06); if (i < 1.5) return vec3(0.19, 0.38, 0.19);"
      " if (i < 2.5) return vec3(0.55, 0.67, 0.06); return vec3(0.61, 0.74, 0.06); }"
      "void main(){ float px = max(1.0, floor(2.0 * strength)); vec2 cell = floor(fragTexCoord * resolution / px);"
      " vec4 c = TEX(texture0, (cell + 0.5) * px / resolution); float g = dot(c.rgb, vec3(0.299, 0.587, 0.114));"
      " OUT = vec4(pal(clamp(floor(g * 3.0 + bayer4(cell)), 0.0, 3.0)), 1.0); }" },
    { "onebit",
      BAYER
      "void main(){ float px = max(1.0, floor(2.0 * strength)); vec2 cell = floor(fragTexCoord * resolution / px);"
      " vec4 c = TEX(texture0, (cell + 0.5) * px / resolution); float g = dot(c.rgb, vec3(0.299, 0.587, 0.114));"
      " OUT = vec4(vec3(step(bayer4(cell), g)), 1.0); }" },
    { "vhs",
      RND
      "void main(){ vec2 u = fragTexCoord; float line = floor(u.y * resolution.y / 2.0);"
      " float j = (rnd(vec2(line, floor(time * 12.0))) - 0.5) * 0.003 * strength;"
      " float band = abs(fract(u.y * 0.6 - time * 0.12) - 0.5); j += (1.0 - smoothstep(0.0, 0.03, band)) * 0.015 * strength;"
      " u.x += j; float o = 0.003 * strength; vec4 c;"
      " c.r = TEX(texture0, u + vec2(o, 0.0)).r; c.g = TEX(texture0, u).g; c.b = TEX(texture0, u - vec2(o, 0.0)).b; c.a = 1.0;"
      " c.rgb += (rnd(floor(u * resolution) + fract(time) * 91.0) - 0.5) * 0.14 * strength;"
      " c.rgb *= 1.0 - 0.08 * strength * (0.5 + 0.5 * sin(u.y * resolution.y * 1.6)); OUT = c; }" },
    { "grain",
      RND
      "void main(){ vec4 c = TEX(texture0, fragTexCoord);"
      " float n = rnd(floor(fragTexCoord * resolution) + fract(time * 7.0) * 113.0) - 0.5;"
      " OUT = vec4(c.rgb + n * 0.22 * strength, c.a); }" },
    { "glitch",
      RND
      "void main(){ vec2 u = fragTexCoord; float t = floor(time * 9.0); float blk = floor(u.y * 14.0);"
      " float on = step(1.0 - 0.3 * clamp(strength, 0.0, 2.0), rnd(vec2(blk, t)));"
      " u.x += (rnd(vec2(t, blk + 3.0)) - 0.5) * 0.12 * on * strength; float o = 0.012 * on * strength;"
      " vec4 c = TEX(texture0, u); c.r = TEX(texture0, u + vec2(o, 0.0)).r; c.b = TEX(texture0, u - vec2(o, 0.0)).b; OUT = c; }" },
    { "hurt",
      "void main(){ vec4 c = TEX(texture0, fragTexCoord); float d = distance(fragTexCoord, vec2(0.5));"
      " float pulse = 0.65 + 0.35 * sin(time * 6.0);"
      " float e = clamp(smoothstep(0.25, 0.75, d) * strength * pulse * 1.4, 0.0, 1.0);"
      " OUT = vec4(mix(c.rgb, vec3(0.7, 0.0, 0.05), e), c.a); }" },
    { "night",
      "void main(){ vec4 c = TEX(texture0, fragTexCoord); float g = dot(c.rgb, vec3(0.299, 0.587, 0.114));"
      " vec3 n = mix(c.rgb, vec3(g), 0.5) * vec3(0.4, 0.5, 0.85);"
      " OUT = vec4(mix(c.rgb, n, clamp(strength, 0.0, 1.0)), c.a); }" },
    { "ink",
      "float lum(vec2 u){ return dot(TEX(texture0, u).rgb, vec3(0.299, 0.587, 0.114)); }"
      "void main(){ vec2 px = 1.0 / resolution; vec4 c = TEX(texture0, fragTexCoord);"
      " float gx = lum(fragTexCoord + vec2(px.x, 0.0)) - lum(fragTexCoord - vec2(px.x, 0.0));"
      " float gy = lum(fragTexCoord + vec2(0.0, px.y)) - lum(fragTexCoord - vec2(0.0, px.y));"
      " float e = smoothstep(0.08, 0.3, length(vec2(gx, gy)));"
      " OUT = vec4(c.rgb * (1.0 - e * clamp(strength, 0.0, 1.0)), c.a); }" },
};
// 動く背景 (p = 画面の中心が 0 の位置、uv = 0〜1)
static const FxSrc BG[] = {
    { "swirl",
      "void main(){ vec2 uv = gl_FragCoord.xy / resolution; vec2 p = (gl_FragCoord.xy - 0.5 * resolution) / resolution.y;"
      " float r = length(p); float a = atan(p.y, p.x);"
      " float v = sin(a * 3.0 + r * 9.0 - time * 1.2 + sin(r * 5.0 - time * 0.8) * 1.6);"
      " v += 0.5 * sin(p.x * 6.0 + time * 0.7) * sin(p.y * 6.0 - time * 0.5);"
      " float t = smoothstep(-0.6, 0.6, v); vec4 c = mix(color1, color2, t);"
      " c.rgb *= 1.0 - 0.25 * r; OUT = c; }" },
    { "waves",
      "void main(){ vec2 p = (gl_FragCoord.xy - 0.5 * resolution) / resolution.y;"
      " float v = sin(p.x * 7.0 + time) + sin(p.y * 9.0 - time * 1.3) + sin((p.x + p.y) * 5.0 + time * 0.7);"
      " OUT = mix(color1, color2, 0.5 + 0.5 * sin(v * 1.4)); }" },
    { "gradient",
      "void main(){ vec2 uv = gl_FragCoord.xy / resolution;"
      " float t = clamp(uv.y + 0.08 * sin(time + uv.x * 3.0), 0.0, 1.0); OUT = mix(color2, color1, t); }" },
    { "stripes",
      "void main(){ vec2 p = gl_FragCoord.xy / resolution.y;"
      " float f = fract((p.x + p.y) * 5.0 - time * 0.25); float t = smoothstep(0.45, 0.5, f) - smoothstep(0.95, 1.0, f);"
      " OUT = mix(color1, color2, t); }" },
    { "dots",
      "void main(){ vec2 p = gl_FragCoord.xy / resolution.y * 14.0; p.y += time * 0.4;"
      " vec2 g = fract(p) - 0.5; float d = length(g);"
      " OUT = mix(color1, color2, 1.0 - smoothstep(0.18, 0.22, d)); }" },
    { "stars",
      RND
      "void main(){ vec2 f = gl_FragCoord.xy; vec4 c = color2;"
      " for (int i = 0; i < 3; i++) { float fi = float(i); float sz = 46.0 - fi * 14.0;"
      "  vec2 p = f / sz; p.y += time * (0.6 + fi * 0.9); vec2 cell = floor(p); vec2 g = fract(p) - 0.5;"
      "  if (rnd(cell + fi * 17.0) > 0.86) { vec2 o = vec2(rnd(cell + 3.1), rnd(cell + 7.7)) - 0.5;"
      "   float b = 1.0 - smoothstep(0.0, 0.1 - fi * 0.02, length(g - o * 0.6));"
      "   c = mix(c, color1, b * (0.45 + fi * 0.27)); } }"
      " OUT = c; }" },
    { "fog",
      RND
      "float vn(vec2 p){ vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);"
      " return mix(mix(rnd(i), rnd(i + vec2(1.0, 0.0)), f.x), mix(rnd(i + vec2(0.0, 1.0)), rnd(i + vec2(1.0, 1.0)), f.x), f.y); }"
      "void main(){ vec2 p = gl_FragCoord.xy / resolution.y * 3.0; float v = 0.0; float a = 0.5;"
      " for (int i = 0; i < 4; i++) { v += vn(p + vec2(time * 0.15 * (1.0 + float(i)), time * 0.05)) * a; p *= 2.0; a *= 0.5; }"
      " OUT = mix(color2, color1, smoothstep(0.25, 0.8, v)); }" },
    { "grid",
      "void main(){ vec2 uv = gl_FragCoord.xy / resolution; float hz = 0.45;"
      " if (uv.y > hz) { OUT = mix(color2, color2 * 0.25, (uv.y - hz) / (1.0 - hz)); OUT.a = 1.0; return; }"
      " float d = hz - uv.y; float z = 0.1 / d; float x = (uv.x - 0.5) * z * 6.0; float zz = z * 3.0 + time;"
      " float t = max(smoothstep(0.47, 0.5, abs(fract(x) - 0.5)), smoothstep(0.44, 0.5, abs(fract(zz) - 0.5)));"
      " t *= smoothstep(0.0, 0.12, d); vec4 c = mix(color2 * 0.25, color1, t); c.a = 1.0; OUT = c; }" },
    { "checker",
      "void main(){ vec2 p = gl_FragCoord.xy / resolution.y * 8.0 + vec2(time * 0.3, time * 0.2);"
      " OUT = mix(color1, color2, mod(floor(p.x) + floor(p.y), 2.0)); }" },
};

typedef struct {
    Shader sh; bool on;
    char name[256];
    float strength, speed;
    Color c1, c2;
    int locTime, locRes, locStr, locC1, locC2;
} Fx;
static Fx post, bg;
static void fxExtraReset(void);
static float shakeStr = 0, shakeLeft = 0, shakeDur = 0;
static float fxTime = 0;

static void fxOff(Fx *f) {
    if (f->on && f->sh.id != rlGetShaderIdDefault()) UnloadShader(f->sh);
    memset(f, 0, sizeof *f);
}

void fx_reset(void) {
    fxOff(&post); fxOff(&bg);
    shakeStr = shakeLeft = shakeDur = 0; fx_alpha = 1; fxTime = 0;
    fxExtraReset();
}

static bool isES2(void) { return rlGetVersion() == RL_OPENGL_ES_20; }

// name に合うシェーダーを読み込む。失敗したら Lua のエラーにする
static void fxLoad(lua_State *l, Fx *f, const char *name, const FxSrc *list, int n, bool isBg, const char *(*readFile)(const char *)) {
    const char *body = NULL; char *own = NULL;
    for (int i = 0; i < n; i++) if (strcasecmp(list[i].name, name) == 0) body = list[i].body;   // "CRT" でも "crt" と同じ
    if (!body) {
        const char *ext = GetFileExtension(name);
        if (!ext || (strcmp(ext, ".fs") != 0 && strcmp(ext, ".glsl") != 0 && strcmp(ext, ".frag") != 0)) {
            char names[600] = "";
            for (int i = 0; i < n; i++) { strcat(names, "\""); strcat(names, list[i].name); strcat(names, i < n - 1 ? "\" " : "\""); }
            const char *best = NULL; int bd = 1 << 30;   // 打ちまちがいなら、いちばん近い名前を「もしかして」に出す
            for (int i = 0; i < n; i++) { int d = api_name_dist(name, list[i].name); if (d < bd) { bd = d; best = list[i].name; } }
            int lim = (int)strlen(name) / 3; if (lim < 1) lim = 1;
            if (best && bd <= lim)
                luaL_error(l, T("\"%s\" というエフェクトはありません。もしかして \"%s\"? 使えるもの: %s"), name, best, names);
            luaL_error(l, T("\"%s\" というエフェクトはありません。使えるもの: %s (自分で作ったシェーダーは \"shaders/名前.fs\")"), name, names);
        }
        const char *src = readFile(name);
        if (!src) luaL_error(l, T("ファイル \"%s\" が見つかりません"), name);
        size_t len = strlen(src) + 256;
        own = malloc(len);
        if (strstr(src, "void main")) snprintf(own, len, "%s", src);
        else snprintf(own, len, "%s\nvoid main(){ OUT = effect(%s, %s); }\n", src,
                      isBg ? "color1" : "TEX(texture0, fragTexCoord)", isBg ? "gl_FragCoord.xy / resolution" : "fragTexCoord");
        body = own;
    }
    const char *head = isES2() ? HEAD_ES2 : HEAD_GL33;
    size_t len = strlen(head) + strlen(body) + 8;
    char *fs = malloc(len); snprintf(fs, len, "%s%s\n", head, body);
    free(own);
    Shader sh = LoadShaderFromMemory(NULL, fs);
    free(fs);
    if (sh.id == 0 || sh.id == rlGetShaderIdDefault())
        luaL_error(l, T("シェーダー \"%s\" を読み込めませんでした (書き方を確かめてください)"), name);
    fxOff(f);
    f->sh = sh; f->on = true;
    snprintf(f->name, sizeof f->name, "%s", name);
    f->locTime = GetShaderLocation(sh, "time"); f->locRes = GetShaderLocation(sh, "resolution");
    f->locStr = GetShaderLocation(sh, "strength"); f->locC1 = GetShaderLocation(sh, "color1"); f->locC2 = GetShaderLocation(sh, "color2");
}

static void fxUniforms(Fx *f, float w, float h) {
    float t = fxTime * f->speed, res[2] = { w, h };
    Vector4 a = ColorNormalize(f->c1), b = ColorNormalize(f->c2);
    if (f->locTime >= 0) SetShaderValue(f->sh, f->locTime, &t, SHADER_UNIFORM_FLOAT);
    if (f->locRes >= 0) SetShaderValue(f->sh, f->locRes, res, SHADER_UNIFORM_VEC2);
    if (f->locStr >= 0) SetShaderValue(f->sh, f->locStr, &f->strength, SHADER_UNIFORM_FLOAT);
    if (f->locC1 >= 0) SetShaderValue(f->sh, f->locC1, &a, SHADER_UNIFORM_VEC4);
    if (f->locC2 >= 0) SetShaderValue(f->sh, f->locC2, &b, SHADER_UNIFORM_VEC4);
}

// ---- Lua から ----
static const char *(*g_read)(const char *) = NULL;
static Color (*g_color)(lua_State *, int, Color) = NULL;

// screen_effect(name [, strength])   name が nil / "none" なら消す
static int l_screen_effect(lua_State *l) {
    if (lua_isnoneornil(l, 1) || strcmp(luaL_checkstring(l, 1), "none") == 0) { fxOff(&post); return 0; }
    const char *name = luaL_checkstring(l, 1);
    if (!post.on || strcmp(post.name, name) != 0) fxLoad(l, &post, name, POST, sizeof POST / sizeof POST[0], false, g_read);
    post.strength = (float)luaL_optnumber(l, 2, 1); post.speed = 1;
    return 0;
}
// background_effect(name [, color1 [, color2 [, speed]]])
static int l_background_effect(lua_State *l) {
    if (lua_isnoneornil(l, 1) || strcmp(luaL_checkstring(l, 1), "none") == 0) { fxOff(&bg); return 0; }
    const char *name = luaL_checkstring(l, 1);
    float a0 = fx_alpha; fx_alpha = 1;   // 色は透明度の影響を受けない
    Color c1 = g_color(l, 2, (Color){ 20, 110, 140, 255 }), c2 = g_color(l, 3, (Color){ 10, 50, 80, 255 });
    fx_alpha = a0;
    if (!bg.on || strcmp(bg.name, name) != 0) fxLoad(l, &bg, name, BG, sizeof BG / sizeof BG[0], true, g_read);
    bg.c1 = c1; bg.c2 = c2; bg.speed = (float)luaL_optnumber(l, 4, 1); bg.strength = 1;
    return 0;
}
// shake([strength [, seconds]])
static int l_shake(lua_State *l) {
    float s = (float)luaL_optnumber(l, 1, 8), d = (float)luaL_optnumber(l, 2, 0.3);
    if (s > shakeStr * (shakeDur > 0 ? shakeLeft / shakeDur : 0)) { shakeStr = s; shakeDur = shakeLeft = d > 0 ? d : 0.01f; }
    return 0;
}
// set_alpha(a)  これから描く物の透明度 (0〜1)
static int l_set_alpha(lua_State *l) {
    float a = (float)luaL_optnumber(l, 1, 1);
    fx_alpha = a < 0 ? 0 : a > 1 ? 1 : a;
    return 0;
}

// ===== 光と闇・衝撃波・オブジェクトの白フラッシュ/溶ける (専用シェーダー) =====
static const char *DARK_SRC =
    "uniform vec4 lights[32];\nuniform float count;\nuniform float amount;\nuniform vec4 dark;\n"
    "void main(){ vec2 p = vec2(gl_FragCoord.x, resolution.y - gl_FragCoord.y); float lit = 0.0;"
    " for (int i = 0; i < 32; i++) { if (float(i) >= count) break; vec4 L = lights[i];"
    "  float d = length((p - L.xy) / max(L.z, 1.0)); lit = max(lit, (1.0 - smoothstep(0.15, 1.0, d)) * L.w); }"
    " OUT = vec4(dark.rgb, amount * (1.0 - clamp(lit, 0.0, 1.0))); }";
static const char *WAVE_SRC =
    "uniform vec4 waves[8];\nuniform float count;\n"
    "void main(){ vec2 px = fragTexCoord * resolution; vec2 off = vec2(0.0);"
    " for (int i = 0; i < 8; i++) { if (float(i) >= count) break; vec4 W = waves[i];"
    "  vec2 dv = px - W.xy; float d = length(dv); float k = 1.0 - smoothstep(0.0, 36.0, abs(d - W.z));"
    "  off += dv / max(d, 0.001) * k * W.w * 16.0; }"
    " vec2 uo = off / resolution; vec4 c;"
    " c.r = TEX(texture0, fragTexCoord - uo * 1.2).r; c.g = TEX(texture0, fragTexCoord - uo).g;"
    " c.b = TEX(texture0, fragTexCoord - uo * 0.8).b; c.a = 1.0; OUT = c; }";
static const char *OBJ_SRC =
    "uniform float flash;\nuniform vec4 flashColor;\nuniform float dissolve;\n"
    RND
    "float vn(vec2 p){ vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);"
    " return mix(mix(rnd(i), rnd(i + vec2(1.0, 0.0)), f.x), mix(rnd(i + vec2(0.0, 1.0)), rnd(i + vec2(1.0, 1.0)), f.x), f.y); }"
    "void main(){ vec4 c = TEX(texture0, fragTexCoord) * fragColor * colDiffuse;"
    " if (dissolve > 0.0) { float n = (vn(gl_FragCoord.xy / 14.0) * 0.8 + rnd(floor(gl_FragCoord.xy / 2.0)) * 0.2) * 0.999;"
    "  if (n < dissolve) discard;"
    "  if (n < dissolve + 0.06) c.rgb = mix(c.rgb, vec3(1.0, 0.65, 0.2), 0.85); }"
    " c.rgb = mix(c.rgb, flashColor.rgb, clamp(flash, 0.0, 1.0)); OUT = c; }";

typedef struct { Shader sh; int state; int loc[8]; } Special;   // state 0=まだ 1=OK -1=失敗
static Special darkSh, waveSh, objSh;
static float darkAmount = 0; static Color darkColor = { 0, 0, 0, 255 };
#define MAX_LIGHTS 32
static float lightBuf[MAX_LIGHTS * 4]; static int lightCount = 0;
typedef struct { float x, y, t, dur, size, power; } ShockWave;
#define MAX_WAVES 8
static ShockWave waves[MAX_WAVES]; static int waveCount = 0;
static RenderTexture2D waveRT; static int waveW = 0, waveH = 0;

static bool specialLoad(Special *s, const char *body, const char **names, int n) {
    if (s->state) return s->state > 0;
    const char *head = isES2() ? HEAD_ES2 : HEAD_GL33;
    size_t len = strlen(head) + strlen(body) + 8;
    char *fs = malloc(len); snprintf(fs, len, "%s%s\n", head, body);
    s->sh = LoadShaderFromMemory(NULL, fs);
    free(fs);
    if (s->sh.id == 0 || s->sh.id == rlGetShaderIdDefault()) { s->state = -1; return false; }
    for (int i = 0; i < n; i++) s->loc[i] = GetShaderLocation(s->sh, names[i]);
    s->state = 1;
    return true;
}
static void specialFree(Special *s) {
    if (s->state > 0) UnloadShader(s->sh);
    memset(s, 0, sizeof *s);
}
static void fxExtraReset(void) {
    specialFree(&darkSh); specialFree(&waveSh); specialFree(&objSh);
    darkAmount = 0; darkColor = (Color){ 0, 0, 0, 255 }; lightCount = 0; waveCount = 0;
    if (waveW) { UnloadRenderTexture(waveRT); waveW = waveH = 0; }
}

// __fx_scene_reset()  シーンを切り替えた時に、暗さと背景エフェクトを消す (screen_effect と揺れは残す)
static int l_fx_scene_reset(lua_State *l) {
    (void)l;
    fxOff(&bg);
    darkAmount = 0; darkColor = (Color){ 0, 0, 0, 255 }; lightCount = 0; waveCount = 0;
    return 0;
}
// darkness(amount [, color])  画面を暗くする (0 で消える)。light や self.light の所だけ明るい
static int l_darkness(lua_State *l) {
    float a = (float)luaL_optnumber(l, 1, 0.85);
    darkAmount = a < 0 ? 0 : a > 1 ? 1 : a;
    float a0 = fx_alpha; fx_alpha = 1;
    darkColor = g_color(l, 2, (Color){ 0, 0, 0, 255 });
    fx_alpha = a0;
    return 0;
}
// light(x, y, radius [, flicker [, brightness]])  この1フレームだけ光を置く
static int l_light(lua_State *l) {
    if (lightCount >= MAX_LIGHTS) return 0;
    float x = (float)luaL_checknumber(l, 1), y = (float)luaL_checknumber(l, 2);
    float r = (float)luaL_optnumber(l, 3, 120), fl = (float)luaL_optnumber(l, 4, 0), br = (float)luaL_optnumber(l, 5, 1);
    if (fl > 0) r *= 1.0f - fl * 0.12f * (float)GetRandomValue(0, 1000) / 1000.0f;
    float *L = lightBuf + lightCount * 4;
    L[0] = x; L[1] = y; L[2] = r; L[3] = br < 0 ? 0 : br > 1 ? 1 : br;
    lightCount++;
    return 0;
}
// __draw_darkness(w, h)  prelude が物を描いた後に呼ぶ
static int l_draw_darkness(lua_State *l) {
    int w = (int)luaL_checknumber(l, 1), h = (int)luaL_checknumber(l, 2);
    if (darkAmount > 0) {
        static const char *names[] = { "lights", "count", "amount", "dark", "resolution" };
        if (specialLoad(&darkSh, DARK_SRC, names, 5)) {
            float cnt = (float)lightCount, res[2] = { (float)w, (float)h };
            Vector4 dc = ColorNormalize(darkColor);
            if (lightCount > 0) SetShaderValueV(darkSh.sh, darkSh.loc[0], lightBuf, SHADER_UNIFORM_VEC4, lightCount);
            SetShaderValue(darkSh.sh, darkSh.loc[1], &cnt, SHADER_UNIFORM_FLOAT);
            SetShaderValue(darkSh.sh, darkSh.loc[2], &darkAmount, SHADER_UNIFORM_FLOAT);
            SetShaderValue(darkSh.sh, darkSh.loc[3], &dc, SHADER_UNIFORM_VEC4);
            SetShaderValue(darkSh.sh, darkSh.loc[4], res, SHADER_UNIFORM_VEC2);
            rlPushMatrix(); rlLoadIdentity();   // 画面の揺れに関係なく全体を覆う
            BeginShaderMode(darkSh.sh);
            DrawRectangle(0, 0, w, h, WHITE);
            EndShaderMode();
            rlPopMatrix();
        }
    }
    lightCount = 0;
    return 0;
}
// shockwave(x, y [, size [, strength [, seconds]]])  その場所から波紋が広がる
// 数の引数を 1 番目から順に確かめる。C では { num(l,1), num(l,2) } や関数の引数の中で、どれが先に
// 読まれるか決まっていないため、値をいくつも省いた時に「4 番目が nil」のように後ろの番号で知らせていた
static void needNums(lua_State *l, int from, int to) { for (int i = from; i <= to; i++) luaL_checknumber(l, i); }
static int l_shockwave(lua_State *l) {
    needNums(l, 1, 2);
    ShockWave w = { (float)luaL_checknumber(l, 1), (float)luaL_checknumber(l, 2), 0,
               (float)luaL_optnumber(l, 5, 0.6), (float)luaL_optnumber(l, 3, 300), (float)luaL_optnumber(l, 4, 1) };
    if (w.dur <= 0) w.dur = 0.1f;
    if (waveCount >= MAX_WAVES) { memmove(waves, waves + 1, sizeof(ShockWave) * (MAX_WAVES - 1)); waveCount--; }
    waves[waveCount++] = w;
    return 0;
}
// __obj_fx(flash, color, dissolve) / __obj_fx()  1つの物を白く光らせる・溶かす
static bool objOn = false;
static int l_obj_fx(lua_State *l) {
    if (objOn) { EndShaderMode(); objOn = false; }
    if (lua_gettop(l) == 0) return 0;
    float fl = (float)luaL_optnumber(l, 1, 0), dis = (float)luaL_optnumber(l, 3, 0);
    if (fl <= 0 && dis <= 0) return 0;
    float a0 = fx_alpha; fx_alpha = 1;
    Color c = g_color(l, 2, WHITE);
    fx_alpha = a0;
    static const char *names[] = { "flash", "flashColor", "dissolve" };
    if (!specialLoad(&objSh, OBJ_SRC, names, 3)) return 0;
    Vector4 cv = ColorNormalize(c);
    SetShaderValue(objSh.sh, objSh.loc[0], &fl, SHADER_UNIFORM_FLOAT);
    SetShaderValue(objSh.sh, objSh.loc[1], &cv, SHADER_UNIFORM_VEC4);
    SetShaderValue(objSh.sh, objSh.loc[2], &dis, SHADER_UNIFORM_FLOAT);
    BeginShaderMode(objSh.sh);
    objOn = true;
    return 0;
}

void fx_end_frame(void) { if (objOn) { EndShaderMode(); objOn = false; } lightCount = 0; }

Texture2D fx_apply_waves(Texture2D src, int w, int h) {
    if (waveCount == 0) return src;
    static const char *names[] = { "waves", "count", "resolution" };
    if (!specialLoad(&waveSh, WAVE_SRC, names, 3)) return src;
    if (waveW != w || waveH != h) {
        if (waveW) UnloadRenderTexture(waveRT);
        waveRT = LoadRenderTexture(w, h); waveW = w; waveH = h;
    }
    float buf[MAX_WAVES * 4];
    for (int i = 0; i < waveCount; i++) {
        ShockWave *v = &waves[i]; float t = v->t / v->dur, e = 1 - (1 - t) * (1 - t);
        buf[i * 4] = v->x; buf[i * 4 + 1] = (float)h - v->y;   // 絵の中は上下が逆
        buf[i * 4 + 2] = v->size * e; buf[i * 4 + 3] = v->power * (1 - t);
    }
    float cnt = (float)waveCount, res[2] = { (float)w, (float)h };
    SetShaderValueV(waveSh.sh, waveSh.loc[0], buf, SHADER_UNIFORM_VEC4, waveCount);
    SetShaderValue(waveSh.sh, waveSh.loc[1], &cnt, SHADER_UNIFORM_FLOAT);
    SetShaderValue(waveSh.sh, waveSh.loc[2], res, SHADER_UNIFORM_VEC2);
    BeginTextureMode(waveRT);
    ClearBackground(BLACK);
    BeginShaderMode(waveSh.sh);
    DrawTextureRec(src, (Rectangle){ 0, 0, (float)w, (float)-h }, (Vector2){ 0, 0 }, WHITE);   // 上下をそのまま写す
    EndShaderMode();
    EndTextureMode();
    return waveRT.texture;
}

void fx_register(lua_State *l, const char *(*readFile)(const char *), Color (*getColor)(lua_State *, int, Color)) {
    g_read = readFile; g_color = getColor;
    lua_register(l, "screen_effect", l_screen_effect);
    lua_register(l, "background_effect", l_background_effect);
    lua_register(l, "shake", l_shake);
    lua_register(l, "set_alpha", l_set_alpha);
    lua_register(l, "darkness", l_darkness);
    lua_register(l, "__fx_scene_reset", l_fx_scene_reset);
    lua_register(l, "light", l_light);
    lua_register(l, "shockwave", l_shockwave);
    lua_register(l, "__draw_darkness", l_draw_darkness);
    lua_register(l, "__obj_fx", l_obj_fx);
}

void fx_update(float dt) {
    fxTime += dt;
    if (shakeLeft > 0) { shakeLeft -= dt; if (shakeLeft < 0) shakeLeft = 0; }
    for (int i = 0; i < waveCount; ) {
        waves[i].t += dt;
        if (waves[i].t >= waves[i].dur) { memmove(waves + i, waves + i + 1, sizeof(ShockWave) * (waveCount - i - 1)); waveCount--; }
        else i++;
    }
}

void fx_draw_background(int w, int h) {
    if (!bg.on) return;
    fxUniforms(&bg, (float)w, (float)h);
    BeginShaderMode(bg.sh);
    DrawRectangle(0, 0, w, h, WHITE);
    EndShaderMode();
}

static float shakeX = 0, shakeY = 0;   // このフレームの揺れ (画面の点の数)
void fx_begin_shake(void) {
    // 毎フレーム identity から始める。begin_3d〜end_3d は rlMatrixMode で行列の向き先を変えるので、
    // 前の揺れのずれが transform に残り、次の揺れで足され続けて draw_ui が画面の外へ流れていた
    rlPushMatrix(); rlLoadIdentity();
    shakeX = shakeY = 0;
    if (shakeLeft > 0 && shakeDur > 0) {
        float k = shakeStr * (shakeLeft / shakeDur);
        shakeX = (float)GetRandomValue(-1000, 1000) / 1000.0f * k;
        shakeY = (float)GetRandomValue(-1000, 1000) / 1000.0f * k;
        rlTranslatef(shakeX, shakeY, 0);
    }
}
void fx_shake_offset(float *x, float *y) { *x = shakeX; *y = shakeY; }
void fx_end_shake(void) { rlPopMatrix(); }

bool fx_post_begin(int w, int h) {
    if (!post.on) return false;
    fxUniforms(&post, (float)w, (float)h);
    BeginShaderMode(post.sh);
    return true;
}
void fx_post_end(void) { EndShaderMode(); }
