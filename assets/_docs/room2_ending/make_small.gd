extends SceneTree
## Makes the room 2 ending frames with a smaller old hero (FIGURE_SCALE of the drawn size):
##   godot --headless --path . -s assets/_docs/room2_ending/make_small.gd
## Reads assets/story/room2_ending/*.png (the artist's frames, unchanged) and writes
## assets/story/room2_ending/small/*.png, plus the frozen tile assets/tiles/ice/old_hero_in_ice.png.
##
## Ice frames (in_ice, melt_1..4): the figure is taken out of the ice (its opaque pixels inside
## the block become ice again, above the ice they go), then the clean grey idle figure is drawn in
## at FIGURE_SCALE, feet on the same floor line: tinted where the ice covers it, plain above it.
## The border, highlight, cracks, drops and puddle stay as drawn.
## The flat ice fill gets a texture: swirling frost fog (thicker towards the bottom), a frosty
## rim inside the border, faint diagonal sheen streaks and a few sparkles; the frozen figure is
## seen through that fog.
## Shiver / idle / walk frames: the same figure scaled to FIGURE_SCALE, feet on the same line.

const SRC := "res://assets/story/room2_ending/"
const DST := "res://assets/story/room2_ending/small/"
const TILE_OUT := "res://assets/tiles/ice/old_hero_in_ice.png"
const FIGURE_SCALE := 0.55
const FEET_Y := 92            # last row of the feet in the 96 px frames
const ICE := Color(0.59, 0.80, 0.94, 0.59)   # the ice fill
const BORDERS: Array[Color] = [Color(0.16, 0.37, 0.59), Color(0.24, 0.47, 0.67)]
const ICE_TINT := 0.42        # how much of the ice colour the frozen figure takes
const FROST := Color(0.93, 0.97, 1.0)
const FOG_STRENGTH := 0.55    # how white the thickest fog gets
const FOG_OVER_FIGURE := 0.45 # how much of the fog covers the figure
const SPARKLE_CHANCE := 0.008

var _noise := FastNoiseLite.new()
var _detail := FastNoiseLite.new()
const ICE_FRAMES: Array[String] = ["old_hero_in_ice", "old_hero_ice_melt_1", "old_hero_ice_melt_2",
	"old_hero_ice_melt_3", "old_hero_ice_melt_4"]
const BODY_FRAMES: Array[String] = ["old_hero_shiver_1", "old_hero_shiver_2", "old_hero_grey_idle_1",
	"old_hero_grey_idle_2", "old_hero_grey_walk_1", "old_hero_grey_walk_2", "old_hero_grey_walk_3",
	"old_hero_grey_walk_4"]


func _initialize() -> void:
	seed(5)   # the same sparkles every run
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DST))
	_noise.seed = 7
	_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_noise.frequency = 0.045
	_noise.fractal_octaves = 3
	_detail.seed = 21
	_detail.frequency = 0.22
	var figure := _small(_load("old_hero_grey_idle_1"))
	for n in ICE_FRAMES:
		var img := _ice_only(_load(n))
		var fog := _fog_map(img, 0.45 if n.ends_with("_4") else 1.0)
		_draw_frozen(img, figure, 0.2 if n.ends_with("_4") else ICE_TINT, fog)
		_texture_ice(img, fog)
		_save(img, DST + n + ".png")
		if n == "old_hero_in_ice":
			_save(img, TILE_OUT)
	for n in BODY_FRAMES:
		_save(_small(_load(n)), DST + n + ".png")
	print("make_small: done")
	quit()


func _load(n: String) -> Image:
	var img := Image.load_from_file(ProjectSettings.globalize_path(SRC + n + ".png"))
	img.convert(Image.FORMAT_RGBA8)
	return img


func _save(img: Image, path: String) -> void:
	img.save_png(ProjectSettings.globalize_path(path))
	print("  ", path)


## `img` scaled to FIGURE_SCALE (nearest) on a clear frame of the same size, centred, feet kept.
func _small(img: Image) -> Image:
	var size := img.get_size()
	var scaled := img.duplicate() as Image
	scaled.resize(roundi(size.x * FIGURE_SCALE), roundi(size.y * FIGURE_SCALE), Image.INTERPOLATE_NEAREST)
	var out := Image.create(size.x, size.y, false, Image.FORMAT_RGBA8)
	var at := Vector2i(roundi(size.x * 0.5 * (1.0 - FIGURE_SCALE)), roundi(FEET_Y * (1.0 - FIGURE_SCALE)))
	out.blend_rect(scaled, Rect2i(Vector2i.ZERO, scaled.get_size()), at)
	return out


