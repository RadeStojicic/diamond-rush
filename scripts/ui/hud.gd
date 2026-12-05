extends Control
## In-room HUD: room name, fragment counter (top right), controls hint, short notices.
## Owner: Developer B. Short messages (message blocks, the snake's lines, hints) go to the
## stone tablet at the bottom (MessageTablet).
## Lives on a CanvasLayer (screen space), so it does not scroll with the level camera.

const NOTICE_TIME := 2.0
## Seconds a message-block text stays after the hero steps off the block.
const MESSAGE_LINGER := 0.5
## Fragment counter: small stone panel (message tablet 9-slice) in the top-right corner,
## always visible in a room with fragments, updated on every pickup.
const TABLET_DIR := "res://assets/ui/message_tablet/"
const FRAGMENT_PANEL_SIZE := Vector2(264, 60)
const FRAGMENT_TEXT_COLOR := Color("#ECE2C4")
const FRAGMENT_OUTLINE := Color("#1E1812")

var level: Node = null:  # LevelController (LevelAPI, contract 7.4); set by main_flow.gd
	set = _set_level

var _room_label: Label
var _fragment_panel: Control
var _fragment_label: Label
var _hint_label: Label
var _notice: Label
var _notice_tween: Tween
var _room_id := ""
var _collected := 0
var _total := 0
var _tablet: MessageTablet


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

	_room_label = UiKit.label("", 22, HORIZONTAL_ALIGNMENT_LEFT)
	_room_label.position = Vector2(24, 16)
	add_child(_room_label)

	_build_fragment_panel()

	_hint_label = UiKit.label("", 16)
	_hint_label.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_hint_label.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_hint_label.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_hint_label.offset_bottom = -12
	_hint_label.modulate.a = 0.75
	add_child(_hint_label)

	_notice = UiKit.label("", 34)
	_notice.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_notice.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_notice.offset_top = 90
	_notice.modulate.a = 0.0
	add_child(_notice)

	_tablet = MessageTablet.new()
	_tablet.name = "MessageTablet"
	add_child(_tablet)

	EventBus.room_loaded.connect(_on_room_loaded)
	EventBus.message_shown.connect(func(id: String) -> void: show_message(Texts.t(id), &"note", "msg_" + id))
	# stepping off a message block closes its text soon (MESSAGE_LINGER s)
	EventBus.message_left.connect(func(id: String) -> void: _tablet.dismiss("msg_" + id, MESSAGE_LINGER))
	EventBus.diamond_collected.connect(_on_diamond_collected)
	EventBus.exit_opened.connect(func(_c: Vector2i) -> void: show_notice(Texts.t("hud_exit_open")))
	EventBus.rewound.connect(_sync_from_level.unbind(1))
	EventBus.undo_performed.connect(_sync_from_level.unbind(1))
	EventBus.room_restarted.connect(_sync_from_level.unbind(1))
	Texts.language_changed.connect(func(_l: String) -> void: _refresh())
	_refresh()


## Short centred message that fades out (exit open, missing level, ...).
func show_notice(text: String, time: float = NOTICE_TIME) -> void:
	_notice.text = text
	if _notice_tween:
		_notice_tween.kill()
	_notice.modulate.a = 1.0
	_notice_tween = create_tween()
	_notice_tween.tween_interval(time)
	_notice_tween.tween_property(_notice, "modulate:a", 0.0, 0.5)


## Queues a message on the stone tablet (see MessageTablet.show_message).
func show_message(text: String, icon: StringName = &"note", tag: String = "", on_done := Callable()) -> void:
	_tablet.show_message(text, icon, tag, on_done)


func tablet() -> MessageTablet:
	return _tablet


func _set_level(value: Node) -> void:
	level = value
	if level == null:
		return
	if level.has_signal("gate_locked") and not level.gate_locked.is_connected(_on_gate_locked):
		level.gate_locked.connect(_on_gate_locked)
	if level.has_signal("dialog_requested") and not level.dialog_requested.is_connected(_on_dialog_requested):
		level.dialog_requested.connect(_on_dialog_requested)


