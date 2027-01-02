  help = {
    start = [==[
# Bienvenue dans Hopla
Hopla est un moteur de jeu qui rend la création de jeux 2D facile. Placez des images et des formes dans une scène, ajoutez quelques lignes de script pour les faire bouger, et vous avez un jeu jouable.
# Un jeu en 5 minutes
- Dans la liste des projets, saisissez un nom et cliquez sur « Créer ». Vous obtenez un exemple avec un joueur et une pièce.
- Cliquez sur « ▶ Lancer le jeu » (F5) en haut pour jouer. Déplacez le joueur avec les flèches et attrapez la pièce.
- Sélectionnez le joueur dans « Objets » à gauche, puis cliquez sur « Ouvrir » dans l'Inspecteur à droite pour voir son script.
- Remplacez speed = 300 par 600 et enregistrez (Ctrl+S). Le jeu en cours va aussitôt plus vite.
! Un jeu en cours redémarre tout seul chaque fois que vous enregistrez un script. Modifiez un peu, enregistrez, regardez comment ça bouge. C'est tout le secret.
# À essayer ensuite
- Ajoutez des objets avec « ＋Rect. », « ＋Cercle » et « ＋Texte »
- Glissez des images (png / jpg) sur la fenêtre pour les importer, puis placez-les depuis « Ressources » en bas
- Attachez un nouveau script à un objet et écrivez son mouvement dans update(dt)
- Cherchez des commandes dans la « Liste des commandes ». Vous pouvez copier les exemples et les utiliser tels quels
- Appuyez sur « Jouer aux exemples » sur l'écran d'accueil pour jouer à 8 jeux faits avec Hopla et lire leurs scripts
- Faites un jeu complet du début à la fin : le tutoriel « Make your first game » (docs/TUTORIAL.en.md). La version terminée est dans sample-code/coin-catch
]==],
    screen = [==[
# L'écran de l'éditeur
## Barre du haut
- Enregistrer, Annuler, Rétablir : les modifications sont aussi enregistrées automatiquement
- ▶ Lancer le jeu (F5) : enregistre puis démarre le jeu
- Exporter : crée une version à donner à d'autres personnes (un exe et les ressources)
- Options : langue, taille de l'interface, taille du texte, etc.
- Aide (F1) : cette fenêtre
## À gauche : scènes et objets
- Une scène est un « lieu » du jeu (écran titre, niveau 1...). Le jeu commence par la scène marquée ★
- Les objets sont les éléments d'une scène (rectangles, cercles, textes, images). Plus un objet est haut dans la liste, plus il est dessiné devant
## Au centre : la vue de scène
- Cliquez pour sélectionner, glissez pour déplacer, glissez les petits carrés des coins pour redimensionner
- La molette zoome. Glisser avec le bouton droit (ou Espace + glisser) déplace la vue
- Le cadre cyan correspond à ce qu'affiche l'écran du jeu
## À droite : l'Inspecteur
- Modifiez le nom, la position, la taille, la couleur, etc. de l'objet sélectionné. Vous pouvez aussi glisser les champs numériques vers la gauche ou la droite
- Quand rien n'est sélectionné, il affiche les réglages du projet, comme le titre du jeu et la taille d'écran
## En bas : ressources
- La liste de vos images, sons et scripts. Glissez des fichiers sur la fenêtre pour les importer
]==],
    script = [==[
# Qu'est-ce qu'un script ?
Un script est un petit programme qui décrit comment un objet bouge. Hopla utilise un langage appelé Lua. Quand vous attachez un script à un objet, self dans le script désigne cet objet.
# Les trois fonctions
> function start()
>   -- exécutée une fois au début de la scène
> end
>
> function update(dt)
>   -- exécutée à chaque image (environ 60 fois par seconde). dt = secondes depuis l'image précédente
>   self.x = self.x + 100 * dt   -- 100 vers la droite chaque seconde
> end
>
> function draw()
>   -- exécutée à chaque image au moment du dessin (facultative)
> end
# Variables
Une variable est une boîte qui contient une valeur. Avec local, elle n'est utilisable que dans ce script.
> local speed = 300
> local name = "Hop"
> local alive = true
# Si ... alors (if)
> if key("right") then
>   self.x = self.x + speed * dt
> elseif key("left") then
>   self.x = self.x - speed * dt
> else
>   -- aucune des deux touches n'est appuyée
> end
! Pour comparer, on utilise == (deux signes égal). Un seul = veut dire « ranger dans », donc l'utiliser dans un if provoque une erreur.
# Répéter (for)
> for i = 1, 5 do
>   spawn("Star", i * 100, 50)
> end
# Créer une fonction
> local function jump()
>   self.vy = -500
> end
# Tables (listes)
> local items = { "clé", "carte" }
> table.insert(items, "pièce")
> print(#items)   -- 3
# Utiliser d'autres objets
> local coin = find("Pièce")
> if coin and hit(self, coin) then
>   remove(coin)
> end
! Quand find ne trouve rien, il renvoie nil. Vérifier d'abord, comme dans if coin and ..., évite les erreurs.
]==],
    motion = [==[
# Mouvement fluide (tween)
Avec tween, vous changez une valeur « en combien de secondes, et avec quel mouvement ». Position, taille, rotation, opacité : tout nombre peut bouger.
> tween(self, { x = 500, y = 200 }, 0.5)   -- vers (500, 200) en 0,5 seconde
> tween(self, { scale = 1.5, rotation = 90 }, 0.3, "back")
> tween(self, { alpha = 0 }, 1, "in", function()
>   remove(self)   -- supprimer une fois disparu
> end)
! Mouvements : "linear" (régulier) "in" (accélère) "out" (ralentit, le plus courant) "inout" "back" (dépasse un peu puis revient) "elastic" (ressort) "bounce" (rebond)
## Lancer quelque chose plus tard
> after(1, function() print("1 seconde plus tard") end)
> every(0.5, function() spawn("Star", random(0, 800), 0) end)
## Valeurs qui changent l'apparence
- self.scale : facteur de taille (1 = normal). Grandit depuis le centre
- self.alpha : opacité (0 = invisible, 1 = normal)
- self.z : ordre d'affichage. Les valeurs plus grandes sont devant
- self.shadow = true ajoute une ombre, self.border = "black" une bordure (rectangles et images)
- Pour un texte, self.outline = "black" ajoute un contour
# Effets d'écran
## Effets sur tout l'écran
> screen_effect("crt")        -- style vieille télé
> screen_effect("pixel", 2)   -- la 2e valeur est la force
> screen_effect("none")       -- l'enlever
! Disponibles : "crt" "pixel" "vignette" (bords sombres) "bloom" (les zones claires brillent) "wave" (ondulation) "rgb" (décalage de couleurs) "gray" (noir et blanc) "sepia" "invert" (couleurs inversées) "blur" (flou) "dither" (tramé, moins de couleurs) "green4" (quatre verts) "onebit" (deux couleurs) "vhs" (cassette vidéo) "grain" (grain de film) "glitch" (écran qui bugue) "hurt" (rouge quand on est touché) "night" (nuit) "ink" (contours)
## Fonds animés
> background_effect("swirl", "#1B7A93", "#0B2F45", 0.6)
! Disponibles : "swirl" "waves" "dots" "stripes" "gradient" "stars" (ciel étoilé qui défile) "fog" (brouillard) "grid" (grille jusqu'à l'horizon) "checker" (damier). Vous choisissez deux couleurs et la vitesse
## Donner du peps
> shake(10, 0.3)                  -- faire trembler l'écran (force, secondes)
> flash("white", 0.2)             -- un éclair à l'écran
> float_text("+10", self.x, self.y, "yellow")   -- un texte qui s'envole
> bounce(self)                    -- un petit rebond
> fade_out(0.5, function() change_scene("stage2") end)
## Écrire son propre shader (avancé)
Créez un dossier shaders dans le projet, mettez-y un fichier .fs et utilisez-le avec screen_effect("shaders/my.fs"). Il suffit d'écrire une fonction appelée effect.
> vec4 effect(vec4 color, vec2 uv) {
>   return vec4(1.0 - color.rgb, color.a);   // inverser les couleurs
> }
! Valeurs disponibles : time (secondes) resolution (taille de l'écran) strength (force). Avec background_effect, aussi color1 et color2
]==],
    cards = [==[
# Créer un jeu de cartes
Hopla a ce dont les jeux de cartes ont souvent besoin : disposer une main, sélectionner d'un clic, déplacer en glissant et battre un paquet. Ouvrez aussi l'exemple card-demo.
## Toucher à la souris
Écrivez ces fonctions dans un script : elles sont appelées quand on touche l'objet à la souris.
> function on_click()          -- clic (appuyer puis relâcher sans bouger)
>   self.selected = not self.selected
> end
>
> function on_mouse_enter()    -- la souris arrive dessus
>   tween(self, { scale = 1.1 }, 0.1)
> end
>
> function on_mouse_exit()     -- la souris s'en va
>   tween(self, { scale = 1 }, 0.1)
> end
Quand des objets se chevauchent, seul celui du dessus (le plus grand z) réagit.
## Glisser
Cochez « Déplaçable à la souris » dans l'Inspecteur, ou mettez self.draggable = true.
> function on_drop(other)      -- lâché. other est l'objet en dessous (nil s'il n'y en a pas)
>   if other and other.name == "Slot" then
>     tween(self, { x = other.x, y = other.y }, 0.2)
>   end
> end
## Disposer une main
> arrange_hand(hand, width() / 2, 500, 90, 4)
Donnez le x du centre, le y, l'écart entre les cartes et l'inclinaison : elles se placent en éventail en douceur. Les cartes avec selected = true sont un peu relevées. Pour une ligne, arrange_row ; pour une grille, arrange_grid.
## Faire un paquet
> local deck = {}
> for n = 1, 10 do table.insert(deck, n) end
> shuffle(deck)                    -- bien mélanger
> local top = table.remove(deck)   -- piocher une carte
> local card = spawn("Card", 0, 0) -- copier la carte modèle
> card.number = top
! Placez une carte modèle dans la scène, décochez « Visible » et créez-en d'autres avec spawn
## Demander à un autre objet
> send("Dealer", "play")   -- appelle play() dans le script de Dealer
À utiliser quand le script d'une carte doit prévenir le script qui mène la partie.
]==],
    genre = [==[
# Effets par genre
Voici les effets très utilisés dans les jeux de nombreux genres. Il suffit de les combiner pour donner la bonne ambiance. Dans l'exemple fx-demo, appuyez sur les touches 1 à 5 pour passer de l'un à l'autre.
## Particules
> particles(self.x, self.y, "explosion")    -- explosion
> particles(x, y, "confetti")               -- confettis
> particles(x, y, "magic", "#7FD8FF", 40)   -- on peut choisir la couleur et le nombre
! Types : "explosion" "sparks" (étincelles) "smoke" (fumée) "dust" (poussière) "confetti" "hit" (impact) "magic" (scintillements) "fire" (feu) "bubbles" (bulles) "hearts" (cœurs)
Pour en émettre en continu, utilisez emitter.
> local fire = emitter(self, "fire", 30)   -- 30 par seconde
> fire:stop()                              -- arrêter
## Action : des coups qui ont du poids
> impact(x, y)           -- secousse + arrêt sur image + étincelles d'un coup
> hit_flash(enemy)       -- l'ennemi devient blanc un instant
> hit_stop(0.08)         -- fige le jeu une fraction de seconde
> blink(self, 1)         -- clignote 1 seconde (invincible après un coup)
> dissolve(enemy, 0.8)   -- fond et disparaît
> shockwave(x, y, 300)   -- une onde de choc comme des ronds dans l'eau
## Shoot
> background_effect("stars", "white", "#05060F", 2)   -- ciel étoilé qui défile
> self.trail = true                                    -- laisse une traînée
> screen_effect("bloom")                               -- fait briller les tirs lumineux
## Horreur et exploration
> darkness(0.9)              -- assombrit l'écran (0 l'enlève)
> self.light = 200           -- seule la zone autour de cet objet est éclairée
> self.light_flicker = true  -- vacille comme une flamme
> light(x, y, 150)           -- éclaire un point (à appeler à chaque fois dans update ou draw)
> screen_effect("grain")     -- grain de film
! Le rayon de lumière se règle aussi dans l'Inspecteur. Cochez « Afficher devant (UI) » pour les scores et boutons afin qu'ils ne s'assombrissent pas
## RPG et jeux tranquilles
> weather("snow")           -- neige. "rain" (pluie) "petals" (pétales) "leaves" (feuilles), "none" l'arrête
> screen_effect("night")    -- un bleu de nuit
> screen_effect("sepia")    -- pour les souvenirs
> background_effect("fog")  -- brouillard
## Rétro
> screen_effect("dither")   -- moins de couleurs, tramé
> screen_effect("green4")   -- quatre verts, comme une vieille console portable
> screen_effect("onebit")   -- deux couleurs
> screen_effect("vhs")      -- look cassette vidéo
> background_effect("grid", "#FF4FD8", "#2A0A4A")   -- grille années 80 jusqu'à l'horizon
! Un seul effet d'écran à la fois. Appeler screen_effect remplace le précédent
]==],
    game = [==[
# Bases pour action et RPG
Quatre outils pour terminer un jeu d'action ou un RPG. L'exemple platformer les utilise tous.
## Carte en tuiles (tilemap)
Chaque caractère est une case. Écrivez la carte dans le script ou dans un fichier texte (ex. maps/stage1.txt).
> local map = tilemap{
>   tile = 32,                                -- taille d'une case
>   file = "maps/stage1.txt",                 -- ou map = { "....", "####" }
>   tiles = {
>     ["#"] = "images/ground.png",            -- image
>     ["="] = "#8B5A2B",                      -- couleur
>     ["%"] = { image = "images/tiles.png", frame = 2, frame_w = 16, frame_h = 16 },
>   },
>   solid = "#=%",                            -- caractères qui bloquent
> }
! map:replace("o", ".") transforme les repères de la carte en liste de positions. Pratique pour placer pièces ou ennemis.
## Se déplacer avec collisions (move)
move s'arrête sur les cases solides et sur les objets avec solid = true.
> vy = vy + 2000 * dt                       -- gravité
> local hx, hy = move(self, vx * dt, vy * dt)
> if hy then vy = 0 end
> if self.on_ground and key_pressed("space") then vy = -800 end
! self.on_ground indique que l'objet est posé sur le sol. Utile pour savoir s'il peut sauter.
## Animation image par image
Affichez plusieurs images à tour de rôle, ou découpez une image en cases de même taille.
> animate(self, { "images/walk1.png", "images/walk2.png" }, 8)
> self.frame_w, self.frame_h = 16, 16       -- taille d'une image
> animate(self, { 1, 2, 3, 4 }, 10)         -- 1, 2, 3... depuis le coin haut gauche
! Vous pouvez l'appeler à chaque update. La même animation ne recommence pas.
## Caméra
> camera_follow(self, 0.85)                 -- suivre (0 = tout de suite, près de 1 = plus doux)
> camera_limit(map)                         -- ne rien montrer hors de la carte
> camera.zoom = 2                           -- 2 fois plus grand
Les objets avec ui = true et ce qui est dessiné dans draw_ui restent à l'écran, quoi que fasse la caméra. Pour les scores et les boutons.
## Sauvegarde
Les données restent après la fermeture du jeu. Elles vont dans « Documents/Hopla/saves/<nom du jeu>.lua ».
> local best = load_save("best", 0)         -- 0 s'il n'y a rien
> if score > best then save("best", score) end
> delete_save()                             -- tout effacer
! On peut sauvegarder des nombres, du texte, true/false et des tables.
## Langues (jouer dans d'autres langues)
Créez lang/en.lua (etc.) dans le dossier du jeu et écrivez « original = traduction ». Entourez le texte avec tr.
> -- lang/en.lua
> return { ["はじめる"] = "Start", ["スコア {1}"] = "Score {1}" }
> text(tr("はじめる"), 100, 100, 32)
> text(tr("スコア {1}", score), 10, 10, 24)   -- score va dans {1}
> if language_button(20, 20) then return end  -- un clic : langue suivante
! Le jeu démarre dans la langue du système, sinon en anglais, sinon dans la langue d'origine. Le choix est sauvegardé. Les objets texte sont traduits sans tr.
]==],
    physics = [==[
# Physique 2D
Le moteur calcule les chutes, les chocs, les rebonds, les roulades et les empilements. L'exemple physics utilise tout.
## Utilisation
Ajoutez simplement body à un objet. Vous pouvez aussi le choisir dans « Physique » de l'inspecteur.
- body = "dynamic" : bouge. Tombe avec la gravité, rebondit ou roule en heurtant (caisses, balles, le joueur)
- body = "static" : ne bouge jamais. Pour les sols, murs et plateformes
- body = "kinematic" : vous déplacez son x, y depuis un script. Il transporte ce qui est posé dessus (plateformes mobiles, ascenseurs)
> { name = "Ball", type = "circle", x = 300, y = 0, w = 40, h = 40, body = "dynamic", bounce = 0.7 }
! Les cercles (type = "circle") se heurtent comme des cercles, le reste comme des boîtes. shape = "circle" rend aussi une image ronde.
! Les cases solid d'un tilemap deviennent automatiquement des murs fixes.
## Propriétés
- bounce : rebond (0 à 1)
- friction : adhérence (0 = glace, normal 0.6)
- density : poids (normal 1)
- fixed_rotation = true : ne tourne pas (idéal pour le joueur)
- gravity_scale : effet de la gravité (0 flotte, -1 tombe vers le haut)
- bullet = true : projectile très rapide (ne traverse pas les murs fins)
- sensor = true : traverse tout mais signale le contact (arrivées, pics, objets)
- damping : résistance de l'air
## Pousser et déplacer
> push(self, 0, -600)        -- une poussée vers le haut (saut)
> force(self, 1500, 0)       -- pousse tant qu'on l'appelle à chaque image (fusée, vent)
> set_velocity(self, 300, nil)  -- fixe la vitesse (nil garde cet axe)
> local vx, vy = get_velocity(self)
> set_spin(self, 360)        -- fait tourner (degrés par seconde)
> explode(x, y, 200, 12)     -- souffle tout autour
! Modifier x, y directement téléporte l'objet (sa vitesse reste).
! self.on_ground indique si quelque chose touche ses pieds.
## Quand ça se heurte
> function on_hit(other, info)
>   if other.name == "Enemy" then hp = hp - 1 end
>   if info.speed > 300 then sound("sounds/hit.wav") end
> end
! on_hit s'écrit dans le script de l'objet. other est ce qui a été touché (la carte pour un tilemap), info.speed la vitesse du choc. Dans main.lua, écrivez on_hit(a, b, info).
## Relier
> hinge(self, nil, cx, cy, 90, 5000)    -- épingler à l'écran et tourner avec un moteur
> hinge(wheel, car, wheel.x + 20, wheel.y + 20)  -- fixer une roue à une voiture
> rope(self, { x = 640, y = 40 })       -- suspendre à un point (pendule)
> rope(a, b, 80)  /  rope(a, b, nil, 4)  -- corde / ressort
! hinge et rope renvoient une liaison. unjoin(liaison) la retire.
## Interroger
> local o, hx, hy = physics_ray(x1, y1, x2, y2)  -- première chose sur une ligne
> local o = physics_at(mouse_world())            -- chose à un point
> physics_gravity(0, 0)                          -- apesanteur (normal 0, 980)
! Repère : 50 pixels = 1 mètre. Les objets minuscules (moins de 5 pixels) ou énormes se comportent souvent bizarrement.
]==],
    three = [==[
# 3D et vue à la première personne
Créez des jeux où l'on voit un monde 3D de ses propres yeux, comme la course, le FPS ou le combat aérien. Les exemples race3d, fps3d et flight3d utilisent tout cela.
## Dessiner en 3D
Dans draw, tout ce qui est entre begin_3d et end_3d est le monde 3D. y est vers le haut et 1 vaut environ un mètre. Le x, y, z d'une forme est son centre.
> function draw()
>   begin_3d{ x = px, y = 1.6, z = pz, yaw = yaw, pitch = pitch,
>             sky = { "#4A90D9", "#D8ECF7", "#6E9E54" }, fog = { "#D8ECF7", 40, 300 } }
>   plane(0, 0, 0, 200, 200, "#6EAA4E", "#66A048", 10)
>   cube(0, 1, -10, 2, 2, 2, "#0092B8")
>   sphere(4, 1, -12, 1, "red")
>   billboard("images/enemy.png", -4, 1, -12, 2)
>   end_3d()
> end
! La caméra se règle avec yaw (gauche/droite ; 0 regarde devant, plus tourne à droite), pitch (haut/bas) et roll (inclinaison). Vous pouvez aussi donner look_x, look_y, look_z pour viser un point.
! sky donne les couleurs du ciel {haut, horizon, sol} ; fog est {couleur, distance de début, distance de fin}. Si le lointain se fond dans le brouillard, le monde paraît grand et reste rapide.
## Formes
- cube(x, y, z, w, h, d, color, yaw) / cube_line(...)
- sphere(x, y, z, r, color)
- cylinder(x, y, z, r, h, color, top_r)
- plane(x, y, z, w, d, color, color2, tile)
- triangle_3d(x1, y1, z1, x2, y2, z2, x3, y3, z3, color)
- line_3d(...) / billboard(path, x, y, z, size) / model("models/car.obj", x, y, z, scale, yaw, pitch, roll)
! Un cylinder avec top_r à 0 est un cône (feuillage). plane avec color2 et tile fait un damier. billboard est une image toujours tournée vers vous (ennemis, arbres). model dessine les fichiers .obj / .glb / .gltf du dossier models.
## Avancer et regarder autour
> local dx, dy, dz = forward_3d(yaw, pitch)
> x, z = x + dx * speed * dt, z + dz * speed * dt
> local rx, rz = right_3d(yaw)
> if mouse_pressed("left") then mouse_lock(true) end
> local mx, my = mouse_move()
> yaw = yaw + mx * 0.12
! mouse_lock(true) cache la souris pour regarder autour. mouse_lock(false) la rend. Laisser la touche Échap le faire, c'est gentil pour les joueurs.
## Collisions
> local d = ray_hit_sphere(x, 1.6, z, dx, dy, dz, ex, ey, ez, 1)
> local w = ray_hit_cube(x, 1.6, z, dx, dy, dz, wx, wy, wz, 4, 3, 4)
> if d and (not w or d < w) then score = score + 100 end
> if hit_sphere(bx, by, bz, 0.5, ex, ey, ez, 2) then boom() end
> local sx, sy = to_screen_3d(ex, ey, ez)
! Les commandes qui commencent par ray_hit_ renvoient à quelle distance une ligne droite (une balle ou un regard) touche, ou nil si elle rate. Dessinez le score et le viseur dans draw_ui pour qu'ils passent devant la 3D.
## Clic, lumière et effets
> local x, z = ground_at(mouse_x(), mouse_y(), 0)
> local ox, oy, oz, dx, dy, dz = ray_from_screen(mouse_x(), mouse_y())
! ray_from_screen et ground_at sont l'inverse de to_screen_3d : ils changent un point de l'écran en lieu 3D (choisir, marcher là où l'on clique).
> begin_3d{ x = 0, y = 6, z = 10, pitch = -30, light = { -1, 0.4, 0.2 }, ambient = 0.3, light_color = "#FFB080" }
> shadow_3d(px, pz, 1.2, 0.5)
> particles_3d(ex, ey, ez, "explosion")
> float_text_3d("+100", ex, ey + 1, ez, "yellow")
! light est la direction d'où vient la lumière, ambient la luminosité des faces sombres. Après glow_3d(true), les objets brillent dans leur couleur. cube s'incline aussi avec pitch et roll.
> begin_3d{ x = 20, y = 20, z = 20, look_x = 0, look_y = 0, look_z = 0, ortho = 38, flat = true, outline = 3 }
! ortho donne une vue orthographique (pour les puzzles et simulations vus de dessus ; le lointain ne rétrécit pas). flat peint les couleurs sans ombrage, et outline trace des lignes de même épaisseur au bord des objets et aux arêtes des boîtes.
## Formes 2D
- triangle(x1, y1, x2, y2, x3, y3, color) / polygon({x1, y1, x2, y2, ...}, color)
- image_part(path, sx, sy, sw, sh, x, y, w, h, color)
! polygon remplit aussi les formes creuses (routes en pente, avions). image_part étire une partie d'image à n'importe quelle taille (murs d'un raycaster).
]==],
    online = [==[
# Jeu en ligne
Les joueurs qui entrent dans le même « salon » peuvent s'envoyer des données. L'exemple online utilise tout.
## Fonctionnement
Les jeux ne se connectent pas directement entre eux. Ils passent par un « serveur relais ». Le serveur donne à chacun dans le salon un numéro (1P, 2P...) et transmet ce que vous envoyez aux autres du même salon.
! Pour essayer, lancez node server/relay.js sur votre ordinateur et ouvrez le jeu deux fois. server/README.md explique comment le mettre sur Internet.
## Entrer dans un salon
> net_join("lobby")   -- entrer dans le salon lobby
! Écrivez l'adresse du serveur dans online_server de project.lua (exemple : online_server = "wss://hopla-relay.votrenom.workers.dev"). Vous pouvez aussi la passer directement : net_join("lobby", "ws://...").
! Les salons sont séparés par titre de jeu, les joueurs de jeux différents ne se mélangent donc pas. Un salon accueille jusqu'à 16 joueurs.
## Envoyer et recevoir
> net_send({ kind = "pos", x = self.x, y = self.y })   -- envoyer à tous
> net_send({ kind = "hit" }, 2)                         -- envoyer seulement à 2P
> function on_net_message(from, data)
>   if data.kind == "pos" then ... end
> end
! On peut envoyer des nombres, du texte, true/false et des tables. Pas d'objets ni de fonctions : envoyez des valeurs comme x et y.
! Envoyer à chaque image, c'est trop. Pour des positions, 10 à 20 fois par seconde suffisent. Se rapprocher un peu de la position reçue à chaque image donne un mouvement fluide.
## Arrivées et départs
- on_net_connect(id) : vous êtes entré dans le salon. id est votre numéro
- on_net_join(id) : quelqu'un est arrivé (appelé aussi pour chacun déjà présent quand vous entrez)
- on_net_leave(id) : quelqu'un est parti
- on_net_error(why) : connexion impossible ou coupée ("full" : salon plein)
## Vérifier
> net_status()   -- "offline" / "connecting" / "online" / "full" / "error"
> net_id()       -- votre numéro
> net_players()  -- numéros de tous les joueurs du salon (vous compris)
> net_is_host()  -- votre numéro est-il le plus petit ?
! Pour ce qu'un seul joueur doit déplacer et envoyer aux autres, comme des ennemis ou une balle, confiez-le au joueur dont net_is_host() vaut true : rien ne se décale.
! Le serveur relais ne fait que transmettre et n'a aucune protection contre la triche. Il ne convient pas aux jeux avec des prix ou de l'argent en jeu.
! json_encode(table) et json_decode(texte) convertissent entre tables et texte JSON.
]==],
    api = [==[
# Liste des commandes
Voici les commandes utilisables dans les scripts. Cherchez avec le champ en haut. Cliquez sur « Copier » sur un exemple pour le coller tel quel. Dans l'éditeur de scripts, appuyez sur F1 sur une commande pour venir ici.
! Les couleurs s'écrivent "red", "#ff8800" ou {255, 128, 0}. Couleurs nommées : white black red green blue yellow orange purple pink gray skyblue brown
! Noms des touches : "left" "right" "up" "down" "space" "enter" "escape" "shift" "ctrl" "a"-"z" "0"-"9" "f1"-"f12" "alt" "tab" "backspace" "delete" "home" "end" "pageup" "pagedown", pavé numérique "kp0"-"kp9", symboles comme "-" "," "." "/"
]==],
    errors = [==[
# Corriger les erreurs
Les erreurs n'ont rien d'inquiétant. Hopla indique le fichier et la ligne du problème, ce qui s'est passé et comment corriger. Voici les plus courantes.
! Cliquez sur « Ouvrir le script et corriger » dans la carte d'erreur : la ligne s'affiche en rouge. Corrigez, enregistrez, et le jeu redémarre tout seul.
]==],
    keys = [==[
# Raccourcis
## Éditeur
- Ctrl+S : enregistrer
- Ctrl+Z / Ctrl+Y : annuler / rétablir
- Ctrl+D : dupliquer l'objet sélectionné
- Ctrl+C / Ctrl+X / Ctrl+V : copier / couper / coller l'objet sélectionné (aussi dans une autre scène)
- Double-cliquer sur un objet (dans la scène ou la liste) / appuyer sur { } dans la liste : ouvrir son script
- Les champs numériques acceptent des calculs (ex. : 1280/2, 100+32, (720-64)*0.5)
- Suppr : supprimer l'objet sélectionné
- Flèches : déplacer l'objet sélectionné d'une case de grille (de 1 avec Maj)
- Alt en glissant : ne pas aligner sur la grille
- Maj en glissant un coin : garder les proportions
- Molette : zoom / glisser avec le bouton droit, le bouton du milieu ou Espace + glisser : déplacer la vue
- F5 : lancer le jeu / F1 : aide
## Éditeur de scripts
- Ctrl+S : enregistrer / Ctrl+Z : annuler / Ctrl+Y : rétablir / Ctrl+C : copier la ligne / Ctrl+X : couper la ligne / Ctrl+/ : commenter ou décommenter / Ctrl+V : coller
- Maj+flèches / Maj+Début, Fin / Maj+clic : sélectionner du texte (Ctrl+A tout sélectionner). Avec une sélection, Ctrl+C / Ctrl+X la copient ou la coupent, taper ou Suppr la remplace ou l'efface, Tab / Maj+Tab indentent ou désindentent les lignes, Ctrl+/ les commente. Échap annule la sélection
- Ctrl+← / Ctrl+→ : avancer mot par mot (avec Maj pour sélectionner) / double-clic : sélectionner un mot / Ctrl+Retour arrière : effacer le mot précédent
- Alt+↑ / Alt+↓ : déplacer la ligne (ou les lignes sélectionnées) vers le haut ou le bas / Ctrl+D : dupliquer la ligne (ou les lignes sélectionnées)
- Page préc. / Page suiv. : monter ou descendre d'un écran / Ctrl+Début / Ctrl+Fin : aller au début ou à la fin du fichier (avec Maj pour sélectionner)
- Ctrl+F : chercher (tapez pour chercher / Entrée ou F3 : suivant / Maj+Entrée : précédent / Échap : fermer)
- Ctrl+H : remplacer (en haut le texte cherché, en bas le remplacement. Tab change de champ / Entrée : remplace une occurrence et passe à la suivante / Ctrl+Entrée ou « Tout » : tout remplacer. Ctrl+Z annule)
- Ctrl+G : aller à une ligne (tapez le numéro puis Entrée)
- Tab ou Entrée : accepter une suggestion / Haut et Bas : choisir / Échap : fermer les suggestions
- Dans find(" / image(" / sound(" / change_scene(" / find_group(", les noms des objets, images, sons, scènes et groupes sont proposés
- F1 : ouvrir l'explication de la commande sous le curseur
- Ctrl + molette, Ctrl + / Ctrl - : changer la taille du texte
## Pendant le jeu
- F5 : recommencer depuis le début
- Échap : arrêter le jeu (quand il tourne dans l'éditeur)
]==],
    faq = [==[
# Dépannage
## « Windows a protégé votre ordinateur » s'affiche et rien ne démarre
- Hopla et les jeux exportés n'ont pas de signature numérique payante, Windows peut donc les bloquer la première fois
- Sur l'écran bleu, cliquez sur « Informations complémentaires », puis sur « Exécuter quand même ». Cela n'apparaît plus ensuite
- Si « Exécuter quand même » n'apparaît pas, clic droit sur le zip → « Propriétés » → cochez « Débloquer » en bas → OK, puis décompressez-le à nouveau
## L'écran du jeu est noir ou vide
- Vérifiez que vos objets sont dans le cadre cyan (l'écran du jeu)
- Vérifiez que « Visible » est coché dans l'Inspecteur et que l'opacité n'est pas à 0
## Une image ne s'affiche pas
- Mettez les images dans le dossier images et écrivez-les "images/nom.png". Majuscules et minuscules doivent correspondre
## Rien ne bouge quand j'appuie sur les touches
- Vérifiez que le script est attaché à l'objet (« Script » dans l'Inspecteur)
- Vérifiez que vous modifiez self.x etc. dans update. Multiplier par dt, comme dans speed * dt, garde la même vitesse sur tous les ordinateurs
## Le texte s'affiche en « ? » ou en carrés
- Votre ordinateur n'a peut-être pas de police pour cette langue. Placez une police nommée font.ttf dans le dossier du projet et le jeu l'utilisera pour le texte
## Les polices pixel sont floues / je veux une autre police pour les titres
- Si font.ttf est une police pixel, écrivez font_pixel = 32 (la hauteur d'une lettre en points) dans project.lua. Aux tailles 32, 64, 96… (ses multiples), elle est agrandie nette, sans flou. Les lettres absentes de la police (comme le japonais) sont dessinées lisses
- Mettez les autres polices dans un dossier comme fonts et passez-les en 7e à text, comme "fonts/Tile.ttf". Pour les objets texte d'une scène, choisissez-la dans le champ « Police » de l'inspecteur (le fichier de la scène reçoit font = "fonts/Tile.ttf")
- Si fonts/Tile.ttf est aussi une police pixel, écrivez-le par fichier : font_pixel = { ["font.ttf"] = 32, ["fonts/Tile.ttf"] = 16 }
- Si les grands titres dans une police lisse (serif, Mincho…) sont flous, écrivez font_base = { ["fonts/Mincho.otf"] = 160 } (la taille de fabrication des images des lettres, 16–256 ; 48 d'habitude). Elle reste lisse, pas pixelisée, mais plus nette
## L'éditeur est trop petit ou trop grand
- Modifiez « Taille de l'interface » et « Taille du texte » dans « Options »
## Je veux donner mon jeu à quelqu'un
- Cliquez sur « Exporter » → « Pour PC ». Un exe et les ressources apparaissent dans le dossier export. Donnez ce dossier en entier (compressé en zip)
- Un jeu exporté affiche l'icône de Hopla et « Made with Hopla » pendant environ 2 secondes au démarrage (cliquez, appuyez sur une touche ou touchez l'écran pour passer ; il n'apparaît pas avec F5 dans l'éditeur)
- L'icône du jeu (écran d'accueil Android, onglet du navigateur, fenêtre PC) est celle de Hopla si vous n'en choisissez pas. Choisissez une image de images dans « Icône » des « Paramètres du projet », à droite, ou glissez une image dans le cadre de l'icône de l'écran « Exporter » (comme icon = "images/my_icon.png" dans project.lua ; une image carrée de 512×512 par exemple rend le mieux)
## Je veux qu'on y joue sur téléphone
- Cliquez sur « Exporter » → « Pour téléphones et navigateurs ». Un dossier « nom-web » et un « nom-web.zip » apparaissent dans le dossier export
- Double-cliquez sur index.html dans ce dossier pour l'essayer dans le navigateur du PC
- Envoyez le zip sur un site comme itch.io en tant que jeu HTML, puis ouvrez la page sur le téléphone. Les boutons à l'écran (◀ ▶ A B) apparaissent au toucher
! Un appui sur le téléphone arrive comme un clic gauche : on_click et mouse_pressed() marchent tels quels
- Pour deux doigts ou plus (bouger à gauche, sauter à droite, etc.) : touch_count() donne le nombre de doigts, touch_x(i) / touch_y(i) la position, touch_id(i) le numéro du doigt (le même jusqu'à ce qu'il soit levé), touch_pressed(i) le début du toucher et touch_released(numéro) le moment où il est levé
## Si vous venez de Python ou JavaScript
- « Différent » s'écrit ~=, et « et / ou / non » sont les mots and, or, not (!= && || ! ne marchent pas)
- if a then … elseif b then … else … end (pas elif ni { }, mais then et end). Pour compter : for i = 1, 10 do … end
- Les tables (listes) s'écrivent { 1, 2, 3 } et commencent à 1. La longueur est #list ; pour ajouter, table.insert(list, v)
- On colle du texte avec .. ("Score : " .. score). x += 1 n'existe pas : écrivez x = x + 1
- « Rien » est nil ; vrai et faux sont true et false en minuscules (null, None et True ne marchent pas). Dans un objet, l'objet lui-même est self
- Au lieu d'attendre (sleep), utilisez after(1, function() … end) ; pour répéter, every(1, function() … end)
## Récupérer ce que vous avez supprimé ou écrasé
- Si Annuler (Ctrl+Z) ne suffit pas, regardez le dossier Documents/Hopla/rescue. Il garde les scènes supprimées, les images et sons remplacés par glisser-déposer, les fichiers d’avant les modifications de Claude (MCP) et ce qui n’a pas pu être enregistré
- Chaque nom de fichier commence par le nom du projet. Copiez le fichier voulu à sa place d’origine dans le dossier du projet
]==],
    about = [==[
# À propos de Hopla
Hopla est un moteur de jeu léger conçu pour que les débutants créent facilement des jeux 2D. Il est gratuit (licence MIT).
- À l'intérieur : raylib (graphismes, son, entrées), Lua 5.4 (scripts) et Box2D (physique 2D)
- Vous pouvez partager librement les jeux que vous créez. Le fichier THIRD_PARTY_LICENSES.txt qui les accompagne liste les licences des composants utilisés par Hopla
## Corriger ou ajouter une traduction
Créez un dossier lang à côté de hopla.exe et placez-y un fichier de langue (par exemple fr.lua) : cette traduction sera utilisée. Un fichier pour une nouvelle langue l'ajoute à la liste des langues dans Options.
]==],
  },
  api = {
    ["tilemap"] = "Crée une carte en tuiles à partir d'une carte écrite avec des caractères. Un caractère = une case. tiles donne une image ou une couleur à chaque caractère, solid indique ceux qui bloquent. Écrivez la carte dans map ou dans un fichier texte avec file.",
    ["map:find"] = "Renvoie les positions (x, y, col, row) où se trouve ce caractère. replace les remplace aussi par un autre caractère. Pour placer pièces et ennemis.",
    ["map:get"] = "Lit ou change un caractère par colonne et ligne (à partir de 1). at(x, y) donne le caractère à une position du monde, cell(x, y) convertit une position en colonne et ligne.",
    ["move"] = "Déplace un objet en s'arrêtant aux murs : cases solides et objets avec solid = true. Renvoie s'il a heurté sur le côté et s'il a heurté en haut ou en bas.",
    ["self.on_ground"] = "on_ground devient true après move quand l'objet est posé sur le sol. Les objets avec solid = true servent de murs et de sols pour ce qui bouge avec move.",
    ["is_solid_at"] = "Renvoie true si cette position est un mur (case solide ou objet avec solid = true). Utile pour faire demi-tour aux ennemis au bord du vide ou contre un mur.",
    ["animate"] = "Lance une animation image par image. Passez une liste d'images, ou une liste de numéros d'images (réglez d'abord frame_w et frame_h). fps = images par seconde. Avec loop = false, elle joue une fois puis appelle done.",
    ["stop_animate"] = "Arrête l'animation en gardant l'image actuelle.",
    ["self.frame"] = "Quelle image afficher quand une image est découpée en morceaux de frame_w × frame_h (1, 2, 3... depuis le coin haut gauche).",
    ["camera"] = "La caméra. x, y est l'endroit montré au centre de l'écran, zoom la taille et rotation l'angle (degrés). Si rien n'est réglé, elle ne bouge pas.",
    ["camera_follow"] = "La caméra suit un objet. smooth = 0 suit tout de suite ; plus près de 1, plus doucement. Passez nil pour arrêter.",
    ["camera_limit"] = "Empêche la caméra de montrer ce qui est hors de cette zone. Avec une carte en tuiles, la taille de la carte est utilisée.",
    ["camera_reset"] = "Remet la caméra comme au départ (arrête aussi le suivi, la limite et le zoom).",
    ["to_world"] = "Convertit entre positions à l'écran et positions dans le monde du jeu. mouse_world() est la position du monde sous la souris. À utiliser quand la caméra bouge.",
    ["draw_ui"] = "Appelée à chaque image pour dessiner à l'écran sans tenir compte de la caméra. Pour ce qui doit rester fixe, comme le score ou les PV.",
    ["save"] = "Sauvegarde une valeur. Elle reste après la fermeture du jeu. On peut sauvegarder nombres, texte, true/false et tables. Les données vont dans Documents/Hopla/saves.",
    ["load_save"] = "Lit une valeur sauvegardée. Renvoie default si rien n'a encore été sauvegardé.",
    ["delete_save"] = "Efface une valeur sauvegardée. Sans nom, tout est effacé. has_save renvoie true si la valeur est sauvegardée.",
    ["tr"] = "Renvoie le texte dans la langue actuelle. Sans traduction dans lang/<code>.lua, le texte d'origine est gardé (le manque est noté une fois dans le journal). {1} {2} reçoivent les valeurs suivantes.",
    ["language"] = "Renvoie la langue actuelle du jeu (\"ja\", \"en\"...). set_language la change (sauvegardée), next_language passe à la suivante.",
    ["languages"] = "Renvoie la liste des langues disponibles (la langue d'origine et celles de lang/). language_name renvoie un nom comme \"English\".",
    ["language_button"] = "Dessine un bouton qui change de langue. Au clic, il passe à la langue suivante et renvoie true : n'utilisez pas ce clic pour autre chose.",
    ["system_language"] = "Renvoie la langue du système (navigateur, téléphone), comme \"ja\" ou \"en-US\". En général, utilisez language.",
    ["start"] = "Appelée une fois au début de la scène. Sert à fixer la position et les valeurs de départ.",
    ["update"] = "Appelée à chaque image (environ 60 fois par seconde). dt = secondes depuis l'image précédente. Écrivez le mouvement ici.",
    ["draw"] = "Appelée à chaque image après le dessin des objets. Sert à dessiner vos propres formes ou textes, comme le score.",
    ["self"] = "L'objet auquel ce script est attaché. Lisez ou modifiez des valeurs comme self.x.",
    ["self.x"] = "La position du coin supérieur gauche de l'objet. x augmente vers la droite, y vers le bas.",
    ["self.w"] = "La largeur et la hauteur de l'objet.",
    ["self.visible"] = "Mettez false pour cacher l'objet (hit fonctionne toujours).",
    ["self.color"] = "La couleur, par exemple \"red\", \"#ff8800\" ou {255, 128, 0}. Pour une image, elle la teinte.",
    ["self.rotation"] = "L'angle de rotation en degrés. Fonctionne pour les rectangles et les images.",
    ["self.text"] = "Le texte et la taille d'un objet texte.",
    ["self.image"] = "Le fichier d'un objet image et s'il est retourné.",
    ["self.name"] = "Le nom de l'objet. Utilisé pour chercher avec find.",
    ["clear"] = "Remplit l'écran d'une couleur.",
    ["rect"] = "Dessine un rectangle. rotation (degrés) est facultatif.",
    ["rect_line"] = "Dessine le contour d'un rectangle.",
    ["circle"] = "Dessine un cercle. x, y est le centre.",
    ["circle_line"] = "Dessine le contour d'un cercle.",
    ["ellipse"] = "Dessine une ellipse. x, y est le centre ; rx est le rayon horizontal et ry le rayon vertical. Pratique pour les ombres.",
    ["ellipse_line"] = "Dessine le contour d'une ellipse.",
    ["line"] = "Dessine une ligne.",
    ["text"] = "Dessine du texte. size et color sont facultatifs. Une 6e couleur ajoute un contour. Passez un fichier de police en 7e pour dessiner avec cette police (ex. text(\"Temple\", 110, 130, 192, \"yellow\", nil, \"fonts/Tile.ttf\")).",
    ["text_width"] = "Renvoie la largeur du texte. Pratique pour centrer. Passez un fichier de police en 3e pour mesurer avec cette police.",
    ["image"] = "Dessine une image. x, y est le coin supérieur gauche. Une échelle de -1 la retourne.",
    ["image_frame"] = "Découpe une image en cases de frame_w × frame_h et dessine seulement la case numéro frame (à partir de 1, de gauche à droite depuis le coin supérieur gauche). Une échelle de -1 la retourne.",
    ["triangle"] = "Dessine un triangle plein. Les points peuvent tourner dans les deux sens.",
    ["triangle_line"] = "Dessine le contour d'un triangle.",
    ["polygon"] = "Remplit la forme qui relie une liste de points {x1, y1, x2, y2, ...}. Trapèzes et formes creuses fonctionnent aussi.",
    ["polygon_line"] = "Dessine le contour de la forme qui relie une liste de points.",
    ["image_part"] = "Dessine une partie de l'image (sx, sy, sw, sh) étirée dans n'importe quelle case (x, y, w, h). Un w négatif la retourne.",
    ["body"] = "Fait bouger l'objet avec la physique. \"dynamic\" tombe et heurte, \"static\" est un sol ou un mur immobile, \"kinematic\" est une plateforme déplacée par un script.",
    ["bounce"] = "Propriétés physiques : bounce (rebond 0 à 1), friction (adhérence), density (poids), shape (\"box\" / \"circle\"), fixed_rotation (ne tourne pas), gravity_scale (effet de la gravité), bullet (projectile rapide), sensor (traverse mais signale), damping (résistance de l'air).",
    ["on_hit"] = "Appelée quand deux objets physiques commencent à se toucher. other est l'autre objet (la carte pour un tilemap), info.speed la vitesse du choc, info.nx, info.ny pointent vers l'autre.",
    ["push"] = "Donne une poussée à un objet physique dans cette direction. Sa vitesse augmente de x, y (sauts, tirs).",
    ["force"] = "Pousse un objet physique en continu. À appeler à chaque image (fusées, vent, course).",
    ["set_velocity"] = "Fixe la vitesse d'un objet physique (pixels par seconde). nil garde cet axe.",
    ["get_velocity"] = "Renvoie la vitesse vx, vy d'un objet physique et sa rotation (degrés par seconde).",
    ["set_spin"] = "Fixe la vitesse de rotation d'un objet physique (degrés par seconde).",
    ["physics_gravity"] = "Fixe la gravité. Normal : 0, 980. 0, 0 = apesanteur, elle peut aussi être horizontale.",
    ["hinge"] = "Épingle deux objets au point (x, y) pour qu'ils puissent tourner. Avec b = nil, épinglé à l'écran. Avec motor_speed (degrés par seconde), un moteur le fait tourner. Renvoie la liaison.",
    ["rope"] = "Relie deux objets par une corde. Passez { x = , y = } comme b pour suspendre à ce point. Avec spring (1 à 10), c'est un ressort. Renvoie la liaison.",
    ["unjoin"] = "Retire une liaison créée par hinge ou rope.",
    ["explode"] = "Souffle les objets physiques autour de ce point. radius est la portée, power la force.",
    ["physics_ray"] = "Trace une ligne du point 1 au point 2 et renvoie le premier objet physique touché et le point x, y. nil sinon.",
    ["physics_at"] = "Renvoie l'objet physique à ce point, ou nil.",
    ["net_join"] = "Entre dans un salon en ligne et se connecte aux joueurs du même nom de salon. Sans server, online_server de project.lua est utilisé.",
    ["net_leave"] = "Quitte le salon et se déconnecte.",
    ["net_send"] = "Envoie des données (nombres, texte, true/false, tables) aux joueurs du salon. Avec un numéro dans to, seulement à ce joueur.",
    ["on_net_message"] = "Appelé quand des données arrivent d'un autre joueur. from est le numéro de l'expéditeur, data ce qui est arrivé.",
    ["on_net_connect"] = "Appelé quand vous êtes entré dans le salon. id est votre numéro.",
    ["on_net_join"] = "Appelé quand quelqu'un entre dans le salon. Aussi pour chacun déjà présent quand vous entrez.",
    ["on_net_leave"] = "Appelé quand quelqu'un quitte le salon.",
    ["on_net_error"] = "Appelé si la connexion échoue ou est coupée. why vaut \"full\" si le salon est plein.",
    ["net_status"] = "Renvoie \"offline\", \"connecting\", \"online\", \"full\" ou \"error\".",
    ["net_id"] = "Renvoie votre numéro dans le salon (1, 2, 3... dans l'ordre d'arrivée). nil avant d'entrer.",
    ["net_players"] = "Renvoie les numéros de tous les joueurs du salon, du plus petit au plus grand. Vous compris.",
    ["net_is_host"] = "true si votre numéro est le plus petit du salon. Pour ce qu'un seul joueur doit faire, comme déplacer les ennemis.",
    ["json_encode"] = "Transforme une table en texte JSON. json_decode fait l'inverse et renvoie nil si le texte est illisible.",
    ["begin_3d"] = "Commence à dessiner le monde 3D. x, y, z est la position de la caméra, yaw gauche/droite (0 regarde devant, plus tourne à droite), pitch haut/bas, roll l'inclinaison (degrés). sky donne les couleurs du ciel {haut, horizon, sol}, fog le brouillard {couleur, distance de début, distance de fin}, fov la largeur de vue, far la distance de vue. light est la direction d'où vient la lumière {x, y, z} (où est le soleil), ambient la luminosité des faces dans l'ombre (0 à 1, normalement 0.58), light_color la couleur de la lumière. Pour la nuit ou un coucher de soleil. ortho = 38 passe en projection orthographique (les objets lointains gardent leur taille ; le nombre est la hauteur d'écran en mètres). flat = true peint les couleurs telles quelles sans ombrage, et outline = 3 trace des lignes de même épaisseur (pixels d'écran) au bord des objets et aux arêtes des boîtes (couleur outline_color, \"#161616\" par défaut). Avec look_x, look_y, look_z, la caméra regarde ce point au lieu d'utiliser yaw et pitch. near est la distance à partir de laquelle on voit (0.1 par défaut). Plus grand, les objets proches sont coupés, mais le scintillement du sol lointain peut diminuer.",
    ["end_3d"] = "Termine le dessin du monde 3D. S'utilise avec begin_3d.",
    ["cube"] = "Dessine une boîte. x, y, z est le centre ; w, h, d sont largeur, hauteur et profondeur. yaw la tourne. Chaque face a sa propre luminosité pour paraître solide. pitch l'incline vers l'avant/l'arrière et roll sur le côté (pentes de toit, chutes). L'ordre est le même que model.",
    ["cube_line"] = "Dessine le contour d'une boîte.",
    ["sphere"] = "Dessine une boule. x, y, z est le centre.",
    ["cylinder"] = "Dessine un cylindre. x, y, z est le centre, h la hauteur. Avec top_r (rayon du haut) à 0, c'est un cône.",
    ["plane"] = "Dessine une surface plate à la hauteur y (sol, plancher, plafond, eau). Avec color2 et tile, c'est un damier qui fait mieux sentir la vitesse.",
    ["triangle_3d"] = "Dessine un triangle 3D. Pour les routes, les collines, les avions et toutes les formes.",
    ["line_3d"] = "Dessine une ligne 3D. Pratique pour les traces de balles.",
    ["billboard"] = "Dessine une image toujours tournée vers la caméra (ennemis, arbres, objets). size est sa hauteur. frame, frame_w, frame_h choisissent une case.",
    ["model"] = "Dessine un fichier de modèle 3D (.obj / .glb / .gltf). Mettez-le dans le dossier models. scale est la taille ; yaw, pitch, roll le tournent (degrés). Donnez scale sous forme de table comme {1, 4, 1} pour étirer largeur, hauteur et profondeur séparément (l'étirement se fait dans les axes du modèle avant la rotation, donc l'épaisseur reste la même).",
    ["forward_3d"] = "Renvoie la direction avant de yaw et pitch en dx, dy, dz (longueur 1). Pour avancer et tirer.",
    ["right_3d"] = "Renvoie la direction droite de yaw en rx, rz. Pour les pas de côté.",
    ["angle_3d"] = "Renvoie le yaw et le pitch (degrés) pour regarder du point 1 vers le point 2. Pour tourner les ennemis vers le joueur ou pour des missiles à tête chercheuse.",
    ["distance_3d"] = "Renvoie la distance entre deux points.",
    ["ray_hit_cube"] = "Trace une ligne droite depuis (ox, oy, oz) vers (dx, dy, dz) et renvoie à quelle distance elle touche la boîte, ou nil. Pour les balles et la ligne de vue.",
    ["ray_hit_sphere"] = "Renvoie à quelle distance une ligne droite touche une boule, ou nil. Pour les balles d'un FPS.",
    ["hit_cube"] = "Renvoie true si deux boîtes (centre plus largeur, hauteur, profondeur) se touchent.",
    ["hit_sphere"] = "Renvoie true si deux boules se touchent.",
    ["to_screen_3d"] = "Renvoie où un point 3D apparaît à l'écran en sx, sy (nil s'il est derrière la caméra). Utilise la caméra du dernier begin_3d, donc à utiliser dans draw_ui.",
    ["ray_from_screen"] = "Renvoie la ligne 3D qui passe par un point de l'écran (sx, sy) : ox, oy, oz (départ) et dx, dy, dz (direction, longueur 1). C'est l'inverse de to_screen_3d. Passez-la à ray_hit_cube et autres pour choisir ce qui a été cliqué. Utilise la caméra du dernier begin_3d.",
    ["ground_at"] = "Renvoie où se trouve le sol sous un point de l'écran (sx, sy), en x, z. height est la hauteur du sol (0 si omis). nil si l'on vise le ciel. Pour marcher jusqu'à l'endroit cliqué.",
    ["particles_3d"] = "Fait jaillir des particules à un point 3D. Mêmes types que particles (\"explosion\" \"sparks\" \"smoke\" \"dust\" \"confetti\" \"hit\" \"magic\" \"fire\" \"bubbles\" \"hearts\"). Couleur et nombre facultatifs. Elles sont dessinées dans la scène 3D au prochain end_3d.",
    ["float_text_3d"] = "Affiche un texte qui monte depuis un point 3D et s'efface (points, dégâts). Il est dessiné par-dessus la scène 3D.",
    ["glow_3d"] = "Après glow_3d(true), les objets sont dessinés dans leur propre couleur sans être assombris par la lumière (objets lumineux, néons, lampes). glow_3d(false) l'arrête. Chaque begin_3d le remet à false.",
    ["shadow_3d"] = "Dessine une ombre ronde au sol. size est le diamètre, darkness de 0 à 1 (0.5 si omis), y la hauteur du sol (0 si omis). À dessiner avant l'objet (juste après le sol).",
    ["mouse_lock"] = "true cache la souris et la garde dans la fenêtre (pour regarder autour dans un FPS). false la rend.",
    ["mouse_move"] = "Renvoie le déplacement de la souris depuis l'image précédente en mx, my. Marche aussi avec mouse_lock.",
    ["image_size"] = "Renvoie la largeur et la hauteur d'une image.",
    ["key"] = "true tant que la touche est enfoncée.",
    ["key_pressed"] = "true seulement au moment où la touche est enfoncée. Idéal pour sauter ou valider.",
    ["key_released"] = "true seulement au moment où la touche est relâchée.",
    ["mouse_x"] = "Renvoie la position de la souris en coordonnées de l'écran du jeu.",
    ["mouse_y"] = "Renvoie la position y de la souris.",
    ["mouse"] = "true tant qu'un bouton de la souris est enfoncé. button vaut \"left\", \"right\" ou \"middle\" (gauche par défaut).",
    ["mouse_pressed"] = "true seulement au moment où un bouton de la souris est enfoncé.",
    ["mouse_over"] = "true si la souris est sur l'objet. Pratique pour faire des boutons.",
    ["touch_count"] = "Renvoie le nombre de doigts qui touchent l'écran.",
    ["touch_x"] = "Renvoie la position du doigt i en coordonnées de l'écran du jeu.",
    ["touch_y"] = "Renvoie la position y du doigt i.",
    ["touch_id"] = "Renvoie le numéro du doigt i. Un même doigt garde son numéro jusqu'à ce qu'il soit levé (l'ordre i change quand d'autres doigts se lèvent). Pour distinguer les doigts, par ex. bouger avec l'un et sauter avec l'autre.",
    ["touch_pressed"] = "Renvoie true seulement à l'image où le doigt i a commencé à toucher. Un doigt qui glisse en restant appuyé ne compte pas.",
    ["touch_released"] = "Renvoie true seulement à l'image où le doigt numéro id (le numéro de touch_id) a été levé. Sans numéro, renvoie true quand n'importe quel doigt est levé.",
    ["find"] = "Cherche un objet par son nom. Renvoie nil s'il n'existe pas.",
    ["find_all"] = "Renvoie une table de tous les objets portant ce nom.",
    ["find_group"] = "Renvoie une table de tous les objets de ce groupe. Permet de traiter ensemble des objets aux noms différents (une chauve-souris et un champignon).",
    ["in_group"] = "Renvoie true si l'objet fait partie de ce groupe.",
    ["self.group"] = "Le groupe de l'objet, en texte comme \"enemy\". Séparez par des espaces pour plusieurs groupes (\"enemy boss\").",
    ["spawn"] = "Crée une copie d'un objet (balles, ennemis, etc.). Passez un nom ou un objet.",
    ["remove"] = "Supprime un objet.",
    ["hit"] = "true si deux objets se chevauchent (collision de rectangles).",
    ["hit_circle"] = "true si deux cercles se chevauchent.",
    ["change_scene"] = "Passe à une autre scène.",
    ["current_scene"] = "Renvoie le nom de la scène actuelle.",
    ["sound"] = "Joue un effet sonore. volume va de 0 à 1 (1 par défaut). pitch est la hauteur (1 normal, 2 une octave au-dessus, 0.5 en dessous). Rejouer le même son ne coupe pas le précédent : ils se superposent (jusqu'à 9).",
    ["music"] = "Joue une musique en boucle.",
    ["stop_music"] = "Arrête la musique.",
    ["pause_music"] = "Met la musique en pause à sa position actuelle. resume_music() reprend à cet endroit. Changer le volume du même morceau avec music pendant la pause la laisse en pause.",
    ["resume_music"] = "Reprend la musique mise en pause avec pause_music() là où elle s'était arrêtée.",
    ["music_time"] = "Renvoie le nombre de secondes écoulées dans le morceau actuel (0 s'il n'y en a pas). Pour caler un jeu de rythme ou des effets sur la musique.",
    ["width"] = "Renvoie la largeur et la hauteur de l'écran du jeu.",
    ["height"] = "Renvoie la hauteur de l'écran du jeu.",
    ["time"] = "Renvoie les secondes écoulées depuis le début du jeu.",
    ["fps"] = "Renvoie le nombre d'images par seconde.",
    ["random"] = "Renvoie un nombre entier de a à b. random() seul donne un décimal entre 0 et 1.",
    ["print"] = "Affiche des valeurs en bas à gauche de l'écran et dans le journal. Pratique pour vérifier ce qui se passe.",
    ["quit"] = "Quitte le jeu.",
    ["if"] = "Exécute du code seulement si la condition est vraie. Comparez avec == ~= < > <= >=.",
    ["for"] = "Répète un nombre de fois donné.",
    ["while"] = "Répète tant que la condition est vraie. Si ça ne s'arrête jamais, le jeu se fige : attention.",
    ["local"] = "Crée une variable. Avec local, elle n'est utilisable que dans ce fichier.",
    ["function"] = "Crée votre propre fonction (commande).",
    ["math.floor"] = "Supprime la partie décimale pour obtenir un entier.",
    ["math.abs"] = "Renvoie la valeur absolue (le nombre sans son signe moins).",
    ["math.min"] = "Renvoie la plus petite / la plus grande valeur. Pratique pour garder les choses à l'écran.",
    ["math.sin"] = "Sert à faire osciller quelque chose.",
    ["tostring"] = "Transforme un nombre en texte / un texte en nombre.",
    ["ipairs"] = "Parcourt les éléments d'une table dans l'ordre.",
    ["table.insert"] = "Ajoute à une table / retire d'une table.",
    ["table.sort"] = "Trie une table. La fonction de comparaison renvoie true seulement si a passe en premier (n’utilisez pas <=).",
    ["table.concat"] = "Joint les textes et nombres d’une table en un seul texte, avec sep entre eux.",
    ["on_click"] = "Appelée quand on clique sur l'objet (appuyer puis relâcher sans bouger). Pratique pour les boutons.",
    ["on_mouse_enter"] = "Appelée quand la souris arrive sur / quitte l'objet.",
    ["on_drag_start"] = "Appelée au début du glisser / à chaque image pendant le glisser. Seulement si draggable = true.",
    ["on_drop"] = "Appelée quand on lâche un objet glissé. other est l'objet en dessous (nil s'il n'y en a pas).",
    ["self.scale"] = "Facteur de taille (1 = normal). Grandit et rétrécit autour du centre.",
    ["self.alpha"] = "Opacité. 0 = invisible, 1 = normal.",
    ["self.z"] = "Ordre d'affichage. Les valeurs plus grandes sont devant et reçoivent la souris en premier.",
    ["self.draggable"] = "Mettez true pour le glisser à la souris. dragging vaut true seulement pendant le glisser.",
    ["self.hovered"] = "true tant que la souris est dessus (seulement pour les objets qui utilisent la souris).",
    ["self.shadow"] = "Ombre, et couleur et épaisseur de bordure (rectangles et images).",
    ["self.outline"] = "Couleur du contour d'un objet texte.",
    ["tween"] = "Change des valeurs en douceur. Les secondes, le mouvement (\"out\", \"back\"...) et la fonction de fin sont facultatifs.",
    ["after"] = "Exécute la fonction une fois après le nombre de secondes donné.",
    ["every"] = "Exécute la fonction en boucle toutes les X secondes. Appelez :stop() sur le résultat pour l'arrêter.",
    ["bounce"] = "Le fait rebondir un peu. Un bon retour visuel pour les clics.",
    ["stop_tweens"] = "Arrête tous les tweens de cet objet.",
    ["is_moving"] = "true pendant qu'un tween le déplace.",
    ["ease"] = "Calcule seulement une courbe de mouvement (t de 0 à 1).",
    ["lerp"] = "Renvoie une valeur entre a et b (a si t vaut 0, b si t vaut 1).",
    ["screen_effect"] = "Applique un effet à tout l'écran : \"crt\" \"pixel\" \"vignette\" \"bloom\" \"wave\" \"rgb\" \"gray\" \"sepia\" \"invert\" \"blur\" \"dither\" \"green4\" \"onebit\" \"vhs\" \"grain\" \"glitch\" \"hurt\" \"night\" \"ink\". \"none\" l'enlève.",
    ["background_effect"] = "Affiche un fond animé : \"swirl\" \"waves\" \"dots\" \"stripes\" \"gradient\" \"stars\" \"fog\" \"grid\" \"checker\". \"none\" l'enlève.",
    ["shake"] = "Fait trembler l'écran. La force (8) et les secondes (0.3) sont facultatives.",
    ["flash"] = "Fait clignoter l'écran de cette couleur un instant.",
    ["fade_out"] = "Assombrit l'écran progressivement / le rallume. On peut passer une fonction pour la fin.",
    ["fade_in"] = "Fait apparaître l'écran depuis le noir. Idéal au début d'une scène.",
    ["float_text"] = "Affiche un texte qui monte et disparaît. Idéal pour afficher des points.",
    ["set_alpha"] = "Règle l'opacité de ce que vous dessinez ensuite (0 à 1). Remettez 1 à la fin.",
    ["arrange_hand"] = "Dispose les cartes en éventail. Les cartes avec selected = true sont un peu relevées.",
    ["arrange_row"] = "Aligne les objets en ligne depuis la gauche.",
    ["arrange_grid"] = "Dispose les objets en grille.",
    ["shuffle"] = "Mélange l'ordre d'une liste (pour battre un paquet).",
    ["pick"] = "Choisit un élément de la liste au hasard.",
    ["remove_from"] = "Retire cet élément de la liste.",
    ["contains"] = "true si l'élément est dans la liste.",
    ["object_at"] = "Renvoie l'objet le plus en avant à cet endroit.",
    ["dragging_object"] = "Renvoie l'objet en cours de glisser (nil s'il n'y en a pas).",
    ["send"] = "Appelle une fonction du script d'un autre objet.",
    ["particles"] = "Fait jaillir des particules à un endroit. Types : \"explosion\" \"sparks\" \"smoke\" \"dust\" \"confetti\" \"hit\" \"magic\" \"fire\" \"bubbles\" \"hearts\". Couleur et nombre facultatifs.",
    ["emitter"] = "Émet des particules en continu depuis un objet. :stop() l'arrête. S'arrête aussi si l'objet est supprimé.",
    ["weather"] = "Fait tomber \"rain\" \"snow\" \"petals\" ou \"leaves\" sur tout l'écran. La 2e valeur est la quantité (1 = normal). \"none\" l'arrête.",
    ["impact"] = "Secousse, arrêt sur image et étincelles d'un coup. Avec plus de power, une onde de choc s'ajoute.",
    ["hit_stop"] = "Fige le jeu pendant ce nombre de secondes pour donner du poids au coup (environ 0.05 à 0.1).",
    ["hit_flash"] = "Fait flasher un objet en blanc (ou dans la couleur donnée) un instant.",
    ["blink"] = "Fait clignoter un objet. Pratique pour l'invincibilité après un coup.",
    ["dissolve"] = "L'objet fond puis est supprimé. Si vous passez une fonction, elle est appelée à la fin au lieu de supprimer.",
    ["shockwave"] = "Une onde de choc en forme de ronds dans l'eau part d'un point. Taille, force et durée réglables.",
    ["darkness"] = "Assombrit l'écran (0 à 1, 0 l'enlève). La 2e valeur est la couleur de l'obscurité. Seuls les endroits avec light ou self.light restent clairs.",
    ["light"] = "Éclaire un point pendant une image. À appeler à chaque fois dans update ou draw. Avec flicker à 1, la lumière vacille.",
    ["self.light"] = "Rayon de lumière. Avec darkness, la zone autour de cet objet reste claire. light_flicker = true la fait vaciller.",
    ["self.trail"] = "true (ou un nombre à garder) laisse une traînée derrière l'objet.",
    ["self.ui"] = "true le dessine au-dessus de darkness et le place devant pour la souris aussi. Pour les scores et boutons.",
  },
  err = {
    fullwidth = { "Des caractères pleine chasse se sont glissés", "Un espace ou un symbole pleine chasse (comme （ ） ＝ ”) se trouve là où il faudrait une commande ou un symbole. Lua ne lit que les caractères normaux (demi-chasse).", "Retapez les espaces ou symboles pleine chasse de cette ligne avec des caractères normaux. L'éditeur de scripts affiche les caractères pleine chasse sur fond rouge." },
    call_nil_global = { "Aucune commande ne s'appelle « {name} »", "Vous avez appelé {name}(...), mais aucune fonction ne porte ce nom. Une faute de frappe ou une différence de majuscules est la cause habituelle.", "Vérifiez l'orthographe. Si c'est votre propre fonction, vérifiez que function {name}() ... end est écrit avant l'endroit où vous l'appelez." },
    call_nil_field = { "Aucune fonction ne s'appelle « {name} »", "Vous avez appelé quelquechose.{name}(...), mais il n'y a pas de fonction {name} dedans.", "Vérifiez l'orthographe, la différence entre . et :, et que l'objet possède vraiment cette fonction." },
    call_nil = { "Vous avez appelé quelque chose de vide (nil)", "Ce que vous avez appelé comme une fonction valait nil (vide).", "Vérifiez l'orthographe du nom appelé et que la fonction existe." },
    call_value = { "Vous avez appelé quelque chose qui n'est pas une fonction", "Vous avez mis ( ) après un nombre, un texte ou autre chose qui n'est pas une fonction.", "Vérifiez qu'une variable et une fonction ne portent pas le même nom." },
    index_nil = { "« {name} » est vide (nil)", "Vous avez essayé de lire dans {name}, comme dans {name}.xxx, mais {name} ne contient rien (nil). Cela arrive souvent quand find ne trouve rien.", "Assurez-vous que {name} a une valeur. Avec find, n'utilisez le résultat que s'il a été trouvé : if {name} then ... end." },
    index_nil_result = { "Vous avez essayé de lire dans nil", "Vous avez écrit quelque chose comme find(\"Nom\").text, mais aucun objet de ce nom n'a été trouvé, donc c'était nil.", "Vérifiez que le nom de l'objet dans la scène correspond exactement à celui de find (majuscules et espaces compris)." },
    find_nil = { "Aucun objet nommé « {name} »", "find(\"{name}\") n'a trouvé aucun objet de ce nom dans la scène actuelle, a renvoyé nil, puis le code a essayé de l'utiliser.", "Vérifiez que le nom dans find correspond exactement à la liste « Objets » à gauche (majuscules, minuscules et espaces). Si l'objet peut disparaître, utilisez-le seulement s'il existe : if obj then ... end." },
    index_value = { "Vous avez essayé de lire dans autre chose qu'une table", "Vous avez utilisé .xxx ou [ ] sur un nombre ou un texte.", "Utilisez print pour afficher le contenu de la variable." },
    arith_nil = { "Vous avez calculé avec une valeur vide (nil)", "Une des valeurs d'une addition ou d'une multiplication valait nil (vide). Cela arrive souvent avec une variable pas encore remplie ou mal orthographiée.", "Mettez d'abord un nombre dans la variable, par exemple dans start() (local speed = 300). Vérifiez aussi l'orthographe." },
    arith_string = { "Vous avez calculé avec du texte", "Vous calculez avec un texte comme \"10\" comme si c'était un nombre.", "Convertissez-le d'abord avec tonumber(\"10\"). Pour assembler du texte, utilisez .. au lieu de +." },
    arith_other = { "Vous avez calculé avec une valeur non calculable", "Vous additionnez (ou autre) avec une table ou avec true / false.", "Vérifiez ce que contiennent les variables du calcul." },
    concat = { "Vous avez essayé d'assembler avec .. quelque chose d'impossible", "Une des valeurs assemblées avec .. valait nil ou était une table.", "Seuls les nombres et les textes peuvent être assemblés. En cas de doute, tostring(valeur) est sûr." },
    compare = { "Vous avez comparé des choses incomparables", "Vous avez utilisé < ou > entre un nombre et nil, ou entre un nombre et un texte.", "Vérifiez que les deux valeurs sont des nombres. Si l'une vaut nil, donnez-lui d'abord un nombre." },
    compare_nil = { "Vous avez comparé une valeur vide (nil)", "Parmi les valeurs comparées ici avec < ou > ({name}), l'une était nil (vide). Cela arrive souvent avec une variable sans valeur ou un nom mal orthographié.", "Donnez-lui un nombre avant de comparer (par exemple self.hp = 3 dans start()). Vérifiez aussi l'orthographe. Afficher les valeurs avec print montre laquelle est nil." },
    length = { "Vous avez utilisé # sur quelque chose sans longueur", "Ce que vous avez mesuré avec # valait nil ou un nombre.", "# fonctionne sur les tables et les textes. Vérifiez qu'il y a une valeur." },
    end_missing_at = { "Il manque un end", "Le function / if / for qui commence à la ligne {name} n'a pas de end pour le fermer.", "Écrivez end à la fin du bloc qui commence à la ligne {name}. Il faut un end pour chaque function, if, for et while." },
    end_missing = { "Il manque un end", "Un function / if / for n'a pas de end pour le fermer.", "Écrivez end à la fin du bloc. Il faut un end pour chaque function, if, for et while. Aligner l'indentation aide à le repérer." },
    end_extra = { "Il y a trop de end", "Un end ne ferme rien.", "Supprimez le end de cette ligne, ou vérifiez s'il manque un if / function plus haut." },
    eof_expected = { "Il y a quelque chose en trop", "Quelque chose est écrit là où le script devrait déjà être fini. En général, il y a trop de end.", "Vérifiez les end et les symboles autour de cette ligne." },
    op_assign = { "Lua n'a pas de {name}", "« {name} » vient d'autres langages et ne marche pas en Lua.", "Au lieu de x {name} 1, écrivez x = x + 1 (pareil pour - * /)." },
    op_incr = { "Lua n'a pas de ++", "Ajouter 1 avec « ++ » ne marche pas en Lua.", "Écrivez x = x + 1 au lieu de x++." },
    op_neq = { "« Différent » s'écrit ~=", "« != » vient d'autres langages et ne marche pas en Lua.", "Remplacez if a != b then par if a ~= b then." },
    op_eq3 = { "« Égal » s'écrit ==", "« === » vient d'autres langages et ne marche pas en Lua.", "Remplacez if a === b then par if a == b then." },
    op_ternary = { "Lua n'a pas de ? :", "« condition ? A : B » vient d'autres langages et ne marche pas en Lua.", "Écrivez x = condition and A or B (ex. x = hp > 0 and \"OK\" or \"NON\"). Si A peut être nil ou false, utilisez if … then … else … end." },
    trailing_comma = { "Il y a une virgule en trop avant )", "Une virgule suit la dernière valeur, comme dans f(a, b,). Entre les parenthèses de Lua, la dernière valeur ne peut pas avoir de virgule.", "Supprimez la dernière virgule : f(a, b). Dans une table { }, une dernière virgule est permise." },
    op_brace = { "Lua n'utilise pas { } pour les blocs", "D'autres langages entourent les blocs de { }, mais Lua utilise « then ... end », « do ... end » et « function ... end ». { } sert seulement à créer des tables.", "Remplacez function update(dt) { ... } par function update(dt) ... end, et if a then { ... } par if a then ... end." },
    else_if = { "else if s'écrit en un seul mot : elseif", "En séparant else if en deux mots, on commence un nouveau if dans le else, et il manque un end.", "Remplacez else if par elseif (sans espace)." },
    op_and = { "« Et » s'écrit and", "« && » vient d'autres langages et ne marche pas en Lua.", "Remplacez if a && b then par if a and b then." },
    op_or = { "« Ou » s'écrit or", "« || » vient d'autres langages et ne marche pas en Lua.", "Remplacez if a || b then par if a or b then." },
    op_not = { "« Non » s'écrit not", "« ! » vient d'autres langages et ne marche pas en Lua.", "Remplacez if !a then par if not a then." },
    index_key_nil = { "La clé du tableau est nil", "Dans tableau[clé] = valeur, la clé est nil (rien).", "Vérifiez que la variable utilisée comme clé a une valeur. Une faute de frappe dans son nom donne aussi nil." },
    index_nan = { "La clé de la table est NaN (pas un nombre)", "Dans table[clé] = valeur, la clé est NaN, issue d’un calcul comme 0/0. NaN ne peut pas servir de clé.", "Vérifiez l’expression qui calcule la clé. Cherchez une division par 0, par exemple par une largeur ou une taille encore à 0 (ex. size dans grid[math.floor(x / size)])." },
    div_zero = { "Division par 0", "Vous avez essayé de diviser par 0 avec // ou %. C'est impossible.", "Avant de diviser, vérifiez avec if que le nombre n'est pas 0." },
    then_eq = { "Utilisez == pour comparer", "Vous avez utilisé = dans un if. = veut dire « ranger dans », == veut dire « comparer ».", "Remplacez if a = 1 then par if a == 1 then." },
    then_missing = { "Il manque un then", "if et elseif ont besoin de then après la condition.", "Vérifiez que c'est de la forme if condition then ... end." },
    do_missing = { "Il manque un do", "for et while ont besoin de do après eux.", "Vérifiez que c'est de la forme for i = 1, 10 do ... end." },
    unfinished_string = { "Un texte n'est pas fermé", "Un texte qui commence par \" n'est pas fermé avant la fin de la ligne.", "Mettez \" à la fin du texte. Vérifiez aussi que ce n'est pas un ” pleine chasse." },
    paren_missing = { "Il manque un )", "Une parenthèse ouverte avec ( n'est pas fermée.", "Vérifiez qu'il y a autant de ( que de )." },
    brace_missing = { "Il manque un }", "Une table commencée par { n'est pas fermée.", "Vérifiez qu'il y a autant de { que de }. Séparez les éléments à l'intérieur par des ,." },
    eq_expected = { "Quelque chose est mal écrit", "Autre chose apparaît là où un = devrait suivre un nom. Une commande mal orthographiée ou des ( ) oubliées en sont la cause habituelle.", "Vérifiez l'orthographe de la commande sur cette ligne et qu'elle a ses ( )." },
    func_args = { "Il manque les ( ) d'un appel de fonction", "Un appel de fonction n'a pas de ( ).", "Mettez ( ) après le nom. Exemple : jump() au lieu de self:jump" },
    name_expected = { "Un nom est attendu ici", "local et function doivent être suivis d'un nom. Un nom ne peut pas commencer par un chiffre ni contenir de symboles.", "Commencez les noms par une lettre ou _ (ex. speed, enemy_count)." },
    malformed_number = { "Un nombre est mal écrit", "Il ne peut pas être lu comme un nombre, par exemple parce que des chiffres et des lettres sont collés.", "Écrivez les nombres comme 1.5 ou 100. Un nom ne peut pas commencer par un chiffre." },
    unexpected_symbol = { "Quelque chose est écrit bizarrement", "Un symbole ou un mot apparaît là où il ne devrait pas.", "Vérifiez les parenthèses et les symboles de cette ligne et de la précédente. Cherchez aussi des caractères pleine chasse." },
    elif = { "Lua n'a pas de elif", "Le elif de Python s'écrit elseif en Lua (un seul mot, sans espace entre else et if).", "Remplacez elif par elseif. Exemple : if a then ... elseif b then ... end" },
    slash_comment = { "Les commentaires // ne marchent pas en Lua", "En Lua, // est la division entière (on divise et on enlève les décimales). Les mots après // ont donc été lus comme une variable, ce qui a causé l'erreur.", "Les commentaires Lua commencent par --. Exemple : x = 1 -- explication" },
    square_list = { "Les listes se font avec { }, pas [ ]", "Écrire [1, 2, 3] est une liste d'autres langages. En Lua, les tables se font avec { }.", "Écrivez-la avec { } comme { 1, 2, 3 }. Pour lire une valeur, utilisez [ ] comme list[1] (on compte à partir de 1)." },
    return_last = { "Quelque chose est écrit après return", "En Lua, return doit être la dernière chose de son bloc (une fonction ou un if). Quelque chose suit le return, donc Lua attendait un end à cet endroit.", "Déplacez return à la dernière ligne, ou entourez-le d'un if pour sortir plus tôt : if condition then return end" },
    stack_overflow = { "Une fonction s'appelle elle-même sans fin", "Une fonction s'est appelée elle-même encore et encore sans jamais s'arrêter.", "Vérifiez si la fonction s'appelle elle-même et qu'une condition l'arrête." },
    bad_escape = { "Un \\ dans le texte est mal utilisé", "Dans \"...\", \\ commence un code spécial comme \\n (retour à la ligne). En écrivant \"C:\\Users\", Lua s'arrête sur un code qu'il ne connaît pas.", "Écrivez-en deux (\\\\) ou utilisez / (par exemple \"images/player.png\")." },
    unfinished_long = { "Un [[ ou --[[ n'est pas fermé", "Un long texte commencé par [[, ou un long commentaire commencé par --[[, n'a pas de ]] de fin.", "Ajoutez le ]] qui correspond au [[ qui commence à la ligne indiquée." },
    break_outside = { "break est en dehors d'une boucle", "break sort plus tôt d'une boucle for ou while, mais ici il n'est pas dans une boucle.", "Pour quitter une fonction plus tôt, utilisez return. Pour sortir d'une boucle, mettez break dans for ... end." },
    no_int = { "Un nombre décimal a été donné là où il faut un entier", "Une valeur comme 1.5 est utilisée là où il faut un nombre entier, comme un nombre de fois ou une position.", "Arrondissez-la vers le bas avec math.floor(valeur), ou changez le calcul pour obtenir un entier." },
    too_many_locals = { "Trop de variables local", "Une fonction (ou le niveau extérieur d'un fichier) peut avoir au plus 200 local.", "Regroupez les valeurs liées dans une table (par exemple local enemy = { x = 0, y = 0, hp = 3 }) et découpez le code long en fonctions." },
    const_assign = { "Tentative de modifier la constante \"{name}\"", "Une local marquée <const> ne peut pas être modifiée ensuite.", "Retirez <const> si vous voulez changer la valeur." },
    concat_list = { "table.concat a reçu un {name}", "table.concat ne peut joindre que du texte et des nombres. Les tables, nil et true/false ne peuvent pas être joints.", "Vérifiez le contenu avant. Pour une liste d’objets, faites une table contenant seulement les noms et passez-la (ex. names[#names+1] = o.name)." },
    sort_order = { "La fonction de comparaison de table.sort est incorrecte", "La fonction doit renvoyer true seulement si a doit passer avant b. Utiliser <= ou >=, ou renvoyer toujours true, rend l’ordre impossible et donne cette erreur.", "Comparez avec < ou >, comme function(a, b) return a.score > b.score end (les valeurs égales renvoient false)." },
    insert_args = { "Mauvais nombre de valeurs pour table.insert", "table.insert accepte seulement (table, valeur) ou (table, position, valeur). Passer deux valeurs ou plus d’un coup, ou seulement la table, donne cette erreur.", "Insérez une valeur à la fois (ex. table.insert(list, a) table.insert(list, b)). Pour garder x et y ensemble, regroupez-les : table.insert(list, { x = 1, y = 2 })." },
    pos_bounds = { "La position pour {name} est hors de la table", "Pour table.insert la position va de 1 à longueur+1, et pour table.remove de 1 à longueur. Un nombre plus grand ou 0 donne cette erreur.", "Pour ajouter à la fin, ne mettez pas de position : table.insert(list, v). Vérifiez la longueur avec #list avant de supprimer." },
    bad_arg_nil = { "Il manque une valeur à « {name} »", "La valeur n° {arg} passée à {name}(...) vaut nil (rien dedans pour l'instant) ou manque. En général, le nom d'une variable est mal écrit, ou la variable est utilisée avant de recevoir une valeur.", "Regardez comment écrire {name} dans la Liste des commandes et passez toutes les valeurs nécessaires." },
    bad_arg = { "« {name} » a reçu une valeur du mauvais type", "{name}(...) a reçu une valeur du mauvais type, par exemple un texte à la place d'un nombre.", "Regardez comment écrire {name} dans la Liste des commandes." },
    bad_arg_range = { "Une valeur passée à « {name} » est hors limites", "La valeur n° {arg} passée à {name}(...) est du bon type (un nombre, par exemple), mais elle sort de la plage utilisable (nombre négatif ou trop grand).", "Vérifiez sa valeur avec print et gardez-la dans la plage utilisable." },
    for_number = { "Les nombres du for sont incorrects", "Dans for i = a, b do, a ou b n'est pas un nombre (par exemple nil).", "Vérifiez que les valeurs utilisées dans for sont des nombres." },
    for_syntax = { "Ce for est mal écrit", "Le for de Lua ne s'écrit pas comme for i = 1 to 10, for (i = 0; i < 10; i++), 1..10 ou for i in 10 dans d'autres langages.", "Pour compter, écrivez for i = 1, 10 do … end (début, fin avec une virgule). Pour parcourir une table, écrivez for i, v in ipairs(list) do … end." },
    for_table = { "Une table a été mise directement après in", "Dans for _, o in find_all(\"Coin\") do, la table (le résultat de find_all ou find_group, etc.) est juste après in, et Lua ne peut pas prendre ses éléments un par un.", "Entourez-la de ipairs( ) : for _, o in ipairs(find_all(\"Coin\")) do. Ajoutez toujours ipairs pour parcourir les éléments d'une table." },
    for_nil = { "La table après in vaut nil", "Dans for _, v in ipairs(list) do (ou pairs), list ne contient encore rien (nil). En général, la table n'a jamais été créée ou le nom de la variable est mal écrit.", "Créez la table avant de l'utiliser : local list = {} . Si vous utilisez le résultat de find_all(\"Nom\"), vérifiez aussi l'orthographe du nom." },
    local_fn_self = { "Une fonction locale ne peut pas s'appeler elle-même", "Quand on écrit local {name} = function() ... end, le nom {name} n'existe qu'après le end. Appeler {name}() dans la fonction appelle donc un {name} encore vide (nil).", "Écrivez plutôt local function {name}() ... end . La fonction peut alors appeler {name} depuis l'intérieur." },
    for_count = { "Une table a été utilisée comme nombre du for", "Dans for i = 1, b do, b est une table (comme le résultat de find_all) au lieu d'un nombre.", "Utilisez # pour avoir le nombre d'éléments : for i = 1, #list do. Pour parcourir les éléments, for _, o in ipairs(list) do est plus simple." },
    plus_string = { "+ a été utilisé avec du texte", "En Lua, + additionne seulement des nombres. On ne peut pas joindre du texte et un nombre avec +, comme dans \"Score : \" + score.", "Utilisez .. pour joindre du texte : \"Score : \" .. score. Si vous vouliez additionner des nombres, vérifiez qu'aucun texte ne s'est glissé (tonumber convertit le texte en nombre)." },
    random_empty = { "L'intervalle de random est inversé", "Dans random(a, b), a est plus grand que b (ex. random(10, 1)) : il n'y a aucun nombre à choisir.", "Mettez le plus petit nombre en premier : random(1, 10). Avec des variables, vérifiez que a ne dépasse pas b." },
    method_global = { "{name} ne s'appelle pas avec :", "Vous avez écrit obj:{name}(...), mais {name} est une commande normale, pas une fonction de l'objet.", "Passez l'objet en premier : {name}(obj) au lieu de obj:{name}()." },
    endless_loop = { "Cette boucle ne se termine jamais", "Une boucle while ou repeat a tourné pendant 5 secondes, le jeu a donc été arrêté (sinon la fenêtre se figerait).", "Vérifiez que la variable de la condition change dans la boucle (par exemple x = x + 1 dans while x < 10 do). Pour un mouvement qui avance un peu à chaque image, écrivez-le dans update(dt) plutôt que dans une boucle." },
    user_error = { "Votre script s'est arrêté avec error", "", "Un error(\"...\") (ou assert) écrit dans votre script a été appelé. Le texte ci-dessus est le message que vous avez écrit. Si vous ne vouliez pas vous arrêter ici, vérifiez la condition et les valeurs juste avant cette ligne." },
    engine = { "Une commande du jeu a signalé un problème", "", "Lisez le message et vérifiez le nom du fichier ou la valeur. Écrivez les chemins des images et des sons depuis le dossier du projet (ex. images/player.png)." },
  },
