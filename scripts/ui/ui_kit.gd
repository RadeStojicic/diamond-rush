class_name UiKit
extends RefCounted
## Shared builders for the placeholder UI (grey boxes, default font). Owner: Developer B.
## B6 replaces the look with the designers' Theme in one place: here.

const DIM := Color(0, 0, 0, 0.6)
const PANEL := Color(0.08, 0.08, 0.1, 0.92)
const ACCENT := Color(1.0, 0.82, 0.3)
## Retro font for the tablet and system texts (assets/fonts/README.md).
const PIXEL_FONT := "res://assets/fonts/pixel.ttf"

static var _pixel_font: Font = null


## assets/fonts/pixel.ttf when it exists, else a monospace system font drawn without smoothing.
static func pixel_font() -> Font:
	if _pixel_font == null:
		if ResourceLoader.exists(PIXEL_FONT):
			_pixel_font = load(PIXEL_FONT) as Font
		else:
			var f := SystemFont.new()
			f.font_names = PackedStringArray(["Consolas", "Lucida Console", "DejaVu Sans Mono", "Courier New", "Monospace"])
			f.font_weight = 700
			f.antialiasing = TextServer.FONT_ANTIALIASING_NONE
			f.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_DISABLED
			_pixel_font = f
	return _pixel_font


## Menu art (assets/ui/main_menu/ui, menu_mockup_v2.png).
const MENU_ART := "res://assets/ui/main_menu/ui/"
const MENU_TEXT := Color("#F0E8C8")
const MENU_TEXT_DISABLED := Color("#827C6E")
const MENU_OUTLINE := Color("#1A140E")
const MENU_FOCUS := Color("#7FE6F0")
const MENU_BUTTON_SIZE := Vector2(340, 58)
const MENU_FONT_SIZE := 18

static var _menu_styles: Dictionary = {}


## A menu picture (Nearest filtering comes from the project setting), or null if missing.
static func menu_art(file: String) -> Texture2D:
	var path := MENU_ART + file
	return load(path) as Texture2D if ResourceLoader.exists(path) else null


## Label in the menu font: cream text with a dark outline.
static func menu_label(text: String, size: int = MENU_FONT_SIZE, color: Color = MENU_TEXT) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.add_theme_font_override(&"font", pixel_font())
	l.add_theme_font_size_override(&"font_size", size)
	l.add_theme_color_override(&"font_color", color)
	l.add_theme_color_override(&"font_outline_color", MENU_OUTLINE)
	l.add_theme_constant_override(&"outline_size", 4)
	return l


## Stone menu button (button_normal / _selected / _disabled.png), 340 x 58 by default.
## The pictures are 352 x 70: the extra 6 px on each side is the glow around the frame.
## Focus or hover shows the selected picture; plays "confirm" and calls `on_pressed`.
static func menu_button(text: String, on_pressed: Callable, size: Vector2 = MENU_BUTTON_SIZE) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = size
	b.size = size
	b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	b.focus_mode = Control.FOCUS_ALL
	b.add_theme_font_override(&"font", pixel_font())
	b.add_theme_font_size_override(&"font_size", MENU_FONT_SIZE)
	for c in [&"font_color", &"font_hover_color", &"font_focus_color", &"font_pressed_color", &"font_hover_pressed_color"]:
		b.add_theme_color_override(c, MENU_TEXT)
	b.add_theme_color_override(&"font_disabled_color", MENU_TEXT_DISABLED)
	b.add_theme_color_override(&"font_outline_color", MENU_OUTLINE)
	b.add_theme_constant_override(&"outline_size", 4)
	var normal := _menu_style("button_normal.png")
	var selected := _menu_style("button_selected.png")
	if normal != null:
		b.add_theme_stylebox_override(&"normal", normal)
		b.add_theme_stylebox_override(&"hover", selected)
		b.add_theme_stylebox_override(&"pressed", selected)
		b.add_theme_stylebox_override(&"hover_pressed", selected)
		b.add_theme_stylebox_override(&"focus", selected)
		b.add_theme_stylebox_override(&"disabled", _menu_style("button_disabled.png"))
	b.pressed.connect(func() -> void:
		Audio.play_sfx(&"confirm")
		on_pressed.call())
	# the mouse moves the focus too, so keyboard and mouse never show two selected buttons
	b.mouse_entered.connect(func() -> void:
		if not b.disabled and b.is_visible_in_tree():
			b.grab_focus())
	return b


