# 01 — Core gameplay proposal (agreed 2026-12-04)

This file is the working plan for Developer A (core, branch `feat/core`).
It **overrides `PLAN_A_JEZGRO_IGRE.md` where they differ**. Everything not mentioned here
still follows Plan A and the contracts in `00_PROCES_I_UGOVORI.md`.
Full discussion: the team's "development proposal" doc (Claude Docs). Developer B's side: `02_META_NOTES.md`.

## 1. Agreed decisions

1. **One large scrolling Jungle level** (~56×36 tiles) with a following camera, instead of three
   12×12 rooms that fit on screen. Diamonds must not all be visible at once; exploration matters.
2. **Rotation chambers.** R/L blocks rotate a **square** chamber (e.g. 9×9 or 11×11, declared in the
   level JSON), not the whole level. Use `GridMath.rotate_cell_in()`.
3. **Clean Godot 4.7.2 project** with Plan A's architecture. The old `save_file_godot.zip` / `main.gd`
   from the programmer guide is only a reference for rules, not a code base.
4. **Display:** base 1280×720, stretch `canvas_items`, aspect `expand`, fullscreen (F11 toggles).
   The world is never scaled to fit; a tile is always 48 logical px; 15 tiles visible vertically on 16:9.
5. **Renderer:** GL Compatibility.

## 2. Rule resolutions (where the documents disagreed)

| Topic | Rule |
| --- | --- |
| Vines | Disappear **one tick after** the hero enters (Plan A), emit `dirt_cut` |
| Wall messages | Within 1 cell (incl. diagonal); shown by Developer B in a screen-space panel |
| Snake speed | `Consts.SNAKE_STEP_TICKS` (7), never a hard-coded number |
| Snake bite | Contact when the snake and hero share a cell or the snake's next cell is the hero |
| Exit tile | **Solid for boulders/diamonds** (a rock must never be able to block the exit) |
| Diamond onto hero | A diamond that is already moving and whose next cell holds the hero is collected; a resting object never starts falling into the hero's cell |
| Rotation wait | Only objects inside the chamber must be at rest; rotation also waits until no object or the hero stands in a chamber doorway |
| Off-screen | The whole level is simulated every tick (no freezing by viewport, which would make behaviour depend on monitor size) |
| Level API | Keep `load_room(id)` / `room_loaded(id)`; the MVP Jungle level is `"room1"` (theme `jungle`), so `Consts.ROOMS` and Developer B's room flow stay unchanged |

## 3. Architecture (core)

```
scripts/sim/                 # pure logic, RefCounted, no Node, no signals, fully typed
  sim_types.gd               # enums Kind, Floor; direction constants
  sim_object.gd              # SimObject: id, kind, cell, dir, progress, wobble, data
  sim_state.gd               # SimState: width, height, grid, floor, meta, objects, hero, counters; duplicate_deep()
  level_loader.gd            # levels/<id>.txt + .json -> SimState, errors name the bad line
  sim.gd                     # Sim.tick(state, input) -> Array of events; rule modules in fixed order
  rules/hero_rules.gd        # movement, turning, vines, pushing, hold timer
  rules/gravity_rules.gd     # falling, wobble, rolling, crushing
  rules/snake_rules.gd       # patrol, bite, being crushed
  sim_rotation.gd            # chamber rotation (after MVP)
scripts/level/
  level_controller.gd        # root of level.tscn: 20 Hz accumulator, undo stack, death/rewind, LevelAPI, events -> EventBus
  level_renderer.gd          # TileMapLayer for static terrain, pooled Sprite2D per object, slide interpolation
  camera_rig.gd              # follow drawn hero position, dead zone, limits, centring small levels, shake
  input_reader.gd            # last-pressed direction wins, one buffered move, polled per tick
scenes/level/level.tscn      # LevelController > World (Terrain, Objects, Hero) ; CameraRig
scenes/level/debug_level.tscn
levels/room1.txt, levels/room1.json   # the large Jungle level (theme "jungle")
tests/                       # headless tests: godot --headless -s tests/run_tests.gd
```

Rules that keep it predictable:
1. **State is the truth, events are notifications.** The renderer draws from `SimState` every frame;
   events are only for one-off effects (sound, particles, HUD). Undo/rewind/reload just redraw.
2. **The simulation never touches nodes or signals.** Only `level_controller.gd` converts sim events
   into `EventBus` signals, with names and parameters exactly as in contract 7.2.
3. `duplicate_deep()` must copy every `SimObject` (shared objects = the classic undo bug). Test it.
4. Fixed tick order: objects (bottom-to-top, left-to-right, `moved_this_tick`), then hero, then snakes.

Level format: as contract 7.5 (`# . - O * E I D P R L X`), but any W×H as long as every row has the same
length. The JSON may also contain `"chambers": [{"x":…, "y":…, "size":…}]` (after MVP).

## 4. Roadmap

Each milestone: the game still runs, tests pass, a short explanation, one Conventional Commit.

| # | Milestone | Done when | Commit | Status |
| --- | --- | --- | --- | --- |
| M0 | Project bootstrap | Runs fullscreen, F11 toggles, tests pass | `chore: initialize Godot project` | **done** |
| M1 | Data model + level loader + tests | Tests load a sample level and reject bad lines with a line number | `feat: add level loader and sim state` | next |
| M2 | Renderer + camera on a 56×36 test level (static hero) + **LevelAPI stubs for Developer B** (every function in contract 7.4 exists) | Debug key flies the camera; limits and centring correct at 3 resolutions; B can instance `level.tscn` and call `load_room("room1")` | `feat: add level renderer and camera rig` | |
| M3 | Hero movement: turn in place, hold to walk, one buffered move, blocking | Smooth walking, never into walls, camera follows without lag | `feat: implement hero movement` | |
| M4 | Vines (one tick late), diamonds, exit, debug HUD | All diamonds open the exit; entering emits `room_completed` | `feat: add vines, diamonds and exit` | |
| M5 | Falling + crushing + 2 s hold | Rock drops when vines are cut; "resting rock never falls into hero" tested | `feat: implement falling and crushing` | |
| M6 | Rolling with wobble, left first | Rolling checklist passes | `feat: implement boulder rolling` | |
| M7 | Pushing (7-tick charge, horizontal only, off ledges) | Push checklist passes | `feat: implement boulder pushing` | |
| M8 | Undo (Z), restart (R), death + 3-move rewind | Snapshot-isolation test passes | `feat: add undo, restart and death rewind` | |
| M9 | Snake | Patrols, turns, bites, dies under a falling rock; undo restores direction | `feat: add snake enemy` | |
| M10 | Jungle level first full pass + outside playtest | Completable; diamonds hidden in 3–4 areas | `feat: design jungle level` | |
| M11 | Polish: camera tuning, feedback, resolution sweep, edge cases | 1366×768, 1080p, 1440p, 21:9 look right | `fix:` / `refactor:` | |

After the MVP: rotation chambers → ice block and big diamond → real art/animation via the `Skins` API.

## 5. Not in the MVP

Rotation chambers (right after), ice block, big diamond, wall messages, minimap, fog, secret walls,
menus/story/shop/payments (Developer B). Plan A section 10 lists what is left out of the game entirely.
