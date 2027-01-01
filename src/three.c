// three.c — 3D の描画 (一人称視点のレース・FPS・フライトなど用)
//
//   begin_3d{ x=, y=, z=, yaw=, pitch=, roll=, fov=, far=, sky={上, 地平線, 地面}, fog={色, 始まり, 終わり} }
//   ... cube / cube_line / sphere / cylinder / plane / line_3d / billboard / model ...
//   end_3d()
//
// 座標: 1 = 1メートルのつもり。y が上。yaw 0 は -z の向き (奥)、yaw を増やすと右を向く。
// 光は固定 (上から少しななめ)。面ごとに明るさを変えて立体に見せる。霧は頂点ごとに色を混ぜる (シェーダーなし)。
#include "raylib.h"
#include "rlgl.h"
#include "raymath.h"
#include "lua.h"
#include "lauxlib.h"
#include "i18n.h"
#include "three.h"
#include "effects.h"
#include <math.h>
#include <string.h>
#include <stdlib.h>
#include <stdio.h>

static Texture2D *(*g_tex)(lua_State *, const char *);
static Color (*g_color)(lua_State *, int, Color);
static const char *(*g_path)(const char *);
static void (*g_size)(int *, int *);

float three_mouse_scale = 1;
static bool in3d = false;
static Vector3 camPos, camTarget, camUp;
static Vector3 camUpFlat;                      // roll を入れない上向き (billboard を世界の上に合わせて立てる)
static float camFov = 70, camNear = 0.1f, camFar = 1000;
static Matrix savedModelview, lastView, lastProj;
static bool haveLast = false;
static bool fogOn = false; static Color fogColor; static float fogStart = 30, fogEnd = 200;
static const Vector3 LIGHT_DEF = { 0.35f, 0.85f, 0.4f };
// 光: begin_3d{ light = {x, y, z}, ambient = 0.58, light_color = "#fff" } で変えられる (begin_3d ごとに元に戻る)。
// light は 光が来る向き (太陽のある向き)。ambient は 光の当たらない面の明るさ (0〜1)
static Vector3 LIGHT = { 0.35f, 0.85f, 0.4f };   // 正規化は使うときに
static float AMBIENT = 0.58f;
static Vector3 LIGHT_COL = { 1, 1, 1 };
static bool lightCustom = false;   // 光を変えた時だけ 下の面の暗さも光で決める (変えない時は今までと同じ絵)
static bool glowOn = false;        // glow_3d(true): 光や向きで暗くしない (光る物)
// begin_3d{ ortho = 38 }: 平行投影 (遠くの物も同じ大きさ)。数は画面の縦に入る広さ (メートル)
static bool orthoOn = false; static float orthoH = 10;
// begin_3d{ flat = true }: 光で暗くしない (色そのままの塗り)
static bool flatOn = false;
// begin_3d{ outline = 3, outline_color = "#161616" }: 物のふちに同じ太さ (ゲーム画面の点の数) の線。
//   3D を別の描き先 (色と奥行き) に描き、end_3d で奥行きの変わり目を線にして元の描き先へ重ねる
static float outlinePx = 0; static Color outlineCol = { 22, 22, 22, 255 };
static unsigned olFbo = 0, olColor = 0, olDepth = 0; static int olW = 0, olH = 0, olState = 0; static bool olActive = false;
static Shader olSh; static int olShState = 0; static int olLoc[7];   // depthTex texel radius lineColor nfo radius2 persp
static int olBits = 24;   // 奥行きの細かさ (ビット)。細かい時だけ 面の折れ目にも線を出せる
extern unsigned int hopla_draw_target(void);   // runtime.c: 今ゲームの絵を描いている先

// ---- 3D モデル と 透明を切り抜くシェーダー ----
typedef struct { char *path; Model m; } ModelEntry;
static ModelEntry *models = NULL; static int modelCount = 0, modelCap = 0;
static Shader cutSh; static int cutState = 0;   // 0 未読み込み 1 使える -1 失敗
static Shader litSh; static int litState = 0;   // 3Dモデル用: 光の向きで明るさを変え、霧を混ぜる
static int litLoc[5];                           // lightDir camPos fogColor fogRange lightInfo(色, ambient)

void three_reset(void) {
    for (int i = 0; i < modelCount; i++) { UnloadModel(models[i].m); free(models[i].path); }
    free(models); models = NULL; modelCount = modelCap = 0;
    if (cutState == 1) UnloadShader(cutSh);
    cutState = 0;
    if (litState == 1) UnloadShader(litSh);
    litState = 0;
    if (olFbo) { rlUnloadTexture(olColor); rlUnloadFramebuffer(olFbo); }   // 奥行きは rlUnloadFramebuffer が消す
    olFbo = olColor = olDepth = 0; olW = olH = 0; olState = 0; olActive = false;
    if (olShState == 1) UnloadShader(olSh);
    olShState = 0;
    in3d = false; haveLast = false;
}

static bool useCut(void) {
    if (cutState == 0) {
        const char *fs = rlGetVersion() == RL_OPENGL_ES_20 ?
            "#version 100\nprecision mediump float;\nvarying vec2 fragTexCoord;\nvarying vec4 fragColor;\n"
            "uniform sampler2D texture0;\nuniform vec4 colDiffuse;\n"
            "void main(){ vec4 c = texture2D(texture0, fragTexCoord) * colDiffuse * fragColor; if (c.a < 0.1) discard; gl_FragColor = c; }\n" :
            "#version 330\nin vec2 fragTexCoord;\nin vec4 fragColor;\nuniform sampler2D texture0;\nuniform vec4 colDiffuse;\nout vec4 finalColor;\n"
            "void main(){ vec4 c = texture(texture0, fragTexCoord) * colDiffuse * fragColor; if (c.a < 0.1) discard; finalColor = c; }\n";
        cutSh = LoadShaderFromMemory(NULL, fs);
        cutState = (cutSh.id != 0 && cutSh.id != rlGetShaderIdDefault()) ? 1 : -1;
    }
    return cutState == 1;
}

static bool useLit(void) {
    if (litState == 0) {
        bool es2 = rlGetVersion() == RL_OPENGL_ES_20;
        const char *vs = es2 ?
            "#version 100\nattribute vec3 vertexPosition;\nattribute vec2 vertexTexCoord;\nattribute vec3 vertexNormal;\nattribute vec4 vertexColor;\n"
            "uniform mat4 mvp;\nuniform mat4 matModel;\nuniform mat4 matNormal;\n"
            "varying vec2 fragTexCoord;\nvarying vec4 fragColor;\nvarying vec3 fragNormal;\nvarying vec3 fragPos;\n" :
            "#version 330\nin vec3 vertexPosition;\nin vec2 vertexTexCoord;\nin vec3 vertexNormal;\nin vec4 vertexColor;\n"
            "uniform mat4 mvp;\nuniform mat4 matModel;\nuniform mat4 matNormal;\n"
            "out vec2 fragTexCoord;\nout vec4 fragColor;\nout vec3 fragNormal;\nout vec3 fragPos;\n";
        const char *vsBody =
            "void main(){ fragTexCoord = vertexTexCoord; fragColor = vertexColor;\n"
            " fragNormal = normalize(vec3(matNormal * vec4(vertexNormal, 0.0)));\n"
            " fragPos = vec3(matModel * vec4(vertexPosition, 1.0));\n"
            " gl_Position = mvp * vec4(vertexPosition, 1.0); }\n";
        const char *fs = es2 ?
            "#version 100\nprecision mediump float;\nvarying vec2 fragTexCoord;\nvarying vec4 fragColor;\nvarying vec3 fragNormal;\nvarying vec3 fragPos;\n"
            "uniform sampler2D texture0;\nuniform vec4 colDiffuse;\n#define TEX texture2D\n#define OUT gl_FragColor\n" :
            "#version 330\nin vec2 fragTexCoord;\nin vec4 fragColor;\nin vec3 fragNormal;\nin vec3 fragPos;\n"
            "uniform sampler2D texture0;\nuniform vec4 colDiffuse;\nout vec4 finalColor;\n#define TEX texture\n#define OUT finalColor\n";
        const char *fsBody =
            "uniform vec3 lightDir;\nuniform vec3 camPos;\nuniform vec4 fogColor;\nuniform vec2 fogRange;\nuniform vec4 lightInfo;\n"
            "void main(){ vec4 c = TEX(texture0, fragTexCoord) * colDiffuse * fragColor;\n"
            " if (c.a < 0.1) discard;\n"
            " vec3 n = normalize(fragNormal); vec3 toCam = camPos - fragPos;\n"
            " if (dot(n, toCam) < 0.0) n = -n;\n"   // 裏から見ても表と同じ明るさ
            " float k = lightInfo.w + (1.0 - lightInfo.w) * max(dot(n, lightDir), 0.0);\n"
            " if (lightInfo.w > 1.5) k = 1.0; else c.rgb *= lightInfo.rgb;\n"   // w > 1.5 は glow_3d
            " c.rgb *= k;\n"
            " if (fogRange.y > fogRange.x) { float f = clamp((length(toCam) - fogRange.x) / (fogRange.y - fogRange.x), 0.0, 1.0); c.rgb = mix(c.rgb, fogColor.rgb, f); }\n"
            " OUT = c; }\n";
        char v[2048], f[2048];
        snprintf(v, sizeof v, "%s%s", vs, vsBody); snprintf(f, sizeof f, "%s%s", fs, fsBody);
        litSh = LoadShaderFromMemory(v, f);
        litState = (litSh.id != 0 && litSh.id != rlGetShaderIdDefault()) ? 1 : -1;
        if (litState == 1) {
            litLoc[0] = GetShaderLocation(litSh, "lightDir"); litLoc[1] = GetShaderLocation(litSh, "camPos");
            litLoc[2] = GetShaderLocation(litSh, "fogColor"); litLoc[3] = GetShaderLocation(litSh, "fogRange");
            litLoc[4] = GetShaderLocation(litSh, "lightInfo");
        }
    }
    return litState == 1;
}

