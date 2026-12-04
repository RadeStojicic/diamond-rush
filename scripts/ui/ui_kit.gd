class_name UiKit
extends RefCounted
## Shared builders for the placeholder UI (grey boxes, default font). Owner: Developer B.
## B6 replaces the look with the designers' Theme in one place: here.

const DIM := Color(0, 0, 0, 0.6)
const PANEL := Color(0.08, 0.08, 0.1, 0.92)
const ACCENT := Color(1.0, 0.82, 0.3)


static func label(text: String, size: int = 20, align := HORIZONTAL_ALIGNMENT_CENTER) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = align
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	l.add_theme_constant_override("outline_size", maxi(2, size / 8))
	return l


## Menu button; plays the click sound and fires `on_pressed`.
static func button(text: String, on_pressed: Callable, width: float = 300.0) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(width, 48)
	b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	b.add_theme_font_size_override("font_size", 22)
	b.pressed.connect(func() -> void:
		Audio.play_sfx(&"click")
		on_pressed.call())
	return b


## Full-screen colour rect that blocks clicks to whatever is behind it.
static func backdrop(color: Color = DIM) -> ColorRect:
	var r := ColorRect.new()
	r.color = color
	r.set_anchors_preset(Control.PRESET_FULL_RECT)
	r.mouse_filter = Control.MOUSE_FILTER_STOP
	return r


## Vertical box centred on the screen (stays centred on any aspect ratio).
static func centered_column(separation: int = 16) -> VBoxContainer:
	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_CENTER)
	box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	box.grow_vertical = Control.GROW_DIRECTION_BOTH
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", separation)
	return box


## Gives keyboard focus to the first button so arrows + Enter work in every menu.
static func focus_first(container: Node) -> void:
	for child in container.get_children():
		if child is Button and child.visible and not child.disabled:
			child.grab_focus.call_deferred()
			return
