# Lost Fragment

A desktop 2D side-view puzzle adventure in the spirit of the mobile classic Diamond Rush (2006), built in Godot
for a hackathon. (The Godot project and the repository are still called *Diamond Rush*.)

An explorer in an old temple collects the memory fragments that open each room's exit gate. Cut
vines, push boulders, dodge falling rocks and enemies, find the hidden chest with the key diamond. Our new
mechanic: rotation chambers that turn a square part of the level by 90°, so everything heavy falls a new way.

## The game

- **Three rooms**, each one large scrolling level with a following camera:
  1. **Jungle**: vines, bushes, snakes.
  2. **Ice**: thin ice and holes, icicles, ice bats, snow.
  3. **Memory**: a dark tomb lit by a head lamp, with cacti, scorpions and sun plates.
- **Rules in short**: three hearts per room. Undo never gives a heart back. A boulder can be pushed from the
  side but crushes whoever stands under it, and a falling or pushed boulder also crushes snakes, ice bats and
  scorpions. Each room's gate opens when enough fragments are collected and the key diamond is found.
- **Story**: an intro film, short messages on the stone tablet at the bottom of the screen, an ending film with
  a choice, and credits (from `assets/ui/credits/credits.txt`).
- **Main menu**: CONTINUE, NEW GAME (shows the welcome and controls window the first time), SHOP, SETTINGS
  (music, sound, fullscreen, English / Serbian) and QUIT, plus LOG IN / LOG OUT for an account.
- **Shop**: skins for the hero (Explorer is free; Gold and Neon are paid). Buying needs an account (LOG IN) and
  goes through Payten. See [Shop and payments](#shop-and-payments).

## Requirements

- **Godot 4.7.2 stable, Standard build (not .NET).** Everyone on the team must use exactly this version.
  Check with `godot --version` → `4.7.2.stable.official`.
- Export templates for 4.7.2 (Editor → Manage Export Templates), downloaded early because they are large.
- For the shop: Node.js, to run the payment server in `backend/`.

## Running

- Open `project.godot` in Godot 4.7.2 and press **F5**. The game starts fullscreen on the intro and the main
  menu; **F11** toggles windowed mode.
- Core developers can also run `scenes/level/debug_level.tscn` directly (open it, press **F6**, Run Current Scene).
- The shop needs the payment server running (below). Without it the shop says it is offline; the rest of the
  game works.

## Tests

Headless rule tests, no add-ons:

```
godot --headless -s tests/run_tests.gd
```

Exit code 0 means everything passed. Run them before every commit. The payment server has its own tests
(`npm test` in `backend/`).

## Controls

| Action | Keys | Gamepad |
| --- | --- | --- |
| Move | Arrows / WASD | D-pad |
| Undo | Z | X |
| Restart room | R | Y |
| Pause | Esc | Start |
| Confirm | Enter / Space | A |
| Fullscreen toggle | F11 | |

The HUD also has restart and pause buttons in the bottom right corner.

Debug keys (in a room):

| Key | What it does |
| --- | --- |
| F5 | Reload the room |
| F6 | Next room |
| F1 | Grid overlay |
| F2 | Free camera (fly around the level) |
| F7 | Sandbox room (`levels/sandbox.txt`) |
| F8 | Finish the room |

## Shop and payments

The game never sees card details. The player pays on Payten's own page in the browser, and our small Node server
checks the result with Payten:

1. The shop loads the skins and prices from the server (`GET /api/catalog`) and the skins the account already
   owns (`GET /api/entitlements/<player>`).
2. BUY sends the player and the skin to the server (`POST /api/purchase`). The server takes the price from its
   own catalog (never from the game), saves an order and asks Payten for a payment page (in English,
   `?lang=en`).
3. The game opens that page in the browser and waits. The player pays there.
4. Payten sends the browser back to the server. The server asks Payten whether the sale really went through
   before it marks the order PAID and gives the account the skin.
5. The game asks the server every few seconds (`GET /api/purchase/<order>`). When the order is PAID it unlocks
   the skin.

To run it:

```sh
cd backend
npm install
cp .env.example .env     # fill in the Payten test credentials (see backend/README.md)
npm start                # http://localhost:3000
```

Payten test card: Mastercard `5200190005138652`, expiry `12/40`, CVV `000`. Details, routes and the order
store: [backend/README.md](backend/README.md).

## Project layout and ownership

Two developers work in parallel, each on their own branch:

- **Developer A** (core gameplay, `feat/core`): `scripts/sim/`, `scripts/level/`, `scenes/level/`, `levels/`,
  `tests/`, `assets/tiles/`, `assets/objects/`.
- **Developer B** (meta, story, payments, `feat/meta`): `backend/`, `scenes/main.tscn`, `scenes/ui/`,
  `scenes/story/`, `scripts/ui/`, `scripts/story/`, `scripts/fx/`, `shaders/`, `data/`, `assets/hero/`,
  `assets/ui/`, `assets/audio/` and the B autoloads.

Every `.tscn` has exactly one owner. Shared files (`project.godot`, the shared autoloads, `docs/`, this file)
change only at sync points. The full context (rules, architecture, contracts, payments, decisions) is in
[PROJECT_CONTEXT.md](PROJECT_CONTEXT.md).

## Design decisions (agreed 2026-12-04)

These changed parts of the original plans (now summarised in `PROJECT_CONTEXT.md`):

1. **Large scrolling levels** (room 1 about 56×36 tiles) with a following camera, instead of small 12×12 rooms
   that fit on screen.
2. **Rotation chambers**: R/L blocks rotate a square chamber, not the whole level.
3. **Display**: base 1280×720, `canvas_items` stretch, `expand` aspect, fullscreen. The world is never scaled to
   fit; the camera shows a window onto it (15 tiles tall on every 16:9 screen).
4. **Renderer**: GL Compatibility, for the widest range of judges' and players' hardware (2D only, no loss).
5. **Contract additions** (announced to Developer B): autoload `Display` (fullscreen toggle, F11), input action
   `toggle_fullscreen`, gamepad bindings, `GridMath.rotate_cell_in()` for chambers.

## Git workflow

- `main` always runs. `feat/core` (Developer A) and `feat/meta` (Developer B) merge at sync points: merge `main`
  into your branch, then your branch into `main` (pull request), then run the game together.
- Conventional Commits: `feat(core): ...`, `fix(meta): ...`, `chore: ...`, `test: ...`, `docs: ...`.
- `.godot/`, exports and `backend/.env` are never committed; `*.import` and `*.uid` files are.

## Project context

The planning documents that used to be in `docs/` were replaced by [PROJECT_CONTEXT.md](PROJECT_CONTEXT.md) when
the MVP was finished: what the game is, every rule, the architecture and contracts, the payment findings and
the decisions. The old files are still in git history.
