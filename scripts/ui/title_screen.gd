extends Control
## Title screen (main menu). Owner: Developer B.
## Drawn over room1, which runs behind it with input disabled. main_flow.gd reacts to the signals.

signal play_pressed
signal shop_pressed
signal quit_pressed

var _menu: VBoxContainer


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	Texts.language_changed.connect(func(_l: String) -> void: _build())
	_build()


func _build() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()

	# darker on the left where the menu sits, the level stays visible on the right
	var shade := TextureRect.new()
	var grad := Gradient.new()
	grad.set_color(0, Color(0, 0, 0, 0.85))
	grad.set_color(1, Color(0, 0, 0, 0.1))
	var tex := GradientTexture2D.new()
	tex.gradient = grad
	tex.fill_to = Vector2(1, 0)
	shade.texture = tex
	shade.stretch_mode = TextureRect.STRETCH_SCALE
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(shade)

	_menu = VBoxContainer.new()
	_menu.set_anchors_preset(Control.PRESET_CENTER_LEFT)
	_menu.grow_vertical = Control.GROW_DIRECTION_BOTH
	_menu.position.x = 120
	_menu.add_theme_constant_override("separation", 14)
	add_child(_menu)

	var logo := UiKit.label("DIAMOND RUSH", 72, HORIZONTAL_ALIGNMENT_LEFT)
	logo.add_theme_color_override("font_color", UiKit.ACCENT)
	_menu.add_child(logo)
	var tagline := UiKit.label(Texts.t("title_tagline"), 24, HORIZONTAL_ALIGNMENT_LEFT)
	tagline.modulate.a = 0.8
	_menu.add_child(tagline)
	_menu.add_child(_spacer(28))

	for b: Button in [
		UiKit.button(Texts.t("title_play"), play_pressed.emit),
		UiKit.button(Texts.t("title_shop"), shop_pressed.emit),
		UiKit.button(Texts.t("title_language"), Texts.cycle_language),
		UiKit.button(Texts.t("title_quit"), quit_pressed.emit),
	]:
		b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		_menu.add_child(b)
	focus()


## Puts keyboard focus on Play (call when the screen is shown again).
func focus() -> void:
	if is_instance_valid(_menu):
		UiKit.focus_first(_menu)


func _spacer(h: float) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(0, h)
	return c
