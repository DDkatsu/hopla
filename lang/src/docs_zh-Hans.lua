  help = {
    start = [==[
# 欢迎使用 Hopla
Hopla 是一个能轻松制作 2D 游戏的游戏引擎。把图片和方块放进场景，再写几行脚本让它们动起来，就是一个能玩的游戏了。
# 5 分钟做一个游戏
- 在项目列表中输入名称并点击「创建」。会生成一个带有玩家和金币的示例。
- 点击上方的「▶ 运行游戏」（F5）即可试玩。用方向键移动玩家去拿金币吧。
- 在左侧「对象」中选择玩家，再点击右侧检查器中的「打开」，就能看到它的脚本。
- 把 speed = 300 改成 600 并保存（Ctrl+S），正在运行的游戏会立刻变快。
! 每次保存脚本，正在运行的游戏都会自动重新开始。改一点、保存、看效果，这就是诀窍。
# 接下来试试
- 用「＋方块」「＋圆形」「＋文字」添加更多对象
- 把图片（png / jpg）拖到窗口中导入，再从下方的「素材」放到场景里
- 给对象挂上新脚本，在 update(dt) 中写下它的动作
- 在「命令列表」中查找可用的命令。示例可以复制后直接使用
- 在启动画面按“玩示例游戏”，可以玩用 Hopla 做的 8 个游戏，并阅读里面的脚本
- 从头到尾做一个游戏：教程“做你的第一个游戏”(docs/TUTORIAL.en.md)。成品在 sample-code/coin-catch
]==],
    screen = [==[
# 编辑器界面
## 上方工具栏
- 保存・撤销・重做：更改也会自动保存
- ▶ 运行游戏（F5）：保存后启动游戏
- 导出：生成可以分享给别人的版本（exe 和素材）
- 选项：更改语言、界面大小、文字大小等
- 帮助（F1）：就是这个窗口
## 左侧：场景和对象
- 场景是游戏中的「画面」（标题画面、第 1 关等）。游戏从带 ★ 的场景开始
- 对象是放在场景中的东西（方块、圆形、文字、图片）。列表中越靠上的对象显示得越靠前
## 中间：场景视图
- 点击选择，拖动移动，拖动四角的小方块改变大小
- 滚轮缩放，右键拖动（或按住空格拖动）移动视图
- 青色边框就是游戏画面显示的范围
## 右侧：检查器
- 修改所选对象的名称、位置、大小、颜色等。数字栏也可以左右拖动来修改
- 没有选择对象时，显示游戏名称、画面大小等项目设置
## 下方：素材
- 图片、声音和脚本的列表。把文件拖到窗口中即可导入
]==],
    script = [==[
# 什么是脚本
脚本是描述对象如何运动的小程序。Hopla 使用 Lua 语言。给对象挂上脚本后，脚本中的 self 就是这个对象。
# 三个函数
> function start()
>   -- 场景开始时只运行一次
> end
>
> function update(dt)
>   -- 每帧运行（大约每秒 60 次）。dt 是距上一帧的秒数
>   self.x = self.x + 100 * dt   -- 每秒向右移动 100
> end
>
> function draw()
>   -- 每帧绘制时运行（可以不写）
> end
# 变量
变量是存放值的盒子。加上 local 后，只能在这个脚本中使用。
> local speed = 300
> local name = "Hop"
> local alive = true
# 如果……就……（if）
> if key("right") then
>   self.x = self.x + speed * dt
> elseif key("left") then
>   self.x = self.x - speed * dt
> else
>   -- 两个键都没按
> end
! 比较时要用 ==（两个等号）。= 的意思是「放进去」，在 if 中使用会出错。
# 重复（for）
> for i = 1, 5 do
>   spawn("Star", i * 100, 50)
> end
# 创建函数
> local function jump()
>   self.vy = -500
> end
# 表（列表）
> local items = { "key", "map" }
> table.insert(items, "coin")
> print(#items)   -- 3
# 使用其他对象
> local coin = find("Coin")
> if coin and hit(self, coin) then
>   remove(coin)
> end
! find 找不到时会返回 nil。像 if coin and ... 这样先确认是否找到，就能避免错误。
]==],
    motion = [==[
# 平滑移动（tween）
用 tween 可以让数值“花几秒、用什么方式”变化。位置、大小、旋转、透明度，只要是数字都能动。
> tween(self, { x = 500, y = 200 }, 0.5)   -- 0.5 秒移到 (500, 200)
> tween(self, { scale = 1.5, rotation = 90 }, 0.3, "back")
> tween(self, { alpha = 0 }, 1, "in", function()
>   remove(self)   -- 消失后删除
> end)
! 动作方式："linear"（匀速）"in"（越来越快）"out"（越来越慢，平时用这个）"inout" "back"（稍微冲过头再回来）"elastic"（弹簧）"bounce"（弹跳）
## 等一会儿再执行
> after(1, function() print("过了 1 秒") end)
> every(0.5, function() spawn("Star", random(0, 800), 0) end)
## 改变外观的值
- self.scale：大小倍率（1 为正常），以中心为基准放大
- self.alpha：透明度（0 看不见，1 为正常）
- self.z：叠放顺序，越大越靠前
- self.shadow = true 加阴影，self.border = "black" 加边框（方块和图片）
- 文字用 self.outline = "black" 描边
# 画面效果
## 整个画面的效果
> screen_effect("crt")        -- 老电视风格
> screen_effect("pixel", 2)   -- 第 2 个值是强度
> screen_effect("none")       -- 关闭
! 可用："crt" "pixel" "vignette"（四周变暗）"bloom"（亮处发光）"wave"（摇晃）"rgb"（色差）"gray"（黑白）"sepia"（怀旧褐色）"invert"（反色）"blur"（模糊）"dither"（点阵减色）"green4"（四色绿）"onebit"（黑白两色）"vhs"（录像带）"grain"（颗粒）"glitch"（画面故障）"hurt"（受伤变红）"night"（夜晚）"ink"（描线）
## 动态背景
> background_effect("swirl", "#1B7A93", "#0B2F45", 0.6)
! 可用："swirl"（漩涡）"waves"（波浪）"dots"（圆点）"stripes"（条纹）"gradient"（渐变）"stars"（流动的星空）"fog"（雾）"grid"（延伸到地平线的网格）"checker"（棋盘格）。可以选两种颜色和速度
## 增加手感
> shake(10, 0.3)                  -- 震动画面（强度, 秒）
> flash("white", 0.2)             -- 画面闪一下
> float_text("+10", self.x, self.y, "yellow")   -- 向上飘的文字
> bounce(self)                    -- 弹一下
> fade_out(0.5, function() change_scene("stage2") end)
## 自己写着色器（进阶）
在项目里建 shaders 文件夹并放入 .fs 文件，就能用 screen_effect("shaders/my.fs") 调用。只要写一个叫 effect 的函数即可。
> vec4 effect(vec4 color, vec2 uv) {
>   return vec4(1.0 - color.rgb, color.a);   // 反转颜色
> }
! 可用的值：time（秒）resolution（画面大小）strength（强度）。用于 background_effect 时还能用 color1 color2
]==],
    cards = [==[
# 制作卡牌游戏
卡牌游戏常用的“排列手牌”“点击选择”“拖动移动”“洗牌”都已备好。也打开示例 card-demo 看看吧。
## 用鼠标操作
在脚本里写下面的函数，用鼠标操作该物体时就会被调用。
> function on_click()          -- 点击（按下后不移动就松开）
>   self.selected = not self.selected
> end
>
> function on_mouse_enter()    -- 鼠标移到上面
>   tween(self, { scale = 1.1 }, 0.1)
> end
>
> function on_mouse_exit()     -- 鼠标离开
>   tween(self, { scale = 1 }, 0.1)
> end
物体重叠时，只有最前面的（z 较大的）会响应。
## 拖动
在检查器中勾选“可用鼠标拖动”，或设置 self.draggable = true。
> function on_drop(other)      -- 放下时。other 是下面的物体（没有则为 nil）
>   if other and other.name == "Slot" then
>     tween(self, { x = other.x, y = other.y }, 0.2)
>   end
> end
## 排列手牌
> arrange_hand(hand, width() / 2, 500, 90, 4)
传入中心 x、y、卡牌间距和倾斜度，就会平滑地排成扇形。selected = true 的卡牌会稍微抬起。排成一行用 arrange_row，排成网格用 arrange_grid。
## 制作牌堆
> local deck = {}
> for n = 1, 10 do table.insert(deck, n) end
> shuffle(deck)                    -- 洗牌
> local top = table.remove(deck)   -- 抽一张
> local card = spawn("Card", 0, 0) -- 复制样板卡牌
> card.number = top
! 在场景里放一张样板卡牌并取消勾选“显示”，再用 spawn 复制，会很方便
## 请其他物体帮忙
> send("Dealer", "play")   -- 调用 Dealer 脚本里的 play()
卡牌的脚本需要通知负责推进游戏的脚本时使用。
]==],
    genre = [==[
# 按类型的效果
这里整理了各种类型游戏中常用的效果。只要组合起来，就能做出那种味道。在示例 fx-demo 中，按 1〜5 键可以切换查看。
## 粒子
> particles(self.x, self.y, "explosion")    -- 爆炸
> particles(x, y, "confetti")               -- 彩纸
> particles(x, y, "magic", "#7FD8FF", 40)   -- 也可以指定颜色和数量
! 种类："explosion"（爆炸）"sparks"（火花）"smoke"（烟）"dust"（尘土）"confetti"（彩纸）"hit"（命中）"magic"（魔法闪光）"fire"（火焰）"bubbles"（气泡）"hearts"（爱心）
想持续发出时用 emitter。
> local fire = emitter(self, "fire", 30)   -- 每秒 30 个
> fire:stop()                              -- 停止
## 动作：打击感
> impact(x, y)           -- 一次性做出 震动 + 顿帧 + 火花
> hit_flash(enemy)       -- 让敌人瞬间闪白
> hit_stop(0.08)         -- 让游戏停顿一瞬间
> blink(self, 1)         -- 闪烁 1 秒（受伤后的无敌时间）
> dissolve(enemy, 0.8)   -- 像溶化一样消失
> shockwave(x, y, 300)   -- 波纹般的冲击波
## 射击
> background_effect("stars", "white", "#05060F", 2)   -- 流动的星空
> self.trail = true                                    -- 加上残影
> screen_effect("bloom")                               -- 让明亮的子弹发光
## 恐怖・探索
> darkness(0.9)              -- 让画面变暗（0 恢复）
> self.light = 200           -- 只有这个物体周围是亮的
> self.light_flicker = true  -- 像火一样摇曳
> light(x, y, 150)           -- 照亮某处（在 update 或 draw 里每次调用）
> screen_effect("grain")     -- 胶片颗粒
! 光的半径也可以在检查器里设置。分数和按钮勾选「作为 UI 显示在最前」就不会变暗
## RPG・治愈系
> weather("snow")           -- 雪。"rain"（雨）"petals"（花瓣）"leaves"（落叶），"none" 停止
> screen_effect("night")    -- 夜晚的蓝色
> screen_effect("sepia")    -- 用于回忆场景
> background_effect("fog")  -- 雾
## 复古
> screen_effect("dither")   -- 减色并点阵化
> screen_effect("green4")   -- 四色绿，像老式掌机
> screen_effect("onebit")   -- 黑白两色
> screen_effect("vhs")      -- 录像带风格
> background_effect("grid", "#FF4FD8", "#2A0A4A")   -- 80 年代风格的地平线网格
! 全屏效果一次只能有一个。调用 screen_effect 会替换之前的效果
]==],
    game = [==[
# 动作・RPG 的骨架
做完一整款动作游戏或 RPG 所需的 4 个工具。示例 platformer 全都用到了。
## 瓦片地图
一个字符就是一格。地图可以写在脚本里，也可以写在文本文件里（例如 maps/stage1.txt）。
> local map = tilemap{
>   tile = 32,                                -- 一格的大小
>   file = "maps/stage1.txt",                 -- 或 map = { "....", "####" }
>   tiles = {
>     ["#"] = "images/ground.png",            -- 图片
>     ["="] = "#8B5A2B",                      -- 颜色
>     ["%"] = { image = "images/tiles.png", frame = 2, frame_w = 16, frame_h = 16 },
>   },
>   solid = "#=%",                            -- 会撞到的字符
> }
! 用 map:replace("o", ".") 可以把地图里的记号变成位置列表。放金币或敌人时很方便。
## 一边碰撞一边移动 (move)
move 会在 solid 的格子和 solid = true 的对象处停下。
> vy = vy + 2000 * dt                       -- 重力
> local hx, hy = move(self, vx * dt, vy * dt)
> if hy then vy = 0 end
> if self.on_ground and key_pressed("space") then vy = -800 end
! self.on_ground 表示「站在地面上」。用来判断能不能跳。
## 逐帧动画
依次显示几张图片，或者把一张图片切成同样大小的帧来用。
> animate(self, { "images/walk1.png", "images/walk2.png" }, 8)
> self.frame_w, self.frame_h = 16, 16       -- 一帧的大小
> animate(self, { 1, 2, 3, 4 }, 10)         -- 从左上往右数 1, 2, 3...
! 在 update 里每次都调用也没关系。同一个动画不会从头开始。
## 镜头
> camera_follow(self, 0.85)                 -- 跟随（0 立刻跟上，越接近 1 越慢）
> camera_limit(map)                         -- 不显示地图外面
> camera.zoom = 2                           -- 放大 2 倍
ui = true 的对象和在 draw_ui 中画的东西，不受镜头影响，固定显示在画面上。用于分数和按钮。
## 存档
关掉游戏也会保留。保存位置是「文档/Hopla/saves/游戏名.lua」。
> local best = load_save("best", 0)         -- 没有就是 0
> if score > best then save("best", score) end
> delete_save()                             -- 全部删除
! 能保存的是 数字・文字・true/false・表。
## 语言 (用外语也能玩)
在游戏文件夹里建 lang/en.lua 等文件，写上「原文 = 译文」。文字用 tr 包起来。
> -- lang/en.lua
> return { ["はじめる"] = "Start", ["スコア {1}"] = "Score {1}" }
> text(tr("はじめる"), 100, 100, 32)
> text(tr("スコア {1}", score), 10, 10, 24)   -- {1} 处放入 score
> if language_button(20, 20) then return end  -- 按下切换到下一种语言
! 开始时用系统语言，没有就用英语，再没有就用原文的语言。选择的语言会保存。文字对象不写 tr 也会翻译。
]==],
    physics = [==[
# 2D 物理
下落、碰撞、弹跳、滚动、堆叠，都由引擎来计算。示例 physics 用到了全部功能。
## 用法
只要给对象写上 body。也可以在检查器的「物理」里选择。
- body = "dynamic" : 会动的物体。受重力下落，碰撞时会弹开或滚动（箱子・球・玩家）
- body = "static" : 不动的物体。用于地面・墙・平台
- body = "kinematic" : 由脚本改变 x, y 的物体。会带着站在上面的东西一起移动（移动平台・电梯）
> { name = "Ball", type = "circle", x = 300, y = 0, w = 40, h = 40, body = "dynamic", bounce = 0.7 }
! 圆（type = "circle"）按圆形碰撞，其他按方形碰撞。写 shape = "circle" 可以让图片也按圆形碰撞。
! 瓦片地图中 solid 的格子会自动成为不动的墙。
## 属性
- bounce : 弹性（0〜1）
- friction : 摩擦（0 很滑，一般 0.6）
- density : 重量（一般 1）
- fixed_rotation = true : 不旋转（适合玩家）
- gravity_scale : 重力的影响（0 会漂浮，-1 往上掉）
- bullet = true : 非常快的子弹（不会穿过薄墙）
- sensor = true : 不碰撞、可以穿过，但能知道进入了（终点・尖刺・道具）
- damping : 空气阻力
## 推动・移动
> push(self, 0, -600)        -- 向上推一下（跳跃）
> force(self, 1500, 0)       -- 每帧调用就会一直推（火箭・风）
> set_velocity(self, 300, nil)  -- 设定速度（nil 的方向保持不变）
> local vx, vy = get_velocity(self)
> set_spin(self, 360)        -- 旋转（每秒多少度）
> explode(x, y, 200, 12)     -- 把周围炸飞
! 直接改写 x, y 会瞬间移动到那里（速度保持不变）。
! self.on_ground 可以知道脚下是否碰到东西。
## 碰撞时
> function on_hit(other, info)
>   if other.name == "Enemy" then hp = hp - 1 end
>   if info.speed > 300 then sound("sounds/hit.wav") end
> end
! on_hit 写在对象的脚本里。other 是碰到的对象（瓦片地图时是那张地图），info.speed 是碰撞速度。main.lua 里可以写 on_hit(a, b, info)。
## 连接
> hinge(self, nil, cx, cy, 90, 5000)    -- 钉在画面上，用马达旋转
> hinge(wheel, car, wheel.x + 20, wheel.y + 20)  -- 把轮子装到车上
> rope(self, { x = 640, y = 40 })       -- 从一个点吊下来（钟摆）
> rope(a, b, 80)  /  rope(a, b, nil, 4)  -- 绳子 / 弹簧
! hinge 和 rope 会返回「连接」。用 unjoin(连接) 可以解开。
## 查询
> local o, hx, hy = physics_ray(x1, y1, x2, y2)  -- 线上第一个碰到的物体
> local o = physics_at(mouse_world())            -- 该点上的物体
> physics_gravity(0, 0)                          -- 无重力（一般是 0, 980）
! 大小的参考是 50 像素 = 1 米。非常小（小于 5 像素）或非常大的物体，动作容易变得奇怪。
]==],
    three = [==[
# 3D・第一人称视角
可以制作用自己的眼睛看 3D 世界的游戏，比如赛车、FPS、飞行射击。示例 race3d・fps3d・flight3d 全部用到了。
## 绘制 3D
在 draw 里用 begin_3d 和 end_3d 夹住的部分就是 3D 世界。y 朝上，1 大约是 1 米。形状的 x, y, z 是中心。
> function draw()
>   begin_3d{ x = px, y = 1.6, z = pz, yaw = yaw, pitch = pitch,
>             sky = { "#4A90D9", "#D8ECF7", "#6E9E54" }, fog = { "#D8ECF7", 40, 300 } }
>   plane(0, 0, 0, 200, 200, "#6EAA4E", "#66A048", 10)
>   cube(0, 1, -10, 2, 2, 2, "#0092B8")
>   sphere(4, 1, -12, 1, "red")
>   billboard("images/enemy.png", -4, 1, -12, 2)
>   end_3d()
> end
! 镜头用 yaw (左右朝向。0 朝前，增大向右)、pitch (上下)、roll (倾斜) 决定。也可以用 look_x, look_y, look_z 指定看的位置。
! sky 是天空颜色 {上, 地平线, 地面}，fog 是雾 {颜色, 开始距离, 结束距离}。远处融入雾中会显得更广，运行也更轻快。
## 形状一览
- cube(x, y, z, w, h, d, color, yaw) / cube_line(...)
- sphere(x, y, z, r, color)
- cylinder(x, y, z, r, h, color, top_r)
- plane(x, y, z, w, d, color, color2, tile)
- triangle_3d(x1, y1, z1, x2, y2, z2, x3, y3, z3, color)
- line_3d(...) / billboard(path, x, y, z, size) / model("models/car.obj", x, y, z, scale, yaw, pitch, roll)
! cylinder 的 top_r 为 0 时是圆锥 (树叶)。plane 写上 color2 和 tile 是棋盘格。billboard 是始终面向你的图片 (敌人、树)。model 绘制 models 文件夹里的 .obj / .glb / .gltf。
## 前进・环视
> local dx, dy, dz = forward_3d(yaw, pitch)
> x, z = x + dx * speed * dt, z + dz * speed * dt
> local rx, rz = right_3d(yaw)
> if mouse_pressed("left") then mouse_lock(true) end
> local mx, my = mouse_move()
> yaw = yaw + mx * 0.12
! mouse_lock(true) 隐藏鼠标即可环视。mouse_lock(false) 恢复。让 Esc 键也能恢复会更友好。
## 碰撞判定
> local d = ray_hit_sphere(x, 1.6, z, dx, dy, dz, ex, ey, ez, 1)
> local w = ray_hit_cube(x, 1.6, z, dx, dy, dz, wx, wy, wz, 4, 3, 4)
> if d and (not w or d < w) then score = score + 100 end
> if hit_sphere(bx, by, bz, 0.5, ex, ey, ez, 2) then boom() end
> local sx, sy = to_screen_3d(ex, ey, ez)
! 以 ray_hit_ 开头的命令返回直线 (子弹或视线) 碰到的距离 (没碰到则 nil)。分数和准星画在 draw_ui 里就会显示在 3D 上面。
## 点击・光照・演出
> local x, z = ground_at(mouse_x(), mouse_y(), 0)
> local ox, oy, oz, dx, dy, dz = ray_from_screen(mouse_x(), mouse_y())
! ray_from_screen 和 ground_at 是 to_screen_3d 的反向，从画面点求出 3D 位置（点击选择、走过去）。
> begin_3d{ x = 0, y = 6, z = 10, pitch = -30, light = { -1, 0.4, 0.2 }, ambient = 0.3, light_color = "#FFB080" }
> shadow_3d(px, pz, 1.2, 0.5)
> particles_3d(ex, ey, ez, "explosion")
> float_text_3d("+100", ex, ey + 1, ez, "yellow")
! light 是光照来的方向，ambient 是暗面的亮度。glow_3d(true) 之后会作为发光物按原色绘制。cube 也可以用 pitch 和 roll 倾斜。
> begin_3d{ x = 20, y = 20, z = 20, look_x = 0, look_y = 0, look_z = 0, ortho = 38, flat = true, outline = 3 }
! ortho 为平行投影（适合俯视解谜和模拟，远处物体不会变小）。flat 不加光照阴影、按原色填充，outline 在物体边缘和方块棱角画同样粗细的线。
## 2D 形状
- triangle(x1, y1, x2, y2, x3, y3, color) / polygon({x1, y1, x2, y2, ...}, color)
- image_part(path, sx, sy, sw, sh, x, y, w, h, color)
! polygon 也能填充凹形 (坡道、机体)。image_part 把图片的一部分拉伸成任意大小 (射线投射的墙等)。
]==],
    online = [==[
# 在线对战
进入同一个“房间”的玩家之间可以互相发送数据。示例 online 用到了全部功能。
## 原理
游戏之间不直接连接，而是通过“中继服务器”通信。服务器给进入房间的人分配编号 (1P、2P...)，并把收到的数据转发给同一房间的其他人。
! 只想试试的话，在自己的电脑上运行 node server/relay.js，然后启动两次游戏。放到网上的方法见 server/README.md。
## 进入房间
> net_join("lobby")   -- 进入名为 lobby 的房间
! 服务器地址写在 project.lua 的 online_server 里 (例: online_server = "wss://hopla-relay.你的名字.workers.dev")。也可以直接传入: net_join("lobby", "ws://...")。
! 房间按游戏标题分开，不会和其他游戏的玩家混在一起。一个房间最多 16 人。
## 发送与接收
> net_send({ kind = "pos", x = self.x, y = self.y })   -- 发给所有人
> net_send({ kind = "hit" }, 2)                         -- 只发给 2P
> function on_net_message(from, data)
>   if data.kind == "pos" then ... end
> end
! 能发送的是 数字、文字、true/false、表。对象和函数不能发送，请改成 x、y 等数值再发。
! 每帧都发太多了。位置的话每秒 10〜20 次就够了。每帧向收到的位置靠近一点，看起来就很流畅。
## 玩家进出
- on_net_connect(id) : 自己进入了房间。id 是自己的编号
- on_net_join(id) : 有人来了 (进入时已在房间里的人也会各调用一次)
- on_net_leave(id) : 有人离开了
- on_net_error(why) : 连不上或断开了 ("full" 表示满员)
## 查询
> net_status()   -- "offline" / "connecting" / "online" / "full" / "error"
> net_id()       -- 自己的编号
> net_players()  -- 房间里所有人的编号 (包括自己)
> net_is_host()  -- 自己的编号是否最小
! 像敌人、球这种“由一个人移动再发给大家”的东西，交给 net_is_host() 为 true 的人处理就不会错位。
! 中继服务器只是原样转发数据，没有防作弊机制。不适合涉及奖品或金钱的游戏。
! 用 json_encode(表) 和 json_decode(文字) 可以在表和 JSON 文字之间转换。
]==],
    api = [==[
# 命令列表
这些是脚本中可以使用的命令。可以用上方的搜索框查找。点击示例右上角的「复制」即可直接粘贴。在脚本编辑器中，把光标放在命令上按 F1 会打开这里。
! 颜色可以写成 "red"、"#ff8800" 或 {255, 128, 0}。可用的颜色名：white black red green blue yellow orange purple pink gray skyblue brown
! 按键名称："left" "right" "up" "down" "space" "enter" "escape" "shift" "ctrl" "a"～"z" "0"～"9" "f1"～"f12" "alt" "tab" "backspace" "delete" "home" "end" "pageup" "pagedown"、小键盘 "kp0"～"kp9"、符号 "-" "," "." "/" 等
]==],
    errors = [==[
# 错误的修复方法
出错了也没关系。Hopla 会显示哪个文件的第几行发生了什么，以及如何修复。这里汇总了常见的错误。
! 点击错误提示中的「打开脚本修改」，那一行会显示为红色。修改并保存后，游戏会自动重新开始。
]==],
    keys = [==[
# 快捷键
## 编辑器
- Ctrl+S：保存
- Ctrl+Z / Ctrl+Y：撤销 / 重做
- Ctrl+D：复制所选对象
- Ctrl+C / Ctrl+X / Ctrl+V：复制 / 剪切 / 粘贴所选对象（也可以粘贴到其他场景）
- 双击对象（画面或列表中均可）/ 点击列表中的 { }：打开它的脚本
- 数字栏也可以填写算式（例：1280/2、100+32、(720-64)*0.5）
- Delete：删除所选对象
- 方向键：将所选对象移动一格（按住 Shift 则每次移动 1）
- 按住 Alt 拖动：不吸附网格
- 按住 Shift 拖动四角：保持比例
- 滚轮：缩放 / 右键拖动、中键拖动、空格+拖动：移动视图
- F5：运行游戏 / F1：帮助
## 脚本编辑器
- Ctrl+S：保存 / Ctrl+Z：撤销 / Ctrl+Y：重做 / Ctrl+C：复制行 / Ctrl+X：剪切行 / Ctrl+/：注释或取消注释 / Ctrl+V：粘贴
- Shift+方向键 / Shift+Home、End / Shift+点击：选择文字（Ctrl+A 全选）。选中后 Ctrl+C / Ctrl+X 复制或剪切，输入文字或 Delete 替换或删除，Tab / Shift+Tab 整体缩进或取消缩进，Ctrl+/ 整体注释。Esc 取消选择
- Ctrl+← / Ctrl+→：按单词移动（同时按 Shift 则选择）/ 双击：选择单词 / Ctrl+Backspace：删除前一个单词
- Alt+↑ / Alt+↓：将当前行（或所选行）上移或下移 / Ctrl+D：复制当前行（或所选行）
- PageUp / PageDown：向上或向下移动一屏 / Ctrl+Home / Ctrl+End：跳到文件开头或末尾（同时按 Shift 可选择）
- Ctrl+F：查找（输入即搜索 / Enter 或 F3：下一个 / Shift+Enter：上一个 / Esc：关闭）
- Ctrl+H：替换（上面是查找内容，下面是替换内容。Tab 切换输入框 / Enter：替换一处并前往下一处 / Ctrl+Enter 或“全部”：全部替换。可按 Ctrl+Z 撤销）
- Ctrl+G：跳转到行（输入行号后按 Enter）
- Tab 或 Enter：确定输入提示 / ↑↓：选择提示 / Esc：关闭提示
- 在 find(" / image(" / sound(" / change_scene(" / find_group(" 中，会提示对象、图片、声音、场景和组的名称
- F1：打开光标处命令的说明
- Ctrl + 滚轮、Ctrl + / Ctrl -：改变文字大小
## 游戏运行时
- F5：从头重新开始
- Esc：停止游戏（在编辑器中运行时）
]==],
    faq = [==[
# 遇到问题时
## 出现“Windows 已保护你的电脑”，无法启动
- Hopla 和导出的游戏没有付费的数字签名，所以第一次打开时 Windows 可能会阻止
- 在蓝色画面上点“更多信息”，就会出现“仍要运行”按钮，点它即可。第二次以后不会再出现
- 如果没有“仍要运行”，请右键 zip →“属性”→ 勾选下方的“解除锁定”→ 确定，然后重新解压
## 游戏画面是黑的 / 什么都不显示
- 检查对象是否在青色边框（游戏画面）之外
- 检查检查器中的「显示」是否勾选，不透明度是否为 0
## 图片不显示
- 把图片放进 images 文件夹，写成 "images/名称.png"。大小写也要一致
## 按键后不动
- 检查脚本是否挂在对象上（检查器中的「脚本」）
- 检查是否在 update 中修改了 self.x 等。像 speed * dt 这样乘上 dt，在任何电脑上速度都一样
## 文字显示成「?」或方块
- 电脑上可能没有该语言的字体。把名为 font.ttf 的字体放进项目文件夹，游戏中的文字就会使用它
## 像素字体发虚 / 想让标题用别的字体
- font.ttf 是像素字体时，在 project.lua 写 font_pixel = 32（一个字高几个点）。大小为 32、64、96…（它的倍数）时会清晰放大、不发虚。字体里没有的字（如日文）会用平滑的字绘制
- 其他字体放进 fonts 等文件夹，作为 text 的第 7 个参数传入，如 "fonts/Tile.ttf"。场景里的文字对象，可以在检查器的“字体”中选择（场景文件里会写成 font = "fonts/Tile.ttf"）
- 如果 fonts/Tile.ttf 也是像素字体，按文件写：font_pixel = { ["font.ttf"] = 32, ["fonts/Tile.ttf"] = 16 }
- 用明朝体等平滑字体画大标题时线条模糊，可写 font_base = { ["fonts/Mincho.otf"] = 160 }（生成字形图像的大小，16〜256，通常是 48）。不会变成像素，保持平滑但更清晰
## 编辑器的文字或界面太小 / 太大
- 可以在「选项」的「界面大小」和「文字大小」中调整
## 想把做好的游戏给别人
- 点击「导出」→「电脑用」，export 文件夹中会生成 exe 和素材。把整个文件夹（压缩成 zip）发给对方即可
- 导出的游戏启动时会先显示约 2 秒的 Hopla 图标和“Made with Hopla”画面（点击、按键或触摸可跳过；在编辑器里按 F5 时不会出现）
- 游戏图标（Android 主屏幕、浏览器标签页、电脑版窗口）在不选择时是 Hopla 图标。在右侧“项目设置”的“图标”中选择 images 里的图片，或把图片拖到“导出”画面的图标框里即可更换（与 project.lua 的 icon = "images/my_icon.png" 相同；512×512 等正方形图片效果最好）
## 想让别人在手机上玩
- 点击「导出」→「手机・浏览器用」，export 文件夹中会生成「名称-web」文件夹和「名称-web.zip」
- 双击该文件夹里的 index.html，就能在电脑浏览器里试玩
- 把 zip 作为 HTML 游戏上传到 itch.io 等游戏发布网站，再用手机打开那个页面即可。屏幕按钮（◀ ▶ A B）触摸后会出现
! 手机上的点按会被当作鼠标左键，所以 on_click 和 mouse_pressed() 可以直接使用
- 使用两根以上手指时（左手移动、右手跳跃等），touch_count() 是手指数，touch_x(i)・touch_y(i) 是位置，touch_id(i) 是手指编号（抬起前不变），touch_pressed(i) 表示刚开始触摸，touch_released(编号) 表示已抬起
## 与 Python 或 JavaScript 的写法不同
- “不等于”写作 ~=，“且・或・非”写作 and・or・not（不能用 != && || !）
- if a then … elseif b then … else … end（不是 elif 或 { }，而是 then 和 end）。计数用 for i = 1, 10 do … end
- 表（列表）写作 { 1, 2, 3 }，从第 1 个开始数。长度是 #list，添加用 table.insert(list, v)
- 连接文字用 ..（"分数: " .. score）。没有 x += 1，要写 x = x + 1
- “什么都没有”是 nil，真・假是 true・false（不能用 null・None・True）。对象里的自己是 self
- 不用等待（sleep），改用 after(1, function() … end)；重复用 every(1, function() … end)
## 想找回删掉或覆盖的东西
- 如果「撤销」(Ctrl+Z) 无法恢复，请查看 文档/Hopla/rescue 文件夹。里面保留了删除的场景、拖入时被覆盖的图片和声音、Claude (MCP) 修改前的文件，以及无法保存时的内容
- 文件名开头是项目名。把要找回的文件复制回项目文件夹中的原位置
]==],
    about = [==[
# 关于 Hopla
Hopla 是一个轻量的游戏引擎，目标是让初学者也能轻松制作 2D 游戏。可以免费使用（MIT 许可证）。
- 内部：raylib（绘图、声音、输入）、Lua 5.4（脚本）和 Box2D（2D 物理）
- 你做的游戏可以自由分发。随游戏一起分发的 THIRD_PARTY_LICENSES.txt 中写有所用组件的许可证
## 想修改或添加翻译时
在 hopla.exe 所在的文件夹中新建 lang 文件夹，放入语言文件（例如 en.lua），就会使用其中的翻译。放入新语言的文件，选项中的语言列表就会增加该语言。
]==],
  },
  api = {
    ["tilemap"] = "用字符写的地图来创建瓦片地图。一个字符就是一格。tiles 决定每个字符的图片或颜色，solid 决定会撞到的字符。地图写在 map 里，或写在 file 指定的文本文件里。",
    ["map:find"] = "返回地图中该字符所在位置的列表 (x, y, col, row)。replace 会把找到的位置换成新字符。用来放金币或敌人。",
    ["map:get"] = "按列和行（从 1 开始）读取或修改字符。at(x, y) 返回世界位置上的字符，cell(x, y) 把位置换成列和行。",
    ["move"] = "一边在墙上停下一边移动对象。会停下的是 solid 字符的格子和 solid = true 的对象。返回值是「横向是否撞到」「纵向是否撞到」。",
    ["self.on_ground"] = "move 之后，如果站在地面上，on_ground 就是 true。设为 solid = true 的对象，对用 move 移动的东西来说就是墙或地面。",
    ["is_solid_at"] = "如果该位置是墙（solid 的格子或 solid = true 的对象）就返回 true。可以让敌人在悬崖或墙边转向。",
    ["animate"] = "开始逐帧动画。传入图片列表，或帧编号列表（先设定 frame_w 和 frame_h）。fps 是每秒几帧。loop 为 false 时只播放一次，结束后调用 done。",
    ["stop_animate"] = "停止动画，保持当前的帧。",
    ["self.frame"] = "把一张图片按 frame_w × frame_h 切开时，显示第几帧（从左上往右 1, 2, 3...）。",
    ["camera"] = "镜头。x, y 是显示在画面中央的位置，zoom 是大小，rotation 是旋转（度）。什么都不设定就不会动。",
    ["camera_follow"] = "镜头跟随对象。smooth 为 0 立刻跟上，越接近 1 跟得越慢。传入 nil 就停止。",
    ["camera_limit"] = "让镜头不显示这个范围以外的地方。传入瓦片地图就用地图的大小。",
    ["camera_reset"] = "把镜头恢复原样（也会取消跟随、范围和缩放）。",
    ["to_world"] = "在画面位置和游戏世界位置之间转换。mouse_world() 是鼠标指着的世界位置。移动镜头时使用。",
    ["draw_ui"] = "每帧调用，用来在画面上绘制不受镜头影响的东西。画分数、体力等要固定在画面上的东西。",
    ["save"] = "保存值。关掉游戏也会保留。能保存数字・文字・true/false・表。保存在 文档/Hopla/saves。",
    ["load_save"] = "读取保存的值。还没保存时返回 default。",
    ["delete_save"] = "删除保存的值。省略名字就全部删除。has_save 在已保存时返回 true。",
    ["tr"] = "把文字翻译成当前语言后返回。lang/<语言>.lua 里没有译文时返回原文（缺少的会在日志里提示一次）。{1} {2} 处放入后面的值。",
    ["language"] = "返回当前游戏语言（\"ja\" \"en\" 等）。set_language 切换（会保存），next_language 切到下一种。",
    ["languages"] = "返回可选语言的列表（原文语言和 lang/ 里的语言）。language_name 返回 \"English\" 这样的名字。",
    ["language_button"] = "画一个切换语言的按钮。按下后切到下一种语言并返回 true，这次点击就不要再做别的操作。",
    ["system_language"] = "返回系统（浏览器、手机）的显示语言（\"ja\" \"en-US\" 等）。一般用 language。",
    ["start"] = "场景开始时调用一次。用来设定初始位置和数值。",
    ["update"] = "每帧调用（约每秒 60 次）。dt 是距上一帧的秒数。动作写在这里。",
    ["draw"] = "每帧在绘制对象之后调用。想自己画图或写字（比如分数）时使用。",
    ["self"] = "挂载此脚本的对象本身。可以像 self.x 这样读取或修改值。",
    ["self.x"] = "对象左上角的位置。x 向右增大，y 向下增大。",
    ["self.w"] = "对象的宽度和高度。",
    ["self.visible"] = "设为 false 后对象不可见（hit 碰撞仍然有效）。",
    ["self.color"] = "颜色，可写成 \"red\"、\"#ff8800\" 或 {255, 128, 0}。对图片来说是色调。",
    ["self.rotation"] = "旋转角度（度）。可用于方块和图片。",
    ["self.text"] = "文字对象的内容和大小。",
    ["self.image"] = "图片对象的图片文件，以及是否左右翻转。",
    ["self.name"] = "对象的名称。用 find 查找时使用。",
    ["clear"] = "用一种颜色填满画面。",
    ["rect"] = "绘制方块。rotation（度）可以省略。",
    ["rect_line"] = "绘制方块的边框。",
    ["circle"] = "绘制圆形。x, y 是圆心。",
    ["circle_line"] = "绘制圆形的边框。",
    ["ellipse"] = "绘制椭圆。x, y 是中心，rx 是横向半径，ry 是纵向半径。可用来画影子等。",
    ["ellipse_line"] = "绘制椭圆的边框。",
    ["line"] = "绘制线条。",
    ["text"] = "绘制文字。size 和 color 可以省略。传入第 6 个颜色可以描边。 第 7 个参数传入字体文件，就用该字体绘制（例：text(\"神社\", 110, 130, 192, \"yellow\", nil, \"fonts/Tile.ttf\")）。",
    ["text_width"] = "返回文字绘制后的宽度。居中对齐时很有用。 第 3 个参数传入字体文件，就按该字体计算宽度。",
    ["image"] = "绘制图片。x, y 是左上角。scale 为 -1 时左右翻转。",
    ["image_frame"] = "把一张图片按 frame_w × frame_h 切成格子，只绘制从左上开始横向数的第 frame 格 (从1开始)。scale 为 -1 时左右翻转。",
    ["triangle"] = "绘制填充的三角形。点的顺序可以是任意方向。",
    ["triangle_line"] = "绘制三角形的边框。",
    ["polygon"] = "把点表 {x1, y1, x2, y2, ...} 连起来的形状填充绘制。梯形和凹形也可以。",
    ["polygon_line"] = "绘制点表连成的形状的边框。",
    ["image_part"] = "把图片的一部分 (sx, sy, sw, sh) 拉伸到任意方框 (x, y, w, h) 绘制。w 为负数时左右翻转。",
    ["body"] = "让对象按物理运动。\"dynamic\" 会下落和碰撞，\"static\" 是不动的地面或墙，\"kinematic\" 是由脚本移动的平台。",
    ["bounce"] = "物理属性：bounce（弹性 0〜1）、friction（摩擦）、density（重量）、shape（\"box\" / \"circle\"）、fixed_rotation（不旋转）、gravity_scale（重力影响）、bullet（快速子弹）、sensor（穿过但能知道碰到）、damping（空气阻力）。",
    ["on_hit"] = "两个物理对象开始接触时调用。other 是对方（瓦片地图时是地图），info.speed 是碰撞速度，info.nx, info.ny 是对方的方向。",
    ["push"] = "向那个方向推一下物理对象。速度增加 x, y（跳跃・发射）。",
    ["force"] = "朝那个方向持续推物理对象。每帧调用（火箭・风・奔跑）。",
    ["set_velocity"] = "设定物理对象的速度（每秒移动的像素）。传入 nil 的方向不改变。",
    ["get_velocity"] = "返回物理对象的速度 vx, vy 和旋转速度（度/秒）。",
    ["set_spin"] = "设定物理对象旋转的速度（每秒多少度）。",
    ["physics_gravity"] = "设定重力。一般是 0, 980。0, 0 为无重力，也可以朝横向。",
    ["hinge"] = "在点 (x, y) 把两个物体钉在一起，可以旋转。b 为 nil 时钉在画面上。写 motor_speed（度/秒）会用马达旋转。返回连接。",
    ["rope"] = "用绳子连接两个物体。b 传 { x = , y = } 时从该点吊下。写 spring（1〜10）会变成弹簧。返回连接。",
    ["unjoin"] = "解开用 hinge 或 rope 做的连接。",
    ["explode"] = "从那个位置把周围的物理对象炸飞。radius 是范围，power 是强度。",
    ["physics_ray"] = "从点1 向点2 拉一条线，返回第一个碰到的物理对象和碰到的位置 x, y。没有则返回 nil。",
    ["physics_at"] = "返回该点上的物理对象。没有则返回 nil。",
    ["net_join"] = "进入在线房间，和房间名相同的玩家连接。省略 server 时使用 project.lua 的 online_server。",
    ["net_leave"] = "离开房间并断开连接。",
    ["net_send"] = "向同一房间的人发送数据 (数字、文字、true/false、表)。to 写编号时只发给那个人。",
    ["on_net_message"] = "收到其他人的数据时调用。from 是发送者的编号，data 是收到的数据。",
    ["on_net_connect"] = "进入房间时调用。id 是自己的编号。",
    ["on_net_join"] = "有人进入房间时调用。自己进入时，已在房间里的人也会各调用一次。",
    ["on_net_leave"] = "有人离开房间时调用。",
    ["on_net_error"] = "连不上或断开时调用。why 为 \"full\" 表示满员。",
    ["net_status"] = "返回 \"offline\"、\"connecting\"、\"online\"、\"full\"、\"error\" 之一。",
    ["net_id"] = "返回自己在房间里的编号 (按进入顺序 1、2、3...)。进入前是 nil。",
    ["net_players"] = "按从小到大返回房间里所有人的编号，包括自己。",
    ["net_is_host"] = "自己的编号在房间里最小时为 true。用于移动敌人等只需一个人做的处理。",
    ["json_encode"] = "把表变成 JSON 文字。json_decode 相反，无法读取时返回 nil。",
    ["begin_3d"] = "从这里开始绘制 3D 世界。x, y, z 是镜头位置，yaw 是左右朝向 (0 朝前，增大向右)，pitch 是上下，roll 是倾斜 (度)。sky 是天空颜色 {上, 地平线, 地面}，fog 是雾 {颜色, 开始距离, 结束距离}，fov 是视野宽度，far 是可见距离。 light 是光照来的方向 {x, y, z}（太阳所在方向），ambient 是背光面的亮度（0～1，通常 0.58），light_color 是光的颜色。可用于夜晚或朝霞。 ortho = 38 为平行投影（远处物体大小不变，数值为画面纵向容纳的米数）。flat = true 不加光照阴影、按原色填充，outline = 3 在物体边缘和方块棱角画同样粗细（画面像素）的线（颜色 outline_color，默认 \"#161616\"）。 写上 look_x、look_y、look_z 时，不用 yaw、pitch，而是朝向那个点。near 是开始能看到的距离（默认 0.1）。调大后近处的物体会被切掉，但有时能减少远处地面的闪烁。",
    ["end_3d"] = "结束绘制 3D 世界。与 begin_3d 成对使用。",
    ["cube"] = "绘制方块。x, y, z 是中心，w, h, d 是宽、高、深。yaw 可以水平旋转。每个面亮度不同，看起来更立体。 pitch 让它前后倾斜，roll 让它左右倾斜（屋顶斜面、倒下的动作）。旋转顺序与 model 相同。",
    ["cube_line"] = "绘制方块的边框。",
    ["sphere"] = "绘制球。x, y, z 是中心。",
    ["cylinder"] = "绘制圆柱。x, y, z 是中心，h 是高度。top_r (上半径) 为 0 时是圆锥。",
    ["plane"] = "在高度 y 绘制平面 (地面、地板、天花板、水面)。写上 color2 和 tile 会变成棋盘格，更容易感受到速度。",
    ["triangle_3d"] = "绘制 3D 三角形。可用来做道路、山地、机体等自由形状。",
    ["line_3d"] = "绘制 3D 线。适合子弹轨迹。",
    ["billboard"] = "绘制始终面向镜头的图片 (敌人、树、道具等)。size 是高度。用 frame, frame_w, frame_h 可只用一格。",
    ["model"] = "绘制 3D 模型文件 (.obj / .glb / .gltf)。放在 models 文件夹里使用。scale 是大小，yaw・pitch・roll 是朝向 (度)。 scale 写成 {1, 4, 1} 这样的表，可以分别拉伸横、竖、纵深（先按模型自己的方向拉伸再旋转，所以旋转后粗细不变）。",
    ["forward_3d"] = "以 dx, dy, dz 返回 yaw 和 pitch 朝向的“前方” (长度 1)。用于前进和射击方向。",
    ["right_3d"] = "以 rx, rz 返回 yaw 朝向的“右方”。用于横向移动。",
    ["angle_3d"] = "返回从位置1看向位置2的 yaw 和 pitch (度)。用于让敌人转向玩家或追踪导弹。",
    ["distance_3d"] = "返回两个位置之间的距离。",
    ["ray_hit_cube"] = "从 (ox, oy, oz) 向 (dx, dy, dz) 拉一条直线，返回碰到方块的距离。没碰到则返回 nil。用于子弹和视线判定。",
    ["ray_hit_sphere"] = "返回直线碰到球的距离。没碰到则返回 nil。用于 FPS 的子弹判定。",
    ["hit_cube"] = "两个方块 (中心与宽、高、深) 重叠时返回 true。",
    ["hit_sphere"] = "两个球重叠时返回 true。",
    ["to_screen_3d"] = "以 sx, sy 返回 3D 位置在画面上的位置 (在镜头后方则为 nil)。使用最后一次 begin_3d 的镜头，所以在 draw_ui 中使用。",
    ["ray_from_screen"] = "返回穿过画面点 (sx, sy) 的 3D 直线：ox, oy, oz（起点）和 dx, dy, dz（方向，长度 1）。是 to_screen_3d 的反向。直接传给 ray_hit_cube 等，就能选中点击的物体。使用最后一次 begin_3d 的摄像机。",
    ["ground_at"] = "以 x, z 返回画面点 (sx, sy) 下方的地面位置。height 为地面高度（省略时为 0）。指向天空时返回 nil。用于走到点击的位置。",
    ["particles_3d"] = "在 3D 位置喷出粒子。种类与 particles 相同（\"explosion\" \"sparks\" \"smoke\" \"dust\" \"confetti\" \"hit\" \"magic\" \"fire\" \"bubbles\" \"hearts\"）。颜色和数量可省略。粒子会在下一次 end_3d 时画在该 3D 画面中。",
    ["float_text_3d"] = "显示从 3D 位置向上飘起并消失的文字（得分、伤害等）。文字画在 3D 画面之上。",
    ["glow_3d"] = "glow_3d(true) 之后画的物体不受光的方向和暗度影响，以原本颜色绘制（发光物、霓虹、灯）。glow_3d(false) 恢复。每次 begin_3d 都会恢复为 false。",
    ["shadow_3d"] = "在地面上画圆形阴影。size 为直径，darkness 为浓度（0～1，省略时 0.5），y 为地面高度（省略时 0）。在物体之前（画完地面之后）绘制。",
    ["mouse_lock"] = "true 时隐藏鼠标并让它不离开窗口 (FPS 环视时用)。false 时恢复。",
    ["mouse_move"] = "返回从上一帧起鼠标移动的量 mx, my。mouse_lock 时也能用。",
    ["image_size"] = "返回图片的宽度和高度。",
    ["key"] = "按住按键期间为 true。",
    ["key_pressed"] = "只在按下按键的瞬间为 true。适合跳跃或确认。",
    ["key_released"] = "只在松开按键的瞬间为 true。",
    ["mouse_x"] = "返回鼠标的位置（游戏画面坐标）。",
    ["mouse_y"] = "返回鼠标的 y 位置。",
    ["mouse"] = "按住鼠标按键期间为 true。button 为 \"left\"、\"right\"、\"middle\"（省略时为 left）。",
    ["mouse_pressed"] = "只在按下鼠标按键的瞬间为 true。",
    ["mouse_over"] = "鼠标在对象上方时为 true。做按钮时很方便。",
    ["touch_count"] = "返回正在触摸屏幕的手指数量。",
    ["touch_x"] = "返回第 i 根手指的位置（游戏画面坐标）。",
    ["touch_y"] = "返回第 i 根手指的 y 位置。",
    ["touch_id"] = "返回第 i 根手指的编号。同一根手指在抬起前编号不变（i 的顺序会在其他手指抬起时改变）。用于区分手指，例如一根手指移动、另一根跳跃。",
    ["touch_pressed"] = "只有第 i 根手指在这一帧刚开始触摸时返回 true。按住后滑动的手指不算。",
    ["touch_released"] = "只有编号为 id 的手指（用 touch_id 记下的编号）在这一帧离开时返回 true。省略编号时，任何手指离开都返回 true。",
    ["find"] = "按名称查找对象。找不到时返回 nil。",
    ["find_all"] = "以表的形式返回所有同名对象。",
    ["find_group"] = "以表的形式返回属于该组的所有对象。可以把名字不同的对象（蝙蝠和蘑菇等）放在一起处理。",
    ["in_group"] = "对象属于该组时返回 true。",
    ["self.group"] = "对象的组，用 \"enemy\" 这样的文字设置。用空格分隔可以加入多个组（\"enemy boss\"）。",
    ["spawn"] = "复制并生成一个对象（用于子弹、敌人等）。传入名称或对象。",
    ["remove"] = "删除对象。",
    ["hit"] = "两个对象重叠时为 true（方块碰撞）。",
    ["hit_circle"] = "两个圆重叠时为 true。",
    ["change_scene"] = "切换到另一个场景。",
    ["current_scene"] = "返回当前场景的名称。",
    ["sound"] = "播放音效。volume 为 0～1（省略时为 1）。 pitch 为音高（1 为正常，2 高一个八度，0.5 低一个八度）。连续播放同一个音，前面的声音不会被切断，而是重叠（最多 9 个）。",
    ["music"] = "循环播放音乐。",
    ["stop_music"] = "停止音乐。",
    ["pause_music"] = "在当前位置暂停音乐。用 resume_music() 从那里继续。暂停时用 music 改同一首曲子的音量，也保持暂停。",
    ["resume_music"] = "让用 pause_music() 暂停的音乐从停下的位置继续。",
    ["music_time"] = "返回当前曲子播放到第几秒（没有曲子时为 0）。用于让节奏游戏或演出配合音乐。",
    ["width"] = "返回游戏画面的宽度和高度。",
    ["height"] = "返回游戏画面的高度。",
    ["time"] = "返回游戏开始后经过的秒数。",
    ["fps"] = "返回每秒帧数。",
    ["random"] = "返回 a～b 之间的整数。只写 random() 时返回 0～1 的小数。",
    ["print"] = "在画面左下角和日志中显示值。检查运行情况时很方便。",
    ["quit"] = "结束游戏。",
    ["if"] = "只在条件成立时执行。比较时使用 == ~= < > <= >=。",
    ["for"] = "重复固定的次数。",
    ["while"] = "在条件成立期间一直重复。如果永不结束，游戏会卡住，要小心。",
    ["local"] = "创建变量。加上 local 后只能在该文件中使用。",
    ["function"] = "创建自己的函数（命令）。",
    ["math.floor"] = "舍去小数部分，变成整数。",
    ["math.abs"] = "返回绝对值（去掉负号的数）。",
    ["math.min"] = "返回较小 / 较大的值。防止对象跑出画面时很方便。",
    ["math.sin"] = "用来让东西来回摇摆。",
    ["tostring"] = "把数字变成文字 / 把文字变成数字。",
    ["ipairs"] = "按顺序取出表中的内容并重复处理。",
    ["table.insert"] = "向表中添加 / 从表中移除。",
    ["table.sort"] = "对表排序。比较函数只在 a 应排在前面时返回 true（不要用 <=）。",
    ["table.concat"] = "把表中的字符串和数字用 sep 连成一个字符串。",
    ["on_click"] = "点击物体时调用（按下后不移动就松开）。做按钮很方便。",
    ["on_mouse_enter"] = "鼠标移到物体上 / 离开物体时调用。",
    ["on_drag_start"] = "开始拖动时 / 拖动过程中每帧调用。只对 draggable = true 的物体有效。",
    ["on_drop"] = "拖动后松开时调用。other 是下面的物体（没有则为 nil）。",
    ["self.scale"] = "大小倍率（1 为正常）。以中心为基准放大缩小。",
    ["self.alpha"] = "透明度。0 为看不见，1 为正常。",
    ["self.z"] = "叠放顺序。数值越大越靠前，也优先响应鼠标。",
    ["self.draggable"] = "设为 true 就能用鼠标拖动。dragging 只在拖动中为 true。",
    ["self.hovered"] = "鼠标在上面时为 true（仅限响应鼠标的物体）。",
    ["self.shadow"] = "阴影，以及边框颜色和粗细（方块和图片）。",
    ["self.outline"] = "文字物体的描边颜色。",
    ["tween"] = "平滑地改变数值。秒数、动作方式（\"out\" \"back\" 等）和结束时的函数可以省略。",
    ["after"] = "经过指定秒数后执行一次函数。",
    ["every"] = "每隔指定秒数重复执行函数。要停止时对返回值调用 :stop()。",
    ["bounce"] = "让物体弹一下。点击时的手感反馈。",
    ["stop_tweens"] = "停止该物体的所有 tween。",
    ["is_moving"] = "正在被 tween 移动时为 true。",
    ["ease"] = "只计算动作曲线（t 为 0〜1）。",
    ["lerp"] = "返回 a 与 b 之间的值（t 为 0 时是 a，为 1 时是 b）。",
    ["screen_effect"] = "给整个画面加效果：\"crt\" \"pixel\" \"vignette\" \"bloom\" \"wave\" \"rgb\" \"gray\" \"sepia\" \"invert\" \"blur\" \"dither\" \"green4\" \"onebit\" \"vhs\" \"grain\" \"glitch\" \"hurt\" \"night\" \"ink\"，\"none\" 取消。",
    ["background_effect"] = "显示动态背景：\"swirl\" \"waves\" \"dots\" \"stripes\" \"gradient\" \"stars\" \"fog\" \"grid\" \"checker\"，\"none\" 取消。",
    ["shake"] = "震动画面。强度（8）和秒数（0.3）可以省略。",
    ["flash"] = "让画面用该颜色闪一下。",
    ["fade_out"] = "让画面渐渐变暗 / 恢复。可以传入结束时执行的函数。",
    ["fade_in"] = "从暗的画面渐渐变亮。适合场景开始时。",
    ["float_text"] = "显示向上飘起并消失的文字。适合显示得分。",
    ["set_alpha"] = "设置之后绘制内容的透明度（0〜1）。画完后改回 1。",
    ["arrange_hand"] = "把卡牌排成扇形。selected = true 的卡牌会稍微抬起。",
    ["arrange_row"] = "从左往右排成一行。",
    ["arrange_grid"] = "排成网格。",
    ["shuffle"] = "打乱列表的顺序（洗牌时用）。",
    ["pick"] = "从列表中随机选一个。",
    ["remove_from"] = "从列表中移除该项。",
    ["contains"] = "列表中有该项时为 true。",
    ["object_at"] = "返回该位置最靠前的物体。",
    ["dragging_object"] = "返回正在拖动的物体（没有则为 nil）。",
    ["send"] = "调用其他物体脚本中的函数。",
    ["particles"] = "在该位置放出粒子。种类：\"explosion\" \"sparks\" \"smoke\" \"dust\" \"confetti\" \"hit\" \"magic\" \"fire\" \"bubbles\" \"hearts\"。颜色和数量可省略。",
    ["emitter"] = "让物体持续放出粒子。:stop() 停止。物体被删除时也会自动停止。",
    ["weather"] = "让整个画面落下 \"rain\"（雨）\"snow\"（雪）\"petals\"（花瓣）\"leaves\"（落叶）。第 2 个是数量（1 为正常）。\"none\" 停止。",
    ["impact"] = "一次性做出震动、顿帧和火花。power 越大还会加上冲击波。",
    ["hit_stop"] = "让游戏停顿指定的秒数，做出打击的分量感（约 0.05〜0.1）。",
    ["hit_flash"] = "让物体瞬间闪白（或指定的颜色）。",
    ["blink"] = "让物体闪烁。适合受伤后的无敌时间。",
    ["dissolve"] = "物体像溶化一样消失。传入函数时不删除，结束时调用该函数。",
    ["shockwave"] = "从该位置扩散出波纹般的冲击波。可以设置大小、强度和秒数。",
    ["darkness"] = "让画面变暗（0〜1，0 恢复）。第 2 个是暗处的颜色。只有 light 或 self.light 的地方是亮的。",
    ["light"] = "照亮该位置一帧。在 update 或 draw 里每次调用。flicker 设为 1 会像火一样摇曳。",
    ["self.light"] = "光的半径。使用 darkness 时，这个物体周围会变亮。light_flicker = true 会摇曳。",
    ["self.trail"] = "设为 true（或要保留的数量）时，移动后会留下残影。",
    ["self.ui"] = "设为 true 时会画在 darkness 之上，鼠标也会优先选中它。适合分数和按钮。",
  },
  err = {
    fullwidth = { "混入了全角字符", "命令或符号的位置混入了全角空格或全角符号（如 （ ） ＝ ” 等）。Lua 只能读取半角字符。", "请把那一行的全角空格和符号改成半角。脚本编辑器会用红色背景标出全角字符。" },
    call_nil_global = { "没有名为「{name}」的命令", "调用了 {name}(...)，但找不到这个名称的函数。常见原因是拼写错误或大小写不同。", "检查名称的拼写。如果是自己写的函数，确认在调用位置之前写了 function {name}() ... end。" },
    call_nil_field = { "没有名为「{name}」的函数", "调用了 xxx.{name}(...)，但里面没有名为 {name} 的函数。", "检查拼写、. 和 : 的区别，以及对象是否真的有这个函数。" },
    call_nil = { "调用了空的（nil）东西", "当作函数调用的东西是 nil（什么都没有）。", "检查所调用名称的拼写，以及这个函数是否已创建。" },
    call_value = { "调用了不是函数的东西", "给数字、文字等不是函数的东西加上了 ( ) 来调用。", "检查变量和函数是否用了同一个名字。" },
    index_nil = { "「{name}」是空的（nil）", "想像 {name}.xxx 这样取出内容，但 {name} 里什么都没有（nil）。find 找不到对象时经常发生。", "确认 {name} 中有值。使用 find 时，像 if {name} then ... end 这样只在找到时才使用。" },
    index_nil_result = { "想从空的（nil）东西中取出内容", "写了类似 find(\"名称\").text 的代码，但找不到该名称的对象，所以是 nil。", "确认场景中对象的名称与 find 中写的名称完全一致（包括大小写和空格）。" },
    find_nil = { "找不到名为「{name}」的对象", "用 find(\"{name}\") 查找，但当前场景里没有这个名字的对象，所以得到 nil，接着又想从里面取东西。", "确认左边「对象」列表里的名字和 find 里写的名字完全一样（包括大小写和空格）。如果对象可能会消失，就写成 if 对象 then ... end，只在找到时使用。" },
    index_value = { "想从不是表的东西中取出内容", "对数字或文字使用了 .xxx 或 [ ]。", "用 print 显示变量的内容来确认一下。" },
    arith_nil = { "用空的（nil）值进行了计算", "加法或乘法中用到的某个值是 nil（什么都没有）。常见于还没赋值的变量或拼错名字的变量。", "先在 start() 等处给变量赋上数字（例如 local speed = 300）。也检查一下名称的拼写。" },
    arith_string = { "用文字进行了计算", "把 \"10\" 这样的文字直接当作数字计算。", "先用 tonumber(\"10\") 转换成数字再计算。想连接文字时用 .. 而不是 +。" },
    arith_other = { "用无法计算的值进行了计算", "在用表或 true / false 做加法等运算。", "检查计算中用到的变量的内容。" },
    concat = { "用 .. 连接了不能连接的值", "用 .. 连接的值是 nil 或表。", "只能连接数字和文字。不确定内容时，用 tostring(值) 比较安全。" },
    compare = { "比较了不能比较的东西", "用 < 或 > 比较了数字和 nil，或数字和文字。", "确认两个值都是数字。如果是 nil，先赋上数字。" },
    compare_nil = { "比较了空的 (nil) 值", "这一行用 < 或 > 比较的值（{name}）中，有 nil（什么都没有）。常见于还没赋值的变量，或名字拼错。", "比较之前先赋一个数（例如在 start() 里写 self.hp = 3）。也请检查拼写。用 print 显示内容，就能知道哪个是 nil。" },
    length = { "对没有长度的东西使用了 #", "用 # 测量长度的东西是 nil 或数字。", "# 用于表和文字。确认它有内容。" },
    end_missing_at = { "缺少 end", "找不到关闭第 {name} 行开始的 function / if / for 等的 end。", "在第 {name} 行开始的代码块结尾写上 end。每个 function、if、for、while 都需要一个 end。" },
    end_missing = { "缺少 end", "找不到关闭 function / if / for 等的 end。", "在代码块结尾写上 end。每个 function、if、for、while 都需要一个 end。对齐缩进会更容易发现。" },
    end_extra = { "end 太多了", "有一个没有可关闭对象的 end。", "删掉那一行的 end，或检查上面是否缺少 if / function 等。" },
    eof_expected = { "有多余的内容", "脚本本该结束的地方还写着东西。通常是 end 太多了。", "检查那一行附近的 end 和符号。" },
    op_assign = { "Lua 没有 {name}", "「{name}」是其他语言的写法，在 Lua 中不能用。", "不要写 x {name} 1，请写成 x = x + 1 这样（- * / 也一样）。" },
    op_incr = { "Lua 没有 ++", "用「++」加 1 的写法在 Lua 中不能用。", "请把 x++ 写成 x = x + 1。" },
    op_neq = { "「不等于」要写成 ~=", "「!=」是其他语言的写法，在 Lua 中不能用。", "把 if a != b then 改成 if a ~= b then。" },
    op_eq3 = { "“等于”写作 ==", "“===”是其他语言的写法，在 Lua 中不能用。", "把 if a === b then 改成 if a == b then。" },
    op_ternary = { "Lua 没有 ? :", "“条件 ? A : B”是其他语言的写法，在 Lua 中不能用。", "写成 x = 条件 and A or B（例: x = hp > 0 and \"OK\" or \"NG\"）。A 可能是 nil 或 false 时，请用 if … then … else … end。" },
    trailing_comma = { "括号前多了一个逗号", "像 f(a, b,) 这样，最后一个值后面有逗号。Lua 的括号里最后不能写逗号。", "删掉最后的逗号，写成 f(a, b)。表 { } 里最后可以有逗号。" },
    op_brace = { "Lua 不用 { } 包住代码块", "其他语言用 { } 包住代码块，Lua 则用「then … end」「do … end」「function … end」。{ } 只用来做表。", "把 function update(dt) { … } 改成 function update(dt) … end，把 if a then { … } 改成 if a then … end。" },
    else_if = { "else if 要连写成 elseif", "把 else if 分成两个词，会变成「else 里面又有一个新的 if」，于是少了一个 end。", "把 else if 改成 elseif（不留空格）。" },
    op_and = { "「并且」要写成 and", "「&&」是其他语言的写法，在 Lua 中不能用。", "把 if a && b then 改成 if a and b then。" },
    op_or = { "「或者」要写成 or", "「||」是其他语言的写法，在 Lua 中不能用。", "把 if a || b then 改成 if a or b then。" },
    op_not = { "「不是」要写成 not", "「!」是其他语言的写法，在 Lua 中不能用。", "把 if !a then 改成 if not a then。" },
    index_key_nil = { "表的键是 nil", "表[键] = 值 中的「键」是 nil（什么都没有）。", "请确认用作键的变量里有值。名字拼错也会变成 nil。" },
    index_nan = { "表的键是 NaN（不是数字的数）", "表[键] = 值 的「键」是由 0/0 这类计算产生的 NaN。NaN 不能作为键。", "请检查计算键的式子。看看是否除以了 0，例如除以仍为 0 的宽度或大小（如 grid[math.floor(x / size)] 中的 size）。" },
    div_zero = { "除以了 0", "用 // 或 % 除以了 0。不能除以 0。", "除之前，先用 if 确认除数不是 0。" },
    then_eq = { "比较时要用 ==", "在 if 中使用了 =。= 是「放进去」，== 是「比较是否相同」。", "把 if a = 1 then 改成 if a == 1 then。" },
    then_missing = { "缺少 then", "if 和 elseif 的条件后面需要 then。", "确认写成了 if 条件 then ... end 的形式。" },
    do_missing = { "缺少 do", "for 和 while 后面需要 do。", "确认写成了 for i = 1, 10 do ... end 的形式。" },
    unfinished_string = { "字符串的 \" 没有闭合", "以 \" 开始的字符串到行尾都没有闭合。", "在字符串末尾加上 \"。也检查一下是不是写成了全角的 ”。" },
    paren_missing = { "缺少 )", "用 ( 打开的括号没有闭合。", "检查 ( 和 ) 的数量是否一致。" },
    brace_missing = { "缺少 }", "以 { 开始的表没有闭合。", "检查 { 和 } 的数量是否一致。里面的项目用 , 分隔。" },
    eq_expected = { "写法不对", "名称后面本该出现 = 的地方写了别的东西。常见原因是命令拼错或忘了加 ( )。", "检查那一行命令的拼写，以及是否加了 ( )。" },
    func_args = { "函数调用缺少 ( )", "函数调用没有 ( )。", "在名称后面加上 ( )。例：写 jump() 而不是 self:jump" },
    name_expected = { "这里应该是一个名称", "local 和 function 后面要写名称。名称不能以数字开头，也不能包含符号。", "名称要以英文字母或 _ 开头（例：speed、enemy_count）。" },
    malformed_number = { "数字的写法不对", "数字和字母连在一起等，无法作为数字读取。", "请写成 1.5 或 100 这样。名称不能以数字开头。" },
    unexpected_symbol = { "有写法奇怪的地方", "出现了不该出现在那里的符号或词。", "检查那一行和前一行的括号和符号。也确认一下有没有混入全角字符。" },
    elif = { "Lua 里没有 elif", "Python 的 elif 在 Lua 里写作 elseif（一个词，else 和 if 之间没有空格）。", "把 elif 改成 elseif。例：if a then ... elseif b then ... end" },
    slash_comment = { "Lua 不能用 // 写注释", "在 Lua 里 // 是“除法并舍去小数”的计算。所以 // 后面的词被当成了变量，于是出错了。", "Lua 的注释用 -- 写。例：x = 1 -- 这里是说明" },
    square_list = { "列表要用 { } 而不是 [ ] 来写", "[1, 2, 3] 这种写法是其他语言的列表。Lua 用 { } 来创建表。", "请像 { 1, 2, 3 } 这样用 { } 来写。取出内容时用 [ ]，如 list[1]（从 1 开始数）。" },
    return_last = { "return 后面还写了语句", "Lua 中 return 要写在所在代码块（函数或 if 里）的最后。return 后面还有语句，所以提示那里应该是 end。", "把 return 移到最后一行；想中途退出时，用 if 包起来：if 条件 then return end" },
    stack_overflow = { "函数一直在调用自己", "函数中不断地调用同一个函数，停不下来了。", "检查函数是否调用了自己，以及是否有停止调用的条件。" },
    bad_escape = { "文字中的 \\ 用法不对", "在 \"...\" 中，\\ 是 \\n（换行）这类特殊写法的开头。写成 \"C:\\Users\" 时，Lua 会因为不认识的写法而停止。", "请写成两个 \\\\，或改用 /（例如 \"images/player.png\"）。" },
    unfinished_long = { "[[ 或 --[[ 没有闭合", "用 [[ 开始的长字符串，或用 --[[ 开始的长注释，缺少结尾的 ]]。", "请为显示行开始的 [[ 写上对应的 ]]。" },
    break_outside = { "break 在循环外面", "break 用来提前跳出 for 或 while 循环，但这里它不在循环里。", "要提前结束函数请用 return。要跳出循环，请把 break 写在 for ... end 里面。" },
    no_int = { "需要整数的地方传了小数", "在次数、位置等必须是整数的地方，用了 1.5 这样的小数。", "请用 math.floor(值) 取整，或修改计算让结果是整数。" },
    too_many_locals = { "local 太多了", "一个函数（或文件最外层）最多只能有 200 个 local。", "把相关的值放进表里（例如 local enemy = { x = 0, y = 0, hp = 3 }），并把长的处理拆成函数。" },
    const_assign = { "试图修改常量“{name}”", "加了 <const> 的 local 之后不能再改值。", "如果要改值，请去掉 <const>。" },
    concat_list = { "table.concat 中有 {name}", "table.concat 只能连接字符串和数字。表、nil、true/false 无法连接。", "连接前先检查内容。如果是对象列表，先做一个只含名字的表再传给 table.concat（例：names[#names+1] = o.name）。" },
    sort_order = { "table.sort 的比较函数有问题", "比较函数只应在 a 要排在 b 前面时返回 true。使用 <= 或 >=，或总是返回 true，会使顺序无法确定而出错。", "请用 < 或 > 比较，例如 function(a, b) return a.score > b.score end（相等时返回 false）。" },
    insert_args = { "传给 table.insert 的值的个数不对", "table.insert 只接受 (表, 值) 或 (表, 位置, 值)。一次传两个以上的值，或只传表，就会出错。", "请一次插入一个（例：table.insert(list, a) table.insert(list, b)）。要把 x 和 y 放在一起，请包成表：table.insert(list, { x = 1, y = 2 })。" },
    pos_bounds = { "{name} 的位置在表外", "table.insert 的位置必须是 1 到「长度+1」，table.remove 是 1 到「长度」。更大的数字或 0 会出错。", "要加到最后，就不写位置：table.insert(list, v)。删除前先用 #list 确认长度。" },
    bad_arg_nil = { "传给「{name}」的值不够", "传给 {name}(...) 的第 {arg} 个值是 nil（还什么都没放）或者漏写了。常见原因是变量名拼错，或在赋值之前就用了它。", "在「命令列表」中查看 {name} 的写法，传入所有需要的值。" },
    bad_arg = { "传给「{name}」的值类型不对", "给 {name}(...) 传了错误类型的值，比如在需要数字的地方传了文字。", "在「命令列表」中查看 {name} 的写法。" },
    bad_arg_range = { "传给「{name}」的值超出了范围", "传给 {name}(...) 的第 {arg} 个值种类（比如数字）是对的，但超出了能用的范围（负数或太大的数等）。", "用 print 看一下这个值是多少，让它落在能用的范围里。" },
    for_number = { "for 的数字不正确", "for i = a, b do 中的 a 或 b 不是数字（比如 nil）。", "确认 for 中使用的值是数字。" },
    for_syntax = { "for 的写法不对", "Lua 的 for 不能像其他语言那样写成 for i = 1 to 10、for (i = 0; i < 10; i++)、1..10 或 for i in 10。", "计数时写 for i = 1, 10 do … end（开始和结束用逗号分开）。依次使用表的内容时写 for i, v in ipairs(list) do … end。" },
    for_table = { "in 后面直接写了表", "像 for _, o in find_all(\"Coin\") do 这样，把表（find_all 或 find_group 的结果等）直接写在 in 后面，Lua 无法逐个取出内容。", "用 ipairs( ) 包起来：for _, o in ipairs(find_all(\"Coin\")) do。按顺序使用表的内容时，总是加上 ipairs。" },
    for_nil = { "for 的 in 后面的表是 nil", "for _, v in ipairs(list) do（pairs 也一样）中的 list 还什么都没有（nil）。常见原因是忘了创建表，或变量名写错了。", "使用前先创建表：local list = {} 。使用 find_all(\"名字\") 的结果时，也请检查名字的拼写。" },
    local_fn_self = { "local 函数无法调用自己", "写成 local {name} = function() ... end 时，{name} 这个名字要到 end 之后才能用。所以在函数里调用 {name}() 时，调用的是还什么都没有的 (nil) {name}。", "请改写成 local function {name}() ... end 。这样在函数里面也能调用 {name}。" },
    for_count = { "for 的数字处写了表", "for i = 1, b do 的 b 不是数字，而是表（find_all 的结果等）。", "要用表的个数时加 #：for i = 1, #list do。按顺序使用内容的话，for _, o in ipairs(list) do 更简单。" },
    plus_string = { "对文字使用了 +", "在 Lua 中 + 只用于数字相加。不能像 \"分数: \" + score 这样用 + 连接文字和数字。", "连接文字用 ..：\"分数: \" .. score。如果是想把数字相加，请确认没有混入文字（可以用 tonumber 转成数字）。" },
    random_empty = { "random 的范围反了", "random(a, b) 的 a 比 b 大（例：random(10, 1)），没有可选的数字。", "把小的数字写在前面：random(1, 10)。使用变量时，请确认 a 没有超过 b。" },
    method_global = { "{name} 不是用 : 调用的命令", "写成了 对象:{name}(...)，但 {name} 不是对象里的函数，而是普通命令。", "把对象作为第一个值传入：写 {name}(obj)，而不是 obj:{name}()。" },
    endless_loop = { "循环一直没有结束", "while 或 repeat 循环运行了 5 秒仍未结束，所以停止了游戏（否则窗口会卡死）。", "请确认循环条件中的变量在循环内部会改变（例如在 while x < 10 do 里写 x = x + 1）。想每帧一点点推进的动作，请写在 update(dt) 里，而不是用循环。" },
    user_error = { "脚本中的 error 让游戏停止了", "", "调用了你在脚本里写的 error(\"…\")（或 assert）。上面的文字是你自己写的消息。如果不是故意停止的，请检查那一行之前的条件和值。" },
    engine = { "游戏命令报告了问题", "", "阅读消息，检查文件名或数值。图片和声音的路径要从项目文件夹开始写（例如 images/player.png）。" },
  },
