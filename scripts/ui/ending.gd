extends Control
## Ending screen. Owner: Developer B.
## TEMPORARY (B4): a title, a line of text and Continue. B5 replaces it with the real ending
## (system message, STAY / RESTORE HIM choice, two endings) and keeps the `finished` signal.

signal finished


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(UiKit.backdrop(Color(0, 0, 0, 0.85)))
	var box := UiKit.centered_column(24)
	add_child(box)
	box.add_child(UiKit.label(Texts.t("ending_temp_title"), 56))
	box.add_child(UiKit.label(Texts.t("ending_temp_text"), 22))
	box.add_child(UiKit.button(Texts.t("continue"), finished.emit, 240))
	UiKit.focus_first(box)
