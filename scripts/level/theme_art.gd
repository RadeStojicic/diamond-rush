class_name ThemeArt
extends RefCounted
## The pictures of one level theme (assets/tiles/<theme>/) and the shared objects (assets/objects/),
## built into tile sets and frame lists for LevelRenderer. Anything missing falls back to
## PlaceholderArt, so themes without art (ice, memory) still draw.
##
## Art is drawn at SOURCE px per cell (96, on a 48 art-pixel grid) and shown at ART_SCALE, so one
## cell is always Consts.TILE level pixels. Tile layers using these tile sets get scale = ART_SCALE.
## File names: <theme>_<thing>_<n>.png (contract), e.g. jungle_wall_3.png. The ice designer's names
## (room 2 guide: snow_drift_1, ice_wall_top_1_tall, ...) are found too, see TILE_ALIASES, and theme
## objects (ice_boulder, ice_chest_*, fragment_ice_*, thin_ice, icicle, ice_bat_*) live in the theme folder.
## Room 3 (tomb, README_LEVEL3 section 7): tomb_sand is the sand, tomb_wall_top_* square tops,
## tomb_wall_glyph_1 / tomb_wall_paint_* rarer wall pictures, cacti, scorpions, sun plates, stone
## doors, the altar gate, spiked walls, fragment_green_*. The old hero following in room 3
## uses the room 2 ending art (OLD_HERO_ART), so he looks the same as after the thaw.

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
const BUSH_VARIANTS := 4
const TALL_VARIANTS := 4
const COL_WALL := 0
const COL_NOTE := COL_WALL + WALL_VARIANTS
const COL_BUSH := COL_NOTE + NOTE_VARIANTS
## Secret wall: a wall with a faint crack (square column; in SRC_TALL the column after the tops).
const COL_SECRET := COL_BUSH + BUSH_VARIANTS
## Snake crack ('K') and stone door ('Q'); generated until the new wall tiles arrive.
const COL_CRACK := COL_SECRET + 1
const COL_DOOR := COL_CRACK + 1
## Message walls (<theme>_wall_message_paper.png / _sign.png; the note pictures until they exist).
const COL_MSG_PAPER := COL_DOOR + 1
const COL_MSG_SIGN := COL_MSG_PAPER + 1
const MESSAGE_COLUMNS := { "paper": COL_MSG_PAPER, "sign": COL_MSG_SIGN }
## Room 2: thin ice, cracked thin ice (also the escape path), hole, the old hero frozen in ice.
const COL_THIN_ICE := COL_MSG_SIGN + 1
const COL_THIN_CRACKED := COL_THIN_ICE + 1
const COL_ICE_HOLE := COL_THIN_CRACKED + 1
const COL_FROZEN := COL_ICE_HOLE + 1
## The escape path (walkable): a see-through ice sheet over the floor, no cracks.
const COL_ESCAPE_ICE := COL_FROZEN + 1
## Thin ice while the hero breaks it: crack stage 1 (COL_THIN_CRACKED), 2, 3 (HeroRules.crack_stage).
const COL_THIN_CRACK_2 := COL_ESCAPE_ICE + 1
const COL_THIN_CRACK_3 := COL_THIN_CRACK_2 + 1
const CRACK_STAGE_COLUMNS: Array[int] = [COL_THIN_CRACKED, COL_THIN_CRACK_2, COL_THIN_CRACK_3]
## Room 3: closed sun door, and the rarer wall pictures (the plain wall where a theme has none).
const COL_SUN_DOOR := COL_THIN_CRACK_3 + 1
const COL_WALL_GLYPH := COL_SUN_DOOR + 1
const COL_WALL_PAINT := COL_WALL_GLYPH + 1
const PAINT_VARIANTS := 2
const COL_SECRET_TOP := TALL_VARIANTS
const SHEET_ALPHA := 0.45
## How dark the crack is (1 = invisible). Players should be able to spot it, barely.
const CRACK_SHADE := 0.62
const FLOOR_VARIANTS := 4

