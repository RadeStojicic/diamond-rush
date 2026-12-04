class_name ThemeArt
extends RefCounted
## The pictures of one level theme (assets/tiles/<theme>/) and the shared objects (assets/objects/),
## built into tile sets and frame lists for LevelRenderer. Anything missing falls back to
## PlaceholderArt, so themes without art (ice, memory) still draw.
##
## Art is drawn at SOURCE px per cell (96, on a 48 art-pixel grid) and shown at ART_SCALE, so one
## cell is always Consts.TILE level pixels. Tile layers using these tile sets get scale = ART_SCALE.
## File names: <theme>_<thing>_<n>.png (contract), e.g. jungle_wall_3.png.

const SOURCE := 96
const ART_SCALE := float(Consts.TILE) / SOURCE
## Tall wall tops stick this many source px above their cell (grass over the edge).
const TALL_RISE := 12

## Terrain tile set: source SQUARE holds 96x96 tiles in this column order, source TALL the
## 96x108 wall tops.
const SRC_SQUARE := 0
const SRC_TALL := 1
const WALL_VARIANTS := 4
const NOTE_VARIANTS := 2
const BUSH_VARIANTS := 2
const TALL_VARIANTS := 4
const COL_WALL := 0
const COL_NOTE := COL_WALL + WALL_VARIANTS
const COL_BUSH := COL_NOTE + NOTE_VARIANTS
## Secret wall: a wall with a faint crack (square column; in SRC_TALL the column after the tops).
const COL_SECRET := COL_BUSH + BUSH_VARIANTS
const COL_SECRET_TOP := TALL_VARIANTS
## How dark the crack is (1 = invisible). Players should be able to spot it, barely.
const CRACK_SHADE := 0.62
const FLOOR_VARIANTS := 2

## Diamond shine: frames 1-3 are short, the last one is the long pause between glints.
const SHINE_FRAME_TIMES: Array[float] = [0.09, 0.09, 0.09, 1.0]
const SNAKE_FPS := 6.0

var theme := ""
## True when the theme's own wall/floor pictures were found (false = placeholder boxes).
var has_tiles := false
var ground_set: TileSet
var terrain_set: TileSet
## Temple facade above row 0 (null when the theme has none).
var temple_wall: Texture2D
var gate_closed: Texture2D
var gate_open: Texture2D

var boulders: Array[Texture2D] = []
var diamond_frames: Array[Texture2D] = []
var snake_frames: Array[Texture2D] = []
var snake_squashed: Texture2D
## The cracked wall picture (the secret passage crumbling when found).
var secret_wall: Texture2D
## Scale for object sprites: ART_SCALE for 96 px art, 1.0 for 48 px placeholders.
var boulder_scale := 1.0
var diamond_scale := 1.0
var snake_scale := 1.0

static var _cache: Dictionary[String, ThemeArt] = {}


static func for_theme(p_theme: String) -> ThemeArt:
	if not _cache.has(p_theme):
		var art := ThemeArt.new()
		art._build(p_theme)
		_cache[p_theme] = art
	return _cache[p_theme]


## Fixed per-cell variant so a level looks the same on every load (README_ASSETS hash).
static func variant(x: int, y: int, count: int) -> int:
	return posmod(x * 7 + y * 13, count)


## Wall top column for a wall with no wall above it: the plain one about 70 % of the time.
static func top_variant(x: int, y: int) -> int:
	return 0 if posmod(x * 5 + y, 10) < 7 else 1 + posmod(x, TALL_VARIANTS - 1)


func has_facade() -> bool:
	return temple_wall != null and gate_closed != null


## Diamond frame for time `t` (seconds); `seed_offset` desynchronises diamonds.
func diamond_frame(t: float, seed_offset: float) -> Texture2D:
	if diamond_frames.size() < SHINE_FRAME_TIMES.size():
		return diamond_frames[0]
	var cycle := 0.0
	for d in SHINE_FRAME_TIMES:
		cycle += d
	var phase := fposmod(t + seed_offset * cycle, cycle)
	for i in SHINE_FRAME_TIMES.size():
		if phase < SHINE_FRAME_TIMES[i]:
			return diamond_frames[i]
		phase -= SHINE_FRAME_TIMES[i]
	return diamond_frames[-1]


