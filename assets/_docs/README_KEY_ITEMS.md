# Main Chest + Key Diamonds – Integration Guide (Godot 4.7)

Every room has ONE main chest with ONE key diamond. **The exit gate opens only when the player has all fragments of the room AND the key diamond.**

| Room | Key diamond |
| --- | --- |
| 1 – Jungle | `diamond_blue_big` |
| 2 – Ice | `diamond_yellow_big` |
| 3 – Memory | `diamond_green_big` |

See `preview_chest_blue_diamond.gif` for the feel.

## Files (`res://art/objects/`, all 96 × 96, Nearest filter)
- `chest_closed.png`, `chest_opening.png`, `chest_open.png`: same chest is used for the main chest and the hidden fragment chest.
- `diamond_{blue,yellow,green}_big.png`: key diamond, ~80% of a tile.
- `diamond_{color}_big_shine_1..4.png`: shine animation (0.09 s × 3, then ~1 s on frame 4).

## Behaviour
- Level char for the main chest: `C`. Solid, never falls, boulders rest on it (flat).
- Hero moves into a closed chest → hero stays, chest opens: `closed` → `opening` (0.1 s) → `open`.
- Key diamond rises 96 px out of the chest with scale 0.4 → 1.0 (0.36 s, `TRANS_CUBIC`, `EASE_OUT`) and a soft glow behind it (radial sprite or `PointLight2D`, light blue for blue, gold for yellow, green for green).
- Sparkle burst (0.2 s), shine animation once, then it flies to the HUD key slot (0.4 s) and the slot lights up.
- Input locked for the whole sequence (~1.5 s).
- `has_key_diamond = true`. Save it in undo / death rewind snapshots together with the chest `opened` flag.

## Exit rule
```gdscript
func exit_open() -> bool:
    return fragments_collected >= FRAGMENTS_NEEDED and has_key_diamond   # room 1: 15 + blue diamond
```
When `exit_open()` becomes true: switch the gate to `temple_gate_open.png` + flash (see `README_ASSETS.md`).

If the player reaches the gate without the diamond, show a short hint over the gate: *"The gate needs the blue diamond."*

## HUD
Top-left panel: fragment counter `🔷 0 / 15` + one key slot that shows the diamond silhouette (dark) until collected, then the full-color diamond with a pop (scale 1.4 → 1.0, 0.15 s).