## The level waits until dialog_finished(): one tablet message per line, snake icon.
func _on_dialog_requested(lines: PackedStringArray) -> void:
	for i in lines.size():
		var last := i == lines.size() - 1
		_tablet.show_message(Texts.t(lines[i]), &"snake", "", _finish_dialog if last else Callable())


func _finish_dialog() -> void:
	if level != null and level.has_method("dialog_finished"):
		level.dialog_finished()


## Walked into the closed gate.
func _on_gate_locked(fragments_missing: int, key_missing: bool) -> void:
	var id := "hint_gate_both" if fragments_missing > 0 and key_missing else ("hint_gate_key" if key_missing else "hint_gate_fragments")
	show_message(Texts.t(id, { "n": fragments_missing }), &"warning", "gate")


func _on_room_loaded(room_id: String) -> void:
	_room_id = room_id
	_tablet.clear()
	_sync_from_level()


func _on_diamond_collected(_cell: Vector2i, collected: int, total: int) -> void:
	_collected = collected
	_total = total
	_refresh()
	_bump(_fragment_panel)


func _sync_from_level() -> void:
	if level != null and level.has_method("get_diamonds"):
		var d: Vector2i = level.get_diamonds()
		_collected = d.x
		_total = d.y
		# The goal is the fragments that open the gate (room1: 15 of 18), the same number the
		# diamond_collected event carries.
		var sim = level.get("state")
		if sim != null and sim.has_method("needed"):
			_total = sim.needed()
	_refresh()


func _refresh() -> void:
	var n := Consts.ROOMS.find(_room_id) + 1
	_room_label.text = Texts.t("hud_room", { "n": n, "name": Texts.t("room_name_" + _room_id) }) if n > 0 else ""
	_fragment_label.text = Texts.t("hud_fragment", { "n": _collected, "total": _total })
	_fragment_panel.visible = _total > 0
	_hint_label.text = Texts.t("hud_hint")


func _build_fragment_panel() -> void:
	_fragment_panel = Control.new()
	_fragment_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fragment_panel.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_fragment_panel.offset_left = -FRAGMENT_PANEL_SIZE.x - 16
	_fragment_panel.offset_right = -16
	_fragment_panel.offset_top = 12
	_fragment_panel.offset_bottom = 12 + FRAGMENT_PANEL_SIZE.y
	add_child(_fragment_panel)

	var back := NinePatchRect.new()
	if ResourceLoader.exists(TABLET_DIR + "message_tablet_9slice.png"):
		back.texture = load(TABLET_DIR + "message_tablet_9slice.png")
	back.patch_margin_left = 24
	back.patch_margin_right = 24
	back.patch_margin_top = 20
	back.patch_margin_bottom = 20
	back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	back.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_fragment_panel.add_child(back)

	# icon + text as one row, centred in the panel
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override(&"separation", 10)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_fragment_panel.add_child(row)

	var icon := TextureRect.new()
	if ResourceLoader.exists(TABLET_DIR + "msg_icon_fragment.png"):
		icon.texture = load(TABLET_DIR + "msg_icon_fragment.png")
	icon.custom_minimum_size = Vector2(32, 32)
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	icon.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(icon)

	_fragment_label = Label.new()
	_fragment_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_fragment_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_fragment_label.add_theme_font_override(&"font", UiKit.pixel_font())
	_fragment_label.add_theme_font_size_override(&"font_size", 20)
	_fragment_label.add_theme_color_override(&"font_color", FRAGMENT_TEXT_COLOR)
	_fragment_label.add_theme_color_override(&"font_outline_color", FRAGMENT_OUTLINE)
	_fragment_label.add_theme_constant_override(&"outline_size", 4)
	row.add_child(_fragment_label)
	_fragment_panel.visible = false


## Text of the fragment counter ("" when hidden).
func fragment_text() -> String:
	return _fragment_label.text if _fragment_panel.visible else ""


func _bump(node: Control) -> void:
	node.pivot_offset = node.size / 2
	var tw := create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(node, "scale", Vector2.ONE * 1.25, 0.08)
	tw.tween_property(node, "scale", Vector2.ONE, 0.2)