// ---- 色の計算 ----
static Color shade(Color c, float k) {
    if (glowOn || flatOn) return c;
    if (k > 1) k = 1;
    float r = c.r * k * LIGHT_COL.x, g = c.g * k * LIGHT_COL.y, b = c.b * k * LIGHT_COL.z;
    return (Color){ (unsigned char)(r > 255 ? 255 : r), (unsigned char)(g > 255 ? 255 : g), (unsigned char)(b > 255 ? 255 : b), c.a };
}
static Color fogAt(Color c, Vector3 p) {
    if (!fogOn) return c;
    float d = Vector3Distance(p, camPos);
    float k = (d - fogStart) / (fogEnd - fogStart > 0.001f ? fogEnd - fogStart : 0.001f);
    if (k <= 0) return c;
    if (k > 1) k = 1;
    return (Color){ (unsigned char)(c.r + (fogColor.r - c.r) * k), (unsigned char)(c.g + (fogColor.g - c.g) * k),
                    (unsigned char)(c.b + (fogColor.b - c.b) * k), c.a };
}
static float lightK(Vector3 n) {
    float d = Vector3DotProduct(Vector3Normalize(n), Vector3Normalize(LIGHT));
    return AMBIENT + (1 - AMBIENT) * (d > 0 ? d : 0);
}
static float bottomK(void) { return lightCustom ? lightK((Vector3){ 0, -1, 0 }) : 0.45f; }   // 下の面
static void vtx(Vector3 p, Color c) { Color f = fogAt(c, p); rlColor4ub(f.r, f.g, f.b, f.a); rlVertex3f(p.x, p.y, p.z); }
static void tri(Vector3 a, Vector3 b, Vector3 c, Color ca, Color cb, Color cc) { vtx(a, ca); vtx(b, cb); vtx(c, cc); }
static void quad(Vector3 a, Vector3 b, Vector3 c, Vector3 d, Color col) {
    tri(a, b, c, col, col, col); tri(a, c, d, col, col, col);
}

static void need3d(lua_State *l, const char *name) {
    if (!in3d) luaL_error(l, T("%s は begin_3d と end_3d の間で使います"), name);
}
static float num(lua_State *l, int i) { return (float)luaL_checknumber(l, i); }
// 数の引数を 1 番目から順に確かめる。C では { num(l,1), num(l,2) } や関数の引数の中で、どれが先に
// 読まれるか決まっていないため、値をいくつも省いた時に「4 番目が nil」のように後ろの番号で知らせていた
static void needNums(lua_State *l, int from, int to) { for (int i = from; i <= to; i++) luaL_checknumber(l, i); }
static float fieldNum(lua_State *l, int t, const char *k, float def) {
    lua_getfield(l, t, k);
    float v = lua_isnumber(l, -1) ? (float)lua_tonumber(l, -1) : def;
    lua_pop(l, 1);
    return v;
}

// ---- カメラ ----
static void drawSky(Color top, Color hor, Color gnd) {
    float r = camFar * 0.5f; if (r > 400) r = 400; if (r < camNear * 4) r = camNear * 4;
    rlDisableDepthTest();
    rlBegin(RL_TRIANGLES);
    const int SL = 24, ST = 16;
    for (int i = 0; i < ST; i++) {
        float a0 = PI * ((float)i / ST - 0.5f), a1 = PI * ((float)(i + 1) / ST - 0.5f);
        for (int j = 0; j < SL; j++) {
            float b0 = 2 * PI * j / SL, b1 = 2 * PI * (j + 1) / SL;
            Vector3 p[4] = {
                { cosf(a0) * cosf(b0), sinf(a0), cosf(a0) * sinf(b0) }, { cosf(a0) * cosf(b1), sinf(a0), cosf(a0) * sinf(b1) },
                { cosf(a1) * cosf(b1), sinf(a1), cosf(a1) * sinf(b1) }, { cosf(a1) * cosf(b0), sinf(a1), cosf(a1) * sinf(b0) } };
            Color c[4];
            for (int k = 0; k < 4; k++) {
                float y = p[k].y;
                Color from = hor, to = y >= 0 ? top : gnd;
                float t = y >= 0 ? powf(y, 0.55f) : fminf(1, -y * 5);
                c[k] = ColorLerp(from, to, t);
                p[k] = Vector3Add(camPos, Vector3Scale(p[k], r));
            }
            int o[6] = { 0, 1, 2, 0, 2, 3 };
            for (int k = 0; k < 6; k++) { rlColor4ub(c[o[k]].r, c[o[k]].g, c[o[k]].b, 255); rlVertex3f(p[o[k]].x, p[o[k]].y, p[o[k]].z); }
        }
    }
    rlEnd();
    rlDrawRenderBatchActive();
    rlEnableDepthTest();
}

static bool readColorField(lua_State *l, int t, int i, Color *out) {
    lua_rawgeti(l, t, i);
    bool ok = !lua_isnil(l, -1);
    if (ok) *out = g_color(l, lua_gettop(l), WHITE);
    lua_pop(l, 1);
    return ok;
}

