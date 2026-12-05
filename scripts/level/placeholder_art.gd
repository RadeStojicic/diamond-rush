class_name PlaceholderArt
extends RefCounted
## Grey-box textures generated in code until the designers' art arrives (Plan A section 2 colours).

## Atlas columns of the terrain tile set.
enum TerrainTile { WALL, DIRT }
## Atlas columns of the floor tile set.
enum FloorTile { ROT_CW, ROT_CCW, EXIT_CLOSED, EXIT_OPEN }

const TERRAIN_TILE_COUNT := 2
const FLOOR_TILE_COUNT := 4

const WALL := Color(0.30, 0.30, 0.33)
const WALL_LIGHT := Color(0.42, 0.42, 0.46)
const WALL_DARK := Color(0.19, 0.19, 0.21)
const DIRT := Color(0.13, 0.34, 0.15)
const DIRT_VINE := Color(0.24, 0.56, 0.22)
const ROT_BASE := Color(0.24, 0.19, 0.05)
const ROT_YELLOW := Color(0.96, 0.80, 0.20)
const EXIT_BROWN := Color(0.45, 0.29, 0.13)
const EXIT_DOOR := Color(0.24, 0.14, 0.06)
const BOULDER := Color(0.56, 0.54, 0.51)
const BOULDER_DARK := Color(0.30, 0.29, 0.28)
const BOULDER_LIGHT := Color(0.72, 0.70, 0.67)
const DIAMOND := Color(0.35, 0.90, 1.00)
const DIAMOND_DARK := Color(0.10, 0.50, 0.70)
const SNAKE := Color(0.86, 0.20, 0.20)
const ICE := Color(0.66, 0.86, 1.00, 0.92)
const BIG_DIAMOND := Color(0.96, 0.42, 0.90)
const BIG_DIAMOND_DARK := Color(0.55, 0.15, 0.55)
const CHEST_WOOD := Color(0.42, 0.25, 0.12)
const CHEST_WOOD_DARK := Color(0.24, 0.13, 0.06)
const CHEST_INSIDE := Color(0.10, 0.06, 0.03)
const CHEST_GOLD := Color(0.98, 0.78, 0.22)
const CHEST_GOLD_DARK := Color(0.62, 0.42, 0.08)
const CHEST_BLUE := Color(0.32, 0.62, 1.00)
const CHEST_BLUE_DARK := Color(0.12, 0.26, 0.62)

static var _object_cache: Dictionary[int, Texture2D] = {}
static var _chest_cache: Dictionary[String, Texture2D] = {}


## A chest, closed or open (one cell). Gold chests hold diamonds, blue ones the main diamond.
static func chest_texture(kind: SimTypes.Kind, open: bool) -> Texture2D:
	var key := "%d_%s" % [kind, open]
	if _chest_cache.has(key):
		return _chest_cache[key]
	var t := Consts.TILE
	var gold := kind == SimTypes.Kind.CHEST_GOLD
	var band := CHEST_GOLD if gold else CHEST_BLUE
	var band_dark := CHEST_GOLD_DARK if gold else CHEST_BLUE_DARK
	var img := _blank(t)
	# body
	img.fill_rect(Rect2i(5, 21, 38, 24), CHEST_WOOD_DARK)
	img.fill_rect(Rect2i(7, 23, 34, 20), CHEST_WOOD)
	for y: int in [29, 36]:
		img.fill_rect(Rect2i(7, y, 34, 1), CHEST_WOOD_DARK)  # planks
	img.fill_rect(Rect2i(5, 21, 5, 24), band_dark)
	img.fill_rect(Rect2i(38, 21, 5, 24), band_dark)
	img.fill_rect(Rect2i(6, 22, 3, 22), band)
	img.fill_rect(Rect2i(39, 22, 3, 22), band)
	if open:
		# lid thrown back, the inside glows with what it holds
		img.fill_rect(Rect2i(5, 4, 38, 10), CHEST_WOOD_DARK)
		img.fill_rect(Rect2i(7, 6, 34, 6), CHEST_WOOD)
		img.fill_rect(Rect2i(5, 12, 38, 2), band)
		img.fill_rect(Rect2i(7, 15, 34, 8), CHEST_INSIDE)
		if gold:
			for x: int in [15, 24, 33]:
				_rhombus(img, Vector2(x, 19), 4.0, DIAMOND)
		else:
			_rhombus(img, Vector2(24, 18), 6.0, BIG_DIAMOND)
	else:
		img.fill_rect(Rect2i(5, 9, 38, 13), CHEST_WOOD_DARK)
		img.fill_rect(Rect2i(7, 11, 34, 9), CHEST_WOOD)
		img.fill_rect(Rect2i(5, 9, 5, 13), band_dark)
		img.fill_rect(Rect2i(38, 9, 5, 13), band_dark)
		img.fill_rect(Rect2i(5, 19, 38, 3), band)
		# lock
		img.fill_rect(Rect2i(20, 17, 8, 9), band_dark)
		img.fill_rect(Rect2i(21, 18, 6, 7), band)
		img.fill_rect(Rect2i(23, 20, 2, 3), CHEST_INSIDE)
	var texture := ImageTexture.create_from_image(img)
	_chest_cache[key] = texture
	return texture