func snake_frame(t: float, seed_offset: float) -> Texture2D:
	var i := int(floor(t * SNAKE_FPS + seed_offset * snake_frames.size())) % snake_frames.size()
	return snake_frames[i]


# ---- building ----

func _build(p_theme: String) -> void:
	theme = p_theme
	var placeholder := PlaceholderArt.terrain_atlas().get_image()
	var t := Consts.TILE
	var ph_wall := _upscale(placeholder.get_region(Rect2i(PlaceholderArt.TerrainTile.WALL * t, 0, t, t)))
	var ph_dirt := _upscale(placeholder.get_region(Rect2i(PlaceholderArt.TerrainTile.DIRT * t, 0, t, t)))
	var ph_ground := Image.create(SOURCE, SOURCE, false, Image.FORMAT_RGBA8)
	ph_ground.fill(Color(0.09, 0.07, 0.05))

	var walls := _tile_images("wall", WALL_VARIANTS, ph_wall)
	has_tiles = _tile_path("wall", 1) != "" and ResourceLoader.exists(_tile_path("wall", 1))
	var notes := _tile_images("wall_note", NOTE_VARIANTS, walls[0])
	var bushes := _tile_images("bush", BUSH_VARIANTS, ph_dirt)
	var floors := _tile_images("floor", FLOOR_VARIANTS, ph_ground)
	var tall_fallback := Image.create(SOURCE, SOURCE + TALL_RISE, false, Image.FORMAT_RGBA8)
	tall_fallback.blit_rect(walls[0], Rect2i(0, 0, SOURCE, SOURCE), Vector2i(0, TALL_RISE))
	var tops := _tile_images("wall_top_tall", TALL_VARIANTS, tall_fallback)

	ground_set = _tile_set()
	_add_strip(ground_set, SRC_SQUARE, floors, Vector2i(SOURCE, SOURCE), 0)
	terrain_set = _tile_set()
	var square: Array[Image] = []
	square.append_array(walls)
	square.append_array(notes)
	square.append_array(bushes)
	var cracked := cracked_copy(walls[1 % walls.size()], 0)
	square.append(cracked)
	secret_wall = ImageTexture.create_from_image(cracked)
	tops.append(cracked_copy(tops[0], TALL_RISE))
	_add_strip(terrain_set, SRC_SQUARE, square, Vector2i(SOURCE, SOURCE), 0)
	_add_strip(terrain_set, SRC_TALL, tops, Vector2i(SOURCE, SOURCE + TALL_RISE), TALL_RISE / 2)

	temple_wall = _load(_tile_path("temple_wall", 0))
	gate_closed = _load(_tile_path("temple_gate_closed", 0))
	gate_open = _load(_tile_path("temple_gate_open", 0))

	boulders = _object_frames(["boulder_1", "boulder_2"])
	boulder_scale = ART_SCALE if not boulders.is_empty() else 1.0
	if boulders.is_empty():
		boulders = [PlaceholderArt.object_texture(SimTypes.Kind.BOULDER)]
	diamond_frames = _object_frames(["diamond_shine_1", "diamond_shine_2", "diamond_shine_3", "diamond_shine_4"])
	if diamond_frames.size() < SHINE_FRAME_TIMES.size():
		diamond_frames = _object_frames(["diamond"])
	diamond_scale = ART_SCALE if not diamond_frames.is_empty() else 1.0
	if diamond_frames.is_empty():
		diamond_frames = [PlaceholderArt.object_texture(SimTypes.Kind.DIAMOND)]
	snake_frames = _object_frames(["snake_walk_1", "snake_walk_2", "snake_walk_3", "snake_walk_4"])
	snake_scale = ART_SCALE if not snake_frames.is_empty() else 1.0
	if snake_frames.is_empty():
		snake_frames = [PlaceholderArt.object_texture(SimTypes.Kind.SNAKE)]
	snake_squashed = _load("res://assets/objects/snake_squashed.png")


