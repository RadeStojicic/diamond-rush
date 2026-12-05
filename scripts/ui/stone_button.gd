class_name StoneButton
extends Button
## A temple-stone slab for the main menu: the designer's sprites in assets/ui/main_menu/stone
## (README.txt). Owner: Developer B (built by A for the main menu redesign, agreed).
##
## The sprites are drawn for 1920 x 1080: the 1280 x 720 stage is shown 1.5x, so every sprite
## is drawn at 1 / DESIGN_SCALE in stage units (pixel for pixel on a 1080p screen). The button's
## rect is the whole sprite, 8 px padding included (room for the selection ring).
## - "button": button_stone.png 516 x 112; "plaque": plaque_stone.png 384 x 124. Native size,
##   or any other size as a 9-slice (the login's LOG IN / CANCEL).
## - Selected (keyboard focus; the mouse moves the focus too): the *_selected sprite (a thin cyan
##   ring) on top, its alpha pulsing 75 % <-> 100 % over 1.5 s, the text cyan, and a crystal shard
##   floating 20 px left and right of the stone (3 px, 1.2 s).
## - Pressed: the stone darkens 15 % for 0.1 s. The size never changes.
## - Text drawn in code so it can be translated: #F2C58E with a 3 px #3A2A18 outline.
## As a plaque (`interactive = false`) it only shows text: no focus, no mouse, no ring.

const ART_DIR := "res://assets/ui/main_menu/stone/"
const DESIGN_SCALE := 1.5
const PAD := 8.0                 # transparent padding around the stone in every slab sprite
const SLICE := 28                # 9-slice margin (padding + the stone's chipped edge), sprite px
const TEXT_COLOR := Color("#F2C58E")
const TEXT_FOCUS := Color("#8FE9F5")
const TEXT_DISABLED := Color("#9A8F78")
const TEXT_OUTLINE := Color("#3A2A18")
const OUTLINE_SIZE := 4          # 3 px at 1080p (2 stage px each side)
const SMALL_COLOR := Color("#CFC3A0")
const OUTLINE := Color("#5FE3FF")   # the cyan of the selection (text fields use it too)
const RING_LOW := 0.75
const RING_HIGH := 1.0
const RING_TIME := 1.5
const SHARD_GAP := 20.0          # 1080p px from the visible stone
const SHARD_BOB := 2.0           # 3 px at 1080p
const SHARD_TIME := 1.2
const PRESS_DARKEN := 0.85
const PRESS_TIME := 0.1
const DISABLED_TINT := Color(0.72, 0.72, 0.70)
const TEXT_LIFT := 2.0           # the slab's lower edge is thicker: text a little above the middle
const KINDS := {
	"button": ["button_stone.png", "button_stone_selected.png"],
	"plaque": ["plaque_stone.png", "plaque_stone_selected.png"],
}

## The main text (set this, not `text`).
var caption := "":
	set(v):
		caption = v
		if _face:
			_face.queue_redraw()
## A small line above the caption (the plaque's "PLAYING AS"); empty for none.
var small_caption := "":
	set(v):
		small_caption = v
		if _face:
			_face.queue_redraw()
var caption_size := 23
var small_size := 12
## A picture left of the caption (the LOG IN key) at `icon_at` (stage units in the button), the
## caption then centred on `caption_center`; both unset = everything centred.
var icon_texture: Texture2D = null
var icon_at := Vector2(-1, -1)
var caption_center := Vector2(-1, -1)
var interactive := true
## Which crystal shards show when selected: -1 left, 1 right.
var shard_sides: Array = [-1, 1]

static var _font: Font = null

var _slab: NinePatchRect
var _ring: NinePatchRect
var _face: Control
var _shards: Array[TextureRect] = []
var _t := 0.0
var _press_tween: Tween


## `kind`: "button" or "plaque". `stage_size`: Vector2.ZERO for the sprite's own size.
## `decor`: [[file, where], ...], where is "top_left", "top_right" or "bottom" (moss).
static func create(caption_text: String, on_pressed: Callable, kind := "button", stage_size := Vector2.ZERO, decor: Array = []) -> StoneButton:
	var b := StoneButton.new()
	b.caption = caption_text
	var tex := _load(KINDS[kind][0])
	var native := tex.get_size() / DESIGN_SCALE if tex != null else Vector2(344, 75)
	var s := native if stage_size == Vector2.ZERO else stage_size
	b.custom_minimum_size = s
	b.size = s
	b._build(kind, decor)
	if on_pressed.is_valid():
		b.pressed.connect(func() -> void:
			Audio.play_sfx(&"confirm")
			on_pressed.call())
	return b


## A plaque: same stone, text only, never focused.
static func plaque(decor: Array = []) -> StoneButton:
	var b := create("", Callable(), "plaque", Vector2.ZERO, decor)
	b.interactive = false
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return b


static func _load(file: String) -> Texture2D:
	var path := ART_DIR + file
	return load(path) as Texture2D if ResourceLoader.exists(path) else null