## Diamond shine: frames 1-3 are short, the last one is the long pause between glints.
const SHINE_FRAME_TIMES: Array[float] = [0.09, 0.09, 0.09, 1.0]
const SNAKE_FPS := 6.0
## Neon fragments pulse (guide: 4 frames at 6 fps, each fragment starts on its own frame).
const FRAGMENT_FPS := 6.0
const WATER_BODY_FPS := 4.0
const WATER_SURFACE_FPS := 8.0
## Key diamond of each theme's main chest (README_KEY_ITEMS).
const KEY_COLORS := { "jungle": "blue", "ice": "red", "memory": "green", "tomb": "green" }
## Clear colour behind a level (room 2 guide: #08101C); themes not listed keep the scene's colour.
const BACKGROUNDS := { "ice": Color("#08101C"), "tomb": Color("#281808") }
## Fragment file family of a theme when it is not fragment_<theme>_ (room 3: green).
const FRAGMENT_FAMILY := { "tomb": "fragment_green_" }
## Other file names a tile may have, tried after <theme>_<thing>_<n>.png ({theme}, {n} filled in).
const TILE_ALIASES := {
	"bush": ["snow_drift_{n}", "{theme}_sand", "{theme}_crack_{n}"],
	"wall_top_tall": ["{theme}_wall_top_{n}_tall", "{theme}_wall_top_{n}"],
	"temple_wall": ["{theme}_temple_wall_repeat", "{theme}_facade_repeat"],
	"temple_gate_closed": ["{theme}_facade_gate"],
	"temple_gate_open": ["{theme}_facade_gate"],
	"wall_message_paper": ["{theme}_wall_message", "{theme}_wall_paint_1"],
}
const BAT_FPS := 8.0
## The hero cutting a bush / breaking a snow drift / breaking sand (assets/_docs/anims): 8 frames per
## bush picture, frame 1 is the tile itself. {v} = the bush picture (1, 2, ...), {f} = the frame.
const BREAK_ANIMS := {
	"jungle": "bush_cut/bush_{v}_cut_{f}",
	"ice": "snow_break/snow_{v}_break_{f}",
	"tomb": "sand_break/sand_break_{f}",
}
const BREAK_FRAMES := 8
## Scorpion walk (4 frames) while it steps; it faces right.
const SCORPION_WALK_FPS := 10.0
## The thawed old hero (room 2 ending art, already at the in-game size).
const OLD_HERO_ART := "res://assets/story/room2_ending/small/"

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
## The designer's squash animation (snake_squash_1..8, from snake-animation.gif): the snake is
## startled, sinks and ends flat with crossed-out eyes. Plays once when a boulder kills a snake.
var snake_squash_frames: Array[Texture2D] = []
## The cracked wall picture (the secret passage crumbling when found; also the hidden chest).
var secret_wall: Texture2D
## Stone door slab (slides up when opened, drops when it slams).
var door_slab: Texture2D
## 10 fragment shapes x pulse frames (empty: the diamond pictures are used).
var fragment_frames: Array = []
var fragment_scale := 1.0
## Chest art: closed, opening, open (null: placeholder chests).
var chest_frames: Array[Texture2D] = []
## Key diamond of this theme: picture, then shine frames.
var key_frames: Array[Texture2D] = []
## Room 2: icicle (still, shake), ice bat wing frames (null / empty without the art).
var icicle_frames: Array[Texture2D] = []
var bat_frames: Array[Texture2D] = []
var bat_scale := 1.0
var water_body: Array[Texture2D] = []
var water_surface: Array[Texture2D] = []
var water_bubble: Array[Texture2D] = []
var water_splash: Array[Texture2D] = []
var water_leak: Array[Texture2D] = []
var heart: Texture2D
var glow: Texture2D
## Room 3 (empty / null in other themes).
var has_wall_extras := false
var cactus_frames: Array[Texture2D] = []
var cactus_crush: Array[Texture2D] = []      # a boulder landing on it (README_CACTUS)
var scorpion_frames: Array[Texture2D] = []    # walk 1..4 (the first one also standing)
var scorpion_squashed: Texture2D
## The designer's squash animation (scorpion_squash_1..8, from scorpion-animation.gif): 128 px
## wide, the flat scorpion is wider than its tile. Plays once when a boulder kills a scorpion.
var scorpion_squash_frames: Array[Texture2D] = []
## Break animation of each bush picture (BREAK_ANIMS; empty: the tile just disappears).
var break_sets: Array = []                     # of Array[Texture2D]
var sun_plate_frames: Array[Texture2D] = []   # up, pressed
## While a plate stays pressed (README_SUN_PLATE): pressed, glow_1, glow_2, glow_1, ... ([] = no glow).
var sun_plate_glow: Array[Texture2D] = []
var exit_closed: Texture2D                    # an exit gate inside the level (the altar gate)
var spike_face_left: Texture2D                # the right wall's face (spikes point left)
var spike_face_right: Texture2D
var spike_body: Texture2D
var old_hero_idle: Array[Texture2D] = []
var old_hero_walk: Array[Texture2D] = []
## Pictures of the room's "look" decorations by name (tomb_altar_2x2, anubis_tile, ...).
func decor_texture(name: String) -> Texture2D:
	return _theme_texture(name)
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


