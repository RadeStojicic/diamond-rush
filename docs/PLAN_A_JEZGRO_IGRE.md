# PLAN A — Jezgro igre (grana `feat/core`)

> **Za Claude koji ovo izvršava:** radiš sa Developerom A. Prvo pročitaj `docs/00_PROCES_I_UGOVORI.md` (ugovori, zone, raspored).
> Tvoj posao je **igra koja radi sa sivim kvadratima**: mreža, junak, kamenje, dijamanti, okretanje sobe, undo, zmija, tri sobe.
> Meniji, priča, zvuk, efekti, prodavnica i plaćanje **nisu tvoji** (Developer B). Ti samo emituješ signale iz `EventBus`-a i nudiš `LevelAPI`.
> Developer A nema puno iskustva: radi korak po korak, posle svakog koraka igra mora da se pokrene, objasni šta si uradio u 2–3 rečenice i commit-uj.
> Detaljna pravila originala su u `docs/Diamond_Rush_Mechanics_Spec.docx`. Ovaj plan ih već prilagođava našoj igri. Gde se razlikuju, **važi ovaj plan**.

---

## 0. Tvoja zona (smeš da menjaš)
`scenes/level/*`, `scripts/sim/*`, `scripts/level/*`, `levels/*.txt`, `levels/*.json` (strukturu; tekst poruka je u `texts.json` kod B), ubacivanje pločica/objekata/junaka iz `assets/`.
Ne diraj: `project.godot` (osim na sync tački uz dogovor), `scripts/autoload/*` (samo čitaš; novi signal u `event_bus.gd` dodaješ samo uz najavu B-u), `scenes/ui/*`, `backend/*`.

## 1. Arhitektura (zašto ovako)

Logika igre je **čista simulacija bez Godot čvorova** (`RefCounted` klase u `scripts/sim/`). Godot scena samo crta stanje i šalje unos.
Razlozi: undo i „smrt“ su samo kopija stanja (`duplicate`), okretanje sobe je samo preslikavanje niza, a pravila se lako testiraju.

```
scripts/sim/
  sim_types.gd      # enum Kind, Floor, konstante smerova
  sim_object.gd     # class_name SimObject: id, kind, cell, dir, progress, wobble, roll_dir, moved_this_tick, data
  sim_state.gd      # class_name SimState: grid, floor, meta, objects, hero, brojači; duplicate_deep()
  room_loader.gd    # txt + json -> SimState
  sim.gd            # class_name Sim: tick(state, input) -> Array[events]; sva pravila
  sim_rotation.gd   # okretanje podataka za 90°
scripts/level/
  level_controller.gd  # koren level.tscn: 20 Hz petlja, unos, undo stek, LevelAPI, emitovanje EventBus signala
  grid_renderer.gd     # Sprite2D po objektu/zidu, glatko klizanje, okretanje sobe (tween)
scenes/level/
  level.tscn           # LevelController > RoomPivot > RoomContainer (pločice/objekti) ; HeroSprite (VAN pivota) ; Camera2D
  debug_level.tscn     # instancira level.tscn i odmah zove load_room("room1")
```

### Model podataka (preporuka)
```gdscript
# sim_types.gd
enum Kind { EMPTY, WALL, DIRT, BOULDER, DIAMOND, SNAKE, ICE, BIG_DIAMOND }
enum Floor { NONE, ROT_CW, ROT_CCW, EXIT }

# SimState
var grid: PackedInt32Array      # N*N, id objekta u ćeliji ili -1. Index = x + y*N
var floor: PackedByteArray      # N*N, Floor
var meta: Array[String]         # N*N, id poruke na zidu ili ""  (okreće se sa sobom)
var objects: Dictionary         # id -> SimObject  (zidovi i lijane su takođe objekti, radi jednostavnosti)
var hero := { cell, facing, progress, turn_ticks, push_charge, hold_ticks, on_rot_block_used }
var diamonds_total: int; var diamonds_collected: int; var exit_open: bool
var tick: int
```
Zidovi i lijane mogu biti objekti (jednostavnije crtanje i okretanje) ili poseban sloj. Bitno je da **sve što se okreće bude u nizovima indeksiranim ćelijom**.

