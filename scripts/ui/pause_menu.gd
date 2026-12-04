extends Control
## Pause menu (Esc during a room). Owner: Developer B.
## main_flow.gd pauses the tree and reacts to the signals; this screen only shows buttons.

signal resume_pressed
signal restart_pressed
signal shop_pressed
signal title_pressed

var _menu: VBoxContainer


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	Texts.language_changed.connect(func(_l: String) -> void: _build())
	_build()


func _build() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	add_child(UiKit.backdrop())
	_menu = UiKit.centered_column(14)
	add_child(_menu)
	_menu.add_child(UiKit.label(Texts.t("pause_title"), 48))
	_menu.add_child(UiKit.button(Texts.t("pause_resume"), resume_pressed.emit))
	_menu.add_child(UiKit.button(Texts.t("pause_restart"), restart_pressed.emit))
	_menu.add_child(UiKit.button(Texts.t("pause_shop"), shop_pressed.emit))
	_menu.add_child(UiKit.button(Texts.t("pause_fullscreen"), Display.toggle_fullscreen))
	_menu.add_child(UiKit.button(Texts.t("pause_to_title"), title_pressed.emit))
	focus()


func focus() -> void:
	if is_instance_valid(_menu):
		UiKit.focus_first(_menu)