## Break frames for the bush / drift / sand at `cell` (the same picture the tile shows), or [].
func break_frames(cell: Vector2i) -> Array[Texture2D]:
	if break_sets.is_empty():
		return []
	return break_sets[variant(cell.x, cell.y, BUSH_VARIANTS) % break_sets.size()]


## Scorpion picture: walking through the 4 frames while it steps, the first one standing still.
func scorpion_frame(moving: bool, t: float, seed_offset: float) -> Texture2D:
	if not moving or scorpion_frames.size() < 2:
		return scorpion_frames[0]
	return scorpion_frames[int(t * SCORPION_WALK_FPS + seed_offset * scorpion_frames.size()) % scorpion_frames.size()]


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


func bat_frame(t: float, seed_offset: float) -> Texture2D:
	return bat_frames[int(floor(t * BAT_FPS + seed_offset * bat_frames.size())) % bat_frames.size()]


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
	for i in tops.size():
		if tops[i].get_height() == SOURCE:
			# a square top (tomb): stand it in the tall cell's lower part, nothing sticks out
			var tall := Image.create(SOURCE, SOURCE + TALL_RISE, false, Image.FORMAT_RGBA8)
			tall.blit_rect(tops[i], Rect2i(0, 0, SOURCE, SOURCE), Vector2i(0, TALL_RISE))
			tops[i] = tall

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
	square.append(snake_crack_copy(walls[2 % walls.size()]))
	var slab := _theme_image("%s_door_closed" % p_theme, door_image(walls[0]))
	square.append(slab)
	door_slab = ImageTexture.create_from_image(slab)
	var paper := _tile_image("wall_message_paper", notes[0])
	square.append(paper)
	# no sign picture (ice has one message look): the paper one, else a wall note
	var sign_fallback := paper if _load(_tile_path("wall_message_paper", 0)) != null else notes[1 % notes.size()]
	square.append(_tile_image("wall_message_sign", sign_fallback))
	var thin := _theme_image("thin_ice", plain_tile(Color(0.45, 0.6, 0.75)))
	square.append(thin)
	var thin_cracked := _theme_image("thin_ice_cracked", cracked_copy(thin, 0))
	square.append(thin_cracked)
	square.append(_theme_image("thin_ice_hole", plain_tile(Color(0.03, 0.05, 0.1))))
	square.append(_theme_image("old_hero_in_ice", plain_tile(Color(0.6, 0.75, 0.9))))
	square.append(ice_sheet(_theme_image("ice_floor_1", plain_tile(Color(0.05, 0.08, 0.14))), thin))
	square.append(_theme_image("thin_ice_crack_2", thin_cracked))
	square.append(_theme_image("thin_ice_crack_3", thin_cracked))
	square.append(slab)  # COL_SUN_DOOR
	square.append(_tile_image("wall_glyph_1", walls[0]))
	square.append(_tile_image("wall_paint_1", walls[0]))
	square.append(_tile_image("wall_paint_2", walls[0]))
	has_wall_extras = _load(_tile_path("wall_glyph_1", 0)) != null
	tops.append(cracked_copy(tops[0], TALL_RISE))
	_add_strip(terrain_set, SRC_SQUARE, square, Vector2i(SOURCE, SOURCE), 0)
	_add_strip(terrain_set, SRC_TALL, tops, Vector2i(SOURCE, SOURCE + TALL_RISE), TALL_RISE / 2)

	temple_wall = _load(_tile_path("temple_wall", 0))
	gate_closed = _load(_tile_path("temple_gate_closed", 0))
	gate_open = _load(_tile_path("temple_gate_open", 0))

	boulders = _theme_frames(["%s_boulder" % p_theme])
	for i in boulders.size():
		boulders[i] = round_cut(boulders[i])  # a boulder rolls: no square background turning with it
	if boulders.is_empty():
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
	snake_squash_frames = _object_frames(["snake_squash_1", "snake_squash_2", "snake_squash_3", "snake_squash_4",
		"snake_squash_5", "snake_squash_6", "snake_squash_7", "snake_squash_8"])

	fragment_frames = _fragment_frames("res://assets/tiles/%s/" % p_theme, FRAGMENT_FAMILY.get(p_theme, "fragment_%s_" % p_theme))
	if fragment_frames.is_empty():
		fragment_frames = _fragment_frames("res://assets/objects/fragments/", "fragment_neon_")
	fragment_scale = ART_SCALE
	chest_frames = _theme_frames(["%s_chest_closed" % p_theme, "%s_chest_opening" % p_theme, "%s_chest_open" % p_theme])
	if chest_frames.size() == 2:
		chest_frames.insert(1, chest_frames[1])  # no opening picture (tomb): open at once
	if chest_frames.size() < 3:
		chest_frames = _object_frames(["chest_closed", "chest_opening", "chest_open"])
	if chest_frames.size() < 3:
		chest_frames = []
	var key_color: String = KEY_COLORS.get(p_theme, "blue")
	key_frames = _theme_frames(["diamond_%s_big" % key_color, "diamond_%s_big_shine_1" % key_color,
		"diamond_%s_big_shine_2" % key_color, "diamond_%s_big_shine_3" % key_color, "diamond_%s_big_shine_4" % key_color])
	water_body = _object_frames(["water/water_body_1", "water/water_body_2", "water/water_body_3", "water/water_body_4"])
	water_surface = _object_frames(["water/water_surface_1", "water/water_surface_2", "water/water_surface_3", "water/water_surface_4"])
	water_bubble = _object_frames(["water/water_bubble_1", "water/water_bubble_2", "water/water_bubble_3"])
	water_splash = _object_frames(["water/water_splash_1", "water/water_splash_2", "water/water_splash_3", "water/water_splash_4"])
	water_leak = _object_frames(["water/water_leak_1", "water/water_leak_2", "water/water_leak_3", "water/water_leak_4"])
	icicle_frames = _theme_frames(["icicle", "icicle_shake"])
	if icicle_frames.is_empty():
		icicle_frames = [PlaceholderArt.object_texture(SimTypes.Kind.ICICLE)]
	bat_frames = _theme_frames(["%s_bat_1" % p_theme, "%s_bat_2" % p_theme])
	bat_scale = ART_SCALE if not bat_frames.is_empty() else 1.0
	if bat_frames.is_empty():
		bat_frames = [PlaceholderArt.object_texture(SimTypes.Kind.BAT)]
	cactus_frames = _theme_frames(["cactus"])  # one picture for every cactus
	cactus_crush = _theme_frames(["cactus_crush/cactus_crush_1", "cactus_crush/cactus_crush_2",
		"cactus_crush/cactus_crush_3", "cactus_crush/cactus_crush_4", "cactus_crush/cactus_crush_5",
		"cactus_crush/cactus_crush_6", "cactus_crush/cactus_crush_7", "cactus_crush/cactus_crush_8"])
	scorpion_frames = _theme_frames(["scorpion/scorpion_walk_1", "scorpion/scorpion_walk_2",
		"scorpion/scorpion_walk_3", "scorpion/scorpion_walk_4"])
	scorpion_squashed = _theme_texture("scorpion/scorpion_squashed")
	scorpion_squash_frames = _theme_frames(["scorpion/scorpion_squash_1", "scorpion/scorpion_squash_2",
		"scorpion/scorpion_squash_3", "scorpion/scorpion_squash_4", "scorpion/scorpion_squash_5",
		"scorpion/scorpion_squash_6", "scorpion/scorpion_squash_7", "scorpion/scorpion_squash_8"])
	if scorpion_frames.is_empty():
		scorpion_frames = snake_frames
	break_sets = []
	var pattern: String = BREAK_ANIMS.get(p_theme, "")
	for v in range(1, BUSH_VARIANTS + 1):
		if pattern.is_empty() or (v > 1 and not pattern.contains("{v}")):
			break
		var names: Array = []
		for f in range(1, BREAK_FRAMES + 1):
			names.append(pattern.format({ "v": v, "f": f }))
		var frames := _theme_frames(names)
		if frames.size() < BREAK_FRAMES:
			break
		break_sets.append(frames)
	sun_plate_frames = _theme_frames(["sun_plate", "sun_plate_pressed"])
	var plate_glow := _theme_frames(["sun_plate_pressed_glow_1", "sun_plate_pressed_glow_2"])
	sun_plate_glow = []
	if plate_glow.size() == 2 and sun_plate_frames.size() == 2:
		sun_plate_glow.assign([sun_plate_frames[1], plate_glow[0], plate_glow[1], plate_glow[0]])
	exit_closed = _theme_texture("altar_gate_closed")
	spike_face_left = _theme_texture("spike_wall_face_left")
	spike_face_right = _theme_texture("spike_wall_face_right")
	spike_body = _theme_texture("spike_wall_body")
	# the same small grey old hero as after the thaw in room 2 (OldHeroThaw.ART)
	old_hero_idle = _frames_in(OLD_HERO_ART, ["old_hero_grey_idle_1", "old_hero_grey_idle_2"])
	old_hero_walk = _frames_in(OLD_HERO_ART, ["old_hero_grey_walk_1", "old_hero_grey_walk_2", "old_hero_grey_walk_3", "old_hero_grey_walk_4"])
	heart = ImageTexture.create_from_image(heart_image())
	glow = ImageTexture.create_from_image(glow_image(key_color))


