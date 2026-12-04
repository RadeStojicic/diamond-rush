extends Control
## Credits: text scrolls up; Enter, Esc or a click (or the end of the scroll) emits `finished`.
## Owner: Developer B.

signal finished

const SPEED := 60.0   # px/s

var _scroll: VBoxContainer
var _done := false


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP   # clicks come to _gui_input
	var bg := UiKit.backdrop(Color.BLACK)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)

	_scroll = VBoxContainer.new()
	_scroll.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_scroll.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_scroll.add_theme_constant_override("separation", 24)
	add_child(_scroll)
	var title := UiKit.label(Texts.t("credits_title"), 64)
	title.add_theme_color_override("font_color", UiKit.ACCENT)
	_scroll.add_child(title)
	_scroll.add_child(UiKit.label(Texts.t("credits_body"), 26))
	_scroll.position.y = get_viewport_rect().size.y

	var hint := UiKit.label(Texts.t("credits_hint"), 16)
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
