// 2D 物理 (Box2D v3.1)。prelude.lua の「物理」から __ph_* を呼んで使う。
// 画面の点 (px) と Box2D のメートルは PPM で変える。y は下向きのまま (重力は +y)。
// 角度は 度 で受け渡す (raylib の rotation と同じ向き = 時計回りが +)。
#include <stdlib.h>
#include <string.h>
#include <math.h>
#include "lua.h"
#include "lauxlib.h"
#include "box2d/box2d.h"
#include "physics.h"

#define PPM 50.0f            // 50 px = 1 m
#define STEP (1.0f / 60.0f)  // いつも同じ間隔で進める (結果がぶれない)
#define SUBSTEPS 4
#define DEG (180.0f / B2_PI)

static b2WorldId world;
static int hasWorld = 0;
static b2BodyId ground;   // 「画面にくぎ付け」用の見えない体 (形なし)
static float acc = 0;
static float gravX = 0, gravY = 980;

// 体の番号 (Lua に渡すのは 1 から の番号)
static b2BodyId *bodies = NULL;
static int nBodies = 0, capBodies = 0;
static int *freeList = NULL, nFree = 0, capFree = 0;
// つなぎ (hinge / rope)
static b2JointId *joints = NULL;
static int nJoints = 0, capJoints = 0;

// その回の ぶつかり始め (a, b, 速さ, 法線)
typedef struct { int a, b; float speed, nx, ny; } Hit;
static Hit *hits = NULL;
static int nHits = 0, capHits = 0;

static b2Vec2 toM(float x, float y) { return (b2Vec2){ x / PPM, y / PPM }; }

// Lua から来た数を確かめる。nan / inf や とても大きな数を Box2D に渡すと
// 中の確認 (assert) で落ちる (Illegal instruction) ので、ここで止めるか 範囲に収める
#define LIM_POS 1.0e6f   // 位置・長さ (px) : 2万 m
#define LIM_SIZE 2.0e5f  // 大きさ (px)
#define LIM_ANY 1.0e7f   // 速さ・力・角度など
static float clampf(float v, float lo, float hi) { return v < lo ? lo : v > hi ? hi : v; }
static float fnum(lua_State *l, int i, float lim) {
    lua_Number v = luaL_checknumber(l, i);
    if (!isfinite(v)) luaL_argerror(l, i, "number expected, got nan or inf");
    return clampf((float)v, -lim, lim);
}
static float foptnum(lua_State *l, int i, lua_Number d, float lim) {
    return lua_isnoneornil(l, i) ? (float)d : fnum(l, i, lim);
}
static b2Vec2 argM(lua_State *l, int i) { return toM(fnum(l, i, LIM_POS), fnum(l, i + 1, LIM_POS)); }
// 角度 (度) は 1 周の中に収めてから
static float argAng(lua_State *l, int i) { return fmodf(foptnum(l, i, 0, LIM_ANY), 360.0f) / DEG; }

static void ensureWorld(void) {
    if (hasWorld) return;
    b2WorldDef wd = b2DefaultWorldDef();
    wd.gravity = toM(gravX, gravY);
    world = b2CreateWorld(&wd);
    hasWorld = 1;
    b2BodyDef gd = b2DefaultBodyDef();
    gd.userData = (void *)(intptr_t)0;
    ground = b2CreateBody(world, &gd);
    acc = 0;
}

void physics_reset(void) {
    if (hasWorld) { b2DestroyWorld(world); hasWorld = 0; }
    nBodies = 0; nFree = 0; nJoints = 0; nHits = 0; acc = 0;
    gravX = 0; gravY = 980;
}

static int bodySlot(b2BodyId id) { return (int)(intptr_t)b2Body_GetUserData(id); }

static b2BodyId *getBody(lua_State *l, int i) {
    int h = (int)luaL_checkinteger(l, i);
    if (!hasWorld || h < 1 || h > nBodies || !b2Body_IsValid(bodies[h - 1])) return NULL;
    return &bodies[h - 1];
}

// 番号が 0 か nil なら 画面 (見えない動かない体)
static b2BodyId *getBodyOrGround(lua_State *l, int i) {
    if (lua_isnoneornil(l, i) || (lua_isinteger(l, i) && lua_tointeger(l, i) == 0)) { ensureWorld(); return &ground; }
    return getBody(l, i);
}

static int newSlot(void) {
    if (nFree > 0) return freeList[--nFree];
    if (nBodies == capBodies) {
        capBodies = capBodies ? capBodies * 2 : 256;
        bodies = realloc(bodies, sizeof(b2BodyId) * capBodies);
    }
    return ++nBodies;
}

