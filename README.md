# Diamond Rush (working title SAVE FILE)

Desktop remake of the mobile classic Diamond Rush (2006), built in Godot for a hackathon.
A 2D side-view puzzle adventure: cut vines, push boulders, dodge falling rocks and snakes, collect diamonds.
Our new mechanic: rotation blocks that turn a chamber of the level by 90°, so everything heavy falls a new way.

## Requirements

- **Godot 4.7.2 stable, Standard build (not .NET).** Everyone on the team must use exactly this version.
  Check with `godot --version` → `4.7.2.stable.official`.
- Export templates for 4.7.2 (Editor → Manage Export Templates), downloaded early because they are large.

## Running

- Open `project.godot` in Godot 4.7.2, press **F5**. The game starts fullscreen; **F11** toggles windowed mode.
- Core developers run `scenes/level/debug_level.tscn` directly (open it, press **F6** "Run Current Scene").

## Tests

Headless rule tests, no add-ons:

```
godot --headless -s tests/run_tests.gd
```

Exit code 0 means everything passed. Run them before every commit.

## Controls

| Action | Keys | Gamepad |
| --- | --- | --- |
| Move | Arrows / WASD | D-pad |
| Undo | Z | X |
| Restart level | R | Y |
| Pause | Esc | Start |
| Confirm | Enter / Space | A |
| Fullscreen toggle | F11 | |
| Debug: reload level / next level / overlay | F5 / F6 / F1 | |

## Project layout and ownership

See `docs/00_PROCES_I_UGOVORI.md`, section 5. In short: Developer A owns `scripts/sim/`, `scripts/level/`,
`scenes/level/`, `levels/`; Developer B owns `scenes/main.tscn`, `scenes/ui/`, `scenes/story/`, `backend/` and the
B autoloads. Every `.tscn` has exactly one owner.

## Design decisions (agreed 2026-12-04)

These change parts of the original plans in `docs/`:

1. **One large scrolling level** (~56×36 tiles) with a following camera, instead of three 12×12 rooms that fit on screen.
2. **Rotation chambers**: R/L blocks rotate a square chamber, not the whole level.
3. **Display**: base 1280×720, `canvas_items` stretch, `expand` aspect, fullscreen. The world is never scaled to fit;
   the camera shows a window onto it (15 tiles tall on every 16:9 screen).
4. **Renderer**: GL Compatibility, for the widest range of judges' and players' hardware (2D only, no loss).
5. **Contract additions** (announced to Developer B): autoload `Display` (fullscreen toggle, F11),
   input action `toggle_fullscreen`, gamepad bindings, `GridMath.rotate_cell_in()` for chambers.

## Git workflow

- `main` always runs. `feat/core` (Developer A) and `feat/meta` (Developer B) merge at sync points.
- Conventional Commits: `feat: implement player movement`, `fix: ...`, `chore: ...`.
- `.godot/` and exports are never committed; `*.import` and `*.uid` files are.

## Missing reference documents

`docs/` should also contain `SAVE_FILE_kako_izgleda_igra.docx`, `Diamond_Rush_Mechanics_Spec.docx` and
`CitMit-Hackaton.pdf`. Please add them.
