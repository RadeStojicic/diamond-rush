# 03 — Next phase: Sync 2 → Sync 3 (both developers), agreed 2026-12-04

> **For the Claude reading this:** this is the work plan for the next phase. It **wins over** `01_CORE_PROPOSAL.md`,
> `02_META_NOTES.md` and both PLAN files wherever they differ. Read `CLAUDE.md`, then this file, then only your
> own section (§3 for Developer A, §4 for Developer B). Work one task at a time, in the order given; at the end
> of each task: tests pass, the game runs, show the diff summary and a commit message, **wait for the user's OK**.
> When a task is done, change its Status cell in this file to **done** (the only edit to this shared file
> allowed outside a sync point: your own rows' Status cells).

## 1. Where we are (main = 385bf88 + feat/core 639a0a7)

| Area | State |
| --- | --- |
| Core (A) | M0–M11 done, plus rotation chambers, ice block, big diamond, wall messages, secret passages, chests. Room 1 is the designer's guide map (`levels/room1.txt`, 36×26): 15 neon fragments + blue key diamond open the gate, hidden chest, friend snake, water escape, rotation room with an outside plate, 3 lives. A bot test plays it start to finish (`tests/test_room1_playthrough.gd`). Boulder death restarts the room; snake/water death rewinds 3 moves |
| Meta (B) | Payten backend, shop, SaveData, Skins done (B1–B3). `main.tscn` flow, title, pause, HUD, ending, credits, transition exist. Hero animations incl. push, hold, die are in |
| Missing | Room 2 and room 3 levels; HUD for fragments/key/lives; real dialog UI; "Try again" screen; story intro; most texts for room 1; audio; designer's wall-decoration art |

The designer's guide for room 1 is `docs/SAVE_FILE_uputstvo_za_programere_Godot.docx` (texts, audio list, HUD, intro).

## 2. Rules for this phase (no conflicts)

1. **Branches:** A works only on `feat/core`, B only on `feat/meta`. Nobody commits to `main` directly.
2. **File ownership** (unchanged from `CLAUDE.md`, repeated so nobody guesses):

| Owner | Files |
| --- | --- |
| **A only** | `scripts/sim/**`, `scripts/level/**`, `scenes/level/**`, `levels/**`, `tests/**`, `assets/tiles/**`, `assets/objects/**` |
| **B only** | `backend/**`, `scenes/main.tscn`, `scenes/ui/**`, `scenes/story/**`, `scripts/ui/**`, `scripts/story/**`, `scripts/fx/**`, `shaders/**`, `data/**` (incl. `data/texts.json`), `assets/hero/**`, `assets/ui/**`, `assets/audio/**`, autoloads `save_data`, `skins`, `shop_service`, `audio`, `texts` |
| **Shared (sync points only)** | `project.godot`, `scripts/autoload/{consts,grid_math,event_bus,display}.gd`, `docs/**` (except Status cells, see header), `CLAUDE.md` |

3. **Texts:** A never writes player-visible sentences into code. A uses text ids and `Texts.t(id)`; B owns
   `data/texts.json` and adds every id listed in §5.3 (sr + en). Until an id exists, `Texts.t` returns the id,
   which is fine for testing.
4. **Talking across the line:** A never builds UI screens; B never changes level rules or levels. If you need
   something from the other side, write the exact function/signal/id in your message to the user and keep
   working with a stub (emit the signal by hand from a debug key, or return a fixed value).
5. **Shared-file changes in this phase are listed in §5 and done by the named developer at the named sync,
   nowhere else.** Everything else waits for Sync 3.

## 3. Developer A — core (feat/core)

| # | Task | Done when | Status |
| --- | --- | --- | --- |
| A1 | **Sync 2 contract move** (see §5.1): move the room-1 signals from `LevelController` to `EventBus`; `get_diamonds()` returns `(collected, needed)` (15 for room 1, today it returns 18 = the HUD bug); add `get_lives()`, `has_key()`, `get_fragments_needed()`; `ESCAPE_LINES` and the gate hint / "Try again" banner use text ids (§5.3) | Tests updated and green; B's HUD shows x/15 after undo too; announced to B | **done** 2026-12-05 (signals stay on `LevelController`, see §5.1) |
| A2 | **Room 1 UX from playtest:** (a) the start cave is sealed by the water escape, so a player who triggers the friend first can never reach the right half: add a wall message near the crack (`r1_msg_crack`) that says to explore first, **or** give a one-way way back (designer decides; default = message); (b) make (27,7) reachable without blocking the way back; (c) the plate turns the chamber on every step: show the plate glowing while the chamber can turn | Playthrough bot still finishes; a fresh player (not us) finishes room 1 without help | (a)+(b) **done** 2026-12-05: way back over the top instead of a message ((23,5) is a bush, column 34 free of boulders; story-first bot test); (c) open |
| A3 | **Room 2 (ice)** level: `levels/room2.txt/.json`, uses the ice block and the rules we have; if the designer has no guide, A drafts ~30×20 and sends a screenshot for approval | Loads from `room1` exit via B's flow; bot playthrough test like room 1 | |
| A4 | **Room 3 (memory)** level with the big diamond as the ending trigger (`final_diamond_touched`) | Bot playthrough test; touching the big diamond starts B's ending | **done** 2026-12-05 as the designer's **pyramid tomb** (`assets/_docs/level3/README_LEVEL3.md`): cacti, scorpions, sun plates and doors, the mirage, the old hero following, the closing spiked walls; it ends at gate Z with `room_completed` (the last room, so B's flow shows the ending), not the big diamond; bot playthrough `test_room3_playthrough.gd` |
| A5 | **Art hooks:** wall-decoration package (brick/window/carved/roots, stone door, crack, plate, hidden-chest wall) loaded from `assets/tiles/jungle/` when the files exist, placeholders otherwise; list exact file names for the designer in `assets/_docs/WALLS.md` | Dropping the files in shows them without code changes | |
| A6 | **Polish + edge cases:** resolution sweep (1366×768, 1080p, 1440p, 21:9), long-frame/catch-up, undo through rotation/water/friend, performance on the big map | No regressions; notes in `01_CORE_PROPOSAL.md` | |

Order: A1 first (B waits on it), then A2 → A3 → A4; A5 whenever the designer delivers; A6 last.

## 4. Developer B — meta (feat/meta)

| # | Task | Done when | Depends on | Status |
| --- | --- | --- | --- | --- |
| B4a | **HUD for room 1:** fragments `x/15` (from `diamond_collected` and `get_diamonds()`), key slot (lights up on `key_collected`), 3 hearts (`lives_changed`), the reward flying to the HUD (A's fly-to point: top-left fragments, top-centre key, see §5.2) | Matches the guide's HUD section; correct after undo, rewind, restart | A1 (until then: connect to the signals on the level node, same names) | |
| B4b | **Texts:** add every id in §5.3 to `data/texts.json` (sr + en), texts from the designer's guide | No raw ids visible in a full playthrough | — | |
| B4c | **Dialog UI:** set `use_builtin_dialog = false` on the level in `main.tscn`, show `dialog_requested(lines)` (each line is a text id) in B's panel, any key advances, call `level.dialog_finished()` after the last line | Water escape dialog shows in B's style; the sim waits for it | A1 | |
| B4d | **"Try again" screen** on `game_over` (the level already reloads itself; B shows a short overlay, 1.5 s) and a heart-lost flash on `lives_changed` | Losing 3 lives shows it once and the room is fresh | A1 | |
| B5 | **Story:** room-1 intro (guide's intro text before the camera fly-over: call `level.skip_intro()` only if the player skips), ending choice after room 3, credits | Title → intro → room 1 → … → ending → credits | A3/A4 for the full chain (test with `room_completed` by hand until then) | |
| B6 | **Audio + FX** from the guide's audio list, driven by signals only (§5.2): pickup, chest open, key, door open/slam, water loop while `escape_started`…`escape_finished`, snake, boulder land, die, gate locked/open; glitch on `hero_died("snake")`/`("water")` | Every listed sound plays from a signal; volume in pause menu | A1 | |
| B7 | **Shop/payment polish:** error cases from Plan B §2 Block 6, offline mode, demo script | Payment checklist passes | — | |

Order: B4b and B7 can start right now (no dependency); B4a/B4c/B4d right after A1 is merged at Sync 2;
B5 and B6 after that.

## 5. Interfaces for this phase

### 5.1 EventBus additions (A adds them in A1; the only shared-file change of Sync 2)

```gdscript
signal lives_changed(lives: int)                                   # after load (3) and after each death
signal game_over()                                                 # out of lives; the level reloads right after
signal key_collected(cell: Vector2i)                               # blue key diamond taken
signal chest_opened(cell: Vector2i, kind: int, fragments: int)     # kind = SimTypes.Kind.CHEST_GOLD / CHEST_BLUE
signal secret_found(cell: Vector2i)
signal gate_locked(fragments_missing: int, key_missing: bool)      # walked into the closed gate
signal friend_freed()
signal escape_started()                                            # door slammed, water rising
signal escape_finished()                                           # hero out of the flooding zone
signal dialog_requested(lines: PackedStringArray)                  # text ids; sim waits for dialog_finished()
```

**Decided 2026-12-05:** B's HUD, message tablet and dialog already connect to these signals on the level
(`level.gate_locked.connect(...)`), so they **stay on `LevelController`**; the EventBus move is dropped.
B uses the level instance for the room-1 signals; A1 shipped only the LevelAPI functions (§5.2).
Existing contract signals do not change. `hero_died(cause)` now also uses `"water"`.

### 5.2 LevelAPI additions (A1)

| Function | Returns |
| --- | --- |
| `get_diamonds() -> Vector2i` | `(collected, needed)`: needed = fragments the gate wants (15 in room 1) |
| `get_lives() -> int` | 0..3 |
| `has_key() -> bool` | blue key diamond taken |
| `get_fragments_needed() -> int` | same as `get_diamonds().y` |
| `dialog_finished()` | B calls it after the last dialog line (exists already) |
| `is_dialog_open() -> bool` | exists already |

Reward fly-to: A's renderer flies fragments to screen point (40, 40) and the key to (viewport centre x, 40).
If B's HUD puts the slots elsewhere, B tells A the two points and A changes them (one constant each).

### 5.3 Text ids (B adds them to `data/texts.json`; A only uses them)

| Id | Meaning (English draft; final wording from the designer's guide) |
| --- | --- |
| `r1_msg_start`, `r1_msg_boulder`, `r1_msg_stuck`, `r1_msg_hero` | Room 1 wall messages (positions in `levels/room1.json`) |
| `r1_msg_crack` | New (A2): "Something is behind this crack. Look around before you go in." |
| `r1_escape_1` | "Wait! The temple is waking up." |
| `r1_escape_2` | "There is only one way out. The open paths are traps." |
| `r1_escape_3` | "Follow me. Don't stop." |
| `hint_gate_key` | "The gate needs the blue diamond." |
| `hint_gate_fragments` | "{n} more fragments." (`{n}` is replaced by A) |
| `hint_gate_both` | "{n} more fragments and the blue diamond." |
| `banner_try_again` | "Try again" |

## 6. Sync points of this phase

| Sync | What happens | Who changes shared files |
| --- | --- | --- |
| **Sync 2 (now)** | PR `feat/core` → `main` (room 1 guide + death changes). B merges `main` into `feat/meta`. Then A does A1 and opens a second small PR right away (B is waiting on it) | A: `event_bus.gd` (§5.1), Status cells |
| **Sync 2.5** (after A1 + B4a–d) | Both merge; play room 1 together with the real HUD, dialog, Try-again | none |
| **Sync 3** | Rooms 1–3 playable from title to credits with sound | as agreed then |

Merge procedure every time: merge `main` into your branch, run the tests (`godot --headless -s
tests/run_tests.gd`) and the game, then PR your branch into `main`; the other developer merges `main` into
theirs before continuing.