## 2. Petlja (20 Hz) i crtanje

```gdscript
# level_controller.gd
var acc := 0.0
func _process(delta):
	if busy_rotating or dead_timer > 0: ...   # vidi sekcije 6 i 7
	acc += delta
	while acc >= Consts.TICK:
		var events := sim.tick(state, read_input())
		_emit(events)            # pretvara sim događaje u EventBus signale
		acc -= Consts.TICK
	renderer.draw(state, acc / Consts.TICK)   # interpolacija klizanja
```
- `progress` objekta ide od `STEP_TICKS` (4) do 0. Ćelija se menja **odmah** na početku koraka; crtanje pomera sprite unazad: `pos = cell*48 - dir*48*(progress - alpha)/STEP_TICKS` (glatko klizanje).
- Renderer: jedan `Sprite2D` po objektu (144 ćelije max, nema potrebe za TileMap-om, a TileMap bi otežao okretanje). Mapa `id -> Sprite2D`; novi objekti se prave, uklonjeni brišu.
- Dok nema grafike: zid = tamnosiv kvadrat, lijane = zelen, kamen = siv krug, dijamant = cijan romb, zmija = crven, led = svetloplav 2×2, R/L = žut sa strelicom, X = braon (otvoren = beo okvir), junak = beo kvadrat.

## 3. Redosled rada (svaki korak = nešto što se može igrati)

### Blok 1 (h1–4): Mreža i junak
1. `room_loader.gd`: čita `levels/room1.txt` (12×12) i `room1.json`. Greška ako red nema 12 znakova (ispiši broj reda). `I` mora biti 2×2.
2. Napravi `levels/room1.txt` za testiranje (zidovi okolo, malo lijana, 2 kamena, 3 dijamanta, P, X).
3. Renderer: sivi kvadrati, soba centrirana u 1280×720.
4. **Kretanje junaka** (pravila iz originala):
   - 4 smera, bez gravitacije, bez dijagonala.
   - Novi potez počinje tek kad je prethodni završen (`progress == 0`). Pamti se samo **jedan** poslednji pritisnut smer.
   - **Okretanje u mestu:** ako junak miruje i pritisnut smer ≠ smer gledanja → samo se okrene (3 tika, bez pomeranja). Držanje tastera onda hoda. Ako već hoda, promena smera je odmah.
   - Držanje tastera = hoda neprekidno.
   - Zid/zmija/led/kamen kad nije guranje = blokira; junak se samo okrene.
5. Debug: F1 = prikaži koordinate ćelija, **F5 = ponovo učitaj sobu iz fajla** (da dizajneri brzo testiraju raspored), F6 = sledeća soba.

**Gotovo kad:** junak hoda po sobi glatko, ne prolazi kroz zidove.

### Blok 2 (h4–8): Lijane, dijamanti, izlaz, padanje
1. **Lijane:** ulazak u lijane je dozvoljen; lijana nestaje **jedan tik kasnije** (emit `dirt_cut`). Kamen iznad tada kreće da pada dok junak još klizi unutra. To je klasična opasnost i namerno je tako.
2. **Dijamant:** sakuplja se kad se junak i dijamant preklope (ista ćelija, ili dijamant pada u junakovu ćeliju). Emit `diamond_collected(cell, collected, total)`.
3. **Izlaz:** kad su svi dijamanti skupljeni → `exit_open = true`, emit `exit_opened`. Junak koji završi korak na otvorenom `X` → emit `room_completed(room_id)`, isključi unos.
4. **Padanje** (kamen i dijamant):
   - Skeniranje svakog tika: **redovi odozdo nagore, kolone sleva nadesno**; svaki objekat najviše jednom po tiku (`moved_this_tick`).
   - Ako je `progress > 0`: smanji za 1, ništa drugo.
   - Ako je ćelija ispod prazna (nema objekta) **i junak nije u njoj** → pomeri dole, `progress = 4`, `dir = down`, `fall_count += 1`.
   - Pod (`R`, `L`, `X`) se računa kao prazno za padanje. Izuzetak: zatvoren `X` je prazan; otvoren `X` takođe (jednostavnije).
   - Kad padanje stane na nešto: emit `object_landed(cell, kind)` (B pušta tresenje i prašinu).
   - Konstantna brzina, bez ubrzanja.