// ---- 輪郭線 (outline) ----
#if defined(__EMSCRIPTEN__) || defined(__ANDROID__)
#include <GLES2/gl2.h>
// ブラウザ (WebGL2 のことが多い)・Android では、raylib が奥行きの絵を使えると気づかず、奥行きが付かない。
// 自分で作る: 形の決まっていない形式 → 24 ビット → だめなら作れない (輪郭線なしで描く)
static unsigned olMakeDepth(unsigned fbo, int w, int h) {
    glBindFramebuffer(GL_FRAMEBUFFER, fbo);
    GLuint t = 0; glGenTextures(1, &t);
    glBindTexture(GL_TEXTURE_2D, t);
    glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_MIN_FILTER, GL_NEAREST); glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_MAG_FILTER, GL_NEAREST);
    glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_WRAP_S, GL_CLAMP_TO_EDGE); glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_WRAP_T, GL_CLAMP_TO_EDGE);
    const GLint fmts[2] = { 0x81A6 /* GL_DEPTH_COMPONENT24 (WebGL2・ES3) */, GL_DEPTH_COMPONENT /* WebGL1・ES2 の拡張 */ };
    bool ok = false;
    for (int i = 0; i < 2 && !ok; i++) {
        olBits = i == 0 ? 24 : 16;
        while (glGetError() != GL_NO_ERROR) { }
        glTexImage2D(GL_TEXTURE_2D, 0, fmts[i], w, h, 0, GL_DEPTH_COMPONENT, GL_UNSIGNED_INT, NULL);
        if (glGetError() != GL_NO_ERROR) continue;
        glFramebufferTexture2D(GL_FRAMEBUFFER, GL_DEPTH_ATTACHMENT, GL_TEXTURE_2D, t, 0);
        ok = glCheckFramebufferStatus(GL_FRAMEBUFFER) == GL_FRAMEBUFFER_COMPLETE;
    }
    glBindTexture(GL_TEXTURE_2D, 0);
    if (!ok) { glFramebufferTexture2D(GL_FRAMEBUFFER, GL_DEPTH_ATTACHMENT, GL_TEXTURE_2D, 0, 0); glDeleteTextures(1, &t); t = 0; }
    glBindFramebuffer(GL_FRAMEBUFFER, 0);
    return t;
}
#endif
static bool olEnsure(int w, int h) {
    if (olState < 0) return false;   // この PC・ブラウザでは作れなかった (奥行きを絵として読めない等)
    if (olFbo && olW == w && olH == h) return true;
    rlDrawRenderBatchActive();
    if (olFbo) { rlUnloadTexture(olColor); rlUnloadFramebuffer(olFbo); olFbo = 0; }
    olFbo = rlLoadFramebuffer();
    olColor = rlLoadTexture(NULL, w, h, RL_PIXELFORMAT_UNCOMPRESSED_R8G8B8A8, 1);
    bool ok = olFbo && olColor;
    if (ok) rlFramebufferAttach(olFbo, olColor, RL_ATTACHMENT_COLOR_CHANNEL0, RL_ATTACHMENT_TEXTURE2D, 0);
#if defined(__EMSCRIPTEN__) || defined(__ANDROID__)
    olDepth = ok ? olMakeDepth(olFbo, w, h) : 0;
#else
    olDepth = ok ? rlLoadTextureDepth(w, h, false) : 0;
    if (olDepth) rlFramebufferAttach(olFbo, olDepth, RL_ATTACHMENT_DEPTH, RL_ATTACHMENT_TEXTURE2D, 0);
#endif
    ok = ok && olDepth && rlFramebufferComplete(olFbo);
    if (ok && olShState == 0) {
        bool es2 = rlGetVersion() == RL_OPENGL_ES_20;
        const char *head = es2 ?
            "#version 100\n#ifdef GL_FRAGMENT_PRECISION_HIGH\nprecision highp float;\n#else\nprecision mediump float;\n#endif\n"
            "varying vec2 fragTexCoord;\nvarying vec4 fragColor;\n#define TEX texture2D\n#define OUT gl_FragColor\n" :
            "#version 330\nin vec2 fragTexCoord;\nin vec4 fragColor;\nout vec4 finalColor;\n#define TEX texture\n#define OUT finalColor\n";
        // 奥行きを「平らな面では画面の上でまっすぐ変わる量」(平行投影は距離、ふつうは 1/距離) に直し、
        // 上下・左右・斜めの両隣との曲がり具合が大きい所 (物のふち・折れ目) を線にする
        const char *body =
            "uniform sampler2D texture0;\nuniform sampler2D depthTex;\nuniform vec4 colDiffuse;\n"
            "uniform vec2 texel;\nuniform float radius;\nuniform float radius2;\nuniform vec4 lineColor;\nuniform vec4 nfo;\nuniform vec2 persp;\n"
            "float q(vec2 uv){ float d = TEX(depthTex, uv).r;\n"
            " if (nfo.z > 0.5) return nfo.x + d * (nfo.y - nfo.x);\n"
            " float z = d * 2.0 - 1.0; return (nfo.y + nfo.x - z * (nfo.y - nfo.x)) / (2.0 * nfo.x * nfo.y); }\n"
            // 奥行きは近い点で読むので、ずらす量は点の数ちょうど (前 ra、後ろ rb)。平らな面では rb*a + ra*b - (ra+rb)*c = 0
            "float lap(vec2 uv, float c, vec2 o){ float ra = radius, rb = radius2; vec2 s = o * texel; float a = q(uv + s * ra), b = q(uv - s * rb);\n"
            " float e = abs(rb * a + ra * b - (ra + rb) * c) / rb; float m = max(max(a, b), c);\n"
            " if (nfo.z > 0.5) return e / ra / nfo.w;\n"
            " return e / ra / max(m * persp.x, persp.y); }\n"
            "void main(){ vec2 uv = fragTexCoord; vec4 col = TEX(texture0, uv) * colDiffuse * fragColor;\n"
            " float c = q(uv);\n"
            " float e = max(max(lap(uv, c, vec2(1.0, 0.0)), lap(uv, c, vec2(0.0, 1.0))), max(lap(uv, c, vec2(1.0, 1.0)), lap(uv, c, vec2(1.0, -1.0))));\n"
            " OUT = e > 1.0 ? vec4(lineColor.rgb, lineColor.a) : col; }\n";
        char f[3072]; snprintf(f, sizeof f, "%s%s", head, body);
        olSh = LoadShaderFromMemory(NULL, f);
        olShState = (olSh.id != 0 && olSh.id != rlGetShaderIdDefault()) ? 1 : -1;
        if (olShState == 1) {
            olLoc[0] = GetShaderLocation(olSh, "depthTex"); olLoc[1] = GetShaderLocation(olSh, "texel");
            olLoc[2] = GetShaderLocation(olSh, "radius"); olLoc[3] = GetShaderLocation(olSh, "lineColor");
            olLoc[4] = GetShaderLocation(olSh, "nfo"); olLoc[5] = GetShaderLocation(olSh, "radius2"); olLoc[6] = GetShaderLocation(olSh, "persp");
        }
    }
    if (!ok || olShState != 1) {
        if (olFbo) { rlUnloadTexture(olColor); rlUnloadFramebuffer(olFbo); }
        olFbo = olColor = olDepth = 0; olState = -1;
        rlEnableFramebuffer(hopla_draw_target());   // 作る途中で描き先が外れるので戻す
        TraceLog(LOG_WARNING, "3D: outline is not available on this device");
        return false;
    }
    olW = w; olH = h; olState = 1;
    return true;
}
static void olComposite(void) {
    olActive = false;
    rlDrawRenderBatchActive();
    rlEnableFramebuffer(hopla_draw_target());
    rlViewport(0, 0, olW, olH);
    // 線の太さ = ra + rb (3 なら前に 2 点・後ろに 1 点)。斜めは 1 点ずつ
    float texel[2] = { 1.0f / olW, 1.0f / olH }, r = ceilf(outlinePx / 2), r2 = floorf(outlinePx / 2);
    if (r < 1) r = 1; if (r2 < 1) r2 = 1;
    float lc[4] = { outlineCol.r / 255.0f, outlineCol.g / 255.0f, outlineCol.b / 255.0f, outlineCol.a / 255.0f };
    // w: 平行投影で線にする「面の傾きの変わり方」(1 点あたり何 m)。箱の角 (大きく折れる所) は線、
    //   球・円柱の細かい面の境目 (少しだけ折れる所) は線にしない。奥行きの細かさより小さい差も見ない
    //   (ふつうは 24 ビット。古いスマホ・ブラウザは 16 ビットで粗い)
    bool es2 = olBits < 24;
    float pxm = orthoH / (olH > 0 ? olH : 1), qz = (camFar - camNear) * (es2 ? 6e-5f : 5e-7f);
    float nfo[4] = { camNear, camFar, orthoOn ? 1.0f : 0.0f, fmaxf(0.8f * pxm, qz) };
    // ふつうの投影は 1/距離 で同じ見方: 距離 z で 1 点 = z*K m なので、しきいは 0.8*K*(1/z)
    float K = 2.0f * tanf(camFov * DEG2RAD / 2) / (olH > 0 ? olH : 1);
    float persp[2] = { 0.8f * K, (es2 ? 6e-5f : 5e-7f) * 4.0f / camNear };
    SetShaderValue(olSh, olLoc[6], persp, SHADER_UNIFORM_VEC2);
    SetShaderValue(olSh, olLoc[1], texel, SHADER_UNIFORM_VEC2);
    SetShaderValue(olSh, olLoc[2], &r, SHADER_UNIFORM_FLOAT);
    SetShaderValue(olSh, olLoc[5], &r2, SHADER_UNIFORM_FLOAT);
    SetShaderValue(olSh, olLoc[3], lc, SHADER_UNIFORM_VEC4);
    SetShaderValue(olSh, olLoc[4], nfo, SHADER_UNIFORM_VEC4);
    rlPushMatrix(); rlLoadIdentity();   // 画面にそのまま重ねる (2D の camera・揺れはかけない。3D のカメラで済んでいる)
    BeginShaderMode(olSh);
    SetShaderValueTexture(olSh, olLoc[0], (Texture2D){ olDepth, olW, olH, 1, PIXELFORMAT_UNCOMPRESSED_GRAYSCALE });
    DrawTextureRec((Texture2D){ olColor, olW, olH, 1, PIXELFORMAT_UNCOMPRESSED_R8G8B8A8 }, (Rectangle){ 0, 0, (float)olW, (float)-olH }, (Vector2){ 0, 0 }, WHITE);
    EndShaderMode();
    rlPopMatrix();
}

