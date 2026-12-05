class_name LoginPanel
extends Control
## Log in: username + email on the stone panel (no password, a demo account). Owner: Developer B.
## Temple-stone look like the main menu (StoneButton); each label sits above its field.
## Used by the main menu and the shop. Emits `closed(logged_in)` and frees itself. Esc = cancel.
## The email gets the Payten payment receipt; the username's account holds the bought skins.

signal closed(logged_in: bool)

const PANEL_SIZE := Vector2(600, 410)
const MARGIN := 56.0
const BUTTON_SIZE := Vector2(210, 62)

var _username: LineEdit
var _email: LineEdit
var _status: Label


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	process_mode = Node.PROCESS_MODE_ALWAYS   # also over the pause menu's shop
	add_child(UiKit.backdrop(Color(0, 0, 0, 0.6)))
	# temple stone like the main menu (StoneButton): a dark slab, carved text, sunken fields
	var panel := StoneButton.panel(PANEL_SIZE)
	add_child(panel)
	# the designer's vines on two corners
	var vine_tl := StoneButton.sprite(StoneButton._load("vine_corner_b.png"))
	vine_tl.position = Vector2(4, 2)
	panel.add_child(vine_tl)
	var vine_tr := StoneButton.sprite(StoneButton._load("vine_corner_a.png"))
	vine_tr.position = Vector2(PANEL_SIZE.x - vine_tr.size.x - 2, 2)
	panel.add_child(vine_tr)

	var box := VBoxContainer.new()
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	box.offset_left = MARGIN
	box.offset_right = -MARGIN
	box.offset_top = 28
	box.offset_bottom = -32
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override(&"separation", 6)
	panel.add_child(box)
	var title := StoneButton.carved_label(Texts.t("login_title"), 30)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)
	var hint := StoneButton.carved_label(Texts.t("login_hint"), 14, StoneButton.SMALL_COLOR)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(hint)
	box.add_child(_gap(12))

	_username = _field(box, Texts.t("login_username"), SaveData.username, "player_1")
	_username.max_length = 20
	box.add_child(_gap(8))
	_email = _field(box, Texts.t("login_email"), SaveData.email, "player@example.com")
	_username.text_submitted.connect(func(_t: String) -> void: _email.grab_focus())
	_email.text_submitted.connect(func(_t: String) -> void: _submit())

	_status = StoneButton.carved_label("", 14, Color("#FF9A8A"))
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status.custom_minimum_size.y = 22
	box.add_child(_status)

	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override(&"separation", 28)
	box.add_child(row)
	var ok := StoneButton.create(Texts.t("login_ok"), _submit, "button", BUTTON_SIZE)
	var cancel := StoneButton.create(Texts.t("login_cancel"), _close.bind(false), "button", BUTTON_SIZE)
	for b: StoneButton in [ok, cancel]:
		b.caption_size = 20
		b.shard_sides = []   # side by side: the ring and the cyan text show which one
		row.add_child(b)
	UiKit.link_focus([_username, _email, ok, cancel], true, false)
	ok.focus_neighbor_right = ok.get_path_to(cancel)
	cancel.focus_neighbor_left = cancel.get_path_to(ok)
	_username.grab_focus.call_deferred()


## The label on its own line, the field under it, the full width of the panel.
func _field(parent: Control, label_text: String, value: String, placeholder: String) -> LineEdit:
	var label := StoneButton.carved_label(label_text, 16, StoneButton.SMALL_COLOR)
	parent.add_child(label)
	var edit := StoneButton.field(value, placeholder, PANEL_SIZE.x - 2 * MARGIN)
	parent.add_child(edit)
	return edit


func _gap(h: float) -> Control:
	var c := Control.new()
	c.custom_minimum_size.y = h
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c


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