## Fragment `shape` (0..9) at time `t`; null when there is no fragment art.
func fragment_frame(shape: int, t: float, seed_offset: float) -> Texture2D:
	if fragment_frames.is_empty():
		return null
	var frames: Array = fragment_frames[shape % fragment_frames.size()]
	return frames[int(floor(t * FRAGMENT_FPS + seed_offset * frames.size())) % frames.size()]


## Water frame of `frames` at time `t` (body 4 fps, surface 8 fps).
static func anim_frame(frames: Array[Texture2D], t: float, fps: float) -> Texture2D:
	return frames[int(floor(t * fps)) % frames.size()] if not frames.is_empty() else null


## <family>NN_<name>_pulse_1..4.png in dir for NN = 01..10 (any names), in shape order;
## [] unless all ten are there.
static func _fragment_frames(dir: String, family: String) -> Array:
	var files := ResourceLoader.list_directory(dir) if DirAccess.dir_exists_absolute(dir) else PackedStringArray()
	var shapes: Array = []
	for n in range(1, SimTypes.FRAGMENT_SHAPES + 1):
		var prefix := family + "%02d_" % n
		var frames: Array[Texture2D] = []
		for k in range(1, 5):
			for f in files:
				if f.begins_with(prefix) and f.ends_with("_pulse_%d.png" % k):
					frames.append(load(dir + f) as Texture2D)
					break
		if frames.is_empty():
			return []
		shapes.append(frames)
	return shapes