static int l_begin_3d(lua_State *l) {
    if (in3d) luaL_error(l, T("begin_3d が2回続けて呼ばれました (先に end_3d を呼んでください)"));
    if (lua_isnoneornil(l, 1)) { lua_settop(l, 0); lua_newtable(l); }   // begin_3d() だけでも動く (カメラは原点で奥向き)
    if (!lua_istable(l, 1))
        luaL_error(l, T("begin_3d には { x = 0, y = 1.6, z = 0, yaw = 0 } のような表を渡します (丸かっこ ( ) ではなく波かっこ { } で書きます)"));
    lua_settop(l, 1);
    camPos = (Vector3){ fieldNum(l, 1, "x", 0), fieldNum(l, 1, "y", 0), fieldNum(l, 1, "z", 0) };
    lua_getfield(l, 1, "look_x"); bool look = !lua_isnil(l, -1); lua_pop(l, 1);
    float roll = fieldNum(l, 1, "roll", 0) * DEG2RAD;
    Vector3 fwd;
    if (look) {
        camTarget = (Vector3){ fieldNum(l, 1, "look_x", 0), fieldNum(l, 1, "look_y", camPos.y), fieldNum(l, 1, "look_z", 0) };
        fwd = Vector3Normalize(Vector3Subtract(camTarget, camPos));
        if (Vector3Length(Vector3Subtract(camTarget, camPos)) < 1e-5f) fwd = (Vector3){ 0, 0, -1 };
    } else {
        float yaw = fieldNum(l, 1, "yaw", 0) * DEG2RAD, pitch = fieldNum(l, 1, "pitch", 0) * DEG2RAD;
        if (pitch > 1.5697f) pitch = 1.5697f; if (pitch < -1.5697f) pitch = -1.5697f;
        fwd = (Vector3){ sinf(yaw) * cosf(pitch), sinf(pitch), -cosf(yaw) * cosf(pitch) };
    }
    camTarget = Vector3Add(camPos, fwd);
    Vector3 right = Vector3CrossProduct(fwd, (Vector3){ 0, 1, 0 });
    if (Vector3Length(right) < 1e-4f) right = (Vector3){ 1, 0, 0 };
    right = Vector3Normalize(right);
    Vector3 up = Vector3CrossProduct(right, fwd);
    camUp = Vector3Add(Vector3Scale(up, cosf(roll)), Vector3Scale(right, sinf(roll)));
    camUpFlat = up;
    {   // shake() の揺れを 3D のカメラにも (画面の点の数 → 見えている広さに合わせて少しずらす)
        float sx, sy; fx_shake_offset(&sx, &sy);
        if (sx != 0 || sy != 0) {
            int w = 0, h = 0; g_size(&w, &h);
            float oh = fieldNum(l, 1, "ortho", 0);
            float k = h <= 0 ? 0.002f : oh > 0 ? oh / h : 2.0f * tanf(fieldNum(l, 1, "fov", 70) * DEG2RAD / 2) / h;   // 1m 先の 1点ぶんの長さ
            Vector3 off = Vector3Add(Vector3Scale(right, -sx * k), Vector3Scale(camUp, sy * k));
            camTarget = Vector3Add(camTarget, off);   // 見る向きを少し振る (画面全体がずれて見える)
            if (oh > 0) camPos = Vector3Add(camPos, off);   // 平行投影は向きを振っても動かないので、カメラごとずらす
        }
    }
    camFov = fieldNum(l, 1, "fov", 70); if (camFov < 5) camFov = 5; if (camFov > 170) camFov = 170;
    camNear = fieldNum(l, 1, "near", 0.1f); if (camNear < 0.001f) camNear = 0.001f;
    camFar = fieldNum(l, 1, "far", 1000); if (camFar < camNear * 2) camFar = camNear * 2;
    orthoH = fieldNum(l, 1, "ortho", 0); orthoOn = orthoH > 0;
    lua_getfield(l, 1, "flat"); flatOn = lua_toboolean(l, -1); lua_pop(l, 1);
    outlinePx = fieldNum(l, 1, "outline", 0); if (outlinePx > 64) outlinePx = 64; if (outlinePx < 0) outlinePx = 0;
    outlineCol = (Color){ 22, 22, 22, 255 };
    lua_getfield(l, 1, "outline_color");
    if (!lua_isnil(l, -1)) outlineCol = g_color(l, lua_gettop(l), outlineCol);
    lua_pop(l, 1);

    fogOn = false;
    lua_getfield(l, 1, "fog");
    if (lua_istable(l, -1)) {
        int t = lua_gettop(l);
        fogOn = readColorField(l, t, 1, &fogColor);
        lua_rawgeti(l, t, 2); fogStart = lua_isnumber(l, -1) ? (float)lua_tonumber(l, -1) : camFar * 0.3f; lua_pop(l, 1);
        lua_rawgeti(l, t, 3); fogEnd = lua_isnumber(l, -1) ? (float)lua_tonumber(l, -1) : camFar; lua_pop(l, 1);
    }
    lua_pop(l, 1);

    // 光 (begin_3d ごとに元に戻す)
    LIGHT = LIGHT_DEF; AMBIENT = 0.58f; LIGHT_COL = (Vector3){ 1, 1, 1 }; lightCustom = false; glowOn = false;
    lua_getfield(l, 1, "light");
    if (lua_istable(l, -1)) {
        int t = lua_gettop(l);
        float v[3] = { 0, 1, 0 };
        for (int i = 0; i < 3; i++) { lua_rawgeti(l, t, i + 1); if (lua_isnumber(l, -1)) v[i] = (float)lua_tonumber(l, -1); lua_pop(l, 1); }
        if (v[0] * v[0] + v[1] * v[1] + v[2] * v[2] > 1e-8f) LIGHT = (Vector3){ v[0], v[1], v[2] };
        lightCustom = true;
    } else if (!lua_isnil(l, -1)) luaL_error(l, T("begin_3d の light には 光が来る向きを { x, y, z } で書きます (例: light = { 1, 1, 0 })"));
    lua_pop(l, 1);
    lua_getfield(l, 1, "ambient");
    if (lua_isnumber(l, -1)) { float a = (float)lua_tonumber(l, -1); AMBIENT = a < 0 ? 0 : a > 1 ? 1 : a; lightCustom = true; }
    lua_pop(l, 1);
    lua_getfield(l, 1, "light_color");
    if (!lua_isnil(l, -1)) {
        int t = lua_gettop(l);
        Color lc = g_color(l, t, WHITE);
        LIGHT_COL = (Vector3){ lc.r / 255.0f, lc.g / 255.0f, lc.b / 255.0f };
        lightCustom = true;
    }
    lua_pop(l, 1);

    int w = 0, h = 0; g_size(&w, &h);
    float aspect = h > 0 ? (float)w / h : 1;
    rlDrawRenderBatchActive();
    // 2D の変換 (shake・camera の rlPushMatrix 中の transform) を 3D の頂点にかけない。
    // 前は揺れの移動 (画面の点の数) が 3D の世界にもかかり数メートル飛び、rlPopMatrix の戻し先も変わって
    // 揺れが終わっても 2D も 3D もずれたままだった。いったん積んで identity にし、end3d で戻す
    rlPushMatrix(); rlLoadIdentity();
    rlMatrixMode(RL_PROJECTION); rlPushMatrix(); rlLoadIdentity();
    if (orthoOn) { float hh = orthoH / 2, hw = hh * aspect; lastProj = MatrixOrtho(-hw, hw, -hh, hh, camNear, camFar); }
    else lastProj = MatrixPerspective(camFov * DEG2RAD, aspect, camNear, camFar);
    rlMultMatrixf(MatrixToFloat(lastProj));
    rlMatrixMode(RL_MODELVIEW);
    savedModelview = rlGetMatrixModelview();
    rlLoadIdentity();
    lastView = MatrixLookAt(camPos, camTarget, camUp);
    rlMultMatrixf(MatrixToFloat(lastView));
    haveLast = true;
    in3d = true;
    rlDisableBackfaceCulling();
    olActive = false;
    if (outlinePx > 0 && olEnsure(w, h)) {   // 輪郭線: 3D は別の描き先へ (空いた所は透明のまま、あとで重ねる)
        rlEnableFramebuffer(olFbo);
        rlViewport(0, 0, w, h);
        rlClearColor(0, 0, 0, 0);
        rlClearScreenBuffers();
        olActive = true;
    }

    lua_getfield(l, 1, "sky");
    if (lua_istable(l, -1)) {
        int t = lua_gettop(l);
        Color top = { 70, 150, 220, 255 }, hor = { 200, 228, 245, 255 }, gnd = { 90, 110, 80, 255 };
        readColorField(l, t, 1, &top); if (!readColorField(l, t, 2, &hor)) hor = top; if (!readColorField(l, t, 3, &gnd)) gnd = hor;
        drawSky(top, hor, gnd);
    }
    lua_pop(l, 1);
    rlEnableDepthTest();
    return 0;
}

