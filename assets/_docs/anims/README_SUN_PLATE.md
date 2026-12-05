# Sun plate / button (level 3) – new sprites

Replaces the old `sun_plate.png` / `sun_plate_pressed.png` (same names, just swap the files). 96 × 96, fills the whole tile.
Big yellow button in a golden studded ring on a sandstone slab.

- `sun_plate.png` – button up (nobody on it)
- `sun_plate_pressed.png` – pressed (hero, mirage or boulder on it): the slab sinks, the button goes down and gets brighter
- `sun_plate_pressed_glow_1.png`, `sun_plate_pressed_glow_2.png` – while it stays pressed, loop
  pressed → glow_1 → glow_2 → glow_1, 0.2 s per frame, so the player sees the door is held open (the button gets brighter and the studs around it light up).
- Sound: `plate_press.ogg` when it goes down.

`sun_plate.gif` is a preview only.