## A boulder picture drawn on a square background (the tomb's) cut round: pixels outside the
## circle through the middle of each edge become clear. Pictures with clear corners stay as they are.
static func round_cut(tex: Texture2D) -> Texture2D:
	var img := tex.get_image()
	if img == null:
		return tex
	if img.is_compressed():
		img.decompress()
	img.convert(Image.FORMAT_RGBA8)
	if img.get_pixel(2, 2).a < 0.5 and img.get_pixel(img.get_width() - 3, img.get_height() - 3).a < 0.5:
		return tex
	var c := Vector2(img.get_size()) * 0.5
	var r := minf(c.x, c.y) - 1.0
	for y in img.get_height():
		for x in img.get_width():
			var d := Vector2(x + 0.5, y + 0.5).distance_to(c)
			if d > r:
				var px := img.get_pixel(x, y)
				img.set_pixel(x, y, Color(px, px.a * clampf(r + 1.0 - d, 0.0, 1.0)))
	return ImageTexture.create_from_image(img)


## A wall picture with a dark snake-sized hole at the bottom (the friend snake slips in).
static func snake_crack_copy(img: Image) -> Image:
	var copy := cracked_copy(img, 0)
	var dark := Color(0.03, 0.03, 0.02)
	for y in range(62, 92):
		var half := int(6 + (y - 62) * 0.45)
		for x in range(48 - half, 48 + half):
			copy.set_pixel(x, y, dark.lerp(copy.get_pixel(x, y), 0.15 if absi(x - 48) < half - 3 else 0.6))
	return copy


