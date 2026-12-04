# SAVE FILE — Proces rada i ugovori (zajedničko za oba developera)

> **Za Claude koji ovo čita:** ovo je zajednički dokument za dva developera koji paralelno prave istu igru u Godot-u za 48h.
> Pročitaj ceo ovaj fajl, pa onda SAMO svoj plan:
> - Developer A (jezgro igre) → `PLAN_A_JEZGRO_IGRE.md`
> - Developer B (meni, priča, prodavnica, Payten plaćanje) → `PLAN_B_META_I_PLACANJE.md`
>
> Pravila koja nikad ne kršiš:
> 1. Menjaš samo fajlove iz **svoje zone** (sekcija 5). Ako ti treba promena u tuđoj zoni, napiši developeru šta treba, ne menjaj sam.
> 2. Ugovori iz sekcije 7 (signali, API-ji, format sobe) se **ne menjaju bez dogovora oba developera**. Dodavanje novog signala je ok ako se javi drugom; menjanje ili brisanje postojećeg nije.
> 3. `project.godot` se menja samo u bootstrap-u i na sync tačkama, i to se najavi.
> 4. Igra mora uvek da se pokrene na `main` grani. Ne merge-uj ništa što ruši pokretanje.

---

## 1. Šta pravimo (ukratko)

**SAVE FILE** (radni naziv): PC remake igre Diamond Rush (2006) u Godot-u. 2D puzzle-avantura, 3–4 minuta, tri sobe 12×12 polja (džungla, led, memorija). Junak kopa lijane, gura kamenje, skuplja dijamante. **Nova mehanika:** kad stane na blok za okretanje, cela soba se okrene za 90° i sve teško padne u novom smeru; junak ostaje uspravan. Priča: junak je nova verzija lika iz stare igre, sreće zaleđenog pikselastog originala i na kraju bira ko ostaje.

**Dodatak za hakaton:** kupovina skinova za junaka preko Payten Payment Gateway-a (test okruženje).

Izvorni dokumenti (u repou u `docs/`):
- `SAVE_FILE_kako_izgleda_igra.docx`: dizajn igre, priča, sobe, raspored rada (dizajnerski dokument)
- `Diamond_Rush_Mechanics_Spec.docx`: tačna pravila originala (padanje, kotrljanje, guranje...)
- `CitMit-Hackaton.pdf`: Payten API dokumentacija

## 2. Tim i podela

| Ko | Uloga | Grana |
|---|---|---|
| Developer A | Jezgro igre: mreža, fizika kamenja, junak, okretanje sobe, undo, zmija, sobe | `feat/core` |
| Developer B | Sve oko igre: backend + Payten plaćanje, prodavnica skinova, meniji, HUD, tok igre, priča (uvod, poruke, original, kraj), efekti, zvuk | `feat/meta` |
| Dizajner 1 | Junak, pikselasti original, skinovi, UI, logo | šalje fajlove |
| Dizajner 2 | Pločice i pozadine tri sobe, objekti, čestice; muzika/zvuk po dogovoru | šalje fajlove |

## 3. Tehnologije