**Gotovo kad:** iseci lijane ispod kamena → kamen padne; skupi 3 dijamanta → izlaz se otvori → uđi → `room_completed` u konzoli.

### Blok 3 (h8–12): Kotrljanje, guranje, kamen na junaku
1. **Kotrljanje:** objekat koji miruje na drugom **okruglom** objektu (kamen ili dijamant) koji takođe miruje, pokušava da se otkotrlja **prvo levo, pa desno**.
   - Strana važi ako su i bočna ćelija i ćelija dijagonalno ispod nje prazne, i junak nije u bočnoj ćeliji.
   - Pre pomeranja kratko „klackanje“ (3–4 tika, `wobble`), da igrač vidi šta će se desiti. Ako se tokom klackanja ćelija ispod oslobodi → pada pravo dole. Ako junak uđe u bočnu ćeliju → otkazuje se.
   - Pomeranje u stranu (`progress = 4`); ako je ispod nove ćelije prazno, sledećeg tika nastavlja da pada (izgleda kao dijagonala).
   - **Ne kotrlja se** sa zida, lijana, zmije, junaka, leda.
2. **Guranje:** samo levo-desno (gore-dole = samo okretanje).
   - Ćelija iza kamena mora biti prazna.
   - Upiranje: `push_charge` se puni na 7 svakog tika kad junak miruje; svaki pokušaj guranja ga smanjuje; kamen krene na **7. uzastopnom** pokušaju. Dok se taster drži, sledeća guranja idu bez čekanja.
   - Kamen i junak se pomeraju istog tika (junak ulazi u staru ćeliju kamena). Emit `boulder_pushed`.
   - Gurnut kamen bez podloge pada čim završi klizanje (tako se kamen „baca“ sa ivice).
   - Dijamant se ne gura, sakuplja se.
3. **Kamen i junak** (kod nas nema srca, sve je „smrt“ sa premotavanjem):
   - Kamen **koji već pada** i završi korak tako da je junak ispod → **smrt** (`hero_died("crushed")`).
   - Kamen **koji miruje** nikad ne kreće da pada u junakovu ćeliju. Ako junak stoji ispod kamena i ne pomera se: `hold_ticks` broji do 40 (2 s), animacija `hold`; ako istekne → smrt. Brojač se resetuje kad se junak pomeri.
   - Dijamant koji padne na junaka = sakupljen.

**★ Sync 1 (h12):** soba 1 je igriva bez okretanja. Merge u `main`.

### Blok 4 (h12–18): Okretanje sobe, undo, restart, smrt
Ovo je **glavna mehanika igre**. Detalji u sekciji 6 (okretanje) i 7 (undo i smrt).
1. Blok `R` (↻) i `L` (↺) na podu.
2. Undo stek (Z), restart sobe (R taster), smrt → premotavanje 3 poteza.
3. Napravi u `room1.txt` primer zagonetke iz dizajn dokumenta: dijamant visoko na desnom zidu, junak seče lijane, skloni se od kamena, stane na ↻, soba se okrene, desni zid postaje pod, dijamant padne pored junaka.

**★ Sync 2 (h18): TEST ZABAVE.** Svi iz tima probaju sobu 1. Ako nije zabavno, menjaju se zagonetke, ne mehanika.

### Blok 5 (h18–26): Zmija, led, sobe 2 i 3, poruke
1. **Zmija (`E`):**
   - Patrolira **levo-desno po ekranu**, 1 polje za 7 tikova. Kad je blokirana (bilo šta osim praznog), stane jedan korak pa se okrene.
   - Zmija nema gravitaciju. Lijane su za nju zid (tako je ograđujemo).
   - Dodir sa junakom (ista ćelija, ili susedne ćelije dok se preklapaju u pikselima: `|dx| < 48 && |dy| < 48` po nacrtanoj poziciji) → `hero_died("snake")`.
   - Kamen koji **pada** i uđe u ćeliju zmije odozgo → zmija umire (emit `snake_killed`), kamen nastavlja.
   - Posle okretanja sobe zmija opet patrolira levo-desno po ekranu (njen smer se resetuje na levo ili desno). Jednostavno i predvidivo.
