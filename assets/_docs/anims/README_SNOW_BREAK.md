# Snow break animation (level 2)

Plays when the hero walks into a snow drift (`snow_drift_1` or `snow_drift_2`). 96 × 96, transparent – draw the ice floor under it.

- `snow_1_break_1..8.png` – for `snow_drift_1`
- `snow_2_break_1..8.png` – for `snow_drift_2`

Frames: 1 whole · 2 a dent where the hero steps in · 3 the top breaks up, snowflakes fly · 4–6 the drift sinks, a cloud of snow powder puffs out · 7 a thin layer of snow, flakes falling · 8 last flakes, then the tile is empty floor.

- Speed: 0.06–0.08 s per frame (about 0.55 s total).
- The hero can step onto the tile on frame 1 (do not block movement). Draw the animation **under** the hero.
- Sound: `break_snow.ogg` on frame 1.
- A boulder on top of the drift starts to fall on frame 1, as before.

`snow_1_break.gif`, `snow_2_break.gif` are previews only.