- **Godot 4.x, GDScript** (bez C#, da nema .NET build-a). **Svi moraju imati istu verziju Godot-a**, proverite broj na početku.
- Rezolucija prozora: **1280×720**, soba je 12×12 × 48 px = 576×576, centrirana.
- **Backend za plaćanje:** Node.js 20+ i Express, u folderu `backend/` (samo Developer B). Payten ne podržava CORS i dozvoljava samo komunikaciju server–server, a lozinka trgovca ne sme da bude u igri, zato ide preko našeg servera.
- Git i GitHub, jedan repo.
- **Odmah na početku** skinite Godot *Export Templates* (veliki su), da prvi probni `.exe` export ne čeka na download.

## 4. Raspored 48h i sync tačke

Sat 0 = početak hakatona. Na svakoj **sync tački** (★): oba developera merge-uju `main` u svoju granu, pa svoju granu u `main` (PR), zajedno pokrenu igru 10 minuta, i dogovore sledeći blok. Traje najviše 20 minuta.

| Sati | Developer A (jezgro) | Developer B (meta + plaćanje) | Dizajneri |
|---|---|---|---|
| 0–1 | **★ Bootstrap zajedno** (sekcija 6) | **★ Bootstrap zajedno** | Stil, junak skica |
| 1–4 | Mreža, učitavanje sobe, sivi kvadrati, kretanje junaka | Backend: Payten SESSIONTOKEN radi iz curl-a/skripte | Junak + pločice džungle |
| 4–8 | Lijane, dijamanti, izlaz, padanje | Backend: povratak sa plaćanja, porudžbine, entitlements | Džungla gotova |
| 8–12 | Kotrljanje, guranje, kamen na junaku | Godot: SaveData, Skins, ShopService, ekran prodavnice (sivo) | Junak animacije |
| **12** | **★ Sync 1:** soba 1 igriva bez okretanja; kupovina skina radi od igre do Payten-a i nazad | | Probni export `.exe` |
| 12–18 | Okretanje sobe, undo, restart, „smrt“ i premotavanje | Naslovni ekran, pauza, HUD, tok soba, AudioManager | Led: pločice, blok leda |
| **18** | **★ Sync 2: TEST ZABAVE.** Da li je okretanje zabavno? Ako nije, menjamo zagonetke, ne mehaniku. | | |
| 18–26 | Zmija, blok leda, blok ↺, sobe 2 i 3, poruke u sobi | Uvodni tekst, poruke na zidu, pikselasti original koji prati, ekran izbora + 2 kraja + špica | Memorija, pikselasti original |
| **26** | **★ Sync 3:** cela igra od naslovnog ekrana do kraja, sa sivim/delimičnim grafikama | | |
| 26–36 | Ubacivanje grafike, animacije junaka, tresenje, doterivanje zagonetki | Efekti (glitch, čestice, raspadanje u piksele), plaćanje: greške, bonus (ako se izabere) | Skinovi, UI, čestice, naslovni ekran |
| **36** | **★ Sync 4: FEATURE FREEZE.** Posle ovoga nema novih funkcija, samo popravke i grafika. | | |
| 36–44 | Bagovi, testiranje sa ljudima van tima | Bagovi, poliranje UI, demo skripta za plaćanje | Popravke |
| **44** | **★ Sync 5: CODE FREEZE.** Finalni build, rezervna kopija, snimak demo-a. | | |
| 44–48 | Prezentacija, rezervni video | Prezentacija, rezervni video plaćanja | Prezentacija |

## 5. Git workflow, struktura repoa i vlasništvo fajlova

### Grane
- `main`: uvek radi. Menja se samo na sync tačkama (ili hitna popravka uz dogovor).
- `feat/core`: Developer A.
- `feat/meta`: Developer B.
- Commit često (bar na sat vremena), poruke na engleskom ili srpskom, kratke: `core: boulder rolling left-first`.

### `.gitignore` (u bootstrap-u)
```
.godot/
*.tmp
export/
backend/node_modules/
backend/.env
backend/data/*.json
```
Commit-uju se `*.import` i `*.uid` fajlovi (Godot ih koristi za reference).

### Struktura i vlasnik (A = jezgro, B = meta, ZAJ = zajedničko)
```
project.godot                  ZAJ (samo bootstrap/sync)
CLAUDE.md                      ZAJ
docs/                          ZAJ (planovi, izvorni dokumenti)
scenes/
  main.tscn                    B   (koren igre, tok scena)
  level/level.tscn             A   (soba: mreža, junak, renderer)
  level/debug_level.tscn       A   (pokretanje jedne sobe bez menija)
  ui/*.tscn                    B   (naslov, pauza, HUD, prodavnica, kraj, špica)
  story/*.tscn                 B   (uvod, original koji prati)
scripts/
  autoload/event_bus.gd        ZAJ (bootstrap; posle samo DODAVANJE signala uz najavu)
  autoload/grid_math.gd        ZAJ (bootstrap)
  autoload/consts.gd           ZAJ (bootstrap)
  autoload/save_data.gd        B
  autoload/skins.gd            B   (A samo čita API)
  autoload/shop_service.gd     B
  autoload/audio.gd            B
  autoload/texts.gd            B
  sim/*.gd                     A   (čista logika, bez Node-ova)
  level/*.gd                   A   (kontroler sobe, renderer, kamera sobe)
  ui/*.gd, story/*.gd, fx/*.gd B
shaders/                       B (glitch, palette swap, sivi original) — A može dodati svoje uz najavu
levels/room1.txt ... room3.txt A (raspored)   ← dizajneri/priča predlažu izmene preko A
levels/room1.json ...          A čita, B popunjava tekst poruka (vidi 7.5)
data/texts.json                B
assets/                        dizajneri šalju; A ubacuje pločice/objekte/junaka, B ubacuje UI/zvuk/fontove/skinove
backend/                       B
```

**Scene (`.tscn`) imaju tačno jednog vlasnika.** Godot scene se jako teško merge-uju, nikad ih ne menjajte obojica.

## 6. Bootstrap (sat 0–1, zajedno, na jednom računaru, pa push na `main`)

1. Napraviti GitHub repo, `.gitignore`, folder strukturu iz sekcije 5, `docs/` sa izvornim dokumentima i ovim planovima.
2. Napraviti Godot projekat u korenu repoa. Podesiti: prozor 1280×720, `stretch mode = canvas_items`, `aspect = keep`, pozadina crna, **Texture filter = Nearest** (zbog pikselastog originala; glatke slike i dalje izgledaju ok na 1:1).
3. **Input Map** (sve akcije odmah, da se `project.godot` posle ne dira):
   - `move_up` (↑, W), `move_down` (↓, S), `move_left` (←, A), `move_right` (→, D)
   - `undo` (Z), `restart_room` (R), `pause` (Esc), `confirm` (Enter, Space)
   - `debug_reload` (F5), `debug_next_room` (F6), `debug_overlay` (F1)
4. **Autoload-i** (sve odmah registrovati, makar kao prazni stub-ovi, redosled ovaj):
   `Consts`, `GridMath`, `EventBus`, `Texts`, `SaveData`, `Skins`, `ShopService`, `Audio`
5. Napisati `event_bus.gd`, `grid_math.gd`, `consts.gd` tačno kao u sekciji 7.
6. Stub `skins.gd` koji vraća podrazumevani `SpriteFrames` (sivi kvadrat sa animacijama iz 7.3), da A može odmah da radi.
7. Prazna `scenes/main.tscn` (B) i `scenes/level/level.tscn` (A). Glavna scena projekta: `main.tscn`. A pokreće `debug_level.tscn` direktno (F6 u editoru: „Run Current Scene“).
8. `CLAUDE.md` u korenu:
   ```
   Pročitaj docs/00_PROCES_I_UGOVORI.md, pa svoj plan (A ili B). Menjaj samo fajlove iz svoje zone.
   Ugovori (EventBus, LevelAPI, Skins API, format sobe) se ne menjaju bez dogovora.
   ```
9. Commit `bootstrap`, push na `main`, svako napravi svoju granu.

## 7. Ugovori između grana (NE MENJATI bez dogovora)

### 7.1 `scripts/autoload/consts.gd`
```gdscript
extends Node
const N := 12                 # soba je N×N
const TILE := 48              # px
const TICK_HZ := 20           # simulacija 20 puta u sekundi
const TICK := 1.0 / TICK_HZ
const STEP_TICKS := 4         # junak/kamen/dijamant pređu 1 polje za 4 tika (200 ms)
const SNAKE_STEP_TICKS := 7
const PUSH_CHARGE_TICKS := 7  # upiranje pre prvog guranja (~350 ms)
const HOLD_TICKS := 40        # junak drži kamen iznad glave 2 s, pa biva zgnječen
const ROT_WARN_TIME := 0.5    # sjaj bloka pre okretanja (s)
const ROT_TIME := 0.35        # trajanje animacije okretanja (s)
const DEATH_FX_TIME := 1.2    # koliko sim čeka posle smrti (animacija die / glitch do kraja)
const DEATH_REWIND_MOVES := 3 # posle smrti vraćamo 3 poteza; smrt od kamena (crushed) = restart sobe
const ROOMS := ["room1", "room2", "room3"]
```

### 7.2 `scripts/autoload/event_bus.gd`
A **emituje** signale iz prvog bloka; B ih **sluša** (HUD, zvuk, efekti, priča). B emituje drugi blok.
`Vector2i` ćelije su **trenutne koordinate u mreži** (posle okretanja se menjaju; vidi `GridMath.rotate_cell`).
```gdscript
extends Node

# ---- Emituje A (jezgro) ----
signal room_loaded(room_id: String)
signal hero_moved(from_cell: Vector2i, to_cell: Vector2i)
signal hero_turned(dir: Vector2i)
signal dirt_cut(cell: Vector2i)
signal object_landed(cell: Vector2i, kind: int)          # kind = Consts/Sim kind (BOULDER, DIAMOND)
signal boulder_pushed(from_cell: Vector2i, to_cell: Vector2i)
signal diamond_collected(cell: Vector2i, collected: int, total: int)
signal exit_opened(cell: Vector2i)
signal rotation_warning(cell: Vector2i, clockwise: bool) # počinje sjaj od 0.5 s
signal rotation_started(clockwise: bool)
signal rotation_finished(clockwise: bool)                # podaci su već okrenuti
signal hero_died(cause: String)                          # "crushed" | "snake"
signal rewound(hero_cell: Vector2i)                      # posle smrti ili undo; stanje vraćeno
signal undo_performed(hero_cell: Vector2i)
signal room_restarted(hero_cell: Vector2i)
signal snake_killed(cell: Vector2i)
signal ice_broken(origin_cell: Vector2i)                 # gornja leva ćelija bloka leda 2×2
signal message_nearby(msg_id: String)                    # junak je na 1 polje od poruke
signal message_left(msg_id: String)
signal final_diamond_touched()                           # soba 3, veliki dijamant
signal room_completed(room_id: String)                   # junak ušao na otvoren izlaz

# ---- Emituje B (meta) ----
signal skin_changed(skin_id: String)
signal purchase_state_changed(order_id: String, state: String)  # "waiting" | "paid" | "failed" | "cancelled"
signal game_paused(paused: bool)
```

### 7.3 Skins API (B pravi, A koristi za crtanje junaka)
```gdscript
# scripts/autoload/skins.gd
signal skin_changed(skin_id)                     # isto i preko EventBus.skin_changed
func get_hero_frames() -> SpriteFrames           # trenutno izabran skin
func get_hero_material() -> Material             # null ili ShaderMaterial (palette swap); A ga postavi na sprite
```
`SpriteFrames` **uvek** ima ove animacije (imena tačno ovako): `idle`, `walk`, `climb`, `push`, `hold`, `win`.
Junak je nacrtan kako gleda **udesno**; levo = `flip_h = true` (radi A).

### 7.4 LevelAPI (A pravi u `scripts/level/level_controller.gd`, B poziva)
`level.tscn` koren ima skriptu `LevelController` sa:
```gdscript
func load_room(room_id: String) -> void
func get_hero_cell() -> Vector2i
func cell_to_global(cell: Vector2i) -> Vector2         # centar ćelije u globalnim koordinatama (za čestice, HUD let)
func get_room_container() -> Node2D                    # čvor koji se okreće sa sobom; B tu kači original koji prati
func get_hero_node() -> Node2D                          # sprite junaka (B: treperenje u sobi 3, raspadanje na kraju)
func set_input_enabled(enabled: bool) -> void           # B gasi kontrole tokom uvoda/kraja
func get_diamonds() -> Vector2i                         # (sakupljeno, ukupno)
func restart_room() -> void                             # isto kao taster R (B zove iz menija pauze)
func is_ice_intact() -> bool                            # da li blok leda još postoji (B: posle undo ukloni originala ako je led vraćen)
func play_hero_animation(anim: String) -> void          # B na kraju igre pušta "win"; A ne menja animaciju dok je unos isključen
```
Pauza: B radi `get_tree().paused = true`. Level je `PROCESS_MODE_PAUSABLE`, UI je `PROCESS_MODE_ALWAYS`.

### 7.5 Format sobe
Fajl `levels/roomN.txt`: tačno 12 redova po 12 znakova.

| Znak | Značenje | Sloj |
|---|---|---|
| `#` | zid | objekat |
| `.` | lijane / sneg / prah (seče se ulaskom) | objekat |
| `-` | prazno | — |
| `O` | kamen | objekat |
| `*` | dijamant | objekat |
| `E` | zmija | objekat |
| `I` | blok leda sa originalom, **uvek 2×2** (4 znaka `I`) | objekat |
| `D` | veliki dijamant (soba 3, kraj igre) | objekat |
| `P` | početak junaka (ćelija je prazna) | — |
| `R` | blok za okretanje u smeru kazaljke ↻ | pod |
| `L` | blok za okretanje suprotno ↺ | pod |
| `X` | izlaz (zatvoren dok se ne skupe svi dijamanti) | pod |

Fajl `levels/roomN.json` (dodatni podaci; A ga čita i stavlja u meta-sloj koji se okreće sa sobom):
```json
{
  "theme": "jungle",
  "messages": [
    { "x": 3, "y": 1, "id": "r1_msg_cut" },
    { "x": 9, "y": 4, "id": "r1_msg_block" }
  ]
}
```
`x, y` su koordinate **zida** na kom je poruka u početnom rasporedu. `id` je ključ u `data/texts.json` (B). `theme` je `jungle` | `ice` | `memory`.

### 7.6 `scripts/autoload/grid_math.gd`
```gdscript
extends Node
# Okretanje ćelije kad se soba N×N okrene za 90°. U Godot-u (y nadole) pozitivna rotacija = smer kazaljke.
func rotate_cell(c: Vector2i, clockwise: bool, n: int = Consts.N) -> Vector2i:
	return Vector2i(n - 1 - c.y, c.x) if clockwise else Vector2i(c.y, n - 1 - c.x)
const DIRS := { "up": Vector2i(0, -1), "down": Vector2i(0, 1), "left": Vector2i(-1, 0), "right": Vector2i(1, 0) }
```

## 8. Ugovor sa dizajnerima

- Pločica 48×48 PNG, providna pozadina. Pozadina sobe 576×576. Sve gledano sa strane, svetlo gore levo.
- Imena malim slovima: `<tema>_<stvar>_<broj>.png`, npr. `jungle_wall_1.png`, `ice_dirt_2.png`, `hero_walk_3.png`.
- Folderi: `assets/tiles/<jungle|ice|memory>/`, `assets/objects/`, `assets/hero/<skin_id>/`, `assets/original/`, `assets/ui/`, `assets/fx/`, `assets/audio/music/`, `assets/audio/sfx/`, `assets/fonts/`.
- **Junak:** `idle` 2 frejma, `walk` 4, `climb` 2, `push` 2, `hold` 1, `win` 1 = 12 frejmova, gleda udesno.
- **Skinovi:** da ne crtamo 12 frejmova po skinu, predlog je 1 podrazumevani + 2 skina koji su samo druga paleta (radi shader, nula dodatnog crtanja) + po želji 1 ručno crtan skin. Odluka do sata 18.
- Rokovi: džungla + junak do h8 (A ubacuje u h26–36, ali ranije je bolje), led do h18, memorija + original do h26, UI/skinovi/čestice do h32, sve do h36.

## 9. Šta se seče ako kasnimo (prvo odozgo)

1. Ukrasi (lijane koje vise, kristali)
2. Junak treperi u sobi 3
3. Dve zmije u sobi 3 → jedna
4. Raspadanje u piksele → obično bledenje
5. Original koji prati → pojavljuje se samo na kraju
6. Bonus plaćanje (sačuvana kartica / pretplata) → ostaje samo obična kupovina skina

**Nikad se ne seče:** okretanje sobe, tri sobe, uvodni tekst, zaleđeni original u sobi 2, kraj sa izborom, **jedna kupovina skina preko Payten-a od početka do kraja**.

## 10. Otvorena pitanja (rešiti do h18)

- [ ] Ime igre i ime junaka
- [ ] Jezik: engleski, srpski ili oba (`texts.json` podržava oba bez dodatnog posla)
- [ ] Zmija ili šiljci u sobi 3
- [ ] Koji skinovi i cene u RSD
- [ ] Model plaćanja: samo jednokratna kupovina, ili i „brza kupovina sačuvanom karticom“ (CIT/MIT), ili „Retro Pass“ pretplata (vidi plan B, sekcija 3 „Faza 6“)
