class_name EndingChoice
extends Control
## The CHOICE OVERLAY over ending_choice_loop (ENDING SEQUENCE brief). Owner: Developer B.
## Drawn in code on the 1280 x 720 stage, pixel fonts without smoothing:
##   title "ONLY ONE VERSION CAN EXIST." (VT323 60, light glitch every 2-3 s);
##   OVERWRITE under the new hero (left), RESTORE under the old hero (right), in the dialogue
##   box style of the video. Mouse: hover selects, click confirms (nothing selected at first).
##   Keys / pad: Left/Right or A/D (the first press selects OVERWRITE), Enter / Space / A confirm.
## Emits `chosen("overwrite" | "restore")` after the white press flash. No timer.

signal chosen(which: String)

const VT323 := "res://assets/fonts/VT323-Regular.ttf"
const PIXELIFY := "res://assets/fonts/PixelifySans.ttf"
const PRESS_START := "res://assets/fonts/PressStart2P-Regular.ttf"

const TITLE := "ONLY ONE VERSION CAN EXIST."
const TITLE_SIZE := 60
const TITLE_TOP := 70.0
const TITLE_COLOR := Color("#E6F6FF")
const SHADOW := Color("#000000")
const SHADOW_OFFSET := Vector2(3, 3)
const GLITCH_RED := Color("#FF4646", 0.6)
const GLITCH_CYAN := Color("#5FE3FF", 0.6)
const GLITCH_SHIFT := 6.0
const GLITCH_COPY := 3.0
const GLITCH_FRAMES := 2

const BUTTON_SIZE := Vector2(400, 96)
const FILL := Color("#0E0C12", 0.92)
const GOLD := Color("#C9A24A")
const INNER := Color("#5A4628")
const SELECTED := Color("#78E6FF")
const SUB_COLOR := Color("#9FB3C8")
const SUB_SIZE := 28
const BORDER := 4.0
const INNER_LINE := 2.0
const INNER_INSET := 6.0
const CORNER := 12.0
const LINE_GAP := 4.0
const ARROW_GAP := 16.0
const FLASH_FRAMES := 2

## The two buttons: id, centre, line 1 (font, size, colour), line 2.
const BUTTONS: Array[Dictionary] = [
	{ "id": "overwrite", "center": Vector2(400, 620), "text": "[ OVERWRITE ]", "font": PIXELIFY, "size": 38,
		"color": Color("#EAF4FF"), "sub": "Keep the new version." },
	{ "id": "restore", "center": Vector2(880, 620), "text": "[ RESTORE ]", "font": PRESS_START, "size": 24,
		"color": Color("#FFECBE"), "sub": "Bring back the original." },
]

## Input only once the overlay has faded in (Ending sets it).
var accepting := false
## -1 = none, 0 = OVERWRITE, 1 = RESTORE.
var selected := -1

var _fonts: Dictionary = {}
var _glitch_wait := 2.5
var _glitch_frames := 0
var _glitch_dir := 1.0
var _flash_frames := 0
var _pressed := -1
var _time := 0.0


func _ready() -> void:
	position = Vector2.ZERO
	size = Vector2(1280, 720)
	mouse_filter = Control.MOUSE_FILTER_STOP
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	for path: String in [VT323, PIXELIFY, PRESS_START]:
		_fonts[path] = _pixel_font(path)


## The font without smoothing (pixel-perfect), or the theme font if the file is missing.
static func _pixel_font(path: String) -> Font:
	if not ResourceLoader.exists(path):
		return ThemeDB.fallback_font
	var f := (load(path) as FontFile).duplicate() as FontFile
	f.antialiasing = TextServer.FONT_ANTIALIASING_NONE
	f.hinting = TextServer.HINTING_NONE
	f.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_DISABLED
	f.generate_mipmaps = false
	return f


static func button_rect(i: int) -> Rect2:
	return Rect2(BUTTONS[i]["center"] - BUTTON_SIZE / 2, BUTTON_SIZE)


func _process(delta: float) -> void:
	_time += delta
	# title glitch: every 2-3 s, for 2 frames
	if _glitch_frames > 0:
		_glitch_frames -= 1
	else:
		_glitch_wait -= delta
		if _glitch_wait <= 0.0:
			_glitch_wait = randf_range(2.0, 3.0)
			_glitch_frames = GLITCH_FRAMES
			_glitch_dir = -1.0 if randf() < 0.5 else 1.0
	# press flash, then the choice
	if _flash_frames > 0:
		_flash_frames -= 1
		if _flash_frames == 0:
			chosen.emit(BUTTONS[_pressed]["id"])
	queue_redraw()


# ---------------------------------------------------------------- input

func _gui_input(event: InputEvent) -> void:
	if not accepting or _pressed >= 0:
		return
	if event is InputEventMouseMotion:
		selected = _button_at(event.position)
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var i := _button_at(event.position)
		if i >= 0:
			selected = i
			_press(i)
		accept_event()


