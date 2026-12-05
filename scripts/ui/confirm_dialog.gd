class_name ConfirmDialog
extends Control
## Question with YES / NO on the stone panel. Owner: Developer B.
## Emits `answered(yes)` and frees itself. Esc = NO. NO has the focus first (the safe answer).

signal answered(yes: bool)

var question := ""


static func create(text: String) -> ConfirmDialog:
	var d := ConfirmDialog.new()
	d.question = text
	return d


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(UiKit.backdrop(Color(0, 0, 0, 0.6)))
	var panel := UiKit.menu_panel(Vector2(560, 220))
	add_child(panel)

	var box := VBoxContainer.new()
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	box.offset_left = 40
	box.offset_right = -40
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override(&"separation", 28)
	panel.add_child(box)
	var label := UiKit.menu_label(question, 18)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(label)

	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override(&"separation", 32)
	box.add_child(row)
	var yes := UiKit.menu_button(Texts.t("confirm_yes"), _answer.bind(true), Vector2(170, 50))
	var no := UiKit.menu_button(Texts.t("confirm_no"), _answer.bind(false), Vector2(170, 50))
	row.add_child(yes)
	row.add_child(no)
	UiKit.link_focus([no, yes])
	# left / right between the two buttons as well
	yes.focus_neighbor_right = yes.get_path_to(no)
	no.focus_neighbor_left = no.get_path_to(yes)


func _answer(yes: bool) -> void:
	answered.emit(yes)
	queue_free()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"pause") or event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		Audio.play_sfx(&"click")
		_answer(false)
