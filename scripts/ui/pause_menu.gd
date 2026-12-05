extends Control
## Pause menu (Esc during a room): RESUME, SETTINGS, MAIN MENU. Owner: Developer B.
## Restarting the room is the stone button next to pause in the HUD (and the R key), so it is not
## in this menu. Temple stone like the main menu and the login (StoneButton): the dark stone slab
## with the designer's vines, the title carved in the menu font, the stone buttons with the cyan ring
## and the crystal shards when selected. main_flow.gd pauses the tree and reacts to the signals;
## SETTINGS opens the settings panel on top of this menu.

signal resume_pressed
signal restart_pressed   # no button emits it any more (kept: main_flow still connects it)
signal title_pressed

const PANEL_SIZE := Vector2(460, 390)
const TITLE_SIZE := 34
const BUTTON_GAP := 8
## Vines and moss on different corners of different slabs, like the main menu.
const DECOR := [
	[["vine_corner_a.png", "top_right"]],
	[["vine_corner_b.png", "top_left"]],
	[["moss_patch.png", "bottom"]],
]

var _buttons: Array = []
var _settings: SettingsPanel = null


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST   # the stone stays crisp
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
	var panel := StoneButton.panel(PANEL_SIZE)
	add_child(panel)
	move_child(panel, 1)
	var vine_tl := StoneButton.sprite(StoneButton._load("vine_corner_b.png"))
	vine_tl.position = Vector2(4, 2)
	panel.add_child(vine_tl)
	var vine_tr := StoneButton.sprite(StoneButton._load("vine_corner_a.png"))
	vine_tr.position = Vector2(PANEL_SIZE.x - vine_tr.size.x - 2, 2)
	panel.add_child(vine_tr)

	var box := VBoxContainer.new()
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	box.offset_top = 20
	box.offset_bottom = -20
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override(&"separation", BUTTON_GAP)
	panel.add_child(box)
	var title := StoneButton.carved_label(Texts.t("pause_title"), TITLE_SIZE)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)
	var gap := Control.new()
	gap.custom_minimum_size.y = 6
	box.add_child(gap)
	var items := [
		[Texts.t("pause_resume"), resume_pressed.emit],
		[Texts.t("pause_settings"), open_settings],
		[Texts.t("pause_main_menu"), title_pressed.emit],
	]
	_buttons = []
	for i in items.size():
		var b := StoneButton.create(items[i][0], items[i][1], "button", Vector2.ZERO, DECOR[i])
		b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		box.add_child(b)
		_buttons.append(b)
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
