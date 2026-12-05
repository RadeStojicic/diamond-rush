extends Control
## Pause menu (Esc during a room): RESUME, SETTINGS, MAIN MENU on the stone panel. Restarting the
## room is the stone button next to pause in the HUD (and the R key), so it is not in this menu.
## Owner: Developer B. main_flow.gd pauses the tree and reacts to the signals; SETTINGS opens
## the settings panel on top of this menu.

signal resume_pressed
signal restart_pressed   # no button emits it any more (kept: main_flow still connects it)
signal title_pressed

var _buttons: Array = []
var _settings: SettingsPanel = null


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	Texts.language_changed.connect(func(_l: String) -> void: _build())
	_build()


func _build() -> void:
	for child in get_children():
		if child != _settings:
			remove_child(child)
			child.queue_free()
	var dim := UiKit.backdrop(Color(0, 0, 0, 0.6))
	add_child(dim)
	move_child(dim, 0)
	var panel := UiKit.menu_panel(Vector2(440, 350))
	add_child(panel)
	move_child(panel, 1)

	var box := VBoxContainer.new()
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override(&"separation", 14)
	panel.add_child(box)
	box.add_child(UiKit.menu_label(Texts.t("pause_title"), 28, UiKit.ACCENT))
	var size := Vector2(320, 56)
	_buttons = [
		UiKit.menu_button(Texts.t("pause_resume"), resume_pressed.emit, size),
		UiKit.menu_button(Texts.t("pause_settings"), open_settings, size),
		UiKit.menu_button(Texts.t("pause_main_menu"), title_pressed.emit, size),
	]
	for b: Button in _buttons:
		box.add_child(b)
	UiKit.link_focus(_buttons, true, _settings == null)


func open_settings() -> void:
	if _settings != null:
		return
	_settings = SettingsPanel.new()
	_settings.closed.connect(func() -> void:
		_settings = null
		focus())
	add_child(_settings)


func is_settings_open() -> bool:
	return _settings != null


func focus() -> void:
	if not _buttons.is_empty() and is_instance_valid(_buttons[0]) and _settings == null:
		(_buttons[0] as Control).grab_focus.call_deferred()
