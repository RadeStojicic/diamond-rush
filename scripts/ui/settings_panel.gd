class_name SettingsPanel
extends Control
## Settings: music and sound (0-10), fullscreen, language, BACK. Owner: Developer B.
## Opened from the main menu and the pause menu; saves to user://settings.cfg (GameSettings).
## Esc / BACK emits `closed` and frees the panel.

signal closed

const PANEL_SIZE := Vector2(580, 420)
const FOCUS_COLOR := Color("#7FE6F0")

var _music: HSlider
var _sound: HSlider
var _fullscreen: CheckBox
var _language: Button
var _back: Button


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_build()


func _build(focus_language := false) -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	add_child(UiKit.backdrop(Color(0, 0, 0, 0.6)))
	var panel := UiKit.menu_panel(PANEL_SIZE)
	add_child(panel)

	var box := VBoxContainer.new()
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	box.offset_left = 44
	box.offset_right = -44
	box.offset_top = 30
	box.offset_bottom = -30
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override(&"separation", 18)
	panel.add_child(box)
	box.add_child(UiKit.menu_label(Texts.t("settings_title"), 24))

	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override(&"h_separation", 24)
	grid.add_theme_constant_override(&"v_separation", 16)
	grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	box.add_child(grid)

	_music = _slider(GameSettings.music, GameSettings.set_music)
	_row(grid, "settings_music", _music)
	_sound = _slider(GameSettings.sound, func(v: int) -> void:
		GameSettings.set_sound(v)
		Audio.play_sfx(&"click"))
	_row(grid, "settings_sound", _sound)
	_fullscreen = _checkbox(GameSettings.is_fullscreen() if DisplayServer.get_name() != "headless" else GameSettings.fullscreen)
	_row(grid, "settings_fullscreen", _fullscreen)
	_language = UiKit.menu_button(Texts.t("settings_language_value"), func() -> void:
		Texts.cycle_language()
		_build(true), Vector2(220, 44))
	_row(grid, "settings_language", _language)

	_back = UiKit.menu_button(Texts.t("settings_back"), close, Vector2(220, 50))
	box.add_child(_back)
	UiKit.link_focus([_music, _sound, _fullscreen, _language, _back])
	if focus_language:
		_language.grab_focus.call_deferred()


func close() -> void:
	closed.emit()
	queue_free()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"pause") or event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		Audio.play_sfx(&"click")
		close()


func _row(grid: GridContainer, text_id: String, control: Control) -> void:
	var l := UiKit.menu_label(Texts.t(text_id))
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	l.custom_minimum_size = Vector2(170, 0)
	grid.add_child(l)
	control.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	control.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	grid.add_child(control)


## 0-10 slider with the stone track (slider_empty / slider_full / slider_knob.png).
func _slider(value: int, on_change: Callable) -> HSlider:
	var s := HSlider.new()
	s.min_value = 0
	s.max_value = GameSettings.MAX_VOLUME
	s.step = 1
	s.value = value
	s.custom_minimum_size = Vector2(300, 28)
	var empty := _track("slider_empty.png")
	var full := _track("slider_full.png")
	if empty != null:
		s.add_theme_stylebox_override(&"slider", empty)
	if full != null:
		s.add_theme_stylebox_override(&"grabber_area", full)
		s.add_theme_stylebox_override(&"grabber_area_highlight", full)
	var knob := UiKit.menu_art("slider_knob.png")
	if knob != null:
		for icon in [&"grabber", &"grabber_highlight", &"grabber_disabled"]:
			s.add_theme_icon_override(icon, knob)
	s.add_theme_stylebox_override(&"focus", _focus_box())
	s.value_changed.connect(func(v: float) -> void: on_change.call(int(v)))
	return s


func _track(file: String) -> StyleBoxTexture:
	var tex := UiKit.menu_art(file)
	if tex == null:
		return null
	var box := StyleBoxTexture.new()
	box.texture = tex
	box.texture_margin_left = 8
	box.texture_margin_right = 8
	box.content_margin_top = 12
	box.content_margin_bottom = 12
	return box


func _checkbox(on: bool) -> CheckBox:
	var c := CheckBox.new()
	c.button_pressed = on
	var off_tex := UiKit.menu_art("checkbox_off.png")
	var on_tex := UiKit.menu_art("checkbox_on.png")
	if off_tex != null and on_tex != null:
		for icon in [&"unchecked", &"unchecked_disabled"]:
			c.add_theme_icon_override(icon, off_tex)
		for icon in [&"checked", &"checked_disabled"]:
			c.add_theme_icon_override(icon, on_tex)
	var empty := StyleBoxEmpty.new()
	for style in [&"normal", &"hover", &"pressed", &"hover_pressed"]:
		c.add_theme_stylebox_override(style, empty)
	c.add_theme_stylebox_override(&"focus", _focus_box())
	c.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	c.toggled.connect(func(pressed: bool) -> void:
		Audio.play_sfx(&"confirm")
		GameSettings.set_fullscreen(pressed))
	return c


## Thin cyan frame around the focused slider / checkbox (same colour as the selected button glow).
func _focus_box() -> StyleBoxFlat:
	var f := StyleBoxFlat.new()
	f.draw_center = false
	f.border_color = FOCUS_COLOR
	f.set_border_width_all(2)
	f.set_expand_margin_all(4)
	return f
