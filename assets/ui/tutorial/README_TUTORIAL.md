# LOST FRAGMENT – Welcome / controls window (first level)

A single big window with all the basic controls, shown when the player starts a **NEW GAME**. See `_preview_1280x720.png` for exactly how it should look.

## When it shows

- **Only when the player selects NEW GAME** in the main menu, right after the first level has loaded.
- **Never** on CONTINUE, after losing a heart, after a checkpoint / respawn, after restarting a room, or when entering the next level.
- Use a flag in the current save, e.g. `save.tutorial_seen = true`, set when the window is closed. NEW GAME creates a fresh save (flag = false), so a new playthrough shows it once again; nothing else ever shows it.

## Files

| File | Size | What |
| --- | --- | --- |
| `tutorial_panel.png` | 1178×554 | the stone window, empty (text is drawn in code) |
| `key_enter.png` | 120×39 | ENTER key cap |
| `arrow_next.png` | 18×24 | small gold arrow next to ENTER |
| `bullet_diamond.png` | 21×21 | gold bullet before each control line |
| `tutorial_text.txt` | – | the 7 lines of text (first line = greeting) |
| `_preview_1280x720.png` | – | reference only |

Pixel art: nearest-neighbor filtering, no smoothing.

## Layout (1280×720)

- The window sits **directly under the HUD bar**, so the HUD portrait of the hero acts as the window's portrait (as in the preview). The HUD stays visible and on top.
- `tutorial_panel.png` top-left corner at **(51, 130)**.
- Everything behind the window (the level, not the HUD) is darkened to 50 % (a black ColorRect at 0.5 alpha between the level and the window).
- Text, left-aligned, starting at **x = 156**:
  - Greeting (line 1): y = 178, font size ~44 px (same font as the in-game dialogue box), color `#F2E6C2`.
  - Control lines (lines 2–7): start at y = 250, font size ~38 px, color `#F2E6C2`, 36 px line height, 12 px extra space between items, wrap at x = 1190. Each item has `bullet_diamond.png` at x = 122, vertically centered on its first text line.
- `key_enter.png` bottom-right inside the panel at **(1025, 610)**, `arrow_next.png` at **(1155, 616)**; the arrow blinks (0.5 s on / 0.5 s off).

## Behaviour

- When it opens, the game is **paused** (the player can't move, enemies and boulders don't move).
- Fade in: dim + window 0.3 s (the window can also slide up 12 px while fading in).
- Ignore input for the first 0.5 s, so a key held from the menu doesn't close it instantly.
- **ENTER, SPACE, ESC or mouse click** close it: fade out 0.2 s, unpause, set `tutorial_seen = true`, save.
- The text appears all at once (no typing effect), so the player can read it at their own pace.

## Godot 4 sketch

```gdscript
# TutorialPopup.gd  (CanvasLayer, layer above the level but below the HUD)
#   Dim   (ColorRect, Full Rect, black, alpha 0.5)
#   Panel (TextureRect, texture = tutorial_panel.png, position = (51, 130))
#   Greeting (Label), Lines (VBoxContainer with bullet + Label rows), Enter (TextureRect), Arrow (TextureRect)
extends CanvasLayer

var _ready_for_input := false

func open() -> void:
	get_tree().paused = true
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = true
	$Root.modulate.a = 0.0
	create_tween().tween_property($Root, "modulate:a", 1.0, 0.3)
	await get_tree().create_timer(0.5, true, false, true).timeout
	_ready_for_input = true

func _unhandled_input(e: InputEvent) -> void:
	if not _ready_for_input:
		return
	if e.is_action_pressed("ui_accept") or e.is_action_pressed("ui_cancel") or (e is InputEventMouseButton and e.pressed):
		_ready_for_input = false
		var tw := create_tween()
		tw.tween_property($Root, "modulate:a", 0.0, 0.2)
		await tw.finished
		visible = false
		get_tree().paused = false
		SaveData.tutorial_seen = true
		SaveData.save()

# In the level / game manager, after the first level is loaded:
# if GameState.started_from_new_game and not SaveData.tutorial_seen:
#     $TutorialPopup.open()
```

## Checklist

- [ ] Shows on NEW GAME, at the start of the first level
- [ ] Does not show on CONTINUE, respawn, checkpoint, room restart or other levels
- [ ] Game is paused while it is open
- [ ] ENTER / SPACE / ESC / click close it (not during the first 0.5 s)
- [ ] HUD stays visible above it, level behind it is darkened
