# Hero pictures (default skin)

Drop the hero's pictures in this folder. The game builds the animations from them
automatically (`scripts/autoload/skins.gd`). Gold and Neon recolour these same pictures.

## File names

One picture per frame, numbered from 0 (or 1). A `hero_` prefix is fine too
(`hero_walk_1.png`):

| Action | Files | What it shows |
| --- | --- | --- |
| `idle` | `idle_0.png`, `idle_1.png`, … | standing still |
| `walk` | `walk_0.png`, … | walking left/right |
| `climb` | `climb_0.png`, … | moving up/down |
| `push` | `push_0.png`, … | pushing a boulder |
| `hold` | `hold_0.png`, … | holding a boulder above his head |
| `win` | `win_0.png`, … | celebrating at the end (plays once) |
| `die` | `die_0.png`, … (or `hold_death_…`) | crushed by the boulder (plays once, last frame stays) |
| `lift` | `lift_1.png`, … (from `hero_lifting_gem.gif`) | lifts a chest reward over his head (plays once, arms stay up) |

Push frames are moved a quarter tile forward in the game (`FORWARD_SHIFT` in `skins.gd`), so the
hands touch the boulder; draw them like the walk frames.

Also accepted (what the designers already use):

| Files | Used as |
| --- | --- |
| `hero_idle_front.png` | `idle` |
| `hero_idle_back.png` | `idle_back` (standing after moving up, once A plays it) |
| `hero_up_1…4.png` | `climb` and `climb_up` (moving up, back view) |
| `hero_down_1…4.png` | `climb_down` (moving down, front view, once A plays it) |
| `hero_side_1….png` | `walk` |

Or one strip per action: `walk.png` with all frames side by side, each frame as wide as the
picture is tall.

## Rules

- Hero **faces right** (the game flips him for left).
- **Transparent** PNG (or WebP).
- All frames the same size. Every frame is **drawn one tile high (48 world px)**, but all
  pixels are kept: 96 px pictures (recommended) look sharper with the 1.5× camera zoom.
  Pictures above 192 px are shrunk.
- Missing actions use the first `idle` picture until you add them.
- Animations play at the speed of the designers' GIFs (walk 10, push 9, idle 5.5 frames per
  second; set in `ANIM_FPS` in `skins.gd`).
- GIFs (443×443) are converted to numbered 96 px PNGs by Developer B; the GIF itself is kept
  only as the original.

After adding pictures, open the project in the Godot editor once (or run
`godot --headless --import`) so the pictures get imported.