## Stone door: a smooth slab with a frame, grooves and a bolt ring (placeholder for stone_door.png).
static func door_image(wall: Image) -> Image:
	var img := Image.create(SOURCE, SOURCE, false, Image.FORMAT_RGBA8)
	var base := Color(0.36, 0.33, 0.27)
	img.fill(Color(0.14, 0.12, 0.09))
	img.fill_rect(Rect2i(6, 4, 84, 92), base)
	img.fill_rect(Rect2i(6, 4, 84, 4), base.lightened(0.25))
	img.fill_rect(Rect2i(6, 4, 4, 92), base.lightened(0.15))
	img.fill_rect(Rect2i(86, 4, 4, 92), base.darkened(0.35))
	for y: int in [30, 56, 82]:
		img.fill_rect(Rect2i(10, y, 76, 2), base.darkened(0.3))
	# bolt ring the snake coils around
	for a in 48:
		var p := Vector2(48, 44) + Vector2.from_angle(a * TAU / 48) * 9
		img.fill_rect(Rect2i(int(p.x) - 1, int(p.y) - 1, 3, 3), Color(0.62, 0.52, 0.3))
	# keep a hint of the theme's stone colour
	if wall != null and wall.get_width() >= SOURCE:
		for y in range(0, SOURCE, 2):
			for x in range(0, SOURCE, 2):
				var c := img.get_pixel(x, y)
				img.set_pixel(x, y, c.lerp(wall.get_pixel(x, y), 0.12))
	return img


## Small red heart (friend snake).
static func heart_image() -> Image:
	var img := Image.create(32, 28, false, Image.FORMAT_RGBA8)
	for y in 28:
		for x in 32:
			var p := Vector2(x - 15.5, y - 10.0) / 14.0
			var v := pow(p.x * p.x + p.y * p.y - 0.3, 3.0) - p.x * p.x * pow(-p.y + 0.15, 3.0)
			if v <= 0.0:
				img.set_pixel(x, y, Color(0.95, 0.2, 0.3) if p.y < 0.1 or absf(p.x) < 0.5 else Color(0.8, 0.1, 0.2))
	img.set_pixel(10, 6, Color(1, 0.8, 0.85))
	img.set_pixel(11, 6, Color(1, 0.8, 0.85))
	return img