static void end3d(void) {
    if (!in3d) return;
    rlDrawRenderBatchActive();
    rlMatrixMode(RL_PROJECTION); rlPopMatrix();
    rlMatrixMode(RL_MODELVIEW); rlLoadIdentity(); rlMultMatrixf(MatrixToFloat(savedModelview));
    rlPushMatrix(); rlPopMatrix();   // 向き先を transform に戻す (rlMatrixMode で modelview に変わっている)
    rlPopMatrix();                   // begin_3d で積んだ 2D の変換を戻す
    rlDisableDepthTest();
    rlEnableBackfaceCulling();
    in3d = false;
    if (olActive) olComposite();
}
static int l_end_3d(lua_State *l) {
    if (in3d) {   // particles_3d の粒を、この 3D の絵の中に描く (prelude)
        lua_getglobal(l, "__draw_parts3d");
        if (lua_isfunction(l, -1)) lua_call(l, 0, 0); else lua_pop(l, 1);
    }
    end3d();
    return 0;
}
void three_frame_end(void) { end3d(); }

// ---- 形 ----
// cube(x, y, z, w, h, d, color [, yaw [, pitch [, roll]]])  x,y,z は真ん中。
// 回す順は model と同じ (roll → pitch → yaw)。pitch を上げると前 (-z) が上を向き、roll を上げると右へ倒れる
static Matrix cubeRot(lua_State *l) {
    float yaw = (float)luaL_optnumber(l, 8, 0) * DEG2RAD, pitch = (float)luaL_optnumber(l, 9, 0) * DEG2RAD, roll = (float)luaL_optnumber(l, 10, 0) * DEG2RAD;
    return MatrixMultiply(MatrixMultiply(MatrixRotateZ(-roll), MatrixRotateX(pitch)), MatrixRotateY(-yaw));
}
static void cubeCorners(lua_State *l, Vector3 p[8], Matrix *rotOut) {
    needNums(l, 1, 6);
    float x = num(l,1), y = num(l,2), z = num(l,3), w = num(l,4) / 2, h = num(l,5) / 2, d = num(l,6) / 2;
    Matrix m = cubeRot(l);
    for (int i = 0; i < 8; i++) {
        Vector3 q = Vector3Transform((Vector3){ (i & 1) ? w : -w, (i & 2) ? h : -h, (i & 4) ? d : -d }, m);
        p[i] = (Vector3){ x + q.x, y + q.y, z + q.z };
    }
    if (rotOut) *rotOut = m;
}
static int l_cube(lua_State *l) {
    need3d(l, "cube");
    Vector3 p[8]; Matrix m; cubeCorners(l, p, &m);
    Color c = g_color(l, 7, WHITE);
    #define FACE_N(x, y, z) Vector3Transform((Vector3){ x, y, z }, m)
    Vector3 ny = FACE_N(0, -1, 0);
    rlBegin(RL_TRIANGLES);
    quad(p[2], p[3], p[7], p[6], shade(c, lightK(FACE_N(0, 1, 0))));                  // 上
    // 下: 回していない時は今までと同じ暗さ (0.45)。倒した時は向きで明るさを決める
    quad(p[0], p[1], p[5], p[4], shade(c, (ny.y < -0.999f && !lightCustom) ? 0.45f : lightK(ny)));
    quad(p[1], p[3], p[7], p[5], shade(c, lightK(FACE_N(1, 0, 0))));                  // +x
    quad(p[0], p[2], p[6], p[4], shade(c, lightK(FACE_N(-1, 0, 0))));                 // -x
    quad(p[4], p[5], p[7], p[6], shade(c, lightK(FACE_N(0, 0, 1))));                  // +z
    quad(p[0], p[1], p[3], p[2], shade(c, lightK(FACE_N(0, 0, -1))));                 // -z
    #undef FACE_N
    rlEnd();
    return 0;
}
static int l_cube_line(lua_State *l) {
    need3d(l, "cube_line");
    Vector3 p[8]; cubeCorners(l, p, NULL);
    Color c = g_color(l, 7, WHITE);
    static const int e[12][2] = { {0,1},{2,3},{4,5},{6,7},{0,2},{1,3},{4,6},{5,7},{0,4},{1,5},{2,6},{3,7} };
    rlBegin(RL_LINES);
    for (int i = 0; i < 12; i++) { vtx(p[e[i][0]], c); vtx(p[e[i][1]], c); }
    rlEnd();
    return 0;
}
// sphere(x, y, z, r, color)
static int l_sphere(lua_State *l) {
    needNums(l, 1, 4);
    need3d(l, "sphere");
    Vector3 o = { num(l,1), num(l,2), num(l,3) }; float r = num(l,4);
    Color c = g_color(l, 5, WHITE);
    const int SL = 18, ST = 12;
    rlBegin(RL_TRIANGLES);
    for (int i = 0; i < ST; i++) {
        float a0 = PI * ((float)i / ST - 0.5f), a1 = PI * ((float)(i + 1) / ST - 0.5f);
        for (int j = 0; j < SL; j++) {
            float b0 = 2 * PI * j / SL, b1 = 2 * PI * (j + 1) / SL;
            Vector3 n[4] = {
                { cosf(a0) * cosf(b0), sinf(a0), cosf(a0) * sinf(b0) }, { cosf(a0) * cosf(b1), sinf(a0), cosf(a0) * sinf(b1) },
                { cosf(a1) * cosf(b1), sinf(a1), cosf(a1) * sinf(b1) }, { cosf(a1) * cosf(b0), sinf(a1), cosf(a1) * sinf(b0) } };
            Vector3 p[4]; Color k[4];
            for (int q = 0; q < 4; q++) { p[q] = Vector3Add(o, Vector3Scale(n[q], r)); k[q] = shade(c, lightK(n[q])); }
            tri(p[0], p[1], p[2], k[0], k[1], k[2]); tri(p[0], p[2], p[3], k[0], k[2], k[3]);
        }
    }
    rlEnd();
    return 0;
}
// cylinder(x, y, z, r, h, color [, top_r])  x,y,z は真ん中。top_r = 0 で円すい
static int l_cylinder(lua_State *l) {
    needNums(l, 1, 5);
    need3d(l, "cylinder");
    Vector3 o = { num(l,1), num(l,2), num(l,3) }; float r = num(l,4), h = num(l,5) / 2;
    Color c = g_color(l, 6, WHITE);
    float rt = (float)luaL_optnumber(l, 7, r);
    const int SL = 20;
    rlBegin(RL_TRIANGLES);
    for (int j = 0; j < SL; j++) {
        float b0 = 2 * PI * j / SL, b1 = 2 * PI * (j + 1) / SL;
        Vector3 d0 = { cosf(b0), 0, sinf(b0) }, d1 = { cosf(b1), 0, sinf(b1) };
        Vector3 lo0 = { o.x + d0.x * r, o.y - h, o.z + d0.z * r }, lo1 = { o.x + d1.x * r, o.y - h, o.z + d1.z * r };
        Vector3 hi0 = { o.x + d0.x * rt, o.y + h, o.z + d0.z * rt }, hi1 = { o.x + d1.x * rt, o.y + h, o.z + d1.z * rt };
        float slope = (r - rt) / (2 * h > 0.0001f ? 2 * h : 0.0001f);
        Color k0 = shade(c, lightK((Vector3){ d0.x, slope, d0.z })), k1 = shade(c, lightK((Vector3){ d1.x, slope, d1.z }));
        tri(lo0, lo1, hi1, k0, k1, k1); tri(lo0, hi1, hi0, k0, k1, k0);
        Color top = shade(c, lightK((Vector3){ 0, 1, 0 })), bot = shade(c, bottomK());
        if (rt > 0) tri((Vector3){ o.x, o.y + h, o.z }, hi0, hi1, top, top, top);
        if (r > 0) tri((Vector3){ o.x, o.y - h, o.z }, lo0, lo1, bot, bot, bot);
    }
    rlEnd();
    return 0;
}
// plane(x, y, z, w, d, color [, color2 [, tile]])  高さ y の平らな面。color2 でチェック模様
static int l_plane(lua_State *l) {
    need3d(l, "plane");
    float x = num(l,1), y = num(l,2), z = num(l,3), w = num(l,4), d = num(l,5);
    Color c1 = shade(g_color(l, 6, WHITE), lightK((Vector3){ 0, 1, 0 }));
    bool checker = !lua_isnoneornil(l, 7);
    Color c2 = checker ? shade(g_color(l, 7, WHITE), lightK((Vector3){ 0, 1, 0 })) : c1;
    float tile = (float)luaL_optnumber(l, 8, 0);
    int nx, nz;
    if (checker) {
        if (tile <= 0) tile = 1;
        nx = (int)ceilf(w / tile); nz = (int)ceilf(d / tile);
    } else {
        int seg = fogOn ? (int)ceilf(fmaxf(w, d) / 8) : 1;
        nx = nz = seg;
    }
    if (nx < 1) nx = 1; if (nz < 1) nz = 1; if (nx > 256) nx = 256; if (nz > 256) nz = 256;
    float sx = w / nx, sz = d / nz, x0 = x - w / 2, z0 = z - d / 2;
    rlBegin(RL_TRIANGLES);
    for (int i = 0; i < nx; i++) for (int j = 0; j < nz; j++) {
        Color c = ((i + j) & 1) ? c2 : c1;
        float ax = x0 + i * sx, az = z0 + j * sz;
        quad((Vector3){ ax, y, az }, (Vector3){ ax + sx, y, az }, (Vector3){ ax + sx, y, az + sz }, (Vector3){ ax, y, az + sz }, c);
    }
    rlEnd();
    return 0;
}
// line_3d(x1, y1, z1, x2, y2, z2, color)
static int l_line_3d(lua_State *l) {
    needNums(l, 1, 6);
    need3d(l, "line_3d");
    Color c = g_color(l, 7, WHITE);
    rlBegin(RL_LINES);
    vtx((Vector3){ num(l,1), num(l,2), num(l,3) }, c); vtx((Vector3){ num(l,4), num(l,5), num(l,6) }, c);
    rlEnd();
    return 0;
}
// triangle_3d(x1,y1,z1, x2,y2,z2, x3,y3,z3, color)  自由な面 (地形や機体の形に)
static int l_triangle_3d(lua_State *l) {
    needNums(l, 1, 9);
    need3d(l, "triangle_3d");
    Vector3 a = { num(l,1), num(l,2), num(l,3) }, b = { num(l,4), num(l,5), num(l,6) }, c3 = { num(l,7), num(l,8), num(l,9) };
    Color c = g_color(l, 10, WHITE);
    Vector3 n = Vector3CrossProduct(Vector3Subtract(b, a), Vector3Subtract(c3, a));
    if (n.y < 0) n = Vector3Negate(n);   // 表と裏のどちらから見ても同じ明るさ
    Color k = shade(c, lightK(n));
    rlBegin(RL_TRIANGLES); tri(a, b, c3, k, k, k); rlEnd();
    return 0;
}
// billboard(path, x, y, z, size [, color [, frame, frame_w, frame_h]])  いつもこちらを向く絵。x,y,z は絵の真ん中
static int l_billboard(lua_State *l) {
    needNums(l, 2, 5);
    need3d(l, "billboard");
    Texture2D *t = g_tex(l, luaL_checkstring(l, 1));
    Vector3 p = { num(l,2), num(l,3), num(l,4) }; float size = num(l,5);
    Color c = fogAt(g_color(l, 6, WHITE), p);
    Rectangle src = { 0, 0, (float)t->width, (float)t->height };
    int frame = (int)luaL_optinteger(l, 7, 0);
    float fw = (float)luaL_optnumber(l, 8, 0), fh = (float)luaL_optnumber(l, 9, 0);
    if (frame > 0 && fw > 0 && fh > 0) {
        int cols = (int)(t->width / fw); if (cols < 1) cols = 1;
        int rows = (int)(t->height / fh); if (rows < 1) rows = 1;
        int n = cols * rows, i = ((frame - 1) % n + n) % n;
        src = (Rectangle){ (i % cols) * fw, (i / cols) * fh, fw, fh };
    }
    // カメラを傾けても (roll) 絵は世界の上向きに立てたまま (傾けないときは今までと同じ)
    Camera3D cam = { camPos, camTarget, camUpFlat, camFov, CAMERA_PERSPECTIVE };
    float aspect = src.height > 0 ? src.width / src.height : 1;
    bool cut = useCut();
    if (cut) BeginShaderMode(cutSh);
    DrawBillboardPro(cam, *t, src, p, camUpFlat, (Vector2){ size * aspect, size }, (Vector2){ size * aspect / 2, size / 2 }, 0, c);
    if (cut) EndShaderMode();
    return 0;
}
// raylib 5.5 の OBJ 読み込みは 法線 (vn) が無いファイルで落ちる。その時は法線を足した写しを横に作って読む
// 法線の無かったモデルに、三角形ごとの向きから法線を作る (陰影が付くように)
static void flatNormals(Model *m) {
    for (int k = 0; k < m->meshCount; k++) {
        Mesh *me = &m->meshes[k];
        if (!me->vertices || !me->normals || me->vertexCount < 3) continue;
        int tris = me->indices ? me->triangleCount : me->vertexCount / 3;
        for (int t = 0; t < tris; t++) {
            int i0 = me->indices ? me->indices[t * 3] : t * 3, i1 = me->indices ? me->indices[t * 3 + 1] : t * 3 + 1, i2 = me->indices ? me->indices[t * 3 + 2] : t * 3 + 2;
            Vector3 a = { me->vertices[i0 * 3], me->vertices[i0 * 3 + 1], me->vertices[i0 * 3 + 2] };
            Vector3 b = { me->vertices[i1 * 3], me->vertices[i1 * 3 + 1], me->vertices[i1 * 3 + 2] };
            Vector3 c = { me->vertices[i2 * 3], me->vertices[i2 * 3 + 1], me->vertices[i2 * 3 + 2] };
            Vector3 n = Vector3Normalize(Vector3CrossProduct(Vector3Subtract(b, a), Vector3Subtract(c, a)));
            int ids[3] = { i0, i1, i2 };
            for (int q = 0; q < 3; q++) { me->normals[ids[q] * 3] = n.x; me->normals[ids[q] * 3 + 1] = n.y; me->normals[ids[q] * 3 + 2] = n.z; }
        }
        UpdateMeshBuffer(*me, 2, me->normals, me->vertexCount * 3 * sizeof(float), 0);   // 2 = 法線のバッファ
    }
}
static Model loadModelSafe(const char *full) {
    const char *ext = GetFileExtension(full);
    if (!ext || (strcmp(ext, ".obj") != 0 && strcmp(ext, ".OBJ") != 0)) return LoadModel(full);
    char *src = LoadFileText(full);
    if (!src) return LoadModel(full);
    bool hasVn = strstr(src, "\nvn ") != NULL || strncmp(src, "vn ", 3) == 0;
    if (hasVn) { UnloadFileText(src); return LoadModel(full); }
    size_t cap = strlen(src) * 2 + 64, n = 0;
    char *out = malloc(cap);
    n += snprintf(out + n, cap - n, "vn 0 1 0\n");
    const char *p = src;
    while (*p) {
        const char *e = strchr(p, '\n'); size_t len = e ? (size_t)(e - p) : strlen(p);
        if (len >= 2 && p[0] == 'f' && (p[1] == ' ' || p[1] == '\t')) {
            // 面の点ごとに 法線の番号 1 を付ける: "a" → "a//1"、"a/t" → "a/t/1"
            out[n++] = 'f';
            size_t i = 1;
            while (i < len) {
                while (i < len && (p[i] == ' ' || p[i] == '\t' || p[i] == '\r')) i++;
                if (i >= len) break;
                size_t st = i; int slashes = 0;
                while (i < len && p[i] != ' ' && p[i] != '\t' && p[i] != '\r') { if (p[i] == '/') slashes++; i++; }
                if (n + (i - st) + 8 > cap) { cap = cap * 2 + (i - st) + 8; out = realloc(out, cap); }
                out[n++] = ' ';
                memcpy(out + n, p + st, i - st); n += i - st;
                if (slashes == 0) { memcpy(out + n, "//1", 3); n += 3; }
                else if (slashes == 1) { memcpy(out + n, "/1", 2); n += 2; }
            }
            out[n++] = '\n';
        } else {
            if (n + len + 2 > cap) { cap = cap * 2 + len + 2; out = realloc(out, cap); }
            memcpy(out + n, p, len); n += len; out[n++] = '\n';
        }
        if (!e) break;
        p = e + 1;
    }
    out[n] = 0;
    UnloadFileText(src);
    char tmp[2200];
    snprintf(tmp, sizeof tmp, "%s/.hopla_tmp_%s", GetDirectoryPath(full), GetFileName(full));
    Model m;
    if (SaveFileText(tmp, out)) { m = LoadModel(tmp); remove(tmp); flatNormals(&m); }
    else m = LoadModel(full);
    free(out);
    return m;
}

