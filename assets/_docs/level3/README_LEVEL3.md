# LOST FRAGMENT – Level 3: the pyramid tomb (desert)

Level 3 continues straight from the end of level 2: the old hero has thawed and now **follows the hero** through
the whole level. The level is a **pyramid tomb**, 36 × 26 tiles. The hero climbs it floor by floor in a zigzag,
from the bottom-left corner to the **sun altar room at the top**, right under the golden scarab gate of the facade.
Each floor has its own puzzle. Floor 4 is the adrenaline moment: **spiked walls close in from both sides**.
Two dark side caves left and right of the pyramid hold extra fragments.

The level ends when the hero walks through gate `Z` into the altar room. The ending (old hero gets his colors,
the choice) is a separate task and is not in this file.

Everything from levels 1 and 2 still applies: TILE 96, camera zoom 0.5, 3 lives, undo, death rewind,
message tablet, boulders, breakable blocks (bushes / snow), plates, doors.

Reference pictures: `level3_map.png` (clean), `level3_map_zones.png` (floors, plates, doors, route).

## 1. Start: continuing from level 2

- The hero starts at `S` (2, 24). The old hero stands on the tile next to him (3, 24), grey.
- On load, tablet: *"I'm coming with you. I want to see the light."*
- Load only if `GameState.old_hero_thawed == true`; if not (debug start), skip the old hero and the line.

## 2. The map

Save as `res://rooms/room3_tomb.map`. Coordinates are (x, y), row 0 at the top.

```
####################################
#..O..*...O...#------#.O....O..*...#
#O..K....O.X--#a-AA-a#K...X---....O#
#...........*.#a-AA-a#....*....K...#
##.##############ZZ##############.##
#O..K..O..#..C...--.O.K..#..O..K...#
#...*.....#....X---......#.........#
#.O..X--..####.###########-X---.O..#
#...O....K#......O...O...#.*.......#
#.........#.K......K....-#..K..O...#
###.###############N####F#######.###
#.O...#-.######..O..*...-.-..#O....#
#...K.#-.O-----.K.......O.-..#.K..*#
#..*..-.######-.....X-----...-.....#
#O....#..*....t.O..#....*.K..#..O..#
#.....#-r.....#....#..K....*.#.....#
#######E############################
####...O.O.O.......O.....O...*..####
####..*.............X-----......####
####...........K....O......*..K.####
####-q-K-----#..*........K.....-####
###N###-#-###O#################-####
#.O..*.#.#....-.O-----#....*.......#
#..K.....*...K.######-##-########..#
#-S--.......#---*--X-------#.....K.#
####################################
```

| Char | Meaning | Count |
| --- | --- | --- |
| `#` | tomb wall | – |
| `.` | cracked sandstone (breakable like bushes, holds boulders) | – |
| `-` | tomb floor | – |
| `O` | boulder | 34 |
| `K` | cactus | 22 |
| `*` | green fragment | 20 (15 needed) |
| `X` | scorpion | 8 |
| `q` `r` `t` | sun plates | 3 |
| `E` `F` | stone doors | 2 |
| `C` | main chest with the green diamond (13, 5) | 1 |
| `Z` | gate to the altar room (17, 4)–(18, 4) | 2 |
| `A` | sun altar 2 × 2, top-left (17, 2) – solid, decoration for now | 1 |
| `a` | Anubis statue 1 × 2, solid: (15, 2) and (20, 2) | 2 |
| `N` | message wall: (19, 10) and (3, 21) | 2 |
| `S` | hero start (2, 24) | 1 |

**Areas**

| Area | Tiles |
| --- | --- |
| Top (altar room) | x 15–20, y 1–3 |
| Floor 4 (closing walls) | x 11–24, y 5–9 |
| Floor 3 (mirage) | x 7–28, y 11–15 |
| Floor 2 (three boulders) | x 4–31, y 17–20 |
| Floor 1 (start) | x 1–34, y 22–24 |
| Side caves | everything else that is not wall; openings to floor 3 at (6, 13) and (29, 13) |

**Plate → door links.** A plate is pressed by the hero, the mirage or a boulder – never by scorpions or the
old hero. A door is open only while **all** its plates are pressed.

| Door | Plates | Who holds it |
| --- | --- | --- |
| `E` (7, 16) | `q` (5, 20) | boulder (floor 2) |
| `F` (24, 10) | `r` (8, 15) **and** `t` (14, 14) | mirage on `r` + boulder on `t`; also needs 15 fragments |

## 3. Floors and puzzles (intended solution)

The route was checked step by step in a simulation (boulders fall down, are pushed sideways onto empty floor,
crush cacti and scorpions). All 20 fragments are reachable.

| Floor | Direction | Puzzle |
| --- | --- | --- |
| 1 | → right | crush the exit cactus; drop a ledge boulder on a scorpion |
| 2 | ← left | fill two pits, push the third boulder onto `q` |
| 3 | → right | boulder onto `t`, mirage on `r`, run to `F` |
| 4 | ← then middle | walls close in; chest, then gate `Z` |
| Caves | – | optional: 8 fragments |

