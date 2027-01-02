  help = {
    start = [==[
# Hopla에 오신 것을 환영합니다
Hopla는 2D 게임을 쉽게 만들 수 있는 게임 엔진입니다. 씬에 그림이나 도형을 놓고, 스크립트를 몇 줄 써서 움직이면 바로 플레이할 수 있는 게임이 됩니다.
# 5분 만에 게임 만들기
- 프로젝트 목록에서 이름을 입력하고 "만들기"를 누르세요. 플레이어와 코인이 들어 있는 샘플이 만들어집니다.
- 위쪽의 "▶ 게임 실행"(F5)을 누르면 플레이할 수 있습니다. 방향키로 플레이어를 움직여 코인을 먹어 보세요.
- 왼쪽 "오브젝트"에서 플레이어를 선택하고, 오른쪽 인스펙터의 "열기"를 누르면 스크립트가 보입니다.
- speed = 300 을 600 으로 바꾸고 저장(Ctrl+S)하세요. 실행 중인 게임이 바로 빨라집니다.
! 실행 중인 게임은 스크립트를 저장할 때마다 자동으로 다시 시작됩니다. 조금 고치고, 저장하고, 움직임을 확인하기. 이것이 요령입니다.
# 다음에 해 볼 것
- "＋사각형" "＋원" "＋글자"로 오브젝트 늘리기
- 이미지(png / jpg)를 창에 끌어다 놓아 가져오고, 아래 "소재"에서 배치하기
- 오브젝트에 새 스크립트를 붙이고 update(dt) 안에 움직임 쓰기
- "명령 목록"에서 명령 찾아보기. 예제는 복사해서 그대로 쓸 수 있습니다
- 시작 화면의 "예제 게임 하기"에서 Hopla로 만든 게임 8개를 해 보고 안의 스크립트를 읽어 보세요
- 게임 하나를 끝까지 만들어 보기: 튜토리얼 "첫 게임 만들기" (docs/TUTORIAL.en.md). 완성본은 sample-code/coin-catch
]==],
    screen = [==[
# 에디터 화면
## 위쪽 바
- 저장, 되돌리기, 다시 실행: 변경 내용은 자동으로도 저장됩니다
- ▶ 게임 실행(F5): 저장한 뒤 게임을 시작합니다
- 내보내기: 다른 사람에게 줄 수 있는 형태(exe와 소재)로 만듭니다
- 옵션: 언어, 화면 크기, 글자 크기 등
- 도움말(F1): 이 창
## 왼쪽: 씬과 오브젝트
- 씬은 게임 속 "장소"입니다(타이틀 화면, 스테이지 1 등). 게임은 ★ 표시가 붙은 씬에서 시작합니다
- 오브젝트는 씬 안에 있는 것들입니다(사각형, 원, 글자, 이미지). 목록에서 위에 있을수록 앞에 그려집니다
## 가운데: 씬 화면
- 클릭으로 선택, 드래그로 이동, 모서리의 작은 사각형을 드래그하면 크기 변경
- 마우스 휠로 확대/축소. 오른쪽 드래그(또는 Space + 드래그)로 화면 이동
- 시안색 테두리가 게임 화면에 보이는 범위입니다
## 오른쪽: 인스펙터
- 선택한 오브젝트의 이름, 위치, 크기, 색 등을 바꿉니다. 숫자 칸은 좌우로 드래그해서 바꿀 수도 있습니다
- 아무것도 선택하지 않으면 게임 제목이나 화면 크기 같은 프로젝트 설정이 나옵니다
## 아래: 소재
- 이미지, 소리, 스크립트 목록입니다. 파일을 창에 끌어다 놓으면 가져옵니다
]==],
    script = [==[
# 스크립트란?
스크립트는 오브젝트가 어떻게 움직일지 적는 작은 프로그램입니다. Hopla는 Lua라는 언어를 씁니다. 오브젝트에 스크립트를 붙이면, 스크립트 안의 self가 그 오브젝트가 됩니다.
# 세 가지 함수
> function start()
>   -- 씬이 시작될 때 한 번 실행
> end
>
> function update(dt)
>   -- 매 프레임(1초에 약 60번) 실행. dt는 지난 프레임부터 지난 초
>   self.x = self.x + 100 * dt   -- 1초에 100씩 오른쪽으로
> end
>
> function draw()
>   -- 그릴 때 매 프레임 실행(없어도 됨)
> end
# 변수
변수는 값을 넣어 두는 상자입니다. local을 붙이면 그 스크립트 안에서만 쓸 수 있습니다.
> local speed = 300
> local name = "Hop"
> local alive = true
# 만약 ~라면 (if)
> if key("right") then
>   self.x = self.x + speed * dt
> elseif key("left") then
>   self.x = self.x - speed * dt
> else
>   -- 어느 쪽도 누르지 않았을 때
> end
! 비교할 때는 == (등호 두 개)를 씁니다. = 하나는 "넣는다"는 뜻이라서 if 안에 쓰면 오류가 납니다.
# 반복 (for)
> for i = 1, 5 do
>   spawn("Star", i * 100, 50)
> end
# 함수 만들기
> local function jump()
>   self.vy = -500
> end
# 테이블 (목록)
> local items = { "열쇠", "지도" }
> table.insert(items, "코인")
> print(#items)   -- 3
# 다른 오브젝트 쓰기
> local coin = find("코인")
> if coin and hit(self, coin) then
>   remove(coin)
> end
! find가 아무것도 찾지 못하면 nil을 돌려줍니다. if coin and ... 처럼 먼저 확인하면 오류를 막을 수 있습니다.
]==],
    motion = [==[
# 부드럽게 움직이기 (tween)
tween 을 쓰면 값을 "몇 초에 걸쳐, 어떤 움직임으로" 바꿀 수 있습니다. 위치, 크기, 회전, 투명도 등 숫자라면 무엇이든 움직일 수 있습니다.
> tween(self, { x = 500, y = 200 }, 0.5)   -- 0.5초 만에 (500, 200) 으로
> tween(self, { scale = 1.5, rotation = 90 }, 0.3, "back")
> tween(self, { alpha = 0 }, 1, "in", function()
>   remove(self)   -- 다 사라지면 삭제
> end)
! 움직임: "linear"(일정) "in"(점점 빠르게) "out"(점점 느리게, 보통은 이것) "inout" "back"(조금 지나쳤다 돌아옴) "elastic"(용수철) "bounce"(통통)
## 기다렸다가 실행하기
> after(1, function() print("1초 지남") end)
> every(0.5, function() spawn("Star", random(0, 800), 0) end)
## 모양을 바꾸는 값
- self.scale: 크기 배율 (1 이 보통). 가운데를 중심으로 커집니다
- self.alpha: 투명도 (0 이면 안 보이고 1 이면 보통)
- self.z: 겹치는 순서. 클수록 앞에 그려집니다
- self.shadow = true 로 그림자, self.border = "black" 으로 테두리 (사각형과 이미지)
- 글자는 self.outline = "black" 으로 테두리
# 화면 연출
## 화면 전체 효과
> screen_effect("crt")        -- 옛날 TV 느낌
> screen_effect("pixel", 2)   -- 두 번째 값은 세기
> screen_effect("none")       -- 끄기
! 쓸 수 있는 것: "crt" "pixel" "vignette"(가장자리 어둡게) "bloom"(밝은 곳이 빛남) "wave"(일렁임) "rgb"(색 번짐) "gray"(흑백) "sepia"(세피아) "invert"(색 반전) "blur"(흐림) "dither"(점묘) "green4"(초록 4색) "onebit"(흑백 2색) "vhs"(비디오테이프) "grain"(거친 입자) "glitch"(화면 깨짐) "hurt"(피해 입으면 빨갛게) "night"(밤) "ink"(윤곽선)
## 움직이는 배경
> background_effect("swirl", "#1B7A93", "#0B2F45", 0.6)
! 쓸 수 있는 것: "swirl"(소용돌이) "waves"(물결) "dots"(물방울) "stripes"(줄무늬) "gradient"(그라데이션) "stars"(흐르는 별하늘) "fog"(안개) "grid"(지평선 격자) "checker"(체크무늬). 색 두 개와 속도를 고를 수 있습니다
## 손맛 더하기
> shake(10, 0.3)                  -- 화면 흔들기 (세기, 초)
> flash("white", 0.2)             -- 화면을 번쩍
> float_text("+10", self.x, self.y, "yellow")   -- 떠오르는 글자
> bounce(self)                    -- 통통 튀기
> fade_out(0.5, function() change_scene("stage2") end)
## 셰이더 직접 쓰기 (고급)
프로젝트에 shaders 폴더를 만들고 .fs 파일을 넣으면 screen_effect("shaders/my.fs") 로 쓸 수 있습니다. effect 라는 함수만 쓰면 됩니다.
> vec4 effect(vec4 color, vec2 uv) {
>   return vec4(1.0 - color.rgb, color.a);   // 색 반전
> }
! 쓸 수 있는 값: time(초) resolution(화면 크기) strength(세기). background_effect 에서는 color1 color2 도 쓸 수 있습니다
]==],
    cards = [==[
# 카드 게임 만들기
카드 게임에서 자주 쓰는 "손패 늘어놓기", "클릭으로 고르기", "드래그로 옮기기", "카드 더미 섞기"가 갖춰져 있습니다. 샘플 card-demo 도 열어 보세요.
## 마우스로 만지기
스크립트에 다음 함수를 쓰면, 그 오브젝트를 마우스로 만졌을 때 호출됩니다.
> function on_click()          -- 클릭함 (누른 뒤 움직이지 않고 뗌)
>   self.selected = not self.selected
> end
>
> function on_mouse_enter()    -- 마우스가 올라옴
>   tween(self, { scale = 1.1 }, 0.1)
> end
>
> function on_mouse_exit()     -- 마우스가 벗어남
>   tween(self, { scale = 1 }, 0.1)
> end
겹쳐 있을 때는 가장 앞에 있는 것(z 가 큰 것)만 반응합니다.
## 드래그로 옮기기
인스펙터에서 "마우스로 드래그 가능"에 체크하거나 self.draggable = true 로 합니다.
> function on_drop(other)      -- 놓았을 때. other 는 아래에 있던 것 (없으면 nil)
>   if other and other.name == "Slot" then
>     tween(self, { x = other.x, y = other.y }, 0.2)
>   end
> end
## 손패 늘어놓기
> arrange_hand(hand, width() / 2, 500, 90, 4)
가운데 x, y, 카드 간격, 기울기를 넘기면 부채꼴로 부드럽게 늘어놓습니다. selected = true 인 카드는 조금 올라갑니다. 가로 한 줄은 arrange_row, 격자는 arrange_grid 입니다.
## 카드 더미 만들기
> local deck = {}
> for n = 1, 10 do table.insert(deck, n) end
> shuffle(deck)                    -- 잘 섞기
> local top = table.remove(deck)   -- 한 장 뽑기
> local card = spawn("Card", 0, 0) -- 본보기 카드를 복제
> card.number = top
! 본보기 카드를 씬에 한 장 놓고 "표시" 체크를 끈 뒤 spawn 으로 늘리면 편리합니다
## 다른 오브젝트에게 부탁하기
> send("Dealer", "play")   -- Dealer 스크립트의 play() 를 호출
카드의 스크립트에서 게임을 진행하는 스크립트에 알릴 때 씁니다.
]==],
    genre = [==[
# 장르별 연출
여러 장르의 게임에서 자주 쓰이는 연출을 모았습니다. 조합하기만 해도 그럴듯한 느낌이 납니다. 샘플 fx-demo 에서는 1〜5 키로 바꿔 가며 볼 수 있습니다.
## 파티클 (알갱이)
> particles(self.x, self.y, "explosion")    -- 폭발
> particles(x, y, "confetti")               -- 색종이
> particles(x, y, "magic", "#7FD8FF", 40)   -- 색과 개수도 고를 수 있음
! 종류: "explosion"(폭발) "sparks"(불꽃) "smoke"(연기) "dust"(흙먼지) "confetti"(색종이) "hit"(명중) "magic"(마법 반짝이) "fire"(불) "bubbles"(거품) "hearts"(하트)
계속 나오게 하려면 emitter 를 씁니다.
> local fire = emitter(self, "fire", 30)   -- 1초에 30개
> fire:stop()                              -- 멈추기
## 액션: 맞았을 때의 손맛
> impact(x, y)           -- 흔들림 + 히트스톱 + 불꽃 을 한 번에
> hit_flash(enemy)       -- 적을 한순간 하얗게 빛내기
> hit_stop(0.08)         -- 아주 잠깐 게임을 멈추기
> blink(self, 1)         -- 1초 깜빡임 (맞은 뒤 무적 시간)
> dissolve(enemy, 0.8)   -- 녹듯이 사라지기
> shockwave(x, y, 300)   -- 물결 같은 충격파
## 슈팅
> background_effect("stars", "white", "#05060F", 2)   -- 흐르는 별하늘
> self.trail = true                                    -- 잔상 붙이기
> screen_effect("bloom")                               -- 밝은 탄을 빛나게
## 호러・탐색
> darkness(0.9)              -- 화면을 어둡게 (0 이면 원래대로)
> self.light = 200           -- 이 오브젝트 주변만 밝게
> self.light_flicker = true  -- 불처럼 일렁이게
> light(x, y, 150)           -- 그 자리를 비추기 (update 나 draw 에서 매번 호출)
> screen_effect("grain")     -- 필름의 거친 입자
! 빛의 반경은 인스펙터에서도 정할 수 있습니다. 점수나 버튼은 「UI 로 맨 앞에 표시」에 체크하면 어두워지지 않습니다
## RPG・힐링
> weather("snow")           -- 눈. "rain"(비) "petals"(꽃잎) "leaves"(낙엽), "none" 이면 멈춤
> screen_effect("night")    -- 밤 같은 푸른빛
> screen_effect("sepia")    -- 회상 장면에
> background_effect("fog")  -- 안개
## 레트로
> screen_effect("dither")   -- 색을 줄여 점묘로
> screen_effect("green4")   -- 초록 4색, 옛 휴대용 게임기 느낌
> screen_effect("onebit")   -- 흑백 2색
> screen_effect("vhs")      -- 비디오테이프 느낌
> background_effect("grid", "#FF4FD8", "#2A0A4A")   -- 80년대풍 지평선 격자
! 화면 전체 효과는 하나만 쓸 수 있습니다. screen_effect 를 부르면 앞의 것과 바뀝니다
]==],
    game = [==[
# 액션・RPG의 뼈대
액션 게임이나 RPG를 끝까지 만들기 위한 4가지 도구입니다. 샘플 platformer에서 모두 쓰고 있습니다.
## 타일맵
글자 하나가 한 칸입니다. 지도는 스크립트에 써도 되고 텍스트 파일(예: maps/stage1.txt)에 써도 됩니다.
> local map = tilemap{
>   tile = 32,                                -- 한 칸의 크기
>   file = "maps/stage1.txt",                 -- 또는 map = { "....", "####" }
>   tiles = {
>     ["#"] = "images/ground.png",            -- 이미지
>     ["="] = "#8B5A2B",                      -- 색
>     ["%"] = { image = "images/tiles.png", frame = 2, frame_w = 16, frame_h = 16 },
>   },
>   solid = "#=%",                            -- 부딪히는 글자
> }
! map:replace("o", ".") 로 지도 안의 표시를 위치 목록으로 바꿀 수 있습니다. 코인이나 적을 놓을 때 편리합니다.
## 부딪히면서 움직이기 (move)
move 는 solid 글자의 칸이나 solid = true 인 오브젝트에서 멈춥니다.
> vy = vy + 2000 * dt                       -- 중력
> local hx, hy = move(self, vx * dt, vy * dt)
> if hy then vy = 0 end
> if self.on_ground and key_pressed("space") then vy = -800 end
! self.on_ground 는 "바닥 위에 있다"는 표시입니다. 점프할 수 있는지 판단할 때 씁니다.
## 프레임 애니메이션
이미지 여러 장을 차례로 보여 주거나, 한 장의 이미지를 같은 크기의 프레임으로 잘라 씁니다.
> animate(self, { "images/walk1.png", "images/walk2.png" }, 8)
> self.frame_w, self.frame_h = 16, 16       -- 한 프레임의 크기
> animate(self, { 1, 2, 3, 4 }, 10)         -- 왼쪽 위부터 가로로 1, 2, 3...
! update 안에서 매번 불러도 괜찮습니다. 같은 애니메이션이면 처음부터 다시 시작하지 않습니다.
## 카메라
> camera_follow(self, 0.85)                 -- 따라가기 (0 이면 바로, 1 에 가까울수록 천천히)
> camera_limit(map)                         -- 지도 밖은 비추지 않기
> camera.zoom = 2                           -- 2배 크게
ui = true 인 오브젝트와 draw_ui 안에서 그린 것은 카메라와 관계없이 화면에 나옵니다. 점수나 버튼에 씁니다.
## 저장
게임을 닫아도 남습니다. 저장 위치는 "문서/Hopla/saves/게임 이름.lua" 입니다.
> local best = load_save("best", 0)         -- 없으면 0
> if score > best then save("best", score) end
> delete_save()                             -- 전부 지우기
! 저장할 수 있는 것은 숫자・문자・true/false・표 입니다.
## 언어 (외국어로도 놀 수 있게)
게임 폴더에 lang/en.lua 등을 만들고 「원문 = 번역」을 나열합니다. 문장은 tr 로 감쌉니다.
> -- lang/en.lua
> return { ["はじめる"] = "Start", ["スコア {1}"] = "Score {1}" }
> text(tr("はじめる"), 100, 100, 32)
> text(tr("スコア {1}", score), 10, 10, 24)   -- {1} 에 score 가 들어감
> if language_button(20, 20) then return end  -- 누르면 다음 언어로
! 처음에는 OS 언어, 없으면 영어, 그것도 없으면 원문 언어로 시작합니다. 고른 언어는 저장됩니다. 글자 오브젝트는 tr 없이도 번역됩니다.
]==],
    physics = [==[
# 2D 물리
떨어지고, 부딪히고, 튕기고, 구르고, 쌓이는 움직임을 엔진이 계산합니다. 샘플 physics에서 전부 쓰고 있습니다.
## 쓰는 법
오브젝트에 body를 적기만 하면 됩니다. 인스펙터의 「물리」에서도 고를 수 있습니다.
- body = "dynamic" : 움직이는 것. 중력으로 떨어지고, 부딪히면 튕기거나 구릅니다 (상자・공・플레이어)
- body = "static" : 움직이지 않는 것. 바닥・벽・발판에 씁니다
- body = "kinematic" : 스크립트로 x, y를 움직이는 것. 위에 올라탄 것을 함께 옮깁니다 (움직이는 발판・엘리베이터)
> { name = "Ball", type = "circle", x = 300, y = 0, w = 40, h = 40, body = "dynamic", bounce = 0.7 }
! 원 (type = "circle")은 둥글게, 나머지는 사각형으로 부딪힙니다. shape = "circle"로 그림도 둥글게 할 수 있습니다.
! 타일맵의 solid 칸도 자동으로 움직이지 않는 벽이 됩니다.
## 성질
- bounce : 튕김 (0〜1)
- friction : 미끄러지지 않는 정도 (0이면 미끌미끌. 보통 0.6)
- density : 무게 (보통 1)
- fixed_rotation = true : 회전하지 않음 (플레이어에)
- gravity_scale : 중력이 듣는 정도 (0이면 뜨고, -1이면 위로 떨어짐)
- bullet = true : 아주 빠른 탄 (얇은 벽도 뚫지 않음)
- sensor = true : 부딪히지 않고 통과하지만, 들어온 것은 알 수 있음 (골・가시・아이템)
- damping : 공기 저항
## 밀기・움직이기
> push(self, 0, -600)        -- 위로 툭 밀기 (점프)
> force(self, 1500, 0)       -- 매 프레임 부르면 계속 밀기 (로켓・바람)
> set_velocity(self, 300, nil)  -- 속도 정하기 (nil인 방향은 그대로)
> local vx, vy = get_velocity(self)
> set_spin(self, 360)        -- 돌리기 (1초에 몇 도)
> explode(x, y, 200, 12)     -- 주위를 날려 버리기
! x, y를 직접 바꾸면 그 자리로 옮겨집니다 (속도는 그대로).
! self.on_ground로 발밑에 무언가 닿아 있는지 알 수 있습니다.
## 부딪혔을 때
> function on_hit(other, info)
>   if other.name == "Enemy" then hp = hp - 1 end
>   if info.speed > 300 then sound("sounds/hit.wav") end
> end
! on_hit은 오브젝트의 스크립트에 적습니다. other는 부딪힌 상대 (타일맵이면 그 지도), info.speed는 부딪힌 속도. main.lua에는 on_hit(a, b, info)로 적을 수 있습니다.
## 잇기
> hinge(self, nil, cx, cy, 90, 5000)    -- 화면에 못 박고 모터로 돌리기
> hinge(wheel, car, wheel.x + 20, wheel.y + 20)  -- 바퀴를 차에 달기
> rope(self, { x = 640, y = 40 })       -- 점에 매달기 (진자)
> rope(a, b, 80)  /  rope(a, b, nil, 4)  -- 끈 / 용수철
! hinge와 rope는 「연결」을 돌려줍니다. unjoin(연결)로 뗄 수 있습니다.
## 알아보기
> local o, hx, hy = physics_ray(x1, y1, x2, y2)  -- 선 위에서 처음 닿는 것
> local o = physics_at(mouse_world())            -- 그 점에 있는 것
> physics_gravity(0, 0)                          -- 무중력 (보통은 0, 980)
! 크기의 기준은 50점 = 1미터입니다. 아주 작은 것 (5점보다 작음)이나 아주 큰 것은 움직임이 이상해지기 쉽습니다.
]==],
    three = [==[
# 3D・1인칭 시점
레이싱, FPS, 비행 슈팅처럼 3D 세계를 자기 눈으로 보는 게임을 만들 수 있습니다. 샘플 race3d・fps3d・flight3d 에서 모두 씁니다.
## 3D 그리기
draw 안에서 begin_3d 와 end_3d 사이는 3D 세계입니다. y 가 위이고, 1 은 약 1미터입니다. 모양의 x, y, z 는 가운데입니다.
> function draw()
>   begin_3d{ x = px, y = 1.6, z = pz, yaw = yaw, pitch = pitch,
>             sky = { "#4A90D9", "#D8ECF7", "#6E9E54" }, fog = { "#D8ECF7", 40, 300 } }
>   plane(0, 0, 0, 200, 200, "#6EAA4E", "#66A048", 10)
>   cube(0, 1, -10, 2, 2, 2, "#0092B8")
>   sphere(4, 1, -12, 1, "red")
>   billboard("images/enemy.png", -4, 1, -12, 2)
>   end_3d()
> end
! 카메라는 yaw (좌우 방향. 0 은 앞, 늘리면 오른쪽), pitch (위아래), roll (기울기) 로 정합니다. look_x, look_y, look_z 로 볼 곳을 정해도 됩니다.
! sky 는 하늘색 {위, 지평선, 땅}, fog 는 안개 {색, 시작 거리, 끝 거리} 입니다. 먼 곳이 안개에 녹으면 넓어 보이고 가벼워집니다.
## 모양 목록
- cube(x, y, z, w, h, d, color, yaw) / cube_line(...)
- sphere(x, y, z, r, color)
- cylinder(x, y, z, r, h, color, top_r)
- plane(x, y, z, w, d, color, color2, tile)
- triangle_3d(x1, y1, z1, x2, y2, z2, x3, y3, z3, color)
- line_3d(...) / billboard(path, x, y, z, size) / model("models/car.obj", x, y, z, scale, yaw, pitch, roll)
! cylinder 의 top_r 을 0 으로 하면 원뿔 (나뭇잎). plane 에 color2 와 tile 을 쓰면 체크 무늬. billboard 는 항상 이쪽을 보는 그림 (적・나무). model 은 models 폴더의 .obj / .glb / .gltf.
## 앞으로 가기・둘러보기
> local dx, dy, dz = forward_3d(yaw, pitch)
> x, z = x + dx * speed * dt, z + dz * speed * dt
> local rx, rz = right_3d(yaw)
> if mouse_pressed("left") then mouse_lock(true) end
> local mx, my = mouse_move()
> yaw = yaw + mx * 0.12
! mouse_lock(true) 로 마우스를 숨기고 둘러볼 수 있습니다. mouse_lock(false) 로 돌아옵니다. Esc 키로 돌아올 수 있게 해 두면 친절합니다.
## 충돌 판정
> local d = ray_hit_sphere(x, 1.6, z, dx, dy, dz, ex, ey, ez, 1)
> local w = ray_hit_cube(x, 1.6, z, dx, dy, dz, wx, wy, wz, 4, 3, 4)
> if d and (not w or d < w) then score = score + 100 end
> if hit_sphere(bx, by, bz, 0.5, ex, ey, ez, 2) then boom() end
> local sx, sy = to_screen_3d(ex, ey, ez)
! ray_hit_ 로 시작하는 명령은 직선 (총알이나 시선) 이 닿는 거리를 돌려줍니다 (빗나가면 nil). 점수와 조준은 draw_ui 에 그리면 3D 위에 나옵니다.
## 클릭・빛・연출
> local x, z = ground_at(mouse_x(), mouse_y(), 0)
> local ox, oy, oz, dx, dy, dz = ray_from_screen(mouse_x(), mouse_y())
! ray_from_screen 과 ground_at 은 to_screen_3d 의 반대로, 화면의 점에서 3D 위치를 구합니다 (클릭으로 고르기・걸어가기).
> begin_3d{ x = 0, y = 6, z = 10, pitch = -30, light = { -1, 0.4, 0.2 }, ambient = 0.3, light_color = "#FFB080" }
> shadow_3d(px, pz, 1.2, 0.5)
> particles_3d(ex, ey, ez, "explosion")
> float_text_3d("+100", ex, ey + 1, ez, "yellow")
! light 는 빛이 오는 방향, ambient 는 어두운 면의 밝기입니다. glow_3d(true) 뒤에는 빛나는 것으로 원래 색 그대로 그립니다. cube 는 pitch 와 roll 로도 기울일 수 있습니다.
> begin_3d{ x = 20, y = 20, z = 20, look_x = 0, look_y = 0, look_z = 0, ortho = 38, flat = true, outline = 3 }
! ortho 로 평행 투영이 됩니다 (내려다보는 퍼즐·시뮬레이션에. 멀리 있어도 작아지지 않음). flat 은 빛의 음영 없이 색 그대로 칠하기, outline 은 물체 가장자리와 상자 모서리에 같은 굵기의 선입니다.
## 2D 모양
- triangle(x1, y1, x2, y2, x3, y3, color) / polygon({x1, y1, x2, y2, ...}, color)
- image_part(path, sx, sy, sw, sh, x, y, w, h, color)
! polygon 은 오목한 모양도 칠할 수 있습니다 (경사진 길, 기체). image_part 는 그림의 일부를 원하는 크기로 늘립니다 (레이캐스트의 벽 등).
]==],
    online = [==[
# 온라인 대전
같은 "방"에 들어온 사람끼리 데이터를 주고받을 수 있습니다. 샘플 online에서 전부 사용합니다.
## 구조
게임끼리 직접 연결하지 않고 "중계 서버"를 거쳐 주고받습니다. 서버는 방에 온 사람에게 번호(1P, 2P...)를 붙이고, 보낸 데이터를 같은 방의 다른 사람에게 전달합니다.
! 시험만 해 볼 때는 내 컴퓨터에서 node server/relay.js를 실행하고 게임을 두 개 켭니다. 인터넷에 올리는 방법은 server/README.md에 있습니다.
## 방에 들어가기
> net_join("lobby")   -- lobby라는 방에 들어간다
! 서버 주소는 project.lua의 online_server에 씁니다 (예: online_server = "wss://hopla-relay.내이름.workers.dev"). net_join("lobby", "ws://...")처럼 바로 넘길 수도 있습니다.
! 방은 게임 제목별로 나뉘므로 다른 게임의 사람과 섞이지 않습니다. 방 하나에 16명까지입니다.
## 보내기・받기
> net_send({ kind = "pos", x = self.x, y = self.y })   -- 모두에게 보낸다
> net_send({ kind = "hit" }, 2)                         -- 2P에게만 보낸다
> function on_net_message(from, data)
>   if data.kind == "pos" then ... end
> end
! 보낼 수 있는 것은 수・문자・true/false・표입니다. 오브젝트나 함수는 보낼 수 없으니 x, y 같은 값으로 바꿔 보냅니다.
! 매 프레임 보내면 너무 많습니다. 위치라면 1초에 10〜20번이면 충분합니다. 받은 위치로 조금씩 다가가게 하면 부드럽게 보입니다.
## 사람의 출입
- on_net_connect(id) : 내가 방에 들어왔다. id는 내 번호
- on_net_join(id) : 누군가 왔다 (들어왔을 때 이미 있던 사람 몫도 불립니다)
- on_net_leave(id) : 누군가 나갔다
- on_net_error(why) : 연결 안 됨・끊김 ("full"은 만원)
## 알아보기
> net_status()   -- "offline" / "connecting" / "online" / "full" / "error"
> net_id()       -- 내 번호
> net_players()  -- 방에 있는 사람의 번호 목록 (나도 포함)
> net_is_host()  -- 내 번호가 가장 작은가
! 적이나 공처럼 "한 사람만 움직여서 모두에게 보내는" 것은 net_is_host()가 true인 사람에게 맡기면 어긋나지 않습니다.
! 중계 서버는 받은 것을 그대로 전달할 뿐, 부정행위를 막는 장치는 없습니다. 상품이나 돈이 걸린 게임에는 맞지 않습니다.
! json_encode(표)와 json_decode(문자)로 표와 JSON 문자를 서로 바꿀 수 있습니다.
]==],
    api = [==[
# 명령 목록
스크립트에서 쓸 수 있는 명령입니다. 위쪽 칸에서 검색할 수 있습니다. 예제의 "복사"를 누르면 그대로 붙여 넣을 수 있습니다. 스크립트 에디터에서 명령 위에 커서를 두고 F1을 누르면 여기로 옵니다.
! 색은 "red", "#ff8800", {255, 128, 0} 처럼 씁니다. 이름으로 쓸 수 있는 색: white black red green blue yellow orange purple pink gray skyblue brown
! 키 이름: "left" "right" "up" "down" "space" "enter" "escape" "shift" "ctrl" "a"~"z" "0"~"9" "f1"~"f12" "alt" "tab" "backspace" "delete" "home" "end" "pageup" "pagedown", 숫자 패드 "kp0"~"kp9", 기호 "-" "," "." "/" 등
]==],
    errors = [==[
# 오류 고치는 법
오류는 무서운 것이 아닙니다. Hopla는 어느 파일의 몇 번째 줄에서 무슨 일이 있었는지, 어떻게 고치면 되는지 알려 줍니다. 자주 나오는 오류를 모았습니다.
! 오류 카드의 "스크립트를 열어 고치기"를 누르면 해당 줄이 빨갛게 표시됩니다. 고치고 저장하면 게임이 저절로 다시 시작됩니다.
]==],
    keys = [==[
# 단축키
## 에디터
- Ctrl+S: 저장
- Ctrl+Z / Ctrl+Y: 되돌리기 / 다시 실행
- Ctrl+D: 선택한 오브젝트 복제
- Ctrl+C / Ctrl+X / Ctrl+V: 선택한 오브젝트 복사 / 잘라내기 / 붙여넣기 (다른 씬에도 붙여넣을 수 있습니다)
- 오브젝트를 더블클릭 (화면이나 목록에서) / 목록의 { } 를 누르기: 그 스크립트 열기
- 숫자 칸에는 식도 쓸 수 있습니다 (예: 1280/2, 100+32, (720-64)*0.5)
- Delete: 선택한 오브젝트 삭제
- 방향키: 선택한 오브젝트를 격자 한 칸씩 이동(Shift를 누르면 1씩)
- Alt를 누른 채 드래그: 격자에 맞추지 않음
- Shift를 누른 채 모서리 드래그: 비율 유지
- 휠: 확대/축소 / 오른쪽 드래그, 가운데 드래그, Space + 드래그: 화면 이동
- F5: 게임 실행 / F1: 도움말
## 스크립트 에디터
- Ctrl+S: 저장 / Ctrl+Z: 되돌리기 / Ctrl+Y: 다시 실행 / Ctrl+C: 줄 복사 / Ctrl+X: 줄 잘라내기 / Ctrl+/: 줄 주석 처리·해제 / Ctrl+V: 붙여넣기
- Shift+방향키 / Shift+Home・End / Shift+클릭: 글자 선택 (Ctrl+A 로 전체). 선택한 채로 Ctrl+C・Ctrl+X 로 복사・잘라내기, 글자를 치거나 Delete 로 바꾸기・지우기, Tab / Shift+Tab 으로 한꺼번에 들여쓰기・내어쓰기, Ctrl+/ 로 한꺼번에 주석. Esc 로 선택 해제
- Ctrl+← / Ctrl+→: 단어 단위로 이동 (Shift 도 누르면 선택) / 더블클릭: 단어 선택 / Ctrl+Backspace: 앞 단어 지우기
- Alt+↑ / Alt+↓: 줄 (선택한 줄) 을 위・아래로 이동 / Ctrl+D: 줄 (선택한 줄) 을 아래에 복제
- PageUp / PageDown: 한 화면씩 위・아래로 / Ctrl+Home / Ctrl+End: 파일의 처음・끝으로 (Shift 를 함께 누르면 선택)
- Ctrl+F: 찾기 (입력하면 검색 / Enter·F3: 다음 / Shift+Enter: 이전 / Esc: 닫기)
- Ctrl+H: 바꾸기 (위에 찾을 글자, 아래에 바꿀 글자. Tab 으로 입력칸 전환 / Enter: 하나 바꾸고 다음으로 / Ctrl+Enter 또는 「모두」: 한꺼번에 바꾸기. Ctrl+Z 로 되돌릴 수 있습니다)
- Ctrl+G: 줄로 이동 (번호를 치고 Enter)
- Tab 또는 Enter: 후보 확정 / 위아래: 선택 / Esc: 후보 닫기
- find(" / image(" / sound(" / change_scene(" / find_group(" 안에서는 오브젝트·이미지·소리·씬·그룹 이름이 후보로 나옵니다
- F1: 커서 위치의 명령 설명 열기
- Ctrl + 휠, Ctrl + / Ctrl -: 글자 크기 변경
## 게임 실행 중
- F5: 처음부터 다시 시작
- Esc: 게임 끝내기(에디터 안에서 실행 중일 때)
]==],
    faq = [==[
# 문제가 생겼을 때
## "Windows의 PC 보호" 화면이 나오고 실행되지 않는다
- Hopla와 내보낸 게임에는 유료 전자 서명이 없어서, 처음 열 때 Windows가 막을 수 있습니다
- 파란 화면에서 "추가 정보"를 누르면 "실행" 버튼이 나오니 그것을 누릅니다. 두 번째부터는 나오지 않습니다
- "실행"이 나오지 않으면 zip을 오른쪽 클릭 → "속성" → 아래의 "차단 해제"에 체크 → 확인 후 다시 압축을 풉니다
## 게임 화면이 검거나 아무것도 안 보여요
- 오브젝트가 시안색 테두리(게임 화면) 안에 있는지 확인하세요
- 인스펙터에서 "표시"에 체크되어 있는지, 불투명도가 0이 아닌지 확인하세요
## 이미지가 안 보여요
- 이미지는 images 폴더에 넣고 "images/이름.png" 처럼 씁니다. 대문자와 소문자도 맞아야 합니다
## 키를 눌러도 안 움직여요
- 오브젝트에 스크립트가 붙어 있는지 확인하세요(인스펙터의 "스크립트")
- update 안에서 self.x 등을 바꾸고 있는지 확인하세요. speed * dt 처럼 dt를 곱하면 어떤 컴퓨터에서도 같은 속도가 됩니다
## 글자가 "?"나 네모로 보여요
- 그 언어의 글꼴이 컴퓨터에 없을 수 있습니다. 프로젝트 폴더에 font.ttf 라는 이름으로 글꼴을 넣으면 게임 글자에 쓰입니다
## 도트 폰트가 번진다 / 제목만 다른 폰트로 하고 싶다
- font.ttf 를 도트 폰트로 했다면 project.lua 에 font_pixel = 32 (한 글자 높이의 도트 수) 라고 씁니다. 크기를 32·64·96… (그 배수) 로 하면 번지지 않고 그대로 확대됩니다. 폰트에 없는 글자 (일본어 등) 는 매끄러운 글자로 그립니다
- 다른 폰트는 fonts 폴더 등에 넣고 text 의 7번째에 "fonts/Tile.ttf" 처럼 넘깁니다. 씬의 글자 오브젝트는 인스펙터의 "폰트"에서 고를 수 있습니다 (씬 파일에는 font = "fonts/Tile.ttf" 로 기록됩니다)
- fonts/Tile.ttf 도 도트 폰트라면 파일마다 씁니다: font_pixel = { ["font.ttf"] = 32, ["fonts/Tile.ttf"] = 16 }
- 명조체 같은 매끄러운 폰트로 큰 제목을 그리면 선이 흐릴 때는 font_base = { ["fonts/Mincho.otf"] = 160 } (글자 그림을 만드는 크기, 16〜256. 보통 48) 라고 씁니다. 도트가 되지 않고 매끄러운 채로 선명해집니다
## 에디터가 너무 작아요 / 너무 커요
- "옵션"의 "화면 크기"와 "글자 크기"를 바꾸세요
## 게임을 다른 사람에게 주고 싶어요
- "내보내기" → "PC용"을 누르세요. export 폴더에 exe와 소재가 생깁니다. 그 폴더를 통째로(zip으로 묶어서) 주면 됩니다
- 내보낸 게임은 시작할 때 약 2초 동안 Hopla 아이콘과 "Made with Hopla" 화면이 나온 뒤 시작합니다 (클릭・키・터치로 건너뛸 수 있습니다. 에디터의 F5 에서는 나오지 않습니다)
- 게임 아이콘 (Android 홈 화면, 브라우저 탭, PC 창)은 아무것도 고르지 않으면 Hopla 아이콘입니다. 오른쪽 "프로젝트 설정"의 "아이콘"에서 images의 이미지를 고르거나, "내보내기" 화면의 아이콘 칸에 이미지를 끌어오면 바뀝니다 (project.lua의 icon = "images/my_icon.png"와 같음. 512×512 같은 정사각형이 깔끔합니다)
## 스마트폰에서 플레이하게 하고 싶어요
- "내보내기" → "스마트폰・브라우저용"을 누르면 export 폴더에 "이름-web" 폴더와 "이름-web.zip"이 생깁니다
- 그 폴더의 index.html을 더블클릭하면 PC 브라우저에서 시험할 수 있습니다
- zip을 itch.io 같은 게임 투고 사이트에 HTML 게임으로 올리고, 그 페이지를 스마트폰에서 열면 됩니다. 화면 버튼(◀ ▶ A B)은 터치하면 나타납니다
! 스마트폰의 탭은 왼쪽 클릭으로 전달되므로 on_click과 mouse_pressed()도 그대로 쓸 수 있습니다
- 손가락을 2개 이상 쓸 때 (왼손으로 이동·오른손으로 점프 등) 는 touch_count() 로 손가락 수, touch_x(i)·touch_y(i) 로 위치, touch_id(i) 로 손가락 번호 (뗄 때까지 같음), touch_pressed(i) 로 닿기 시작, touch_released(번호) 로 뗀 것을 알 수 있습니다
## Python이나 JavaScript와 쓰는 법이 다릅니다
- "같지 않다"는 ~=, "그리고・또는・아니다"는 and・or・not 입니다 (!= && || ! 는 쓸 수 없습니다)
- if a then … elseif b then … else … end (elif나 { }가 아니라 then과 end). 숫자를 셀 때는 for i = 1, 10 do … end
- 표 (리스트)는 { 1, 2, 3 }이고 1번째부터 셉니다. 길이는 #list, 추가는 table.insert(list, v)
- 문자를 잇는 것은 .. 입니다 ("점수: " .. score). x += 1은 없으므로 x = x + 1
- "아무것도 없음"은 nil, 참・거짓은 true・false (null・None・True는 쓸 수 없습니다). 오브젝트 안의 자신은 self
- 기다리기 (sleep) 대신 after(1, function() … end), 반복은 every(1, function() … end)
## 지우거나 덮어쓴 것을 되찾고 싶다
- 「되돌리기」(Ctrl+Z)로 안 될 때는 문서/Hopla/rescue 폴더를 보세요. 삭제한 씬, 드래그로 덮어쓴 이미지와 소리, Claude (MCP)가 고치기 전의 파일, 저장하지 못했을 때의 내용이 남아 있습니다
- 파일 이름 앞에 프로젝트 이름이 붙어 있습니다. 되찾을 파일을 프로젝트 폴더의 원래 자리에 복사하세요
]==],
    about = [==[
# Hopla에 대해
Hopla는 초보자도 2D 게임을 쉽게 만들 수 있도록 만든 가벼운 게임 엔진입니다. 무료로 쓸 수 있습니다(MIT 라이선스).
- 내부: raylib(그래픽, 소리, 입력), Lua 5.4(스크립트), Box2D(2D 물리)
- 만든 게임은 자유롭게 배포할 수 있습니다. 함께 들어 있는 THIRD_PARTY_LICENSES.txt에 Hopla가 쓰는 부품의 라이선스가 적혀 있습니다
## 번역 고치기 / 추가하기
hopla.exe 옆에 lang 폴더를 만들고 언어 파일(예: ko.lua)을 넣으면 그 번역이 쓰입니다. 새 언어의 파일을 넣으면 옵션의 언어 목록에 추가됩니다.
]==],
  },
  api = {
    ["tilemap"] = "글자로 쓴 지도로 타일맵을 만듭니다. 글자 하나가 한 칸입니다. tiles 로 글자별 이미지나 색을, solid 로 부딪히는 글자를 정합니다. 지도는 map 에 쓰거나 file 로 텍스트 파일을 지정합니다.",
    ["map:find"] = "지도에서 그 글자가 있는 곳의 목록 (x, y, col, row) 을 돌려줍니다. replace 는 찾은 곳을 새 글자로 바꿉니다. 코인이나 적을 놓을 때 씁니다.",
    ["map:get"] = "열과 행 (1부터) 으로 글자를 읽거나 바꿉니다. at(x, y) 는 월드 위치의 글자, cell(x, y) 는 위치를 열과 행으로 바꿉니다.",
    ["move"] = "벽에서 멈추면서 오브젝트를 움직입니다. 멈추는 곳은 solid 글자의 칸과 solid = true 인 오브젝트입니다. 반환값은 \"가로로 부딪혔는지\" \"세로로 부딪혔는지\" 입니다.",
    ["self.on_ground"] = "move 후 바닥 위에 있으면 on_ground 가 true 가 됩니다. solid = true 인 오브젝트는 move 로 움직이는 것에게 벽이나 바닥이 됩니다.",
    ["is_solid_at"] = "그 위치가 벽 (solid 칸이나 solid = true 오브젝트) 이면 true 를 돌려줍니다. 적이 낭떠러지나 벽에서 방향을 바꾸게 할 때 씁니다.",
    ["animate"] = "프레임 애니메이션을 시작합니다. 이미지 목록이나 프레임 번호 목록 (먼저 frame_w 와 frame_h 를 정함) 을 넘깁니다. fps 는 1초에 몇 프레임인지. loop 를 false 로 하면 한 번만 재생하고 done 을 부릅니다.",
    ["stop_animate"] = "애니메이션을 멈춥니다. 지금 프레임 그대로 남습니다.",
    ["self.frame"] = "한 장의 이미지를 frame_w × frame_h 로 나눴을 때 몇 번째 프레임을 보여줄지입니다 (왼쪽 위부터 가로로 1, 2, 3...).",
    ["camera"] = "카메라입니다. x, y 는 화면 가운데에 비출 곳, zoom 은 크기, rotation 은 회전 (도). 아무것도 정하지 않으면 움직이지 않습니다.",
    ["camera_follow"] = "카메라가 오브젝트를 따라갑니다. smooth 가 0 이면 바로, 1 에 가까울수록 천천히 따라갑니다. nil 을 넘기면 멈춥니다.",
    ["camera_limit"] = "카메라가 이 범위 밖을 비추지 않게 합니다. 타일맵을 넘기면 지도 크기가 됩니다.",
    ["camera_reset"] = "카메라를 원래대로 돌립니다 (따라가기・범위・줌도 해제).",
    ["to_world"] = "화면 위치와 게임 월드 위치를 서로 바꿉니다. mouse_world() 는 마우스가 가리키는 월드 위치입니다. 카메라를 움직일 때 씁니다.",
    ["draw_ui"] = "매 프레임, 카메라와 관계없이 화면 위에 그릴 때 불립니다. 점수나 체력처럼 화면에 고정할 것을 그립니다.",
    ["save"] = "값을 저장합니다. 게임을 닫아도 남습니다. 숫자・문자・true/false・표를 저장할 수 있습니다. 저장 위치는 문서/Hopla/saves 입니다.",
    ["load_save"] = "저장한 값을 읽습니다. 아직 저장하지 않았으면 default 를 돌려줍니다.",
    ["delete_save"] = "저장한 값을 지웁니다. 이름을 생략하면 전부 지웁니다. has_save 는 저장되어 있으면 true 를 돌려줍니다.",
    ["tr"] = "문장을 지금 언어로 번역해 돌려줍니다. lang/<언어>.lua 에 번역이 없으면 원문 그대로 (빠진 것은 로그에 한 번 나옵니다). {1} {2} 에는 뒤의 값이 들어갑니다.",
    ["language"] = "지금 게임 언어(\"ja\" \"en\" 등)를 돌려줍니다. set_language 로 바꾸고(저장됨), next_language 로 다음 언어로.",
    ["languages"] = "고를 수 있는 언어 목록을 돌려줍니다(원문 언어와 lang/ 에 있는 언어). language_name 은 \"English\" 같은 이름을 돌려줍니다.",
    ["language_button"] = "언어를 바꾸는 버튼을 그립니다. 누르면 다음 언어로 바꾸고 true 를 돌려주므로, 그 클릭으로 다른 조작을 하지 않게 합니다.",
    ["system_language"] = "OS(브라우저・스마트폰)의 표시 언어(\"ja\" \"en-US\" 등)를 돌려줍니다. 보통은 language 를 씁니다.",
    ["start"] = "씬이 시작될 때 한 번 호출됩니다. 처음 위치나 값을 정할 때 씁니다.",
    ["update"] = "매 프레임(1초에 약 60번) 호출됩니다. dt는 지난 프레임부터 지난 초입니다. 움직임은 여기에 씁니다.",
    ["draw"] = "오브젝트를 그린 뒤 매 프레임 호출됩니다. 점수처럼 직접 그림이나 글자를 그릴 때 씁니다.",
    ["self"] = "이 스크립트가 붙어 있는 오브젝트입니다. self.x 처럼 값을 읽거나 바꿉니다.",
    ["self.x"] = "오브젝트 왼쪽 위의 위치입니다. x는 오른쪽으로, y는 아래로 커집니다.",
    ["self.w"] = "오브젝트의 너비와 높이입니다.",
    ["self.visible"] = "false로 하면 숨겨집니다(hit는 그대로 작동합니다).",
    ["self.color"] = "색입니다. \"red\", \"#ff8800\", {255, 128, 0} 처럼 씁니다. 이미지에서는 색을 입힙니다.",
    ["self.rotation"] = "회전 각도(도)입니다. 사각형과 이미지에서 작동합니다.",
    ["self.text"] = "글자 오브젝트의 문자와 크기입니다.",
    ["self.image"] = "이미지 오브젝트의 이미지 파일과 좌우 반전 여부입니다.",
    ["self.name"] = "오브젝트의 이름입니다. find로 찾을 때 씁니다.",
    ["clear"] = "화면을 한 가지 색으로 칠합니다.",
    ["rect"] = "사각형을 그립니다. rotation(도)은 생략할 수 있습니다.",
    ["rect_line"] = "사각형의 테두리를 그립니다.",
    ["circle"] = "원을 그립니다. x, y는 중심입니다.",
    ["circle_line"] = "원의 테두리를 그립니다.",
    ["ellipse"] = "타원을 그립니다. x, y는 중심, rx는 가로 반지름, ry는 세로 반지름입니다. 그림자 등에 쓸 수 있습니다.",
    ["ellipse_line"] = "타원의 테두리를 그립니다.",
    ["line"] = "선을 그립니다.",
    ["text"] = "글자를 그립니다. size와 color는 생략할 수 있습니다. 6번째에 색을 넘기면 테두리를 그립니다. 7번째에 폰트 파일을 넘기면 그 폰트로 그립니다 (예: text(\"신사\", 110, 130, 192, \"yellow\", nil, \"fonts/Tile.ttf\")).",
    ["text_width"] = "글자의 너비를 돌려줍니다. 가운데 정렬할 때 편리합니다. 3번째에 폰트 파일을 넘기면 그 폰트로 잰 폭이 됩니다.",
    ["image"] = "이미지를 그립니다. x, y는 왼쪽 위입니다. scale을 -1로 하면 반전됩니다.",
    ["image_frame"] = "이미지 한 장을 frame_w × frame_h 칸으로 나누고, 왼쪽 위부터 가로로 세어 frame 번째 (1부터) 칸만 그립니다. scale을 -1로 하면 반전됩니다.",
    ["triangle"] = "채운 삼각형을 그립니다. 점의 순서는 어느 방향이든 괜찮습니다.",
    ["triangle_line"] = "삼각형의 테두리를 그립니다.",
    ["polygon"] = "점의 표 {x1, y1, x2, y2, ...} 를 이은 모양을 채워서 그립니다. 사다리꼴이나 오목한 모양도 됩니다.",
    ["polygon_line"] = "점의 표를 이은 모양의 테두리를 그립니다.",
    ["image_part"] = "이미지의 일부 (sx, sy, sw, sh) 를 원하는 사각형 (x, y, w, h) 으로 늘려서 그립니다. w 를 마이너스로 하면 좌우 반전됩니다.",
    ["body"] = "물리로 움직이게 할 때 적습니다. \"dynamic\"은 떨어지고 부딪히는 것, \"static\"은 움직이지 않는 바닥이나 벽, \"kinematic\"은 스크립트로 움직이는 발판입니다.",
    ["bounce"] = "물리 성질입니다. bounce (튕김 0〜1), friction (미끄러지지 않는 정도), density (무게), shape (\"box\" / \"circle\"), fixed_rotation (회전 안 함), gravity_scale (중력이 듣는 정도), bullet (빠른 탄), sensor (통과하지만 닿은 것은 앎), damping (공기 저항).",
    ["on_hit"] = "물리 오브젝트끼리 닿기 시작했을 때 불립니다. other는 상대 (타일맵이면 지도), info.speed는 부딪힌 속도, info.nx, info.ny는 상대 쪽 방향입니다.",
    ["push"] = "물리 오브젝트를 그 방향으로 툭 밉니다. 속도가 x, y만큼 늘어납니다 (점프・발사).",
    ["force"] = "물리 오브젝트를 그 방향으로 계속 밉니다. 매 프레임 불러서 씁니다 (로켓・바람・달리기).",
    ["set_velocity"] = "물리 오브젝트의 속도 (1초에 가는 점)를 정합니다. nil을 넘긴 방향은 바꾸지 않습니다.",
    ["get_velocity"] = "물리 오브젝트의 속도 vx, vy와 회전 속도 (도/초)를 돌려줍니다.",
    ["set_spin"] = "물리 오브젝트가 도는 속도 (1초에 몇 도)를 정합니다.",
    ["physics_gravity"] = "중력을 정합니다. 보통은 0, 980. 0, 0이면 무중력, 옆 방향으로도 할 수 있습니다.",
    ["hinge"] = "점 (x, y)에서 두 개를 못으로 고정해 돌 수 있게 합니다. b를 nil로 하면 화면에 고정. motor_speed (도/초)를 적으면 모터로 돕니다. 연결을 돌려줍니다.",
    ["rope"] = "두 개를 끈으로 잇습니다. b에 { x = , y = }를 넘기면 그 점에 매달립니다. spring (1〜10)을 적으면 용수철이 됩니다. 연결을 돌려줍니다.",
    ["unjoin"] = "hinge나 rope로 만든 연결을 뗍니다.",
    ["explode"] = "그 자리에서 주위의 물리 오브젝트를 날려 버립니다. radius는 닿는 넓이, power는 세기입니다.",
    ["physics_ray"] = "점1에서 점2로 선을 뻗어, 처음 닿은 물리 오브젝트와 닿은 자리 x, y를 돌려줍니다. 없으면 nil.",
    ["physics_at"] = "그 점에 있는 물리 오브젝트를 돌려줍니다. 없으면 nil.",
    ["net_join"] = "온라인 방에 들어갑니다. 같은 방 이름의 사람과 연결됩니다. server를 생략하면 project.lua의 online_server를 씁니다.",
    ["net_leave"] = "방에서 나가고 연결을 끊습니다.",
    ["net_send"] = "같은 방의 사람에게 데이터(수・문자・true/false・표)를 보냅니다. to에 번호를 쓰면 그 사람에게만 보냅니다.",
    ["on_net_message"] = "다른 사람에게서 데이터가 왔을 때 불립니다. from은 보낸 사람의 번호, data는 받은 데이터입니다.",
    ["on_net_connect"] = "방에 들어왔을 때 불립니다. id는 내 번호입니다.",
    ["on_net_join"] = "누군가 방에 왔을 때 불립니다. 내가 들어왔을 때 이미 있던 사람 몫도 불립니다.",
    ["on_net_leave"] = "누군가 방에서 나갔을 때 불립니다.",
    ["on_net_error"] = "연결이 안 되거나 끊겼을 때 불립니다. why가 \"full\"이면 만원입니다.",
    ["net_status"] = "\"offline\" / \"connecting\" / \"online\" / \"full\" / \"error\" 중 하나를 돌려줍니다.",
    ["net_id"] = "방에서의 내 번호(들어온 순서대로 1, 2, 3...)를 돌려줍니다. 들어가기 전에는 nil.",
    ["net_players"] = "방에 있는 사람의 번호 목록을 작은 순서로 돌려줍니다. 나도 포함됩니다.",
    ["net_is_host"] = "방에서 내 번호가 가장 작으면 true. 적을 움직이는 등 한 사람만 하는 처리에 씁니다.",
    ["json_encode"] = "표를 JSON 문자로 바꿉니다. json_decode는 그 반대이며, 읽을 수 없으면 nil을 돌려줍니다.",
    ["begin_3d"] = "여기서부터 3D 세계를 그립니다. x, y, z 는 카메라 위치, yaw 는 좌우 방향 (0 은 앞, 늘리면 오른쪽), pitch 는 위아래, roll 은 기울기 (도). sky 는 하늘색 {위, 지평선, 땅}, fog 는 안개 {색, 시작 거리, 끝 거리}, fov 는 보이는 넓이, far 는 보이는 거리입니다. light 는 빛이 오는 방향 {x, y, z} (해가 있는 쪽), ambient 는 빛이 닿지 않는 면의 밝기 (0~1, 보통 0.58), light_color 는 빛의 색입니다. 밤이나 노을에 씁니다. ortho = 38 로 평행 투영 (멀리 있는 것도 같은 크기. 숫자는 화면 세로에 들어가는 넓이 m). flat = true 면 빛에 의한 음영 없이 색 그대로 칠하고, outline = 3 이면 물체 가장자리와 상자 모서리에 같은 굵기 (화면 점) 의 선을 긋습니다 (색은 outline_color, 기본 \"#161616\"). look_x·look_y·look_z 를 쓰면 yaw·pitch 대신 그 점을 봅니다. near 는 보이기 시작하는 거리 (기본 0.1). 크게 하면 가까운 것이 잘리지만, 먼 바닥의 깜빡임이 줄기도 합니다.",
    ["end_3d"] = "3D 세계 그리기를 끝냅니다. begin_3d 와 짝으로 씁니다.",
    ["cube"] = "상자를 그립니다. x, y, z 는 가운데, w, h, d 는 너비・높이・깊이. yaw 로 옆으로 돌릴 수 있습니다. 면마다 밝기가 달라 입체로 보입니다. pitch 로 앞뒤로, roll 로 좌우로 기울일 수 있습니다 (지붕의 경사・쓰러지는 움직임). 돌리는 순서는 model 과 같습니다.",
    ["cube_line"] = "상자의 테두리를 그립니다.",
    ["sphere"] = "공을 그립니다. x, y, z 는 가운데입니다.",
    ["cylinder"] = "원기둥을 그립니다. x, y, z 는 가운데, h 는 높이. top_r (위 반지름) 을 0 으로 하면 원뿔이 됩니다.",
    ["plane"] = "높이 y 에 평평한 면을 그립니다 (땅・바닥・천장・수면). color2 와 tile 을 쓰면 체크 무늬가 되어 속도를 느끼기 쉽습니다.",
    ["triangle_3d"] = "3D 삼각형을 그립니다. 길이나 산의 땅, 기체 모양 등 자유로운 모양을 만들 수 있습니다.",
    ["line_3d"] = "3D 선을 그립니다. 총알 자국 등에.",
    ["billboard"] = "항상 카메라 쪽을 보는 그림을 그립니다 (적・나무・아이템 등). size 는 높이입니다. frame, frame_w, frame_h 로 한 칸만 쓸 수 있습니다.",
    ["model"] = "3D 모델 파일 (.obj / .glb / .gltf) 을 그립니다. models 폴더에 넣어서 씁니다. scale 은 크기, yaw・pitch・roll 은 방향 (도) 입니다. scale 을 {1, 4, 1} 처럼 표로 쓰면 가로·세로·깊이를 따로 늘릴 수 있습니다 (모델 방향 그대로 늘린 뒤 돌리므로, 돌려도 굵기는 그대로).",
    ["forward_3d"] = "yaw 와 pitch 방향의 '앞' 을 dx, dy, dz 로 돌려줍니다 (길이 1). 나아가거나 쏘는 방향에 씁니다.",
    ["right_3d"] = "yaw 방향에서 본 '오른쪽' 을 rx, rz 로 돌려줍니다. 옆걸음에 씁니다.",
    ["angle_3d"] = "위치1 에서 위치2 를 보기 위한 yaw 와 pitch (도) 를 돌려줍니다. 적을 플레이어 쪽으로 돌리거나 유도 미사일에 씁니다.",
    ["distance_3d"] = "두 위치 사이의 거리를 돌려줍니다.",
    ["ray_hit_cube"] = "(ox, oy, oz) 에서 (dx, dy, dz) 방향으로 직선을 뻗어 상자에 닿는 거리를 돌려줍니다. 닿지 않으면 nil. 총알이나 시선 판정에.",
    ["ray_hit_sphere"] = "직선이 공에 닿는 거리를 돌려줍니다. 닿지 않으면 nil. FPS 총알 판정에.",
    ["hit_cube"] = "두 상자 (가운데와 너비・높이・깊이) 가 겹치면 true 를 돌려줍니다.",
    ["hit_sphere"] = "두 공이 겹치면 true 를 돌려줍니다.",
    ["to_screen_3d"] = "3D 위치가 화면의 어디에 보이는지 sx, sy 로 돌려줍니다 (카메라 뒤면 nil). 마지막 begin_3d 의 카메라를 쓰므로 draw_ui 안에서 씁니다.",
    ["ray_from_screen"] = "화면의 점 (sx, sy) 을 지나는 3D 선을 ox, oy, oz (시작) 와 dx, dy, dz (방향, 길이 1) 로 돌려줍니다. to_screen_3d 의 반대입니다. ray_hit_cube 등에 그대로 넘기면 클릭한 물체를 고를 수 있습니다. 마지막 begin_3d 의 카메라를 씁니다.",
    ["ground_at"] = "화면의 점 (sx, sy) 아래 땅의 위치를 x, z 로 돌려줍니다. height 는 땅의 높이 (생략하면 0). 하늘을 가리키면 nil. 클릭한 곳으로 걸어가게 할 때 씁니다.",
    ["particles_3d"] = "3D 위치에 파티클을 냅니다. 종류는 particles 와 같습니다 (\"explosion\" \"sparks\" \"smoke\" \"dust\" \"confetti\" \"hit\" \"magic\" \"fire\" \"bubbles\" \"hearts\"). 색과 개수는 생략할 수 있습니다. 알갱이는 다음 end_3d 때 그 3D 그림 안에 그려집니다.",
    ["float_text_3d"] = "3D 위치에서 위로 둥실 떠올라 사라지는 글자를 냅니다 (점수・대미지 등). 글자는 3D 그림 위에 겹칩니다.",
    ["glow_3d"] = "glow_3d(true) 뒤에 그린 것은 빛의 방향이나 어두움에 어두워지지 않고 원래 색으로 그려집니다 (빛나는 것・네온・램프). glow_3d(false) 로 되돌립니다. begin_3d 마다 false 로 돌아갑니다.",
    ["shadow_3d"] = "땅에 떨어지는 둥근 그림자를 그립니다. size 는 지름, darkness 는 진하기 (0~1, 생략하면 0.5), y 는 땅의 높이 (생략하면 0). 물체보다 먼저 (땅 바로 뒤에) 그립니다.",
    ["mouse_lock"] = "true 로 마우스를 숨기고 창 밖으로 나가지 않게 합니다 (FPS 에서 둘러볼 때). false 로 되돌립니다.",
    ["mouse_move"] = "앞 프레임부터 마우스가 움직인 양 mx, my 를 돌려줍니다. mouse_lock 중에도 쓸 수 있습니다.",
    ["image_size"] = "이미지의 너비와 높이를 돌려줍니다.",
    ["key"] = "키를 누르고 있는 동안 true입니다.",
    ["key_pressed"] = "키를 누른 순간에만 true입니다. 점프나 결정에 좋습니다.",
    ["key_released"] = "키를 뗀 순간에만 true입니다.",
    ["mouse_x"] = "마우스 위치를 게임 화면 좌표로 돌려줍니다.",
    ["mouse_y"] = "마우스의 y 위치를 돌려줍니다.",
    ["mouse"] = "마우스 버튼을 누르고 있는 동안 true입니다. button은 \"left\" \"right\" \"middle\"(생략하면 왼쪽).",
    ["mouse_pressed"] = "마우스 버튼을 누른 순간에만 true입니다.",
    ["mouse_over"] = "마우스가 오브젝트 위에 있으면 true입니다. 버튼 만들기에 편리합니다.",
    ["touch_count"] = "화면을 터치하고 있는 손가락 수를 돌려줍니다.",
    ["touch_x"] = "i번째 손가락의 위치를 게임 화면 좌표로 돌려줍니다.",
    ["touch_y"] = "i번째 손가락의 y 위치를 돌려줍니다.",
    ["touch_id"] = "i 번째 손가락의 번호를 돌려줍니다. 같은 손가락은 뗄 때까지 같은 번호입니다 (i 의 순서는 다른 손가락을 떼면 바뀝니다). 이동과 점프를 다른 손가락으로 누를 때 등 손가락을 구별할 때 씁니다.",
    ["touch_pressed"] = "i 번째 손가락이 이 프레임에 닿기 시작했을 때만 true 를 돌려줍니다. 누른 채 미끄러진 손가락은 true 가 되지 않습니다.",
    ["touch_released"] = "번호 id 의 손가락 (touch_id 로 기억한 번호) 이 이 프레임에 떨어졌을 때만 true 를 돌려줍니다. 번호를 빼면 어느 손가락이든 떨어지면 true 입니다.",
    ["find"] = "이름으로 오브젝트를 찾습니다. 없으면 nil입니다.",
    ["find_all"] = "그 이름의 오브젝트를 모두 테이블로 돌려줍니다.",
    ["find_group"] = "그 그룹에 속한 오브젝트를 모두 표로 돌려줍니다. 이름이 다른 오브젝트 (박쥐와 버섯 등) 를 한꺼번에 다룰 수 있습니다.",
    ["in_group"] = "오브젝트가 그 그룹에 들어 있으면 true 를 돌려줍니다.",
    ["self.group"] = "오브젝트의 그룹. \"enemy\" 처럼 글자로 붙입니다. 공백으로 구분하면 여러 개 넣을 수 있습니다 (\"enemy boss\").",
    ["spawn"] = "오브젝트를 복사해서 만듭니다(총알이나 적 등). 이름이나 오브젝트를 넘깁니다.",
    ["remove"] = "오브젝트를 지웁니다.",
    ["hit"] = "두 오브젝트가 겹치면 true입니다(사각형 충돌 판정).",
    ["hit_circle"] = "두 원이 겹치면 true입니다.",
    ["change_scene"] = "다른 씬으로 바꿉니다.",
    ["current_scene"] = "지금 씬의 이름을 돌려줍니다.",
    ["sound"] = "효과음을 재생합니다. volume은 0~1(생략하면 1). pitch 는 음의 높이 (1 이 보통, 2 면 한 옥타브 위, 0.5 면 아래). 같은 소리를 연달아 내도 앞의 소리가 끊기지 않고 겹칩니다 (9 개까지).",
    ["music"] = "음악을 반복 재생합니다.",
    ["stop_music"] = "음악을 멈춥니다.",
    ["pause_music"] = "음악을 지금 위치에서 멈춥니다. resume_music() 으로 거기서부터 이어집니다. 멈춘 동안 music 으로 같은 곡의 음량을 바꿔도 멈춘 채입니다.",
    ["resume_music"] = "pause_music() 으로 멈춘 음악을 멈춘 위치부터 이어서 틉니다.",
    ["music_time"] = "지금 곡의 몇 초째인지 돌려줍니다 (곡이 없으면 0). 리듬 게임이나 연출을 곡에 맞출 때 씁니다.",
    ["width"] = "게임 화면의 너비와 높이를 돌려줍니다.",
    ["height"] = "게임 화면의 높이를 돌려줍니다.",
    ["time"] = "게임이 시작된 뒤 지난 초를 돌려줍니다.",
    ["fps"] = "1초당 프레임 수를 돌려줍니다.",
    ["random"] = "a부터 b까지의 정수를 돌려줍니다. random()만 쓰면 0~1의 소수입니다.",
    ["print"] = "값을 화면 왼쪽 아래와 로그에 표시합니다. 동작을 확인할 때 편리합니다.",
    ["quit"] = "게임을 끝냅니다.",
    ["if"] = "조건이 참일 때만 실행합니다. 비교는 == ~= < > <= >=.",
    ["for"] = "정해진 횟수만큼 반복합니다.",
    ["while"] = "조건이 참인 동안 반복합니다. 끝나지 않으면 게임이 멈추니 조심하세요.",
    ["local"] = "변수를 만듭니다. local을 붙이면 그 파일 안에서만 쓸 수 있습니다.",
    ["function"] = "직접 함수(명령)를 만듭니다.",
    ["math.floor"] = "소수점 아래를 버리고 정수로 만듭니다.",
    ["math.abs"] = "절댓값(마이너스를 뗀 값)을 돌려줍니다.",
    ["math.min"] = "작은 쪽 / 큰 쪽 값을 돌려줍니다. 화면 밖으로 나가지 않게 할 때 편리합니다.",
    ["math.sin"] = "흔들흔들 움직이게 할 때 씁니다.",
    ["tostring"] = "숫자를 문자로 / 문자를 숫자로 바꿉니다.",
    ["ipairs"] = "테이블의 항목을 차례로 꺼냅니다.",
    ["table.insert"] = "테이블에 추가 / 테이블에서 삭제합니다.",
    ["table.sort"] = "표를 정렬합니다. 비교 함수는 a 를 앞에 두고 싶을 때만 true 를 돌려줍니다 (<= 는 쓰지 않기).",
    ["table.concat"] = "표 안의 문자와 숫자를 sep 를 사이에 두고 하나의 문자로 잇습니다.",
    ["on_click"] = "오브젝트를 클릭했을 때 호출됩니다 (누른 뒤 움직이지 않고 뗐을 때). 버튼 만들기에 편리합니다.",
    ["on_mouse_enter"] = "마우스가 오브젝트 위에 올라갔을 때 / 벗어났을 때 호출됩니다.",
    ["on_drag_start"] = "드래그를 시작할 때 / 드래그하는 동안 계속 호출됩니다. draggable = true 인 것만 해당합니다.",
    ["on_drop"] = "드래그해서 놓았을 때 호출됩니다. other 는 아래에 있던 오브젝트 (없으면 nil).",
    ["self.scale"] = "크기 배율 (1 이 보통). 가운데를 중심으로 커지고 작아집니다.",
    ["self.alpha"] = "투명도. 0 이면 보이지 않고 1 이면 보통.",
    ["self.z"] = "겹치는 순서. 클수록 앞에 그려지고 마우스에도 먼저 반응합니다.",
    ["self.draggable"] = "true 로 하면 마우스로 드래그할 수 있습니다. dragging 은 드래그 중에만 true.",
    ["self.hovered"] = "마우스가 올라가 있는 동안 true 입니다 (마우스로 만질 수 있는 것만).",
    ["self.shadow"] = "그림자, 그리고 테두리의 색과 두께 (사각형과 이미지).",
    ["self.outline"] = "글자 오브젝트의 테두리 색.",
    ["tween"] = "값을 부드럽게 바꿉니다. 초, 움직임 (\"out\" \"back\" 등), 끝났을 때의 함수는 생략할 수 있습니다.",
    ["after"] = "지정한 초가 지나면 함수를 한 번 실행합니다.",
    ["every"] = "지정한 초마다 함수를 반복해서 실행합니다. 멈출 때는 돌려받은 값의 :stop().",
    ["bounce"] = "통통 튀게 합니다. 클릭했을 때의 손맛에 좋습니다.",
    ["stop_tweens"] = "그것의 tween 을 모두 멈춥니다.",
    ["is_moving"] = "tween 으로 움직이는 중이면 true.",
    ["ease"] = "움직임 곡선만 계산합니다 (t 는 0~1).",
    ["lerp"] = "a 와 b 사이의 값을 돌려줍니다 (t 가 0 이면 a, 1 이면 b).",
    ["screen_effect"] = "화면 전체에 효과를 겁니다. \"crt\" \"pixel\" \"vignette\" \"bloom\" \"wave\" \"rgb\" \"gray\" \"sepia\" \"invert\" \"blur\" \"dither\" \"green4\" \"onebit\" \"vhs\" \"grain\" \"glitch\" \"hurt\" \"night\" \"ink\", \"none\" 이면 끕니다.",
    ["background_effect"] = "움직이는 배경을 띄웁니다. \"swirl\" \"waves\" \"dots\" \"stripes\" \"gradient\" \"stars\" \"fog\" \"grid\" \"checker\", \"none\" 이면 끕니다.",
    ["shake"] = "화면을 흔듭니다. 세기 (8) 와 초 (0.3) 는 생략할 수 있습니다.",
    ["flash"] = "화면을 그 색으로 한순간 번쩍이게 합니다.",
    ["fade_out"] = "화면을 점점 어둡게 / 다시 밝게 합니다. 끝났을 때의 함수를 넘길 수 있습니다.",
    ["fade_in"] = "어두운 화면에서 점점 밝게 합니다. 씬을 시작할 때 좋습니다.",
    ["float_text"] = "둥실 떠올랐다가 사라지는 글자를 띄웁니다. 점수 표시 등에 좋습니다.",
    ["set_alpha"] = "앞으로 그릴 것의 투명도를 정합니다 (0~1). 다 그리면 1 로 돌려놓습니다.",
    ["arrange_hand"] = "카드를 부채꼴로 늘어놓습니다. selected = true 인 카드는 조금 올라갑니다.",
    ["arrange_row"] = "왼쪽부터 가로 한 줄로 늘어놓습니다.",
    ["arrange_grid"] = "격자 모양으로 늘어놓습니다.",
    ["shuffle"] = "목록의 순서를 뒤섞습니다 (카드 더미를 섞을 때).",
    ["pick"] = "목록에서 하나를 무작위로 고릅니다.",
    ["remove_from"] = "목록에서 그것을 빼냅니다.",
    ["contains"] = "목록에 그것이 들어 있으면 true.",
    ["object_at"] = "그 위치에서 가장 앞에 있는 오브젝트를 돌려줍니다.",
    ["dragging_object"] = "지금 드래그 중인 오브젝트를 돌려줍니다 (없으면 nil).",
    ["send"] = "다른 오브젝트의 스크립트에 있는 함수를 호출합니다.",
    ["particles"] = "그 자리에 파티클을 냅니다. 종류는 \"explosion\" \"sparks\" \"smoke\" \"dust\" \"confetti\" \"hit\" \"magic\" \"fire\" \"bubbles\" \"hearts\". 색과 개수는 생략할 수 있습니다.",
    ["emitter"] = "오브젝트에서 파티클을 계속 냅니다. :stop() 으로 멈춥니다. 오브젝트가 사라지면 자동으로 멈춥니다.",
    ["weather"] = "화면 전체에 \"rain\"(비) \"snow\"(눈) \"petals\"(꽃잎) \"leaves\"(낙엽) 를 내리게 합니다. 두 번째는 양 (1 이 보통). \"none\" 이면 멈춥니다.",
    ["impact"] = "흔들림, 히트스톱, 불꽃을 한 번에 냅니다. power 를 크게 하면 충격파도 나옵니다.",
    ["hit_stop"] = "정한 초만큼 게임을 멈춰 맞았을 때의 무게감을 냅니다 (0.05〜0.1 정도).",
    ["hit_flash"] = "오브젝트를 한순간 하얗게 (또는 정한 색으로) 빛나게 합니다.",
    ["blink"] = "오브젝트를 깜빡이게 합니다. 맞은 뒤 무적 시간 등에 씁니다.",
    ["dissolve"] = "오브젝트가 녹듯이 사라집니다. 함수를 넘기면 지우지 않고 끝났을 때 그 함수를 부릅니다.",
    ["shockwave"] = "그 자리에서 물결 같은 충격파가 퍼집니다. 크기, 세기, 초를 고를 수 있습니다.",
    ["darkness"] = "화면을 어둡게 합니다 (0〜1, 0 이면 원래대로). 두 번째는 어둠의 색. light 나 self.light 가 있는 곳만 밝아집니다.",
    ["light"] = "그 자리를 1프레임만 비춥니다. update 나 draw 안에서 매번 부릅니다. flicker 를 1 로 하면 불처럼 일렁입니다.",
    ["self.light"] = "빛의 반경. darkness 일 때 이 오브젝트 주변이 밝아집니다. light_flicker = true 면 일렁입니다.",
    ["self.trail"] = "true (또는 남길 개수) 면 움직인 뒤에 잔상이 남습니다.",
    ["self.ui"] = "true 면 어둠 (darkness) 위에 그려지고 마우스로도 맨 앞이 됩니다. 점수나 버튼용.",
  },
  err = {
    fullwidth = { "전각 문자가 섞여 있습니다", "명령이나 기호가 있어야 할 곳에 전각 공백이나 전각 기호(（ ） ＝ ” 등)가 있습니다. Lua는 반각 문자만 읽을 수 있습니다.", "그 줄의 전각 공백이나 기호를 반각으로 다시 입력하세요. 스크립트 에디터에서는 전각 문자가 빨간 배경으로 표시됩니다." },
    call_nil_global = { "\"{name}\" 라는 명령은 없습니다", "{name}(...)을 호출했지만 그런 이름의 함수가 없습니다. 오타나 대소문자 차이가 흔한 원인입니다.", "철자를 확인하세요. 직접 만든 함수라면 function {name}() ... end 가 호출하는 곳보다 위에 있는지 확인하세요." },
    call_nil_field = { "\"{name}\" 라는 함수가 없습니다", "무언가.{name}(...)을 호출했지만 그 안에 {name} 함수가 없습니다.", "철자, . 과 : 의 차이, 그리고 그 오브젝트에 정말 그 함수가 있는지 확인하세요." },
    call_nil = { "비어 있는 것(nil)을 호출했습니다", "함수로 호출한 것이 nil(빈 값)이었습니다.", "호출한 이름의 철자와 함수가 있는지 확인하세요." },
    call_value = { "함수가 아닌 것을 호출했습니다", "숫자나 문자 등 함수가 아닌 것 뒤에 ( )를 붙였습니다.", "변수와 함수의 이름이 겹치지 않는지 확인하세요." },
    index_nil = { "\"{name}\" 이(가) 비어 있습니다(nil)", "{name}.xxx 처럼 {name}에서 값을 꺼내려 했지만 {name}에 아무것도 없습니다(nil). find가 찾지 못했을 때 자주 생깁니다.", "{name}에 값이 들어 있는지 확인하세요. find를 쓸 때는 if {name} then ... end 처럼 찾았을 때만 쓰세요." },
    index_nil_result = { "nil에서 값을 꺼내려 했습니다", "find(\"이름\").text 처럼 썼지만 그 이름의 오브젝트를 찾지 못해 nil이었습니다.", "씬의 오브젝트 이름과 find에 쓴 이름이 정확히 같은지(대소문자, 공백까지) 확인하세요." },
    find_nil = { "\"{name}\"라는 이름의 오브젝트를 찾을 수 없습니다", "find(\"{name}\")로 찾았지만 지금 씬에 그 이름의 오브젝트가 없어서 nil이 되었고, 거기서 값을 꺼내려고 했습니다.", "왼쪽 \"오브젝트\" 목록의 이름과 find에 쓴 이름이 같은지(대소문자·공백까지) 확인하세요. 사라질 수 있는 오브젝트라면 if 오브젝트 then ... end 처럼 찾았을 때만 쓰세요." },
    index_value = { "테이블이 아닌 것에서 값을 꺼내려 했습니다", "숫자나 문자에 .xxx 나 [ ]를 썼습니다.", "print로 변수 안에 무엇이 들어 있는지 표시해 보세요." },
    arith_nil = { "빈 값(nil)으로 계산했습니다", "덧셈이나 곱셈에 쓴 값 하나가 nil(빈 값)이었습니다. 아직 값을 넣지 않은 변수나 이름을 잘못 쓴 변수에서 자주 생깁니다.", "start() 등에서 먼저 변수에 숫자를 넣으세요(local speed = 300). 철자도 확인하세요." },
    arith_string = { "문자로 계산했습니다", "\"10\" 같은 문자를 숫자처럼 계산하고 있습니다.", "tonumber(\"10\")으로 먼저 숫자로 바꾸세요. 문자를 이을 때는 + 대신 .. 을 씁니다." },
    arith_other = { "계산할 수 없는 값으로 계산했습니다", "테이블이나 true / false로 덧셈 등을 하고 있습니다.", "계산에 쓰는 변수에 무엇이 들어 있는지 확인하세요." },
    concat = { ".. 으로 이을 수 없는 것을 이으려 했습니다", ".. 으로 이은 값 중에 nil이나 테이블이 있습니다.", "이을 수 있는 것은 숫자와 문자뿐입니다. 잘 모르겠다면 tostring(값)이 안전합니다." },
    compare = { "비교할 수 없는 것끼리 비교했습니다", "숫자와 nil, 또는 숫자와 문자를 < 나 > 로 비교했습니다.", "양쪽 모두 숫자인지 확인하세요. nil이라면 먼저 숫자를 넣으세요." },
    compare_nil = { "빈 (nil) 값을 비교했습니다", "이 줄에서 < 나 > 로 비교한 값 ({name}) 중에 nil (아무것도 없음) 이 있었습니다. 아직 값을 넣지 않은 변수나 철자를 틀린 이름에서 자주 일어납니다.", "비교하기 전에 숫자를 넣어 두세요 (예: start() 에서 self.hp = 3). 이름의 철자도 확인하세요. print 로 값을 표시하면 어느 것이 nil 인지 알 수 있습니다." },
    length = { "길이가 없는 것에 # 을 썼습니다", "# 으로 잰 것이 nil이나 숫자였습니다.", "# 은 테이블과 문자에 씁니다. 값이 들어 있는지 확인하세요." },
    end_missing_at = { "end가 부족합니다", "{name}번째 줄에서 시작한 function / if / for 를 닫는 end가 없습니다.", "{name}번째 줄에서 시작한 블록 끝에 end를 쓰세요. function, if, for, while 마다 end가 하나씩 필요합니다." },
    end_missing = { "end가 부족합니다", "function / if / for 를 닫는 end가 없습니다.", "블록 끝에 end를 쓰세요. function, if, for, while 마다 end가 하나씩 필요합니다. 들여쓰기를 맞추면 찾기 쉽습니다." },
    end_extra = { "end가 너무 많습니다", "닫을 것이 없는 end가 있습니다.", "그 줄의 end를 지우거나, 위쪽에 if / function 이 빠지지 않았는지 확인하세요." },
    eof_expected = { "남는 것이 있습니다", "스크립트가 끝나야 할 곳에 무언가 쓰여 있습니다. 대개 end가 너무 많은 경우입니다.", "그 줄 근처의 end와 기호를 확인하세요." },
    op_assign = { "Lua에는 {name} 이 없습니다", "\"{name}\" 은 다른 언어의 문법이라 Lua에서는 쓸 수 없습니다.", "x {name} 1 대신 x = x + 1 처럼 쓰세요 (- * / 도 같습니다)." },
    op_incr = { "Lua에는 ++ 이 없습니다", "\"++\" 로 1을 더하는 문법은 Lua에서 쓸 수 없습니다.", "x++ 대신 x = x + 1 이라고 쓰세요." },
    op_neq = { "\"같지 않다\"는 ~= 로 씁니다", "\"!=\" 는 다른 언어의 문법이라 Lua에서는 쓸 수 없습니다.", "if a != b then 을 if a ~= b then 으로 고치세요." },
    op_eq3 = { "\"같다\"는 == 로 씁니다", "\"===\"는 다른 언어의 표기로, Lua에서는 쓸 수 없습니다.", "if a === b then 을 if a == b then 으로 고치세요." },
    op_ternary = { "Lua에는 ? : 가 없습니다", "\"조건 ? A : B\"는 다른 언어의 표기로, Lua에서는 쓸 수 없습니다.", "x = 조건 and A or B 라고 씁니다 (예: x = hp > 0 and \"OK\" or \"NG\"). A가 nil이나 false일 수 있으면 if … then … else … end 를 쓰세요." },
    trailing_comma = { "괄호 앞에 쉼표가 남아 있습니다", "f(a, b,) 처럼 마지막 값 뒤에 쉼표가 있습니다. Lua의 괄호 안에서는 마지막에 쉼표를 쓸 수 없습니다.", "마지막 쉼표를 지워 f(a, b) 로 하세요. 표 { } 안에서는 마지막 쉼표도 괜찮습니다." },
    op_brace = { "Lua에서는 { } 로 블록을 감싸지 않습니다", "다른 언어는 { } 로 감싸지만 Lua는 \"then … end\", \"do … end\", \"function … end\" 로 감쌉니다. { } 는 표를 만들 때만 씁니다.", "function update(dt) { … } 는 function update(dt) … end 로, if a then { … } 는 if a then … end 로 고치세요." },
    else_if = { "else if 는 elseif 한 단어로 씁니다", "else if 로 띄어 쓰면 else 안에 새 if 가 생겨서 end 가 하나 모자라게 됩니다.", "else if 를 elseif (띄어쓰기 없이) 로 고치세요." },
    op_and = { "\"그리고\"는 and 로 씁니다", "\"&&\" 는 다른 언어의 문법이라 Lua에서는 쓸 수 없습니다.", "if a && b then 을 if a and b then 으로 고치세요." },
    op_or = { "\"또는\"은 or 로 씁니다", "\"||\" 는 다른 언어의 문법이라 Lua에서는 쓸 수 없습니다.", "if a || b then 을 if a or b then 으로 고치세요." },
    op_not = { "\"아니다\"는 not 으로 씁니다", "\"!\" 는 다른 언어의 문법이라 Lua에서는 쓸 수 없습니다.", "if !a then 을 if not a then 으로 고치세요." },
    index_key_nil = { "표의 키가 nil 입니다", "표[키] = 값 의 \"키\"가 nil (아무것도 없음) 입니다.", "키로 쓰는 변수에 값이 들어 있는지 확인하세요. 이름 오타도 nil 이 됩니다." },
    index_nan = { "표의 키가 NaN(숫자가 아닌 숫자)입니다", "표[키] = 값 의 '키'가 0/0 같은 계산에서 생긴 NaN 입니다. NaN 은 키로 쓸 수 없습니다.", "키를 계산하는 식을 확인하세요. 0 으로 나누지 않았는지, 아직 0 인 폭이나 크기로 나누지 않았는지 봅니다 (예: grid[math.floor(x / size)] 의 size)." },
    div_zero = { "0으로 나누고 있습니다", "// 나 % 로 0으로 나누려고 했습니다. 0으로는 나눌 수 없습니다.", "나누기 전에 나누는 수가 0이 아닌지 if 로 확인하세요." },
    then_eq = { "비교에는 == 을 씁니다", "if 안에서 = 을 썼습니다. = 은 \"넣기\", == 은 \"비교\"입니다.", "if a = 1 then 을 if a == 1 then 으로 고치세요." },
    then_missing = { "then이 빠졌습니다", "if와 elseif는 조건 뒤에 then이 필요합니다.", "if 조건 then ... end 형태인지 확인하세요." },
    do_missing = { "do가 빠졌습니다", "for와 while 뒤에는 do가 필요합니다.", "for i = 1, 10 do ... end 형태인지 확인하세요." },
    unfinished_string = { "문자열이 닫히지 않았습니다", "\" 로 시작한 문자가 줄 끝까지 닫히지 않았습니다.", "문자 끝에 \" 를 붙이세요. 전각 ” 가 아닌지도 확인하세요." },
    paren_missing = { ") 가 부족합니다", "( 로 연 괄호가 닫히지 않았습니다.", "( 와 ) 의 개수가 같은지 확인하세요." },
    brace_missing = { "} 가 부족합니다", "{ 로 시작한 테이블이 닫히지 않았습니다.", "{ 와 } 의 개수가 같은지 확인하세요. 안의 항목은 , 로 구분합니다." },
    eq_expected = { "쓰는 법이 잘못되었습니다", "이름 뒤에 = 이 와야 할 곳에 다른 것이 있습니다. 명령의 오타나 ( ) 를 빠뜨린 것이 흔한 원인입니다.", "그 줄의 명령 철자와 ( ) 가 있는지 확인하세요." },
    func_args = { "함수 호출에 ( ) 가 없습니다", "함수 호출에 ( ) 가 없습니다.", "이름 뒤에 ( ) 를 붙이세요. 예: self:jump 가 아니라 jump()" },
    name_expected = { "여기에는 이름이 와야 합니다", "local이나 function 뒤에는 이름이 필요합니다. 이름은 숫자로 시작하거나 기호를 넣을 수 없습니다.", "이름은 영문자나 _ 로 시작하세요(예: speed, enemy_count)." },
    malformed_number = { "숫자를 잘못 썼습니다", "숫자와 문자가 붙어 있는 등 숫자로 읽을 수 없습니다.", "숫자는 1.5나 100처럼 씁니다. 이름은 숫자로 시작할 수 없습니다." },
    unexpected_symbol = { "쓰는 법이 이상합니다", "있으면 안 되는 곳에 기호나 단어가 있습니다.", "그 줄과 바로 윗줄의 괄호와 기호를 확인하세요. 전각 문자가 섞여 있지 않은지도 확인하세요." },
    elif = { "Lua 에는 elif 가 없습니다", "Python 의 elif 는 Lua 에서 elseif 라고 씁니다 (else 와 if 를 띄우지 않고 한 단어로).", "elif 를 elseif 로 바꾸세요. 예: if a then ... elseif b then ... end" },
    slash_comment = { "Lua 에서는 // 주석을 쓸 수 없습니다", "Lua 의 // 는 \"나눈 뒤 소수점 아래를 버리는\" 계산입니다. 그래서 // 뒤의 말이 변수로 읽혀서 에러가 났습니다.", "Lua 의 주석은 -- 로 씁니다. 예: x = 1 -- 여기는 설명" },
    square_list = { "리스트는 [ ] 가 아니라 { } 로 만듭니다", "[1, 2, 3] 같은 표기는 다른 언어의 리스트입니다. Lua 에서는 표(테이블)를 { } 로 만듭니다.", "{ 1, 2, 3 } 처럼 { } 로 쓰세요. 값을 꺼낼 때는 list[1] 처럼 [ ] 를 씁니다 (1 부터 셉니다)." },
    return_last = { "return 뒤에 문장을 썼습니다", "Lua 에서 return 은 그 블록(함수나 if 안)의 마지막에 써야 합니다. return 뒤에 문장이 이어져서, 거기에 end 가 와야 한다고 나왔습니다.", "return 을 마지막 줄로 옮기거나, 중간에 빠져나가려면 if 조건 then return end 처럼 if 로 감싸세요." },
    stack_overflow = { "함수가 자기 자신을 계속 호출합니다", "함수가 자기 자신을 계속 호출해서 멈추지 않았습니다.", "함수가 자기 자신을 호출하고 있지 않은지, 멈추는 조건이 있는지 확인하세요." },
    bad_escape = { "문자 안의 \\ 사용법이 틀렸습니다", "\"...\" 안의 \\ 는 \\n (줄바꿈) 같은 특별한 표기의 시작입니다. \"C:\\Users\" 처럼 쓰면 모르는 표기라서 멈춥니다.", "\\ 를 두 개 겹쳐 \\\\ 로 쓰거나 / 를 쓰세요 (예: \"images/player.png\")." },
    unfinished_long = { "[[ 나 --[[ 가 닫히지 않았습니다", "[[ 로 시작한 긴 문자열이나 --[[ 로 시작한 긴 주석의 끝 ]] 이 없습니다.", "표시된 줄에서 시작하는 [[ 에 짝이 되는 ]] 를 쓰세요." },
    break_outside = { "break 가 반복 밖에 있습니다", "break 는 for 나 while 반복을 중간에 빠져나오는 명령인데, 반복 안에 있지 않습니다.", "함수를 중간에 끝낼 때는 return 을 쓰세요. 반복을 빠져나오려면 break 를 for ... end 안에 쓰세요." },
    no_int = { "정수가 필요한 곳에 소수를 넘겼습니다", "횟수나 위치처럼 정수여야 하는 곳에 1.5 같은 소수가 들어 있습니다.", "math.floor(값) 으로 내림하거나, 정수가 되도록 계산을 고치세요." },
    too_many_locals = { "local 이 너무 많습니다", "한 함수 (또는 파일의 가장 바깥) 에서 쓸 수 있는 local 은 200 개까지입니다.", "관련된 값은 표에 넣으세요 (예: local enemy = { x = 0, y = 0, hp = 3 }). 긴 처리는 함수로 나누세요." },
    const_assign = { "바꿀 수 없는 값 「{name}」을 바꾸려 했습니다", "<const> 를 붙인 local 은 나중에 값을 바꿀 수 없습니다.", "값을 바꾸려면 <const> 를 빼세요." },
    concat_list = { "table.concat 안에 {name} 이(가) 들어 있습니다", "table.concat 으로 이을 수 있는 것은 문자와 숫자뿐입니다. 표, nil, true/false 는 이을 수 없습니다.", "잇기 전에 내용을 확인하세요. 오브젝트 목록이라면 이름만 모은 표를 만든 뒤 table.concat 에 넘깁니다 (예: names[#names+1] = o.name)." },
    sort_order = { "table.sort 의 비교 함수가 잘못되었습니다", "비교 함수는 a 를 b 보다 앞에 두고 싶을 때만 true 를 돌려줘야 합니다. <= 나 >= 를 쓰거나 항상 true 를 돌려주면 순서를 정할 수 없어 이 에러가 납니다.", "function(a, b) return a.score > b.score end 처럼 < 나 > 로 비교하세요 (같은 값이면 false)." },
    insert_args = { "table.insert 에 넘긴 값의 개수가 다릅니다", "table.insert 는 (표, 값) 이나 (표, 위치, 값) 형태만 됩니다. 값을 두 개 이상 한 번에 넣거나 표만 넘기면 이 에러가 납니다.", "하나씩 넣으세요 (예: table.insert(list, a) table.insert(list, b)). x 와 y 를 함께 넣으려면 표로 묶습니다: table.insert(list, { x = 1, y = 2 })." },
    pos_bounds = { "{name} 의 위치가 표 밖입니다", "table.insert 의 위치는 1 부터 \"길이+1\" 까지, table.remove 는 1 부터 \"길이\" 까지입니다. 더 큰 번호나 0 을 넘기면 이 에러가 납니다.", "끝에 넣으려면 위치를 빼고 table.insert(list, v) 로 씁니다. 지우기 전에 #list 로 길이를 확인하세요." },
    bad_arg_nil = { "\"{name}\" 에 값이 부족합니다", "{name}(...)에 넘긴 {arg}번째 값이 nil(아직 아무것도 들어 있지 않음)이거나 빠져 있습니다. 변수 이름의 오타나, 값을 넣기 전에 쓰는 것이 흔한 원인입니다.", "명령 목록에서 {name} 쓰는 법을 확인하고 필요한 값을 모두 넘기세요." },
    bad_arg = { "\"{name}\" 에 넘긴 값의 종류가 다릅니다", "{name}(...)에 숫자가 와야 할 곳에 문자가 오는 등 종류가 다른 값이 왔습니다.", "명령 목록에서 {name} 쓰는 법을 확인하세요." },
    bad_arg_range = { "\"{name}\" 에 넘긴 값이 범위를 벗어났습니다", "{name}(...) 에 넘긴 {arg}번째 값은 종류(숫자 등)는 맞지만, 쓸 수 있는 크기의 범위를 벗어났습니다 (음수나 너무 큰 수 등).", "print 로 그 값이 얼마인지 확인하고, 쓸 수 있는 범위 안에 들어가게 하세요." },
    for_number = { "for의 숫자가 이상합니다", "for i = a, b do 에서 a나 b가 숫자가 아닙니다(nil 등).", "for에 쓰는 값이 숫자인지 확인하세요." },
    for_syntax = { "for를 쓰는 방법이 다릅니다", "Lua의 for는 다른 언어의 for i = 1 to 10, for (i = 0; i < 10; i++), 1..10, for i in 10 처럼 쓰지 않습니다.", "숫자를 셀 때는 for i = 1, 10 do … end (시작, 끝을 쉼표로). 표의 내용을 차례로 쓸 때는 for i, v in ipairs(list) do … end 라고 씁니다." },
    for_table = { "in 뒤에 표를 그대로 썼습니다", "for _, o in find_all(\"Coin\") do 처럼 표 (find_all 이나 find_group 의 결과 등) 를 in 뒤에 그대로 쓰면, Lua 는 내용을 하나씩 꺼낼 수 없습니다.", "ipairs( ) 로 감쌉니다: for _, o in ipairs(find_all(\"Coin\")) do 。표의 내용을 차례로 쓸 때는 항상 ipairs 를 붙입니다." },
    for_nil = { "for 의 in 뒤의 표가 nil 입니다", "for _, v in ipairs(list) do (pairs 도 같음) 의 list 에 아직 아무것도 없습니다 (nil). 표를 만드는 것을 잊었거나 변수 이름이 다른 경우가 많습니다.", "쓰기 전에 표를 만들어 두세요: local list = {} . find_all(\"이름\") 의 결과를 쓸 때는 이름의 철자도 확인하세요." },
    local_fn_self = { "local 함수가 자기 자신을 부를 수 없습니다", "local {name} = function() ... end 라고 쓰면 {name} 이라는 이름은 end 뒤부터 쓸 수 있습니다. 그래서 함수 안에서 {name}() 을 부르면 아직 아무것도 없는 (nil) {name} 을 부르게 됩니다.", "local function {name}() ... end 로 바꿔 쓰세요. 이렇게 쓰면 함수 안에서도 {name} 을 부를 수 있습니다." },
    for_count = { "for 의 숫자 자리에 표를 썼습니다", "for i = 1, b do 의 b 에 숫자가 아니라 표 (find_all 의 결과 등) 가 들어 있습니다.", "표의 개수를 쓸 때는 # 을 붙입니다: for i = 1, #list do 。내용을 차례로 쓴다면 for _, o in ipairs(list) do 가 더 쉽습니다." },
    plus_string = { "문자에 + 를 썼습니다", "Lua 에서 + 는 숫자 더하기에만 씁니다. \"점수: \" + score 처럼 문자와 숫자를 + 로 이을 수 없습니다.", "문자를 이을 때는 .. 를 씁니다: \"점수: \" .. score 。숫자끼리 더하려던 거라면 문자가 섞이지 않았는지 확인하세요 (tonumber 로 숫자로 바꿀 수 있습니다)." },
    random_empty = { "random 의 범위가 거꾸로입니다", "random(a, b) 의 a 가 b 보다 큽니다 (예: random(10, 1)). 이러면 고를 수 있는 숫자가 없습니다.", "작은 숫자를 먼저 씁니다: random(1, 10) 。변수를 쓴다면 a 가 b 를 넘지 않는지 확인하세요." },
    method_global = { "「{name}」은 : 로 부르는 명령이 아닙니다", "물체:{name}(...) 라고 썼지만, {name} 은 오브젝트 안의 함수가 아니라 보통 명령입니다.", "물체를 첫 번째 값으로 넘깁니다: obj:{name}() 가 아니라 {name}(obj) 。" },
    endless_loop = { "루프가 끝나지 않습니다", "while 또는 repeat 루프가 5초가 지나도 끝나지 않아 게임을 멈췄습니다 (그대로면 창이 멈춥니다).", "루프 조건에 쓰는 변수를 루프 안에서 바꾸는지 확인하세요 (예: while x < 10 do 안에 x = x + 1). 매 프레임 조금씩 진행할 움직임은 루프가 아니라 update(dt) 에 씁니다." },
    user_error = { "스크립트의 error 로 멈췄습니다", "", "스크립트에 쓴 error(\"…\") (또는 assert) 가 호출되어 멈췄습니다. 위의 글은 직접 쓴 메시지입니다. 일부러 멈춘 것이 아니라면 그 줄 앞의 조건이나 값을 확인하세요." },
    engine = { "게임 명령에서 문제가 생겼습니다", "", "메시지를 읽고 파일 이름이나 값을 확인하세요. 이미지나 소리 경로는 프로젝트 폴더 기준으로 씁니다(예: images/player.png)." },
  },