// __ph_gravity(x, y)
static int l_gravity(lua_State *l) {
    gravX = fnum(l, 1, LIM_ANY); gravY = fnum(l, 2, LIM_ANY);
    if (hasWorld) b2World_SetGravity(world, toM(gravX, gravY));
    return 0;
}

// __ph_add(kind, shape, cx, cy, w, h, angle, density, friction, bounce, fixed, gscale, bullet, sensor, damping) -> 番号
static int l_add(lua_State *l) {
    const char *kind = luaL_checkstring(l, 1);
    const char *shape = luaL_checkstring(l, 2);
    float cx = fnum(l, 3, LIM_POS), cy = fnum(l, 4, LIM_POS);
    float w = fnum(l, 5, LIM_SIZE), h = fnum(l, 6, LIM_SIZE);
    float ang = argAng(l, 7);
    ensureWorld();
    b2BodyDef bd = b2DefaultBodyDef();
    bd.type = strcmp(kind, "static") == 0 ? b2_staticBody : strcmp(kind, "kinematic") == 0 ? b2_kinematicBody : b2_dynamicBody;
    bd.position = toM(cx, cy);
    bd.rotation = b2MakeRot(ang);
    bd.fixedRotation = lua_toboolean(l, 11);
    bd.gravityScale = foptnum(l, 12, 1, 1000);
    bd.isBullet = lua_toboolean(l, 13);
    bd.linearDamping = clampf(foptnum(l, 15, 0, 1000), 0, 1000);
    bd.angularDamping = bd.linearDamping > 0 ? bd.linearDamping : 0.05f;
    int slot = newSlot();
    bd.userData = (void *)(intptr_t)slot;
    b2BodyId b = b2CreateBody(world, &bd);
    bodies[slot - 1] = b;

    b2ShapeDef sd = b2DefaultShapeDef();
    sd.density = clampf(foptnum(l, 8, 1, 1.0e6f), 0, 1.0e6f);
    sd.material.friction = clampf(foptnum(l, 9, 0.6, 1000), 0, 1000);
    sd.material.restitution = clampf(foptnum(l, 10, 0, 1000), 0, 1000);
    sd.isSensor = lua_toboolean(l, 14);
    sd.enableSensorEvents = true;
    sd.enableContactEvents = true;
    if (w < 1) w = 1;
    if (h < 1) h = 1;
    if (strcmp(shape, "circle") == 0) {
        b2Circle c = { { 0, 0 }, (w < h ? w : h) / 2 / PPM };
        b2CreateCircleShape(b, &sd, &c);
    } else {
        // 角を少しだけ丸める (積んだ箱が引っかかりにくい)
        float r = fminf(w, h) * 0.04f / PPM;
        if (r > 0.02f) r = 0.02f;
        b2Polygon p = b2MakeRoundedBox(w / 2 / PPM - r, h / 2 / PPM - r, r);
        b2CreatePolygonShape(b, &sd, &p);
    }
    lua_pushinteger(l, slot);
    return 1;
}

static int l_remove(lua_State *l) {
    int h = (int)luaL_checkinteger(l, 1);
    if (!hasWorld || h < 1 || h > nBodies || !b2Body_IsValid(bodies[h - 1])) return 0;
    b2DestroyBody(bodies[h - 1]);
    bodies[h - 1] = b2_nullBodyId;
    if (nFree == capFree) { capFree = capFree ? capFree * 2 : 256; freeList = realloc(freeList, sizeof(int) * capFree); }
    freeList[nFree++] = h;
    return 0;
}

static void addHit(int a, int b, float speed, b2Vec2 n) {
    if (nHits == capHits) { capHits = capHits ? capHits * 2 : 64; hits = realloc(hits, sizeof(Hit) * capHits); }
    hits[nHits++] = (Hit){ a, b, speed, n.x, n.y };
}

