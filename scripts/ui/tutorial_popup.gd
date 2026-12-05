class_name TutorialPopup
extends CanvasLayer
## The welcome / controls window on NEW GAME (assets/ui/tutorial/README_TUTORIAL.md): a stone window
## right under the HUD bar, the level behind it dimmed. Main (main_flow.gd) pauses the game while it
## is open and sets the save flag when `closed` fires. ENTER, SPACE, ESC or a click close it, but
## not in the first 0.5 s, so a key still held from the menu doesn't skip it.

signal closed

const ART := "res://assets/ui/tutorial/"
const FONT: Font = preload("res://assets/fonts/VT323-Regular.ttf")
const STAGE_W := 1280.0
const PANEL_AT := Vector2(51, 130)          # README positions, on the 1280×720 stage
const TEXT_X := 156.0
const GREETING_Y := 178.0
const LINES_Y := 250.0
const WRAP_X := 1190.0
const BULLET_X := 122.0
const ENTER_AT := Vector2(1025, 610)
const ARROW_AT := Vector2(1155, 616)
const GREETING_SIZE := 43
const LINE_SIZE := 38
const LINE_HEIGHT := 36.0
const ITEM_GAP := 12.0
const TEXT_COLOR := Color("#F2E6C2")
const TEXT_SHADOW := Color(0, 0, 0, 0.45)
const LINE_KEYS: Array[String] = ["tutorial_1", "tutorial_2", "tutorial_3", "tutorial_4", "tutorial_5", "tutorial_6"]
const FADE_IN := 0.3
const FADE_OUT := 0.2
const SLIDE := 12.0
const INPUT_DELAY := 0.5
const BLINK := 0.5

var _dim: ColorRect
var _root: Control        # the window and everything on it; fades and slides as one
var _arrow: TextureRect
var _ready_for_input := false
var _closing := false
var _blink := 0.0


func _init() -> void:
	layer = 4   # above the level, below the HUD (5): the HUD portrait sits on the window
	process_mode = Node.PROCESS_MODE_ALWAYS


func _ready() -> void:
	_dim = ColorRect.new()
	_dim.color = Color(0, 0, 0, 0.5)
	_dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_dim)

	# the stage's top centre, so the window stays under the HUD bar on any screen width
	_root = Control.new()
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_root.offset_left = -STAGE_W / 2
	_root.offset_right = STAGE_W / 2
	add_child(_root)

	_add_sprite("tutorial_panel.png", PANEL_AT)
	var greeting := _add_label(Texts.t("tutorial_greeting"), GREETING_SIZE, Vector2(TEXT_X, GREETING_Y))
	greeting.autowrap_mode = TextServer.AUTOWRAP_OFF
	var y := LINES_Y
	var bullet_tex := _texture("bullet_diamond.png")
	for key in LINE_KEYS:
		var line := _add_label(Texts.t(key), LINE_SIZE, Vector2(TEXT_X, y))
		var bullet := _add_sprite("bullet_diamond.png", Vector2(BULLET_X, y + (LINE_HEIGHT - bullet_tex.get_height()) / 2.0))
		bullet.name = "Bullet"
		y += LINE_HEIGHT * line.get_line_count() + ITEM_GAP
	_add_sprite("key_enter.png", ENTER_AT)
	_arrow = _add_sprite("arrow_next.png", ARROW_AT)

	_root.modulate.a = 0.0
	_dim.modulate.a = 0.0
	_root.position.y = SLIDE
	var tw := create_tween().set_parallel()
	tw.tween_property(_root, "modulate:a", 1.0, FADE_IN)
	tw.tween_property(_dim, "modulate:a", 1.0, FADE_IN)
	tw.tween_property(_root, "position:y", 0.0, FADE_IN).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	get_tree().create_timer(INPUT_DELAY, true).timeout.connect(func() -> void: _ready_for_input = true)


func _process(delta: float) -> void:
	_blink += delta
	_arrow.visible = fmod(_blink, BLINK * 2.0) < BLINK


func _unhandled_input(event: InputEvent) -> void:
	if _closing:
		get_viewport().set_input_as_handled()
		return
	var closes := event.is_action_pressed(&"ui_accept") or event.is_action_pressed(&"ui_cancel") \
			or event.is_action_pressed(&"pause") \
			or (event is InputEventMouseButton and (event as InputEventMouseButton).pressed)
	if event is InputEventKey or event is InputEventMouseButton or closes:
		get_viewport().set_input_as_handled()   # nothing reaches the level or the pause menu
	if closes and _ready_for_input:
		close()


## Fades out, emits `closed` and frees itself.
func close() -> void:
	if _closing:
		return
	_closing = true
	var tw := create_tween().set_parallel()
	tw.tween_property(_root, "modulate:a", 0.0, FADE_OUT)
	tw.tween_property(_dim, "modulate:a", 0.0, FADE_OUT)
	await tw.finished
	closed.emit()
	queue_free()


func is_ready_for_input() -> bool:
	return _ready_for_input


# ---------------------------------------------------------------- helpers

func _texture(file: String) -> Texture2D:
	return load(ART + file) as Texture2D


func _add_sprite(file: String, at: Vector2) -> TextureRect:
	var t := TextureRect.new()
	t.texture = _texture(file)
	t.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	t.position = at
	t.size = t.texture.get_size()
	_root.add_child(t)
	return t


## A label whose top is at `at`; wraps at WRAP_X with LINE_HEIGHT between its lines.
func _add_label(text: String, font_size: int, at: Vector2) -> Label:
	var l := Label.new()
	l.text = text
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	l.add_theme_font_override(&"font", FONT)
	l.add_theme_font_size_override(&"font_size", font_size)
	l.add_theme_color_override(&"font_color", TEXT_COLOR)
	l.add_theme_color_override(&"font_shadow_color", TEXT_SHADOW)
	l.add_theme_constant_override(&"shadow_offset_x", 2)
	l.add_theme_constant_override(&"shadow_offset_y", 2)
	l.add_theme_constant_override(&"line_spacing", int(LINE_HEIGHT - FONT.get_height(font_size)))
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.position = at
	l.size = Vector2(WRAP_X - at.x, 0)
	_root.add_child(l)
	return l