static func terrain_atlas() -> Texture2D:
	var t := Consts.TILE
	var img := Image.create(t * TERRAIN_TILE_COUNT, t, false, Image.FORMAT_RGBA8)
	_draw_wall(img, Vector2i(TerrainTile.WALL * t, 0))
	_draw_dirt(img, Vector2i(TerrainTile.DIRT * t, 0))
	return ImageTexture.create_from_image(img)


static func floor_atlas() -> Texture2D:
	var t := Consts.TILE
	var img := Image.create(t * FLOOR_TILE_COUNT, t, false, Image.FORMAT_RGBA8)
	_draw_rot_block(img, Vector2i(FloorTile.ROT_CW * t, 0), true)
	_draw_rot_block(img, Vector2i(FloorTile.ROT_CCW * t, 0), false)
	_draw_exit(img, Vector2i(FloorTile.EXIT_CLOSED * t, 0), false)
	_draw_exit(img, Vector2i(FloorTile.EXIT_OPEN * t, 0), true)
	return ImageTexture.create_from_image(img)


## Texture of an object; its size is footprint × TILE (ice is 2×2 cells).
static func object_texture(kind: SimTypes.Kind) -> Texture2D:
	if _object_cache.has(kind):
		return _object_cache[kind]
	var t := Consts.TILE
	var img: Image
	match kind:
		SimTypes.Kind.BOULDER:
			img = _blank(t)
			_circle(img, Vector2(t, t) * 0.5, 21.0, BOULDER_DARK)
			_circle(img, Vector2(t, t) * 0.5, 18.0, BOULDER)
			_circle(img, Vector2(t * 0.38, t * 0.36), 5.0, BOULDER_LIGHT)
		SimTypes.Kind.DIAMOND:
			img = _blank(t)
			_rhombus(img, Vector2(t, t) * 0.5, 19.0, DIAMOND_DARK)
			_rhombus(img, Vector2(t, t) * 0.5, 15.0, DIAMOND)
		SimTypes.Kind.SNAKE:
			img = _blank(t)
			_ellipse(img, Vector2(t * 0.5, t * 0.68), Vector2(21.0, 11.0), SNAKE)
			_circle(img, Vector2(t * 0.70, t * 0.60), 3.0, Color.WHITE)
		SimTypes.Kind.ICE:
			var s := t * SimTypes.ICE_SIZE
			img = _blank(s)
			img.fill_rect(Rect2i(0, 0, s, s), Color.WHITE)
			img.fill_rect(Rect2i(3, 3, s - 6, s - 6), ICE)
			img.fill_rect(Rect2i(t - 10, t - 22, 20, 44), Color(0.35, 0.45, 0.55, 0.8))
		SimTypes.Kind.BIG_DIAMOND:
			# Drawn 2×2 cells large around its one cell (LevelRenderer.BIG_DIAMOND_OFFSET).
			img = _blank(t * 2)
			_rhombus(img, Vector2(t, t), 46.0, BIG_DIAMOND_DARK)
			_rhombus(img, Vector2(t, t), 39.0, BIG_DIAMOND)
			_rhombus(img, Vector2(t * 0.8, t * 0.7), 9.0, Color(1, 1, 1, 0.7))
		SimTypes.Kind.ICICLE:
			img = _blank(t)
			for i in 3:
				var cx := 10 + i * 14
				var length := 30 if i == 1 else 20
				for y in length:
					var half := int(5.0 * (1.0 - float(y) / length)) + 1
					img.fill_rect(Rect2i(cx - half, y, half * 2, 1), ICE)
		SimTypes.Kind.BAT:
			img = _blank(t)
			_ellipse(img, Vector2(t * 0.5, t * 0.5), Vector2(20.0, 7.0), Color(0.3, 0.45, 0.65))
			_circle(img, Vector2(t * 0.5, t * 0.5), 7.0, Color(0.2, 0.3, 0.45))
			_circle(img, Vector2(t * 0.58, t * 0.45), 2.0, Color.WHITE)
		_:
			img = _blank(t)
			img.fill(Color.MAGENTA)
	var texture := ImageTexture.create_from_image(img)
	_object_cache[kind] = texture
	return texture