// __ph_step(dt): 前の回から たまった時間ぶん 1/60 秒ずつ進める (1フレームで最大 4 回)
static int l_step(lua_State *l) {
    float dt = (float)luaL_checknumber(l, 1);
    nHits = 0;
    if (!hasWorld) return 0;
    if (dt > 0.1f) dt = 0.1f;
    acc += dt;
    int n = 0;
    while (acc >= STEP * 0.999f && n < 4) {
        b2World_Step(world, STEP, SUBSTEPS);
        acc -= STEP; n++;
        b2ContactEvents ce = b2World_GetContactEvents(world);
        for (int i = 0; i < ce.beginCount; i++) {
            b2ContactBeginTouchEvent *e = &ce.beginEvents[i];
            if (!b2Shape_IsValid(e->shapeIdA) || !b2Shape_IsValid(e->shapeIdB)) continue;
            float sp = 0;
            for (int k = 0; k < e->manifold.pointCount; k++) sp = fmaxf(sp, -e->manifold.points[k].normalVelocity);
            addHit(bodySlot(b2Shape_GetBody(e->shapeIdA)), bodySlot(b2Shape_GetBody(e->shapeIdB)), sp * PPM, e->manifold.normal);
        }
        b2SensorEvents se = b2World_GetSensorEvents(world);
        for (int i = 0; i < se.beginCount; i++) {
            b2SensorBeginTouchEvent *e = &se.beginEvents[i];
            if (!b2Shape_IsValid(e->sensorShapeId) || !b2Shape_IsValid(e->visitorShapeId)) continue;
            addHit(bodySlot(b2Shape_GetBody(e->sensorShapeId)), bodySlot(b2Shape_GetBody(e->visitorShapeId)), 0, (b2Vec2){ 0, 0 });
        }
    }
    if (acc > STEP) acc = 0;   // 重すぎて追いつかない時は 置いていく (ゆっくりになるが固まらない)
    lua_pushinteger(l, n);
    return 1;
}

// __ph_hits() -> { a, b, speed, nx, ny, a, b, ... }
static int l_hits(lua_State *l) {
    lua_createtable(l, nHits * 5, 0);
    for (int i = 0; i < nHits; i++) {
        lua_pushinteger(l, hits[i].a); lua_rawseti(l, -2, i * 5 + 1);
        lua_pushinteger(l, hits[i].b); lua_rawseti(l, -2, i * 5 + 2);
        lua_pushnumber(l, hits[i].speed); lua_rawseti(l, -2, i * 5 + 3);
        lua_pushnumber(l, hits[i].nx); lua_rawseti(l, -2, i * 5 + 4);
        lua_pushnumber(l, hits[i].ny); lua_rawseti(l, -2, i * 5 + 5);
    }
    return 1;
}

// __ph_get(h) -> cx, cy, 角度(度)
static int l_get(lua_State *l) {
    b2BodyId *b = getBody(l, 1);
    if (!b) return 0;
    b2Vec2 p = b2Body_GetPosition(*b);
    lua_pushnumber(l, p.x * PPM);
    lua_pushnumber(l, p.y * PPM);
    lua_pushnumber(l, b2Rot_GetAngle(b2Body_GetRotation(*b)) * DEG);
    return 3;
}

// __ph_set(h, cx, cy, 角度) : その場所へ 移す (速さはそのまま)
static int l_set(lua_State *l) {
    b2BodyId *b = getBody(l, 1);
    if (!b) return 0;
    b2Body_SetTransform(*b, argM(l, 2), b2MakeRot(argAng(l, 4)));
    b2Body_SetAwake(*b, true);
    return 0;
}

static int l_getvel(lua_State *l) {
    b2BodyId *b = getBody(l, 1);
    if (!b) { lua_pushnumber(l, 0); lua_pushnumber(l, 0); lua_pushnumber(l, 0); return 3; }
    b2Vec2 v = b2Body_GetLinearVelocity(*b);
    lua_pushnumber(l, v.x * PPM); lua_pushnumber(l, v.y * PPM);
    lua_pushnumber(l, b2Body_GetAngularVelocity(*b) * DEG);
    return 3;
}

static int l_setvel(lua_State *l) {
    b2BodyId *b = getBody(l, 1);
    if (!b) return 0;
    if (!lua_isnil(l, 2) || !lua_isnil(l, 3)) {
        b2Vec2 v = b2Body_GetLinearVelocity(*b);
        if (!lua_isnil(l, 2)) v.x = fnum(l, 2, LIM_ANY) / PPM;
        if (!lua_isnil(l, 3)) v.y = fnum(l, 3, LIM_ANY) / PPM;
        b2Body_SetLinearVelocity(*b, v);
    }
    if (!lua_isnoneornil(l, 4)) b2Body_SetAngularVelocity(*b, fnum(l, 4, LIM_ANY) / DEG);
    b2Body_SetAwake(*b, true);
    return 0;
}

