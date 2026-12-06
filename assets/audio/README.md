# Music and sounds (Developer B)

Drop files in and they play automatically, with no code changes. Formats: `.ogg` (best), `.mp3` or `.wav`.
A missing file is simply silent.

- `scripts/autoload/audio.gd`: file names, per-sound volume, loops, music ducking.
- `scripts/fx/level_sounds.gd`: which game event plays which sound.

Music always loops and every `*_loop` sound loops. The game sets this itself, so there's no Import-tab step.
The music plays 8 dB under the sounds.

## music/

| File | When |
| --- | --- |
| `menu_theme.ogg` | title screen and main menu (fades in over 1 s) |
| `level1_music.ogg` | room 1, Jungle (3 min 12 s; mastered loud, played 2 dB quieter: `MUSIC_VOLUME_DB` in audio.gd) |
| `level2_ice.ogg` | room 2, Ice temple |
| `level3_pyramid.ogg` | room 3, floors 1–3 and the side caves |
| `level3_walls.ogg` | room 3, floor 4: crossfades in over 0.3 s when the spiked walls start, starts again from the beginning when floor 4 restarts, and fades out at the ending |
| `ending.ogg`, `credits.ogg` | ending and credits (optional) |

Each room's track fades in over 1 s. When a room is complete, the music fades out over 0.5 s and `level_complete.ogg` plays.

## sfx/

The volume column is the file's own level, in dB, added to the sound volume from the settings. Sharp, loud or
often repeated sounds are turned down. To change a volume, edit `SFX_VOLUME_DB` in `audio.gd`.

| File | Volume | When |
| --- | --- | --- |
| `menu_move.ogg` | -9 | menu: selection moves (code name `click`) |
| `menu_select.ogg` | -6 | menu: button pressed (code name `confirm`) |
| `type.wav` | 0 | one letter of typed story text |
| `tablet_message.ogg` | -3 | message tablet appears (code name `message`) |
| `footstep_1.ogg`, `footstep_2.ogg` | -9 / -8 | every hero step, alternating, random pitch |
| `fragment_pickup.ogg` | -2 | fragment collected (at most every 0.12 s, so a full chest is not a wall of sound) |
| `break_bush.ogg` / `break_snow.ogg` / `break_sandstone.ogg` | -3 / -3 / -2 | hero cuts through the ground in room 1 / 2 / 3 |
| `boulder_land.ogg` | -4 | a boulder lands; a snake, scorpion, cactus or bat is crushed |
| `boulder_push.ogg` | -3 | boulder pushed one tile |
| `plate_press.ogg` | -4 | a sun plate goes down (hero, boulder or mirage) |
| `door_open.ogg` / `door_close.ogg` | -1 | stone door opens / closes or slams (door `F`) |
| `chest_open.ogg` | -2 | any chest opens (gold, main, heart) |
| `key_diamond.ogg` | -3 | key diamond from the main chest, 0.35 s after `chest_open`; the music drops to -20 dB while it plays |
| `gate_open.ogg` | -1 | level exit opens; ice gate after the thaw; gate `Z` (1.2 s after the green diamond) |
| `undo_rewind.ogg` | -6 | undo (Z) and the rewind after a death |
| `checkpoint.ogg` | -3 | every step onto a checkpoint (the current one again too) |
| `hero_death.ogg` | -3 | hero loses a heart (any cause); the music drops to -20 dB while it plays |
| `game_over.ogg` | -4 | all hearts lost (after `hero_death`) |
| `level_complete.ogg` | -4 | hero reaches the open exit (not after the last room: the ending videos have their own sound) |
| `water_rush_loop.ogg` | -10 | room 1: loops while the water rises |
| `ice_crack.ogg` | -3 | room 2: thin ice cracks; the escape path cracks |
| `ice_shatter.ogg` | -1 | room 2: thin ice breaks; an ice block breaks (also the old hero's) |
| `icicle_fall.ogg` | -2 | room 2: an icicle falls and smashes |
| `bat_squeak.ogg` | -8 | room 2: a bat turns or comes within 2 tiles (on screen, at most every 2 s) |
| `ice_melt.ogg` | -3 | room 2: the old hero's ice melts (thaw) |
| `spike_wall_move.ogg` | -5 | room 3: each step of the spiked walls |
| `scorpion_click.ogg` | -6 | room 3: a scorpion turns (on screen, at most every 2 s) |
| `mirage_shimmer_loop.ogg` | -14 | room 3: loops while the mirage shows |
| `purchase.ogg` | 0 | skin bought (optional) |

No sound plays behind the title menu, where room 1 runs without input.

## Films

The intro and the four ending videos have their own sound tracks next to them
(`assets/story/videos/start/intro_music.ogg`, `assets/story/videos/end/<clip>_music.ogg`). Each one is as long
as its video, starts on the same frame and plays at the music volume from the settings; the choice loop's sound loops
with it. No other music plays under the films; the level 3 music fades out with the screen before the ending.