static func _blank(size: int) -> Image:
	return Image.create(size, size, false, Image.FORMAT_RGBA8)


static func _draw_wall(img: Image, o: Vector2i) -> void:
	var t := Consts.TILE
	img.fill_rect(Rect2i(o, Vector2i(t, t)), WALL_DARK)
	img.fill_rect(Rect2i(o, Vector2i(t - 4, t - 4)), WALL_LIGHT)
	img.fill_rect(Rect2i(o + Vector2i(4, 4), Vector2i(t - 8, t - 8)), WALL)


static func _draw_dirt(img: Image, o: Vector2i) -> void:
	var t := Consts.TILE
	img.fill_rect(Rect2i(o, Vector2i(t, t)), DIRT)
	for x: int in [6, 19, 31, 41]:
		for y in t:
			var wobble := 1 if (int(y / 6.0) + x) % 2 == 0 else 0
			img.fill_rect(Rect2i(o + Vector2i(x + wobble, y), Vector2i(3, 1)), DIRT_VINE)


static func _draw_rot_block(img: Image, o: Vector2i, clockwise: bool) -> void:
	var t := Consts.TILE
	img.fill_rect(Rect2i(o, Vector2i(t, t)), ROT_BASE)
	img.fill_rect(Rect2i(o + Vector2i(4, 4), Vector2i(t - 8, t - 8)), ROT_YELLOW)
	img.fill_rect(Rect2i(o + Vector2i(8, 8), Vector2i(t - 16, t - 16)), ROT_BASE)
	# Arrows on top and bottom show the turn direction (clockwise: top goes right, bottom goes left).
	var top_dir := 1 if clockwise else -1
	_arrow(img, Vector2(o) + Vector2(t * 0.5, 16.0), top_dir, ROT_YELLOW)
	_arrow(img, Vector2(o) + Vector2(t * 0.5, t - 16.0), -top_dir, ROT_YELLOW)


static func _draw_exit(img: Image, o: Vector2i, open: bool) -> void:
	var t := Consts.TILE
	img.fill_rect(Rect2i(o, Vector2i(t, t)), Color.WHITE if open else EXIT_BROWN)
	img.fill_rect(Rect2i(o + Vector2i(4, 4), Vector2i(t - 8, t - 8)), EXIT_BROWN)
	img.fill_rect(Rect2i(o + Vector2i(14, 12), Vector2i(20, t - 16)), Color.BLACK if open else EXIT_DOOR)


## Horizontal arrow head, 14 px long, pointing in `dir` (1 right, -1 left), centred on `c`.
static func _arrow(img: Image, c: Vector2, dir: int, color: Color) -> void:
	for dx in range(-7, 8):
		var half_height := int((7 - dx * dir) * 0.6)
		for dy in range(-half_height, half_height + 1):
			img.set_pixel(int(c.x) + dx, int(c.y) + dy, color)


static func _circle(img: Image, c: Vector2, r: float, color: Color) -> void:
	_ellipse(img, c, Vector2(r, r), color)


static func _ellipse(img: Image, c: Vector2, r: Vector2, color: Color) -> void:
	for y in img.get_height():
		for x in img.get_width():
			var d := (Vector2(x, y) + Vector2(0.5, 0.5) - c) / r
			if d.length_squared() <= 1.0:
				img.set_pixel(x, y, color)


static func _rhombus(img: Image, c: Vector2, r: float, color: Color) -> void:
	for y in img.get_height():
		for x in img.get_width():
			var d := Vector2(x, y) + Vector2(0.5, 0.5) - c
			if absf(d.x) + absf(d.y) <= r:
				img.set_pixel(x, y, color)