2. **Blok leda (`I`, 2×2):** statičan, blokira sve. Kad kamen koji **pada** završi korak na bilo kojoj gornjoj ćeliji leda (led je ispod kamena) → sve 4 ćelije leda nestaju, emit `ice_broken(gornja_leva_ćelija)`. Kamen nastavlja da pada. B na tom mestu pravi pikselastog originala.
3. **Veliki dijamant (`D`, soba 3):** ne pada (statičan), crta se veći. Dok nisu skupljeni svi obični dijamanti, blokira. Posle toga, ulazak u njega → emit `final_diamond_touched`, isključi unos. Soba 3 nema `X`.
4. **Poruke na zidovima:** loader stavlja `id` iz `roomN.json` u `meta` sloj (okreće se sa sobom). Posle svakog koraka junaka: ako je neka ćelija sa porukom na udaljenosti ≤ 1 (i dijagonalno) → `message_nearby(id)` jednom; kad se udalji → `message_left(id)`. Tekst prikazuje B.
5. **Sobe 2 i 3:** rasporedi po tabeli iz dizajn dokumenta (soba 2: zmija + 2 kamena + led + 3 dijamanta + 1–2 bloka; soba 3: 2 bloka R i L, gomila kamenja, 4 dijamanta + D, 1–2 zmije). Prvi rasporedi su grubi, doteruju se posle sync-a 3 sa pričom.
   Primer zagonetke sobe 2: zmija patrolira ispred leda, iznad nje kamen na lijanama; sečenje lijana spusti kamen pored zmije, tek posle okretanja kamen se otkotrlja na zmiju i dalje na led.
6. `load_room(id)` mora da radi više puta zaredom (B menja sobe): očisti sprite-ove, resetuj undo stek, emit `room_loaded`.

**★ Sync 3 (h26):** sve tri sobe igrive, B povezuje tok od naslova do kraja.

### Blok 6 (h26–36): Grafika i osećaj
1. Ubaci pločice po temi (`theme` iz json-a): `assets/tiles/<tema>/<tema>_wall_1..4.png` (nasumična varijanta po ćeliji, ali stabilna: `hash(x,y)`), lijane, pozadina 576×576 iza pločica.
2. Objekti: kamen (vrti se dok se kotrlja/pada bočno: `rotation += ...`), dijamant, zmija (4 frejma + zgnječena), R/L (L = preslikan R), izlaz zatvoren/otvoren, led 96×96, D 96×96.
3. Junak: `AnimatedSprite2D` sa `Skins.get_hero_frames()` i `Skins.get_hero_material()`; slušaj `EventBus.skin_changed` i zameni frejmove. Stanja: `idle`, `walk` (horizontalno), `climb` (vertikalno), `push`, `hold`, `win`. Mali poskok pri hodu (scale/offset) je lep dodatak.
4. Tresenje kamere 0.15 s pri `object_landed` za kamen (ili B, dogovorite se; preporuka: **A radi tresenje kamere jer je kamera A-ova**).
5. Doterivanje zagonetki sa timom; svaka soba ~1 minut za novog igrača.

**★ Sync 4 (h36): FEATURE FREEZE.**

### Blok 7 (h36–48): Bagovi i build
- Prođi kontrolnu listu (sekcija 9). Daj igru ljudima van tima i gledaj gde zapnu (ne pomaži im).
- Probni export za Windows na h40, finalni na h44.

## 4. Unos
```gdscript
func read_input() -> Dictionary:
	var d := Vector2i.ZERO
	# poslednji pritisnut ima prednost; dovoljno je: proveri pressed redom i zapamti just_pressed kao prioritet
	...
	return { "dir": d, "undo": Input.is_action_just_pressed("undo"), "restart": Input.is_action_just_pressed("restart_room") }
```
`undo` i `restart` obrađuje `LevelController`, ne `Sim`. Unos se ignoriše kad je `set_input_enabled(false)`, tokom okretanja i tokom smrti.