// model(path, x, y, z [, scale [, yaw [, pitch [, roll [, color]]]]])  .obj / .glb / .gltf など
static int l_model(lua_State *l) {
    need3d(l, "model");
    const char *path = luaL_checkstring(l, 1);
    Model *m = NULL;
    for (int i = 0; i < modelCount; i++) if (strcmp(models[i].path, path) == 0) m = &models[i].m;
    if (!m) {
        const char *full = g_path(path);
        if (!FileExists(full)) luaL_error(l, T("3Dモデル \"%s\" が見つかりません (models フォルダに .obj / .glb / .gltf を入れて、その場所を書いてください)"), path);
        Model nm = loadModelSafe(full);
        if (nm.meshCount == 0) luaL_error(l, T("3Dモデル \"%s\" を読み込めません (.obj / .glb / .gltf を使ってください)"), path);
        if (modelCount == modelCap) { modelCap = modelCap ? modelCap * 2 : 8; models = realloc(models, sizeof(ModelEntry) * modelCap); }
        models[modelCount].path = strdup(path); models[modelCount].m = nm;
        m = &models[modelCount++].m;
    }
    Vector3 p = { num(l,2), num(l,3), num(l,4) };
    // 5 番目: 数 (縦・横・奥行きとも同じ) か {横, 縦, 奥行き} (モデルの向きのまま伸ばしてから回す)
    float sx = 1, sy = 1, sz = 1;
    if (lua_istable(l, 5)) {
        float *v[3] = { &sx, &sy, &sz }; const char *k[3] = { "x", "y", "z" };
        for (int i = 0; i < 3; i++) {
            lua_rawgeti(l, 5, i + 1);
            if (lua_isnil(l, -1)) { lua_pop(l, 1); lua_getfield(l, 5, k[i]); }
            if (!lua_isnil(l, -1)) {
                if (!lua_isnumber(l, -1)) luaL_error(l, T("model の 5 番目の表は {横, 縦, 奥行き} の数で書きます (例: {1, 4, 1})"));
                *v[i] = (float)lua_tonumber(l, -1);
            }
            lua_pop(l, 1);
        }
    } else sx = sy = sz = (float)luaL_optnumber(l, 5, 1);
    float yaw = (float)luaL_optnumber(l, 6, 0) * DEG2RAD, pitch = (float)luaL_optnumber(l, 7, 0) * DEG2RAD, roll = (float)luaL_optnumber(l, 8, 0) * DEG2RAD;
    Color c = g_color(l, 9, WHITE);
    // yaw は右回り (begin_3d と同じ向き)。大きさはモデルの向きのまま掛けてから回す (陰の向きは raylib が matNormal で直す)
    m->transform = MatrixMultiply(MatrixScale(sx, sy, sz), MatrixMultiply(MatrixMultiply(MatrixRotateZ(-roll), MatrixRotateX(pitch)), MatrixRotateY(-yaw)));
    float s = 1;
    if (useLit()) {
        Vector3 L = Vector3Normalize(LIGHT);
        Vector4 fc = ColorNormalize(fogColor);
        float fr[2] = { fogStart, fogOn ? fogEnd : fogStart };   // 霧なしは 終わり <= 始まり
        SetShaderValue(litSh, litLoc[0], &L, SHADER_UNIFORM_VEC3);
        SetShaderValue(litSh, litLoc[1], &camPos, SHADER_UNIFORM_VEC3);
        SetShaderValue(litSh, litLoc[2], &fc, SHADER_UNIFORM_VEC4);
        SetShaderValue(litSh, litLoc[3], fr, SHADER_UNIFORM_VEC2);
        float li[4] = { LIGHT_COL.x, LIGHT_COL.y, LIGHT_COL.z, (glowOn || flatOn) ? 2.0f : AMBIENT };
        SetShaderValue(litSh, litLoc[4], li, SHADER_UNIFORM_VEC4);
        for (int i = 0; i < m->materialCount; i++) m->materials[i].shader = litSh;
        DrawModel(*m, p, s, c);
    } else DrawModel(*m, p, s, fogAt(c, p));
    return 0;
}