## A TextureRect drawing `tex` pixel for pixel on a 1080p screen.
static func sprite(tex: Texture2D) -> TextureRect:
	var r := TextureRect.new()
	r.texture = tex
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_SCALE
	r.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if tex != null:
		r.size = tex.get_size() / DESIGN_SCALE
	return r


func _build(kind: String, decor: Array) -> void:
	text = ""
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	focus_mode = Control.FOCUS_ALL
	var empty := StyleBoxEmpty.new()
	for s in [&"normal", &"hover", &"pressed", &"hover_pressed", &"focus", &"disabled"]:
		add_theme_stylebox_override(s, empty)

	_slab = _nine(_load(KINDS[kind][0]))
	add_child(_slab)
	_ring = _nine(_load(KINDS[kind][1]))
	_ring.visible = false
	add_child(_ring)

	for d: Array in decor:
		var tex := _load(d[0])
		if tex == null:
			continue
		var r := StoneButton.sprite(tex)
		var s := tex.get_size()
		var w := size.x * DESIGN_SCALE
		var h := size.y * DESIGN_SCALE
		match String(d[1]):
			"top_left":
				r.position = Vector2(PAD - 2, PAD - 6) / DESIGN_SCALE
			"top_right":
				r.position = Vector2(w - PAD - s.x + 6, PAD - 6) / DESIGN_SCALE
			"bottom":
				r.position = Vector2(PAD + 32, h - PAD - s.y - 6) / DESIGN_SCALE
		add_child(r)

	_face = Control.new()
	_face.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_face.draw.connect(_draw_face)
	add_child(_face)

	var shard := _load("cursor_shard.png")
	for side in [-1, 1]:
		var r := StoneButton.sprite(shard)
		r.visible = false
		r.set_meta(&"side", side)
		add_child(r)
		_shards.append(r)

	focus_entered.connect(_on_focus_changed)
	focus_exited.connect(_on_focus_changed)
	button_down.connect(_darken)
	# the mouse moves the focus too, so keyboard and mouse never show two selected buttons
	mouse_entered.connect(func() -> void:
		if interactive and not disabled and is_visible_in_tree():
			grab_focus())
	set_process(false)


## The sprite as a 9-slice in sprite pixels, scaled down to the button: exact at the native size.
func _nine(tex: Texture2D) -> NinePatchRect:
	var n := NinePatchRect.new()
	n.texture = tex
	for side in [&"patch_margin_left", &"patch_margin_right", &"patch_margin_top", &"patch_margin_bottom"]:
		n.set(side, SLICE)
	n.axis_stretch_horizontal = NinePatchRect.AXIS_STRETCH_MODE_TILE_FIT
	n.axis_stretch_vertical = NinePatchRect.AXIS_STRETCH_MODE_TILE_FIT
	n.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	n.mouse_filter = Control.MOUSE_FILTER_IGNORE
	n.size = size * DESIGN_SCALE
	n.scale = Vector2.ONE / DESIGN_SCALE
	return n


func is_selected() -> bool:
	return interactive and not disabled and has_focus()


func _on_focus_changed() -> void:
	var on := is_selected()
	set_process(on)
	_ring.visible = on
	for r in _shards:
		r.visible = on and shard_sides.has(r.get_meta(&"side"))
	_t = 0.0
	_animate()
	_face.queue_redraw()


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED and _slab != null:
		_slab.size = size * DESIGN_SCALE
		_ring.size = size * DESIGN_SCALE
		_animate()


## Call after changing `disabled`: a disabled slab is darker, its text greyish.
func refresh() -> void:
	_slab.modulate = DISABLED_TINT if disabled else Color.WHITE
	_on_focus_changed()


## Ring alpha 75 % <-> 100 % over 1.5 s.
func ring_alpha() -> float:
	return lerpf(RING_LOW, RING_HIGH, 0.5 + 0.5 * cos(_t / RING_TIME * TAU))


func _animate() -> void:
	_ring.modulate.a = ring_alpha()
	var bob := sin(_t / SHARD_TIME * TAU) * SHARD_BOB
	for r in _shards:
		if r.texture == null:
			continue
		var side: int = r.get_meta(&"side")
		var gap := (SHARD_GAP - PAD) / DESIGN_SCALE   # from the visible stone, not the sprite's edge
		var x := -gap - r.size.x if side < 0 else size.x + gap
		r.position = Vector2(x, (size.y - r.size.y) / 2.0 + bob)


func _process(delta: float) -> void:
	_t += delta
	_animate()


func _darken() -> void:
	if _press_tween and _press_tween.is_valid():
		_press_tween.kill()
	_slab.modulate = Color(PRESS_DARKEN, PRESS_DARKEN, PRESS_DARKEN)
	_ring.self_modulate = _slab.modulate
	_press_tween = create_tween()
	_press_tween.tween_interval(PRESS_TIME)
	_press_tween.tween_callback(func() -> void:
		_slab.modulate = DISABLED_TINT if disabled else Color.WHITE
		_ring.self_modulate = Color.WHITE)


