# Cactus (level 3) – new sprite + crush animation

Replaces `cactus_1.png` / `cactus_2.png`. 96 × 96, transparent, drawn on top of the floor.

- `cactus.png` – saguaro with two arms, fills the whole tile; use it on every cactus tile (`K`).
- `cactus_crush_1..8.png` – when a falling boulder lands on the cactus. Start when the boulder reaches the cactus tile,
  0.06 s per frame; the boulder keeps falling and is drawn on top (the tile is free from frame 1). Then the tile is floor.
- Sound: `boulder_land.ogg` on frame 1.
- Walking into the cactus still costs a life (no animation needed for that).

`cactus_crush.gif` is a preview only.
