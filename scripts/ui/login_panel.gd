class_name LoginPanel
extends Control
## Log in: username + email on the stone panel (no password, a demo account). Owner: Developer B.
## Used by the main menu and the shop. Emits `closed(logged_in)` and frees itself. Esc = cancel.
## The email gets the Payten payment receipt; the username's account holds the bought skins.

signal closed(logged_in: bool)

var _username: LineEdit
var _email: LineEdit
var _status: Label


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	process_mode = Node.PROCESS_MODE_ALWAYS   # also over the pause menu's shop
	add_child(UiKit.backdrop(Color(0, 0, 0, 0.6)))
	var panel := UiKit.menu_panel(Vector2(640, 420))
	add_child(panel)

	var box := VBoxContainer.new()
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	box.offset_left = 40
	box.offset_right = -40
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override(&"separation", 14)
	panel.add_child(box)
	box.add_child(UiKit.menu_label(Texts.t("login_title"), 26, UiKit.ACCENT))
	var hint := UiKit.menu_label(Texts.t("login_hint"), 14)
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(hint)

	var form := GridContainer.new()
	form.columns = 2
	form.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	form.add_theme_constant_override(&"h_separation", 16)
	form.add_theme_constant_override(&"v_separation", 10)
	box.add_child(form)
	_username = _field(form, Texts.t("login_username"), SaveData.username, "player_1")
	_username.max_length = 20
	_email = _field(form, Texts.t("login_email"), SaveData.email, "player@example.com")
	_username.text_submitted.connect(func(_t: String) -> void: _email.grab_focus())
	_email.text_submitted.connect(func(_t: String) -> void: _submit())

	_status = UiKit.menu_label("", 15, Color("#FF9A8A"))
	box.add_child(_status)

	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override(&"separation", 32)
	box.add_child(row)
	var ok := UiKit.menu_button(Texts.t("login_ok"), _submit, Vector2(200, 50))
	var cancel := UiKit.menu_button(Texts.t("login_cancel"), _close.bind(false), Vector2(200, 50))
	row.add_child(ok)
	row.add_child(cancel)
	UiKit.link_focus([_username, _email, ok, cancel], true, false)
	ok.focus_neighbor_right = ok.get_path_to(cancel)
	cancel.focus_neighbor_left = cancel.get_path_to(ok)
	_username.grab_focus.call_deferred()


func _field(parent: Control, label_text: String, value: String, placeholder: String) -> LineEdit:
	var label := UiKit.menu_label(label_text, 15)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	parent.add_child(label)
	var edit := UiKit.menu_line_edit(value, placeholder, 300.0)
	parent.add_child(edit)
	return edit


func _submit() -> void:
	var name := _username.text.strip_edges()
	var address := _email.text.strip_edges()
	if not SaveData.is_valid_username(name):
		_status.text = Texts.t("login_invalid_username")
		_username.grab_focus()
		return
	if not SaveData.is_valid_email(address):
		_status.text = Texts.t("login_invalid_email")
		_email.grab_focus()
		return
	Audio.play_sfx(&"confirm")
	SaveData.login(name, address)
	_close(true)


func _close(logged_in: bool) -> void:
	closed.emit(logged_in)
	queue_free()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"pause") or event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		Audio.play_sfx(&"click")
		_close(false)
