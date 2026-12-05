# HUD art

Cut from `assets/_docs/hud/hud_mockup.png` (pink background) by `assets/_docs/hud/hud_cut.gd`:
the mockup is scaled to 1280 px wide, the pink keyed out, the "1/3" text and the compass needle
painted out of `bar.png` (the game draws them live).

| File | Use |
| --- | --- |
| bar.png | top bar, 1280 x 160 |
| portrait.png | hero medallion (bounces, flashes red when hurt) |
| heart_1..3.png, heart_empty_1..3.png | lives, full / lost |
| fragment_icon.png | fragment counter icon |
| gem_green / gem_blue / gem_purple.png | rooms 1-3 (done: bright, current: pulses, later: dim) |
| compass_needle.png | points from the hero to the exit gate |
| button_pause.png | clickable pause button, bottom right |

Positions are constants at the top of `scripts/ui/hud.gd`. Clean separate pieces from the
designers can replace these files 1:1 (same size).
