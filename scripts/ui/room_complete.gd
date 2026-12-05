class_name RoomCompletePanel
extends Control
## "ROOM COMPLETE" panel: fragments x / needed, the key diamond (lit when found), NEXT ROOM.
## Owner: Developer B. main_flow.gd shows it when a room is completed; `next_pressed` goes on.

signal next_pressed

const KEY_ICON := "res://assets/objects/diamond_blue_big.png"
const FRAGMENT_ICON := "res://assets/ui/message_tablet/msg_icon_fragment.png"

var fragments := 0
var needed := 0
var has_key := false
## The room's key diamond picture (red in the Ice Hall) and a fragment picture whose colour the
## fragment icon takes; null = the blue / purple files.
var key_texture: Texture2D = null
var fragment_reference: Texture2D = null
## Last room: the button says CONTINUE (the ending comes next) instead of NEXT ROOM.
var last_room := false
var _done := false


static func create(collected: int, total: int, key: bool, last: bool = false,
		key_tex: Texture2D = null, fragment_ref: Texture2D = null) -> RoomCompletePanel:
	var p := RoomCompletePanel.new()
	p.key_texture = key_tex
	p.fragment_reference = fragment_ref
	p.fragments = collected
	p.needed = total
	p.has_key = key
	p.last_room = last
	return p


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var dim := UiKit.backdrop(Color(0, 0, 0, 0.45))
	add_child(dim)
	var panel := UiKit.menu_panel(Vector2(520, 300))
	add_child(panel)

	var box := VBoxContainer.new()
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override(&"separation", 22)
	panel.add_child(box)
	var title := UiKit.menu_label(Texts.t("room_complete_title"), 28)
	title.add_theme_color_override(&"font_color", UiKit.ACCENT)
	box.add_child(title)

	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override(&"separation", 14)
	box.add_child(row)
	var frag_icon := _icon(FRAGMENT_ICON, Vector2(32, 32), Color.WHITE)
	frag_icon.texture = UiKit.tinted_like(frag_icon.texture, fragment_reference)
	row.add_child(frag_icon)
	# spare fragments do not count past the number the gate needed
	var shown := mini(fragments, needed) if needed > 0 else fragments
	row.add_child(UiKit.menu_label(Texts.t("room_complete_fragments", { "n": shown, "total": needed }), 22))
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(24, 0)
	row.add_child(gap)
	# key diamond: full colour when found, dark when not
	var key_icon := _icon(KEY_ICON, Vector2(40, 40), Color.WHITE if has_key else Color(0.25, 0.25, 0.3, 0.8))
	if key_texture != null:
		key_icon.texture = key_texture
	row.add_child(key_icon)

	var next := UiKit.menu_button(Texts.t("menu_continue" if last_room else "room_complete_next"), _next)
	box.add_child(next)
	UiKit.link_focus([next])

	# panel pops in
	panel.pivot_offset = panel.size / 2
	panel.scale = Vector2.ONE * 0.85
	panel.modulate.a = 0.0
	dim.modulate.a = 0.0
	var tw := create_tween().set_parallel(true).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(panel, "scale", Vector2.ONE, 0.3)
	tw.tween_property(panel, "modulate:a", 1.0, 0.2)
	tw.tween_property(dim, "modulate:a", 1.0, 0.3)


func _next() -> void:
	if _done:
		return
	_done = true
	next_pressed.emit()


func _icon(path: String, size: Vector2, tint: Color) -> TextureRect:
	var t := TextureRect.new()
	t.texture = load(path) if ResourceLoader.exists(path) else null
	t.custom_minimum_size = size
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	t.modulate = tint
	return t