1. **Floor 1 – crush the cactus.** The start area's only exit (13, 23) is a cactus. Break (13, 22) from the left
   and step back: boulder (13, 21) falls, crushes the cactus and drops into the pocket (13, 24).
2. **Floor 1 – boulder on the scorpion.** Go up to the ledge (14–21, 22) and push boulder (16, 22) east until it
   drops through the hole (21, 23) into the corridor below; time it to land on the scorpion. Then push it east along
   the corridor and leave up through (24, 23). Stairs to floor 2 at (31, 21).
3. **Floor 2 – three boulders.** Drop C (9, 17) into pit (9, 21) and B (7, 17) through the cactus (7, 20) into
   pit (7, 21). Then drop A (11, 17) into the lane and push it **west** 6 times onto `q` (5, 20).
   Pushed before the pits are filled, A falls in; one tile too far, it is stuck in corner (4, 20). Door `E` opens.
4. **Floor 3 – two plates.** Push boulder (9, 12) east 5 times along the ledge: it drops through (14, 13) onto `t`
   (14, 14). Stand on `r` (8, 15), wait about 2 s, then run over the ledge to `F` (24, 10) – 24 tiles.
   `F` opens while the mirage stands on `r`.
5. **Floor 4 – closing walls.** See section 5.
6. **Side caves** (openings (6, 13) and (29, 13)) hold 8 fragments among boulders, cacti and scorpions.
   The player needs most of them to have 15 before floor 4.

## 4. Mechanics

**Cracked sandstone `.`** – same as bushes/snow: breaks when the hero walks in, holds boulders until broken.

**Cactus `K`**
- Solid. Walking into it = lose a life (same as other hazards, with the death rewind).
- A falling boulder destroys it and keeps falling. Pushing a boulder into a cactus is not possible.

**Scorpion `X`**
- Same logic as the level 1 snake: walks right, 1 cell every 6 ticks, turns at any obstacle
  (walls, cracked sandstone, cacti, boulders, doors, chest). Walks only on floor `-`.
- Touching it = lose a life. A falling boulder kills it.

**Mirage**
- A see-through copy of the hero that repeats the hero's moves `MIRAGE_DELAY` later (start with 5 s = 100 ticks).
- Store the hero's tile every tick in a history buffer; the mirage stands on `history[now - MIRAGE_DELAY]`.
- It presses plates, nothing else (no collision, cannot be hurt). Draw it with alpha 0.5 and a slight shimmer.
- `MIRAGE_DELAY` must stay longer than the 24-tile run from `r` to `F` (tune in testing).

```gdscript
const MIRAGE_DELAY := 100   # ticks
var history: Array[Vector2i] = []
func _on_tick() -> void:
	history.append(hero.cell)
	if history.size() > MIRAGE_DELAY:
		mirage.cell = history[history.size() - 1 - MIRAGE_DELAY]
		mirage.visible = true
```

**Old hero (follower)**
- Follows **one tile behind**, grey (`old_hero_grey_idle_1/2`, `old_hero_grey_walk_1..4`, flip when walking left).
- No collision, no lives, cannot be hurt; boulders, cacti, scorpions and the spiked walls ignore him.
- **Never presses plates** (otherwise he opens doors one step after the hero and breaks the mirage puzzle).
- Each time the hero enters a new tile, he moves to the tile the hero just left. If that tile is blocked
  (door closed, boulder fell in), he jumps to it with a 0.2 s fade. He never gets stuck.
- On death rewind or undo he goes back with the hero (store his tile in the same snapshot).

**Plates and doors** – closed doors are solid; open = floor. A boulder on a plate keeps it pressed for good.
If a door closes on the hero, push him back to the tile he came from.

## 5. Floor 4: closing spiked walls

When the hero steps through `F` onto (24, 9), door `F` slams shut for good and two spiked walls start moving in.
The hero has to get the green diamond from the chest in the far-left corner and reach gate `Z` in the middle
before the walls meet. There is no other way out.

- **Entry rule:** `F` lets the hero through only with **15+ fragments**; otherwise tablet
  *"The door will not move. Find more fragments."* So the room can never be entered in a state that cannot be won.
- On entering, tablet *"The walls are moving!"* (warning icon); music switches to a fast drum loop.
- Left wall starts in column x 10, right wall in x 25 (rows y 5–9). Every `WALL_STEP = 2.5` s each moves one
  column inward: left = 10 + n, right = 25 − n.
- Each step: tween the wall 96 px over 0.3 s, small screen shake (0.15 s), stone grind sound. After the tween every
  tile of that column (y 5–9) becomes wall.
- Anything in a swallowed column is destroyed (sand, boulders, cacti, scorpions, fragments, the chest).
  The hero there loses a life and floor 4 restarts from (24, 9) with walls, chest and boulders reset.
- The old hero is never crushed: if his tile is swallowed he jumps to the hero's previous tile.