func pressed_darkened() -> bool:
	return _slab.modulate.r < 1.0


## The menu font: B's chunky PixelifySans (as in the designer's preview); without it the pixel
## font made a little bolder.
const MENU_FONT := "res://assets/fonts/PixelifySans.ttf"


static func font() -> Font:
	if _font == null:
		if ResourceLoader.exists(MENU_FONT):
			_font = load(MENU_FONT) as Font
		else:
			var f := FontVariation.new()
			f.base_font = UiKit.pixel_font()
			f.variation_embolden = 0.6
			_font = f
	return _font


func _draw_face() -> void:
	var f := StoneButton.font()
	var color := TEXT_DISABLED if disabled else (TEXT_FOCUS if is_selected() else TEXT_COLOR)
	var mid_y := size.y / 2.0 - TEXT_LIFT
	if icon_texture != null and icon_at.x >= 0.0:
		var icon := icon_texture.get_size() / DESIGN_SCALE
		_face.draw_texture_rect(icon_texture, Rect2(icon_at, icon), false)
	if small_caption.is_empty():
		var c := caption_center if caption_center.x >= 0.0 else Vector2(size.x / 2.0, mid_y)
		_text(f, caption, c, caption_size, color)
	else:
		var inner := size.y - 2.0 * PAD / DESIGN_SCALE
		var top := PAD / DESIGN_SCALE
		_text(f, small_caption, Vector2(size.x / 2.0, top + inner * 0.31), small_size, SMALL_COLOR)
		_text(f, caption, Vector2(size.x / 2.0, top + inner * 0.62), caption_size, color)


## `s` centred on `center`, outlined.
func _text(f: Font, s: String, center: Vector2, font_size: int, color: Color) -> void:
	var w := f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	var at := Vector2(center.x - w / 2.0, center.y + (f.get_ascent(font_size) - f.get_descent(font_size)) / 2.0)
	_face.draw_string_outline(f, at, s, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, OUTLINE_SIZE, TEXT_OUTLINE)
	_face.draw_string(f, at, s, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)


# ---- popups in the same stone (the login panel) ----

## The darker stone slab behind a popup (stone_panel.png, 9-slice), centred, `size_px` big.
static func panel(size_px: Vector2) -> NinePatchRect:
	var p := NinePatchRect.new()
	p.texture = _load("stone_panel.png")
	for side in [&"patch_margin_left", &"patch_margin_right", &"patch_margin_top", &"patch_margin_bottom"]:
		p.set(side, 24)
	p.axis_stretch_horizontal = NinePatchRect.AXIS_STRETCH_MODE_TILE_FIT
	p.axis_stretch_vertical = NinePatchRect.AXIS_STRETCH_MODE_TILE_FIT
	p.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	p.custom_minimum_size = size_px
	p.set_anchors_preset(Control.PRESET_CENTER)
	p.offset_left = -size_px.x / 2
	p.offset_right = size_px.x / 2
	p.offset_top = -size_px.y / 2
	p.offset_bottom = size_px.y / 2
	p.mouse_filter = Control.MOUSE_FILTER_STOP
	return p


## Text in the menu style (outlined) for titles and field labels.
static func carved_label(s: String, font_size: int, color: Color = TEXT_COLOR) -> Label:
	var l := Label.new()
	l.text = s
	l.add_theme_font_override(&"font", font())
	l.add_theme_font_size_override(&"font_size", font_size)
	l.add_theme_color_override(&"font_color", color)
	l.add_theme_color_override(&"font_outline_color", TEXT_OUTLINE)
	l.add_theme_constant_override(&"outline_size", OUTLINE_SIZE)
	return l


## A text field sunk into the stone: dark groove, a thin cyan rim when typing.
static func field(value: String, placeholder: String, width: float) -> LineEdit:
	var e := LineEdit.new()
	e.text = value
	e.placeholder_text = placeholder
	e.custom_minimum_size = Vector2(width, 42)
	e.add_theme_font_override(&"font", font())
	e.add_theme_font_size_override(&"font_size", 17)
	e.add_theme_color_override(&"font_color", Color("#E8D6A8"))
	e.add_theme_color_override(&"font_placeholder_color", Color("#7E7A62"))
	e.add_theme_color_override(&"caret_color", TEXT_FOCUS)
	e.add_theme_color_override(&"selection_color", Color(OUTLINE, 0.35))
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color("#2E3227")
	normal.border_color = Color("#1D2018")
	normal.border_width_top = 3
	normal.border_width_left = 2
	normal.border_width_right = 1
	normal.border_width_bottom = 1
	normal.content_margin_left = 12
	normal.content_margin_right = 12
	normal.content_margin_top = 6
	normal.content_margin_bottom = 6
	var focus := normal.duplicate() as StyleBoxFlat
	focus.border_color = Color(OUTLINE, 0.7)
	focus.set_border_width_all(2)
	e.add_theme_stylebox_override(&"normal", normal)
	e.add_theme_stylebox_override(&"focus", focus)
	e.add_theme_stylebox_override(&"read_only", normal)
	return e
