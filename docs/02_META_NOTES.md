# 02 — Notes for Developer B (meta, story, payments), agreed 2026-12-04

Developer B's plan is still `PLAN_B_META_I_PLACANJE.md`. This file lists only **what changed** after the
team's design decisions, the recommended order of work, and what B gets from Developer A and when.
Where this file and Plan B differ, this file wins.

## 1. What changed and how it affects B

| Change | Effect on B's work |
| --- | --- |
| Each room is a **large scrolling level** with a following camera (room1 = Jungle, ~56×36 tiles), not a 12×12 room centred on screen | The HUD, pause, overlays and glitch must live on `CanvasLayer`s (screen space), never inside the level. Anything placed *in the world* (particles, the "original" follower, the rotation-block glow) goes under `level.get_room_container()` so it scrolls with the camera |
| `cell_to_global(cell)` returns a **world** position, and the camera moves | To fly a diamond to the HUD, convert world → screen: `get_viewport().get_canvas_transform() * level.cell_to_global(cell)` |
| Room ids stay `room1`, `room2`, `room3` (`Consts.ROOMS`) | `main_flow.gd` works as planned. During the MVP only `room1` exists: if the next level file is missing, go straight to the ending (temporary) |
| Rotation turns a **square chamber** inside the level, not the whole room | `rotation_warning/started/finished` signals are unchanged. For the follower: until A provides chamber info, on `rotation_finished` just snap the follower next to `level.get_hero_cell()` (same as after undo) |
| Fullscreen by default; `Display` autoload toggles with F11 | The pause menu can offer a "Fullscreen" option that calls `Display.toggle_fullscreen()`. Do not set window mode anywhere else |
| Renderer is GL Compatibility | Shaders (glitch, palette swap, damaged original) must be canvas_item shaders that work in Compatibility; `hint_screen_texture` is supported there |
| Texture filter is **Linear** by default | Set `texture_filter = NEAREST` on pixel-art nodes only (the pixel original, the retro ending image, the pixel font labels) |

Everything else in Plan B (Payten flow, backend, shop, SaveData, Skins, story, endings, audio) is unchanged.

## 2. Recommended order for B

Payments do not depend on Developer A at all and carry the biggest external risk (unknown API, network,
blocked account), so they come first, exactly as Plan B says.

| # | Block (Plan B) | Done when | Depends on A? | Status |
| --- | --- | --- | --- | --- |
| B1 | Backend skeleton + first SESSIONTOKEN | Test-card payment succeeds and shows on the Payten portal | No | next |
| B2 | Return URL, orders, entitlements | curl + browser round trip unlocks a skin in `/api/entitlements` | No | |
| B3 | Godot: SaveData, Skins (real), ShopService, shop screen | Buy in game → browser → test card → skin unlocks in game | No (Skins API contract only) | |
| B4 | main.tscn flow, title, pause, HUD, transitions, Audio, Texts | Title → room1 → completion → ending works with A's level | LevelAPI (A's M2 stub, real data from M4) | |
| B5 | Story: intro, wall-message panel, follower original, ending choice, credits | Full flow title → credits | Signals from A's M4–M9 | |
| B6 | FX: glitch, particles, diamond fly-to-HUD, block glow; payment error cases | Payment checklist (Plan B §2 Block 6) passes | Signals from A | |
| B7 | Polish, demo script, backup video | Demo rehearsed 3× | — | |

## 3. What A delivers to B, and when

| A milestone | What B can use |
| --- | --- |
| M2 | `level.tscn` with a `LevelController` that has **every LevelAPI function** (stubs where the feature isn't built yet) and `load_room("room1")` showing the level with a camera |
| M4 | Real `get_diamonds()`, `diamond_collected`, `exit_opened`, `room_completed`, `dirt_cut`, `hero_moved` |
| M5–M8 | `object_landed`, `hero_died`, `rewound`, `undo_performed`, `room_restarted`, `boulder_pushed`, `restart_room()` |
| M9 | `snake_killed`, `hero_died("snake")` |
| After MVP | Rotation chambers (`rotation_*` signals), ice block (`ice_broken`, `is_ice_intact()`), big diamond (`final_diamond_touched`), wall messages (`message_nearby/left`) |

Until a signal exists, B can test by emitting it by hand, for example from a debug key:
`EventBus.diamond_collected.emit(Vector2i(5, 5), 1, 3)`.

## 4. Sync points (from `00_PROCES_I_UGOVORI.md` §4)

- **Sync 1:** A has room1 playable without rotation (≈ M8); B has a full Payten purchase working from the game.
- **Sync 2:** fun test of the core; lock skins, prices and payment model.
- **Sync 3:** the whole game from title to credits.
- **Sync 4:** feature freeze. **Sync 5:** code freeze, final build.
