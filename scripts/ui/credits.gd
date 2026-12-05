extends Control
## Credits over the title picture (0.7 dark overlay): the lines scroll up at 40 px/s; Enter, Esc
## or a click (or the end of the scroll) emits `finished`. Content: credits_body in texts.json.
## Owner: Developer B.

signal finished

const SPEED := 40.0   # px/s

var _scroll: VBoxContainer
var _done := false


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP   # clicks come to _gui_input
	add_child(UiKit.title_backdrop(0.7))

	_scroll = VBoxContainer.new()
	_scroll.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_scroll.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_scroll.add_theme_constant_override("separation", 24)
	add_child(_scroll)
	var logo := TextureRect.new()
	logo.texture = UiKit.menu_art("logo_lost_fragment_small.png")
	logo.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	logo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if logo.texture != null:
		_scroll.add_child(logo)
	else:
		var title := UiKit.menu_label(Texts.t("credits_title"), 48, UiKit.ACCENT)
		_scroll.add_child(title)
	_scroll.add_child(UiKit.menu_label(Texts.t("credits_body"), 20))
	_scroll.position.y = get_viewport_rect().size.y

	var hint := UiKit.menu_label(Texts.t("credits_hint"), 14)
	hint.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	hint.grow_horizontal = Control.GROW_DIRECTION_BOTH
	hint.grow_vertical = Control.GROW_DIRECTION_BEGIN
	hint.offset_bottom = -12
	hint.modulate.a = 0.6
	add_child(hint)


func _process(delta: float) -> void:
	_scroll.position.y -= SPEED * delta
	if _scroll.position.y + _scroll.size.y < 0:
		_finish()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		accept_event()
		_finish()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"confirm") or event.is_action_pressed(&"pause"):
		get_viewport().set_input_as_handled()
		_finish()


func _finish() -> void:
	if _done:
		return
	_done = true
	finished.emit()