// ---- 計算 (begin_3d の外でも使える) ----
// forward_3d(yaw, pitch) → dx, dy, dz (長さ1)
static int l_forward_3d(lua_State *l) {
    float yaw = (float)luaL_optnumber(l, 1, 0) * DEG2RAD, pitch = (float)luaL_optnumber(l, 2, 0) * DEG2RAD;
    lua_pushnumber(l, sinf(yaw) * cosf(pitch)); lua_pushnumber(l, sinf(pitch)); lua_pushnumber(l, -cosf(yaw) * cosf(pitch));
    return 3;
}
// angle_3d(x1, y1, z1, x2, y2, z2) → yaw, pitch (1 から 2 を向く角度。forward_3d と同じ向き)
static int l_angle_3d(lua_State *l) {
    needNums(l, 1, 6);
    float dx = num(l,4) - num(l,1), dy = num(l,5) - num(l,2), dz = num(l,6) - num(l,3);
    lua_pushnumber(l, atan2f(dx, -dz) * RAD2DEG);
    lua_pushnumber(l, atan2f(dy, sqrtf(dx * dx + dz * dz)) * RAD2DEG);
    return 2;
}
// distance_3d(x1, y1, z1, x2, y2, z2) → 距離
static int l_distance_3d(lua_State *l) {
    needNums(l, 1, 6);
    lua_pushnumber(l, Vector3Distance((Vector3){ num(l,1), num(l,2), num(l,3) }, (Vector3){ num(l,4), num(l,5), num(l,6) }));
    return 1;
}
// right_3d(yaw) → dx, dz (右の向き)
static int l_right_3d(lua_State *l) {
    float yaw = (float)luaL_optnumber(l, 1, 0) * DEG2RAD;
    lua_pushnumber(l, cosf(yaw)); lua_pushnumber(l, sinf(yaw));
    return 2;
}
static Ray rayArgs(lua_State *l) {
    needNums(l, 1, 6);
    return (Ray){ { num(l,1), num(l,2), num(l,3) }, Vector3Normalize((Vector3){ num(l,4), num(l,5), num(l,6) }) };
}
// ray_hit_cube(ox, oy, oz, dx, dy, dz, x, y, z, w, h, d) → 当たった距離 か nil
static int l_ray_hit_cube(lua_State *l) {
    Ray r = rayArgs(l);
    float x = num(l,7), y = num(l,8), z = num(l,9), w = num(l,10) / 2, h = num(l,11) / 2, d = num(l,12) / 2;
    RayCollision rc = GetRayCollisionBox(r, (BoundingBox){ { x - w, y - h, z - d }, { x + w, y + h, z + d } });
    if (rc.hit && rc.distance >= 0) lua_pushnumber(l, rc.distance); else lua_pushnil(l);
    return 1;
}
// ray_hit_sphere(ox, oy, oz, dx, dy, dz, x, y, z, r) → 当たった距離 か nil
static int l_ray_hit_sphere(lua_State *l) {
    needNums(l, 1, 10);
    Ray r = rayArgs(l);
    RayCollision rc = GetRayCollisionSphere(r, (Vector3){ num(l,7), num(l,8), num(l,9) }, num(l,10));
    if (rc.hit && rc.distance >= 0) lua_pushnumber(l, rc.distance); else lua_pushnil(l);
    return 1;
}
// hit_cube(x1,y1,z1,w1,h1,d1, x2,y2,z2,w2,h2,d2) → 重なっていれば true
static int l_hit_cube(lua_State *l) {
    float a[6], b[6];
    for (int i = 0; i < 6; i++) { a[i] = num(l, i + 1); b[i] = num(l, i + 7); }
    bool hit = true;
    for (int k = 0; k < 3; k++) if (fabsf(a[k] - b[k]) * 2 > a[k + 3] + b[k + 3]) hit = false;
    lua_pushboolean(l, hit);
    return 1;
}
// hit_sphere(x1,y1,z1,r1, x2,y2,z2,r2)
static int l_hit_sphere(lua_State *l) {
    needNums(l, 1, 8);
    Vector3 a = { num(l,1), num(l,2), num(l,3) }, b = { num(l,5), num(l,6), num(l,7) };
    float r = num(l,4) + num(l,8);
    lua_pushboolean(l, Vector3DistanceSqr(a, b) <= r * r);
    return 1;
}
// to_screen_3d(x, y, z) → 画面の x, y (カメラの後ろなら nil)。最後の begin_3d のカメラを使う
static int l_to_screen_3d(lua_State *l) {
    needNums(l, 1, 3);
    if (!haveLast) { lua_pushnil(l); return 1; }
    Vector3 p = { num(l,1), num(l,2), num(l,3) };
    Matrix m = MatrixMultiply(lastView, lastProj);
    float cx = m.m0 * p.x + m.m4 * p.y + m.m8 * p.z + m.m12;
    float cy = m.m1 * p.x + m.m5 * p.y + m.m9 * p.z + m.m13;
    float cw = m.m3 * p.x + m.m7 * p.y + m.m11 * p.z + m.m15;
    if (cw <= 0.0001f) { lua_pushnil(l); return 1; }
    int w = 0, h = 0; g_size(&w, &h);
    lua_pushnumber(l, (cx / cw * 0.5f + 0.5f) * w);
    lua_pushnumber(l, (0.5f - cy / cw * 0.5f) * h);
    return 2;
}

