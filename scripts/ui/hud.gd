extends Control
## In-room HUD: room name, diamonds, controls hint, short notices. Owner: Developer B.
## Lives on a CanvasLayer (screen space), so it does not scroll with the level camera.

const NOTICE_TIME := 2.0

var level: Node = null   # LevelController (LevelAPI, contract 7.4); set by main_flow.gd

var _room_label: Label
var _diamond_label: Label
var _hint_label: Label
var _notice: Label
var _notice_tween: Tween
var _message: PanelContainer
var _message_label: Label
var _message_tween: Tween
var _message_id := ""
var _room_id := ""
var _collected := 0
var _total := 0


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

	_room_label = UiKit.label("", 22, HORIZONTAL_ALIGNMENT_LEFT)
	_room_label.position = Vector2(24, 16)
	add_child(_room_label)

	_diamond_label = UiKit.label("", 26, HORIZONTAL_ALIGNMENT_RIGHT)
	_diamond_label.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_diamond_label.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_diamond_label.offset_right = -24
	_diamond_label.offset_top = 14
	_diamond_label.add_theme_color_override("font_color", UiKit.ACCENT)
	add_child(_diamond_label)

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

	_build_message_panel()
	EventBus.message_nearby.connect(_on_message_nearby)
	EventBus.message_left.connect(_on_message_left)
	EventBus.room_loaded.connect(_on_room_loaded)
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


## Wall message "carved in stone" at the bottom of the screen (a panel, not text on the wall,
## because the wall can rotate with its chamber).
func _build_message_panel() -> void:
	_message = PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.22, 0.2, 0.17, 0.92)
	style.border_color = Color(0.45, 0.4, 0.32)
	style.set_border_width_all(3)
	style.set_corner_radius_all(4)
	style.content_margin_left = 28
	style.content_margin_right = 28
	style.content_margin_top = 14
	style.content_margin_bottom = 14
	_message.add_theme_stylebox_override("panel", style)
	_message.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_message.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_message.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_message.offset_bottom = -48
	_message_label = UiKit.label("", 24)
	_message_label.add_theme_color_override("font_color", Color(0.93, 0.88, 0.75))
	_message.add_child(_message_label)
	_message.modulate.a = 0.0
	add_child(_message)


func _on_message_nearby(msg_id: String) -> void:
	_message_id = msg_id
	_message_label.text = Texts.t(msg_id)
	_fade_message(1.0)


func _on_message_left(msg_id: String) -> void:
	if msg_id == _message_id:
		_message_id = ""
		_fade_message(0.0)


func _fade_message(to: float) -> void:
	if _message_tween:
		_message_tween.kill()
	_message_tween = create_tween()
	_message_tween.tween_property(_message, "modulate:a", to, 0.25)


func _on_room_loaded(room_id: String) -> void:
	_room_id = room_id
	_message_id = ""
	_message.modulate.a = 0.0
	_sync_from_level()


func _on_diamond_collected(_cell: Vector2i, collected: int, total: int) -> void:
	_collected = collected
	_total = total
	_refresh()
	_bump(_diamond_label)


func _sync_from_level() -> void:
	if level != null and level.has_method("get_diamonds"):
		var d: Vector2i = level.get_diamonds()
		_collected = d.x
		_total = d.y
	_refresh()


func _refresh() -> void:
	var n := Consts.ROOMS.find(_room_id) + 1
	_room_label.text = Texts.t("hud_room", { "n": n, "name": Texts.t("room_name_" + _room_id) }) if n > 0 else ""
	_diamond_label.text = Texts.t("hud_diamonds", { "collected": _collected, "total": _total }) if _total > 0 else ""
	_hint_label.text = Texts.t("hud_hint")
	if not _message_id.is_empty():
		_message_label.text = Texts.t(_message_id)


func _bump(node: Control) -> void:
	node.pivot_offset = node.size / 2
	var tw := create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(node, "scale", Vector2.ONE * 1.25, 0.08)
	tw.tween_property(node, "scale", Vector2.ONE, 0.2)
