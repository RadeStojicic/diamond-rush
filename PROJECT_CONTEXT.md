# Lost Fragment: project context

Everything needed to pick this project up again later, written when the MVP was finished (December 2026).
It replaces the planning documents that used to be in `docs/` (process and contracts, the core proposal, the
meta notes, the phase plan, Plan A, Plan B and the designer's onboarding guide), which described the game as
it was planned. This file describes the game **as it is built**. The old files are still in git history
(`git log -- docs/`).

How to run, the controls, the shop flow and the ownership summary are also in [README.md](README.md); the
payment server is described in [backend/README.md](backend/README.md).

---

## 1. The game

**Lost Fragment** (repository and Godot project: *Diamond Rush*; first working title *SAVE FILE*) is a
desktop 2D side-view puzzle adventure in the spirit of the mobile game Diamond Rush (2006), built in Godot
4.7.2 by two developers and two designers for a 48-hour hackathon. The hackathon also required a payment
feature: hero skins are bought through the Payten payment gateway (test environment).

**Story:** an explorer in an old temple ("The temple remembers.") collects the memory fragments that open
each room's gate. In room 2 he finds an older, frozen version of himself and thaws him; in room 3 the old
hero follows him. At the end the fragments come together and the player chooses OVERWRITE or RESTORE (two
ending films), then the credits roll.

**Flow:** title screen (intro film, main menu) → room 1 → "room complete" panel → room 2 → room 3 → ending
film with the choice → credits → title. NEW GAME shows a welcome/controls window the first time
(`tutorial_seen` save flag). CONTINUE starts the saved room.

### Rooms (each one large scrolling level, 36×26 tiles, following camera)

| Room | Theme | Gate needs | What is in it |
| --- | --- | --- | --- |
| 1 Jungle | `jungle` | 18 fragments + blue key diamond | vines, bushes, boulders, snakes, the trapped **friend snake** (frees itself, cuts a way, reveals the hidden chest), stone door, **water escape** (door slams, water rises, follow the friend), a **rotation chamber** with an outside plate, secret passages, gold chests (3 fragments each), heart chest, checkpoints, message walls |
| 2 Ice | `ice` | 16 fragments + key | thin ice (cracks under the hero, becomes a hole; a boulder or icicle fills a hole), icicles that shake and fall, ice bats, snow, the **ice escape** (the floor breaks behind the hero), the frozen old hero who thaws at the end (save flag `old_hero_thawed`), heart chest, 2 checkpoints |
| 3 Memory | `tomb` | 15 fragments + key | a dark tomb lit by a head lamp, cacti, scorpions, **sun plates and stone doors** (a door opens while all its plates are pressed by the hero or a boulder and enough fragments are held), the old hero following one tile behind, a mirage, the **closing spiked walls** trap, 3 checkpoints; finishing it starts the ending |

`levels/sandbox.txt` is a test room (F7).

### Rules

- **Movement:** 4 directions, no gravity on the hero. From rest a new direction first turns the hero in
  place; holding walks. One buffered move. A step takes 4 ticks (0.2 s) at 20 ticks/s.
- **Vines/dirt:** the hero walks in; the vine disappears one tick later (a boulder above starts falling while
  he is still inside: deliberate danger).
- **Falling and rolling:** boulders and diamonds fall at constant speed, scanned bottom-up, left-to-right. A
  resting object never starts falling into the hero's cell. An object resting on a resting round object rolls
  left first, then right, after a short wobble. The exit is solid for objects.
- **Pushing:** sideways only, after a 7-tick charge; a pushed boulder with nothing under it falls.
- **Lives:** 3 hearts per room (`SimTypes.LIVES`). Snake/bat/scorpion bites, icicles, cacti and water cost
  one heart and are not deaths. A falling boulder, holding a boulder overhead for 2 s (`HOLD_TICKS`), deep
  water and the spiked walls are deaths. A boulder death restarts the room; other deaths rewind 3 moves; with
  no hearts left the hero starts at the last checkpoint or the room start. Undo (Z) never gives a heart back.
- **Shield:** a heart chest found with 3 full hearts gives a 4th life drawn as a bubble round the hearts. It
  takes the next hit, and a boulder that would crush the hero shatters on it instead (`HeroRules.shield_blocks`,
  event `shield_saved`). It lasts for the current room only.
- **Boulders crush enemies:** a falling boulder, or one pushed onto them, kills snakes, ice bats and scorpions
  (designer squash animations for snake and scorpion); a cactus blocks a push but a falling boulder crushes it.
- **Chests:** gold chests hold 3 fragments; the blue chest holds the key diamond; heart chests (level JSON) hold
  a life; a hidden chest looks like a cracked wall until revealed.
- **Gate:** opens when the room's `fragments_needed` and the key are collected; walking into a closed gate
  shows what is missing.
- **Rotation chambers:** R/L blocks (and outside plates) turn a square chamber by 90°, not the whole level;
  everything heavy then falls toward the new "down". Implemented in `rotation_rules.gd` (room 1 uses one).

---

## 2. Team, branches, ownership

| Role | Branch | Owns |
| --- | --- | --- |
| **Developer A**: core gameplay | `feat/core` | `scripts/sim/`, `scripts/level/`, `scenes/level/`, `levels/`, `tests/`, `assets/tiles/`, `assets/objects/` |
| **Developer B**: meta, story, payments | `feat/meta` | `backend/`, `scenes/main.tscn`, `scenes/ui/`, `scenes/story/`, `scripts/ui/`, `scripts/story/`, `scripts/fx/`, `shaders/`, `data/`, `assets/hero/`, `assets/ui/`, `assets/audio/`, autoloads `save_data`, `skins`, `shop_service`, `audio`, `texts` |
| Shared (change only at sync points, announced) | | `project.godot`, autoloads `consts`, `grid_math`, `event_bus`, `display`, `CLAUDE.md`, `README.md`, this file |

- Every `.tscn` has exactly one owner (Godot scenes merge badly).
- `main` always runs. Sync point: merge `main` into your branch, run tests and the game, PR your branch into
  `main`, the other developer merges `main` back.
- During the final polish Developer A also edited some of B's files with the team's agreement (HUD shield,
  skins on the HUD portrait, tutorial window, English payment page); B was told each time.
- Conventional Commits (`feat(core): …`, `fix(meta): …`, `docs: …`). Commit `*.import` and `*.uid` files;
  never `.godot/`, exports or `backend/.env`.

---

## 3. Technology and setup

- **Godot 4.7.2 stable, Standard (not .NET)**, GDScript with static typing. GL Compatibility renderer.
- Display: base 1280×720, stretch `canvas_items`, aspect `expand`, fullscreen (F11 toggles via the `Display`
  autoload). Tiles are 48 px; the camera shows a window onto the level (15 tiles tall on 16:9), the world is
  never scaled to fit. Texture filter Nearest.
- Autoloads (in order): `Consts`, `GridMath`, `EventBus`, `Texts`, `SaveData`, `Skins`, `ShopService`, `Audio`,
  `Display`.
- **Tests:** `godot --headless -s tests/run_tests.gd` (every `tests/test_*.gd`, methods starting with `test_`;
  about 300 tests, including bot playthroughs of all three rooms). Exit code 0 = pass. Run before every commit.
  Backend tests: `npm test` in `backend/`.
- Running Godot from the command line rewrites `project.godot` slightly; `git checkout -- project.godot`
  afterwards if you did not mean to change it. After adding art, run `godot --headless --path . --import`.

---

## 4. Architecture

### Core (Developer A)

```
scripts/sim/            pure logic: RefCounted classes, no nodes, no signals
  sim_types.gd          enums Kind, Terrain, Floor; level characters; LIVES etc.
  sim_state.gd          SimState: grid, terrain, floors, objects, hero, counters, room data; duplicate_deep()
  sim_object.gd, sim_hero.gd, sim_friend.gd, sim_input.gd
  level_loader.gd       levels/<id>.txt + .json -> SimState (errors name the bad line)
  sim.gd                Sim.tick(state, input) -> Array of event dictionaries (documented at the top)
  rules/                gravity, hero, snake (also scorpion), bat, icicle, water, friend, ice_escape,
                        checkpoint, message, rotation, sun_door, spike_wall, follower
scripts/level/
  level_controller.gd   root of level.tscn: 20 Hz loop, undo stack, death/rewind, lives, LevelAPI,
                        turns sim events into signals and effects
  level_renderer.gd     draws everything from SimState every frame; one-off effects
  theme_art.gd          loads the art per theme (placeholders when a file is missing)
  camera_rig.gd, input_reader.gd, cave_view.gd (room 3 darkness), water_view.gd, spike_wall_view.gd,
  friend_view.gd, companion_view.gd, old_hero_thaw.gd, debug_grid.gd, placeholder_art.gd
scenes/level/level.tscn, debug_level.tscn
```

Rules that keep it predictable:
1. **State is the truth, events are notifications.** The renderer draws from `SimState`; events only drive
   one-off effects, sound and HUD. Undo, rewind and reload just redraw.
2. **The sim never touches nodes or signals.** Only `level_controller.gd` emits signals.
3. `duplicate_deep()` copies every object (shared objects are the classic undo bug). New `SimState` fields
   must be added to it.
4. Fixed tick order: objects (gravity), hero (movement, then the hold timer), then icicles, snakes, bats and
   the other rules.
5. The whole level is simulated every tick (no off-screen freezing).

### Meta (Developer B)

- `scenes/main.tscn` + `scripts/ui/main_flow.gd`: the game-flow state machine (title → rooms → ending →
  credits). The level is used only through the LevelAPI.
- UI in `scripts/ui/`: title screen (temple stone menu), HUD (stone bar: portrait, hearts + shield,
  fragments, key slot, room gems, compass; restart/pause buttons), message tablet, pause menu, settings
  (music, sound, fullscreen, English/Serbian), shop, login panel, room-complete panel, tutorial popup,
  ending (films + choice), credits (from `assets/ui/credits/credits.txt`), transition.
- `scripts/fx/level_sounds.gd`: sounds driven by level signals. `Audio` autoload: music with fades, sfx pool.
- `Texts` autoload + `data/texts.json` (`sr` and `en`); code uses text ids, never sentences.
- `SaveData`: `user://save.json` (player id, username/email, owned and selected skin, language, progress,
  flags such as `tutorial_seen` and `old_hero_thawed`, last ending). **Tests and screenshot scripts must
  point `SaveData.save_path` at a temporary file**, never the real save.

### Contracts between the two sides

- **EventBus** (`scripts/autoload/event_bus.gd`): core signals such as `room_loaded`, `hero_moved`,
  `dirt_cut`, `object_landed`, `boulder_pushed`, `diamond_collected`, `exit_opened`, `rotation_*`,
  `hero_died`, `rewound`, `undo_performed`, `room_restarted`, `snake_killed`, `message_*`, `room_completed`;
  meta signals `skin_changed`, `purchase_state_changed`, `game_paused`. Adding a signal is fine if announced;
  changing or removing one needs both developers.
- **Room signals on the level instance** (decided 2026-12-05: they stay on `LevelController`, not EventBus):
  `lives_changed`, `game_over`, `key_collected`, `chest_opened`, `secret_found`, `gate_locked`,
  `friend_freed`, `escape_started/finished`, `dialog_requested`, `checkpoint_reached`, and the room 2/3
  signals (thin ice, icicles, bats, ice escape, frozen hero, cactus, scorpion, sun plates/doors, walls).
- **LevelAPI** (`level_controller.gd`): `load_room`, `get_hero_cell`, `cell_to_global`, `get_room_container`,
  `get_hero_node`, `set_input_enabled`, `get_diamonds` (collected, needed), `get_fragments_needed`,
  `get_lives`, `has_key`, `restart_room`, `is_ice_intact`, `play_hero_animation`, `skip_intro`,
  `dialog_finished`, `is_dialog_open`, plus helpers used by the HUD and story.
- **Skins API** (`skins.gd`): `get_hero_frames()`, `get_hero_material()` (palette-swap shader), `set_skin()`,
  and `recolor(texture, centre, radius)` for painted faces (HUD portrait, dialogue faces). Skins: `default`
  (Explorer, free), `gold` (199 RSD), `neon` (149 RSD); paid skins are palette swaps, no extra drawing.

### Level format

`levels/roomN.txt`: one character per cell, every row the same length (`SimTypes.VALID_CHARS`):

| Char | Meaning | Char | Meaning |
| --- | --- | --- | --- |
| `#` | wall | `S` | secret wall (opens into a passage) |
| `.` | vines / dirt / snow / sand (cut by walking in) | `G` / `B` | gold chest / blue (key) chest |
| `-` | empty | `H` | hidden chest (cracked wall until revealed) |
| `O` | boulder | `F` / `K` / `Q` | friend snake / snake-sized crack / stone door |
| `*` | fragment | `N` | message block (text and style from the JSON) |
| `E` | snake | `T` / `Z` | thin ice / escape ice |
| `I` | ice block (2×2) | `V` / `A` / `U` | icicle / ice bat / frozen old hero |
| `D` | big diamond | `C` / `Y` | cactus / scorpion |
| `P` | hero start | `W` / `M` | sun plate / sun door |
| `R` / `L` | rotation block clockwise / counter-clockwise | `X` | exit gate |

`levels/roomN.json`: `theme`, `fragments_needed`, `messages` (`x`, `y`, text `id`, `style` paper|sign),
`heart_chests`, `checkpoints`, and per room `chambers`, `water`, `friend`, `snake_dir` (room 1), `escape`,
`texts` (room 2), `doors`, `follower`, `trap`, `look`, `texts` (room 3). The designers drew the maps;
`levels/tools/convert_*.py` turn their guide maps into these files.

---

## 5. Payments (Payten)

The game never sees card details or the merchant password. Flow: the shop loads `/api/catalog` and
`/api/entitlements/<player>`; BUY posts to `/api/purchase` (logged-in accounts only); the server takes the
price from `backend/src/catalog.js` (the only source of prices), saves a PENDING order and asks Payten for a
session (`SESSIONTOKEN`); the game opens Payten's hosted page (`?lang=en`) in the browser; Payten sends the
browser back to `/api/payment/return`; the server confirms with `QUERYTRANSACTION` before marking the order
PAID and adding the skin; the game polls `/api/purchase/<order>` every few seconds. Orders and players are
JSON files in `backend/data/` (git-ignored).

Findings from the real test payments (worth keeping):
- `localhost` is accepted as `RETURNURL` (no tunnel needed while the browser runs on the same machine).
- The return is a `POST` with `application/x-www-form-urlencoded`; `responseCode` `00` = approved;
  `merchantPaymentId`/`pgOrderId` = our order id (max 20 characters); `amount` comes back without decimals,
  so compare numerically. `bankResponseExtras` is URL-encoded JSON on the return and an object in
  `QUERYTRANSACTION`. The signature algorithm is undocumented, which is why the server re-queries instead.
- `QUERYTRANSACTION` for an unknown order still says `00` with an empty `transactionList`: check the list.
  `transactionStatus` `AP` = approved, `IP` = in progress (about 7 s after the card is submitted; not a
  decline, keep waiting). Payten has no webhook, so the server re-checks open orders (about 65 minutes).
- The payment page language comes from `?lang=` on its URL (`PAYTEN_LANGUAGE`, default `en`); the `LANGUAGE`
  session field alone does not change it.
- Never log in to the Payten portal with the API credentials (the account gets blocked). Credentials live only
  in `backend/.env`. Test card: Mastercard `5200190005138652`, `12/40`, CVV `000`. Support:
  rs.support.msu@payten.com.
- Not built (ideas from the plan): one-click buying with a saved card (CIT + MIT "U", `saveCard`, `CARDTOKEN`,
  `TRACEID`) and a "Retro Pass" subscription (`RECURRINGPLANADD`).

---

## 6. Art and assets

- Designers deliver art and briefs in `assets/_docs/` (READMEs, GIF previews, mockups). Small Python scripts
  next to the art (`make_*.py`) cut or derive the game's pictures from them; rerun one when its source
  changes. Examples: `assets/objects/make_squash_frames.py` (snake and scorpion squash animations from the
  designer's GIFs), `assets/ui/hud/make_heart_shield.py`, `assets/ui/hud/make_button_restart.py`.
- Tiles live in `assets/tiles/<theme>/` (`jungle`, `ice`, `tomb`); objects in `assets/objects/`; hero in
  `assets/hero/`; UI in `assets/ui/`; audio in `assets/audio/`; films in `assets/story/videos/` (Godot plays
  Ogg Theora `.ogv` only, each clip with its own `_music.ogg`).
- `ThemeArt` loads art by file name and falls back to placeholders, so dropping in a file with the right name
  shows it without code changes.

---

## 7. Lessons and gotchas

- Some files use CRLF line endings; edit them with tools that keep the endings.
- `Texture2D.get_image()` can return a shared image: always `.duplicate()` before changing pixels.
- A script run with `godot -s` cannot use class names of scripts that are not loaded yet; use untyped access.
- Tests must not depend on the real save (logged in, selected skin): give them their own save path.
- When the payment server is not running, the shop shows "offline" and a RETRY button; everything else works.
- `project.godot` and the shared autoloads are the merge-conflict hot spots: change them only at sync points.

## 8. Original decisions (2026-12-04) that shaped the game

1. Large scrolling levels with a following camera instead of 12×12 rooms that fit on screen.
2. Rotation turns square chambers inside the level, not the whole room.
3. A clean Godot 4.7.2 project with a pure simulation (the designers' earlier 12×12 prototype,
   `save_file_godot.zip`, was used only as a reference for the rules).
4. Fullscreen 1280×720 base with `expand`; GL Compatibility.
5. The original reference documents (`SAVE_FILE_kako_izgleda_igra.docx`, `Diamond_Rush_Mechanics_Spec.docx`,
   `CitMit-Hackaton.pdf` with the Payten API) were never added to the repository.

## 9. Possible next steps

- Plate glow while a rotation chamber can turn; resolution sweep (1366×768, 1440p, 21:9) and performance on
  the big maps.
- A breaking sound for the shield; a side-view squash picture for a snake pushed into a wall (art pending).
- Payments: saved-card quick buy or a subscription (section 5).
- A Windows export and a public build.
