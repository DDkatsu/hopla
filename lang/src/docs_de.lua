  help = {
    start = [==[
# Willkommen bei Hopla
Hopla ist eine Spiel-Engine, mit der 2D-Spiele leicht gelingen. Setze Bilder und Formen in eine Szene, lass sie mit ein paar Zeilen Skript laufen, und schon hast du ein spielbares Spiel.
# Ein Spiel in 5 Minuten
- Gib in der Projektliste einen Namen ein und klicke auf "Erstellen". Du bekommst ein Beispiel mit einem Spieler und einer Münze.
- Klicke oben auf "▶ Spiel starten" (F5), um zu spielen. Bewege den Spieler mit den Pfeiltasten und sammle die Münze ein.
- Wähle links unter "Objekte" den Spieler aus und klicke rechts im Inspektor auf "Öffnen", um sein Skript zu sehen.
- Ändere speed = 300 in 600 und speichere (Strg+S). Das laufende Spiel wird sofort schneller.
! Ein laufendes Spiel startet jedes Mal neu, wenn du ein Skript speicherst. Ein bisschen ändern, speichern, schauen, wie es sich bewegt. Das ist der ganze Trick.
# Was du als Nächstes probieren kannst
- Mit "＋Rechteck", "＋Kreis" und "＋Text" mehr Objekte hinzufügen
- Bilder (png / jpg) ins Fenster ziehen, um sie zu importieren, und sie unten aus "Medien" platzieren
- Einem Objekt ein neues Skript geben und seine Bewegung in update(dt) schreiben
- Befehle in der "Befehlsliste" nachschlagen. Die Beispiele kannst du kopieren und direkt verwenden
- Drücke „Beispiele spielen" auf dem Startbildschirm, um 8 mit Hopla gemachte Spiele zu spielen und ihre Skripte zu lesen
- Mach ein ganzes Spiel von Anfang bis Ende: das Tutorial „Make your first game" (docs/TUTORIAL.en.md). Die fertige Version ist sample-code/coin-catch
]==],
    screen = [==[
# Der Editor
## Obere Leiste
- Speichern, Rückgängig, Wiederholen: Änderungen werden auch automatisch gespeichert
- ▶ Spiel starten (F5): speichert und startet dann das Spiel
- Exportieren: erstellt eine Version, die du weitergeben kannst (eine exe plus Medien)
- Optionen: Sprache, Oberflächengröße, Textgröße und mehr
- Hilfe (F1): dieses Fenster
## Links: Szenen und Objekte
- Eine Szene ist ein "Ort" in deinem Spiel (Titelbild, Level 1, ...). Das Spiel beginnt mit der Szene, die mit ★ markiert ist
- Objekte sind die Dinge in einer Szene (Rechtecke, Kreise, Texte, Bilder). Was weiter oben in der Liste steht, wird weiter vorne gezeichnet
## Mitte: die Szenenansicht
- Klicken zum Auswählen, ziehen zum Verschieben, die kleinen Quadrate an den Ecken ziehen zum Ändern der Größe
- Das Mausrad zoomt. Ziehen mit der rechten Maustaste (oder Leertaste + ziehen) verschiebt die Ansicht
- Der cyanfarbene Rahmen zeigt, was auf dem Spielbildschirm zu sehen ist
## Rechts: der Inspektor
- Ändere Name, Position, Größe, Farbe usw. des ausgewählten Objekts. Zahlenfelder kannst du auch nach links und rechts ziehen
- Ist nichts ausgewählt, zeigt er die Projekteinstellungen wie Spieltitel und Bildschirmgröße
## Unten: Medien
- Die Liste deiner Bilder, Sounds und Skripte. Zieh Dateien ins Fenster, um sie zu importieren
]==],
    script = [==[
# Was ist ein Skript?
Ein Skript ist ein kleines Programm, das beschreibt, wie sich ein Objekt bewegt. Hopla verwendet die Sprache Lua. Wenn du einem Objekt ein Skript gibst, ist self im Skript dieses Objekt.
# Die drei Funktionen
> function start()
>   -- läuft einmal, wenn die Szene beginnt
> end
>
> function update(dt)
>   -- läuft in jedem Frame (etwa 60-mal pro Sekunde). dt = Sekunden seit dem letzten Frame
>   self.x = self.x + 100 * dt   -- jede Sekunde 100 nach rechts
> end
>
> function draw()
>   -- läuft in jedem Frame beim Zeichnen (optional)
> end
# Variablen
Eine Variable ist eine Kiste, in der ein Wert liegt. Mit local ist sie nur in diesem Skript nutzbar.
> local speed = 300
> local name = "Hop"
> local alive = true
# Wenn ... dann (if)
> if key("right") then
>   self.x = self.x + speed * dt
> elseif key("left") then
>   self.x = self.x - speed * dt
> else
>   -- keine der beiden Tasten gedrückt
> end
! Zum Vergleichen nimmst du == (zwei Gleichheitszeichen). Ein einzelnes = heißt "hineinlegen", deshalb gibt es in einem if einen Fehler.
# Wiederholen (for)
> for i = 1, 5 do
>   spawn("Star", i * 100, 50)
> end
# Eine Funktion schreiben
> local function jump()
>   self.vy = -500
> end
# Tabellen (Listen)
> local items = { "Schlüssel", "Karte" }
> table.insert(items, "Münze")
> print(#items)   -- 3
# Andere Objekte verwenden
> local coin = find("Münze")
> if coin and hit(self, coin) then
>   remove(coin)
> end
! Findet find nichts, gibt es nil zurück. Wenn du vorher prüfst wie in if coin and ..., vermeidest du Fehler.
]==],
    motion = [==[
# Sanfte Bewegung (tween)
Mit tween änderst du einen Wert "in wie vielen Sekunden und mit welcher Bewegung". Position, Größe, Drehung, Deckkraft: Jede Zahl kann sich bewegen.
> tween(self, { x = 500, y = 200 }, 0.5)   -- in 0,5 Sekunden nach (500, 200)
> tween(self, { scale = 1.5, rotation = 90 }, 0.3, "back")
> tween(self, { alpha = 0 }, 1, "in", function()
>   remove(self)   -- entfernen, wenn es verblasst ist
> end)
! Bewegungsarten: "linear" (gleichmäßig) "in" (wird schneller) "out" (wird langsamer, die übliche) "inout" "back" (schießt etwas über) "elastic" (federnd) "bounce" (hüpfend)
## Etwas später ausführen
> after(1, function() print("1 Sekunde vorbei") end)
> every(0.5, function() spawn("Star", random(0, 800), 0) end)
## Werte für das Aussehen
- self.scale: Größenfaktor (1 ist normal). Wächst aus der Mitte
- self.alpha: Deckkraft (0 unsichtbar, 1 normal)
- self.z: Zeichenreihenfolge. Größere Werte liegen vorne
- self.shadow = true für Schatten, self.border = "black" für einen Rand (Rechtecke und Bilder)
- Bei Text gibt self.outline = "black" einen Umriss
# Bildschirmeffekte
## Effekte auf dem ganzen Bildschirm
> screen_effect("crt")        -- Röhrenfernseher-Look
> screen_effect("pixel", 2)   -- der zweite Wert ist die Stärke
> screen_effect("none")       -- ausschalten
! Verfügbar: "crt" "pixel" "vignette" (dunkle Ränder) "bloom" (helles leuchtet) "wave" (wabernd) "rgb" (Farbversatz) "gray" (schwarz-weiß) "sepia" "invert" (Farben umkehren) "blur" (unscharf) "dither" (gerastert, weniger Farben) "green4" (vier Grüntöne) "onebit" (zwei Farben) "vhs" (Videokassette) "grain" (Filmkorn) "glitch" (Bildstörung) "hurt" (rot bei Schaden) "night" (Nacht) "ink" (Umrisslinien)
## Bewegte Hintergründe
> background_effect("swirl", "#1B7A93", "#0B2F45", 0.6)
! Verfügbar: "swirl" "waves" "dots" "stripes" "gradient" "stars" (ziehender Sternenhimmel) "fog" (Nebel) "grid" (Gitter bis zum Horizont) "checker" (Schachbrett). Du wählst zwei Farben und die Geschwindigkeit
## Gutes Spielgefühl
> shake(10, 0.3)                  -- Bildschirm wackeln lassen (Stärke, Sekunden)
> flash("white", 0.2)             -- kurz aufblitzen
> float_text("+10", self.x, self.y, "yellow")   -- Text, der nach oben schwebt
> bounce(self)                    -- kurz aufspringen
> fade_out(0.5, function() change_scene("stage2") end)
## Eigene Shader schreiben (für Fortgeschrittene)
Lege im Projekt einen Ordner shaders an, lege eine .fs-Datei hinein und nutze sie mit screen_effect("shaders/my.fs"). Eine Funktion namens effect reicht.
> vec4 effect(vec4 color, vec2 uv) {
>   return vec4(1.0 - color.rgb, color.a);   // Farben umkehren
> }
! Verfügbare Werte: time (Sekunden) resolution (Bildschirmgröße) strength (Stärke). Bei background_effect auch color1 und color2
]==],
    cards = [==[
# Ein Kartenspiel bauen
Hopla hat, was Kartenspiele oft brauchen: eine Hand auslegen, per Klick auswählen, per Ziehen bewegen und einen Stapel mischen. Öffne auch das Beispiel card-demo.
## Mit der Maus berühren
Schreib diese Funktionen in ein Skript, dann werden sie aufgerufen, wenn das Objekt mit der Maus berührt wird.
> function on_click()          -- angeklickt (drücken und loslassen, ohne zu bewegen)
>   self.selected = not self.selected
> end
>
> function on_mouse_enter()    -- Maus kommt darauf
>   tween(self, { scale = 1.1 }, 0.1)
> end
>
> function on_mouse_exit()     -- Maus geht weg
>   tween(self, { scale = 1 }, 0.1)
> end
Wenn sich Objekte überlappen, reagiert nur das vorderste (das mit dem größten z).
## Ziehen
Hake im Inspektor "Mit der Maus ziehbar" an oder setze self.draggable = true.
> function on_drop(other)      -- abgelegt. other ist das Objekt darunter (nil, wenn keins)
>   if other and other.name == "Slot" then
>     tween(self, { x = other.x, y = other.y }, 0.2)
>   end
> end
## Eine Hand auslegen
> arrange_hand(hand, width() / 2, 500, 90, 4)
Gib die Mitte x, y, den Abstand der Karten und die Neigung an, und die Karten werden sanft als Fächer ausgelegt. Karten mit selected = true werden etwas angehoben. Für eine Reihe gibt es arrange_row, für ein Raster arrange_grid.
## Einen Stapel bauen
> local deck = {}
> for n = 1, 10 do table.insert(deck, n) end
> shuffle(deck)                    -- gut mischen
> local top = table.remove(deck)   -- eine Karte ziehen
> local card = spawn("Card", 0, 0) -- die Vorlagekarte kopieren
> card.number = top
! Lege eine Vorlagekarte in die Szene, nimm den Haken bei "Sichtbar" weg und erzeuge weitere mit spawn
## Ein anderes Objekt um etwas bitten
> send("Dealer", "play")   -- ruft play() im Skript von Dealer auf
Nützlich, wenn das Skript einer Karte dem Skript Bescheid geben muss, das das Spiel steuert.
]==],
    genre = [==[
# Effekte nach Genre
Hier sind Effekte, die Spiele vieler Genres oft nutzen. Schon durch Kombinieren bekommt dein Spiel das passende Gefühl. Im Beispiel fx-demo wechselst du mit den Tasten 1 bis 5.
## Partikel
> particles(self.x, self.y, "explosion")    -- Explosion
> particles(x, y, "confetti")               -- Konfetti
> particles(x, y, "magic", "#7FD8FF", 40)   -- Farbe und Anzahl wählbar
! Arten: "explosion" "sparks" (Funken) "smoke" (Rauch) "dust" (Staub) "confetti" "hit" (Treffer) "magic" (Glitzer) "fire" (Feuer) "bubbles" (Blasen) "hearts" (Herzen)
Für einen ständigen Strom nimmst du emitter.
> local fire = emitter(self, "fire", 30)   -- 30 pro Sekunde
> fire:stop()                              -- anhalten
## Action: Treffer, die sich wuchtig anfühlen
> impact(x, y)           -- Wackeln + Hitstop + Funken auf einmal
> hit_flash(enemy)       -- Gegner kurz weiß aufblitzen lassen
> hit_stop(0.08)         -- das Spiel einen Sekundenbruchteil anhalten
> blink(self, 1)         -- 1 Sekunde blinken (unverwundbar nach Treffer)
> dissolve(enemy, 0.8)   -- schmilzt weg und verschwindet
> shockwave(x, y, 300)   -- Schockwelle wie Wellen im Wasser
## Shooter
> background_effect("stars", "white", "#05060F", 2)   -- ziehender Sternenhimmel
> self.trail = true                                    -- Nachbild hinterlassen
> screen_effect("bloom")                               -- helle Schüsse leuchten
## Horror und Erkunden
> darkness(0.9)              -- Bildschirm abdunkeln (0 schaltet es aus)
> self.light = 200           -- nur um dieses Objekt herum ist es hell
> self.light_flicker = true  -- flackert wie eine Flamme
> light(x, y, 150)           -- eine Stelle beleuchten (jedes Mal in update oder draw aufrufen)
> screen_effect("grain")     -- Filmkorn
! Den Lichtradius kannst du auch im Inspektor setzen. Hake bei Punkten und Knöpfen "Als UI ganz vorne" an, damit sie nicht dunkel werden
## RPG und gemütliche Spiele
> weather("snow")           -- Schnee. "rain" (Regen) "petals" (Blüten) "leaves" (Laub), "none" stoppt es
> screen_effect("night")    -- nächtliches Blau
> screen_effect("sepia")    -- für Erinnerungsszenen
> background_effect("fog")  -- Nebel
## Retro
> screen_effect("dither")   -- weniger Farben, gerastert
> screen_effect("green4")   -- vier Grüntöne wie ein alter Handheld
> screen_effect("onebit")   -- zwei Farben
> screen_effect("vhs")      -- Videokassetten-Look
> background_effect("grid", "#FF4FD8", "#2A0A4A")   -- 80er-Gitter bis zum Horizont
! Es gibt immer nur einen Bildschirmeffekt. screen_effect ersetzt den vorherigen
]==],
    game = [==[
# Grundgerüst für Action und RPG
Vier Werkzeuge, um ein ganzes Actionspiel oder RPG fertigzustellen. Das Beispiel platformer nutzt alle.
## Kachelkarte (tilemap)
Jedes Zeichen ist eine Kachel. Schreibe die Karte ins Skript oder in eine Textdatei (z. B. maps/stage1.txt).
> local map = tilemap{
>   tile = 32,                                -- Kachelgröße
>   file = "maps/stage1.txt",                 -- oder map = { "....", "####" }
>   tiles = {
>     ["#"] = "images/ground.png",            -- Bild
>     ["="] = "#8B5A2B",                      -- Farbe
>     ["%"] = { image = "images/tiles.png", frame = 2, frame_w = 16, frame_h = 16 },
>   },
>   solid = "#=%",                            -- Zeichen, gegen die man stößt
> }
! map:replace("o", ".") macht aus Markierungen in der Karte eine Liste von Orten. Praktisch für Münzen oder Gegner.
## Bewegen mit Kollision (move)
move hält an festen Kacheln und an Objekten mit solid = true an.
> vy = vy + 2000 * dt                       -- Schwerkraft
> local hx, hy = move(self, vx * dt, vy * dt)
> if hy then vy = 0 end
> if self.on_ground and key_pressed("space") then vy = -800 end
! self.on_ground zeigt, dass das Objekt auf dem Boden steht. Damit prüfst du, ob es springen kann.
## Einzelbild-Animation
Zeige mehrere Bilder nacheinander, oder teile ein Bild in gleich große Einzelbilder.
> animate(self, { "images/walk1.png", "images/walk2.png" }, 8)
> self.frame_w, self.frame_h = 16, 16       -- Größe eines Einzelbilds
> animate(self, { 1, 2, 3, 4 }, 10)         -- 1, 2, 3... von oben links
! Du kannst es in update jedes Mal aufrufen. Dieselbe Animation fängt nicht neu an.
## Kamera
> camera_follow(self, 0.85)                 -- folgen (0 = sofort, nahe 1 = weicher)
> camera_limit(map)                         -- nichts außerhalb der Karte zeigen
> camera.zoom = 2                           -- doppelt so groß
Objekte mit ui = true und alles, was in draw_ui gezeichnet wird, bleiben unabhängig von der Kamera auf dem Bildschirm. Für Punkte und Knöpfe.
## Speichern
Gespeichertes bleibt nach dem Schließen erhalten. Es liegt in "Dokumente/Hopla/saves/<Spielname>.lua".
> local best = load_save("best", 0)         -- 0, wenn nichts gespeichert ist
> if score > best then save("best", score) end
> delete_save()                             -- alles löschen
! Speichern kann man Zahlen, Text, true/false und Tabellen.
## Sprachen (in anderen Sprachen spielen)
Lege lang/en.lua (usw.) im Spielordner an und schreibe „Original = Übersetzung“. Setze Text in tr.
> -- lang/en.lua
> return { ["はじめる"] = "Start", ["スコア {1}"] = "Score {1}" }
> text(tr("はじめる"), 100, 100, 32)
> text(tr("スコア {1}", score), 10, 10, 24)   -- score kommt in {1}
> if language_button(20, 20) then return end  -- Klick: nächste Sprache
! Das Spiel startet in der Systemsprache, sonst Englisch, sonst in der Originalsprache. Die Wahl wird gespeichert. Textobjekte werden ohne tr übersetzt.
]==],
    physics = [==[
# 2D-Physik
Fallen, Zusammenstoßen, Abprallen, Rollen und Stapeln berechnet die Engine für dich. Das Beispiel physics nutzt alles davon.
## So geht's
Gib einem Objekt einfach ein body. Du kannst es auch im Inspektor unter „Physik“ auswählen.
- body = "dynamic" : bewegt sich. Fällt durch die Schwerkraft, prallt ab oder rollt bei Stößen (Kisten, Bälle, die Spielfigur)
- body = "static" : bewegt sich nie. Für Böden, Wände und Plattformen
- body = "kinematic" : du bewegst x, y per Skript. Nimmt mit, was darauf steht (bewegte Plattformen, Aufzüge)
> { name = "Ball", type = "circle", x = 300, y = 0, w = 40, h = 40, body = "dynamic", bounce = 0.7 }
! Kreise (type = "circle") stoßen als Kreis zusammen, alles andere als Kiste. Mit shape = "circle" wird auch ein Bild rund.
! Die solid-Felder einer Tilemap werden automatisch zu festen Wänden.
## Eigenschaften
- bounce : Abprall (0 bis 1)
- friction : Haftung (0 ist Eis, normal 0.6)
- density : Gewicht (normal 1)
- fixed_rotation = true : dreht sich nie (gut für die Spielfigur)
- gravity_scale : wie stark die Schwerkraft wirkt (0 schwebt, -1 fällt nach oben)
- bullet = true : sehr schnelles Geschoss (fliegt nicht durch dünne Wände)
- sensor = true : geht durch alles hindurch, meldet aber Berührungen (Ziele, Stacheln, Items)
- damping : Luftwiderstand
## Schieben und bewegen
> push(self, 0, -600)        -- ein kurzer Stoß nach oben (Sprung)
> force(self, 1500, 0)       -- schiebt, solange du es jedes Bild aufrufst (Rakete, Wind)
> set_velocity(self, 300, nil)  -- Tempo festlegen (nil lässt die Achse gleich)
> local vx, vy = get_velocity(self)
> set_spin(self, 360)        -- drehen (Grad pro Sekunde)
> explode(x, y, 200, 12)     -- alles in der Nähe wegschleudern
! Wenn du x, y direkt änderst, springt das Objekt dorthin (das Tempo bleibt).
! self.on_ground sagt dir, ob etwas seine Füße berührt.
## Bei einem Zusammenstoß
> function on_hit(other, info)
>   if other.name == "Enemy" then hp = hp - 1 end
>   if info.speed > 300 then sound("sounds/hit.wav") end
> end
! on_hit gehört ins Skript des Objekts. other ist das getroffene Objekt (bei Tilemaps die Karte), info.speed das Aufpralltempo. In main.lua kannst du on_hit(a, b, info) schreiben.
## Verbinden
> hinge(self, nil, cx, cy, 90, 5000)    -- am Bildschirm festpinnen und mit Motor drehen
> hinge(wheel, car, wheel.x + 20, wheel.y + 20)  -- ein Rad an ein Auto
> rope(self, { x = 640, y = 40 })       -- an einem Punkt aufhängen (Pendel)
> rope(a, b, 80)  /  rope(a, b, nil, 4)  -- Seil / Feder
! hinge und rope geben eine Verbindung zurück. unjoin(Verbindung) löst sie.
## Nachsehen
> local o, hx, hy = physics_ray(x1, y1, x2, y2)  -- das Erste auf einer Linie
> local o = physics_at(mouse_world())            -- was an einem Punkt liegt
> physics_gravity(0, 0)                          -- Schwerelosigkeit (normal 0, 980)
! Als Richtwert gilt 50 Pixel = 1 Meter. Sehr kleine (unter 5 Pixel) oder riesige Dinge verhalten sich oft seltsam.
]==],
    three = [==[
# 3D und Ich-Perspektive
Baue Spiele, in denen man eine 3D-Welt mit eigenen Augen sieht, etwa Rennen, Shooter oder Flugspiele. Die Beispiele race3d, fps3d und flight3d nutzen alles davon.
## In 3D zeichnen
In draw ist alles zwischen begin_3d und end_3d die 3D-Welt. y zeigt nach oben und 1 ist etwa ein Meter. x, y, z einer Form ist ihre Mitte.
> function draw()
>   begin_3d{ x = px, y = 1.6, z = pz, yaw = yaw, pitch = pitch,
>             sky = { "#4A90D9", "#D8ECF7", "#6E9E54" }, fog = { "#D8ECF7", 40, 300 } }
>   plane(0, 0, 0, 200, 200, "#6EAA4E", "#66A048", 10)
>   cube(0, 1, -10, 2, 2, 2, "#0092B8")
>   sphere(4, 1, -12, 1, "red")
>   billboard("images/enemy.png", -4, 1, -12, 2)
>   end_3d()
> end
! Die Kamera stellst du mit yaw (links/rechts; 0 schaut nach vorn, mehr dreht nach rechts), pitch (oben/unten) und roll (Neigung) ein. Du kannst auch look_x, look_y, look_z für einen Zielpunkt angeben.
! sky sind die Himmelsfarben {oben, Horizont, Boden}; fog ist {Farbe, Anfang, Ende}. Verschwindet Fernes im Nebel, wirkt die Welt groß und bleibt schnell.
## Formen
- cube(x, y, z, w, h, d, color, yaw) / cube_line(...)
- sphere(x, y, z, r, color)
- cylinder(x, y, z, r, h, color, top_r)
- plane(x, y, z, w, d, color, color2, tile)
- triangle_3d(x1, y1, z1, x2, y2, z2, x3, y3, z3, color)
- line_3d(...) / billboard(path, x, y, z, size) / model("models/car.obj", x, y, z, scale, yaw, pitch, roll)
! Ein cylinder mit top_r 0 ist ein Kegel (Baumkrone). plane mit color2 und tile ist ein Schachbrett. billboard ist ein Bild, das immer zu dir schaut (Gegner, Bäume). model zeichnet .obj / .glb / .gltf aus dem Ordner models.
## Bewegen und umsehen
> local dx, dy, dz = forward_3d(yaw, pitch)
> x, z = x + dx * speed * dt, z + dz * speed * dt
> local rx, rz = right_3d(yaw)
> if mouse_pressed("left") then mouse_lock(true) end
> local mx, my = mouse_move()
> yaw = yaw + mx * 0.12
! mouse_lock(true) versteckt die Maus zum Umsehen. mouse_lock(false) gibt sie zurück. Nett ist es, wenn die Esc-Taste das auch tut.
## Kollisionen
> local d = ray_hit_sphere(x, 1.6, z, dx, dy, dz, ex, ey, ez, 1)
> local w = ray_hit_cube(x, 1.6, z, dx, dy, dz, wx, wy, wz, 4, 3, 4)
> if d and (not w or d < w) then score = score + 100 end
> if hit_sphere(bx, by, bz, 0.5, ex, ey, ez, 2) then boom() end
> local sx, sy = to_screen_3d(ex, ey, ez)
! Befehle mit ray_hit_ geben zurück, in welcher Entfernung eine gerade Linie (ein Schuss oder ein Blick) trifft, sonst nil. Zeichne Punkte und Fadenkreuz in draw_ui, dann liegen sie über dem 3D.
## Klicken, Licht und Effekte
> local x, z = ground_at(mouse_x(), mouse_y(), 0)
> local ox, oy, oz, dx, dy, dz = ray_from_screen(mouse_x(), mouse_y())
! ray_from_screen und ground_at sind das Gegenstück zu to_screen_3d: Sie machen aus einem Bildschirmpunkt einen 3D-Ort (auswählen, hinlaufen).
> begin_3d{ x = 0, y = 6, z = 10, pitch = -30, light = { -1, 0.4, 0.2 }, ambient = 0.3, light_color = "#FFB080" }
> shadow_3d(px, pz, 1.2, 0.5)
> particles_3d(ex, ey, ez, "explosion")
> float_text_3d("+100", ex, ey + 1, ez, "yellow")
! light ist die Richtung, aus der das Licht kommt, ambient die Helligkeit der dunklen Seiten. Nach glow_3d(true) leuchten Dinge in ihrer eigenen Farbe. cube lässt sich auch mit pitch und roll kippen.
> begin_3d{ x = 20, y = 20, z = 20, look_x = 0, look_y = 0, look_z = 0, ortho = 38, flat = true, outline = 3 }
! ortho ergibt eine Parallelansicht (für Puzzles und Simulationen von oben; Fernes schrumpft nicht). flat malt Farben ohne Lichtschattierung, outline zieht gleich dicke Linien um Objekte und an Kisten-Kanten.
## 2D-Formen
- triangle(x1, y1, x2, y2, x3, y3, color) / polygon({x1, y1, x2, y2, ...}, color)
- image_part(path, sx, sy, sw, sh, x, y, w, h, color)
! polygon füllt auch eingebuchtete Formen (schräge Straßen, Flugzeuge). image_part streckt einen Bildteil auf jede Größe (Wände in einem Raycaster).
]==],
    online = [==[
# Online-Spiel
Spieler im selben „Raum“ können sich gegenseitig Daten schicken. Das Beispiel online nutzt alles davon.
## So funktioniert es
Die Spiele verbinden sich nicht direkt miteinander, sondern über einen „Relay-Server“. Der Server gibt jedem im Raum eine Nummer (1P, 2P...) und leitet gesendete Daten an die anderen im selben Raum weiter.
! Zum Ausprobieren startest du node server/relay.js auf deinem Computer und öffnest das Spiel zweimal. Wie man den Server ins Internet stellt, steht in server/README.md.
## Einen Raum betreten
> net_join("lobby")   -- den Raum lobby betreten
! Die Serveradresse steht als online_server in project.lua (Beispiel: online_server = "wss://hopla-relay.deinname.workers.dev"). Du kannst sie auch direkt übergeben: net_join("lobby", "ws://...").
! Räume sind nach Spieltitel getrennt, Spieler verschiedener Spiele mischen sich also nicht. Ein Raum fasst bis zu 16 Spieler.
## Senden und empfangen
> net_send({ kind = "pos", x = self.x, y = self.y })   -- an alle senden
> net_send({ kind = "hit" }, 2)                         -- nur an 2P senden
> function on_net_message(from, data)
>   if data.kind == "pos" then ... end
> end
! Senden kann man Zahlen, Text, true/false und Tabellen. Objekte und Funktionen nicht, also Werte wie x und y schicken.
! Jedes Bild zu senden ist zu viel. Für Positionen reichen 10 bis 20 Mal pro Sekunde. Wenn man sich jedes Bild ein Stück der empfangenen Position nähert, sieht es flüssig aus.
## Kommen und Gehen
- on_net_connect(id) : du bist im Raum. id ist deine Nummer
- on_net_join(id) : jemand ist gekommen (beim Betreten auch für jeden, der schon da war)
- on_net_leave(id) : jemand ist gegangen
- on_net_error(why) : keine Verbindung oder getrennt ("full" heißt Raum voll)
## Abfragen
> net_status()   -- "offline" / "connecting" / "online" / "full" / "error"
> net_id()       -- deine Nummer
> net_players()  -- Nummern aller im Raum (du eingeschlossen)
> net_is_host()  -- ist deine Nummer die kleinste?
! Dinge, die nur ein Spieler bewegt und an alle schickt, etwa Gegner oder ein Ball, übernimmt am besten der Spieler, bei dem net_is_host() true ist. Dann läuft nichts auseinander.
! Der Relay-Server leitet nur weiter und hat keinen Schutz gegen Schummeln. Für Spiele mit Preisen oder Geld ist er nicht geeignet.
! json_encode(Tabelle) und json_decode(Text) wandeln zwischen Tabellen und JSON-Text um.
]==],
    api = [==[
# Befehlsliste
Diese Befehle kannst du in Skripten verwenden. Suche mit dem Feld oben. Klicke bei einem Beispiel auf "Kopieren", um es direkt einzufügen. Im Skript-Editor bringt dich F1 auf einem Befehl hierher.
! Farben schreibst du als "red", "#ff8800" oder {255, 128, 0}. Farbnamen: white black red green blue yellow orange purple pink gray skyblue brown
! Tastennamen: "left" "right" "up" "down" "space" "enter" "escape" "shift" "ctrl" "a"-"z" "0"-"9" "f1"-"f12" "alt" "tab" "backspace" "delete" "home" "end" "pageup" "pagedown", Ziffernblock "kp0"-"kp9", Zeichen wie "-" "," "." "/"
]==],
    errors = [==[
# Fehler beheben
Fehler sind kein Grund zur Sorge. Hopla zeigt dir, in welcher Datei und Zeile das Problem war, was passiert ist und wie du es behebst. Hier sind die häufigsten.
! Klicke auf der Fehlerkarte auf "Skript öffnen und korrigieren", dann wird die Zeile rot markiert. Korrigieren, speichern, und das Spiel startet von selbst neu.
]==],
    keys = [==[
# Tastenkürzel
## Editor
- Strg+S: speichern
- Strg+Z / Strg+Y: rückgängig / wiederholen
- Strg+D: ausgewähltes Objekt duplizieren
- Strg+C / Strg+X / Strg+V: gewähltes Objekt kopieren / ausschneiden / einfügen (auch in eine andere Szene)
- Objekt doppelklicken (in der Szene oder Liste) / { } in der Liste drücken: sein Skript öffnen
- Zahlenfelder verstehen auch Rechnungen (z. B. 1280/2, 100+32, (720-64)*0.5)
- Entf: ausgewähltes Objekt löschen
- Pfeiltasten: ausgewähltes Objekt um ein Rasterfeld verschieben (mit Umschalt um 1)
- Alt beim Ziehen halten: nicht am Raster ausrichten
- Umschalt beim Ziehen einer Ecke halten: Seitenverhältnis beibehalten
- Mausrad: zoomen / rechte oder mittlere Maustaste ziehen, Leertaste + ziehen: Ansicht verschieben
- F5: Spiel starten / F1: Hilfe
## Skript-Editor
- Strg+S: speichern / Strg+Z: rückgängig / Strg+Y: wiederholen / Strg+C: Zeile kopieren / Strg+X: Zeile ausschneiden / Strg+/: Zeile aus- oder einkommentieren / Strg+V: einfügen
- Umschalt+Pfeiltasten / Umschalt+Pos1, Ende / Umschalt+Klick: Text auswählen (Strg+A alles). Mit Auswahl: Strg+C / Strg+X kopieren oder ausschneiden, Tippen oder Entf ersetzt oder löscht sie, Tab / Umschalt+Tab rücken die Zeilen ein oder aus, Strg+/ kommentiert sie aus. Esc hebt die Auswahl auf
- Strg+← / Strg+→: wortweise bewegen (mit Umschalt auswählen) / Doppelklick: Wort auswählen / Strg+Rücktaste: vorheriges Wort löschen
- Alt+↑ / Alt+↓: Zeile (oder gewählte Zeilen) nach oben oder unten schieben / Strg+D: Zeile (oder gewählte Zeilen) duplizieren
- Bild↑ / Bild↓: eine Bildschirmseite nach oben oder unten / Strg+Pos1 / Strg+Ende: zum Anfang oder Ende der Datei (mit Umschalt auswählen)
- Strg+F: suchen (tippen zum Suchen / Enter oder F3: weiter / Umschalt+Enter: zurück / Esc: schließen)
- Strg+H: ersetzen (oben der Suchtext, unten der Ersatz. Tab wechselt das Feld / Enter: einen Treffer ersetzen und weiter / Strg+Enter oder „Alle“: alle ersetzen. Strg+Z macht es rückgängig)
- Strg+G: zu Zeile springen (Nummer eingeben, dann Enter)
- Tab oder Enter: Vorschlag übernehmen / Hoch und Runter: auswählen / Esc: Vorschläge schließen
- In find(" / image(" / sound(" / change_scene(" / find_group(" werden Namen von Objekten, Bildern, Sounds, Szenen und Gruppen vorgeschlagen
- F1: Erklärung zum Befehl unter dem Cursor öffnen
- Strg + Mausrad, Strg + / Strg -: Textgröße ändern
## Während das Spiel läuft
- F5: von vorn beginnen
- Esc: Spiel beenden (wenn es im Editor läuft)
]==],
    faq = [==[
# Wenn etwas nicht klappt
## „Der Computer wurde durch Windows geschützt“ erscheint und nichts startet
- Hopla und exportierte Spiele haben keine kostenpflichtige Signatur, daher kann Windows sie beim ersten Mal blockieren
- Im blauen Fenster auf „Weitere Informationen“ und dann auf „Trotzdem ausführen“ klicken. Danach erscheint es nicht mehr
- Wenn „Trotzdem ausführen“ fehlt: Rechtsklick auf das zip → „Eigenschaften“ → unten „Zulassen“ anhaken → OK, dann neu entpacken
## Der Spielbildschirm ist schwarz oder leer
- Prüfe, ob deine Objekte im cyanfarbenen Rahmen (dem Spielbildschirm) liegen
- Prüfe, ob im Inspektor "Sichtbar" angehakt ist und die Deckkraft nicht 0 ist
## Ein Bild wird nicht angezeigt
- Lege Bilder in den Ordner images und schreibe sie als "images/name.png". Groß- und Kleinschreibung müssen stimmen
## Beim Drücken von Tasten bewegt sich nichts
- Prüfe, ob das Skript am Objekt hängt ("Skript" im Inspektor)
- Prüfe, ob du self.x usw. in update änderst. Mit dt multiplizieren wie in speed * dt hält die Geschwindigkeit auf jedem Computer gleich
## Text erscheint als "?" oder Kästchen
- Vielleicht hat dein Computer keine Schrift für diese Sprache. Lege eine Schrift mit dem Namen font.ttf in den Projektordner, dann nutzt das Spiel sie für Text
## Pixelschriften sind verschwommen / Titel sollen eine andere Schrift haben
- Ist font.ttf eine Pixelschrift, schreibe font_pixel = 32 (die Höhe eines Buchstabens in Punkten) in project.lua. Bei Größen 32, 64, 96… (Vielfachen) wird scharf ohne Verwischen vergrößert. Zeichen, die der Schrift fehlen (z. B. Japanisch), werden glatt gezeichnet
- Lege andere Schriften in einen Ordner wie fonts und gib sie text als 7. Wert, z. B. "fonts/Tile.ttf". Für Textobjekte einer Szene wähle sie im Feld „Schrift“ des Inspektors (in der Szenendatei steht dann font = "fonts/Tile.ttf")
- Ist fonts/Tile.ttf auch eine Pixelschrift, schreibe es pro Datei: font_pixel = { ["font.ttf"] = 32, ["fonts/Tile.ttf"] = 16 }
- Wenn große Überschriften in einer glatten Schrift (Serif, Mincho …) unscharf wirken, schreibe font_base = { ["fonts/Mincho.otf"] = 160 } (die Größe, in der die Buchstabenbilder erzeugt werden, 16–256; normal 48). Sie bleibt glatt, nicht pixelig, nur schärfer
## Der Editor ist zu klein oder zu groß
- Ändere in "Optionen" die "Oberflächengröße" und die "Textgröße"
## Ich möchte mein Spiel weitergeben
- Klicke auf "Exportieren" → "Für PC". Im Ordner export erscheinen eine exe und die Medien. Gib den ganzen Ordner weiter (als zip gepackt)
- Ein exportiertes Spiel zeigt beim Start etwa 2 Sekunden lang das Hopla-Symbol und „Made with Hopla“ (mit Klick, Taste oder Tippen überspringen; bei F5 im Editor erscheint es nicht)
- Das Spielsymbol (Android-Startbildschirm, Browser-Tab, PC-Fenster) ist das Hopla-Symbol, solange du keins wählst. Wähle rechts in „Projekteinstellungen“ unter „Symbol“ ein Bild aus images oder zieh ein Bild in das Symbolfeld im „Exportieren“-Fenster (wie icon = "images/my_icon.png" in project.lua; ein quadratisches Bild wie 512×512 sieht am besten aus)
## Andere sollen es auf dem Handy spielen
- Klicke auf "Exportieren" → "Für Handy und Browser". Im Ordner export erscheinen ein Ordner "Name-web" und eine "Name-web.zip"
- Doppelklicke index.html in diesem Ordner, um es im Browser am PC zu testen
- Lade die zip als HTML-Spiel auf eine Seite wie itch.io hoch und öffne die Seite auf dem Handy. Die Bildschirmtasten (◀ ▶ A B) erscheinen bei Berührung
! Ein Tippen auf dem Handy kommt als Linksklick an, on_click und mouse_pressed() funktionieren also unverändert
- Für zwei oder mehr Finger (links bewegen, rechts springen usw.): touch_count() gibt die Anzahl der Finger, touch_x(i) / touch_y(i) die Position, touch_id(i) die Nummer des Fingers (bleibt bis zum Loslassen), touch_pressed(i) den Beginn der Berührung und touch_released(Nummer) das Loslassen
## Wenn du von Python oder JavaScript kommst
- „Ungleich“ ist ~=, und „und / oder / nicht“ sind die Wörter and, or, not (!= && || ! funktionieren nicht)
- if a then … elseif b then … else … end (kein elif und keine { }, sondern then und end). Zum Zählen: for i = 1, 10 do … end
- Tabellen (Listen) sind { 1, 2, 3 } und beginnen bei 1. Die Länge ist #list; hinzufügen mit table.insert(list, v)
- Text verbindet man mit .. ("Punkte: " .. score). x += 1 gibt es nicht, also x = x + 1
- „Nichts“ ist nil; wahr und falsch sind klein geschrieben true und false (null, None und True funktionieren nicht). In einem Objekt ist das Objekt selbst self
- Statt zu warten (sleep) nimm after(1, function() … end); zum Wiederholen every(1, function() … end)
## Gelöschtes oder Überschriebenes zurückholen
- Wenn Rückgängig (Strg+Z) nicht hilft, schau in den Ordner Dokumente/Hopla/rescue. Dort liegen gelöschte Szenen, per Ziehen ersetzte Bilder und Sounds, Dateien vor Änderungen durch Claude (MCP) und alles, was nicht gespeichert werden konnte
- Jeder Dateiname beginnt mit dem Projektnamen. Kopiere die gewünschte Datei an ihren ursprünglichen Platz im Projektordner
]==],
    about = [==[
# Über Hopla
Hopla ist eine leichte Spiel-Engine, mit der auch Einsteiger einfach 2D-Spiele machen können. Sie ist kostenlos (MIT-Lizenz).
- Im Inneren: raylib (Grafik, Ton, Eingabe), Lua 5.4 (Skripte) und Box2D (2D-Physik)
- Deine Spiele darfst du frei weitergeben. In der beiliegenden THIRD_PARTY_LICENSES.txt stehen die Lizenzen der Teile, die Hopla verwendet
## Übersetzungen korrigieren oder ergänzen
Lege neben hopla.exe einen Ordner lang an und lege eine Sprachdatei hinein (zum Beispiel de.lua), dann wird diese Übersetzung verwendet. Eine Datei für eine neue Sprache fügt sie der Sprachliste in den Optionen hinzu.
]==],
  },
  api = {
    ["tilemap"] = "Erstellt eine Kachelkarte aus einer mit Zeichen geschriebenen Karte. Ein Zeichen = eine Kachel. tiles legt für jedes Zeichen ein Bild oder eine Farbe fest, solid die Zeichen, gegen die man stößt. Die Karte steht in map oder in einer Textdatei (file).",
    ["map:find"] = "Gibt die Orte (x, y, col, row) zurück, an denen das Zeichen steht. replace ersetzt sie zusätzlich durch ein neues Zeichen. Gut zum Platzieren von Münzen und Gegnern.",
    ["map:get"] = "Liest oder ändert ein Zeichen nach Spalte und Zeile (ab 1). at(x, y) gibt das Zeichen an einer Weltposition, cell(x, y) wandelt eine Position in Spalte und Zeile um.",
    ["move"] = "Bewegt ein Objekt und hält es an Wänden an: feste Kacheln und Objekte mit solid = true. Gibt zurück, ob es seitlich und ob es oben oder unten angestoßen ist.",
    ["self.on_ground"] = "on_ground wird nach move true, wenn das Objekt auf dem Boden steht. Objekte mit solid = true sind Wände und Böden für alles, was mit move bewegt wird.",
    ["is_solid_at"] = "Gibt true zurück, wenn diese Stelle eine Wand ist (feste Kachel oder Objekt mit solid = true). Praktisch, damit Gegner an Kanten und Wänden umdrehen.",
    ["animate"] = "Startet eine Einzelbild-Animation. Übergib eine Liste von Bildern oder von Bildnummern (vorher frame_w und frame_h setzen). fps = Bilder pro Sekunde. Mit loop = false läuft sie einmal und ruft dann done auf.",
    ["stop_animate"] = "Hält die Animation an und behält das aktuelle Bild.",
    ["self.frame"] = "Welches Einzelbild gezeigt wird, wenn ein Bild in Stücke von frame_w × frame_h geteilt ist (1, 2, 3... von oben links).",
    ["camera"] = "Die Kamera. x, y ist die Stelle in der Bildschirmmitte, zoom die Größe und rotation der Winkel (Grad). Ohne Einstellungen bewegt sie sich nicht.",
    ["camera_follow"] = "Die Kamera folgt einem Objekt. smooth = 0 folgt sofort, näher an 1 folgt sie langsamer. Mit nil hört sie auf.",
    ["camera_limit"] = "Verhindert, dass die Kamera etwas außerhalb dieses Bereichs zeigt. Mit einer Kachelkarte wird deren Größe genommen.",
    ["camera_reset"] = "Setzt die Kamera zurück (beendet auch Folgen, Begrenzung und Zoom).",
    ["to_world"] = "Rechnet zwischen Bildschirmpositionen und Positionen in der Spielwelt um. mouse_world() ist die Weltposition unter der Maus. Nützlich, wenn sich die Kamera bewegt.",
    ["draw_ui"] = "Wird jedes Bild aufgerufen, um unabhängig von der Kamera auf den Bildschirm zu zeichnen. Für feste Anzeigen wie Punkte oder Lebenspunkte.",
    ["save"] = "Speichert einen Wert. Er bleibt nach dem Schließen erhalten. Speichern kann man Zahlen, Text, true/false und Tabellen. Gespeichert wird in Dokumente/Hopla/saves.",
    ["load_save"] = "Liest einen gespeicherten Wert. Gibt default zurück, wenn noch nichts gespeichert ist.",
    ["delete_save"] = "Löscht einen gespeicherten Wert. Ohne Namen wird alles gelöscht. has_save gibt true zurück, wenn der Wert gespeichert ist.",
    ["tr"] = "Gibt den Text in der aktuellen Sprache zurück. Fehlt die Übersetzung in lang/<Code>.lua, bleibt der Originaltext (die Lücke wird einmal im Protokoll gemeldet). {1} {2} werden mit den weiteren Werten gefüllt.",
    ["language"] = "Gibt die aktuelle Spielsprache zurück (\"ja\", \"en\" ...). set_language wechselt sie (gespeichert), next_language geht zur nächsten.",
    ["languages"] = "Gibt die Liste der wählbaren Sprachen zurück (Originalsprache und die in lang/). language_name gibt einen Namen wie \"English\" zurück.",
    ["language_button"] = "Zeichnet eine Schaltfläche zum Sprachwechsel. Beim Klick kommt die nächste Sprache und sie gibt true zurück – nutze diesen Klick für nichts anderes.",
    ["system_language"] = "Gibt die Sprache des Systems (Browser, Handy) zurück, z. B. \"ja\" oder \"en-US\". Meist nimmst du language.",
    ["start"] = "Wird einmal aufgerufen, wenn die Szene beginnt. Hier setzt du Startposition und Startwerte.",
    ["update"] = "Wird in jedem Frame aufgerufen (etwa 60-mal pro Sekunde). dt = Sekunden seit dem letzten Frame. Hier schreibst du die Bewegung.",
    ["draw"] = "Wird in jedem Frame nach dem Zeichnen der Objekte aufgerufen. Für eigene Formen oder Texte wie den Punktestand.",
    ["self"] = "Das Objekt, an dem dieses Skript hängt. Lies oder ändere Werte wie self.x.",
    ["self.x"] = "Die Position der linken oberen Ecke des Objekts. x wächst nach rechts, y nach unten.",
    ["self.w"] = "Breite und Höhe des Objekts.",
    ["self.visible"] = "Auf false setzen, um das Objekt zu verstecken (hit funktioniert weiter).",
    ["self.color"] = "Die Farbe, z. B. \"red\", \"#ff8800\" oder {255, 128, 0}. Bei Bildern färbt sie das Bild ein.",
    ["self.rotation"] = "Der Drehwinkel in Grad. Funktioniert bei Rechtecken und Bildern.",
    ["self.text"] = "Text und Größe eines Textobjekts.",
    ["self.image"] = "Die Bilddatei eines Bildobjekts und ob es gespiegelt ist.",
    ["self.name"] = "Der Name des Objekts. Wird bei der Suche mit find verwendet.",
    ["clear"] = "Füllt den Bildschirm mit einer Farbe.",
    ["rect"] = "Zeichnet ein Rechteck. rotation (Grad) ist optional.",
    ["rect_line"] = "Zeichnet den Umriss eines Rechtecks.",
    ["circle"] = "Zeichnet einen Kreis. x, y ist der Mittelpunkt.",
    ["circle_line"] = "Zeichnet den Umriss eines Kreises.",
    ["ellipse"] = "Zeichnet eine Ellipse. x, y ist die Mitte; rx ist der waagerechte und ry der senkrechte Radius. Praktisch für Schatten.",
    ["ellipse_line"] = "Zeichnet den Umriss einer Ellipse.",
    ["line"] = "Zeichnet eine Linie.",
    ["text"] = "Zeichnet Text. size und color sind optional. Eine 6. Farbe zeichnet einen Umriss. Eine Schriftdatei als 7. Wert zeichnet mit dieser Schrift (z. B. text(\"Schrein\", 110, 130, 192, \"yellow\", nil, \"fonts/Tile.ttf\")).",
    ["text_width"] = "Gibt zurück, wie breit der Text wird. Praktisch zum Zentrieren. Eine Schriftdatei als 3. Wert misst mit dieser Schrift.",
    ["image"] = "Zeichnet ein Bild. x, y ist die linke obere Ecke. Ein Maßstab von -1 spiegelt es.",
    ["image_frame"] = "Teilt ein Bild in Felder von frame_w × frame_h und zeichnet nur Feld Nummer frame (ab 1, von links nach rechts ab oben links). Ein Maßstab von -1 spiegelt es.",
    ["triangle"] = "Zeichnet ein gefülltes Dreieck. Die Punkte dürfen in beide Richtungen laufen.",
    ["triangle_line"] = "Zeichnet den Umriss eines Dreiecks.",
    ["polygon"] = "Füllt die Form, die eine Liste von Punkten {x1, y1, x2, y2, ...} verbindet. Trapeze und eingebuchtete Formen gehen auch.",
    ["polygon_line"] = "Zeichnet den Umriss der Form aus einer Liste von Punkten.",
    ["image_part"] = "Zeichnet einen Teil des Bildes (sx, sy, sw, sh) gestreckt in ein beliebiges Rechteck (x, y, w, h). Ein negatives w spiegelt es.",
    ["body"] = "Lässt das Objekt mit Physik bewegen. \"dynamic\" fällt und stößt zusammen, \"static\" ist ein Boden oder eine Wand, die sich nie bewegt, \"kinematic\" ist eine Plattform, die du per Skript bewegst.",
    ["bounce"] = "Physik-Eigenschaften: bounce (Abprall 0 bis 1), friction (Haftung), density (Gewicht), shape (\"box\" / \"circle\"), fixed_rotation (dreht sich nicht), gravity_scale (Stärke der Schwerkraft), bullet (schnelles Geschoss), sensor (geht hindurch, meldet aber), damping (Luftwiderstand).",
    ["on_hit"] = "Wird aufgerufen, wenn sich zwei Physikobjekte zu berühren beginnen. other ist das andere Objekt (bei Tilemaps die Karte), info.speed das Aufpralltempo, info.nx, info.ny zeigen zum anderen.",
    ["push"] = "Gibt einem Physikobjekt einen Stoß in diese Richtung. Sein Tempo wächst um x, y (Sprünge, Abschüsse).",
    ["force"] = "Schiebt ein Physikobjekt dauerhaft. Jedes Bild aufrufen (Raketen, Wind, Laufen).",
    ["set_velocity"] = "Legt das Tempo eines Physikobjekts fest (Pixel pro Sekunde). nil lässt die Achse gleich.",
    ["get_velocity"] = "Gibt das Tempo vx, vy eines Physikobjekts und seine Drehung (Grad pro Sekunde) zurück.",
    ["set_spin"] = "Legt fest, wie schnell sich ein Physikobjekt dreht (Grad pro Sekunde).",
    ["physics_gravity"] = "Legt die Schwerkraft fest. Normal ist 0, 980. 0, 0 ist schwerelos, sie kann auch seitlich wirken.",
    ["hinge"] = "Pinnt zwei Objekte am Punkt (x, y) zusammen, sodass sie sich drehen können. Mit b = nil am Bildschirm festgepinnt. Mit motor_speed (Grad pro Sekunde) dreht ein Motor. Gibt die Verbindung zurück.",
    ["rope"] = "Verbindet zwei Objekte mit einem Seil. Übergib { x = , y = } als b, um an diesem Punkt aufzuhängen. Mit spring (1 bis 10) wird es eine Feder. Gibt die Verbindung zurück.",
    ["unjoin"] = "Löst eine mit hinge oder rope gemachte Verbindung.",
    ["explode"] = "Schleudert Physikobjekte rund um diesen Punkt weg. radius ist die Reichweite, power die Stärke.",
    ["physics_ray"] = "Zieht eine Linie von Punkt 1 zu Punkt 2 und gibt das erste getroffene Physikobjekt und den Trefferpunkt x, y zurück. nil, wenn nichts.",
    ["physics_at"] = "Gibt das Physikobjekt an diesem Punkt zurück, sonst nil.",
    ["net_join"] = "Betritt einen Online-Raum und verbindet sich mit Spielern mit demselben Raumnamen. Ohne server wird online_server aus project.lua benutzt.",
    ["net_leave"] = "Verlässt den Raum und trennt die Verbindung.",
    ["net_send"] = "Schickt Daten (Zahlen, Text, true/false, Tabellen) an die Spieler im Raum. Mit einer Nummer in to nur an diesen Spieler.",
    ["on_net_message"] = "Wird aufgerufen, wenn Daten von einem anderen Spieler ankommen. from ist die Nummer des Absenders, data die Daten.",
    ["on_net_connect"] = "Wird aufgerufen, wenn du den Raum betreten hast. id ist deine Nummer.",
    ["on_net_join"] = "Wird aufgerufen, wenn jemand den Raum betritt. Beim eigenen Betreten auch für jeden, der schon da war.",
    ["on_net_leave"] = "Wird aufgerufen, wenn jemand den Raum verlässt.",
    ["on_net_error"] = "Wird aufgerufen, wenn keine Verbindung möglich ist oder sie abbricht. why ist \"full\", wenn der Raum voll ist.",
    ["net_status"] = "Gibt \"offline\", \"connecting\", \"online\", \"full\" oder \"error\" zurück.",
    ["net_id"] = "Gibt deine Nummer im Raum zurück (1, 2, 3... in Reihenfolge des Betretens). nil vor dem Betreten.",
    ["net_players"] = "Gibt die Nummern aller im Raum zurück, die kleinste zuerst. Du bist dabei.",
    ["net_is_host"] = "true, wenn deine Nummer im Raum die kleinste ist. Für Dinge, die nur einer tun soll, etwa Gegner bewegen.",
    ["json_encode"] = "Macht aus einer Tabelle JSON-Text. json_decode macht das Umgekehrte und gibt nil zurück, wenn der Text nicht lesbar ist.",
    ["begin_3d"] = "Beginnt die 3D-Welt. x, y, z ist die Kameraposition, yaw ist links/rechts (0 schaut nach vorn, mehr dreht nach rechts), pitch oben/unten, roll die Neigung (Grad). sky sind die Himmelsfarben {oben, Horizont, Boden}, fog ist Nebel {Farbe, Anfang, Ende}, fov die Sichtbreite, far die Sichtweite. light ist die Richtung, aus der das Licht kommt {x, y, z} (wo die Sonne steht), ambient die Helligkeit der unbeleuchteten Seiten (0 bis 1, normal 0.58), light_color die Lichtfarbe. Für Nacht oder Sonnenuntergang. ortho = 38 schaltet auf Parallelprojektion (Fernes bleibt gleich groß; die Zahl ist, wie viele Meter in die Bildschirmhöhe passen). flat = true malt die Farben ohne Lichtschattierung, und outline = 3 zieht gleich dicke Linien (Bildschirmpunkte) um Objekte und an Kisten-Kanten (Farbe outline_color, standardmäßig \"#161616\"). Mit look_x, look_y, look_z schaut die Kamera auf diesen Punkt statt yaw und pitch zu nutzen. near ist, ab welcher Nähe etwas sichtbar ist (Standard 0.1). Größer schneidet nahe Dinge ab, kann aber das Flimmern des fernen Bodens verringern.",
    ["end_3d"] = "Beendet das Zeichnen der 3D-Welt. Immer zusammen mit begin_3d.",
    ["cube"] = "Zeichnet eine Kiste. x, y, z ist die Mitte; w, h, d sind Breite, Höhe und Tiefe. yaw dreht sie. Jede Seite hat eine eigene Helligkeit und wirkt dadurch räumlich. pitch kippt sie nach vorn/hinten, roll zur Seite (Dachschrägen, Umfallen). Die Reihenfolge ist wie bei model.",
    ["cube_line"] = "Zeichnet den Umriss einer Kiste.",
    ["sphere"] = "Zeichnet eine Kugel. x, y, z ist die Mitte.",
    ["cylinder"] = "Zeichnet einen Zylinder. x, y, z ist die Mitte, h die Höhe. Mit top_r (oberer Radius) 0 wird es ein Kegel.",
    ["plane"] = "Zeichnet eine flache Fläche in Höhe y (Boden, Decke, Wasser). Mit color2 und tile entsteht ein Schachbrett, so spürt man die Geschwindigkeit besser.",
    ["triangle_3d"] = "Zeichnet ein 3D-Dreieck. Für Straßen, Hügel, Flugzeuge und jede Form.",
    ["line_3d"] = "Zeichnet eine 3D-Linie. Gut für Geschossspuren.",
    ["billboard"] = "Zeichnet ein Bild, das immer zur Kamera schaut (Gegner, Bäume, Gegenstände). size ist die Höhe. frame, frame_w, frame_h wählen ein Feld.",
    ["model"] = "Zeichnet eine 3D-Modelldatei (.obj / .glb / .gltf). Lege sie in den Ordner models. scale ist die Größe; yaw, pitch, roll drehen sie (Grad). Gib scale als Tabelle wie {1, 4, 1} an, um Breite, Höhe und Tiefe getrennt zu strecken (gestreckt wird in den Achsen des Modells vor dem Drehen, beim Drehen bleibt die Dicke also gleich).",
    ["forward_3d"] = "Gibt die Vorwärtsrichtung zu yaw und pitch als dx, dy, dz zurück (Länge 1). Zum Bewegen und Schießen.",
    ["right_3d"] = "Gibt die Richtung nach rechts zu yaw als rx, rz zurück. Für Seitschritte.",
    ["angle_3d"] = "Gibt yaw und pitch (Grad) zurück, um von Punkt 1 zu Punkt 2 zu schauen. Zum Drehen von Gegnern zum Spieler oder für Zielsuchraketen.",
    ["distance_3d"] = "Gibt den Abstand zwischen zwei Punkten zurück.",
    ["ray_hit_cube"] = "Zieht eine gerade Linie von (ox, oy, oz) Richtung (dx, dy, dz) und gibt zurück, in welcher Entfernung sie die Kiste trifft, sonst nil. Für Schüsse und Sichtlinien.",
    ["ray_hit_sphere"] = "Gibt zurück, in welcher Entfernung eine gerade Linie eine Kugel trifft, sonst nil. Für FPS-Schüsse.",
    ["hit_cube"] = "Gibt true zurück, wenn sich zwei Kisten (Mitte plus Breite, Höhe, Tiefe) überlappen.",
    ["hit_sphere"] = "Gibt true zurück, wenn sich zwei Kugeln überlappen.",
    ["to_screen_3d"] = "Gibt zurück, wo ein 3D-Punkt auf dem Bildschirm erscheint, als sx, sy (nil, wenn er hinter der Kamera liegt). Nutzt die Kamera des letzten begin_3d, also in draw_ui verwenden.",
    ["ray_from_screen"] = "Gibt die 3D-Linie durch einen Bildschirmpunkt (sx, sy) zurück: ox, oy, oz (Start) und dx, dy, dz (Richtung, Länge 1). Das Gegenstück zu to_screen_3d. Direkt an ray_hit_cube usw. geben, um Angeklicktes auszuwählen. Nutzt die Kamera des letzten begin_3d.",
    ["ground_at"] = "Gibt zurück, wo der Boden unter einem Bildschirmpunkt (sx, sy) liegt, als x, z. height ist die Bodenhöhe (0, wenn weggelassen). nil, wenn man in den Himmel zeigt. Zum Hinlaufen an die angeklickte Stelle.",
    ["particles_3d"] = "Lässt Partikel an einem 3D-Punkt entstehen. Dieselben Arten wie particles (\"explosion\" \"sparks\" \"smoke\" \"dust\" \"confetti\" \"hit\" \"magic\" \"fire\" \"bubbles\" \"hearts\"). Farbe und Anzahl sind optional. Sie werden beim nächsten end_3d in der 3D-Szene gezeichnet.",
    ["float_text_3d"] = "Zeigt Text, der von einem 3D-Punkt nach oben schwebt und verblasst (Punkte, Schaden). Er liegt über der 3D-Szene.",
    ["glow_3d"] = "Nach glow_3d(true) wird alles in seiner eigenen Farbe gezeichnet, ohne durch Licht dunkler zu werden (leuchtende Dinge, Neon, Lampen). glow_3d(false) schaltet es aus. Jedes begin_3d schaltet es wieder aus.",
    ["shadow_3d"] = "Zeichnet einen runden Schatten auf den Boden. size ist der Durchmesser, darkness 0 bis 1 (0.5, wenn weggelassen), y die Bodenhöhe (0, wenn weggelassen). Vor dem Objekt zeichnen (direkt nach dem Boden).",
    ["mouse_lock"] = "true versteckt die Maus und hält sie im Fenster (zum Umsehen in einem FPS). false gibt sie zurück.",
    ["mouse_move"] = "Gibt zurück, wie weit sich die Maus seit dem letzten Bild bewegt hat, als mx, my. Geht auch mit mouse_lock.",
    ["image_size"] = "Gibt Breite und Höhe eines Bildes zurück.",
    ["key"] = "true, solange die Taste gedrückt ist.",
    ["key_pressed"] = "true nur in dem Moment, in dem die Taste gedrückt wird. Gut zum Springen oder Bestätigen.",
    ["key_released"] = "true nur in dem Moment, in dem die Taste losgelassen wird.",
    ["mouse_x"] = "Gibt die Mausposition in Koordinaten des Spielbildschirms zurück.",
    ["mouse_y"] = "Gibt die y-Position der Maus zurück.",
    ["mouse"] = "true, solange eine Maustaste gedrückt ist. button ist \"left\", \"right\" oder \"middle\" (ohne Angabe links).",
    ["mouse_pressed"] = "true nur in dem Moment, in dem eine Maustaste gedrückt wird.",
    ["mouse_over"] = "true, wenn die Maus über dem Objekt ist. Praktisch für Schaltflächen.",
    ["touch_count"] = "Gibt zurück, wie viele Finger den Bildschirm berühren.",
    ["touch_x"] = "Gibt die Position von Finger i in Koordinaten des Spielbildschirms zurück.",
    ["touch_y"] = "Gibt die y-Position von Finger i zurück.",
    ["touch_id"] = "Gibt die Nummer von Finger i zurück. Derselbe Finger behält seine Nummer, bis er losgelassen wird (die Reihenfolge i ändert sich, wenn andere Finger loslassen). Zum Unterscheiden von Fingern, z. B. mit einem bewegen und mit einem anderen springen.",
    ["touch_pressed"] = "Gibt nur in dem Frame true zurück, in dem Finger i zu berühren begann. Ein gehaltener, verschobener Finger zählt nicht.",
    ["touch_released"] = "Gibt nur in dem Frame true zurück, in dem der Finger mit der Nummer id (die Nummer aus touch_id) losgelassen wurde. Ohne Nummer true, wenn irgendein Finger losgelassen wird.",
    ["find"] = "Sucht ein Objekt nach Namen. Gibt nil zurück, wenn es keins gibt.",
    ["find_all"] = "Gibt eine Tabelle mit allen Objekten dieses Namens zurück.",
    ["find_group"] = "Gibt eine Tabelle aller Objekte dieser Gruppe zurück. So behandelst du Objekte mit verschiedenen Namen (Fledermaus und Pilz) gemeinsam.",
    ["in_group"] = "Gibt true zurück, wenn das Objekt in dieser Gruppe ist.",
    ["self.group"] = "Die Gruppe des Objekts, als Text wie \"enemy\". Mit Leerzeichen getrennt kann es in mehreren Gruppen sein (\"enemy boss\").",
    ["spawn"] = "Erstellt eine Kopie eines Objekts (für Kugeln, Gegner usw.). Übergib einen Namen oder ein Objekt.",
    ["remove"] = "Entfernt ein Objekt.",
    ["hit"] = "true, wenn sich zwei Objekte überlappen (Rechteck-Kollision).",
    ["hit_circle"] = "true, wenn sich zwei Kreise überlappen.",
    ["change_scene"] = "Wechselt zu einer anderen Szene.",
    ["current_scene"] = "Gibt den Namen der aktuellen Szene zurück.",
    ["sound"] = "Spielt einen Soundeffekt ab. volume geht von 0 bis 1 (ohne Angabe 1). pitch ist die Tonhöhe (1 normal, 2 eine Oktave höher, 0.5 tiefer). Spielt man denselben Sound erneut, bricht der vorige nicht ab, sie überlagern sich (bis zu 9).",
    ["music"] = "Spielt Musik in Schleife ab.",
    ["stop_music"] = "Stoppt die Musik.",
    ["pause_music"] = "Pausiert die Musik an der aktuellen Stelle. resume_music() setzt dort fort. Ändert man währenddessen mit music die Lautstärke desselben Stücks, bleibt sie pausiert.",
    ["resume_music"] = "Setzt die mit pause_music() pausierte Musik an der Stelle fort, an der sie angehalten wurde.",
    ["music_time"] = "Gibt zurück, wie viele Sekunden im aktuellen Stück vergangen sind (0 ohne Stück). Zum Abstimmen von Rhythmusspielen oder Effekten auf die Musik.",
    ["width"] = "Gibt Breite und Höhe des Spielbildschirms zurück.",
    ["height"] = "Gibt die Höhe des Spielbildschirms zurück.",
    ["time"] = "Gibt die Sekunden seit dem Spielstart zurück.",
    ["fps"] = "Gibt die Bilder pro Sekunde zurück.",
    ["random"] = "Gibt eine ganze Zahl von a bis b zurück. random() allein liefert eine Kommazahl zwischen 0 und 1.",
    ["print"] = "Zeigt Werte unten links auf dem Bildschirm und im Log an. Praktisch, um nachzusehen, was passiert.",
    ["quit"] = "Beendet das Spiel.",
    ["if"] = "Führt Code nur aus, wenn die Bedingung wahr ist. Vergleiche mit == ~= < > <= >=.",
    ["for"] = "Wiederholt eine feste Anzahl von Malen.",
    ["while"] = "Wiederholt, solange die Bedingung wahr ist. Endet es nie, friert das Spiel ein, also Vorsicht.",
    ["local"] = "Erstellt eine Variable. Mit local ist sie nur in dieser Datei nutzbar.",
    ["function"] = "Erstellt deine eigene Funktion (Befehl).",
    ["math.floor"] = "Schneidet die Nachkommastellen ab und macht eine ganze Zahl daraus.",
    ["math.abs"] = "Gibt den Betrag zurück (die Zahl ohne Minuszeichen).",
    ["math.min"] = "Gibt den kleineren / größeren Wert zurück. Praktisch, um Dinge auf dem Bildschirm zu halten.",
    ["math.sin"] = "Damit lässt du etwas hin und her schwingen.",
    ["tostring"] = "Macht aus einer Zahl Text / aus Text eine Zahl.",
    ["ipairs"] = "Geht die Einträge einer Tabelle der Reihe nach durch.",
    ["table.insert"] = "Fügt zu einer Tabelle hinzu / entfernt aus einer Tabelle.",
    ["table.sort"] = "Sortiert eine Tabelle. Die Vergleichsfunktion liefert nur true, wenn a zuerst kommen soll (kein <=).",
    ["table.concat"] = "Verbindet die Texte und Zahlen einer Tabelle zu einem Text, mit sep dazwischen.",
    ["on_click"] = "Wird aufgerufen, wenn das Objekt angeklickt wird (drücken und loslassen, ohne zu bewegen). Praktisch für Schaltflächen.",
    ["on_mouse_enter"] = "Wird aufgerufen, wenn die Maus auf das Objekt kommt / es verlässt.",
    ["on_drag_start"] = "Wird beim Start des Ziehens / in jedem Frame während des Ziehens aufgerufen. Nur bei draggable = true.",
    ["on_drop"] = "Wird beim Ablegen aufgerufen. other ist das Objekt darunter (nil, wenn keins).",
    ["self.scale"] = "Größenfaktor (1 ist normal). Wächst und schrumpft um die Mitte.",
    ["self.alpha"] = "Deckkraft. 0 ist unsichtbar, 1 ist normal.",
    ["self.z"] = "Zeichenreihenfolge. Größere Werte liegen vorne und bekommen die Maus zuerst.",
    ["self.draggable"] = "Auf true setzen, um es mit der Maus zu ziehen. dragging ist nur während des Ziehens true.",
    ["self.hovered"] = "true, solange die Maus darüber ist (nur bei Objekten, die die Maus nutzen).",
    ["self.shadow"] = "Schatten sowie Randfarbe und -breite (Rechtecke und Bilder).",
    ["self.outline"] = "Umrissfarbe eines Textobjekts.",
    ["tween"] = "Ändert Werte sanft. Sekunden, Bewegungsart (\"out\", \"back\" ...) und die Fertig-Funktion sind optional.",
    ["after"] = "Führt die Funktion nach den angegebenen Sekunden einmal aus.",
    ["every"] = "Führt die Funktion alle X Sekunden immer wieder aus. Mit :stop() am Ergebnis anhalten.",
    ["bounce"] = "Lässt es kurz aufspringen. Gutes Feedback für Klicks.",
    ["stop_tweens"] = "Stoppt alle tweens dieses Objekts.",
    ["is_moving"] = "true, solange ein tween es bewegt.",
    ["ease"] = "Berechnet nur eine Bewegungskurve (t von 0 bis 1).",
    ["lerp"] = "Gibt einen Wert zwischen a und b zurück (a bei t = 0, b bei t = 1).",
    ["screen_effect"] = "Legt einen Effekt auf den ganzen Bildschirm: \"crt\" \"pixel\" \"vignette\" \"bloom\" \"wave\" \"rgb\" \"gray\" \"sepia\" \"invert\" \"blur\" \"dither\" \"green4\" \"onebit\" \"vhs\" \"grain\" \"glitch\" \"hurt\" \"night\" \"ink\". \"none\" entfernt ihn.",
    ["background_effect"] = "Zeigt einen bewegten Hintergrund: \"swirl\" \"waves\" \"dots\" \"stripes\" \"gradient\" \"stars\" \"fog\" \"grid\" \"checker\". \"none\" entfernt ihn.",
    ["shake"] = "Lässt den Bildschirm wackeln. Stärke (8) und Sekunden (0.3) sind optional.",
    ["flash"] = "Lässt den Bildschirm kurz in dieser Farbe aufblitzen.",
    ["fade_out"] = "Blendet den Bildschirm aus / wieder ein. Du kannst eine Funktion für das Ende übergeben.",
    ["fade_in"] = "Blendet von einem dunklen Bildschirm ein. Gut am Anfang einer Szene.",
    ["float_text"] = "Zeigt Text, der nach oben schwebt und verblasst. Gut für Punkte.",
    ["set_alpha"] = "Legt die Deckkraft für das, was du als Nächstes zeichnest, fest (0 bis 1). Danach wieder auf 1 setzen.",
    ["arrange_hand"] = "Legt Karten fächerförmig aus. Karten mit selected = true werden etwas angehoben.",
    ["arrange_row"] = "Reiht Dinge von links in einer Zeile auf.",
    ["arrange_grid"] = "Ordnet Dinge in einem Raster an.",
    ["shuffle"] = "Mischt die Reihenfolge einer Liste (zum Mischen eines Stapels).",
    ["pick"] = "Wählt zufällig einen Eintrag aus der Liste.",
    ["remove_from"] = "Nimmt diesen Eintrag aus der Liste.",
    ["contains"] = "true, wenn der Eintrag in der Liste ist.",
    ["object_at"] = "Gibt das vorderste Objekt an dieser Stelle zurück.",
    ["dragging_object"] = "Gibt das gerade gezogene Objekt zurück (nil, wenn keins).",
    ["send"] = "Ruft eine Funktion im Skript eines anderen Objekts auf.",
    ["particles"] = "Lässt an einer Stelle Partikel entstehen. Arten: \"explosion\" \"sparks\" \"smoke\" \"dust\" \"confetti\" \"hit\" \"magic\" \"fire\" \"bubbles\" \"hearts\". Farbe und Anzahl sind optional.",
    ["emitter"] = "Lässt ein Objekt ständig Partikel ausstoßen. :stop() hält es an. Hört auch auf, wenn das Objekt entfernt wird.",
    ["weather"] = "Lässt \"rain\" \"snow\" \"petals\" oder \"leaves\" über den ganzen Bildschirm fallen. Der zweite Wert ist die Menge (1 ist normal). \"none\" stoppt es.",
    ["impact"] = "Wackeln, Hitstop und Funken auf einmal. Mit mehr power kommt eine Schockwelle dazu.",
    ["hit_stop"] = "Hält das Spiel für die angegebenen Sekunden an, damit ein Treffer wuchtig wirkt (etwa 0.05 bis 0.1).",
    ["hit_flash"] = "Lässt ein Objekt kurz weiß (oder in der angegebenen Farbe) aufblitzen.",
    ["blink"] = "Lässt ein Objekt blinken. Gut für Unverwundbarkeit nach einem Treffer.",
    ["dissolve"] = "Das Objekt schmilzt weg und wird entfernt. Übergibst du eine Funktion, wird sie am Ende aufgerufen statt zu entfernen.",
    ["shockwave"] = "Eine Schockwelle breitet sich von einer Stelle aus. Größe, Stärke und Sekunden sind einstellbar.",
    ["darkness"] = "Dunkelt den Bildschirm ab (0 bis 1, 0 schaltet aus). Der zweite Wert ist die Farbe der Dunkelheit. Nur Stellen mit light oder self.light bleiben hell.",
    ["light"] = "Beleuchtet eine Stelle für ein Frame. Jedes Mal in update oder draw aufrufen. Mit flicker = 1 flackert es wie eine Flamme.",
    ["self.light"] = "Lichtradius. Bei darkness ist es um dieses Objekt herum hell. light_flicker = true lässt es flackern.",
    ["self.trail"] = "true (oder eine Anzahl) hinterlässt beim Bewegen ein Nachbild.",
    ["self.ui"] = "true zeichnet es über darkness und macht es auch für die Maus zum vordersten. Für Punkte und Knöpfe.",
  },
  err = {
    fullwidth = { "Vollbreite Zeichen haben sich eingeschlichen", "Wo ein Befehl oder Symbol stehen sollte, steht ein vollbreites Leerzeichen oder Symbol (etwa （ ） ＝ ”). Lua kann nur normale (halbbreite) Zeichen lesen.", "Tippe die vollbreiten Leerzeichen oder Symbole in dieser Zeile als normale Zeichen neu. Der Skript-Editor zeigt vollbreite Zeichen mit rotem Hintergrund." },
    call_nil_global = { "Es gibt keinen Befehl namens \"{name}\"", "Du hast {name}(...) aufgerufen, aber keine Funktion heißt so. Meist ist ein Tippfehler oder Groß-/Kleinschreibung schuld.", "Prüfe die Schreibweise. Ist es deine eigene Funktion, prüfe, ob function {name}() ... end oberhalb der Stelle steht, an der du sie aufrufst." },
    call_nil_field = { "Es gibt keine Funktion namens \"{name}\"", "Du hast etwas.{name}(...) aufgerufen, aber darin gibt es keine Funktion {name}.", "Prüfe die Schreibweise, den Unterschied zwischen . und : und ob das Objekt diese Funktion wirklich hat." },
    call_nil = { "Du hast etwas Leeres (nil) aufgerufen", "Was du als Funktion aufgerufen hast, war nil (leer).", "Prüfe die Schreibweise des aufgerufenen Namens und ob die Funktion existiert." },
    call_value = { "Du hast etwas aufgerufen, das keine Funktion ist", "Du hast ( ) hinter eine Zahl, einen Text oder etwas anderes gesetzt, das keine Funktion ist.", "Prüfe, ob eine Variable und eine Funktion denselben Namen haben." },
    index_nil = { "\"{name}\" ist leer (nil)", "Du wolltest etwas aus {name} holen, wie in {name}.xxx, aber {name} enthält nichts (nil). Das passiert oft, wenn find nichts findet.", "Sorge dafür, dass {name} einen Wert hat. Nutze das Ergebnis von find nur, wenn etwas gefunden wurde: if {name} then ... end." },
    index_nil_result = { "Du wolltest etwas aus nil holen", "Du hast etwas wie find(\"Name\").text geschrieben, aber kein Objekt dieses Namens wurde gefunden, also war es nil.", "Prüfe, ob der Objektname in der Szene genau dem Namen in find entspricht (auch Groß-/Kleinschreibung und Leerzeichen)." },
    find_nil = { "Kein Objekt namens „{name}\" gefunden", "find(\"{name}\") hat in der aktuellen Szene kein Objekt mit diesem Namen gefunden, nil zurückgegeben, und danach wollte der Code es benutzen.", "Prüfe, ob der Name in find genau mit der Liste „Objekte\" links übereinstimmt (Groß-/Kleinschreibung und Leerzeichen). Wenn das Objekt verschwinden kann, benutze es nur, wenn es da ist: if obj then ... end." },
    index_value = { "Du wolltest etwas aus etwas holen, das keine Tabelle ist", "Du hast .xxx oder [ ] auf eine Zahl oder einen Text angewendet.", "Lass dir mit print anzeigen, was in der Variable steckt." },
    arith_nil = { "Du hast mit einem leeren Wert (nil) gerechnet", "Einer der Werte in einer Addition oder Multiplikation war nil (leer). Das passiert oft bei einer Variable, die noch keinen Wert hat oder falsch geschrieben ist.", "Gib der Variable zuerst eine Zahl, zum Beispiel in start() (local speed = 300). Prüfe auch die Schreibweise." },
    arith_string = { "Du hast mit Text gerechnet", "Du rechnest mit einem Text wie \"10\", als wäre er eine Zahl.", "Wandle ihn zuerst mit tonumber(\"10\") in eine Zahl um. Zum Verbinden von Text nimm .. statt +." },
    arith_other = { "Du hast mit einem Wert gerechnet, mit dem man nicht rechnen kann", "Du addierst (o. Ä.) mit einer Tabelle oder mit true / false.", "Prüfe, was die Variablen in der Rechnung enthalten." },
    concat = { "Du wolltest mit .. etwas verbinden, das sich nicht verbinden lässt", "Einer der mit .. verbundenen Werte war nil oder eine Tabelle.", "Nur Zahlen und Texte lassen sich verbinden. Im Zweifel ist tostring(wert) sicher." },
    compare = { "Du hast Dinge verglichen, die sich nicht vergleichen lassen", "Du hast < oder > zwischen einer Zahl und nil oder einer Zahl und Text verwendet.", "Prüfe, ob beide Werte Zahlen sind. Ist einer nil, gib ihm zuerst eine Zahl." },
    compare_nil = { "Du hast einen leeren (nil) Wert verglichen", "Unter den Werten, die hier mit < oder > verglichen werden ({name}), war einer nil (leer). Das passiert oft bei einer Variable ohne Wert oder einem falsch geschriebenen Namen.", "Gib ihr vor dem Vergleich eine Zahl (zum Beispiel self.hp = 3 in start()). Prüfe auch die Schreibweise. Mit print siehst du, welcher Wert nil ist." },
    length = { "Du hast # auf etwas ohne Länge angewendet", "Was du mit # gemessen hast, war nil oder eine Zahl.", "# funktioniert bei Tabellen und Texten. Prüfe, ob ein Wert da ist." },
    end_missing_at = { "Ein end fehlt", "Das function / if / for, das in Zeile {name} beginnt, hat kein end, das es schließt.", "Schreibe end ans Ende des Blocks, der in Zeile {name} beginnt. Jedes function, if, for und while braucht ein end." },
    end_missing = { "Ein end fehlt", "Ein function / if / for hat kein end, das es schließt.", "Schreibe end ans Ende des Blocks. Jedes function, if, for und while braucht ein end. Saubere Einrückung hilft beim Finden." },
    end_extra = { "Es gibt zu viele end", "Ein end schließt nichts.", "Lösche das end in dieser Zeile oder prüfe, ob weiter oben ein if / function fehlt." },
    eof_expected = { "Da ist etwas zu viel", "Etwas steht dort, wo das Skript schon zu Ende sein sollte. Meistens sind es zu viele end.", "Prüfe die end und Symbole rund um diese Zeile." },
    op_assign = { "Lua kennt kein {name}", "\"{name}\" stammt aus anderen Sprachen und funktioniert in Lua nicht.", "Statt x {name} 1 schreibe x = x + 1 (genauso bei - * /)." },
    op_incr = { "Lua kennt kein ++", "1 addieren mit \"++\" funktioniert in Lua nicht.", "Schreibe x = x + 1 statt x++." },
    op_neq = { "\"Ungleich\" schreibt man ~=", "\"!=\" stammt aus anderen Sprachen und funktioniert in Lua nicht.", "Ändere if a != b then in if a ~= b then." },
    op_eq3 = { "„Gleich“ schreibt man ==", "„===“ stammt aus anderen Sprachen und funktioniert in Lua nicht.", "Ändere if a === b then in if a == b then." },
    op_ternary = { "Lua hat kein ? :", "„Bedingung ? A : B“ stammt aus anderen Sprachen und funktioniert in Lua nicht.", "Schreibe x = Bedingung and A or B (z. B. x = hp > 0 and \"OK\" or \"NEIN\"). Wenn A nil oder false sein kann, nimm if … then … else … end." },
    trailing_comma = { "Vor ) steht ein Komma zu viel", "Nach dem letzten Wert steht ein Komma, wie in f(a, b,). In Lua-Klammern darf nach dem letzten Wert kein Komma stehen.", "Lösche das letzte Komma: f(a, b). In einer Tabelle { } ist ein letztes Komma erlaubt." },
    op_brace = { "Lua benutzt keine { } für Blöcke", "Andere Sprachen fassen Blöcke in { }, Lua aber in „then ... end\", „do ... end\" und „function ... end\". { } ist nur für Tabellen da.", "Ändere function update(dt) { ... } in function update(dt) ... end und if a then { ... } in if a then ... end." },
    else_if = { "else if schreibt man als ein Wort: elseif", "Mit else if in zwei Wörtern beginnt im else ein neues if, und dann fehlt ein end.", "Ändere else if in elseif (ohne Leerzeichen)." },
    op_and = { "\"Und\" schreibt man and", "\"&&\" stammt aus anderen Sprachen und funktioniert in Lua nicht.", "Ändere if a && b then in if a and b then." },
    op_or = { "\"Oder\" schreibt man or", "\"||\" stammt aus anderen Sprachen und funktioniert in Lua nicht.", "Ändere if a || b then in if a or b then." },
    op_not = { "\"Nicht\" schreibt man not", "\"!\" stammt aus anderen Sprachen und funktioniert in Lua nicht.", "Ändere if !a then in if not a then." },
    index_key_nil = { "Der Tabellenschlüssel ist nil", "Bei tabelle[schlüssel] = wert ist der Schlüssel nil (nichts).", "Prüfe, ob die Variable für den Schlüssel einen Wert hat. Ein Tippfehler im Namen ergibt auch nil." },
    index_nan = { "Der Tabellenschlüssel ist NaN (keine Zahl)", "Bei tabelle[schlüssel] = wert ist der Schlüssel NaN, das aus einer Rechnung wie 0/0 kommt. NaN kann kein Schlüssel sein.", "Prüfe den Ausdruck, der den Schlüssel berechnet. Suche eine Division durch 0, etwa durch eine Breite oder Größe, die noch 0 ist (z. B. size in grid[math.floor(x / size)])." },
    div_zero = { "Division durch 0", "Du wolltest mit // oder % durch 0 teilen. Das geht nicht.", "Prüfe vor dem Teilen mit if, dass die Zahl nicht 0 ist." },
    then_eq = { "Zum Vergleichen == verwenden", "Du hast in einem if = verwendet. = heißt \"hineinlegen\", == heißt \"vergleichen\".", "Ändere if a = 1 then in if a == 1 then." },
    then_missing = { "Ein then fehlt", "if und elseif brauchen nach der Bedingung ein then.", "Prüfe, ob es die Form if Bedingung then ... end hat." },
    do_missing = { "Ein do fehlt", "for und while brauchen danach ein do.", "Prüfe, ob es die Form for i = 1, 10 do ... end hat." },
    unfinished_string = { "Ein Text ist nicht geschlossen", "Ein Text, der mit \" beginnt, wird vor dem Zeilenende nicht geschlossen.", "Setze \" ans Ende des Textes. Prüfe auch, dass es kein vollbreites ” ist." },
    paren_missing = { "Eine ) fehlt", "Eine mit ( geöffnete Klammer ist nicht geschlossen.", "Prüfe, ob es gleich viele ( und ) gibt." },
    brace_missing = { "Eine } fehlt", "Eine mit { begonnene Tabelle ist nicht geschlossen.", "Prüfe, ob es gleich viele { und } gibt. Trenne die Einträge darin mit ,." },
    eq_expected = { "Etwas ist falsch geschrieben", "Wo nach einem Namen ein = kommen sollte, steht etwas anderes. Meist ein falsch geschriebener Befehl oder vergessene ( ).", "Prüfe die Schreibweise des Befehls in dieser Zeile und ob er ( ) hat." },
    func_args = { "Bei einem Funktionsaufruf fehlen die ( )", "Ein Funktionsaufruf hat keine ( ).", "Setze ( ) hinter den Namen. Beispiel: jump() statt self:jump" },
    name_expected = { "Hier sollte ein Name stehen", "Nach local und function muss ein Name kommen. Namen dürfen nicht mit einer Ziffer beginnen oder Symbole enthalten.", "Beginne Namen mit einem Buchstaben oder _ (z. B. speed, enemy_count)." },
    malformed_number = { "Eine Zahl ist falsch geschrieben", "Sie lässt sich nicht als Zahl lesen, zum Beispiel weil Ziffern und Buchstaben aneinanderkleben.", "Schreibe Zahlen wie 1.5 oder 100. Namen dürfen nicht mit einer Ziffer beginnen." },
    unexpected_symbol = { "Etwas ist seltsam geschrieben", "Ein Symbol oder Wort steht an einer Stelle, an die es nicht gehört.", "Prüfe Klammern und Symbole in dieser und der vorherigen Zeile. Achte auch auf vollbreite Zeichen." },
    elif = { "Lua hat kein elif", "Pythons elif schreibt man in Lua elseif (ein Wort, ohne Leerzeichen zwischen else und if).", "Ändere elif zu elseif. Beispiel: if a then ... elseif b then ... end" },
    slash_comment = { "//-Kommentare gibt es in Lua nicht", "In Lua ist // die ganzzahlige Division (teilen und die Nachkommastellen weglassen). Deshalb wurden die Wörter nach // als Variable gelesen, und das hat den Fehler verursacht.", "Kommentare in Lua beginnen mit --. Beispiel: x = 1 -- Erklärung" },
    square_list = { "Listen macht man mit { }, nicht mit [ ]", "[1, 2, 3] ist eine Liste aus anderen Sprachen. In Lua macht man Tabellen mit { }.", "Schreibe sie mit { } wie { 1, 2, 3 }. Um einen Wert herauszuholen, nimm [ ] wie list[1] (gezählt wird ab 1)." },
    return_last = { "Nach return steht noch etwas", "In Lua muss return das Letzte in seinem Block sein (eine Funktion oder ein if). Nach dem return kommt noch etwas, deshalb hat Lua dort ein end erwartet.", "Verschiebe return in die letzte Zeile oder pack es in ein if, um früher abzubrechen: if Bedingung then return end" },
    stack_overflow = { "Eine Funktion ruft sich ständig selbst auf", "Eine Funktion hat sich immer wieder selbst aufgerufen und nie aufgehört.", "Prüfe, ob sich die Funktion selbst aufruft und ob es eine Bedingung gibt, die sie stoppt." },
    bad_escape = { "Ein \\ im Text ist falsch verwendet", "In \"...\" beginnt \\ einen Sondercode wie \\n (neue Zeile). Mit \"C:\\Users\" hält Lua bei einem unbekannten Code an.", "Schreibe zwei (\\\\) oder verwende / (zum Beispiel \"images/player.png\")." },
    unfinished_long = { "Ein [[ oder --[[ ist nicht geschlossen", "Ein langer Text, der mit [[ beginnt, oder ein langer Kommentar, der mit --[[ beginnt, hat kein schließendes ]].", "Füge das passende ]] zu dem [[ hinzu, das in der angezeigten Zeile beginnt." },
    break_outside = { "break steht außerhalb einer Schleife", "break verlässt eine for- oder while-Schleife vorzeitig, steht hier aber nicht in einer Schleife.", "Um eine Funktion vorzeitig zu beenden, verwende return. Um eine Schleife zu verlassen, schreibe break in for ... end." },
    no_int = { "Eine Kommazahl wurde übergeben, wo eine ganze Zahl nötig ist", "Ein Wert wie 1.5 wird verwendet, wo eine ganze Zahl nötig ist, etwa eine Anzahl oder Position.", "Runde mit math.floor(Wert) ab oder ändere die Rechnung, damit eine ganze Zahl herauskommt." },
    too_many_locals = { "Zu viele local-Variablen", "Eine Funktion (oder die äußere Ebene einer Datei) darf höchstens 200 local haben.", "Fasse zusammengehörige Werte in einer Tabelle zusammen (zum Beispiel local enemy = { x = 0, y = 0, hp = 3 }) und teile langen Code in Funktionen auf." },
    const_assign = { "Die Konstante \"{name}\" sollte geändert werden", "Eine mit <const> markierte local kann später nicht geändert werden.", "Entferne <const>, wenn du den Wert ändern willst." },
    concat_list = { "table.concat hat ein {name} bekommen", "table.concat kann nur Texte und Zahlen verbinden. Tabellen, nil und true/false gehen nicht.", "Prüfe vorher den Inhalt. Bei einer Objektliste baue zuerst eine Tabelle nur mit den Namen und gib diese weiter (z. B. names[#names+1] = o.name)." },
    sort_order = { "Die Vergleichsfunktion von table.sort ist falsch", "Die Funktion darf nur true liefern, wenn a vor b kommen soll. Mit <= oder >= oder immer true ist keine Reihenfolge möglich, daher dieser Fehler.", "Vergleiche mit < oder >, etwa function(a, b) return a.score > b.score end (gleiche Werte ergeben false)." },
    insert_args = { "Falsche Anzahl Werte für table.insert", "table.insert nimmt nur (Tabelle, Wert) oder (Tabelle, Position, Wert). Zwei oder mehr Werte auf einmal oder nur die Tabelle führen zu diesem Fehler.", "Füge einzeln ein (z. B. table.insert(list, a) table.insert(list, b)). Um x und y zusammen zu speichern, packe sie in eine Tabelle: table.insert(list, { x = 1, y = 2 })." },
    pos_bounds = { "Die Position für {name} liegt außerhalb der Tabelle", "Bei table.insert muss die Position 1 bis Länge+1 sein, bei table.remove 1 bis Länge. Eine größere Zahl oder 0 führt zu diesem Fehler.", "Zum Anhängen am Ende lass die Position weg: table.insert(list, v). Prüfe vor dem Entfernen die Länge mit #list." },
    bad_arg_nil = { "Bei \"{name}\" fehlt ein Wert", "Wert Nr. {arg}, der an {name}(...) übergeben wurde, ist nil (noch leer) oder fehlt. Meist ist ein Variablenname falsch geschrieben oder eine Variable wird benutzt, bevor sie einen Wert bekommt.", "Schau in der Befehlsliste nach, wie man {name} schreibt, und übergib alle nötigen Werte." },
    bad_arg = { "\"{name}\" hat einen Wert der falschen Art bekommen", "{name}(...) hat einen Wert der falschen Art bekommen, zum Beispiel Text statt einer Zahl.", "Schau in der Befehlsliste nach, wie man {name} schreibt." },
    bad_arg_range = { "Ein Wert für \"{name}\" liegt außerhalb des Bereichs", "Wert Nr. {arg} für {name}(...) hat die richtige Art (zum Beispiel eine Zahl), liegt aber außerhalb des nutzbaren Bereichs (eine negative oder zu große Zahl).", "Prüfe mit print, welchen Wert er hat, und halte ihn im nutzbaren Bereich." },
    for_number = { "Die Zahlen im for stimmen nicht", "In for i = a, b do ist a oder b keine Zahl (zum Beispiel nil).", "Prüfe, ob die Werte im for Zahlen sind." },
    for_syntax = { "Dieses for ist falsch geschrieben", "Das for von Lua schreibt man nicht wie for i = 1 to 10, for (i = 0; i < 10; i++), 1..10 oder for i in 10 aus anderen Sprachen.", "Zum Zählen schreibe for i = 1, 10 do … end (Anfang, Ende mit Komma). Um eine Tabelle durchzugehen, schreibe for i, v in ipairs(list) do … end." },
    for_table = { "Eine Tabelle steht direkt nach in", "In for _, o in find_all(\"Coin\") do steht die Tabelle (das Ergebnis von find_all oder find_group usw.) direkt nach in, daher kann Lua ihre Einträge nicht einzeln holen.", "Mit ipairs( ) umschließen: for _, o in ipairs(find_all(\"Coin\")) do. Zum Durchgehen einer Tabelle immer ipairs verwenden." },
    for_nil = { "Die Tabelle nach in ist nil", "In for _, v in ipairs(list) do (oder pairs) ist list noch leer (nil). Meist wurde die Tabelle nie angelegt oder der Variablenname ist falsch geschrieben.", "Lege die Tabelle an, bevor du sie benutzt: local list = {} . Wenn du das Ergebnis von find_all(\"Name\") benutzt, prüfe auch die Schreibweise des Namens." },
    local_fn_self = { "Eine lokale Funktion kann sich nicht selbst aufrufen", "Bei local {name} = function() ... end gibt es den Namen {name} erst nach dem end. Ein Aufruf von {name}() in der Funktion ruft daher ein {name} auf, das noch leer ist (nil).", "Schreibe stattdessen local function {name}() ... end . Dann kann die Funktion {name} auch von innen aufrufen." },
    for_count = { "Eine Tabelle wurde als for-Zahl verwendet", "In for i = 1, b do ist b eine Tabelle (z. B. das Ergebnis von find_all) statt einer Zahl.", "Mit # bekommst du die Anzahl: for i = 1, #list do. Zum Durchgehen der Einträge ist for _, o in ipairs(list) do einfacher." },
    plus_string = { "+ wurde mit Text verwendet", "In Lua addiert + nur Zahlen. Text und Zahl lassen sich nicht mit + verbinden, wie in \"Punkte: \" + score.", "Text verbindest du mit ..: \"Punkte: \" .. score. Wolltest du Zahlen addieren, prüfe, ob sich Text eingeschlichen hat (tonumber wandelt Text in eine Zahl um)." },
    random_empty = { "Der Bereich von random ist vertauscht", "In random(a, b) ist a größer als b (z. B. random(10, 1)), also gibt es keine Zahl zur Auswahl.", "Schreibe die kleinere Zahl zuerst: random(1, 10). Bei Variablen prüfe, dass a nicht größer als b wird." },
    method_global = { "{name} wird nicht mit : aufgerufen", "Du hast obj:{name}(...) geschrieben, aber {name} ist ein normaler Befehl, keine Funktion im Objekt.", "Übergib das Objekt als ersten Wert: {name}(obj) statt obj:{name}()." },
    endless_loop = { "Diese Schleife endet nie", "Eine while- oder repeat-Schleife lief 5 Sekunden lang weiter, daher wurde das Spiel angehalten (sonst würde das Fenster einfrieren).", "Prüfe, ob sich die Variable der Bedingung in der Schleife ändert (z. B. x = x + 1 in while x < 10 do). Bewegungen, die jedes Bild ein Stück weitergehen sollen, gehören in update(dt) statt in eine Schleife." },
    user_error = { "Dein Skript hat mit error angehalten", "", "Ein error(\"...\") (oder assert) aus deinem Skript wurde aufgerufen. Der Text oben ist die Meldung, die du selbst geschrieben hast. Wenn du hier nicht anhalten wolltest, prüfe die Bedingung und die Werte direkt vor dieser Zeile." },
    engine = { "Ein Spielbefehl hat ein Problem gemeldet", "", "Lies die Meldung und prüfe den Dateinamen oder den Wert. Pfade zu Bildern und Sounds schreibst du vom Projektordner aus (z. B. images/player.png)." },
  },
