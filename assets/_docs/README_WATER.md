# Water assets (rising water escape, Godot 4.7)

All PNGs are 2x of a 48-grid (Nearest filter). Semi-transparent: the level stays visible under the water.

| File | Size | Use |
| --- | --- | --- |
| water_body_1..4 | 96 x 96 | water fill, tile it across the zone (seamless), animate 4 fps |
| water_surface_1..4 | 96 x 24 | wavy top edge, repeat along the surface line, animate 8 fps |
| water_bubble_1..3 | 32 x 32 | bubble rising + growing; spawn a few randomly under the surface, move up 20-40 px, then free |
| water_splash_1..4 | 96 x 48 | when a boulder / fragment falls into the water or the hero dies in it, 12 fps, once |
| water_leak_1..4 | 96 x 96 | water pouring out of a crack in a wall; place on 2-3 wall cells at the bottom of the zone when the escape starts, 10 fps |

Build (see the Developer Guide, section "Water escape"):
- `Control` with `clip_contents = true` covering the zone x 1-12, y 10-18 (in map pixels x 96..1248, y 960..1824).
- Inside it: a `TextureRect` with `water_body` (stretch_mode = Tile) 9 rows tall, plus a `TextureRect` strip with `water_surface` (Tile) placed 12 px above the body's top edge. Swap the textures every animation frame (or use AnimatedTexture).
- Move both up together when `water_row` decreases (tween 0.3 s).
- Draw order: above floor/bushes/boulders, below the hero and the snake.
- Optional: modulate the hero slightly blue (`Color(0.8, 0.9, 1.1)`) when the water is in the row right under him, as a warning.

Preview: `preview_water.gif`.