## 5. Signali (pretvaranje sim događaja)
`Sim.tick` vraća niz događaja tipa `{ "type": "dirt_cut", "cell": Vector2i(3,4) }`. `LevelController._emit` ih pretvara u `EventBus.<signal>.emit(...)`. Imena i parametri su tačno kao u ugovoru 7.2. **Nemoj dodavati parametre postojećim signalima.**

## 6. Okretanje sobe (detaljno)

**Okidač:** junak **završi korak** na `R` ili `L`, i nije upravo okrenuo sobu sa tog bloka (`on_rot_block_used`). Zastavica se briše kad junak siđe sa bloka. Okretanje se ne dešava dok se junak samo okreće u mestu na bloku.

**Čekanje da se sve smiri:** okretanje počinje tek kada nijedan objekat nema `progress > 0`, nijedan se ne klacka i nijedan ne bi počeo da pada sledećeg tika (proveri „suvim“ prolazom). Dok se čeka, junakov unos je isključen. Zmije se ne čekaju (one stalno hodaju); zmija se samo pauzira tokom okretanja.

**Redosled:**
1. Emit `rotation_warning(cell, clockwise)`. Isključi unos. Čekaj `ROT_WARN_TIME` (0.5 s). B pušta sjaj bloka i zvuk, ti tresi kameru blago.
2. Emit `rotation_started(clockwise)`. **Vizuelno:** `RoomPivot` je postavljen u centar junakove ćelije; `RoomContainer` (pločice, objekti, original koga kači B) je dete pivota pomereno za `-centar_junaka`. Tween `RoomPivot.rotation` od 0 do `+PI/2` (↻) ili `-PI/2` (↺) za `ROT_TIME` (0.35 s), `EASE_IN_OUT`. `HeroSprite` je **van pivota** i ne okreće se, zato ostaje uspravan i na mestu.
3. Posle tween-a: **okreni podatke** u `sim_rotation.gd`: za svaki indeks napravi nove nizove `grid`, `floor`, `meta` gde je `nova[GridMath.rotate_cell(c, cw)] = stara[c]`; ažuriraj `cell` svakog objekta i junaka. Zmijama resetuj smer na levo/desno.
4. Vrati `RoomPivot.rotation = 0`, nacrtaj sve na novim ćelijama (sprite-ovi na novim pozicijama, bez klizanja). Pivot ostaje gde jeste, pa junak nije mrdnuo na ekranu.
5. Emit `rotation_finished(clockwise)`. Uključi unos. Sledeći tikovi: kamenje i dijamanti sami padaju ka novom „dole“ po običnim pravilima.
6. **Kamera:** posle okretanja soba može delimično da izađe van ekrana. Glatko (0.3 s) pomeri `Camera2D` tako da soba bude centrirana. Ako ovo izgleda čudno na testu, rezervna opcija: okretati oko centra sobe (junak se tada pomeri sa sobom ali ostaje uspravan).

**Undo snimak se pravi pre koraka koji je doveo junaka na blok**, pa jedan Z vraća i okretanje.

## 7. Undo, restart i „smrt“

- **Undo stek:** pre svakog prihvaćenog koraka junaka (ne okretanja u mestu) → `stack.push(state.duplicate_deep())`. Max 300 snimaka.
  - `duplicate_deep()` mora kopirati nizove i **svaki SimObject** (inače undo deli objekte sa trenutnim stanjem: najčešći bag).
- **Z:** ako je stek prazan, ništa. Inače `state = stack.pop()`, ponovo nacrtaj bez klizanja, emit `undo_performed(hero_cell)`.
- **R taster:** ponovo učitaj sobu iz početnog snimka, isprazni stek, emit `room_restarted(hero_cell)`.
- **Smrt:** emit `hero_died(cause)`, zamrzni sim na `DEATH_FX_TIME` (1.2 s; animacija `die` / glitch se pušta do kraja). Zatim:
  - `cause == "crushed"` (kamen pao na junaka ili su istekle 2 s držanja): soba se pokreće ispočetka (`restart_room()`, emit `room_restarted`), junak gubi život. Pri `crushed` igra se `die` bez crvene nijanse.
  - ostale smrti (zmija, voda): vrati stanje od pre 3 poteza (`stack` pop 3 puta, ili najstariji ako ih ima manje), emit `rewound(hero_cell)`.
  - 3 života (vodič za Sobu 1); na 0 soba se učitava ponovo („Try again“).
