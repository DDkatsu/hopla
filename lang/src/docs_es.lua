  help = {
    start = [==[
# Bienvenido a Hopla
Hopla es un motor de juegos que hace fácil crear juegos 2D. Coloca imágenes y formas en una escena, añade unas pocas líneas de script para moverlas y ya tienes un juego que puedes jugar.
# Haz un juego en 5 minutos
- En la lista de proyectos, escribe un nombre y pulsa "Crear". Obtendrás un ejemplo con un jugador y una moneda.
- Pulsa "▶ Ejecutar juego" (F5) arriba para jugar. Mueve al jugador con las flechas y atrapa la moneda.
- Selecciona al jugador en "Objetos" a la izquierda y pulsa "Abrir" en el Inspector de la derecha para ver su script.
- Cambia speed = 300 por 600 y guarda (Ctrl+S). El juego en marcha se acelera al instante.
! Un juego en marcha se reinicia solo cada vez que guardas un script. Cambia un poco, guarda y mira cómo se mueve. Ese es el truco.
# Qué probar después
- Añade más objetos con "＋Rect.", "＋Círculo" y "＋Texto"
- Arrastra imágenes (png / jpg) a la ventana para importarlas y colócalas desde "Recursos" abajo
- Asigna un script nuevo a un objeto y escribe su movimiento dentro de update(dt)
- Busca órdenes en la "Lista de órdenes". Puedes copiar los ejemplos y usarlos tal cual
- Pulsa "Jugar los ejemplos" en la pantalla de inicio para jugar 8 juegos hechos con Hopla y leer sus scripts
- Haz un juego completo de principio a fin: el tutorial "Make your first game" (docs/TUTORIAL.en.md). La versión terminada está en sample-code/coin-catch
]==],
    screen = [==[
# La pantalla del editor
## Barra superior
- Guardar, Deshacer, Rehacer: los cambios también se guardan automáticamente
- ▶ Ejecutar juego (F5): guarda y luego inicia el juego
- Exportar: crea una versión que puedes dar a otras personas (un exe y los recursos)
- Opciones: idioma, tamaño de la interfaz, tamaño del texto y más
- Ayuda (F1): esta ventana
## Izquierda: escenas y objetos
- Una escena es un "lugar" de tu juego (pantalla de título, nivel 1...). El juego empieza en la escena marcada con ★
- Los objetos son las cosas de una escena (rectángulos, círculos, textos, imágenes). Los que están más arriba en la lista se dibujan delante
## Centro: la vista de escena
- Haz clic para seleccionar, arrastra para mover y arrastra los cuadraditos de las esquinas para cambiar el tamaño
- La rueda del ratón hace zoom. Arrastrar con el botón derecho (o Espacio + arrastrar) mueve la vista
- El marco cian es lo que muestra la pantalla del juego
## Derecha: el Inspector
- Cambia el nombre, la posición, el tamaño, el color, etc. del objeto seleccionado. También puedes arrastrar los campos numéricos a izquierda y derecha
- Sin nada seleccionado, muestra los ajustes del proyecto, como el título del juego y el tamaño de pantalla
## Abajo: recursos
- Lista tus imágenes, sonidos y scripts. Arrastra archivos a la ventana para importarlos
]==],
    script = [==[
# ¿Qué es un script?
Un script es un pequeño programa que describe cómo se mueve un objeto. Hopla usa un lenguaje llamado Lua. Cuando asignas un script a un objeto, self dentro del script es ese objeto.
# Las tres funciones
> function start()
>   -- se ejecuta una vez al empezar la escena
> end
>
> function update(dt)
>   -- se ejecuta en cada fotograma (unas 60 veces por segundo). dt son los segundos desde el anterior
>   self.x = self.x + 100 * dt   -- 100 a la derecha cada segundo
> end
>
> function draw()
>   -- se ejecuta en cada fotograma al dibujar (opcional)
> end
# Variables
Una variable es una caja que guarda un valor. Con local, solo se puede usar dentro de ese script.
> local speed = 300
> local name = "Hop"
> local alive = true
# Si ... entonces (if)
> if key("right") then
>   self.x = self.x + speed * dt
> elseif key("left") then
>   self.x = self.x - speed * dt
> else
>   -- no se pulsa ninguna de las dos
> end
! Para comparar se usa == (dos signos igual). Un solo = significa "guardar en", así que usarlo dentro de if da error.
# Repetir (for)
> for i = 1, 5 do
>   spawn("Star", i * 100, 50)
> end
# Crear una función
> local function jump()
>   self.vy = -500
> end
# Tablas (listas)
> local items = { "llave", "mapa" }
> table.insert(items, "moneda")
> print(#items)   -- 3
# Usar otros objetos
> local coin = find("Moneda")
> if coin and hit(self, coin) then
>   remove(coin)
> end
! Cuando find no encuentra nada, devuelve nil. Comprobarlo primero, como en if coin and ..., evita errores.
]==],
    motion = [==[
# Movimiento suave (tween)
Con tween puedes cambiar un valor "en cuántos segundos y con qué tipo de movimiento". Posición, tamaño, giro, opacidad: cualquier número se puede mover.
> tween(self, { x = 500, y = 200 }, 0.5)   -- a (500, 200) en 0.5 segundos
> tween(self, { scale = 1.5, rotation = 90 }, 0.3, "back")
> tween(self, { alpha = 0 }, 1, "in", function()
>   remove(self)   -- quitarlo cuando haya desaparecido
> end)
! Movimientos: "linear" (constante) "in" (acelera) "out" (frena, el más habitual) "inout" "back" (se pasa un poco y vuelve) "elastic" (muelle) "bounce" (rebote)
## Ejecutar algo más tarde
> after(1, function() print("pasó 1 segundo") end)
> every(0.5, function() spawn("Star", random(0, 800), 0) end)
## Valores que cambian el aspecto
- self.scale: multiplicador de tamaño (1 es normal). Crece desde el centro
- self.alpha: opacidad (0 invisible, 1 normal)
- self.z: orden de dibujo. Los valores mayores se dibujan delante
- self.shadow = true añade sombra, self.border = "black" añade borde (rectángulos e imágenes)
- En los textos, self.outline = "black" añade contorno
# Efectos de pantalla
## Efectos en toda la pantalla
> screen_effect("crt")        -- aspecto de tele antigua
> screen_effect("pixel", 2)   -- el segundo valor es la fuerza
> screen_effect("none")       -- quitarlo
! Disponibles: "crt" "pixel" "vignette" (bordes oscuros) "bloom" (brillo en lo claro) "wave" (ondulado) "rgb" (separación de color) "gray" (blanco y negro) "sepia" "invert" (colores invertidos) "blur" (desenfoque) "dither" (punteado, menos colores) "green4" (cuatro verdes) "onebit" (dos colores) "vhs" (cinta de vídeo) "grain" (grano) "glitch" (pantalla rota) "hurt" (rojo al recibir daño) "night" (noche) "ink" (contornos)
## Fondos animados
> background_effect("swirl", "#1B7A93", "#0B2F45", 0.6)
! Disponibles: "swirl" "waves" "dots" "stripes" "gradient" "stars" (cielo estrellado en movimiento) "fog" (niebla) "grid" (cuadrícula hasta el horizonte) "checker" (damero). Eliges dos colores y la velocidad
## Que se sienta bien
> shake(10, 0.3)                  -- sacudir la pantalla (fuerza, segundos)
> flash("white", 0.2)             -- un destello
> float_text("+10", self.x, self.y, "yellow")   -- texto que sube flotando
> bounce(self)                    -- un pequeño rebote
> fade_out(0.5, function() change_scene("stage2") end)
## Escribe tu propio shader (avanzado)
Crea una carpeta shaders en tu proyecto, pon un archivo .fs y úsalo con screen_effect("shaders/my.fs"). Basta con escribir una función llamada effect.
> vec4 effect(vec4 color, vec2 uv) {
>   return vec4(1.0 - color.rgb, color.a);   // invertir colores
> }
! Valores disponibles: time (segundos) resolution (tamaño de pantalla) strength (fuerza). Con background_effect también color1 y color2
]==],
    cards = [==[
# Hacer un juego de cartas
Hopla trae lo que suelen necesitar los juegos de cartas: colocar la mano, seleccionar con clic, mover arrastrando y barajar un mazo. Abre también el ejemplo card-demo.
## Tocar con el ratón
Escribe estas funciones en un script y se llamarán al tocar ese objeto con el ratón.
> function on_click()          -- clic (pulsar y soltar sin mover)
>   self.selected = not self.selected
> end
>
> function on_mouse_enter()    -- el ratón entra
>   tween(self, { scale = 1.1 }, 0.1)
> end
>
> function on_mouse_exit()     -- el ratón sale
>   tween(self, { scale = 1 }, 0.1)
> end
Si hay objetos superpuestos, solo reacciona el de más al frente (el de mayor z).
## Arrastrar
Marca "Se puede arrastrar" en el Inspector o pon self.draggable = true.
> function on_drop(other)      -- al soltar. other es el objeto de debajo (nil si no hay)
>   if other and other.name == "Slot" then
>     tween(self, { x = other.x, y = other.y }, 0.2)
>   end
> end
## Colocar la mano
> arrange_hand(hand, width() / 2, 500, 90, 4)
Pásale la x del centro, la y, la separación entre cartas y la inclinación, y las colocará en abanico con suavidad. Las cartas con selected = true suben un poco. Para una fila usa arrange_row y para una cuadrícula arrange_grid.
## Hacer un mazo
> local deck = {}
> for n = 1, 10 do table.insert(deck, n) end
> shuffle(deck)                    -- barajar bien
> local top = table.remove(deck)   -- robar una carta
> local card = spawn("Card", 0, 0) -- copiar la carta modelo
> card.number = top
! Pon una carta modelo en la escena, desmarca "Visible" y crea más con spawn
## Pedirle algo a otro objeto
> send("Dealer", "play")   -- llama a play() del script de Dealer
Úsalo cuando el script de una carta tenga que avisar al script que dirige la partida.
]==],
    genre = [==[
# Efectos por género
Aquí están los efectos que más se usan en juegos de muchos géneros. Con solo combinarlos, tu juego gana el ambiente adecuado. En el ejemplo fx-demo, pulsa las teclas 1 a 5 para cambiar entre ellos.
## Partículas
> particles(self.x, self.y, "explosion")    -- explosión
> particles(x, y, "confetti")               -- confeti
> particles(x, y, "magic", "#7FD8FF", 40)   -- puedes elegir color y cantidad
! Tipos: "explosion" "sparks" (chispas) "smoke" (humo) "dust" (polvo) "confetti" "hit" (golpe) "magic" (destellos) "fire" (fuego) "bubbles" (burbujas) "hearts" (corazones)
Para que salgan sin parar, usa emitter.
> local fire = emitter(self, "fire", 30)   -- 30 por segundo
> fire:stop()                              -- detener
## Acción: que los golpes se sientan
> impact(x, y)           -- temblor + parón + chispas de una vez
> hit_flash(enemy)       -- el enemigo destella en blanco un instante
> hit_stop(0.08)         -- congela el juego una fracción de segundo
> blink(self, 1)         -- parpadea 1 segundo (invencible tras un golpe)
> dissolve(enemy, 0.8)   -- se deshace y desaparece
> shockwave(x, y, 300)   -- onda expansiva como una onda en el agua
## Disparos
> background_effect("stars", "white", "#05060F", 2)   -- cielo estrellado en movimiento
> self.trail = true                                    -- deja una estela
> screen_effect("bloom")                               -- hace brillar las balas claras
## Terror y exploración
> darkness(0.9)              -- oscurece la pantalla (0 la apaga)
> self.light = 200           -- solo se ve claro alrededor de este objeto
> self.light_flicker = true  -- parpadea como una llama
> light(x, y, 150)           -- ilumina un punto (llámalo siempre en update o draw)
> screen_effect("grain")     -- grano de película
! El radio de luz también se puede poner en el Inspector. Marca "Mostrar delante como UI" en puntuaciones y botones para que no se oscurezcan
## RPG y juegos tranquilos
> weather("snow")           -- nieve. "rain" (lluvia) "petals" (pétalos) "leaves" (hojas), "none" la detiene
> screen_effect("night")    -- un azul nocturno
> screen_effect("sepia")    -- para escenas de recuerdos
> background_effect("fog")  -- niebla
## Retro
> screen_effect("dither")   -- menos colores, punteado
> screen_effect("green4")   -- cuatro verdes, como una consola portátil antigua
> screen_effect("onebit")   -- dos colores
> screen_effect("vhs")      -- aspecto de cinta de vídeo
> background_effect("grid", "#FF4FD8", "#2A0A4A")   -- cuadrícula ochentera hasta el horizonte
! Solo hay un efecto de pantalla a la vez. Llamar a screen_effect sustituye al anterior
]==],
    game = [==[
# Base para acción y RPG
Cuatro herramientas para terminar un juego de acción o un RPG. El ejemplo platformer las usa todas.
## Mapa de casillas (tilemap)
Cada carácter es una casilla. Escribe el mapa en el script o en un archivo de texto (p. ej. maps/stage1.txt).
> local map = tilemap{
>   tile = 32,                                -- tamaño de la casilla
>   file = "maps/stage1.txt",                 -- o map = { "....", "####" }
>   tiles = {
>     ["#"] = "images/ground.png",            -- imagen
>     ["="] = "#8B5A2B",                      -- color
>     ["%"] = { image = "images/tiles.png", frame = 2, frame_w = 16, frame_h = 16 },
>   },
>   solid = "#=%",                            -- caracteres con los que chocas
> }
! map:replace("o", ".") convierte las marcas del mapa en una lista de lugares. Útil para poner monedas o enemigos.
## Moverse chocando (move)
move se detiene en las casillas sólidas y en los objetos con solid = true.
> vy = vy + 2000 * dt                       -- gravedad
> local hx, hy = move(self, vx * dt, vy * dt)
> if hy then vy = 0 end
> if self.on_ground and key_pressed("space") then vy = -800 end
! self.on_ground indica que el objeto está sobre el suelo. Sirve para saber si puede saltar.
## Animación por fotogramas
Muestra varias imágenes por turno, o corta una imagen en fotogramas del mismo tamaño.
> animate(self, { "images/walk1.png", "images/walk2.png" }, 8)
> self.frame_w, self.frame_h = 16, 16       -- tamaño de un fotograma
> animate(self, { 1, 2, 3, 4 }, 10)         -- 1, 2, 3... desde arriba a la izquierda
! Puedes llamarla cada vez en update. La misma animación no vuelve a empezar.
## Cámara
> camera_follow(self, 0.85)                 -- seguir (0 = al instante, cerca de 1 = más lento)
> camera_limit(map)                         -- no mostrar fuera del mapa
> camera.zoom = 2                           -- el doble de grande
Los objetos con ui = true y lo que dibujes en draw_ui se quedan fijos en la pantalla, haga lo que haga la cámara. Úsalos para puntos y botones.
## Guardar
Lo guardado sigue ahí al cerrar el juego. Se guarda en "Documentos/Hopla/saves/<nombre del juego>.lua".
> local best = load_save("best", 0)         -- 0 si no hay nada
> if score > best then save("best", score) end
> delete_save()                             -- borrar todo
! Puedes guardar números, texto, true/false y tablas.
## Idiomas (jugar en otros idiomas)
Crea lang/en.lua (etc.) en la carpeta del juego y escribe «original = traducción». Envuelve el texto con tr.
> -- lang/en.lua
> return { ["はじめる"] = "Start", ["スコア {1}"] = "Score {1}" }
> text(tr("はじめる"), 100, 100, 32)
> text(tr("スコア {1}", score), 10, 10, 24)   -- score va en {1}
> if language_button(20, 20) then return end  -- al pulsar, el siguiente idioma
! Empieza en el idioma del sistema, si no en inglés, si no en el original. La elección se guarda. Los objetos de texto se traducen sin tr.
]==],
    physics = [==[
# Física 2D
El motor calcula cómo caen, chocan, rebotan, ruedan y se apilan las cosas. El ejemplo physics lo usa todo.
## Cómo se usa
Solo escribe body en un objeto. También puedes elegirlo en «Física» del inspector.
- body = "dynamic" : se mueve. Cae con la gravedad y rebota o rueda al chocar (cajas, pelotas, el jugador)
- body = "static" : no se mueve nunca. Para suelos, paredes y plataformas
- body = "kinematic" : mueves su x, y desde un script. Lleva consigo lo que tenga encima (plataformas móviles, ascensores)
> { name = "Ball", type = "circle", x = 300, y = 0, w = 40, h = 40, body = "dynamic", bounce = 0.7 }
! Los círculos (type = "circle") chocan como círculos y lo demás como cajas. Con shape = "circle" una imagen también es redonda.
! Las casillas solid de un tilemap se convierten solas en paredes fijas.
## Propiedades
- bounce : rebote (0 a 1)
- friction : agarre (0 es hielo, lo normal es 0.6)
- density : peso (lo normal es 1)
- fixed_rotation = true : no gira (ideal para el jugador)
- gravity_scale : cuánto le afecta la gravedad (0 flota, -1 cae hacia arriba)
- bullet = true : proyectil muy rápido (no atraviesa paredes finas)
- sensor = true : lo atraviesa todo pero avisa del contacto (metas, pinchos, objetos)
- damping : resistencia del aire
## Empujar y mover
> push(self, 0, -600)        -- un empujón hacia arriba (salto)
> force(self, 1500, 0)       -- empuja mientras lo llames cada fotograma (cohete, viento)
> set_velocity(self, 300, nil)  -- fija la velocidad (nil deja ese eje igual)
> local vx, vy = get_velocity(self)
> set_spin(self, 360)        -- hace girar (grados por segundo)
> explode(x, y, 200, 12)     -- lanza todo por los aires
! Si cambias x, y directamente, el objeto aparece allí (su velocidad se mantiene).
! self.on_ground indica si algo toca sus pies.
## Al chocar
> function on_hit(other, info)
>   if other.name == "Enemy" then hp = hp - 1 end
>   if info.speed > 300 then sound("sounds/hit.wav") end
> end
! on_hit va en el script del objeto. other es con lo que chocó (el mapa si es un tilemap) e info.speed la velocidad del golpe. En main.lua puedes escribir on_hit(a, b, info).
## Unir
> hinge(self, nil, cx, cy, 90, 5000)    -- clavar a la pantalla y girar con motor
> hinge(wheel, car, wheel.x + 20, wheel.y + 20)  -- poner una rueda a un coche
> rope(self, { x = 640, y = 40 })       -- colgar de un punto (péndulo)
> rope(a, b, 80)  /  rope(a, b, nil, 4)  -- cuerda / muelle
! hinge y rope devuelven una unión. unjoin(unión) la quita.
## Consultar
> local o, hx, hy = physics_ray(x1, y1, x2, y2)  -- lo primero que toca una línea
> local o = physics_at(mouse_world())            -- lo que hay en un punto
> physics_gravity(0, 0)                          -- sin gravedad (lo normal es 0, 980)
! Como referencia, 50 píxeles = 1 metro. Las cosas muy pequeñas (menos de 5 píxeles) o enormes suelen moverse raro.
]==],
    three = [==[
# 3D y vista en primera persona
Crea juegos en los que ves un mundo 3D con tus propios ojos, como carreras, FPS y simuladores de vuelo. Los ejemplos race3d, fps3d y flight3d lo usan todo.
## Dibujar en 3D
Dentro de draw, todo lo que va entre begin_3d y end_3d es el mundo 3D. y es arriba y 1 es más o menos un metro. El x, y, z de una forma es su centro.
> function draw()
>   begin_3d{ x = px, y = 1.6, z = pz, yaw = yaw, pitch = pitch,
>             sky = { "#4A90D9", "#D8ECF7", "#6E9E54" }, fog = { "#D8ECF7", 40, 300 } }
>   plane(0, 0, 0, 200, 200, "#6EAA4E", "#66A048", 10)
>   cube(0, 1, -10, 2, 2, 2, "#0092B8")
>   sphere(4, 1, -12, 1, "red")
>   billboard("images/enemy.png", -4, 1, -12, 2)
>   end_3d()
> end
! La cámara se ajusta con yaw (izquierda/derecha; 0 mira al frente, más gira a la derecha), pitch (arriba/abajo) y roll (inclinación). También puedes dar look_x, look_y, look_z para mirar a un punto.
! sky son los colores del cielo {arriba, horizonte, suelo}; fog es {color, distancia de inicio, distancia final}. Si lo lejano se funde en la niebla, el mundo parece grande y va rápido.
## Formas
- cube(x, y, z, w, h, d, color, yaw) / cube_line(...)
- sphere(x, y, z, r, color)
- cylinder(x, y, z, r, h, color, top_r)
- plane(x, y, z, w, d, color, color2, tile)
- triangle_3d(x1, y1, z1, x2, y2, z2, x3, y3, z3, color)
- line_3d(...) / billboard(path, x, y, z, size) / model("models/car.obj", x, y, z, scale, yaw, pitch, roll)
! Un cylinder con top_r 0 es un cono (hojas de árbol). plane con color2 y tile es un tablero. billboard es una imagen que siempre te mira (enemigos, árboles). model dibuja archivos .obj / .glb / .gltf de la carpeta models.
## Moverse y mirar alrededor
> local dx, dy, dz = forward_3d(yaw, pitch)
> x, z = x + dx * speed * dt, z + dz * speed * dt
> local rx, rz = right_3d(yaw)
> if mouse_pressed("left") then mouse_lock(true) end
> local mx, my = mouse_move()
> yaw = yaw + mx * 0.12
! mouse_lock(true) oculta el ratón para mirar alrededor. mouse_lock(false) lo devuelve. Es amable dejar que la tecla Esc haga eso.
## Choques
> local d = ray_hit_sphere(x, 1.6, z, dx, dy, dz, ex, ey, ez, 1)
> local w = ray_hit_cube(x, 1.6, z, dx, dy, dz, wx, wy, wz, 4, 3, 4)
> if d and (not w or d < w) then score = score + 100 end
> if hit_sphere(bx, by, bz, 0.5, ex, ey, ez, 2) then boom() end
> local sx, sy = to_screen_3d(ex, ey, ez)
! Los comandos que empiezan con ray_hit_ devuelven a qué distancia toca una línea recta (una bala o una mirada), o nil si falla. Dibuja la puntuación y la mira en draw_ui para que salgan encima del 3D.
## Clic, luz y efectos
> local x, z = ground_at(mouse_x(), mouse_y(), 0)
> local ox, oy, oz, dx, dy, dz = ray_from_screen(mouse_x(), mouse_y())
! ray_from_screen y ground_at son lo contrario de to_screen_3d: convierten un punto de la pantalla en un lugar 3D (elegir cosas, caminar a donde haces clic).
> begin_3d{ x = 0, y = 6, z = 10, pitch = -30, light = { -1, 0.4, 0.2 }, ambient = 0.3, light_color = "#FFB080" }
> shadow_3d(px, pz, 1.2, 0.5)
> particles_3d(ex, ey, ez, "explosion")
> float_text_3d("+100", ex, ey + 1, ez, "yellow")
! light es la dirección de donde viene la luz, ambient el brillo de las caras oscuras. Tras glow_3d(true), las cosas brillan con su propio color. cube también se inclina con pitch y roll.
> begin_3d{ x = 20, y = 20, z = 20, look_x = 0, look_y = 0, look_z = 0, ortho = 38, flat = true, outline = 3 }
! ortho da una vista ortográfica (para puzles y simuladores vistos desde arriba; lo lejano no se achica). flat pinta los colores sin sombreado de luz y outline dibuja líneas del mismo grosor en el contorno y en las aristas de las cajas.
## Formas 2D
- triangle(x1, y1, x2, y2, x3, y3, color) / polygon({x1, y1, x2, y2, ...}, color)
- image_part(path, sx, sy, sw, sh, x, y, w, h, color)
! polygon puede rellenar formas cóncavas (carreteras en pendiente, aviones). image_part estira parte de una imagen a cualquier tamaño (paredes de un raycaster).
]==],
    online = [==[
# Juego en línea
Los jugadores que entran en la misma "sala" pueden enviarse datos. El ejemplo online lo usa todo.
## Cómo funciona
Los juegos no se conectan directamente entre sí. Hablan a través de un "servidor de retransmisión". El servidor da a cada persona de la sala un número (1P, 2P...) y reenvía lo que mandas a los demás de la misma sala.
! Para probarlo, ejecuta node server/relay.js en tu ordenador y abre el juego dos veces. server/README.md explica cómo ponerlo en internet.
## Entrar en una sala
> net_join("lobby")   -- entrar en la sala lobby
! Escribe la dirección del servidor como online_server en project.lua (ejemplo: online_server = "wss://hopla-relay.tunombre.workers.dev"). También puedes pasarla directamente: net_join("lobby", "ws://...").
! Las salas se separan por título de juego, así que jugadores de juegos distintos no se mezclan. Una sala admite hasta 16 jugadores.
## Enviar y recibir
> net_send({ kind = "pos", x = self.x, y = self.y })   -- enviar a todos
> net_send({ kind = "hit" }, 2)                         -- enviar solo a 2P
> function on_net_message(from, data)
>   if data.kind == "pos" then ... end
> end
! Se pueden enviar números, texto, true/false y tablas. Los objetos y funciones no, así que envía valores como x e y.
! Enviar en cada fotograma es demasiado. Para posiciones bastan 10 a 20 veces por segundo. Acercarse poco a poco a la posición recibida hace que se vea suave.
## Entradas y salidas
- on_net_connect(id) : entraste en la sala. id es tu número
- on_net_join(id) : llegó alguien (también se llama por cada uno que ya estaba al entrar)
- on_net_leave(id) : alguien se fue
- on_net_error(why) : no se pudo conectar o se cortó ("full" significa sala llena)
## Consultar
> net_status()   -- "offline" / "connecting" / "online" / "full" / "error"
> net_id()       -- tu número
> net_players()  -- números de todos en la sala (tú incluido)
> net_is_host()  -- ¿es tu número el más pequeño?
! Para cosas que un solo jugador mueve y envía a todos, como enemigos o una pelota, deja que lo haga quien tenga net_is_host() en true y nada se desincronizará.
! El servidor solo reenvía los datos y no protege contra trampas. No es adecuado para juegos con premios o dinero.
! json_encode(tabla) y json_decode(texto) convierten entre tablas y texto JSON.
]==],
    api = [==[
# Lista de órdenes
Estas son las órdenes que puedes usar en los scripts. Busca con la casilla de arriba. Pulsa "Copiar" en un ejemplo para pegarlo tal cual. En el editor de scripts, pulsa F1 sobre una orden para venir aquí.
! Los colores se escriben como "red", "#ff8800" o {255, 128, 0}. Colores con nombre: white black red green blue yellow orange purple pink gray skyblue brown
! Nombres de teclas: "left" "right" "up" "down" "space" "enter" "escape" "shift" "ctrl" "a"-"z" "0"-"9" "f1"-"f12" "alt" "tab" "backspace" "delete" "home" "end" "pageup" "pagedown", teclado numérico "kp0"-"kp9", símbolos como "-" "," "." "/"
]==],
    errors = [==[
# Cómo arreglar errores
Los errores no son nada grave. Hopla te dice en qué archivo y línea estuvo el problema, qué pasó y cómo arreglarlo. Aquí están los más comunes.
! Pulsa "Abrir el script y corregir" en la tarjeta de error y esa línea se marcará en rojo. Corrígela y guarda, y el juego se reinicia solo.
]==],
    keys = [==[
# Atajos de teclado
## Editor
- Ctrl+S: guardar
- Ctrl+Z / Ctrl+Y: deshacer / rehacer
- Ctrl+D: duplicar el objeto seleccionado
- Ctrl+C / Ctrl+X / Ctrl+V: copiar / cortar / pegar el objeto seleccionado (también en otra escena)
- Doble clic en un objeto (en la escena o en la lista) / pulsar { } en la lista: abrir su script
- Los campos numéricos aceptan expresiones (p. ej.: 1280/2, 100+32, (720-64)*0.5)
- Supr: borrar el objeto seleccionado
- Flechas: mover el objeto seleccionado una casilla de la cuadrícula (de 1 en 1 con Mayús)
- Mantén Alt al arrastrar: no ajustar a la cuadrícula
- Mantén Mayús al arrastrar una esquina: mantener las proporciones
- Rueda: zoom / arrastrar con botón derecho, botón central o Espacio + arrastrar: mover la vista
- F5: ejecutar el juego / F1: ayuda
## Editor de scripts
- Ctrl+S: guardar / Ctrl+Z: deshacer / Ctrl+Y: rehacer / Ctrl+C: copiar línea / Ctrl+X: cortar línea / Ctrl+/: comentar o descomentar línea / Ctrl+V: pegar
- Shift+flechas / Shift+Inicio, Fin / Shift+clic: seleccionar texto (Ctrl+A selecciona todo). Con una selección, Ctrl+C / Ctrl+X la copian o cortan, escribir o Supr la reemplaza o borra, Tab / Shift+Tab sangran o quitan sangría a las líneas, Ctrl+/ las comenta. Esc quita la selección
- Ctrl+← / Ctrl+→: moverse por palabras (con Shift, seleccionar) / doble clic: seleccionar una palabra / Ctrl+Retroceso: borrar la palabra anterior
- Alt+↑ / Alt+↓: mover la línea (o las seleccionadas) arriba o abajo / Ctrl+D: duplicar la línea (o las seleccionadas)
- RePág / AvPág: subir o bajar una pantalla / Ctrl+Inicio / Ctrl+Fin: ir al principio o al final del archivo (con Mayús se selecciona)
- Ctrl+F: buscar (escribe para buscar / Enter o F3: siguiente / Shift+Enter: anterior / Esc: cerrar)
- Ctrl+H: reemplazar (arriba el texto a buscar, abajo el reemplazo. Tab cambia de campo / Enter: reemplaza uno y va al siguiente / Ctrl+Enter o «Todo»: reemplaza todos. Ctrl+Z lo deshace)
- Ctrl+G: ir a una línea (escribe el número y Enter)
- Tab o Intro: aceptar una sugerencia / Arriba y Abajo: elegir / Esc: cerrar sugerencias
- Dentro de find(" / image(" / sound(" / change_scene(" / find_group(" se sugieren los nombres de objetos, imágenes, sonidos, escenas y grupos
- F1: abrir la explicación de la orden bajo el cursor
- Ctrl + rueda, Ctrl + / Ctrl -: cambiar el tamaño del texto
## Con el juego en marcha
- F5: reiniciar desde el principio
- Esc: detener el juego (cuando se ejecuta dentro del editor)
]==],
    faq = [==[
# Solución de problemas
## Aparece "Windows protegió su PC" y no se abre
- Hopla y los juegos exportados no tienen firma digital de pago, así que Windows puede bloquearlos la primera vez
- En la pantalla azul, pulsa "Más información" y luego "Ejecutar de todas formas". Después ya no aparece
- Si no aparece "Ejecutar de todas formas", haz clic derecho en el zip → "Propiedades" → marca "Desbloquear" abajo → Aceptar, y vuelve a descomprimirlo
## La pantalla del juego está negra o vacía
- Comprueba que tus objetos estén dentro del marco cian (la pantalla del juego)
- Comprueba que "Visible" esté marcado en el Inspector y que la opacidad no sea 0
## Una imagen no aparece
- Pon las imágenes en la carpeta images y escríbelas como "images/nombre.png". Mayúsculas y minúsculas deben coincidir
## No se mueve nada al pulsar teclas
- Comprueba que el script esté asignado al objeto ("Script" en el Inspector)
- Comprueba que cambias self.x y demás dentro de update. Multiplicar por dt, como en speed * dt, mantiene la misma velocidad en cualquier ordenador
## El texto sale como "?" o cuadros
- Puede que tu ordenador no tenga una fuente para ese idioma. Pon una fuente llamada font.ttf en la carpeta del proyecto y el juego la usará para el texto
## Las fuentes de píxeles se ven borrosas / quiero otra fuente para los títulos
- Si font.ttf es una fuente de píxeles, escribe font_pixel = 32 (la altura de una letra en puntos) en project.lua. Con tamaños 32, 64, 96… (sus múltiplos) se amplía nítida, sin desenfoque. Las letras que la fuente no tiene (como el japonés) se dibujan suaves
- Pon otras fuentes en una carpeta como fonts y pásalas en 7.º lugar a text, como "fonts/Tile.ttf". Para los objetos de texto de una escena, elígela en el campo "Fuente" del inspector (en el archivo de la escena queda font = "fonts/Tile.ttf")
- Si fonts/Tile.ttf también es de píxeles, escríbelo por archivo: font_pixel = { ["font.ttf"] = 32, ["fonts/Tile.ttf"] = 16 }
- Si los títulos grandes en una fuente suave (como una serif/Mincho) se ven borrosos, escribe font_base = { ["fonts/Mincho.otf"] = 160 } (el tamaño al que se crean las imágenes de las letras, 16–256; normalmente 48). Sigue suave, sin píxeles, pero más nítida
## El editor es demasiado pequeño o grande
- Cambia "Tamaño de la interfaz" y "Tamaño del texto" en "Opciones"
## Quiero dar mi juego a alguien
- Pulsa "Exportar" → "Para PC". Aparecen un exe y los recursos en la carpeta export. Da esa carpeta entera (comprimida en zip)
- Un juego exportado muestra el icono de Hopla y «Made with Hopla» durante unos 2 segundos al empezar (haz clic, pulsa una tecla o toca para saltarlo; no aparece al pulsar F5 en el editor)
- El icono del juego (pantalla de inicio de Android, pestaña del navegador, ventana de PC) es el de Hopla si no eliges otro. Elige una imagen de images en "Icono" de "Ajustes del proyecto", a la derecha, o arrastra una imagen al recuadro del icono en la pantalla "Exportar" (igual que icon = "images/my_icon.png" en project.lua; una imagen cuadrada como 512×512 queda mejor)
## Quiero que lo jueguen en el móvil
- Pulsa "Exportar" → "Para móviles y navegadores". En la carpeta export aparecen una carpeta "nombre-web" y un "nombre-web.zip"
- Haz doble clic en index.html de esa carpeta para probarlo en el navegador del PC
- Sube el zip a un sitio como itch.io como juego HTML y abre esa página en el móvil. Los botones en pantalla (◀ ▶ A B) aparecen al tocar
! Un toque en el móvil llega como clic izquierdo, así que on_click y mouse_pressed() funcionan igual
- Para dos o más dedos (moverse con la izquierda, saltar con la derecha, etc.): touch_count() da el número de dedos, touch_x(i) / touch_y(i) la posición, touch_id(i) el número del dedo (igual hasta levantarlo), touch_pressed(i) cuándo empezó a tocar y touch_released(número) cuándo se levantó
## Si vienes de Python o JavaScript
- "Distinto" es ~=, y "y / o / no" son las palabras and, or, not (!= && || ! no funcionan)
- if a then … elseif b then … else … end (no elif ni { }, sino then y end). Para contar: for i = 1, 10 do … end
- Las tablas (listas) son { 1, 2, 3 } y empiezan en 1. La longitud es #list; para añadir, table.insert(list, v)
- El texto se une con .. ("Puntos: " .. score). No existe x += 1: escribe x = x + 1
- "Nada" es nil; verdadero y falso son true y false en minúsculas (null, None y True no funcionan). Dentro de un objeto, el propio objeto es self
- En vez de esperar (sleep), usa after(1, function() … end); para repetir, every(1, function() … end)
## Recuperar algo que borraste o sobrescribiste
- Si Deshacer (Ctrl+Z) no lo recupera, mira la carpeta Documentos/Hopla/rescue. Guarda escenas borradas, imágenes y sonidos reemplazados al arrastrar, archivos de antes de que Claude (MCP) los cambiara y lo que no se pudo guardar
- Cada nombre de archivo empieza con el nombre del proyecto. Copia el archivo que quieras a su lugar original en la carpeta del proyecto
]==],
    about = [==[
# Acerca de Hopla
Hopla es un motor de juegos ligero pensado para que los principiantes creen juegos 2D con facilidad. Es gratuito (licencia MIT).
- Por dentro: raylib (gráficos, sonido, entrada), Lua 5.4 (scripts) y Box2D (física 2D)
- Puedes compartir libremente los juegos que hagas. THIRD_PARTY_LICENSES.txt, que va con ellos, lista las licencias de las piezas que usa Hopla
## Corregir o añadir traducciones
Crea una carpeta lang junto a hopla.exe y pon dentro un archivo de idioma (por ejemplo es.lua): se usará esa traducción. Un archivo de un idioma nuevo lo añade a la lista de idiomas de Opciones.
]==],
  },
  api = {
    ["tilemap"] = "Crea un mapa de casillas a partir de un mapa escrito con caracteres. Cada carácter es una casilla. tiles da una imagen o un color a cada carácter y solid indica con cuáles chocas. Escribe el mapa en map o en un archivo de texto con file.",
    ["map:find"] = "Devuelve los lugares (x, y, col, row) donde está ese carácter. replace además los cambia por otro carácter. Sirve para colocar monedas y enemigos.",
    ["map:get"] = "Lee o cambia un carácter por columna y fila (desde 1). at(x, y) da el carácter en una posición del mundo y cell(x, y) convierte una posición en columna y fila.",
    ["move"] = "Mueve un objeto y lo detiene en las paredes: casillas sólidas y objetos con solid = true. Devuelve si chocó de lado y si chocó arriba o abajo.",
    ["self.on_ground"] = "on_ground pasa a true después de move cuando el objeto está sobre el suelo. Los objetos con solid = true son paredes y suelos para lo que se mueve con move.",
    ["is_solid_at"] = "Devuelve true si esa posición es una pared (casilla sólida u objeto con solid = true). Útil para que los enemigos giren en bordes y paredes.",
    ["animate"] = "Empieza una animación por fotogramas. Pasa una lista de imágenes o de números de fotograma (antes pon frame_w y frame_h). fps son fotogramas por segundo. Con loop = false se reproduce una vez y llama a done.",
    ["stop_animate"] = "Detiene la animación y deja el fotograma actual.",
    ["self.frame"] = "Qué fotograma mostrar cuando una imagen se corta en trozos de frame_w × frame_h (1, 2, 3... desde arriba a la izquierda).",
    ["camera"] = "La cámara. x, y es el lugar que se ve en el centro de la pantalla, zoom el tamaño y rotation el giro (grados). Si no pones nada, no se mueve.",
    ["camera_follow"] = "La cámara sigue a un objeto. smooth = 0 la sigue al instante; cuanto más cerca de 1, más despacio. Pasa nil para parar.",
    ["camera_limit"] = "Evita que la cámara muestre algo fuera de esta zona. Si pasas un mapa, usa su tamaño.",
    ["camera_reset"] = "Devuelve la cámara a como estaba (también quita el seguimiento, el límite y el zoom).",
    ["to_world"] = "Convierte entre posiciones de la pantalla y del mundo del juego. mouse_world() es la posición del mundo bajo el ratón. Úsalas cuando la cámara se mueve.",
    ["draw_ui"] = "Se llama en cada fotograma para dibujar en la pantalla sin importar la cámara. Dibuja lo que debe quedarse fijo, como los puntos o la vida.",
    ["save"] = "Guarda un valor. Sigue ahí al cerrar el juego. Puedes guardar números, texto, true/false y tablas. Se guarda en Documentos/Hopla/saves.",
    ["load_save"] = "Lee un valor guardado. Si aún no hay nada, devuelve default.",
    ["delete_save"] = "Borra un valor guardado. Sin nombre, borra todo. has_save devuelve true si el valor está guardado.",
    ["tr"] = "Devuelve el texto en el idioma actual. Si lang/<código>.lua no tiene la traducción, usa el original (la falta se anota una vez en el registro). {1} {2} se llenan con los valores extra.",
    ["language"] = "Devuelve el idioma actual del juego (\"ja\", \"en\"...). set_language lo cambia (se guarda), next_language pasa al siguiente.",
    ["languages"] = "Devuelve la lista de idiomas disponibles (el original y los de lang/). language_name devuelve un nombre como \"English\".",
    ["language_button"] = "Dibuja un botón que cambia de idioma. Al pulsarlo pasa al siguiente idioma y devuelve true: no uses ese clic para otra cosa.",
    ["system_language"] = "Devuelve el idioma del sistema (navegador, móvil), como \"ja\" o \"en-US\". Normalmente usa language.",
    ["start"] = "Se llama una vez al empezar la escena. Úsala para fijar la posición y los valores iniciales.",
    ["update"] = "Se llama en cada fotograma (unas 60 veces por segundo). dt son los segundos desde el anterior. Escribe aquí el movimiento.",
    ["draw"] = "Se llama en cada fotograma después de dibujar los objetos. Úsala para dibujar tus propias figuras o textos, como la puntuación.",
    ["self"] = "El objeto al que está asignado este script. Lee o cambia valores como self.x.",
    ["self.x"] = "La posición de la esquina superior izquierda del objeto. x crece hacia la derecha, y hacia abajo.",
    ["self.w"] = "El ancho y el alto del objeto.",
    ["self.visible"] = "Ponlo en false para ocultar el objeto (hit sigue funcionando).",
    ["self.color"] = "El color, como \"red\", \"#ff8800\" o {255, 128, 0}. En imágenes, tiñe la imagen.",
    ["self.rotation"] = "El ángulo de giro en grados. Funciona en rectángulos e imágenes.",
    ["self.text"] = "El texto y el tamaño de un objeto de texto.",
    ["self.image"] = "El archivo de imagen de un objeto de imagen y si está volteada.",
    ["self.name"] = "El nombre del objeto. Se usa al buscar con find.",
    ["clear"] = "Rellena la pantalla con un color.",
    ["rect"] = "Dibuja un rectángulo. rotation (grados) es opcional.",
    ["rect_line"] = "Dibuja el contorno de un rectángulo.",
    ["circle"] = "Dibuja un círculo. x, y es el centro.",
    ["circle_line"] = "Dibuja el contorno de un círculo.",
    ["ellipse"] = "Dibuja una elipse. x, y es el centro; rx es el radio horizontal y ry el vertical. Útil para sombras.",
    ["ellipse_line"] = "Dibuja el contorno de una elipse.",
    ["line"] = "Dibuja una línea.",
    ["text"] = "Dibuja texto. size y color son opcionales. Pasa un 6.º color para añadir contorno. Pasa un archivo de fuente en 7.º lugar para dibujar con esa fuente (p. ej. text(\"Templo\", 110, 130, 192, \"yellow\", nil, \"fonts/Tile.ttf\")).",
    ["text_width"] = "Devuelve el ancho que tendrá el texto. Útil para centrar. Pasa un archivo de fuente en 3.er lugar para medir con esa fuente.",
    ["image"] = "Dibuja una imagen. x, y es la esquina superior izquierda. Una escala de -1 la voltea.",
    ["image_frame"] = "Divide una imagen en cuadros de frame_w × frame_h y dibuja solo el cuadro número frame (desde 1, contando de izquierda a derecha desde arriba a la izquierda). Una escala de -1 la voltea.",
    ["triangle"] = "Dibuja un triángulo relleno. Los puntos pueden ir en cualquier sentido.",
    ["triangle_line"] = "Dibuja el contorno de un triángulo.",
    ["polygon"] = "Rellena la forma que une una lista de puntos {x1, y1, x2, y2, ...}. Sirve también para trapecios y formas cóncavas.",
    ["polygon_line"] = "Dibuja el contorno de la forma que une una lista de puntos.",
    ["image_part"] = "Dibuja una parte de la imagen (sx, sy, sw, sh) estirada en cualquier caja (x, y, w, h). Con w negativo se voltea.",
    ["body"] = "Hace que el objeto se mueva con física. \"dynamic\" cae y choca, \"static\" es un suelo o pared que no se mueve, \"kinematic\" es una plataforma que mueves desde un script.",
    ["bounce"] = "Propiedades físicas: bounce (rebote 0 a 1), friction (agarre), density (peso), shape (\"box\" / \"circle\"), fixed_rotation (no gira), gravity_scale (fuerza de la gravedad), bullet (proyectil rápido), sensor (atraviesa pero avisa), damping (resistencia del aire).",
    ["on_hit"] = "Se llama cuando dos objetos físicos empiezan a tocarse. other es el otro (el mapa si es un tilemap), info.speed la velocidad del golpe, info.nx, info.ny apuntan hacia el otro.",
    ["push"] = "Da un empujón a un objeto físico en esa dirección. Su velocidad aumenta en x, y (saltos, disparos).",
    ["force"] = "Empuja un objeto físico de forma continua. Llámalo cada fotograma (cohetes, viento, correr).",
    ["set_velocity"] = "Fija la velocidad de un objeto físico (píxeles por segundo). nil deja ese eje igual.",
    ["get_velocity"] = "Devuelve la velocidad vx, vy de un objeto físico y su giro (grados por segundo).",
    ["set_spin"] = "Fija lo rápido que gira un objeto físico (grados por segundo).",
    ["physics_gravity"] = "Fija la gravedad. Lo normal es 0, 980. 0, 0 es sin gravedad, y también puede ir de lado.",
    ["hinge"] = "Clava dos objetos en el punto (x, y) para que puedan girar. Con b = nil se clava a la pantalla. Con motor_speed (grados por segundo) gira con un motor. Devuelve la unión.",
    ["rope"] = "Une dos objetos con una cuerda. Pasa { x = , y = } como b para colgar de ese punto. Con spring (1 a 10) es un muelle. Devuelve la unión.",
    ["unjoin"] = "Quita una unión hecha con hinge o rope.",
    ["explode"] = "Lanza por los aires los objetos físicos alrededor de ese punto. radius es el alcance y power la fuerza.",
    ["physics_ray"] = "Traza una línea del punto 1 al punto 2 y devuelve el primer objeto físico que toca y el punto x, y. nil si no hay nada.",
    ["physics_at"] = "Devuelve el objeto físico que hay en ese punto, o nil.",
    ["net_join"] = "Entra en una sala en línea y conecta con los jugadores del mismo nombre de sala. Sin server se usa online_server de project.lua.",
    ["net_leave"] = "Sale de la sala y se desconecta.",
    ["net_send"] = "Envía datos (números, texto, true/false, tablas) a los jugadores de la sala. Con un número en to, solo a ese jugador.",
    ["on_net_message"] = "Se llama cuando llegan datos de otro jugador. from es el número de quien envía, data lo que llegó.",
    ["on_net_connect"] = "Se llama al entrar en la sala. id es tu número.",
    ["on_net_join"] = "Se llama cuando alguien entra en la sala. También por cada uno que ya estaba cuando entras.",
    ["on_net_leave"] = "Se llama cuando alguien sale de la sala.",
    ["on_net_error"] = "Se llama si no se puede conectar o se corta. why es \"full\" si la sala está llena.",
    ["net_status"] = "Devuelve \"offline\", \"connecting\", \"online\", \"full\" o \"error\".",
    ["net_id"] = "Devuelve tu número en la sala (1, 2, 3... por orden de llegada). nil antes de entrar.",
    ["net_players"] = "Devuelve los números de todos en la sala, de menor a mayor. Tú incluido.",
    ["net_is_host"] = "true si tu número es el más pequeño de la sala. Úsalo para lo que solo uno debe hacer, como mover enemigos.",
    ["json_encode"] = "Convierte una tabla en texto JSON. json_decode hace lo contrario y devuelve nil si no puede leerlo.",
    ["begin_3d"] = "Empieza a dibujar el mundo 3D. x, y, z es la posición de la cámara, yaw es izquierda/derecha (0 mira al frente, más gira a la derecha), pitch es arriba/abajo, roll es la inclinación (grados). sky son los colores del cielo {arriba, horizonte, suelo}, fog es la niebla {color, distancia de inicio, distancia final}, fov es lo ancho que se ve y far lo lejos que se ve. light es la dirección de donde viene la luz {x, y, z} (donde está el sol), ambient el brillo de las caras sin luz (0 a 1, normalmente 0.58), light_color el color de la luz. Para la noche o el atardecer. ortho = 38 usa proyección ortográfica (lo lejano no se achica; el número son los metros que caben en el alto de la pantalla). flat = true pinta los colores tal cual, sin sombreado de luz, y outline = 3 dibuja líneas del mismo grosor (puntos de pantalla) en el contorno de los objetos y las aristas de las cajas (color outline_color, \"#161616\" por defecto). Con look_x, look_y, look_z la cámara mira a ese punto en vez de usar yaw y pitch. near es la distancia a la que empieza a verse (normal 0.1). Si la subes, se cortan las cosas cercanas, pero puede reducir el parpadeo del suelo lejano.",
    ["end_3d"] = "Termina de dibujar el mundo 3D. Se usa en pareja con begin_3d.",
    ["cube"] = "Dibuja una caja. x, y, z es el centro; w, h, d son ancho, alto y fondo. yaw la gira. Cada cara tiene su propio brillo, así parece sólida. pitch la inclina hacia delante o atrás y roll hacia los lados (tejados, caídas). El orden es el mismo que model.",
    ["cube_line"] = "Dibuja el contorno de una caja.",
    ["sphere"] = "Dibuja una bola. x, y, z es el centro.",
    ["cylinder"] = "Dibuja un cilindro. x, y, z es el centro, h es la altura. Con top_r (radio de arriba) en 0 es un cono.",
    ["plane"] = "Dibuja una superficie plana a la altura y (suelo, piso, techo, agua). Con color2 y tile se vuelve un tablero, y se nota mejor la velocidad.",
    ["triangle_3d"] = "Dibuja un triángulo 3D. Úsalo para carreteras, colinas, aviones y cualquier forma.",
    ["line_3d"] = "Dibuja una línea 3D. Útil para rastros de balas.",
    ["billboard"] = "Dibuja una imagen que siempre mira a la cámara (enemigos, árboles, objetos). size es su altura. frame, frame_w, frame_h eligen un cuadro.",
    ["model"] = "Dibuja un archivo de modelo 3D (.obj / .glb / .gltf). Ponlo en la carpeta models. scale es el tamaño; yaw, pitch, roll lo giran (grados). Si das scale como tabla, por ejemplo {1, 4, 1}, estiras ancho, alto y fondo por separado (se estira en los ejes del modelo antes de girar, así que al girar mantiene el grosor).",
    ["forward_3d"] = "Devuelve la dirección hacia delante de yaw y pitch como dx, dy, dz (largo 1). Para moverse y disparar.",
    ["right_3d"] = "Devuelve la dirección derecha de yaw como rx, rz. Para moverse de lado.",
    ["angle_3d"] = "Devuelve el yaw y el pitch (grados) para mirar del punto 1 al punto 2. Sirve para girar enemigos hacia el jugador o para misiles teledirigidos.",
    ["distance_3d"] = "Devuelve la distancia entre dos puntos.",
    ["ray_hit_cube"] = "Lanza una línea recta desde (ox, oy, oz) hacia (dx, dy, dz) y devuelve a qué distancia toca la caja, o nil. Para balas y línea de visión.",
    ["ray_hit_sphere"] = "Devuelve a qué distancia una línea recta toca una bola, o nil. Para balas de FPS.",
    ["hit_cube"] = "Devuelve true si dos cajas (centro más ancho, alto y fondo) se tocan.",
    ["hit_sphere"] = "Devuelve true si dos bolas se tocan.",
    ["to_screen_3d"] = "Devuelve dónde aparece un punto 3D en la pantalla como sx, sy (nil si está detrás de la cámara). Usa la cámara del último begin_3d, así que úsalo en draw_ui.",
    ["ray_from_screen"] = "Devuelve la línea 3D que pasa por un punto de la pantalla (sx, sy) como ox, oy, oz (inicio) y dx, dy, dz (dirección, largo 1). Es lo contrario de to_screen_3d. Pásala a ray_hit_cube y similares para elegir lo que se hizo clic. Usa la cámara del último begin_3d.",
    ["ground_at"] = "Devuelve dónde está el suelo bajo un punto de la pantalla (sx, sy), como x, z. height es la altura del suelo (0 si se omite). nil si apunta al cielo. Sirve para caminar hasta donde se hizo clic.",
    ["particles_3d"] = "Lanza partículas en un punto 3D. Los mismos tipos que particles (\"explosion\" \"sparks\" \"smoke\" \"dust\" \"confetti\" \"hit\" \"magic\" \"fire\" \"bubbles\" \"hearts\"). Color y cantidad son opcionales. Se dibujan dentro de la escena 3D en el siguiente end_3d.",
    ["float_text_3d"] = "Muestra un texto que sube desde un punto 3D y se desvanece (puntos, daño). Se dibuja encima de la escena 3D.",
    ["glow_3d"] = "Tras glow_3d(true), las cosas se dibujan con su propio color sin oscurecerse por la luz (objetos que brillan, neón, lámparas). glow_3d(false) lo apaga. Cada begin_3d lo vuelve a apagar.",
    ["shadow_3d"] = "Dibuja una sombra redonda en el suelo. size es el diámetro, darkness de 0 a 1 (0.5 si se omite), y es la altura del suelo (0 si se omite). Dibújala antes del objeto (justo después del suelo).",
    ["mouse_lock"] = "true oculta el ratón y lo mantiene en la ventana (para mirar alrededor en un FPS). false lo devuelve.",
    ["mouse_move"] = "Devuelve cuánto se movió el ratón desde el cuadro anterior como mx, my. Funciona con mouse_lock activo.",
    ["image_size"] = "Devuelve el ancho y el alto de una imagen.",
    ["key"] = "true mientras la tecla esté pulsada.",
    ["key_pressed"] = "true solo en el momento de pulsar la tecla. Ideal para saltar o confirmar.",
    ["key_released"] = "true solo en el momento de soltar la tecla.",
    ["mouse_x"] = "Devuelve la posición del ratón en coordenadas de la pantalla del juego.",
    ["mouse_y"] = "Devuelve la posición y del ratón.",
    ["mouse"] = "true mientras un botón del ratón esté pulsado. button es \"left\", \"right\" o \"middle\" (izquierdo si se omite).",
    ["mouse_pressed"] = "true solo en el momento de pulsar un botón del ratón.",
    ["mouse_over"] = "true si el ratón está sobre el objeto. Útil para hacer botones.",
    ["touch_count"] = "Devuelve cuántos dedos tocan la pantalla.",
    ["touch_x"] = "Devuelve la posición del dedo i en coordenadas de la pantalla del juego.",
    ["touch_y"] = "Devuelve la posición y del dedo i.",
    ["touch_id"] = "Devuelve el número del dedo i. El mismo dedo conserva su número hasta que se levanta (el orden i cambia al levantar otros dedos). Sirve para distinguir dedos, p. ej. moverse con uno y saltar con otro.",
    ["touch_pressed"] = "Devuelve true solo en el fotograma en que el dedo i empezó a tocar. Un dedo que se desliza mantenido no cuenta.",
    ["touch_released"] = "Devuelve true solo en el fotograma en que se levantó el dedo con número id (el número de touch_id). Sin número, devuelve true cuando se levanta cualquier dedo.",
    ["find"] = "Busca un objeto por su nombre. Devuelve nil si no existe.",
    ["find_all"] = "Devuelve una tabla con todos los objetos de ese nombre.",
    ["find_group"] = "Devuelve una tabla con todos los objetos de ese grupo. Sirve para tratar juntos objetos con nombres distintos (un murciélago y una seta).",
    ["in_group"] = "Devuelve true si el objeto está en ese grupo.",
    ["self.group"] = "El grupo del objeto, como texto, por ejemplo \"enemy\". Separa con espacios para ponerlo en varios grupos (\"enemy boss\").",
    ["spawn"] = "Crea una copia de un objeto (balas, enemigos, etc.). Pasa un nombre o un objeto.",
    ["remove"] = "Elimina un objeto.",
    ["hit"] = "true si dos objetos se solapan (colisión de rectángulos).",
    ["hit_circle"] = "true si dos círculos se solapan.",
    ["change_scene"] = "Cambia a otra escena.",
    ["current_scene"] = "Devuelve el nombre de la escena actual.",
    ["sound"] = "Reproduce un efecto de sonido. volume va de 0 a 1 (1 si se omite). pitch es la altura (1 normal, 2 una octava arriba, 0.5 abajo). Si suenas el mismo sonido otra vez, el anterior no se corta: se superponen (hasta 9).",
    ["music"] = "Reproduce música en bucle.",
    ["stop_music"] = "Detiene la música.",
    ["pause_music"] = "Pausa la música en su posición actual. resume_music() continúa desde ahí. Cambiar el volumen de la misma canción con music mientras está en pausa la deja en pausa.",
    ["resume_music"] = "Continúa la música pausada con pause_music() desde donde se detuvo.",
    ["music_time"] = "Devuelve cuántos segundos lleva la canción actual (0 si no hay). Sirve para sincronizar juegos de ritmo o efectos con la música.",
    ["width"] = "Devuelve el ancho y el alto de la pantalla del juego.",
    ["height"] = "Devuelve el alto de la pantalla del juego.",
    ["time"] = "Devuelve los segundos desde que empezó el juego.",
    ["fps"] = "Devuelve los fotogramas por segundo.",
    ["random"] = "Devuelve un número entero de a a b. random() solo da un decimal entre 0 y 1.",
    ["print"] = "Muestra valores abajo a la izquierda de la pantalla y en el registro. Útil para comprobar qué pasa.",
    ["quit"] = "Termina el juego.",
    ["if"] = "Ejecuta código solo si la condición es verdadera. Compara con == ~= < > <= >=.",
    ["for"] = "Repite un número fijo de veces.",
    ["while"] = "Repite mientras la condición sea verdadera. Si nunca termina, el juego se congela: ten cuidado.",
    ["local"] = "Crea una variable. Con local, solo se puede usar dentro de ese archivo.",
    ["function"] = "Crea tu propia función (orden).",
    ["math.floor"] = "Quita la parte decimal para obtener un número entero.",
    ["math.abs"] = "Devuelve el valor absoluto (el número sin signo menos).",
    ["math.min"] = "Devuelve el valor menor / mayor. Útil para mantener cosas dentro de la pantalla.",
    ["math.sin"] = "Sirve para hacer que algo se balancee.",
    ["tostring"] = "Convierte un número en texto / un texto en número.",
    ["ipairs"] = "Recorre los elementos de una tabla en orden.",
    ["table.insert"] = "Añade a una tabla / quita de una tabla.",
    ["table.sort"] = "Ordena una tabla. La función de comparación devuelve true solo si a va primero (no uses <=).",
    ["table.concat"] = "Une los textos y números de una tabla en un solo texto, con sep entre ellos.",
    ["on_click"] = "Se llama al hacer clic en el objeto (pulsar y soltar sin moverlo). Útil para botones.",
    ["on_mouse_enter"] = "Se llama cuando el ratón entra en / sale del objeto.",
    ["on_drag_start"] = "Se llama al empezar a arrastrar / en cada fotograma mientras se arrastra. Solo con draggable = true.",
    ["on_drop"] = "Se llama al soltar un objeto arrastrado. other es el objeto de debajo (nil si no hay).",
    ["self.scale"] = "Multiplicador de tamaño (1 es normal). Crece y se encoge desde el centro.",
    ["self.alpha"] = "Opacidad. 0 es invisible, 1 es normal.",
    ["self.z"] = "Orden de dibujo. Los valores mayores se dibujan delante y reciben antes el ratón.",
    ["self.draggable"] = "Ponlo en true para arrastrarlo con el ratón. dragging es true solo mientras se arrastra.",
    ["self.hovered"] = "true mientras el ratón está encima (solo en objetos que usan el ratón).",
    ["self.shadow"] = "Sombra, y color y grosor del borde (rectángulos e imágenes).",
    ["self.outline"] = "Color del contorno de un objeto de texto.",
    ["tween"] = "Cambia valores suavemente. Los segundos, el movimiento (\"out\", \"back\"...) y la función final son opcionales.",
    ["after"] = "Ejecuta la función una vez tras los segundos indicados.",
    ["every"] = "Ejecuta la función una y otra vez cada cierto tiempo. Usa :stop() en el resultado para pararla.",
    ["bounce"] = "Lo hace rebotar un poco. Buena respuesta para los clics.",
    ["stop_tweens"] = "Detiene todos los tweens de ese objeto.",
    ["is_moving"] = "true mientras un tween lo está moviendo.",
    ["ease"] = "Solo calcula una curva de movimiento (t va de 0 a 1).",
    ["lerp"] = "Devuelve un valor entre a y b (a si t es 0, b si t es 1).",
    ["screen_effect"] = "Aplica un efecto a toda la pantalla: \"crt\" \"pixel\" \"vignette\" \"bloom\" \"wave\" \"rgb\" \"gray\" \"sepia\" \"invert\" \"blur\" \"dither\" \"green4\" \"onebit\" \"vhs\" \"grain\" \"glitch\" \"hurt\" \"night\" \"ink\". \"none\" lo quita.",
    ["background_effect"] = "Muestra un fondo animado: \"swirl\" \"waves\" \"dots\" \"stripes\" \"gradient\" \"stars\" \"fog\" \"grid\" \"checker\". \"none\" lo quita.",
    ["shake"] = "Sacude la pantalla. La fuerza (8) y los segundos (0.3) son opcionales.",
    ["flash"] = "Hace destellar la pantalla con ese color un momento.",
    ["fade_out"] = "Oscurece la pantalla poco a poco / la vuelve a aclarar. Puedes pasar una función para cuando termine.",
    ["fade_in"] = "Aparece poco a poco desde una pantalla oscura. Ideal al empezar una escena.",
    ["float_text"] = "Muestra texto que sube flotando y se desvanece. Ideal para mostrar puntos.",
    ["set_alpha"] = "Fija la opacidad de lo que dibujes después (0 a 1). Vuelve a ponerla en 1 al terminar.",
    ["arrange_hand"] = "Coloca las cartas en abanico. Las cartas con selected = true suben un poco.",
    ["arrange_row"] = "Coloca las cosas en fila desde la izquierda.",
    ["arrange_grid"] = "Coloca las cosas en cuadrícula.",
    ["shuffle"] = "Mezcla el orden de una lista (para barajar un mazo).",
    ["pick"] = "Elige un elemento de la lista al azar.",
    ["remove_from"] = "Quita ese elemento de la lista.",
    ["contains"] = "true si el elemento está en la lista.",
    ["object_at"] = "Devuelve el objeto más al frente en esa posición.",
    ["dragging_object"] = "Devuelve el objeto que se está arrastrando (nil si no hay).",
    ["send"] = "Llama a una función del script de otro objeto.",
    ["particles"] = "Lanza partículas en un punto. Tipos: \"explosion\" \"sparks\" \"smoke\" \"dust\" \"confetti\" \"hit\" \"magic\" \"fire\" \"bubbles\" \"hearts\". El color y la cantidad son opcionales.",
    ["emitter"] = "Emite partículas sin parar desde un objeto. :stop() lo detiene. También se detiene si el objeto se borra.",
    ["weather"] = "Hace caer \"rain\" \"snow\" \"petals\" o \"leaves\" por toda la pantalla. El segundo valor es la cantidad (1 es normal). \"none\" lo detiene.",
    ["impact"] = "Temblor, parón y chispas de una vez. Con más power también sale una onda expansiva.",
    ["hit_stop"] = "Congela el juego los segundos indicados para que el golpe pese (entre 0.05 y 0.1).",
    ["hit_flash"] = "Hace destellar un objeto en blanco (o en el color que indiques) un instante.",
    ["blink"] = "Hace parpadear un objeto. Útil para la invencibilidad tras un golpe.",
    ["dissolve"] = "El objeto se deshace y se borra. Si pasas una función, se llama al final en vez de borrarlo.",
    ["shockwave"] = "Una onda expansiva se extiende desde un punto. Puedes elegir tamaño, fuerza y segundos.",
    ["darkness"] = "Oscurece la pantalla (0 a 1, 0 la apaga). El segundo valor es el color de la oscuridad. Solo se ven claros los sitios con light o self.light.",
    ["light"] = "Ilumina un punto durante un fotograma. Llámalo siempre en update o draw. Con flicker = 1 parpadea como una llama.",
    ["self.light"] = "Radio de luz. Con darkness, la zona alrededor de este objeto se ve clara. light_flicker = true la hace parpadear.",
    ["self.trail"] = "true (o la cantidad que quieras) deja una estela al moverse.",
    ["self.ui"] = "true lo dibuja por encima de darkness y queda delante también para el ratón. Para puntuaciones y botones.",
  },
  err = {
    fullwidth = { "Se colaron caracteres de ancho completo", "Hay un espacio o símbolo de ancho completo (como （ ） ＝ ”) donde debería ir una orden o un símbolo. Lua solo puede leer caracteres de ancho normal.", "Vuelve a escribir esos espacios o símbolos de la línea con caracteres normales. El editor de scripts marca los caracteres de ancho completo con fondo rojo." },
    call_nil_global = { "No existe ninguna orden llamada \"{name}\"", "Llamaste a {name}(...), pero ninguna función tiene ese nombre. Lo habitual es una errata o una diferencia de mayúsculas/minúsculas.", "Revisa cómo está escrito. Si es tu propia función, comprueba que function {name}() ... end esté escrito antes del lugar donde la llamas." },
    call_nil_field = { "No existe ninguna función llamada \"{name}\"", "Llamaste a algo.{name}(...), pero ahí no hay ninguna función {name}.", "Revisa cómo está escrito, la diferencia entre . y :, y si el objeto tiene de verdad esa función." },
    call_nil = { "Llamaste a algo vacío (nil)", "Lo que llamaste como función era nil (vacío).", "Revisa el nombre que llamas y que la función exista." },
    call_value = { "Llamaste a algo que no es una función", "Pusiste ( ) detrás de un número, un texto u otra cosa que no es una función.", "Comprueba que una variable y una función no compartan el mismo nombre." },
    index_nil = { "\"{name}\" está vacío (nil)", "Intentaste sacar algo de {name}, como en {name}.xxx, pero {name} no contiene nada (nil). Suele pasar cuando find no encuentra nada.", "Asegúrate de que {name} tenga un valor. Si usas find, usa el resultado solo si se encontró: if {name} then ... end." },
    index_nil_result = { "Intentaste sacar algo de nil", "Escribiste algo como find(\"Nombre\").text, pero no se encontró ningún objeto con ese nombre, así que era nil.", "Comprueba que el nombre del objeto en la escena coincida exactamente con el de find (mayúsculas y espacios incluidos)." },
    find_nil = { "No se encontró ningún objeto llamado \"{name}\"", "find(\"{name}\") no encontró ningún objeto con ese nombre en la escena actual, devolvió nil y luego el código intentó usarlo.", "Comprueba que el nombre en find sea igual al de la lista \"Objetos\" de la izquierda (mayúsculas, minúsculas y espacios). Si el objeto puede desaparecer, úsalo solo cuando exista: if obj then ... end." },
    index_value = { "Intentaste sacar algo de algo que no es una tabla", "Usaste .xxx o [ ] sobre un número o un texto.", "Usa print para ver qué contiene la variable." },
    arith_nil = { "Hiciste cuentas con un valor vacío (nil)", "Uno de los valores de una suma o multiplicación era nil (vacío). Suele pasar con una variable que aún no tiene valor o con un nombre mal escrito.", "Pon primero un número en la variable, por ejemplo en start() (local speed = 300). Revisa también cómo está escrita." },
    arith_string = { "Hiciste cuentas con texto", "Estás calculando con un texto como \"10\" como si fuera un número.", "Conviértelo antes en número con tonumber(\"10\"). Para unir textos, usa .. en lugar de +." },
    arith_other = { "Hiciste cuentas con un valor que no se puede calcular", "Estás sumando (o algo parecido) con una tabla o con true / false.", "Comprueba qué contienen las variables del cálculo." },
    concat = { "Intentaste unir con .. algo que no se puede unir", "Uno de los valores unidos con .. era nil o una tabla.", "Solo se pueden unir números y textos. Si no estás seguro, tostring(valor) es lo más seguro." },
    compare = { "Comparaste cosas que no se pueden comparar", "Usaste < o > entre un número y nil, o entre un número y un texto.", "Comprueba que los dos valores sean números. Si uno es nil, dale antes un número." },
    compare_nil = { "Comparaste un valor vacío (nil)", "Entre los valores comparados aquí con < o > ({name}), uno era nil (vacío). Suele pasar con una variable que aún no tiene valor o con un nombre mal escrito.", "Dale un número antes de comparar (por ejemplo self.hp = 3 en start()). Revisa también cómo está escrito. Mostrando los valores con print sabrás cuál es nil." },
    length = { "Usaste # con algo que no tiene longitud", "Lo que mediste con # era nil o un número.", "# funciona con tablas y textos. Comprueba que tenga un valor." },
    end_missing_at = { "Falta un end", "El function / if / for que empieza en la línea {name} no tiene un end que lo cierre.", "Escribe end al final del bloque que empieza en la línea {name}. Hace falta un end por cada function, if, for y while." },
    end_missing = { "Falta un end", "Un function / if / for no tiene un end que lo cierre.", "Escribe end al final del bloque. Hace falta un end por cada function, if, for y while. Alinear la sangría ayuda a encontrarlo." },
    end_extra = { "Sobran ends", "Hay un end que no cierra nada.", "Borra el end de esa línea o comprueba si falta un if / function más arriba." },
    eof_expected = { "Sobra algo", "Hay algo escrito donde el script ya debería haber terminado. Normalmente sobran ends.", "Revisa los end y los símbolos cerca de esa línea." },
    op_assign = { "Lua no tiene {name}", "\"{name}\" es de otros lenguajes y no funciona en Lua.", "En vez de x {name} 1, escribe x = x + 1 (igual con - * /)." },
    op_incr = { "Lua no tiene ++", "Sumar 1 con \"++\" no funciona en Lua.", "Escribe x = x + 1 en vez de x++." },
    op_neq = { "\"Distinto\" se escribe ~=", "\"!=\" es de otros lenguajes y no funciona en Lua.", "Cambia if a != b then por if a ~= b then." },
    op_eq3 = { "\"Igual\" se escribe ==", "\"===\" es de otros lenguajes y no funciona en Lua.", "Cambia if a === b then por if a == b then." },
    op_ternary = { "Lua no tiene ? :", "\"condición ? A : B\" es de otros lenguajes y no funciona en Lua.", "Escribe x = condición and A or B (p. ej. x = hp > 0 and \"OK\" or \"NO\"). Si A puede ser nil o false, usa if … then … else … end." },
    trailing_comma = { "Sobra una coma antes de )", "Hay una coma después del último valor, como en f(a, b,). Dentro de los paréntesis de Lua el último valor no puede llevar coma.", "Quita la última coma: f(a, b). Dentro de una tabla { } la última coma sí está permitida." },
    op_brace = { "Lua no usa { } para los bloques", "Otros lenguajes envuelven los bloques con { }, pero Lua usa \"then ... end\", \"do ... end\" y \"function ... end\". { } solo sirve para crear tablas.", "Cambia function update(dt) { ... } por function update(dt) ... end, e if a then { ... } por if a then ... end." },
    else_if = { "else if se escribe junto: elseif", "Si separas else if en dos palabras, empiezas un if nuevo dentro del else y falta un end.", "Cambia else if por elseif (sin espacio)." },
    op_and = { "\"Y\" se escribe and", "\"&&\" es de otros lenguajes y no funciona en Lua.", "Cambia if a && b then por if a and b then." },
    op_or = { "\"O\" se escribe or", "\"||\" es de otros lenguajes y no funciona en Lua.", "Cambia if a || b then por if a or b then." },
    op_not = { "\"No\" se escribe not", "\"!\" es de otros lenguajes y no funciona en Lua.", "Cambia if !a then por if not a then." },
    index_key_nil = { "La clave de la tabla es nil", "En tabla[clave] = valor, la clave es nil (nada).", "Comprueba que la variable usada como clave tenga un valor. Un error al escribir su nombre también da nil." },
    index_nan = { "La clave de la tabla es NaN (no es un número)", "En tabla[clave] = valor, la clave es NaN, que sale de un cálculo como 0/0. NaN no puede ser clave.", "Revisa la expresión que calcula la clave. Busca una división entre 0, como dividir por un ancho o tamaño que todavía es 0 (p. ej. size en grid[math.floor(x / size)])." },
    div_zero = { "Divides entre 0", "Intentaste dividir entre 0 con // o %. No se puede.", "Antes de dividir, comprueba con if que el número no sea 0." },
    then_eq = { "Usa == para comparar", "Usaste = dentro de if. = significa \"guardar en\", == significa \"comparar\".", "Cambia if a = 1 then por if a == 1 then." },
    then_missing = { "Falta un then", "if y elseif necesitan then después de la condición.", "Comprueba que tenga la forma if condición then ... end." },
    do_missing = { "Falta un do", "for y while necesitan do detrás.", "Comprueba que tenga la forma for i = 1, 10 do ... end." },
    unfinished_string = { "Un texto no está cerrado", "Un texto que empieza con \" no se cierra antes del final de la línea.", "Pon \" al final del texto. Comprueba también que no sea una ” de ancho completo." },
    paren_missing = { "Falta un )", "Un paréntesis abierto con ( no está cerrado.", "Comprueba que haya tantos ( como )." },
    brace_missing = { "Falta un }", "Una tabla empezada con { no está cerrada.", "Comprueba que haya tantos { como }. Separa los elementos de dentro con ,." },
    eq_expected = { "Algo está mal escrito", "Aparece otra cosa donde debería ir = detrás de un nombre. Lo habitual es una orden mal escrita o unos ( ) olvidados.", "Revisa cómo está escrita la orden de esa línea y si tiene ( )." },
    func_args = { "A una llamada de función le faltan los ( )", "Una llamada de función no tiene ( ).", "Pon ( ) detrás del nombre. Ejemplo: jump() en lugar de self:jump" },
    name_expected = { "Aquí debería ir un nombre", "Detrás de local y function debe ir un nombre. Los nombres no pueden empezar por un dígito ni contener símbolos.", "Empieza los nombres por una letra o _ (p. ej. speed, enemy_count)." },
    malformed_number = { "Un número está mal escrito", "No se puede leer como número, por ejemplo porque hay dígitos y letras juntos.", "Escribe los números como 1.5 o 100. Los nombres no pueden empezar por un dígito." },
    unexpected_symbol = { "Algo está escrito de forma extraña", "Hay un símbolo o una palabra donde no debería.", "Revisa los paréntesis y símbolos de esa línea y de la anterior. Comprueba también si hay caracteres de ancho completo." },
    elif = { "Lua no tiene elif", "El elif de Python se escribe elseif en Lua (una sola palabra, sin espacio entre else e if).", "Cambia elif por elseif. Ejemplo: if a then ... elseif b then ... end" },
    slash_comment = { "Los comentarios con // no funcionan en Lua", "En Lua, // es la división entera (divide y quita los decimales). Por eso las palabras después de // se leyeron como una variable y causaron el error.", "Los comentarios de Lua empiezan con --. Ejemplo: x = 1 -- explicación" },
    square_list = { "Las listas se hacen con { }, no con [ ]", "Escribir [1, 2, 3] es una lista de otros lenguajes. En Lua las tablas se hacen con { }.", "Escríbelo con { } así: { 1, 2, 3 }. Para sacar un valor usa [ ] como list[1] (se cuenta desde 1)." },
    return_last = { "Hay algo escrito después de return", "En Lua, return tiene que ser lo último de su bloque (una función o un if). Después del return viene algo más, así que Lua esperaba un end ahí.", "Mueve return a la última línea, o envuélvelo en un if para salir antes: if condición then return end" },
    stack_overflow = { "Una función se llama a sí misma sin parar", "Una función se llamó a sí misma una y otra vez y nunca se detuvo.", "Comprueba si la función se llama a sí misma y que haya una condición que la detenga." },
    bad_escape = { "Una \\ en el texto está mal usada", "Dentro de \"...\", \\ empieza un código especial como \\n (salto de línea). Si escribes \"C:\\Users\", Lua se detiene en un código que no conoce.", "Escribe dos (\\\\) o usa / (por ejemplo \"images/player.png\")." },
    unfinished_long = { "Un [[ o --[[ no está cerrado", "Un texto largo que empieza con [[, o un comentario largo que empieza con --[[, no tiene el ]] de cierre.", "Añade el ]] que corresponde al [[ que empieza en la línea indicada." },
    break_outside = { "break está fuera de un bucle", "break sale antes de un bucle for o while, pero aquí no está dentro de un bucle.", "Para salir antes de una función usa return. Para salir de un bucle, pon break dentro de for ... end." },
    no_int = { "Se pasó un decimal donde hace falta un número entero", "Se usa un valor como 1.5 donde hace falta un número entero, como una cantidad o una posición.", "Redondéalo hacia abajo con math.floor(valor) o cambia el cálculo para que dé un número entero." },
    too_many_locals = { "Demasiadas variables local", "Una función (o el nivel exterior de un archivo) puede tener como máximo 200 local.", "Agrupa valores relacionados en una tabla (por ejemplo local enemy = { x = 0, y = 0, hp = 3 }) y divide el código largo en funciones." },
    const_assign = { "Se intentó cambiar la constante \"{name}\"", "Una local marcada con <const> no se puede cambiar después.", "Quita <const> si quieres cambiar el valor." },
    concat_list = { "table.concat recibió un {name}", "table.concat solo puede unir textos y números. No puede unir tablas, nil ni true/false.", "Revisa el contenido antes. Para una lista de objetos, crea una tabla solo con los nombres y pásala (p. ej. names[#names+1] = o.name)." },
    sort_order = { "La función de comparación de table.sort es incorrecta", "La función debe devolver true solo cuando a deba ir antes que b. Usar <= o >=, o devolver siempre true, hace imposible el orden y da este error.", "Compara con < o >, como function(a, b) return a.score > b.score end (los valores iguales devuelven false)." },
    insert_args = { "Número incorrecto de valores para table.insert", "table.insert solo acepta (tabla, valor) o (tabla, posición, valor). Pasar dos o más valores a la vez, o solo la tabla, da este error.", "Inserta de uno en uno (p. ej. table.insert(list, a) table.insert(list, b)). Para guardar x e y juntos, agrúpalos: table.insert(list, { x = 1, y = 2 })." },
    pos_bounds = { "La posición para {name} está fuera de la tabla", "En table.insert la posición debe ir de 1 a longitud+1, y en table.remove de 1 a longitud. Un número mayor o 0 da este error.", "Para añadir al final, omite la posición: table.insert(list, v). Comprueba la longitud con #list antes de borrar." },
    bad_arg_nil = { "A \"{name}\" le falta un valor", "El valor número {arg} pasado a {name}(...) es nil (todavía vacío) o falta. Suele deberse a un nombre de variable mal escrito o a usar una variable antes de darle un valor.", "Mira cómo se escribe {name} en la Lista de órdenes y pasa todos los valores que necesita." },
    bad_arg = { "\"{name}\" recibió un tipo de valor equivocado", "{name}(...) recibió un valor del tipo equivocado, por ejemplo un texto donde debería ir un número.", "Mira cómo se escribe {name} en la Lista de órdenes." },
    bad_arg_range = { "Un valor pasado a \"{name}\" está fuera de rango", "El valor número {arg} pasado a {name}(...) es del tipo correcto (un número, por ejemplo), pero está fuera del rango que se puede usar (un número negativo o demasiado grande).", "Comprueba con print cuánto vale y mantenlo dentro del rango que se puede usar." },
    for_number = { "Los números del for no son correctos", "En for i = a, b do, a o b no es un número (por ejemplo, nil).", "Comprueba que los valores usados en for sean números." },
    for_syntax = { "Este for está mal escrito", "El for de Lua no se escribe como for i = 1 to 10, for (i = 0; i < 10; i++), 1..10 o for i in 10 de otros lenguajes.", "Para contar, escribe for i = 1, 10 do … end (inicio, fin con una coma). Para recorrer una tabla, escribe for i, v in ipairs(list) do … end." },
    for_table = { "Se puso una tabla directamente después de in", "En for _, o in find_all(\"Coin\") do, la tabla (el resultado de find_all o find_group, etc.) está justo después de in, y Lua no puede sacar sus elementos uno a uno.", "Envuélvela en ipairs( ): for _, o in ipairs(find_all(\"Coin\")) do. Usa siempre ipairs para recorrer los elementos de una tabla." },
    for_nil = { "La tabla después de in es nil", "En for _, v in ipairs(list) do (o pairs), list todavía no tiene nada (nil). Lo habitual es que la tabla nunca se creó o que el nombre de la variable está mal escrito.", "Crea la tabla antes de usarla: local list = {} . Si usas el resultado de find_all(\"Nombre\"), revisa también cómo está escrito el nombre." },
    local_fn_self = { "Una función local no puede llamarse a sí misma", "Al escribir local {name} = function() ... end, el nombre {name} solo existe después del end. Por eso, llamar a {name}() dentro de la función llama a un {name} que todavía está vacío (nil).", "Escríbelo como local function {name}() ... end . Así la función también puede llamar a {name} desde dentro." },
    for_count = { "Se usó una tabla como número del for", "En for i = 1, b do, b es una tabla (como el resultado de find_all) en lugar de un número.", "Usa # para obtener la cantidad: for i = 1, #list do. Para recorrer los elementos, for _, o in ipairs(list) do es más fácil." },
    plus_string = { "Se usó + con texto", "En Lua, + solo suma números. No se puede unir texto y un número con +, como en \"Puntos: \" + score.", "Usa .. para unir texto: \"Puntos: \" .. score. Si querías sumar números, comprueba que no se haya colado texto (tonumber convierte texto en número)." },
    random_empty = { "El rango de random está al revés", "En random(a, b), a es mayor que b (p. ej. random(10, 1)), así que no hay ningún número que elegir.", "Pon primero el número menor: random(1, 10). Si usas variables, comprueba que a no supere a b." },
    method_global = { "{name} no se llama con :", "Escribiste obj:{name}(...), pero {name} es un comando normal, no una función dentro del objeto.", "Pasa el objeto como primer valor: {name}(obj) en lugar de obj:{name}()." },
    endless_loop = { "Este bucle nunca termina", "Un bucle while o repeat siguió ejecutándose durante 5 segundos, así que el juego se detuvo (si no, la ventana se congelaría).", "Comprueba que la variable de la condición cambie dentro del bucle (por ejemplo x = x + 1 dentro de while x < 10 do). Para un movimiento que avanza un poco en cada fotograma, escríbelo en update(dt) en lugar de un bucle." },
    user_error = { "Tu script se detuvo con error", "", "Se llamó a un error(\"...\") (o assert) escrito en tu script. El texto de arriba es el mensaje que escribiste. Si no querías detenerte aquí, revisa la condición y los valores justo antes de esa línea." },
    engine = { "Una orden del juego informó de un problema", "", "Lee el mensaje y revisa el nombre del archivo o el valor. Escribe las rutas de imágenes y sonidos desde la carpeta del proyecto (p. ej. images/player.png)." },
  },