func _unhandled_input(event: InputEvent) -> void:
	if not accepting or _pressed >= 0 or not event.is_pressed() or event.is_echo():
		return
	var key := event as InputEventKey
	var left := event.is_action_pressed(&"ui_left") or event.is_action_pressed(&"move_left") \
		or (key != null and key.physical_keycode == KEY_A)
	var right := event.is_action_pressed(&"ui_right") or event.is_action_pressed(&"move_right") \
		or (key != null and key.physical_keycode == KEY_D)
	if left or right:
		get_viewport().set_input_as_handled()
		if selected < 0:
			selected = 0   # the first key press selects the left button
		else:
			selected = 0 if left else 1
		Audio.play_sfx(&"click")
	elif event.is_action_pressed(&"ui_accept") or event.is_action_pressed(&"confirm"):
		get_viewport().set_input_as_handled()
		if selected < 0:
			selected = 0
		else:
			_press(selected)


func _button_at(p: Vector2) -> int:
	for i in BUTTONS.size():
		if button_rect(i).has_point(p):
			return i
	return -1


func _press(i: int) -> void:
	_pressed = i
	_flash_frames = FLASH_FRAMES
	Audio.play_sfx(&"confirm")


# ---------------------------------------------------------------- drawing

func _draw() -> void:
	_draw_title()
	for i in BUTTONS.size():
		_draw_button(i)


func _draw_title() -> void:
	var font: Font = _fonts[VT323]
	var w := font.get_string_size(TITLE, HORIZONTAL_ALIGNMENT_LEFT, -1, TITLE_SIZE).x
	var pos := Vector2(roundf((size.x - w) / 2), TITLE_TOP + font.get_ascent(TITLE_SIZE))
	if _glitch_frames > 0:
		pos.x += GLITCH_SHIFT * _glitch_dir
		draw_string(font, pos + Vector2(-GLITCH_COPY, 0), TITLE, HORIZONTAL_ALIGNMENT_LEFT, -1, TITLE_SIZE, GLITCH_RED)
		draw_string(font, pos + Vector2(GLITCH_COPY, 0), TITLE, HORIZONTAL_ALIGNMENT_LEFT, -1, TITLE_SIZE, GLITCH_CYAN)
	draw_string(font, pos + SHADOW_OFFSET, TITLE, HORIZONTAL_ALIGNMENT_LEFT, -1, TITLE_SIZE, SHADOW)
	draw_string(font, pos, TITLE, HORIZONTAL_ALIGNMENT_LEFT, -1, TITLE_SIZE, TITLE_COLOR)


func _draw_button(i: int) -> void:
	var b: Dictionary = BUTTONS[i]
	var on := selected == i
	var rect := button_rect(i)
	if on:
		rect.position.y -= 2.0   # selected: up 2 px
	var border := SELECTED if on else GOLD
	# soft cyan glow: 3 rings of 1 px fading out
	if on:
		for r in 3:
			var ring := rect.grow(1.0 + r)
			draw_rect(ring, Color(SELECTED, 0.45 - r * 0.14), false, 1.0)
	draw_rect(rect, FILL)
	# 4 px border (inside the rect) and the 2 px inner line at 6 px
	draw_rect(rect.grow(-BORDER / 2), border, false, BORDER)
	draw_rect(rect.grow(-INNER_INSET - INNER_LINE / 2), INNER, false, INNER_LINE)
	for corner: Vector2 in [rect.position, Vector2(rect.end.x, rect.position.y), Vector2(rect.position.x, rect.end.y), rect.end]:
		draw_rect(Rect2(corner - Vector2.ONE * CORNER / 2, Vector2.ONE * CORNER), border)

	# two lines, centred together
	var f1: Font = _fonts[b["font"]]
	var f2: Font = _fonts[VT323]
	var s1: int = b["size"]
	var h1 := f1.get_height(s1)
	var h2 := f2.get_height(SUB_SIZE)
	var top := rect.position.y + roundf((rect.size.y - h1 - LINE_GAP - h2) / 2)
	var c1: Color = b["color"]
	var c2 := SUB_COLOR
	if on:
		c1 = c1.lightened(0.1)
		c2 = c2.lightened(0.1)
	var w1 := f1.get_string_size(b["text"], HORIZONTAL_ALIGNMENT_LEFT, -1, s1).x
	var w2 := f2.get_string_size(b["sub"], HORIZONTAL_ALIGNMENT_LEFT, -1, SUB_SIZE).x
	var x1 := roundf(rect.get_center().x - w1 / 2)
	var y1 := top + f1.get_ascent(s1)
	draw_string(f1, Vector2(x1, y1), b["text"], HORIZONTAL_ALIGNMENT_LEFT, -1, s1, c1)
	draw_string(f2, Vector2(roundf(rect.get_center().x - w2 / 2), top + h1 + LINE_GAP + f2.get_ascent(SUB_SIZE)), b["sub"], HORIZONTAL_ALIGNMENT_LEFT, -1, SUB_SIZE, c2)
	# blinking gold arrow 16 px left of line 1
	if on and fmod(_time, 0.8) < 0.5:
		var mid := top + h1 / 2
		var tip := Vector2(x1 - ARROW_GAP, mid)
		draw_colored_polygon(PackedVector2Array([tip + Vector2(-10, -7), tip, tip + Vector2(-10, 7)]), GOLD)
	# pressed: white flash for 2 frames
	if _pressed == i and _flash_frames > 0:
		draw_rect(rect, Color(1, 1, 1, 0.6))