## Rows covered by ice: the column just inside the left border has a pixel there.
func _ice_rows(img: Image) -> PackedByteArray:
	var rows := PackedByteArray()
	rows.resize(img.get_height())
	for y in img.get_height():
		rows[y] = 1 if img.get_pixel(8, y).a > 0.3 else 0
	return rows


func _is_border(c: Color) -> bool:
	for b in BORDERS:
		if absf(c.r - b.r) < 0.03 and absf(c.g - b.g) < 0.03 and absf(c.b - b.b) < 0.03:
			return true
	return false


func _is_ice(c: Color) -> bool:
	return absf(c.a - ICE.a) < 0.04 and absf(c.b - ICE.b) < 0.04


## The frame without the figure: opaque non-border pixels inside the ice become ice, the figure
## above the ice goes.
func _ice_only(img: Image) -> Image:
	var rows := _ice_rows(img)
	var w := img.get_width()
	for y in img.get_height():
		var left := -1
		var right := -1
		for x in w:
			if _is_border(img.get_pixel(x, y)):
				if left < 0:
					left = x
				right = x
		for x in w:
			var c := img.get_pixel(x, y)
			if c.a < 0.95 or _is_border(c):
				continue
			if rows[y] == 1 and x > left and x < right:
				img.set_pixel(x, y, ICE)
			elif rows[y] == 0:
				img.set_pixel(x, y, Color(0, 0, 0, 0))
	return img


## Fog thickness 0..1 for every ice pixel (-1 elsewhere): swirling noise, thicker towards the
## bottom of the ice, and a frosty rim just inside the border.
func _fog_map(img: Image, amount: float) -> PackedFloat32Array:
	var w := img.get_width()
	var h := img.get_height()
	var fog := PackedFloat32Array()
	fog.resize(w * h)
	fog.fill(-1.0)
	var top := h
	var bottom := 0
	for y in h:
		for x in w:
			if _is_ice(img.get_pixel(x, y)):
				top = mini(top, y)
				bottom = maxi(bottom, y)
	for y in h:
		for x in w:
			if not _is_ice(img.get_pixel(x, y)):
				continue
			var swirl := (_noise.get_noise_2d(x, y * 1.6) + 1.0) * 0.5
			var low := clampf(float(y - top) / maxf(bottom - top, 1.0), 0.0, 1.0)
			var rim := 0.0
			for d in [Vector2i(-3, 0), Vector2i(3, 0), Vector2i(0, -3), Vector2i(0, 3)]:
				var n: Vector2i = Vector2i(x, y) + d
				if n.x < 0 or n.y < 0 or n.x >= w or n.y >= h or _is_border(img.get_pixelv(n)):
					rim = 0.35
			fog[y * w + x] = clampf((swirl * 0.65 + low * low * 0.45 + rim) * amount, 0.0, 1.0)
	return fog


## The small figure into the ice frame: over ice pixels tinted and fogged over, over empty ones
## plain; the border, highlight and cracks stay on top.
func _draw_frozen(img: Image, figure: Image, tint: float, fog: PackedFloat32Array) -> void:
	var w := img.get_width()
	for y in img.get_height():
		for x in w:
			var f := figure.get_pixel(x, y)
			if f.a < 0.5:
				continue
			var c := img.get_pixel(x, y)
			if _is_ice(c):
				var frozen := f.lerp(Color(ICE.r, ICE.g, ICE.b), tint)
				frozen = frozen.lerp(FROST, maxf(fog[y * w + x], 0.0) * FOG_OVER_FIGURE)
				img.set_pixel(x, y, Color(frozen, 1.0))
			elif c.a < 0.05:
				img.set_pixel(x, y, f)


## The plain ice pixels left: frost fog, sheen streaks, sparkles.
func _texture_ice(img: Image, fog: PackedFloat32Array) -> void:
	var w := img.get_width()
	for y in img.get_height():
		for x in w:
			var f := fog[y * w + x]
			if f < 0.0 or not _is_ice(img.get_pixel(x, y)):
				continue
			var grain := (_detail.get_noise_2d(x, y) + 1.0) * 0.5
			var c := Color(ICE.r, ICE.g, ICE.b).lerp(FROST, f * FOG_STRENGTH)
			c = c.darkened(0.06 * (1.0 - grain))   # a little grain so it is not flat
			var a := ICE.a + f * 0.3
			var streak := posmod(x + y, 19)
			if (streak == 0 or streak == 1) and grain > 0.45:
				c = c.lightened(0.18)   # diagonal sheen
				a += 0.1
			if randf() < SPARKLE_CHANCE:
				c = Color.WHITE
				a = 0.95
			img.set_pixel(x, y, Color(c, clampf(a, 0.0, 1.0)))