// __ph_push(h, x, y, kind) kind: 0=力の勢い(impulse, 重さで割った速さが変わる) 1=力(force)
static int l_push(lua_State *l) {
    b2BodyId *b = getBody(l, 1);
    if (!b) return 0;
    b2Vec2 v = toM(fnum(l, 2, LIM_ANY), fnum(l, 3, LIM_ANY));
    float m = b2Body_GetMass(*b);
    if (m <= 0) return 0;
    // 使う人には「重さ 1 の物を この速さだけ速くする」くらいの分かりやすい数にする
    v.x *= m; v.y *= m;
    if (luaL_optinteger(l, 4, 0) == 1) b2Body_ApplyForceToCenter(*b, v, true);
    else b2Body_ApplyLinearImpulseToCenter(*b, v, true);
    return 0;
}

static int l_mass(lua_State *l) {
    b2BodyId *b = getBody(l, 1);
    lua_pushnumber(l, b ? b2Body_GetMass(*b) : 0);
    return 1;
}

// __ph_ground(h) : 足の下 (y が大きい側) に何か触れているか
static int l_ground(lua_State *l) {
    b2BodyId *b = getBody(l, 1);
    if (!b) { lua_pushboolean(l, 0); return 1; }
    b2ContactData cd[16];
    int n = b2Body_GetContactData(*b, cd, 16);
    int me = bodySlot(*b);
    for (int i = 0; i < n; i++) {
        if (cd[i].manifold.pointCount == 0) continue;
        if (b2Shape_IsSensor(cd[i].shapeIdA) || b2Shape_IsSensor(cd[i].shapeIdB)) continue;
        float ny = cd[i].manifold.normal.y;   // A から B へ
        int iAmA = bodySlot(b2Shape_GetBody(cd[i].shapeIdA)) == me;
        if ((iAmA && ny > 0.5f) || (!iAmA && ny < -0.5f)) { lua_pushboolean(l, 1); return 1; }
    }
    lua_pushboolean(l, 0);
    return 1;
}

static int newJointSlot(b2JointId j) {
    if (nJoints == capJoints) { capJoints = capJoints ? capJoints * 2 : 64; joints = realloc(joints, sizeof(b2JointId) * capJoints); }
    joints[nJoints++] = j;
    return nJoints;
}

// __ph_hinge(a, b, x, y, motor_speed(度/秒 か nil), motor_power) : x, y の点で 2つをくぎで止める (回る)
static int l_hinge(lua_State *l) {
    b2BodyId *a = getBody(l, 1), *b = getBodyOrGround(l, 2);
    if (!a || !b) return 0;
    b2Vec2 p = argM(l, 3);
    b2RevoluteJointDef jd = b2DefaultRevoluteJointDef();
    jd.bodyIdA = *a; jd.bodyIdB = *b;
    jd.localAnchorA = b2Body_GetLocalPoint(*a, p);
    jd.localAnchorB = b2Body_GetLocalPoint(*b, p);
    if (!lua_isnoneornil(l, 5)) {
        jd.enableMotor = true;
        jd.motorSpeed = fnum(l, 5, LIM_ANY) / DEG;
        jd.maxMotorTorque = clampf(foptnum(l, 6, 1000, LIM_ANY), 0, LIM_ANY);
    }
    lua_pushinteger(l, newJointSlot(b2CreateRevoluteJoint(world, &jd)));
    return 1;
}

// __ph_rope(a, b, 長さ, ばね(0〜), bx, by) : 2つの真ん中どうしを ひもでつなぐ
//   b が 0 なら 画面の点 (bx, by) につなぐ
static int l_rope(lua_State *l) {
    b2BodyId *a = getBody(l, 1), *b = getBodyOrGround(l, 2);
    if (!a || !b) return 0;
    b2DistanceJointDef jd = b2DefaultDistanceJointDef();
    jd.bodyIdA = *a; jd.bodyIdB = *b;
    b2Vec2 pa = b2Body_GetPosition(*a), pb = b2Body_GetPosition(*b);
    if (b == &ground) {
        pb = toM(foptnum(l, 5, 0, LIM_POS), foptnum(l, 6, 0, LIM_POS));
        jd.localAnchorB = pb;
    }
    float len = lua_isnoneornil(l, 3) ? b2Distance(pa, pb) : fnum(l, 3, LIM_POS) / PPM;
    if (len < 0.01f) len = 0.01f;
    jd.length = len;
    float spring = clampf(foptnum(l, 4, 0, 1000), 0, 1000);
    if (spring > 0) {
        // ばね: 長さは変わるが 元にもどろうとする
        jd.enableSpring = true; jd.hertz = spring; jd.dampingRatio = 0.3f;
    } else {
        // ひも: 長さより遠くへは行かないが、近づくのは自由
        jd.enableSpring = true; jd.hertz = 0;
        jd.enableLimit = true; jd.minLength = 0; jd.maxLength = len;
    }
    jd.collideConnected = true;
    lua_pushinteger(l, newJointSlot(b2CreateDistanceJoint(world, &jd)));
    return 1;
}

