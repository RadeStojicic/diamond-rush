LOST FRAGMENT - main menu stone UI assets
All sizes are for a 1920x1080 screen. Pixel art: use nearest-neighbor filtering, no smoothing.
Every slab sprite has 8 px of transparent padding on each side (room for the selection glow),
so the normal and selected versions have the same size and position - just swap the texture.

FILES
button_stone.png            516x112  menu button, normal  (visible stone 500x96 + 8 px padding)
button_stone_selected.png   516x112  menu button, selected (subtle cyan ring in the padding)
plaque_stone.png            384x124  top plaques (GUEST, LOG IN), normal (stone 368x108 + 8 px padding)
plaque_stone_selected.png   384x124  plaque, selected/hover (for LOG IN)
icon_key.png                 64x32   key icon for the LOG IN plaque
cursor_shard.png             28x40   cyan crystal cursor, one on each side of the selected button
vine_corner_a.png            64x68   vine overlay for button/plaque corners (top-right)
vine_corner_b.png            56x56   vine overlay (top-left)
moss_patch.png               48x12   moss overlay (bottom edge)
_preview_1920x1080.png               how everything fits together (reference only)

PLACEMENT (1920x1080)
Buttons: center x = 960; center y = 474, 591, 709, 831, 948 (CONTINUE, NEW GAME, SHOP, SETTINGS, QUIT).
  Draw button_stone*.png centered on these points.
GUEST plaque: top-left corner of the sprite at (23, 17)   -> visible stone at x 31-398, y 25-133.
LOG IN plaque: top-left corner of the sprite at (1514, 17) -> visible stone at x 1522-1889, y 25-133.
  icon_key at (1592, 63); "LOG IN" text centered at (1732, 75).
Cursor shards: 20 px left/right of the visible stone, vertically centered on the button;
  float up and down 3 px, 1.2 s cycle.
Vines/moss: optional, place on different corners of different buttons for variety
  (see the preview: vine_a top-right of CONTINUE and SETTINGS, vine_b top-left of NEW GAME,
  moss on QUIT, vine_a on the LOG IN plaque).

TEXT (drawn in code)
Normal:   color #F2C58E with a 3 px dark outline #3A2A18 (matches the mockup).
Selected: color #8FE9F5, same outline.
GUEST plaque: "PLAYING AS" ~18 px #CFC3A0, "GUEST" ~36 px #F2C58E.
Optional pulse for the selected ring: modulate the sprite alpha between 75% and 100%, 1.5 s cycle.