func _tile_path(thing: String, n: int) -> String:
	var suffix := "" if n == 0 else "_%d" % n
	return "res://assets/tiles/%s/%s_%s%s.png" % [theme, theme, thing, suffix]


## `count` pictures <theme>_<thing>_1..count; missing ones repeat the first found or `fallback`.
func _tile_images(thing: String, count: int, fallback: Image) -> Array[Image]:
	var found: Array[Image] = []
	for n in range(1, count + 1):
		var tex := _load(_tile_path(thing, n))
		if tex != null:
			var img := tex.get_image()
			if img.is_compressed():
				img.decompress()
			img.convert(Image.FORMAT_RGBA8)
			found.append(img)
	var result: Array[Image] = []
	for i in count:
		result.append(found[i % found.size()] if not found.is_empty() else fallback)
	return result


static func _object_frames(names: Array) -> Array[Texture2D]:
	var result: Array[Texture2D] = []
	for n: String in names:
		var tex := _load("res://assets/objects/%s.png" % n)
		if tex != null:
			result.append(tex)
	return result


static func _load(path: String) -> Texture2D:
	return load(path) as Texture2D if ResourceLoader.exists(path) else null


## A copy of a wall picture with a thin jagged crack (2x2 px art pixels), `top` px below its top.
static func cracked_copy(img: Image, top: int) -> Image:
	var copy := img.duplicate() as Image
	if copy.is_compressed():
		copy.decompress()
	copy.convert(Image.FORMAT_RGBA8)
	# A path of art pixels from the upper middle down to the lower left, with a short branch.
	var path: Array[Vector2i] = [Vector2i(26, 10), Vector2i(25, 12), Vector2i(25, 14), Vector2i(24, 16),
		Vector2i(22, 18), Vector2i(22, 20), Vector2i(21, 22), Vector2i(19, 24), Vector2i(18, 26),
		Vector2i(18, 28), Vector2i(17, 30), Vector2i(15, 32), Vector2i(14, 34),
		Vector2i(24, 22), Vector2i(26, 23), Vector2i(28, 25), Vector2i(29, 27)]
	for p in path:
		for step in 2:
			for dy in 2:
				for dx in 2:
					var px := Vector2i(p.x * 2 + dx, p.y * 2 + step * 2 + dy + top)
					if px.x < copy.get_width() and px.y < copy.get_height():
						var c := copy.get_pixelv(px)
						copy.set_pixelv(px, Color(c.r * CRACK_SHADE, c.g * CRACK_SHADE, c.b * CRACK_SHADE, c.a))
	return copy


static func _upscale(img: Image) -> Image:
	var copy := img.duplicate() as Image
	copy.resize(SOURCE, SOURCE, Image.INTERPOLATE_NEAREST)
	return copy


static func _tile_set() -> TileSet:
	var ts := TileSet.new()
	ts.tile_size = Vector2i(SOURCE, SOURCE)
	return ts


## One atlas source from images laid side by side; `rise` lifts every tile by that many px.
static func _add_strip(ts: TileSet, source_id: int, images: Array[Image], size: Vector2i, rise: int) -> void:
	var strip := Image.create(size.x * images.size(), size.y, false, Image.FORMAT_RGBA8)
	for i in images.size():
		var img := images[i]
		if img.get_format() != Image.FORMAT_RGBA8:
			img = img.duplicate() as Image
			img.convert(Image.FORMAT_RGBA8)
		strip.blit_rect(img, Rect2i(Vector2i.ZERO, size), Vector2i(size.x * i, 0))
	var source := TileSetAtlasSource.new()
	source.texture = ImageTexture.create_from_image(strip)
	source.texture_region_size = size
	for i in images.size():
		source.create_tile(Vector2i(i, 0))
		if rise != 0:
			source.get_tile_data(Vector2i(i, 0), 0).texture_origin = Vector2i(0, rise)
	ts.add_source(source, source_id)