static int l_unjoin(lua_State *l) {
    int j = (int)luaL_checkinteger(l, 1);
    if (!hasWorld || j < 1 || j > nJoints || !b2Joint_IsValid(joints[j - 1])) return 0;
    b2Joint_WakeBodies(joints[j - 1]);
    b2DestroyJoint(joints[j - 1]);
    return 0;
}

// __ph_ray(x1, y1, x2, y2) -> 番号, x, y, nx, ny (当たらなければ何も返さない)
static int l_ray(lua_State *l) {
    if (!hasWorld) return 0;
    b2Vec2 a = argM(l, 1);
    b2Vec2 b = argM(l, 3);
    b2RayResult r = b2World_CastRayClosest(world, a, b2Sub(b, a), b2DefaultQueryFilter());
    if (!r.hit) return 0;
    lua_pushinteger(l, bodySlot(b2Shape_GetBody(r.shapeId)));
    lua_pushnumber(l, r.point.x * PPM); lua_pushnumber(l, r.point.y * PPM);
    lua_pushnumber(l, r.normal.x); lua_pushnumber(l, r.normal.y);
    return 5;
}

// __ph_at(x, y) -> その点にある体の番号 (無ければ nil)
typedef struct { b2Vec2 p; int found; } AtCtx;
static bool atFn(b2ShapeId s, void *ctx) {
    AtCtx *c = ctx;
    if (b2Shape_TestPoint(s, c->p)) { c->found = bodySlot(b2Shape_GetBody(s)); return false; }
    return true;
}
static int l_at(lua_State *l) {
    if (!hasWorld) return 0;
    AtCtx c = { argM(l, 1), 0 };
    b2AABB box = { { c.p.x - 0.001f, c.p.y - 0.001f }, { c.p.x + 0.001f, c.p.y + 0.001f } };
    b2World_OverlapAABB(world, box, b2DefaultQueryFilter(), atFn, &c);
    if (!c.found) return 0;
    lua_pushinteger(l, c.found);
    return 1;
}

// __ph_explode(x, y, 半径, 強さ)
static int l_explode(lua_State *l) {
    if (!hasWorld) return 0;
    b2ExplosionDef ed = b2DefaultExplosionDef();
    ed.position = argM(l, 1);
    ed.radius = clampf(foptnum(l, 3, 150, LIM_POS), 0, LIM_POS) / PPM;
    ed.falloff = ed.radius * 0.5f;
    ed.impulsePerLength = foptnum(l, 4, 10, LIM_ANY);
    b2World_Explode(world, &ed);
    return 0;
}

// シーンを切りかえた時: 体は全部消すが 重力はそのまま
static int l_reset(lua_State *l) {
    (void)l;
    float gx = gravX, gy = gravY;
    physics_reset();
    gravX = gx; gravY = gy;
    return 0;
}

static int l_count(lua_State *l) {
    lua_pushinteger(l, hasWorld ? b2World_GetAwakeBodyCount(world) : 0);
    return 1;
}

void physics_register(lua_State *l) {
    static const luaL_Reg fns[] = {
        { "__ph_gravity", l_gravity }, { "__ph_add", l_add }, { "__ph_remove", l_remove },
        { "__ph_step", l_step }, { "__ph_hits", l_hits }, { "__ph_get", l_get }, { "__ph_set", l_set },
        { "__ph_getvel", l_getvel }, { "__ph_setvel", l_setvel }, { "__ph_push", l_push }, { "__ph_mass", l_mass },
        { "__ph_ground", l_ground }, { "__ph_hinge", l_hinge }, { "__ph_rope", l_rope }, { "__ph_unjoin", l_unjoin },
        { "__ph_ray", l_ray }, { "__ph_at", l_at }, { "__ph_explode", l_explode }, { "__ph_awake", l_count }, { "__ph_reset", l_reset },
        { NULL, NULL } };
    for (const luaL_Reg *f = fns; f->name; f++) lua_register(l, f->name, f->func);
}