| Step n | Time | Left wall | Right wall | Lost |
| --- | --- | --- | --- | --- |
| 1 | 2.5 s | x 11 | x 24 | entry tile (24, 9) |
| 3 | 7.5 s | x 13 | x 22 | **chest (13, 5)** – room cannot be won any more |
| 5 | 12.5 s | x 15 | x 20 | scorpion corridor (15–18, 6) starts closing |
| 7 | 17.5 s | x 17 | x 18 | **gate Z columns** – room closed |

**Intended run (about 25 tiles):** (24, 9) → left along the bottom row, breaking sand under the boulders at
(21, 8) and (17, 8) so they fall behind the hero → (14, 8) → up through the gap (14, 7) → (13, 6) → open the chest
above → right along row 6 past the scorpion → (17, 5) → gate `Z` (17, 4).

**Main chest `C` (13, 5)** – reward `diamond_green_big` (green glow), sets `has_key_diamond`, tablet
*"The gate is open. Run!"*. Gate `Z` opens at once. When the hero passes `Z`, the walls stop, `Z` closes behind
him, music calms down. **The level ends here**: hand over to the ending scene (separate task).

## 6. Look

- **Walls** are already lightened in the files; use them as they are.
- **Wall tile choice:** `tomb_wall_1..3` (~84%), `tomb_wall_glyph_1` (~10%), `tomb_wall_paint_1/2` (~6%, only
  deep inside wall masses); wall with floor above → `tomb_wall_top_1..3`.
- **Side caves are darker:** every tile outside the pyramid area gets `modulate = Color(0.62, 0.6, 0.58)`.
- **Pyramid outline:** a `Line2D` along the stepped edge, 10 px, color `#ECBE5A`, over a darker 18 px line
  `#3C220A`. Points in tiles (×96 for px): (0,22) (3,22) (3,17) (6,17) (6,11) (10,11) (10,5) (14,5) (14,1)
  (22,1) (22,5) (26,5) (26,11) (30,11) (30,17) (33,17) (33,22) (36,22).
- **Top facade** above row 0: `tomb_facade_repeat` repeated across the width, `tomb_facade_gate` centred over
  the altar (x 17–18).
- **Sunbeams:** soft light patches `Color(1, 0.93, 0.67, 0.27)` with blurred edges on the altar room, the middle of
  floor 3, floor 2 and the start.
- Background behind the map `#281808`. Music: warm desert theme; fast drums on floor 4.

## 7. Assets (folder `assets/`, 96 × 96 px unless noted)

| Use | File(s) |
| --- | --- |
| `#` walls | `tomb_wall_1..3`, `tomb_wall_glyph_1`, `tomb_wall_paint_1/2`, `tomb_wall_top_1..3` |
| `-` floor | `tomb_floor_1..4` |
| `.` cracked sandstone | `tomb_crack_1..4` |
| `O` boulder | `tomb_boulder` |
| `K` cactus | `cactus_1`, `cactus_2` |
| `X` scorpion | `scorpion_1/2` (walk frames) |
| plates | `sun_plate`, `sun_plate_pressed` |
| doors | `tomb_door_closed`, `tomb_door_open` |
| chest | `tomb_chest_closed`, `tomb_chest_open` |
| `Z` gate | `altar_gate_closed` |
| `A` altar | `tomb_altar_2x2` (192 × 192) |
| `a` Anubis | `anubis_tile` (96 × 192) |
| `N` message | `tomb_wall_paint_1` |
| spiked walls | `spike_wall_face_right` (left wall), `spike_wall_face_left` (right wall), `spike_wall_body` |
| facade | `tomb_facade_repeat`, `tomb_facade_gate` |
| mirage | `mirage_hero_1/2` |
| old hero | `old_hero_grey_idle_1/2`, `old_hero_grey_walk_1..4` |
| fragments / diamond | `fragment_green_*`, `diamond_green_big` + `_shine_1..4` |
| spare decoration | `pharaoh_tile` (96 × 192), `pot_tile` – not on this map |

## 8. Build order and checklist

1. Load `room3_tomb.map` with the tomb tiles; facade, cave tint, pyramid outline, sunbeams.
2. Start: old hero next to the hero + his tablet line.
3. Cacti and scorpions.
4. Plates `q r t`, doors `E F` (with the 15-fragment rule on `F`).
5. Mirage and the old hero follower.
6. Floor 4: door slam, spiked walls, column swallow, room reset.
7. Chest with the green diamond, gate `Z`, level end hand-off.

- [ ] Level starts with the old hero next to the hero and his line
- [ ] All 20 fragments reachable
- [ ] Floor 1: boulder crushes the exit cactus; ledge boulder kills the scorpion
- [ ] Floor 2: A pushed before the pits are filled falls in; A on `q` opens `E`
- [ ] Floor 3: `F` opens only with boulder on `t` + mirage on `r`
- [ ] `F` refuses the hero with fewer than 15 fragments
- [ ] Floor 4: walls move every 2.5 s, swallow columns, crush the hero and reset the room
- [ ] Gate `Z` opens with the diamond; walls stop when the hero passes it
- [ ] Old hero follows, never presses plates, never gets crushed or stuck; rewind/undo moves him too