## Soft round glow behind a reward (blue / yellow / green).
static func glow_image(color_name: String) -> Image:
	var tint := { "blue": Color(0.45, 0.75, 1.0), "yellow": Color(1.0, 0.85, 0.35), "green": Color(0.5, 1.0, 0.55), "red": Color(1.0, 0.35, 0.3) }.get(color_name, Color(0.45, 0.75, 1.0)) as Color
	var img := Image.create(128, 128, false, Image.FORMAT_RGBA8)
	for y in 128:
		for x in 128:
			var d := Vector2(x - 63.5, y - 63.5).length() / 64.0
			img.set_pixel(x, y, Color(tint, clampf(1.0 - d, 0.0, 1.0) ** 2 * 0.8))
	return img


func _tile_path(thing: String, n: int) -> String:
	var suffix := "" if n == 0 else "_%d" % n
	var standard := "res://assets/tiles/%s/%s_%s%s.png" % [theme, theme, thing, suffix]
	if ResourceLoader.exists(standard):
		return standard
	for alias: String in TILE_ALIASES.get(thing, []):
		var path := "res://assets/tiles/%s/%s.png" % [theme, alias.format({ "theme": theme, "n": n })]
		if ResourceLoader.exists(path):
			return path
	return standard


## A picture of this theme's folder by its exact name (thin_ice, icicle, ...), or null.
func _theme_texture(file: String) -> Texture2D:
	return _load("res://assets/tiles/%s/%s.png" % [theme, file])


## Like _object_frames, but each picture is looked up in the theme folder first.
func _theme_frames(names: Array) -> Array[Texture2D]:
	var result: Array[Texture2D] = []
	for n: String in names:
		var tex := _theme_texture(n)
		if tex == null:
			tex = _load("res://assets/objects/%s.png" % n)
		if tex != null:
			result.append(tex)
	return result


## Image of a theme picture by exact name (RGBA8), or `fallback`.
func _theme_image(file: String, fallback: Image) -> Image:
	var tex := _theme_texture(file)
	if tex == null:
		return fallback
	var img := tex.get_image()
	if img.is_compressed():
		img.decompress()
	img.convert(Image.FORMAT_RGBA8)
	return img


## Plain square in `color` with a lighter border (stand-in for room-2 tiles in other themes).
static func plain_tile(color: Color) -> Image:
	var img := Image.create(SOURCE, SOURCE, false, Image.FORMAT_RGBA8)
	img.fill(color.lightened(0.3))
	img.fill_rect(Rect2i(4, 4, SOURCE - 8, SOURCE - 8), color)
	return img


## One picture <theme>_<thing>.png (no number), or `fallback`.
func _tile_image(thing: String, fallback: Image) -> Image:
	var tex := _load(_tile_path(thing, 0))
	if tex == null:
		return fallback
	var img := tex.get_image()
	if img.is_compressed():
		img.decompress()
	img.convert(Image.FORMAT_RGBA8)
	return img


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


static func _frames_in(dir: String, names: Array) -> Array[Texture2D]:
	var result: Array[Texture2D] = []
	for n: String in names:
		var tex := _load(dir + n + ".png")
		if tex != null:
			result.append(tex)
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
## `floor` with `ice` laid over it at SHEET_ALPHA: clear ice you can walk on (escape path).
static func ice_sheet(floor: Image, ice: Image) -> Image:
	var out := floor.duplicate() as Image
	if out.is_compressed():
		out.decompress()
	out.convert(Image.FORMAT_RGBA8)
	var top := ice.duplicate() as Image
	top.convert(Image.FORMAT_RGBA8)
	if top.get_size() != out.get_size():
		top.resize(out.get_width(), out.get_height(), Image.INTERPOLATE_NEAREST)
	for y in out.get_height():
		for x in out.get_width():
			out.set_pixel(x, y, out.get_pixel(x, y).lerp(top.get_pixel(x, y), SHEET_ALPHA))
	return out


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