static func _menu_style(file: String) -> StyleBoxTexture:
	if _menu_styles.has(file):
		return _menu_styles[file]
	var tex := menu_art(file)
	var box: StyleBoxTexture = null
	if tex != null:
		box = StyleBoxTexture.new()
		box.texture = tex
		box.set_texture_margin_all(14)   # 9-slice, so smaller buttons (YES / NO) keep their frame
		box.set_expand_margin_all(6)     # the glow sits outside the button
		box.set_content_margin_all(4)
	_menu_styles[file] = box
	return box


## Stone panel (panel_9slice.png, patch margins 24) of `size`, for settings, pause, dialogs.
static func menu_panel(size: Vector2) -> NinePatchRect:
	var p := NinePatchRect.new()
	p.texture = menu_art("panel_9slice.png")
	p.patch_margin_left = 24
	p.patch_margin_right = 24
	p.patch_margin_top = 24
	p.patch_margin_bottom = 24
	p.custom_minimum_size = size
	p.size = size
	p.set_anchors_preset(Control.PRESET_CENTER)
	p.offset_left = -size.x / 2
	p.offset_right = size.x / 2
	p.offset_top = -size.y / 2
	p.offset_bottom = size.y / 2
	p.mouse_filter = Control.MOUSE_FILTER_STOP
	return p


## The title picture (title_bg.png, else the placeholder) covering the screen under a dark
## overlay of `dim`: the background of credits and shop. Add the returned node first.
static func title_backdrop(dim: float = 0.7) -> Control:
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var black := backdrop(Color.BLACK)
	black.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(black)
	var art := TextureRect.new()
	art.texture = menu_art("title_bg.png")
	if art.texture == null:
		art.texture = menu_art("title_placeholder_full.png")
	art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(art)
	var shade := backdrop(Color(0, 0, 0, dim))
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(shade)
	return root


## Stone 9-slice style (panel_9slice.png) for containers such as shop cards.
static func menu_panel_style(content_margin: float = 16.0) -> StyleBoxTexture:
	var box := StyleBoxTexture.new()
	box.texture = menu_art("panel_9slice.png")
	box.set_texture_margin_all(24)
	box.set_content_margin_all(content_margin)
	return box


## Text field in the menu look: dark stone, gold border, cyan border when focused.
static func menu_line_edit(value: String, placeholder: String, width: float = 360.0) -> LineEdit:
	var e := LineEdit.new()
	e.text = value
	e.placeholder_text = placeholder
	e.custom_minimum_size = Vector2(width, 40)
	e.add_theme_font_override(&"font", pixel_font())
	e.add_theme_font_size_override(&"font_size", 16)
	e.add_theme_color_override(&"font_color", MENU_TEXT)
	e.add_theme_color_override(&"font_placeholder_color", MENU_TEXT_DISABLED)
	e.add_theme_color_override(&"caret_color", MENU_FOCUS)
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color(0.09, 0.075, 0.06, 0.92)
	normal.border_color = Color("#8A7444")
	normal.set_border_width_all(2)
	normal.set_content_margin_all(8)
	var focus := normal.duplicate() as StyleBoxFlat
	focus.border_color = MENU_FOCUS
	e.add_theme_stylebox_override(&"normal", normal)
	e.add_theme_stylebox_override(&"focus", focus)
	return e


