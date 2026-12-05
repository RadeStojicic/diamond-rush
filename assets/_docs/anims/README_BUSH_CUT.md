# Bush cut animation (level 1)

Plays when the hero walks into a bush (`bush_1` or `bush_2`). 96 × 96, transparent – draw the floor tile under it.

- `bush_1_cut_1..8.png` – for `bush_1` (fern)
- `bush_2_cut_1..8.png` – for `bush_2` (big leaves)

Frames: 1 whole · 2–3 the bush shakes, first leaves fly off · 4–7 the bush splits and the pieces fly apart and fade, leaves fall · 8 a few leaves left on the ground, then the tile is empty floor.

- Speed: 0.06–0.08 s per frame (about 0.55 s total).
- The hero can step onto the tile on frame 1 (do not block movement while it plays). Draw the animation **under** the hero.
- Sound: `break_bush.ogg` on frame 1.
- A boulder on top of a bush starts to fall as soon as the bush is cut (frame 1), as before.

`bush_1_cut.gif`, `bush_2_cut.gif` are previews only.
