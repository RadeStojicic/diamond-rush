# Diamond Rush — instructions for Claude (read this first)

Two developers build this game in parallel, each with their own Claude, on their own branch.
**Ask the user which developer they are (A or B) if it is not clear from the branch name.** The MVP is
finished; everything about the game, the architecture, the contracts and the payments is in
`PROJECT_CONTEXT.md`. Read it first.

| Role | Branch | Owns |
| --- | --- | --- |
| **Developer A — core gameplay** | `feat/core` | `scripts/sim/`, `scripts/level/`, `scenes/level/`, `levels/`, `tests/`, `assets/tiles/`, `assets/objects/` |
| **Developer B — meta, story, payments** | `feat/meta` | `backend/`, `assets/hero/`, `scenes/main.tscn`, `scenes/ui/`, `scenes/story/`, `scripts/ui/`, `scripts/story/`, `scripts/fx/`, `shaders/`, `data/`, `assets/ui/`, `assets/audio/`, B autoloads (`save_data`, `skins`, `shop_service`, `audio`, `texts`) |

Shared files (`project.godot`, `scripts/autoload/{consts,grid_math,event_bus,display}.gd`, `PROJECT_CONTEXT.md`,
`README.md`, this file)
change only at sync points, announced to the other developer.

## Hard rules (both roles)

1. Only change files in **your own zone**. Need something from the other side? Write down exactly what
   (function, signal, parameters) and tell the user to pass it on. Never edit it yourself.
2. Contracts in `PROJECT_CONTEXT.md` section 4 (Consts, EventBus, Skins API, LevelAPI, level format)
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
- When something important changes (a rule, a contract, a room, the payment flow), update `PROJECT_CONTEXT.md`
  at the next sync point so it stays the single source of context.
