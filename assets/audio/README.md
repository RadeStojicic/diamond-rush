# Music and sounds (Developer B)

Drop files in and they play automatically (`scripts/autoload/audio.gd`), no code changes.
Formats: `.ogg` (best), `.mp3` or `.wav`. A missing file is simply silent.

## music/  (loops)

| File | When |
| --- | --- |
| `title.ogg` | main menu |
| `room1.ogg` | room 1, Jungle |
| `room2.ogg` | room 2, Ice |
| `room3.ogg` | room 3, Memory |
| `ending.ogg` | ending |
| `credits.ogg` | credits |

Turn on looping in Godot (select the file, Import tab, Loop, Reimport), or ask Developer B.

## sfx/  (short, no silence at the start)

| File | When |
| --- | --- |
| `click.wav` | menu focus moves to another button (generated placeholder) |
| `confirm.wav` | menu button pressed (generated placeholder) |
| `step.ogg` | hero takes a step |
| `cut.ogg` | hero cuts through vines |
| `push.ogg` | boulder pushed |
| `land.ogg` | boulder or diamond lands |
| `diamond.ogg` | diamond collected |
| `exit_open.ogg` | exit opens (all diamonds) |
| `rotation_warning.ogg` | rotation block about to turn |
| `rotation.ogg` | chamber rotates |
| `glitch.ogg` | hero dies (glitch effect) |
| `undo.ogg` | undo (Z) |
| `snake_killed.ogg` | snake crushed |
| `ice.ogg` | ice block breaks |
| `room_complete.ogg` | hero reaches the exit |
| `purchase.ogg` | skin bought |
| `type.ogg` | one letter of typed story text |
| `message.wav` | message tablet slides up (generated placeholder, replace with the designer's sound) |
