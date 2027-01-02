  help = {
    start = [==[
# Bem-vindo ao Hopla
Hopla é um motor de jogos que torna fácil criar jogos 2D. Coloque imagens e formas numa cena, adicione algumas linhas de script para movê-las e pronto: você tem um jogo para jogar.
# Faça um jogo em 5 minutos
- Na lista de projetos, digite um nome e clique em "Criar". Você recebe um exemplo com um jogador e uma moeda.
- Clique em "▶ Executar jogo" (F5) no topo para jogar. Mova o jogador com as setas e pegue a moeda.
- Selecione o jogador em "Objetos" à esquerda e clique em "Abrir" no Inspetor à direita para ver o script dele.
- Troque speed = 300 por 600 e salve (Ctrl+S). O jogo em execução fica mais rápido na hora.
! Um jogo em execução reinicia sozinho toda vez que você salva um script. Mude um pouco, salve e veja como se move. Esse é o truque.
# O que experimentar depois
- Adicione mais objetos com "＋Retâng.", "＋Círculo" e "＋Texto"
- Arraste imagens (png / jpg) para a janela para importá-las e coloque-as a partir de "Recursos" embaixo
- Ligue um script novo a um objeto e escreva o movimento dentro de update(dt)
- Procure comandos na "Lista de comandos". Você pode copiar os exemplos e usá-los do jeito que estão
- Clique em "Jogar os exemplos" na tela inicial para jogar 8 jogos feitos com Hopla e ler os scripts
- Faça um jogo completo do começo ao fim: o tutorial "Make your first game" (docs/TUTORIAL.en.md). A versão pronta está em sample-code/coin-catch
]==],
    screen = [==[
# A tela do editor
## Barra superior
- Salvar, Desfazer, Refazer: as alterações também são salvas automaticamente
- ▶ Executar jogo (F5): salva e depois inicia o jogo
- Exportar: cria uma versão para dar a outras pessoas (um exe e os recursos)
- Opções: idioma, tamanho da interface, tamanho do texto e mais
- Ajuda (F1): esta janela
## Esquerda: cenas e objetos
- Uma cena é um "lugar" do jogo (tela de título, fase 1...). O jogo começa pela cena marcada com ★
- Objetos são as coisas de uma cena (retângulos, círculos, textos, imagens). Quanto mais acima na lista, mais à frente o objeto é desenhado
## Centro: a vista da cena
- Clique para selecionar, arraste para mover, arraste os quadradinhos dos cantos para mudar o tamanho
- A roda do mouse dá zoom. Arrastar com o botão direito (ou Espaço + arrastar) move a vista
- A moldura ciano é o que aparece na tela do jogo
## Direita: o Inspetor
- Mude o nome, a posição, o tamanho, a cor etc. do objeto selecionado. Também dá para arrastar os campos numéricos para a esquerda e a direita
- Sem nada selecionado, mostra as configurações do projeto, como o título do jogo e o tamanho da tela
## Embaixo: recursos
- A lista das suas imagens, sons e scripts. Arraste arquivos para a janela para importá-los
]==],
    script = [==[
# O que é um script?
Um script é um pequeno programa que descreve como um objeto se move. O Hopla usa uma linguagem chamada Lua. Quando você liga um script a um objeto, self dentro do script é esse objeto.
# As três funções
> function start()
>   -- roda uma vez quando a cena começa
> end
>
> function update(dt)
>   -- roda a cada quadro (cerca de 60 vezes por segundo). dt = segundos desde o quadro anterior
>   self.x = self.x + 100 * dt   -- 100 para a direita a cada segundo
> end
>
> function draw()
>   -- roda a cada quadro na hora de desenhar (opcional)
> end
# Variáveis
Uma variável é uma caixa que guarda um valor. Com local, ela só pode ser usada dentro daquele script.
> local speed = 300
> local name = "Hop"
> local alive = true
# Se ... então (if)
> if key("right") then
>   self.x = self.x + speed * dt
> elseif key("left") then
>   self.x = self.x - speed * dt
> else
>   -- nenhuma das duas teclas está pressionada
> end
! Para comparar, use == (dois sinais de igual). Um único = significa "guardar em", então usá-lo dentro do if dá erro.
# Repetir (for)
> for i = 1, 5 do
>   spawn("Star", i * 100, 50)
> end
# Criar uma função
> local function jump()
>   self.vy = -500
> end
# Tabelas (listas)
> local items = { "chave", "mapa" }
> table.insert(items, "moeda")
> print(#items)   -- 3
# Usar outros objetos
> local coin = find("Moeda")
> if coin and hit(self, coin) then
>   remove(coin)
> end
! Quando find não encontra nada, ele devolve nil. Conferir antes, como em if coin and ..., evita erros.
]==],
    motion = [==[
# Movimento suave (tween)
Com tween você muda um valor "em quantos segundos e com que tipo de movimento". Posição, tamanho, rotação, opacidade: qualquer número pode se mover.
> tween(self, { x = 500, y = 200 }, 0.5)   -- para (500, 200) em 0,5 segundo
> tween(self, { scale = 1.5, rotation = 90 }, 0.3, "back")
> tween(self, { alpha = 0 }, 1, "in", function()
>   remove(self)   -- remover depois de sumir
> end)
! Movimentos: "linear" (constante) "in" (acelera) "out" (desacelera, o mais comum) "inout" "back" (passa um pouco e volta) "elastic" (mola) "bounce" (quica)
## Executar algo depois
> after(1, function() print("passou 1 segundo") end)
> every(0.5, function() spawn("Star", random(0, 800), 0) end)
## Valores que mudam a aparência
- self.scale: multiplicador de tamanho (1 é normal). Cresce a partir do centro
- self.alpha: opacidade (0 invisível, 1 normal)
- self.z: ordem de desenho. Valores maiores ficam na frente
- self.shadow = true adiciona sombra, self.border = "black" adiciona borda (retângulos e imagens)
- Em textos, self.outline = "black" adiciona contorno
# Efeitos de tela
## Efeitos na tela inteira
> screen_effect("crt")        -- visual de TV antiga
> screen_effect("pixel", 2)   -- o segundo valor é a força
> screen_effect("none")       -- desligar
! Disponíveis: "crt" "pixel" "vignette" (bordas escuras) "bloom" (partes claras brilham) "wave" (ondulado) "rgb" (separação de cores) "gray" (preto e branco) "sepia" "invert" (cores invertidas) "blur" (desfoque) "dither" (pontilhado, menos cores) "green4" (quatro verdes) "onebit" (duas cores) "vhs" (fita de vídeo) "grain" (granulado) "glitch" (tela com defeito) "hurt" (vermelho ao levar dano) "night" (noite) "ink" (contornos)
## Fundos animados
> background_effect("swirl", "#1B7A93", "#0B2F45", 0.6)
! Disponíveis: "swirl" "waves" "dots" "stripes" "gradient" "stars" (céu estrelado em movimento) "fog" (névoa) "grid" (grade até o horizonte) "checker" (xadrez). Você escolhe duas cores e a velocidade
## Dar uma boa sensação
> shake(10, 0.3)                  -- tremer a tela (força, segundos)
> flash("white", 0.2)             -- um clarão rápido
> float_text("+10", self.x, self.y, "yellow")   -- texto que sobe flutuando
> bounce(self)                    -- um pulinho
> fade_out(0.5, function() change_scene("stage2") end)
## Escrever seu próprio shader (avançado)
Crie uma pasta shaders no projeto, coloque um arquivo .fs e use com screen_effect("shaders/my.fs"). Basta escrever uma função chamada effect.
> vec4 effect(vec4 color, vec2 uv) {
>   return vec4(1.0 - color.rgb, color.a);   // inverter as cores
> }
! Valores disponíveis: time (segundos) resolution (tamanho da tela) strength (força). Com background_effect também color1 e color2
]==],
    cards = [==[
# Fazer um jogo de cartas
O Hopla tem o que jogos de cartas costumam precisar: organizar a mão, selecionar com clique, mover arrastando e embaralhar o baralho. Abra também o exemplo card-demo.
## Tocar com o mouse
Escreva estas funções num script e elas serão chamadas quando o objeto for tocado com o mouse.
> function on_click()          -- clicou (pressionou e soltou sem mover)
>   self.selected = not self.selected
> end
>
> function on_mouse_enter()    -- o mouse entrou
>   tween(self, { scale = 1.1 }, 0.1)
> end
>
> function on_mouse_exit()     -- o mouse saiu
>   tween(self, { scale = 1 }, 0.1)
> end
Quando objetos se sobrepõem, só o da frente (o de maior z) reage.
## Arrastar
Marque "Pode ser arrastado" no Inspetor, ou coloque self.draggable = true.
> function on_drop(other)      -- soltou. other é o objeto embaixo (nil se não houver)
>   if other and other.name == "Slot" then
>     tween(self, { x = other.x, y = other.y }, 0.2)
>   end
> end
## Organizar a mão
> arrange_hand(hand, width() / 2, 500, 90, 4)
Passe o x do centro, o y, o espaço entre as cartas e a inclinação, e elas se organizam em leque suavemente. Cartas com selected = true sobem um pouco. Para uma fila use arrange_row; para uma grade, arrange_grid.
## Montar um baralho
> local deck = {}
> for n = 1, 10 do table.insert(deck, n) end
> shuffle(deck)                    -- embaralhar bem
> local top = table.remove(deck)   -- comprar uma carta
> local card = spawn("Card", 0, 0) -- copiar a carta modelo
> card.number = top
! Coloque uma carta modelo na cena, desmarque "Visível" e crie mais com spawn
## Pedir algo a outro objeto
> send("Dealer", "play")   -- chama play() no script de Dealer
Use quando o script de uma carta precisa avisar o script que conduz o jogo.
]==],
    genre = [==[
# Efeitos por gênero
Aqui estão efeitos muito usados em jogos de vários gêneros. Só de combiná-los o seu jogo ganha o clima certo. No exemplo fx-demo, aperte as teclas 1 a 5 para alternar.
## Partículas
> particles(self.x, self.y, "explosion")    -- explosão
> particles(x, y, "confetti")               -- confete
> particles(x, y, "magic", "#7FD8FF", 40)   -- dá para escolher cor e quantidade
! Tipos: "explosion" "sparks" (faíscas) "smoke" (fumaça) "dust" (poeira) "confetti" "hit" (acerto) "magic" (brilhos) "fire" (fogo) "bubbles" (bolhas) "hearts" (corações)
Para soltar sem parar, use emitter.
> local fire = emitter(self, "fire", 30)   -- 30 por segundo
> fire:stop()                              -- parar
## Ação: golpes com peso
> impact(x, y)           -- tremor + pausa de impacto + faíscas de uma vez
> hit_flash(enemy)       -- o inimigo pisca em branco por um instante
> hit_stop(0.08)         -- congela o jogo por uma fração de segundo
> blink(self, 1)         -- pisca por 1 segundo (invencível após levar dano)
> dissolve(enemy, 0.8)   -- derrete e some
> shockwave(x, y, 300)   -- onda de choque como ondas na água
## Tiro
> background_effect("stars", "white", "#05060F", 2)   -- céu estrelado em movimento
> self.trail = true                                    -- deixa um rastro
> screen_effect("bloom")                               -- faz os tiros claros brilharem
## Terror e exploração
> darkness(0.9)              -- escurece a tela (0 desliga)
> self.light = 200           -- só a área em volta deste objeto fica clara
> self.light_flicker = true  -- tremula como uma chama
> light(x, y, 150)           -- ilumina um ponto (chame sempre em update ou draw)
> screen_effect("grain")     -- granulado de filme
! O raio de luz também pode ser definido no Inspetor. Marque "Mostrar na frente como UI" em placares e botões para não escurecerem
## RPG e jogos tranquilos
> weather("snow")           -- neve. "rain" (chuva) "petals" (pétalas) "leaves" (folhas), "none" para
> screen_effect("night")    -- um azul noturno
> screen_effect("sepia")    -- para cenas de lembrança
> background_effect("fog")  -- névoa
## Retrô
> screen_effect("dither")   -- menos cores, pontilhado
> screen_effect("green4")   -- quatro verdes, como um portátil antigo
> screen_effect("onebit")   -- duas cores
> screen_effect("vhs")      -- visual de fita de vídeo
> background_effect("grid", "#FF4FD8", "#2A0A4A")   -- grade anos 80 até o horizonte
! Só um efeito de tela por vez. Chamar screen_effect substitui o anterior
]==],
    game = [==[
# Base para ação e RPG
Quatro ferramentas para terminar um jogo de ação ou um RPG. O exemplo platformer usa todas.
## Mapa de blocos (tilemap)
Cada caractere é um bloco. Escreva o mapa no script ou num arquivo de texto (ex.: maps/stage1.txt).
> local map = tilemap{
>   tile = 32,                                -- tamanho do bloco
>   file = "maps/stage1.txt",                 -- ou map = { "....", "####" }
>   tiles = {
>     ["#"] = "images/ground.png",            -- imagem
>     ["="] = "#8B5A2B",                      -- cor
>     ["%"] = { image = "images/tiles.png", frame = 2, frame_w = 16, frame_h = 16 },
>   },
>   solid = "#=%",                            -- caracteres em que você bate
> }
! map:replace("o", ".") transforma as marcas do mapa numa lista de lugares. Útil para pôr moedas ou inimigos.
## Mover com colisão (move)
move para nos blocos sólidos e nos objetos com solid = true.
> vy = vy + 2000 * dt                       -- gravidade
> local hx, hy = move(self, vx * dt, vy * dt)
> if hy then vy = 0 end
> if self.on_ground and key_pressed("space") then vy = -800 end
! self.on_ground indica que o objeto está no chão. Use para saber se ele pode pular.
## Animação quadro a quadro
Mostre várias imagens em sequência, ou corte uma imagem em quadros do mesmo tamanho.
> animate(self, { "images/walk1.png", "images/walk2.png" }, 8)
> self.frame_w, self.frame_h = 16, 16       -- tamanho de um quadro
> animate(self, { 1, 2, 3, 4 }, 10)         -- 1, 2, 3... a partir do canto superior esquerdo
! Pode chamar toda vez no update. A mesma animação não recomeça.
## Câmera
> camera_follow(self, 0.85)                 -- seguir (0 = na hora, perto de 1 = mais suave)
> camera_limit(map)                         -- não mostrar fora do mapa
> camera.zoom = 2                           -- 2 vezes maior
Objetos com ui = true e o que for desenhado em draw_ui ficam fixos na tela, não importa a câmera. Use para pontos e botões.
## Salvar
O que foi salvo continua lá depois de fechar o jogo. Fica em "Documentos/Hopla/saves/<nome do jogo>.lua".
> local best = load_save("best", 0)         -- 0 se não houver nada
> if score > best then save("best", score) end
> delete_save()                             -- apagar tudo
! Dá para salvar números, texto, true/false e tabelas.
## Idiomas (jogar em outros idiomas)
Crie lang/en.lua (etc.) na pasta do jogo e escreva "original = tradução". Envolva o texto com tr.
> -- lang/en.lua
> return { ["はじめる"] = "Start", ["スコア {1}"] = "Score {1}" }
> text(tr("はじめる"), 100, 100, 32)
> text(tr("スコア {1}", score), 10, 10, 24)   -- score entra em {1}
> if language_button(20, 20) then return end  -- ao tocar, o próximo idioma
! Começa no idioma do sistema, senão em inglês, senão no original. A escolha é salva. Objetos de texto são traduzidos sem tr.
]==],
    physics = [==[
# Física 2D
O motor calcula as quedas, colisões, quiques, rolagens e empilhamentos. O exemplo physics usa tudo isso.
## Como usar
Basta escrever body num objeto. Também dá para escolher em «Física» no inspetor.
- body = "dynamic" : se move. Cai com a gravidade, quica ou rola ao bater (caixas, bolas, o jogador)
- body = "static" : nunca se move. Para chão, paredes e plataformas
- body = "kinematic" : você move o x, y pelo script. Leva junto o que estiver em cima (plataformas móveis, elevadores)
> { name = "Ball", type = "circle", x = 300, y = 0, w = 40, h = 40, body = "dynamic", bounce = 0.7 }
! Círculos (type = "circle") colidem como círculos, o resto como caixas. Com shape = "circle" uma imagem também fica redonda.
! As casas solid de um tilemap viram paredes fixas automaticamente.
## Propriedades
- bounce : quique (0 a 1)
- friction : aderência (0 é gelo, o normal é 0.6)
- density : peso (o normal é 1)
- fixed_rotation = true : não gira (bom para o jogador)
- gravity_scale : quanto a gravidade age (0 flutua, -1 cai para cima)
- bullet = true : projétil muito rápido (não atravessa paredes finas)
- sensor = true : atravessa tudo mas avisa do contato (metas, espinhos, itens)
- damping : resistência do ar
## Empurrar e mover
> push(self, 0, -600)        -- um empurrão para cima (pulo)
> force(self, 1500, 0)       -- empurra enquanto for chamado a cada quadro (foguete, vento)
> set_velocity(self, 300, nil)  -- define a velocidade (nil mantém esse eixo)
> local vx, vy = get_velocity(self)
> set_spin(self, 360)        -- gira (graus por segundo)
> explode(x, y, 200, 12)     -- joga tudo pelos ares
! Mudar x, y diretamente teletransporta o objeto (a velocidade continua).
! self.on_ground diz se algo está tocando os pés dele.
## Quando bate
> function on_hit(other, info)
>   if other.name == "Enemy" then hp = hp - 1 end
>   if info.speed > 300 then sound("sounds/hit.wav") end
> end
! on_hit vai no script do objeto. other é o que ele atingiu (o mapa, se for tilemap) e info.speed a velocidade da batida. No main.lua dá para escrever on_hit(a, b, info).
## Ligar
> hinge(self, nil, cx, cy, 90, 5000)    -- prender na tela e girar com motor
> hinge(wheel, car, wheel.x + 20, wheel.y + 20)  -- colocar uma roda num carro
> rope(self, { x = 640, y = 40 })       -- pendurar num ponto (pêndulo)
> rope(a, b, 80)  /  rope(a, b, nil, 4)  -- corda / mola
! hinge e rope devolvem uma ligação. unjoin(ligação) a remove.
## Consultar
> local o, hx, hy = physics_ray(x1, y1, x2, y2)  -- a primeira coisa numa linha
> local o = physics_at(mouse_world())            -- o que está num ponto
> physics_gravity(0, 0)                          -- sem gravidade (o normal é 0, 980)
! Como referência, 50 pixels = 1 metro. Coisas muito pequenas (menos de 5 pixels) ou enormes costumam se mover de um jeito estranho.
]==],
    three = [==[
# 3D e visão em primeira pessoa
Faça jogos em que você vê um mundo 3D com os próprios olhos, como corrida, FPS e combate aéreo. Os exemplos race3d, fps3d e flight3d usam tudo isso.
## Desenhar em 3D
Dentro de draw, tudo entre begin_3d e end_3d é o mundo 3D. y é para cima e 1 é mais ou menos um metro. O x, y, z de uma forma é o centro.
> function draw()
>   begin_3d{ x = px, y = 1.6, z = pz, yaw = yaw, pitch = pitch,
>             sky = { "#4A90D9", "#D8ECF7", "#6E9E54" }, fog = { "#D8ECF7", 40, 300 } }
>   plane(0, 0, 0, 200, 200, "#6EAA4E", "#66A048", 10)
>   cube(0, 1, -10, 2, 2, 2, "#0092B8")
>   sphere(4, 1, -12, 1, "red")
>   billboard("images/enemy.png", -4, 1, -12, 2)
>   end_3d()
> end
! A câmera é ajustada com yaw (esquerda/direita; 0 olha para frente, mais vira à direita), pitch (cima/baixo) e roll (inclinação). Você também pode dar look_x, look_y, look_z para mirar um ponto.
! sky são as cores do céu {cima, horizonte, chão}; fog é {cor, distância inicial, distância final}. Quando o que está longe some na neblina, o mundo parece grande e fica rápido.
## Formas
- cube(x, y, z, w, h, d, color, yaw) / cube_line(...)
- sphere(x, y, z, r, color)
- cylinder(x, y, z, r, h, color, top_r)
- plane(x, y, z, w, d, color, color2, tile)
- triangle_3d(x1, y1, z1, x2, y2, z2, x3, y3, z3, color)
- line_3d(...) / billboard(path, x, y, z, size) / model("models/car.obj", x, y, z, scale, yaw, pitch, roll)
! Um cylinder com top_r 0 é um cone (folhas de árvore). plane com color2 e tile é um xadrez. billboard é uma imagem que sempre olha para você (inimigos, árvores). model desenha arquivos .obj / .glb / .gltf da pasta models.
## Andar e olhar em volta
> local dx, dy, dz = forward_3d(yaw, pitch)
> x, z = x + dx * speed * dt, z + dz * speed * dt
> local rx, rz = right_3d(yaw)
> if mouse_pressed("left") then mouse_lock(true) end
> local mx, my = mouse_move()
> yaw = yaw + mx * 0.12
! mouse_lock(true) esconde o mouse para olhar em volta. mouse_lock(false) devolve. É gentil deixar a tecla Esc fazer isso.
## Colisões
> local d = ray_hit_sphere(x, 1.6, z, dx, dy, dz, ex, ey, ez, 1)
> local w = ray_hit_cube(x, 1.6, z, dx, dy, dz, wx, wy, wz, 4, 3, 4)
> if d and (not w or d < w) then score = score + 100 end
> if hit_sphere(bx, by, bz, 0.5, ex, ey, ez, 2) then boom() end
> local sx, sy = to_screen_3d(ex, ey, ez)
! Os comandos que começam com ray_hit_ devolvem a que distância uma linha reta (um tiro ou um olhar) acerta, ou nil se errar. Desenhe a pontuação e a mira em draw_ui para que fiquem por cima do 3D.
## Clique, luz e efeitos
> local x, z = ground_at(mouse_x(), mouse_y(), 0)
> local ox, oy, oz, dx, dy, dz = ray_from_screen(mouse_x(), mouse_y())
! ray_from_screen e ground_at são o inverso de to_screen_3d: transformam um ponto da tela num lugar 3D (escolher coisas, andar até onde clicou).
> begin_3d{ x = 0, y = 6, z = 10, pitch = -30, light = { -1, 0.4, 0.2 }, ambient = 0.3, light_color = "#FFB080" }
> shadow_3d(px, pz, 1.2, 0.5)
> particles_3d(ex, ey, ez, "explosion")
> float_text_3d("+100", ex, ey + 1, ez, "yellow")
! light é a direção de onde vem a luz, ambient é o brilho das faces escuras. Depois de glow_3d(true), as coisas brilham na própria cor. cube também inclina com pitch e roll.
> begin_3d{ x = 20, y = 20, z = 20, look_x = 0, look_y = 0, look_z = 0, ortho = 38, flat = true, outline = 3 }
! ortho dá uma vista ortográfica (para quebra-cabeças e simulações vistos de cima; o que está longe não diminui). flat pinta as cores sem sombreamento de luz e outline desenha linhas da mesma grossura no contorno e nas arestas das caixas.
## Formas 2D
- triangle(x1, y1, x2, y2, x3, y3, color) / polygon({x1, y1, x2, y2, ...}, color)
- image_part(path, sx, sy, sw, sh, x, y, w, h, color)
! polygon também preenche formas côncavas (estradas inclinadas, aviões). image_part estica parte de uma imagem para qualquer tamanho (paredes de um raycaster).
]==],
    online = [==[
# Jogo online
Jogadores que entram na mesma "sala" podem enviar dados uns aos outros. O exemplo online usa tudo isso.
## Como funciona
Os jogos não se ligam diretamente. Comunicam através de um "servidor de retransmissão". O servidor dá a cada pessoa na sala um número (1P, 2P...) e repassa o que você envia para os outros da mesma sala.
! Para experimentar, rode node server/relay.js no seu computador e abra o jogo duas vezes. server/README.md explica como colocá-lo na internet.
## Entrar numa sala
> net_join("lobby")   -- entrar na sala lobby
! Escreva o endereço do servidor em online_server no project.lua (exemplo: online_server = "wss://hopla-relay.seunome.workers.dev"). Também pode passá-lo direto: net_join("lobby", "ws://...").
! As salas são separadas por título do jogo, então jogadores de jogos diferentes não se misturam. Uma sala tem até 16 jogadores.
## Enviar e receber
> net_send({ kind = "pos", x = self.x, y = self.y })   -- enviar para todos
> net_send({ kind = "hit" }, 2)                         -- enviar só para 2P
> function on_net_message(from, data)
>   if data.kind == "pos" then ... end
> end
! Dá para enviar números, texto, true/false e tabelas. Objetos e funções não, então envie valores como x e y.
! Enviar a cada quadro é demais. Para posições, 10 a 20 vezes por segundo bastam. Aproximar-se um pouco da posição recebida a cada quadro deixa o movimento suave.
## Entradas e saídas
- on_net_connect(id) : você entrou na sala. id é o seu número
- on_net_join(id) : alguém chegou (também é chamado para cada um que já estava quando você entra)
- on_net_leave(id) : alguém saiu
- on_net_error(why) : não conectou ou caiu ("full" significa sala cheia)
## Consultar
> net_status()   -- "offline" / "connecting" / "online" / "full" / "error"
> net_id()       -- o seu número
> net_players()  -- números de todos na sala (incluindo você)
> net_is_host()  -- o seu número é o menor?
! Para coisas que um só jogador move e envia a todos, como inimigos ou uma bola, deixe com quem tem net_is_host() true e nada sai de sincronia.
! O servidor só repassa os dados e não tem proteção contra trapaça. Não serve para jogos com prêmios ou dinheiro.
! json_encode(tabela) e json_decode(texto) convertem entre tabelas e texto JSON.
]==],
    api = [==[
# Lista de comandos
Estes são os comandos que você pode usar nos scripts. Pesquise com a caixa no topo. Clique em "Copiar" num exemplo para colá-lo do jeito que está. No editor de scripts, aperte F1 sobre um comando para vir até aqui.
! As cores são escritas como "red", "#ff8800" ou {255, 128, 0}. Cores com nome: white black red green blue yellow orange purple pink gray skyblue brown
! Nomes das teclas: "left" "right" "up" "down" "space" "enter" "escape" "shift" "ctrl" "a"-"z" "0"-"9" "f1"-"f12" "alt" "tab" "backspace" "delete" "home" "end" "pageup" "pagedown", teclado numérico "kp0"-"kp9", símbolos como "-" "," "." "/"
]==],
    errors = [==[
# Como corrigir erros
Erros não são motivo de preocupação. O Hopla mostra em que arquivo e linha está o problema, o que aconteceu e como corrigir. Aqui estão os mais comuns.
! Clique em "Abrir o script e corrigir" no cartão de erro e a linha aparece em vermelho. Corrija e salve, e o jogo reinicia sozinho.
]==],
    keys = [==[
# Atalhos
## Editor
- Ctrl+S: salvar
- Ctrl+Z / Ctrl+Y: desfazer / refazer
- Ctrl+D: duplicar o objeto selecionado
- Ctrl+C / Ctrl+X / Ctrl+V: copiar / recortar / colar o objeto selecionado (também em outra cena)
- Clique duplo num objeto (na cena ou na lista) / pressionar { } na lista: abrir o script dele
- Campos numéricos aceitam contas (ex.: 1280/2, 100+32, (720-64)*0.5)
- Delete: apagar o objeto selecionado
- Setas: mover o objeto selecionado uma casa da grade (de 1 em 1 com Shift)
- Segure Alt ao arrastar: não encaixar na grade
- Segure Shift ao arrastar um canto: manter as proporções
- Roda: zoom / arrastar com o botão direito, o do meio ou Espaço + arrastar: mover a vista
- F5: executar o jogo / F1: ajuda
## Editor de scripts
- Ctrl+S: salvar / Ctrl+Z: desfazer / Ctrl+Y: refazer / Ctrl+C: copiar linha / Ctrl+X: recortar linha / Ctrl+/: comentar ou descomentar linha / Ctrl+V: colar
- Shift+setas / Shift+Home, End / Shift+clique: selecionar texto (Ctrl+A seleciona tudo). Com uma seleção, Ctrl+C / Ctrl+X copiam ou recortam, digitar ou Delete substitui ou apaga, Tab / Shift+Tab indentam ou desindentam as linhas, Ctrl+/ comenta. Esc desfaz a seleção
- Ctrl+← / Ctrl+→: mover por palavra (com Shift, selecionar) / clique duplo: selecionar uma palavra / Ctrl+Backspace: apagar a palavra anterior
- Alt+↑ / Alt+↓: mover a linha (ou as selecionadas) para cima ou para baixo / Ctrl+D: duplicar a linha (ou as selecionadas)
- PageUp / PageDown: subir ou descer uma tela / Ctrl+Home / Ctrl+End: ir para o início ou o fim do arquivo (com Shift para selecionar)
- Ctrl+F: buscar (digite para buscar / Enter ou F3: próximo / Shift+Enter: anterior / Esc: fechar)
- Ctrl+H: substituir (em cima o texto a buscar, embaixo o substituto. Tab troca de campo / Enter: substitui um e vai ao próximo / Ctrl+Enter ou "Tudo": substitui todos. Ctrl+Z desfaz)
- Ctrl+G: ir para a linha (digite o número e Enter)
- Tab ou Enter: aceitar uma sugestão / Cima e Baixo: escolher / Esc: fechar sugestões
- Dentro de find(" / image(" / sound(" / change_scene(" / find_group(", os nomes de objetos, imagens, sons, cenas e grupos são sugeridos
- F1: abrir a explicação do comando sob o cursor
- Ctrl + roda, Ctrl + / Ctrl -: mudar o tamanho do texto
## Com o jogo rodando
- F5: recomeçar do início
- Esc: parar o jogo (quando roda dentro do editor)
]==],
    faq = [==[
# Resolução de problemas
## Aparece "O Windows protegeu o computador" e não abre
- O Hopla e os jogos exportados não têm assinatura digital paga, então o Windows pode bloqueá-los na primeira vez
- Na tela azul, clique em "Mais informações" e depois em "Executar assim mesmo". Depois disso não aparece mais
- Se "Executar assim mesmo" não aparecer, clique com o botão direito no zip → "Propriedades" → marque "Desbloquear" embaixo → OK e extraia de novo
## A tela do jogo está preta ou vazia
- Confira se os seus objetos estão dentro da moldura ciano (a tela do jogo)
- Confira se "Visível" está marcado no Inspetor e se a opacidade não está em 0
## Uma imagem não aparece
- Coloque as imagens na pasta images e escreva-as como "images/nome.png". Maiúsculas e minúsculas precisam bater
## Nada se move quando aperto as teclas
- Confira se o script está ligado ao objeto ("Script" no Inspetor)
- Confira se você muda self.x etc. dentro de update. Multiplicar por dt, como em speed * dt, mantém a mesma velocidade em qualquer computador
## O texto aparece como "?" ou quadradinhos
- Talvez o seu computador não tenha uma fonte para esse idioma. Coloque uma fonte chamada font.ttf na pasta do projeto e o jogo vai usá-la no texto
## Fontes de pixel ficam borradas / quero outra fonte para os títulos
- Se font.ttf for uma fonte de pixel, escreva font_pixel = 32 (a altura de uma letra em pontos) no project.lua. Nos tamanhos 32, 64, 96… (seus múltiplos) ela é ampliada nítida, sem borrar. Letras que a fonte não tem (como japonês) são desenhadas suaves
- Coloque outras fontes numa pasta como fonts e passe-as em 7.º para text, como "fonts/Tile.ttf". Para objetos de texto de uma cena, escolha-a no campo "Fonte" do inspetor (o arquivo da cena recebe font = "fonts/Tile.ttf")
- Se fonts/Tile.ttf também for de pixel, escreva por arquivo: font_pixel = { ["font.ttf"] = 32, ["fonts/Tile.ttf"] = 16 }
- Se títulos grandes numa fonte suave (serif, Mincho…) ficam borrados, escreva font_base = { ["fonts/Mincho.otf"] = 160 } (o tamanho em que as imagens das letras são criadas, 16–256; normalmente 48). Continua suave, sem pixels, só mais nítida
## O editor está pequeno ou grande demais
- Mude "Tamanho da interface" e "Tamanho do texto" em "Opções"
## Quero dar meu jogo para alguém
- Clique em "Exportar" → "Para PC". Um exe e os recursos aparecem na pasta export. Entregue a pasta inteira (compactada em zip)
- Um jogo exportado mostra o ícone do Hopla e "Made with Hopla" por cerca de 2 segundos ao iniciar (clique, aperte uma tecla ou toque para pular; não aparece ao apertar F5 no editor)
- O ícone do jogo (tela inicial do Android, aba do navegador, janela do PC) é o do Hopla se você não escolher outro. Escolha uma imagem de images em "Ícone" nas "Configurações do projeto", à direita, ou arraste uma imagem para a caixa do ícone na tela "Exportar" (igual a icon = "images/my_icon.png" no project.lua; uma imagem quadrada como 512×512 fica melhor)
## Quero que joguem no celular
- Clique em "Exportar" → "Para celular e navegador". Na pasta export aparecem uma pasta "nome-web" e um "nome-web.zip"
- Clique duas vezes em index.html dessa pasta para testar no navegador do PC
- Envie o zip para um site como o itch.io como jogo HTML e abra essa página no celular. Os botões na tela (◀ ▶ A B) aparecem ao tocar
! Um toque no celular chega como clique esquerdo, então on_click e mouse_pressed() funcionam do mesmo jeito
- Para dois ou mais dedos (mover com a esquerda, pular com a direita etc.): touch_count() dá o número de dedos, touch_x(i) / touch_y(i) a posição, touch_id(i) o número do dedo (igual até levantar), touch_pressed(i) quando começou a tocar e touch_released(número) quando foi levantado
## Se você vem de Python ou JavaScript
- "Diferente" é ~=, e "e / ou / não" são as palavras and, or, not (!= && || ! não funcionam)
- if a then … elseif b then … else … end (não elif nem { }, mas then e end). Para contar: for i = 1, 10 do … end
- Tabelas (listas) são { 1, 2, 3 } e começam em 1. O tamanho é #list; para adicionar, table.insert(list, v)
- Texto se junta com .. ("Pontos: " .. score). Não existe x += 1: escreva x = x + 1
- "Nada" é nil; verdadeiro e falso são true e false em minúsculas (null, None e True não funcionam). Dentro de um objeto, o próprio objeto é self
- Em vez de esperar (sleep), use after(1, function() … end); para repetir, every(1, function() … end)
## Recuperar algo que você apagou ou sobrescreveu
- Se Desfazer (Ctrl+Z) não resolver, veja a pasta Documentos/Hopla/rescue. Ela guarda cenas apagadas, imagens e sons substituídos ao arrastar, arquivos de antes de o Claude (MCP) mudá-los e o que não pôde ser salvo
- Cada nome de arquivo começa com o nome do projeto. Copie o arquivo desejado para o lugar original na pasta do projeto
]==],
    about = [==[
# Sobre o Hopla
Hopla é um motor de jogos leve feito para que iniciantes criem jogos 2D com facilidade. É gratuito (licença MIT).
- Por dentro: raylib (gráficos, som, entrada), Lua 5.4 (scripts) e Box2D (física 2D)
- Você pode distribuir livremente os jogos que criar. O THIRD_PARTY_LICENSES.txt que vai junto lista as licenças das peças que o Hopla usa
## Corrigir ou adicionar traduções
Crie uma pasta lang ao lado do hopla.exe e coloque nela um arquivo de idioma (por exemplo pt.lua): essa tradução será usada. Um arquivo de um idioma novo o adiciona à lista de idiomas em Opções.
]==],
  },
  api = {
    ["tilemap"] = "Cria um mapa de blocos a partir de um mapa escrito com caracteres. Cada caractere é um bloco. tiles define uma imagem ou cor para cada caractere e solid define em quais você bate. Escreva o mapa em map ou num arquivo de texto com file.",
    ["map:find"] = "Devolve os lugares (x, y, col, row) onde está esse caractere. replace também troca por outro caractere. Serve para pôr moedas e inimigos.",
    ["map:get"] = "Lê ou muda um caractere por coluna e linha (a partir de 1). at(x, y) dá o caractere numa posição do mundo e cell(x, y) converte uma posição em coluna e linha.",
    ["move"] = "Move um objeto e para nas paredes: blocos sólidos e objetos com solid = true. Devolve se bateu de lado e se bateu em cima ou embaixo.",
    ["self.on_ground"] = "on_ground vira true depois do move quando o objeto está no chão. Objetos com solid = true são paredes e chão para o que se move com move.",
    ["is_solid_at"] = "Devolve true se essa posição for uma parede (bloco sólido ou objeto com solid = true). Útil para inimigos virarem em beiradas e paredes.",
    ["animate"] = "Começa uma animação quadro a quadro. Passe uma lista de imagens ou de números de quadro (antes defina frame_w e frame_h). fps é quadros por segundo. Com loop = false toca uma vez e chama done.",
    ["stop_animate"] = "Para a animação e mantém o quadro atual.",
    ["self.frame"] = "Qual quadro mostrar quando uma imagem é cortada em pedaços de frame_w × frame_h (1, 2, 3... a partir do canto superior esquerdo).",
    ["camera"] = "A câmera. x, y é o lugar mostrado no centro da tela, zoom é o tamanho e rotation o giro (graus). Se nada for definido, ela não se move.",
    ["camera_follow"] = "A câmera segue um objeto. smooth = 0 segue na hora; quanto mais perto de 1, mais devagar. Passe nil para parar.",
    ["camera_limit"] = "Impede a câmera de mostrar o que está fora desta área. Passando um mapa de blocos, usa o tamanho do mapa.",
    ["camera_reset"] = "Volta a câmera ao normal (também para de seguir e tira o limite e o zoom).",
    ["to_world"] = "Converte entre posições da tela e do mundo do jogo. mouse_world() é a posição do mundo sob o mouse. Use quando a câmera se move.",
    ["draw_ui"] = "Chamada a cada quadro para desenhar na tela sem depender da câmera. Desenhe o que fica fixo, como pontos ou vida.",
    ["save"] = "Salva um valor. Ele continua lá depois de fechar o jogo. Dá para salvar números, texto, true/false e tabelas. Fica em Documentos/Hopla/saves.",
    ["load_save"] = "Lê um valor salvo. Devolve default se ainda não houver nada salvo.",
    ["delete_save"] = "Apaga um valor salvo. Sem nome, apaga tudo. has_save devolve true se o valor estiver salvo.",
    ["tr"] = "Devolve o texto no idioma atual. Sem tradução em lang/<código>.lua, usa o original (a falta aparece uma vez no registro). {1} {2} recebem os valores extras.",
    ["language"] = "Devolve o idioma atual do jogo (\"ja\", \"en\"...). set_language troca (fica salvo), next_language passa ao próximo.",
    ["languages"] = "Devolve a lista de idiomas disponíveis (o original e os de lang/). language_name devolve um nome como \"English\".",
    ["language_button"] = "Desenha um botão que troca o idioma. Ao tocar, passa ao próximo idioma e devolve true: não use esse toque para outra coisa.",
    ["system_language"] = "Devolve o idioma do sistema (navegador, celular), como \"ja\" ou \"en-US\". Normalmente use language.",
    ["start"] = "Chamada uma vez quando a cena começa. Use para definir a posição e os valores iniciais.",
    ["update"] = "Chamada a cada quadro (cerca de 60 vezes por segundo). dt = segundos desde o quadro anterior. Escreva o movimento aqui.",
    ["draw"] = "Chamada a cada quadro depois que os objetos são desenhados. Use para desenhar suas próprias formas ou textos, como a pontuação.",
    ["self"] = "O objeto ao qual este script está ligado. Leia ou mude valores como self.x.",
    ["self.x"] = "A posição do canto superior esquerdo do objeto. x cresce para a direita, y para baixo.",
    ["self.w"] = "A largura e a altura do objeto.",
    ["self.visible"] = "Coloque false para esconder o objeto (hit continua funcionando).",
    ["self.color"] = "A cor, como \"red\", \"#ff8800\" ou {255, 128, 0}. Em imagens, tinge a imagem.",
    ["self.rotation"] = "O ângulo de rotação em graus. Funciona em retângulos e imagens.",
    ["self.text"] = "O texto e o tamanho de um objeto de texto.",
    ["self.image"] = "O arquivo de um objeto de imagem e se ele está espelhado.",
    ["self.name"] = "O nome do objeto. Usado na busca com find.",
    ["clear"] = "Pinta a tela inteira com uma cor.",
    ["rect"] = "Desenha um retângulo. rotation (graus) é opcional.",
    ["rect_line"] = "Desenha o contorno de um retângulo.",
    ["circle"] = "Desenha um círculo. x, y é o centro.",
    ["circle_line"] = "Desenha o contorno de um círculo.",
    ["ellipse"] = "Desenha uma elipse. x, y é o centro; rx é o raio horizontal e ry o vertical. Útil para sombras.",
    ["ellipse_line"] = "Desenha o contorno de uma elipse.",
    ["line"] = "Desenha uma linha.",
    ["text"] = "Desenha texto. size e color são opcionais. Passe uma 6ª cor para adicionar contorno. Passe um arquivo de fonte em 7.º para desenhar com essa fonte (ex.: text(\"Santuário\", 110, 130, 192, \"yellow\", nil, \"fonts/Tile.ttf\")).",
    ["text_width"] = "Devolve a largura que o texto terá. Útil para centralizar. Passe um arquivo de fonte em 3.º para medir com essa fonte.",
    ["image"] = "Desenha uma imagem. x, y é o canto superior esquerdo. Uma escala de -1 a espelha.",
    ["image_frame"] = "Divide uma imagem em quadros de frame_w × frame_h e desenha só o quadro número frame (a partir de 1, da esquerda para a direita a partir do canto superior esquerdo). Uma escala de -1 a espelha.",
    ["triangle"] = "Desenha um triângulo preenchido. Os pontos podem ir em qualquer sentido.",
    ["triangle_line"] = "Desenha o contorno de um triângulo.",
    ["polygon"] = "Preenche a forma que liga uma lista de pontos {x1, y1, x2, y2, ...}. Trapézios e formas côncavas também funcionam.",
    ["polygon_line"] = "Desenha o contorno da forma que liga uma lista de pontos.",
    ["image_part"] = "Desenha uma parte da imagem (sx, sy, sw, sh) esticada em qualquer caixa (x, y, w, h). Com w negativo ela é espelhada.",
    ["body"] = "Faz o objeto se mover com física. \"dynamic\" cai e colide, \"static\" é um chão ou parede que nunca se move, \"kinematic\" é uma plataforma que você move pelo script.",
    ["bounce"] = "Propriedades físicas: bounce (quique 0 a 1), friction (aderência), density (peso), shape (\"box\" / \"circle\"), fixed_rotation (não gira), gravity_scale (força da gravidade), bullet (projétil rápido), sensor (atravessa mas avisa), damping (resistência do ar).",
    ["on_hit"] = "Chamada quando dois objetos físicos começam a se tocar. other é o outro (o mapa, se for tilemap), info.speed a velocidade da batida, info.nx, info.ny apontam para o outro.",
    ["push"] = "Dá um empurrão num objeto físico nessa direção. A velocidade aumenta em x, y (pulos, disparos).",
    ["force"] = "Empurra um objeto físico sem parar. Chame a cada quadro (foguetes, vento, corrida).",
    ["set_velocity"] = "Define a velocidade de um objeto físico (pixels por segundo). nil mantém esse eixo.",
    ["get_velocity"] = "Devolve a velocidade vx, vy de um objeto físico e o giro (graus por segundo).",
    ["set_spin"] = "Define a velocidade de giro de um objeto físico (graus por segundo).",
    ["physics_gravity"] = "Define a gravidade. O normal é 0, 980. 0, 0 é sem gravidade, e ela pode apontar para o lado.",
    ["hinge"] = "Prende dois objetos no ponto (x, y) para que possam girar. Com b = nil fica preso na tela. Com motor_speed (graus por segundo) um motor faz girar. Devolve a ligação.",
    ["rope"] = "Liga dois objetos com uma corda. Passe { x = , y = } como b para pendurar nesse ponto. Com spring (1 a 10) vira uma mola. Devolve a ligação.",
    ["unjoin"] = "Remove uma ligação feita com hinge ou rope.",
    ["explode"] = "Joga pelos ares os objetos físicos ao redor desse ponto. radius é o alcance e power a força.",
    ["physics_ray"] = "Traça uma linha do ponto 1 ao ponto 2 e devolve o primeiro objeto físico atingido e o ponto x, y. nil se nada.",
    ["physics_at"] = "Devolve o objeto físico nesse ponto, ou nil.",
    ["net_join"] = "Entra numa sala online e conecta com os jogadores do mesmo nome de sala. Sem server, usa online_server do project.lua.",
    ["net_leave"] = "Sai da sala e desconecta.",
    ["net_send"] = "Envia dados (números, texto, true/false, tabelas) aos jogadores da sala. Com um número em to, só para esse jogador.",
    ["on_net_message"] = "Chamado quando chegam dados de outro jogador. from é o número de quem enviou, data é o que chegou.",
    ["on_net_connect"] = "Chamado ao entrar na sala. id é o seu número.",
    ["on_net_join"] = "Chamado quando alguém entra na sala. Também para cada um que já estava quando você entra.",
    ["on_net_leave"] = "Chamado quando alguém sai da sala.",
    ["on_net_error"] = "Chamado quando não conecta ou a conexão cai. why é \"full\" se a sala estiver cheia.",
    ["net_status"] = "Devolve \"offline\", \"connecting\", \"online\", \"full\" ou \"error\".",
    ["net_id"] = "Devolve o seu número na sala (1, 2, 3... por ordem de entrada). nil antes de entrar.",
    ["net_players"] = "Devolve os números de todos na sala, do menor ao maior. Você incluído.",
    ["net_is_host"] = "true se o seu número for o menor da sala. Use para o que só um deve fazer, como mover inimigos.",
    ["json_encode"] = "Transforma uma tabela em texto JSON. json_decode faz o contrário e devolve nil se não conseguir ler.",
    ["begin_3d"] = "Começa a desenhar o mundo 3D. x, y, z é a posição da câmera, yaw é esquerda/direita (0 olha para frente, mais vira à direita), pitch é cima/baixo, roll é a inclinação (graus). sky são as cores do céu {cima, horizonte, chão}, fog é a neblina {cor, distância inicial, distância final}, fov é a largura da visão e far a distância da visão. light é a direção de onde vem a luz {x, y, z} (onde está o sol), ambient é o brilho das faces sem luz (0 a 1, normalmente 0.58), light_color é a cor da luz. Para noite ou pôr do sol. ortho = 38 usa projeção ortográfica (o que está longe não diminui; o número é quantos metros cabem na altura da tela). flat = true pinta as cores como são, sem sombreamento de luz, e outline = 3 desenha linhas da mesma grossura (pontos da tela) no contorno dos objetos e nas arestas das caixas (cor outline_color, \"#161616\" por padrão). Com look_x, look_y, look_z a câmera olha para esse ponto em vez de usar yaw e pitch. near é a distância a partir da qual se vê (padrão 0.1). Maior corta objetos próximos, mas pode reduzir a cintilação do chão distante.",
    ["end_3d"] = "Termina de desenhar o mundo 3D. Use junto com begin_3d.",
    ["cube"] = "Desenha uma caixa. x, y, z é o centro; w, h, d são largura, altura e profundidade. yaw a gira. Cada face tem seu próprio brilho, então parece sólida. pitch inclina para frente/trás e roll para os lados (telhados, quedas). A ordem é a mesma de model.",
    ["cube_line"] = "Desenha o contorno de uma caixa.",
    ["sphere"] = "Desenha uma bola. x, y, z é o centro.",
    ["cylinder"] = "Desenha um cilindro. x, y, z é o centro, h é a altura. Com top_r (raio de cima) 0 vira um cone.",
    ["plane"] = "Desenha uma superfície plana na altura y (chão, piso, teto, água). Com color2 e tile vira um xadrez, e a velocidade fica fácil de sentir.",
    ["triangle_3d"] = "Desenha um triângulo 3D. Use para estradas, morros, aviões e qualquer forma.",
    ["line_3d"] = "Desenha uma linha 3D. Bom para rastros de tiros.",
    ["billboard"] = "Desenha uma imagem que sempre olha para a câmera (inimigos, árvores, itens). size é a altura. frame, frame_w, frame_h escolhem um quadro.",
    ["model"] = "Desenha um arquivo de modelo 3D (.obj / .glb / .gltf). Coloque na pasta models. scale é o tamanho; yaw, pitch, roll o giram (graus). Dê scale como tabela, por exemplo {1, 4, 1}, para esticar largura, altura e profundidade separadamente (estica nos eixos do modelo antes de girar, então girar mantém a espessura).",
    ["forward_3d"] = "Devolve a direção para frente de yaw e pitch como dx, dy, dz (comprimento 1). Para andar e atirar.",
    ["right_3d"] = "Devolve a direção para a direita de yaw como rx, rz. Para andar de lado.",
    ["angle_3d"] = "Devolve o yaw e o pitch (graus) para olhar do ponto 1 para o ponto 2. Use para virar inimigos para o jogador ou para mísseis teleguiados.",
    ["distance_3d"] = "Devolve a distância entre dois pontos.",
    ["ray_hit_cube"] = "Lança uma linha reta de (ox, oy, oz) na direção (dx, dy, dz) e devolve a que distância ela toca a caixa, ou nil. Para tiros e linha de visão.",
    ["ray_hit_sphere"] = "Devolve a que distância uma linha reta toca uma bola, ou nil. Para tiros de FPS.",
    ["hit_cube"] = "Devolve true se duas caixas (centro mais largura, altura, profundidade) se encostam.",
    ["hit_sphere"] = "Devolve true se duas bolas se encostam.",
    ["to_screen_3d"] = "Devolve onde um ponto 3D aparece na tela como sx, sy (nil se estiver atrás da câmera). Usa a câmera do último begin_3d, então use em draw_ui.",
    ["ray_from_screen"] = "Devolve a linha 3D que passa por um ponto da tela (sx, sy): ox, oy, oz (início) e dx, dy, dz (direção, comprimento 1). É o inverso de to_screen_3d. Passe direto para ray_hit_cube e afins para escolher o que foi clicado. Usa a câmera do último begin_3d.",
    ["ground_at"] = "Devolve onde fica o chão sob um ponto da tela (sx, sy), como x, z. height é a altura do chão (0 se omitido). nil quando aponta para o céu. Use para andar até onde clicou.",
    ["particles_3d"] = "Solta partículas num ponto 3D. Os mesmos tipos de particles (\"explosion\" \"sparks\" \"smoke\" \"dust\" \"confetti\" \"hit\" \"magic\" \"fire\" \"bubbles\" \"hearts\"). Cor e quantidade são opcionais. São desenhadas dentro da cena 3D no próximo end_3d.",
    ["float_text_3d"] = "Mostra um texto que sobe de um ponto 3D e some (pontos, dano). É desenhado por cima da cena 3D.",
    ["glow_3d"] = "Depois de glow_3d(true), as coisas são desenhadas na própria cor sem escurecer pela luz (coisas que brilham, neon, lâmpadas). glow_3d(false) desliga. Cada begin_3d desliga de novo.",
    ["shadow_3d"] = "Desenha uma sombra redonda no chão. size é o diâmetro, darkness de 0 a 1 (0.5 se omitido), y é a altura do chão (0 se omitido). Desenhe antes do objeto (logo depois do chão).",
    ["mouse_lock"] = "true esconde o mouse e o mantém na janela (para olhar em volta num FPS). false devolve o mouse.",
    ["mouse_move"] = "Devolve quanto o mouse se moveu desde o quadro anterior como mx, my. Funciona com mouse_lock ligado.",
    ["image_size"] = "Devolve a largura e a altura de uma imagem.",
    ["key"] = "true enquanto a tecla estiver pressionada.",
    ["key_pressed"] = "true só no momento em que a tecla é pressionada. Bom para pular ou confirmar.",
    ["key_released"] = "true só no momento em que a tecla é solta.",
    ["mouse_x"] = "Devolve a posição do mouse em coordenadas da tela do jogo.",
    ["mouse_y"] = "Devolve a posição y do mouse.",
    ["mouse"] = "true enquanto um botão do mouse estiver pressionado. button é \"left\", \"right\" ou \"middle\" (esquerdo se omitido).",
    ["mouse_pressed"] = "true só no momento em que um botão do mouse é pressionado.",
    ["mouse_over"] = "true se o mouse estiver sobre o objeto. Útil para fazer botões.",
    ["touch_count"] = "Devolve quantos dedos estão tocando a tela.",
    ["touch_x"] = "Devolve a posição do dedo i em coordenadas da tela do jogo.",
    ["touch_y"] = "Devolve a posição y do dedo i.",
    ["touch_id"] = "Retorna o número do dedo i. O mesmo dedo mantém o número até ser levantado (a ordem i muda quando outros dedos levantam). Use para distinguir dedos, p. ex. mover com um e pular com outro.",
    ["touch_pressed"] = "Retorna true só no quadro em que o dedo i começou a tocar. Um dedo que desliza pressionado não conta.",
    ["touch_released"] = "Retorna true só no quadro em que o dedo de número id (o número de touch_id) foi levantado. Sem número, retorna true quando qualquer dedo é levantado.",
    ["find"] = "Procura um objeto pelo nome. Devolve nil se não existir.",
    ["find_all"] = "Devolve uma tabela com todos os objetos com esse nome.",
    ["find_group"] = "Retorna uma tabela com todos os objetos desse grupo. Permite tratar juntos objetos com nomes diferentes (um morcego e um cogumelo).",
    ["in_group"] = "Retorna true se o objeto estiver nesse grupo.",
    ["self.group"] = "O grupo do objeto, como texto, por exemplo \"enemy\". Separe com espaços para colocá-lo em vários grupos (\"enemy boss\").",
    ["spawn"] = "Cria uma cópia de um objeto (para tiros, inimigos etc.). Passe um nome ou um objeto.",
    ["remove"] = "Remove um objeto.",
    ["hit"] = "true se dois objetos se sobrepõem (colisão de retângulos).",
    ["hit_circle"] = "true se dois círculos se sobrepõem.",
    ["change_scene"] = "Muda para outra cena.",
    ["current_scene"] = "Devolve o nome da cena atual.",
    ["sound"] = "Toca um efeito sonoro. volume vai de 0 a 1 (1 se omitido). pitch é a altura do som (1 normal, 2 uma oitava acima, 0.5 abaixo). Tocar o mesmo som de novo não corta o anterior; eles se sobrepõem (até 9).",
    ["music"] = "Toca música em loop.",
    ["stop_music"] = "Para a música.",
    ["pause_music"] = "Pausa a música na posição atual. resume_music() continua dali. Mudar o volume da mesma música com music durante a pausa a mantém pausada.",
    ["resume_music"] = "Continua a música pausada com pause_music() de onde parou.",
    ["music_time"] = "Retorna quantos segundos da música atual já tocaram (0 se não houver). Use para sincronizar jogos de ritmo ou efeitos com a música.",
    ["width"] = "Devolve a largura e a altura da tela do jogo.",
    ["height"] = "Devolve a altura da tela do jogo.",
    ["time"] = "Devolve os segundos desde que o jogo começou.",
    ["fps"] = "Devolve os quadros por segundo.",
    ["random"] = "Devolve um número inteiro de a até b. random() sozinho dá um decimal entre 0 e 1.",
    ["print"] = "Mostra valores no canto inferior esquerdo da tela e no log. Útil para ver o que está acontecendo.",
    ["quit"] = "Encerra o jogo.",
    ["if"] = "Executa o código só se a condição for verdadeira. Compare com == ~= < > <= >=.",
    ["for"] = "Repete um número fixo de vezes.",
    ["while"] = "Repete enquanto a condição for verdadeira. Se nunca terminar, o jogo trava, então cuidado.",
    ["local"] = "Cria uma variável. Com local, ela só pode ser usada dentro daquele arquivo.",
    ["function"] = "Cria a sua própria função (comando).",
    ["math.floor"] = "Corta a parte decimal e devolve um número inteiro.",
    ["math.abs"] = "Devolve o valor absoluto (o número sem o sinal de menos).",
    ["math.min"] = "Devolve o valor menor / maior. Útil para manter as coisas dentro da tela.",
    ["math.sin"] = "Serve para fazer algo balançar de um lado para o outro.",
    ["tostring"] = "Transforma número em texto / texto em número.",
    ["ipairs"] = "Percorre os itens de uma tabela em ordem.",
    ["table.insert"] = "Adiciona a uma tabela / remove de uma tabela.",
    ["table.sort"] = "Ordena uma tabela. A função de comparação retorna true só quando a vem primeiro (não use <=).",
    ["table.concat"] = "Junta os textos e números de uma tabela em um só texto, com sep entre eles.",
    ["on_click"] = "Chamada quando o objeto é clicado (pressionar e soltar sem mover). Útil para botões.",
    ["on_mouse_enter"] = "Chamada quando o mouse entra / sai do objeto.",
    ["on_drag_start"] = "Chamada ao começar a arrastar / a cada quadro enquanto arrasta. Só com draggable = true.",
    ["on_drop"] = "Chamada ao soltar um objeto arrastado. other é o objeto embaixo (nil se não houver).",
    ["self.scale"] = "Multiplicador de tamanho (1 é normal). Cresce e encolhe a partir do centro.",
    ["self.alpha"] = "Opacidade. 0 é invisível, 1 é normal.",
    ["self.z"] = "Ordem de desenho. Valores maiores ficam na frente e recebem o mouse primeiro.",
    ["self.draggable"] = "Coloque true para arrastar com o mouse. dragging é true só enquanto arrasta.",
    ["self.hovered"] = "true enquanto o mouse está em cima (só em objetos que usam o mouse).",
    ["self.shadow"] = "Sombra, e cor e espessura da borda (retângulos e imagens).",
    ["self.outline"] = "Cor do contorno de um objeto de texto.",
    ["tween"] = "Muda valores suavemente. Segundos, movimento (\"out\", \"back\"...) e a função final são opcionais.",
    ["after"] = "Executa a função uma vez depois dos segundos indicados.",
    ["every"] = "Executa a função repetidamente a cada X segundos. Use :stop() no resultado para parar.",
    ["bounce"] = "Faz o objeto dar um pulinho. Bom retorno para cliques.",
    ["stop_tweens"] = "Para todos os tweens desse objeto.",
    ["is_moving"] = "true enquanto um tween está movendo o objeto.",
    ["ease"] = "Só calcula uma curva de movimento (t de 0 a 1).",
    ["lerp"] = "Devolve um valor entre a e b (a quando t é 0, b quando t é 1).",
    ["screen_effect"] = "Aplica um efeito na tela inteira: \"crt\" \"pixel\" \"vignette\" \"bloom\" \"wave\" \"rgb\" \"gray\" \"sepia\" \"invert\" \"blur\" \"dither\" \"green4\" \"onebit\" \"vhs\" \"grain\" \"glitch\" \"hurt\" \"night\" \"ink\". \"none\" remove.",
    ["background_effect"] = "Mostra um fundo animado: \"swirl\" \"waves\" \"dots\" \"stripes\" \"gradient\" \"stars\" \"fog\" \"grid\" \"checker\". \"none\" remove.",
    ["shake"] = "Treme a tela. Força (8) e segundos (0.3) são opcionais.",
    ["flash"] = "Faz a tela piscar com essa cor por um instante.",
    ["fade_out"] = "Escurece a tela aos poucos / clareia de volta. Dá para passar uma função para quando terminar.",
    ["fade_in"] = "Clareia aos poucos a partir de uma tela escura. Bom no começo de uma cena.",
    ["float_text"] = "Mostra um texto que sobe flutuando e some. Bom para mostrar pontos.",
    ["set_alpha"] = "Define a opacidade do que você desenhar em seguida (0 a 1). Volte para 1 ao terminar.",
    ["arrange_hand"] = "Organiza as cartas em leque. Cartas com selected = true sobem um pouco.",
    ["arrange_row"] = "Coloca as coisas em fila a partir da esquerda.",
    ["arrange_grid"] = "Organiza as coisas em grade.",
    ["shuffle"] = "Embaralha a ordem de uma lista (para embaralhar um baralho).",
    ["pick"] = "Escolhe um item da lista ao acaso.",
    ["remove_from"] = "Tira esse item da lista.",
    ["contains"] = "true se o item estiver na lista.",
    ["object_at"] = "Devolve o objeto mais à frente nessa posição.",
    ["dragging_object"] = "Devolve o objeto sendo arrastado agora (nil se não houver).",
    ["send"] = "Chama uma função no script de outro objeto.",
    ["particles"] = "Solta partículas num ponto. Tipos: \"explosion\" \"sparks\" \"smoke\" \"dust\" \"confetti\" \"hit\" \"magic\" \"fire\" \"bubbles\" \"hearts\". Cor e quantidade são opcionais.",
    ["emitter"] = "Solta partículas sem parar a partir de um objeto. :stop() para. Também para quando o objeto é removido.",
    ["weather"] = "Faz cair \"rain\" \"snow\" \"petals\" ou \"leaves\" na tela inteira. O segundo valor é a quantidade (1 é normal). \"none\" para.",
    ["impact"] = "Tremor, pausa de impacto e faíscas de uma vez. Com mais power também sai uma onda de choque.",
    ["hit_stop"] = "Congela o jogo pelos segundos indicados para o golpe ter peso (cerca de 0.05 a 0.1).",
    ["hit_flash"] = "Faz um objeto piscar em branco (ou na cor indicada) por um instante.",
    ["blink"] = "Faz um objeto piscar. Bom para a invencibilidade após levar dano.",
    ["dissolve"] = "O objeto derrete e é removido. Se você passar uma função, ela é chamada no fim em vez de remover.",
    ["shockwave"] = "Uma onda de choque se espalha a partir de um ponto. Dá para escolher tamanho, força e segundos.",
    ["darkness"] = "Escurece a tela (0 a 1, 0 desliga). O segundo valor é a cor do escuro. Só os pontos com light ou self.light ficam claros.",
    ["light"] = "Ilumina um ponto por um quadro. Chame sempre em update ou draw. Com flicker = 1 tremula como uma chama.",
    ["self.light"] = "Raio de luz. Com darkness, a área em volta deste objeto fica clara. light_flicker = true faz tremular.",
    ["self.trail"] = "true (ou um número) deixa um rastro ao se mover.",
    ["self.ui"] = "true desenha acima de darkness e deixa na frente também para o mouse. Para placares e botões.",
  },
  err = {
    fullwidth = { "Entraram caracteres de largura total", "Há um espaço ou símbolo de largura total (como （ ） ＝ ”) onde deveria haver um comando ou símbolo. Lua só lê caracteres normais (meia largura).", "Digite de novo os espaços ou símbolos de largura total dessa linha como caracteres normais. O editor de scripts mostra caracteres de largura total com fundo vermelho." },
    call_nil_global = { "Não existe nenhum comando chamado \"{name}\"", "Você chamou {name}(...), mas nenhuma função tem esse nome. Normalmente é um erro de digitação ou diferença de maiúsculas/minúsculas.", "Confira a grafia. Se for uma função sua, confira se function {name}() ... end está escrito acima do lugar onde você a chama." },
    call_nil_field = { "Não existe nenhuma função chamada \"{name}\"", "Você chamou algo.{name}(...), mas não há nenhuma função {name} ali.", "Confira a grafia, a diferença entre . e :, e se o objeto realmente tem essa função." },
    call_nil = { "Você chamou algo vazio (nil)", "O que você chamou como função era nil (vazio).", "Confira a grafia do nome chamado e se a função existe." },
    call_value = { "Você chamou algo que não é uma função", "Você colocou ( ) depois de um número, um texto ou outra coisa que não é função.", "Confira se uma variável e uma função não têm o mesmo nome." },
    index_nil = { "\"{name}\" está vazio (nil)", "Você tentou pegar algo de {name}, como em {name}.xxx, mas {name} não tem nada (nil). Isso acontece muito quando find não encontra nada.", "Garanta que {name} tenha um valor. Ao usar find, use o resultado só se ele foi encontrado: if {name} then ... end." },
    index_nil_result = { "Você tentou pegar algo de nil", "Você escreveu algo como find(\"Nome\").text, mas nenhum objeto com esse nome foi encontrado, então era nil.", "Confira se o nome do objeto na cena é exatamente igual ao do find (maiúsculas e espaços também)." },
    find_nil = { "Nenhum objeto chamado \"{name}\" foi encontrado", "find(\"{name}\") não achou nenhum objeto com esse nome na cena atual, devolveu nil, e depois o código tentou usá-lo.", "Confira se o nome no find é igual ao da lista \"Objetos\" à esquerda (maiúsculas, minúsculas e espaços). Se o objeto pode sumir, use-o só quando existir: if obj then ... end." },
    index_value = { "Você tentou pegar algo de uma coisa que não é tabela", "Você usou .xxx ou [ ] num número ou texto.", "Use print para ver o que a variável contém." },
    arith_nil = { "Você fez conta com um valor vazio (nil)", "Um dos valores de uma soma ou multiplicação era nil (vazio). Isso acontece muito com uma variável que ainda não tem valor ou com nome escrito errado.", "Coloque primeiro um número na variável, por exemplo em start() (local speed = 300). Confira também a grafia." },
    arith_string = { "Você fez conta com texto", "Você está calculando com um texto como \"10\" como se fosse número.", "Converta antes com tonumber(\"10\"). Para juntar textos, use .. em vez de +." },
    arith_other = { "Você fez conta com um valor que não dá para calcular", "Você está somando (ou parecido) com uma tabela ou com true / false.", "Confira o que as variáveis da conta contêm." },
    concat = { "Você tentou juntar com .. algo que não dá para juntar", "Um dos valores juntados com .. era nil ou uma tabela.", "Só números e textos podem ser juntados. Na dúvida, tostring(valor) é seguro." },
    compare = { "Você comparou coisas que não dá para comparar", "Você usou < ou > entre um número e nil, ou entre um número e um texto.", "Confira se os dois valores são números. Se um for nil, dê um número a ele antes." },
    compare_nil = { "Você comparou um valor vazio (nil)", "Entre os valores comparados aqui com < ou > ({name}), um era nil (vazio). Isso costuma acontecer com uma variável ainda sem valor ou com um nome escrito errado.", "Dê um número antes de comparar (por exemplo self.hp = 3 em start()). Confira também a grafia. Mostrar os valores com print revela qual é nil." },
    length = { "Você usou # em algo sem comprimento", "O que você mediu com # era nil ou um número.", "# funciona em tabelas e textos. Confira se há um valor." },
    end_missing_at = { "Falta um end", "O function / if / for que começa na linha {name} não tem um end para fechá-lo.", "Escreva end no fim do bloco que começa na linha {name}. Cada function, if, for e while precisa de um end." },
    end_missing = { "Falta um end", "Um function / if / for não tem um end para fechá-lo.", "Escreva end no fim do bloco. Cada function, if, for e while precisa de um end. Alinhar a indentação ajuda a achar." },
    end_extra = { "Há ends demais", "Há um end que não fecha nada.", "Apague o end dessa linha ou confira se falta um if / function mais acima." },
    eof_expected = { "Sobrou alguma coisa", "Há algo escrito onde o script já deveria ter terminado. Normalmente são ends demais.", "Confira os end e os símbolos perto dessa linha." },
    op_assign = { "Lua não tem {name}", "\"{name}\" é de outras linguagens e não funciona em Lua.", "Em vez de x {name} 1, escreva x = x + 1 (o mesmo vale para - * /)." },
    op_incr = { "Lua não tem ++", "Somar 1 com \"++\" não funciona em Lua.", "Escreva x = x + 1 em vez de x++." },
    op_neq = { "\"Diferente\" se escreve ~=", "\"!=\" é de outras linguagens e não funciona em Lua.", "Troque if a != b then por if a ~= b then." },
    op_eq3 = { "\"Igual\" se escreve ==", "\"===\" é de outras linguagens e não funciona em Lua.", "Troque if a === b then por if a == b then." },
    op_ternary = { "Lua não tem ? :", "\"condição ? A : B\" é de outras linguagens e não funciona em Lua.", "Escreva x = condição and A or B (ex.: x = hp > 0 and \"OK\" or \"NÃO\"). Se A puder ser nil ou false, use if … then … else … end." },
    trailing_comma = { "Sobrou uma vírgula antes do )", "Há uma vírgula depois do último valor, como em f(a, b,). Dentro dos parênteses do Lua o último valor não pode ter vírgula.", "Apague a última vírgula: f(a, b). Dentro de uma tabela { } a última vírgula é permitida." },
    op_brace = { "Lua não usa { } para blocos", "Outras linguagens envolvem blocos com { }, mas Lua usa \"then ... end\", \"do ... end\" e \"function ... end\". { } serve só para criar tabelas.", "Troque function update(dt) { ... } por function update(dt) ... end, e if a then { ... } por if a then ... end." },
    else_if = { "else if se escreve junto: elseif", "Separando else if em duas palavras, começa um if novo dentro do else e fica faltando um end.", "Troque else if por elseif (sem espaço)." },
    op_and = { "\"E\" se escreve and", "\"&&\" é de outras linguagens e não funciona em Lua.", "Troque if a && b then por if a and b then." },
    op_or = { "\"Ou\" se escreve or", "\"||\" é de outras linguagens e não funciona em Lua.", "Troque if a || b then por if a or b then." },
    op_not = { "\"Não\" se escreve not", "\"!\" é de outras linguagens e não funciona em Lua.", "Troque if !a then por if not a then." },
    index_key_nil = { "A chave da tabela é nil", "Em tabela[chave] = valor, a chave é nil (nada).", "Confira se a variável usada como chave tem um valor. Um erro de digitação no nome também dá nil." },
    index_nan = { "A chave da tabela é NaN (não é um número)", "Em tabela[chave] = valor, a chave é NaN, que vem de um cálculo como 0/0. NaN não pode ser chave.", "Confira a expressão que calcula a chave. Procure uma divisão por 0, como dividir por uma largura ou tamanho que ainda é 0 (ex.: size em grid[math.floor(x / size)])." },
    div_zero = { "Divisão por 0", "Você tentou dividir por 0 com // ou %. Isso não é possível.", "Antes de dividir, confira com if que o número não é 0." },
    then_eq = { "Use == para comparar", "Você usou = dentro do if. = significa \"guardar em\", == significa \"comparar\".", "Troque if a = 1 then por if a == 1 then." },
    then_missing = { "Falta um then", "if e elseif precisam de then depois da condição.", "Confira se está no formato if condição then ... end." },
    do_missing = { "Falta um do", "for e while precisam de do depois.", "Confira se está no formato for i = 1, 10 do ... end." },
    unfinished_string = { "Um texto não foi fechado", "Um texto que começa com \" não é fechado antes do fim da linha.", "Coloque \" no fim do texto. Confira também se não é um ” de largura total." },
    paren_missing = { "Falta um )", "Um parêntese aberto com ( não foi fechado.", "Confira se há a mesma quantidade de ( e )." },
    brace_missing = { "Falta um }", "Uma tabela começada com { não foi fechada.", "Confira se há a mesma quantidade de { e }. Separe os itens de dentro com ,." },
    eq_expected = { "Algo está escrito errado", "Aparece outra coisa onde deveria vir = depois de um nome. Normalmente é um comando escrito errado ou ( ) esquecidos.", "Confira a grafia do comando nessa linha e se ele tem ( )." },
    func_args = { "Faltam os ( ) numa chamada de função", "Uma chamada de função não tem ( ).", "Coloque ( ) depois do nome. Exemplo: jump() em vez de self:jump" },
    name_expected = { "Aqui deveria vir um nome", "local e function precisam ser seguidos de um nome. Nomes não podem começar com dígito nem ter símbolos.", "Comece os nomes com uma letra ou _ (ex.: speed, enemy_count)." },
    malformed_number = { "Um número está escrito errado", "Não dá para ler como número, por exemplo porque dígitos e letras estão grudados.", "Escreva números como 1.5 ou 100. Nomes não podem começar com dígito." },
    unexpected_symbol = { "Algo está escrito de um jeito estranho", "Há um símbolo ou palavra onde não deveria.", "Confira os parênteses e símbolos dessa linha e da anterior. Veja também se há caracteres de largura total." },
    elif = { "Lua não tem elif", "O elif do Python se escreve elseif em Lua (uma palavra só, sem espaço entre else e if).", "Troque elif por elseif. Exemplo: if a then ... elseif b then ... end" },
    slash_comment = { "Comentários com // não funcionam em Lua", "Em Lua, // é a divisão inteira (divide e descarta as casas decimais). Por isso as palavras depois de // foram lidas como uma variável e causaram o erro.", "Comentários em Lua começam com --. Exemplo: x = 1 -- explicação" },
    square_list = { "Listas são feitas com { }, não [ ]", "Escrever [1, 2, 3] é uma lista de outras linguagens. Em Lua, tabelas são feitas com { }.", "Escreva com { } assim: { 1, 2, 3 }. Para pegar um valor, use [ ] como list[1] (a contagem começa em 1)." },
    return_last = { "Há algo escrito depois de return", "Em Lua, return precisa ser a última coisa do seu bloco (uma função ou um if). Algo vem depois do return, então Lua esperava um end ali.", "Mova o return para a última linha, ou coloque-o dentro de um if para sair antes: if condição then return end" },
    stack_overflow = { "Uma função não para de chamar a si mesma", "Uma função chamou a si mesma de novo e de novo e nunca parou.", "Confira se a função chama a si mesma e se há uma condição que a faça parar." },
    bad_escape = { "Uma \\ no texto está usada errado", "Dentro de \"...\", \\ começa um código especial como \\n (nova linha). Escrevendo \"C:\\Users\", o Lua para em um código que não conhece.", "Escreva duas (\\\\) ou use / (por exemplo \"images/player.png\")." },
    unfinished_long = { "Um [[ ou --[[ não foi fechado", "Um texto longo começado com [[, ou um comentário longo começado com --[[, não tem o ]] de fechamento.", "Adicione o ]] que corresponde ao [[ que começa na linha mostrada." },
    break_outside = { "break está fora de um laço", "break sai antes de um laço for ou while, mas aqui não está dentro de um laço.", "Para sair antes de uma função, use return. Para sair de um laço, coloque break dentro de for ... end." },
    no_int = { "Um decimal foi passado onde é preciso um número inteiro", "Um valor como 1.5 é usado onde é preciso um número inteiro, como uma quantidade ou posição.", "Arredonde para baixo com math.floor(valor) ou mude o cálculo para dar um número inteiro." },
    too_many_locals = { "Variáveis local demais", "Uma função (ou o nível externo de um arquivo) pode ter no máximo 200 local.", "Junte valores relacionados em uma tabela (por exemplo local enemy = { x = 0, y = 0, hp = 3 }) e divida código longo em funções." },
    const_assign = { "Tentou mudar a constante \"{name}\"", "Uma local marcada com <const> não pode ser mudada depois.", "Tire o <const> se quiser mudar o valor." },
    concat_list = { "table.concat recebeu um {name}", "table.concat só junta textos e números. Tabelas, nil e true/false não podem ser juntados.", "Confira o conteúdo antes. Para uma lista de objetos, monte uma tabela só com os nomes e passe essa (ex.: names[#names+1] = o.name)." },
    sort_order = { "A função de comparação do table.sort está errada", "A função deve retornar true só quando a deve vir antes de b. Usar <= ou >=, ou sempre retornar true, torna a ordem impossível e dá este erro.", "Compare com < ou >, como function(a, b) return a.score > b.score end (valores iguais retornam false)." },
    insert_args = { "Número errado de valores para table.insert", "table.insert só aceita (tabela, valor) ou (tabela, posição, valor). Passar dois ou mais valores de uma vez, ou só a tabela, dá este erro.", "Insira um de cada vez (ex.: table.insert(list, a) table.insert(list, b)). Para guardar x e y juntos, agrupe-os: table.insert(list, { x = 1, y = 2 })." },
    pos_bounds = { "A posição para {name} está fora da tabela", "No table.insert a posição vai de 1 a comprimento+1, e no table.remove de 1 a comprimento. Um número maior ou 0 dá este erro.", "Para adicionar no fim, não passe a posição: table.insert(list, v). Confira o comprimento com #list antes de remover." },
    bad_arg_nil = { "Falta um valor em \"{name}\"", "O valor número {arg} passado para {name}(...) é nil (ainda vazio) ou está faltando. Costuma ser um nome de variável escrito errado ou uma variável usada antes de receber um valor.", "Veja como escrever {name} na Lista de comandos e passe todos os valores necessários." },
    bad_arg = { "\"{name}\" recebeu um tipo de valor errado", "{name}(...) recebeu um valor do tipo errado, por exemplo texto onde deveria ser número.", "Veja como escrever {name} na Lista de comandos." },
    bad_arg_range = { "Um valor passado para \"{name}\" está fora do intervalo", "O valor número {arg} passado para {name}(...) é do tipo certo (um número, por exemplo), mas está fora do intervalo que pode ser usado (um número negativo ou grande demais).", "Veja com print quanto ele vale e mantenha-o dentro do intervalo que pode ser usado." },
    for_number = { "Os números do for estão errados", "Em for i = a, b do, a ou b não é número (por exemplo, nil).", "Confira se os valores usados no for são números." },
    for_syntax = { "Este for está escrito do jeito errado", "O for do Lua não se escreve como for i = 1 to 10, for (i = 0; i < 10; i++), 1..10 ou for i in 10 de outras linguagens.", "Para contar, escreva for i = 1, 10 do … end (início, fim com vírgula). Para percorrer uma tabela, escreva for i, v in ipairs(list) do … end." },
    for_table = { "Uma tabela foi colocada direto depois de in", "Em for _, o in find_all(\"Coin\") do, a tabela (o resultado de find_all ou find_group, etc.) está logo depois de in, e o Lua não consegue pegar os itens um por um.", "Envolva com ipairs( ): for _, o in ipairs(find_all(\"Coin\")) do. Use sempre ipairs para percorrer os itens de uma tabela." },
    for_nil = { "A tabela depois de in é nil", "Em for _, v in ipairs(list) do (ou pairs), list ainda não tem nada (nil). Normalmente a tabela nunca foi criada ou o nome da variável está escrito errado.", "Crie a tabela antes de usá-la: local list = {} . Se usar o resultado de find_all(\"Nome\"), confira também a grafia do nome." },
    local_fn_self = { "Uma função local não pode chamar a si mesma", "Ao escrever local {name} = function() ... end, o nome {name} só existe depois do end. Por isso, chamar {name}() dentro da função chama um {name} que ainda está vazio (nil).", "Escreva como local function {name}() ... end . Assim a função também pode chamar {name} por dentro." },
    for_count = { "Uma tabela foi usada como número do for", "Em for i = 1, b do, b é uma tabela (como o resultado de find_all) em vez de um número.", "Use # para obter a quantidade: for i = 1, #list do. Para percorrer os itens, for _, o in ipairs(list) do é mais fácil." },
    plus_string = { "+ foi usado com texto", "Em Lua, + só soma números. Não dá para juntar texto e número com +, como em \"Pontos: \" + score.", "Use .. para juntar texto: \"Pontos: \" .. score. Se a ideia era somar números, veja se não entrou texto (tonumber converte texto em número)." },
    random_empty = { "O intervalo de random está invertido", "Em random(a, b), a é maior que b (ex.: random(10, 1)), então não há número para escolher.", "Coloque o número menor primeiro: random(1, 10). Se usa variáveis, confira se a não passa de b." },
    method_global = { "{name} não é chamado com :", "Você escreveu obj:{name}(...), mas {name} é um comando normal, não uma função dentro do objeto.", "Passe o objeto como primeiro valor: {name}(obj) em vez de obj:{name}()." },
    endless_loop = { "Este laço nunca termina", "Um laço while ou repeat continuou rodando por 5 segundos, então o jogo foi parado (senão a janela travaria).", "Verifique se a variável da condição muda dentro do laço (por exemplo x = x + 1 dentro de while x < 10 do). Para um movimento que avança um pouco a cada quadro, escreva em update(dt) em vez de um laço." },
    user_error = { "Seu script parou com error", "", "Um error(\"...\") (ou assert) escrito no seu script foi chamado. O texto acima é a mensagem que você escreveu. Se não queria parar aqui, confira a condição e os valores logo antes dessa linha." },
    engine = { "Um comando do jogo informou um problema", "", "Leia a mensagem e confira o nome do arquivo ou o valor. Escreva os caminhos de imagens e sons a partir da pasta do projeto (ex.: images/player.png)." },
  },