// glow_3d(true / false) : true のあとに描いた物は 光や向きで暗くならず、色そのままで描く (光る物・ネオン・空の飾り)
static int l_glow_3d(lua_State *l) { glowOn = lua_isnone(l, 1) || lua_toboolean(l, 1); return 0; }
// shadow_3d(x, z, size [, darkness [, y]]) : 地面に落ちる丸い影 (ふちはぼかす)。size は直径
static int l_shadow_3d(lua_State *l) {
    needNums(l, 1, 3);
    need3d(l, "shadow_3d");
    float x = num(l, 1), z = num(l, 2), r = num(l, 3) / 2;
    float k = (float)luaL_optnumber(l, 4, 0.5), y = (float)luaL_optnumber(l, 5, 0) + 0.02f;   // 少し浮かせて地面とちらつかない
    if (k < 0) k = 0; if (k > 1) k = 1;
    if (r <= 0) return 0;
    unsigned char a = (unsigned char)(k * 255);
    const int N = 24;
    rlBegin(RL_TRIANGLES);
    for (int i = 0; i < N; i++) {
        float a0 = 2 * PI * i / N, a1 = 2 * PI * (i + 1) / N;
        Vector3 c = { x, y, z };
        Vector3 i0 = { x + cosf(a0) * r * 0.6f, y, z + sinf(a0) * r * 0.6f }, i1 = { x + cosf(a1) * r * 0.6f, y, z + sinf(a1) * r * 0.6f };
        Vector3 o0 = { x + cosf(a0) * r, y, z + sinf(a0) * r }, o1 = { x + cosf(a1) * r, y, z + sinf(a1) * r };
        rlColor4ub(0, 0, 0, a); rlVertex3f(c.x, c.y, c.z); rlVertex3f(i1.x, i1.y, i1.z); rlVertex3f(i0.x, i0.y, i0.z);
        rlColor4ub(0, 0, 0, a); rlVertex3f(i0.x, i0.y, i0.z); rlVertex3f(i1.x, i1.y, i1.z);
        rlColor4ub(0, 0, 0, 0); rlVertex3f(o1.x, o1.y, o1.z);
        rlColor4ub(0, 0, 0, a); rlVertex3f(i0.x, i0.y, i0.z);
        rlColor4ub(0, 0, 0, 0); rlVertex3f(o1.x, o1.y, o1.z); rlVertex3f(o0.x, o0.y, o0.z);
    }
    rlEnd();
    return 0;
}

// 画面の点 (sx, sy) を通る 3D の線。最後の begin_3d のカメラを使う。
// ok なら o (始まり = 手前の面の点) と d (向き、長さ 1) を入れて true
static bool screenRay(float sx, float sy, Vector3 *o, Vector3 *d) {
    if (!haveLast) return false;
    int w = 0, h = 0; g_size(&w, &h);
    if (w <= 0 || h <= 0) return false;
    Matrix inv = MatrixInvert(MatrixMultiply(lastView, lastProj));
    float nx = sx / w * 2 - 1, ny = 1 - sy / h * 2;
    Vector3 pts[2];
    for (int i = 0; i < 2; i++) {
        float nz = i == 0 ? -1.0f : 1.0f;
        float x = inv.m0 * nx + inv.m4 * ny + inv.m8 * nz + inv.m12;
        float y = inv.m1 * nx + inv.m5 * ny + inv.m9 * nz + inv.m13;
        float z = inv.m2 * nx + inv.m6 * ny + inv.m10 * nz + inv.m14;
        float ww = inv.m3 * nx + inv.m7 * ny + inv.m11 * nz + inv.m15;
        if (fabsf(ww) < 1e-9f) return false;
        pts[i] = (Vector3){ x / ww, y / ww, z / ww };
    }
    Vector3 dir = Vector3Subtract(pts[1], pts[0]);
    if (Vector3Length(dir) < 1e-9f) return false;
    *o = pts[0]; *d = Vector3Normalize(dir);
    return true;
}
// ray_from_screen(sx, sy) → ox, oy, oz, dx, dy, dz (to_screen_3d の逆。ray_hit_cube などにそのまま渡せる)
static int l_ray_from_screen(lua_State *l) {
    needNums(l, 1, 2);
    Vector3 o, d;
    if (!screenRay(num(l, 1), num(l, 2), &o, &d)) { lua_pushnil(l); return 1; }
    lua_pushnumber(l, o.x); lua_pushnumber(l, o.y); lua_pushnumber(l, o.z);
    lua_pushnumber(l, d.x); lua_pushnumber(l, d.y); lua_pushnumber(l, d.z);
    return 6;
}
// ground_at(sx, sy [, height]) → x, z (画面の点の下にある 高さ height の地面。当たらなければ nil)
static int l_ground_at(lua_State *l) {
    needNums(l, 1, 2);
    float gy = lua_isnoneornil(l, 3) ? 0 : num(l, 3);
    Vector3 o, d;
    if (!screenRay(num(l, 1), num(l, 2), &o, &d) || fabsf(d.y) < 1e-6f) { lua_pushnil(l); return 1; }
    float t = (gy - o.y) / d.y;
    if (t < 0) { lua_pushnil(l); return 1; }
    lua_pushnumber(l, o.x + d.x * t); lua_pushnumber(l, o.z + d.z * t);
    return 2;
}

// ---- マウスで見回す ----
int three_touch_on = 0;
float three_touch_dx = 0, three_touch_dy = 0;
static int l_mouse_lock(lua_State *l) {
    // 指で遊んでいる時 (スマホ) は隠すマウスが無いので何もしない。ブラウザが「カーソルを表示するには…」と出していた
    if (lua_isnone(l, 1) || lua_toboolean(l, 1)) { if (!three_touch_on) DisableCursor(); } else EnableCursor();
    return 0;
}
static int l_mouse_move(lua_State *l) {
    // 窓の点の数 → ゲーム画面の点の数に直す。指の時は 画面ボタンの指を除いた指の動き (raylib のままだと指の間を飛ぶ)
    Vector2 d = three_touch_on ? (Vector2){ three_touch_dx, three_touch_dy } : GetMouseDelta();
    lua_pushnumber(l, d.x * three_mouse_scale); lua_pushnumber(l, d.y * three_mouse_scale);
    return 2;
}

void three_register(lua_State *l, Texture2D *(*tex)(lua_State *, const char *), Color (*color)(lua_State *, int, Color),
                    const char *(*path)(const char *), void (*size)(int *, int *)) {
    g_tex = tex; g_color = color; g_path = path; g_size = size;
    static const luaL_Reg fns[] = {
        { "begin_3d", l_begin_3d }, { "end_3d", l_end_3d },
        { "cube", l_cube }, { "cube_line", l_cube_line }, { "sphere", l_sphere }, { "cylinder", l_cylinder },
        { "plane", l_plane }, { "line_3d", l_line_3d }, { "triangle_3d", l_triangle_3d },
        { "billboard", l_billboard }, { "model", l_model },
        { "forward_3d", l_forward_3d }, { "right_3d", l_right_3d }, { "angle_3d", l_angle_3d }, { "distance_3d", l_distance_3d },
        { "ray_hit_cube", l_ray_hit_cube }, { "ray_hit_sphere", l_ray_hit_sphere },
        { "hit_cube", l_hit_cube }, { "hit_sphere", l_hit_sphere }, { "to_screen_3d", l_to_screen_3d },
        { "ray_from_screen", l_ray_from_screen }, { "ground_at", l_ground_at },
        { "glow_3d", l_glow_3d }, { "shadow_3d", l_shadow_3d },
        { "mouse_lock", l_mouse_lock }, { "mouse_move", l_mouse_move },
        { NULL, NULL } };
    for (const luaL_Reg *f = fns; f->name; f++) lua_register(l, f->name, f->func);
}