## Up / down focus between `buttons` (enabled, visible ones) with wrap-around, a click on
## every focus change, and focus on the first one. Disabled buttons are skipped.
static func link_focus(buttons: Array, play_sound: bool = true, grab_first: bool = true) -> void:
	var usable: Array[Control] = []
	for b: Control in buttons:
		var off: bool = b is BaseButton and (b as BaseButton).disabled
		b.focus_mode = Control.FOCUS_NONE if off or not b.visible else Control.FOCUS_ALL
		if not off and b.visible:
			usable.append(b)
	for i in usable.size():
		var b := usable[i]
		var up := usable[(i - 1 + usable.size()) % usable.size()]
		var down := usable[(i + 1) % usable.size()]
		b.focus_neighbor_top = b.get_path_to(up)
		b.focus_neighbor_bottom = b.get_path_to(down)
		b.focus_previous = b.focus_neighbor_top
		b.focus_next = b.focus_neighbor_bottom
		if play_sound and not b.has_meta(&"focus_sound"):
			b.set_meta(&"focus_sound", true)
			b.focus_entered.connect(func() -> void:
				if b.has_meta(&"focus_ready"):
					Audio.play_sfx(&"click"))
	if grab_first and not usable.is_empty():
		usable[0].grab_focus.call_deferred()
	# clicks only from the next frame: no click for the automatic first focus
	(func() -> void:
		for b in usable:
			if is_instance_valid(b):
				b.set_meta(&"focus_ready", true)).call_deferred()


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


## Gives the pixels of `rect` the hue `hue` and scales their saturation. With near_hue >= 0
## only pixels within 0.2 of that hue (and not grey) change.
static func recolour(img: Image, rect: Rect2i, hue: float, sat_ratio: float, near_hue: float) -> void:
	rect = rect.intersection(Rect2i(Vector2i.ZERO, img.get_size()))
	for y in range(rect.position.y, rect.end.y):
		for x in range(rect.position.x, rect.end.x):
			var c := img.get_pixel(x, y)
			if c.a == 0.0:
				continue
			if near_hue >= 0.0 and (c.s < 0.12 or absf(wrapf(c.h - near_hue, -0.5, 0.5)) > 0.2):
				continue
			c.h = hue   # one hue for every pixel, so no stray highlight keeps the old colour
			c.s = clampf(c.s * sat_ratio, 0.0, 1.0)
			img.set_pixel(x, y, c)


## Average colour of the clearly coloured pixels (hue averaged on the circle); alpha 0 if none.
static func main_colour(img: Image) -> Color:
	if img == null:
		return Color(0, 0, 0, 0)
	img = img.duplicate() as Image
	img.decompress()
	img.convert(Image.FORMAT_RGBA8)
	var hx := 0.0
	var hy := 0.0
	var sat := 0.0
	var val := 0.0
	var n := 0
	for y in img.get_height():
		for x in img.get_width():
			var c := img.get_pixel(x, y)
			if c.a < 0.5 or c.s < 0.3 or c.v < 0.3:
				continue
			hx += cos(c.h * TAU)
			hy += sin(c.h * TAU)
			sat += c.s
			val += c.v
			n += 1
	if n == 0:
		return Color(0, 0, 0, 0)
	return Color.from_hsv(fposmod(atan2(hy, hx) / TAU, 1.0), sat / n, val / n)


## `base` recoloured to the main colour of `reference` (same shape and shading), e.g. the purple
## fragment icon in the aqua of the Ice Hall fragments. `base` itself when either is missing or
## the colours already match.
static func tinted_like(base: Texture2D, reference: Texture2D) -> Texture2D:
	if base == null or reference == null:
		return base
	var img := base.get_image()
	img.decompress()
	img.convert(Image.FORMAT_RGBA8)
	var have := main_colour(img)
	var want := main_colour(reference.get_image())
	if have.a == 0.0 or want.a == 0.0 or absf(wrapf(want.h - have.h, -0.5, 0.5)) < 0.03:
		return base
	recolour(img, Rect2i(Vector2i.ZERO, img.get_size()), want.h, want.s / maxf(have.s, 0.01), -1.0)
	return ImageTexture.create_from_image(img)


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
