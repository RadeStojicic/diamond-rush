# Diamond Rush — instructions for Claude (read this first)

Two developers build this game in parallel, each with their own Claude, on their own branch.
**Ask the user which developer they are (A or B) if it is not clear from the branch name**, then follow
only that role's plan.

| Role | Branch | Owns | Read, in this order |
| --- | --- | --- | --- |
| **Developer A — core gameplay** | `feat/core` | `scripts/sim/`, `scripts/level/`, `scenes/level/`, `levels/`, `tests/`, `assets/tiles/`, `assets/objects/` | 1. `docs/03_NEXT_PLAN.md` (**current phase, your tasks in §3; wins over everything below**) 2. `docs/00_PROCES_I_UGOVORI.md` 3. `docs/01_CORE_PROPOSAL.md` 4. `docs/PLAN_A_JEZGRO_IGRE.md` (detailed rules) |
| **Developer B — meta, story, payments** | `feat/meta` | `backend/`, `assets/hero/`, `scenes/main.tscn`, `scenes/ui/`, `scenes/story/`, `scripts/ui/`, `scripts/story/`, `scripts/fx/`, `shaders/`, `data/`, `assets/ui/`, `assets/audio/`, B autoloads (`save_data`, `skins`, `shop_service`, `audio`, `texts`) | 1. `docs/03_NEXT_PLAN.md` (**current phase, your tasks in §4; wins over everything below**) 2. `docs/00_PROCES_I_UGOVORI.md` 3. `docs/02_META_NOTES.md` 4. `docs/PLAN_B_META_I_PLACANJE.md` |

Shared files (`project.godot`, `scripts/autoload/{consts,grid_math,event_bus,display}.gd`, `docs/`, this file)
change only at sync points, announced to the other developer.

## Hard rules (both roles)

1. Only change files in **your own zone**. Need something from the other side? Write down exactly what
   (function, signal, parameters) and tell the user to pass it on. Never edit it yourself.
2. Contracts in `00_PROCES_I_UGOVORI.md` section 7 (Consts, EventBus, Skins API, LevelAPI, level format)
   never change without both developers agreeing. Adding a new signal is OK if announced.
3. Every `.tscn` has exactly one owner. Never edit the other developer's scenes.
4. `main` must always run. Merge only at sync points: merge `main` into your branch, then your branch
   into `main`, run the game together.

## Agreed design decisions (2026-12-04)

- One large scrolling level per room (room1 = Jungle, ~56×36 tiles) with a following camera, fullscreen,
  not small 12×12 rooms that fit on screen.
- Room rotation turns square **rotation chambers** inside the level, not the whole level.
- Clean Godot **4.7.2** project, GL Compatibility renderer, base 1280×720, `canvas_items` + `expand`.

## How to work

- GDScript with static typing everywhere practical.
- Small steps: one milestone/block at a time. Explain the plan briefly, implement, test, make sure the game
  still runs, then show the diff summary and proposed commit message and **wait for the user's OK**.
- Core only: `scripts/sim/` never touches nodes or signals; only `level_controller.gd` emits EventBus signals;
  the renderer draws from SimState every frame.
- Tests before every commit: `godot --headless -s tests/run_tests.gd`
- Conventional Commits (`feat:`, `fix:`, `refactor:`, `chore:`, `test:`, `docs:`), prefixed by area is fine
  (`feat(core): …`, `feat(meta): …`). Never claim a commit or push happened unless the command succeeded.
- When a milestone is done, mark it in your plan file (`01_CORE_PROPOSAL.md` or `02_META_NOTES.md`).