- **Zaglavljen igrač:** pošto postoje Z i R, automatsko otkrivanje zaglavljivanja iz originala se ne radi.

## 8. LevelAPI (obavezno, ugovor 7.4)
Implementiraj sve funkcije iz ugovora do **sync-a 1** (makar osnovno), jer B na njih kači HUD i čestice. `restart_room()` radi isto što i taster R. `is_ice_intact()` vraća da li u mreži još postoji `ICE`. `play_hero_animation(anim)` pušta animaciju i zaključava je dok je unos isključen (renderer je tada ne prepisuje sa `idle`). `get_room_container()` vraća `RoomContainer` (dete pivota), tako da sve što B tu doda (original koji prati) se okreće sa sobom.

## 9. Kontrolna lista (testiraj pre sync-a 4)
Kretanje i guranje
- [ ] Iz mirovanja novi smer prvo okrene junaka; držanje onda hoda; promena smera tokom hoda je odmah.
- [ ] Potez kreće tek kad je prethodni završen; pamti se samo jedan unapred pritisnut smer.
- [ ] Guranje: prvo guranje posle 7 tikova upiranja; držanjem se nastavlja bez čekanja; svaki tik mirovanja vraća čekanje.
- [ ] Nema guranja gore-dole; guranje u zid/objekat ne radi.
- [ ] Gurnut kamen bez podloge pada čim završi klizanje.

Padanje i kotrljanje
- [ ] Konstantna brzina; kamen iz mirovanja nikad ne pada u junakovu ćeliju.
- [ ] Kamen koji već pada i stigne na junaka = smrt.
- [ ] Stajanje ispod kamena 2 s = smrt; pomeranje resetuje brojač.
- [ ] Kotrljanje prvo levo, pa desno; obe ćelije (bočna i dijagonalno ispod) moraju biti prazne; ne kotrlja se sa lijana/zida/zmije/junaka.
- [ ] Lijane nestaju tik posle ulaska; kamen iznad kreće dok junak još klizi.
- [ ] Dijamant koji padne na junaka se sakupi.

Okretanje
- [ ] Okretanje čeka da sve stane; tokom okretanja nema unosa.
- [ ] Posle okretanja sve teško pada ka novom dole; junak ne pada.
- [ ] Za drugo okretanje junak mora sići sa bloka i ponovo stati.
- [ ] Z posle okretanja vraća sobu u stanje pre okretanja.
- [ ] Okretanje 4× u istom smeru vraća sobu u početni raspored (test za `rotate_cell`).
- [ ] Poruke na zidovima i led 2×2 ostaju ispravni posle okretanja.

Zmija, led, kraj
- [ ] Zmija se okreće kad je blokirana; dodir = smrt; kamen koji pada je ubije.
- [ ] Kamen koji padne na led ga razbije, `ice_broken` jednom.
- [ ] D blokira dok nisu skupljeni svi dijamanti; posle toga `final_diamond_touched`.
- [ ] `load_room` tri puta zaredom ne ostavlja stare sprite-ove.

## 10. Šta NE radiš (namerno izostavljeno iz originala)
Srca i životi, checkpoint-i, alati (čekić, kuka), eksplozivi, vrata/ključevi/ploče, voda, mapa sveta, sistem buđenja ćelija (soba je mala, skeniraj celu svaki tik), zamrzavanje van ekrana. Ako ostane vremena posle h36, **ne dodaješ ništa**, nego testiraš.

## 11. Ako kasniš (seci ovim redom)
1. Klackanje pre kotrljanja → kotrlja se odmah.
2. Piksel-preklapanje za zmiju → samo ista ćelija.
3. Druga zmija u sobi 3.
4. Animacija kamera recentriranja → odmah skok.
Nikad ne seci: okretanje, undo, tri sobe, led u sobi 2, D u sobi 3.
