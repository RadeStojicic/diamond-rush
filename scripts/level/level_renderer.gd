class_name LevelRenderer
extends Node2D
## Draws a SimState every frame. Ground, terrain and floors go to TileMapLayers (only changed
## cells are rewritten); every object gets one Sprite2D keyed by object id; the hero is an
## AnimatedSprite2D with the frames from the Skins API. Events are never needed to draw
## (except one-off effects such as the squashed snake).
##
## Pictures come from ThemeArt (assets/tiles/<theme>/, assets/objects/): 96 px art drawn at half
## scale, so a cell stays Consts.TILE level pixels. A theme with a temple gets a facade above row 0
## with the exit gate centred over the exit cells in row 0.

const SOURCE_ID := 0
const DEAD_TINT := Color(1.0, 0.3, 0.3)
const WOBBLE_PX := 3.0
const PUSH_LEAN_PX := 0.0  # B's push frames already lean into the boulder
## While pushing, the hero's hands reach this many px into the boulder's picture (every room's
## boulder art has a different margin, so the gap is measured: _push_touch_offset). Per theme: the
## ice and sandstone boulders' soft rims need the hero a little closer.
const PUSH_TOUCH_OVERLAP := 3.0
const PUSH_TOUCH_OVERLAP_THEME := { "ice": 8.0, "tomb": 5.5 }
## The hero's picture never moves more than this (px) to touch the boulder.
const PUSH_TOUCH_MAX := 14.0
const HOLD_SHAKE_PX := 3.0
const HOLD_SHAKE_HZ := 12.0
## The hero's shadow on the floor (tiles wide); see CompanionView.FIGURE_LIFT for the lift.
const HERO_SHADOW_WIDTH := 0.6
## The big diamond is one cell in the sim but drawn 2x2 cells large, centred, resting on its cell.
const BIG_DIAMOND_OFFSET := Vector2(-0.5, -1.0) * Consts.TILE
## A boulder of radius TILE/2 turns this many radians per level pixel it moves sideways.
const ROLL_RADIANS_PER_PX := 2.0 / Consts.TILE
const SQUASHED_TIME := 1.5
## A boulder shattering on the shield: rock chunks, how long they fly, how fast they fall (px/s²).
const SHIELD_CHUNKS := 14
const SHIELD_CHUNK_TIME := 0.7
const SHIELD_CHUNK_GRAVITY := 900.0
## One frame of the snake's and the scorpion's squash animation: twice as fast as the designer's
## GIFs (0.14 / 0.13 s), a quick death.
const SQUASH_FRAME := 0.07
const GATE_FLASH := Color(2, 2, 2)
const GATE_FLASH_TIME := 0.4
const REVEAL_TIME := 0.45
## A held (or crushing) boulder sinks this many level pixels into the hero's picture: his raised
## fists, drawn in front, wrap its underside (the art edges are soft, so a few px are not enough).
const GRIP_PX := 10.0
## Alpha above which a pixel counts as visible when pictures are put edge to edge.
const VISIBLE_ALPHA := 0.5
## Snake picture size in cells: one cell, so what you see is what bites (it was 1.8 x 1.25).
const SNAKE_LENGTH := Vector2(1.0, 1.0)
## Bush cut / snow and sand break: seconds per frame (README: 0.06-0.08, about 0.55 s in all).
const BREAK_FRAME_TIME := 0.07
## Themes whose break plays a little faster (room 3 sand: 0.4 s in all instead of 0.6 s).
const BREAK_FRAME_TIMES := { "tomb": 0.05 }
## A walking scorpion bobs this many px; a squashed one stays this long before it fades.
const SCORPION_BOB_PX := 1.5
const SQUASHED_STAY := 0.8
## A pressed sun plate glows (README_SUN_PLATE: 0.2 s per frame); a cactus crush (0.06 s per frame).
const PLATE_GLOW_FRAME := 0.2
const CACTUS_CRUSH_FRAME := 0.06
## Chest opening frame (guide: closed -> opening 0.1 s -> open).
const CHEST_OPENING_TIME := 0.1
## Ice shards when thin ice breaks or an icicle shatters.
const ICE_SHARDS := 7
const ICE_SHARD_TIME := 0.45
const ICE_CHIPS := 3
## Thin ice breaking open: more and bigger shards than an icicle.
const ICE_BREAK_SHARDS := 12
const ICE_BREAK_SHARD_SIZE := 1.4
## A shaking icicle swaps between its two pictures this often (seconds).
const ICICLE_SHAKE_SWAP := 0.06
## The blue main chest gets a faint blue tint so it stands out from the fragment chests.
const MAIN_CHEST_TINT := Color(0.88, 0.95, 1.15)
## Heart chests (a life inside) are reddish; the heart they give is the HUD heart.
const HEART_CHEST_TINT := Color(1.25, 0.72, 0.75)
const HUD_HEART := "res://assets/ui/hud/heart_1.png"
## Hero tint when the water is in the row right under him (README_WATER warning).
const WATER_WARN_TINT := Color(0.8, 0.9, 1.1)
## Reward sequence (guide section 5): rise, then fly to the HUD.
const REWARD_RISE_TIME := 0.36
const REWARD_HOLD_TIME := 0.55
const REWARD_FLY_TIME := 0.4
## Chest reward (show_chest_reward): out of the chest in LIFT_RISE_TIME, shown over the head for
## LIFT_HOLD_TIME once the arms are up; LIFT_GRIP_PX sinks it into the hands.
const LIFT_RISE_TIME := 0.45   # only without lift frames: else it rises until the arms are up
## Size of a lifted reward against its normal size (the hero is one tile tall).
const LIFT_ITEM_SCALE := 0.62
const LIFT_HOLD_TIME := 0.8
const LIFT_GRIP_PX := 4.0
## Rotation plate art (assets/objects/rotation_plate): off, glow_1, glow_2, glow_3.
const PLATE_DIR := "res://assets/objects/rotation_plate/"
const PLATE_FILES: Array[String] = ["rotation_plate_off", "rotation_plate_glow_1", "rotation_plate_glow_2", "rotation_plate_glow_3"]
## Checkpoint art (96 x 96): the current checkpoint shows the active picture, the others the inactive.
const CHECKPOINT_INACTIVE := "res://assets/checkpoint/checkpoint_inactive.png"
const CHECKPOINT_ACTIVE := "res://assets/checkpoint/checkpoint_active.png"
const CHECKPOINT_PULSE_TIME := 0.6

@onready var _background: ColorRect = $Background
@onready var _facade: Node2D = $Facade
@onready var _ground: TileMapLayer = $Ground
@onready var _effects: Node2D = $Effects
@onready var _floors: TileMapLayer = $Floors
@onready var _terrain: TileMapLayer = $Terrain
@onready var _objects: Node2D = $Objects
@onready var _hero: AnimatedSprite2D = $Hero
@onready var _debug_grid: DebugGrid = $DebugGrid

var _sprites: Dictionary[int, Sprite2D] = {}
var _columns: Dictionary = {}       # texture -> visible columns (_visible_columns)
var _push_fronts: Dictionary = {}   # SpriteFrames -> front edge of its push frames
var _drawn_terrain := PackedByteArray()
var _drawn_hidden := PackedByteArray()
## Crack stage drawn on each cracked thin ice cell, and the ice_damage it was drawn from (_sync_cracking).
var _crack_stages: Dictionary = {}
var _drawn_damage: Dictionary = {}
var _drawn_floors := PackedByteArray()
var _drawn_exit_open := false
var _art: ThemeArt = null
var _gate: Sprite2D = null
var _gate_open_drawn := false
## Level pixels above row 0 the camera may show (the temple facade), 0 = none.
var _top_margin := 0.0
var _level_size := Vector2.ZERO
var _hero_position := Vector2.ZERO
var _hero_shadow: Sprite2D
## While a chamber turns: its tiles and object sprites are moved onto this pivot (chamber centre).
var _rot_pivot: Node2D = null
var _rot_ids: Dictionary[int, bool] = {}
var _rot_rect := Rect2i()

## While true the hero animation is left alone (Developer B plays e.g. "win" with input disabled).
var animation_locked := false

var _water: WaterView = null
var _friend: FriendView = null
## One-off effects drawn above the hero (rewards, hints).
var _overlay: Node2D = null
var _gate_hint: Label = null
var _last_state: SimState = null
## Opaque part of each picture (texture -> used rect), to put pictures edge to edge.
var _used_rects: Dictionary[Texture2D, Rect2] = {}
## Background colour from the scene (themes without their own colour keep it).
var _scene_background := Color.TRANSPARENT
## Running chest reward (show_chest_reward), {} when none.
var _lift: Dictionary = {}
## Hero blinks red until this time (s, Time.get_ticks_msec) after a snake bite.
var _hurt_until := 0.0
## Standard death (every cause but a boulder): start time (s) and the ghost floating up.
var _death_start := -1.0
var _ghost: Sprite2D = null
## Plates outside their chamber (SimState.plates) drawn with the plate art: cell -> sprite.
var _plate_frames: Array[Texture2D] = []
var _plate_sprites: Dictionary[Vector2i, Sprite2D] = {}
var _checkpoint_sprites: Array[Sprite2D] = []
var _checkpoint_textures: Array[Texture2D] = []  # [inactive, active]
## Room 3: the level JSON "look" block (decor, sunbeams, pyramid outline, cave tint, background),
## its node, the spiked walls, the old hero, sun plate and in-level exit sprites.
var _look_data: Dictionary = {}
var _look: Node2D = null
## Room 3: the side caves are dark from outside; inside, the hero's head lamp lights them (CaveView).
var _cave_dark: CaveView.CaveDarkness = null
var _lamp: CaveView.CaveHeadlamp = null
var _cave_msec := 0
## Room 3's sunbeams: under the objects, so they light the floor and do not wash out a cactus.
var _beams: Node2D = null
var _decor_cells: Dictionary = {}
var _spikes: SpikeWallView = null
var _companions: CompanionView = null
var _sun_plate_sprites: Dictionary[Vector2i, Sprite2D] = {}
var _plate_down_since: Dictionary[Vector2i, float] = {}   # seconds (ticks clock) a plate went down
var _exit_sprites: Dictionary[Vector2i, Sprite2D] = {}
var _exit_sprites_open := false
var _floor_sprites: Node2D = null   # under the objects: sun plates, the altar gate


func _ready() -> void:
	# Draw order: ground, floors, water, terrain, objects, effects, friend snake, hero, overlay.
	# The water goes under the terrain so walls and their mossy lips cover it: it only shows in
	# the open cells of its zone (guide section 9 puts it over objects; this reads better).
	_water = WaterView.new()
	_water.name = "Water"
	add_child(_water)
	move_child(_water, _terrain.get_index())
	_friend = FriendView.new()
	_friend.name = "Friend"
	add_child(_friend)
	move_child(_friend, _hero.get_index())
	# room 3: spiked walls over the swallowed columns, the tomb look over the level, the old hero
	# just behind the hero
	_floor_sprites = Node2D.new()
	_floor_sprites.name = "FloorSprites"
	add_child(_floor_sprites)
	move_child(_floor_sprites, _objects.get_index())
	_beams = Node2D.new()
	_beams.name = "Sunbeams"
	add_child(_beams)
	move_child(_beams, _floor_sprites.get_index())
	_spikes = SpikeWallView.new()
	_spikes.name = "SpikeWalls"
	add_child(_spikes)
	move_child(_spikes, _friend.get_index())
	_look = Node2D.new()
	_look.name = "Look"
	add_child(_look)
	move_child(_look, _friend.get_index())
	_companions = CompanionView.new()
	_companions.name = "Companions"
	add_child(_companions)
	move_child(_companions, _hero.get_index())
	# the hero stands inside his floor tile (not on its lower edge) with a soft shadow under his feet
	_hero.offset = Vector2(0.0, -CompanionView.FIGURE_LIFT)
	_hero_shadow = CompanionView.make_shadow(HERO_SHADOW_WIDTH)
	_hero_shadow.name = "HeroShadow"
	add_child(_hero_shadow)
	move_child(_hero_shadow, _companions.get_index())
	_lamp = CaveView.CaveHeadlamp.new()
	_lamp.visible = false
	add_child(_lamp)
	move_child(_lamp, _hero.get_index() + 1)   # on his hat, in front of his picture
	_overlay = Node2D.new()
	_overlay.name = "Overlay"
	add_child(_overlay)
	_set_art(ThemeArt.for_theme(SimTypes.DEFAULT_THEME))
	_floors.tile_set = _make_tile_set(PlaceholderArt.floor_atlas(), PlaceholderArt.FLOOR_TILE_COUNT)
	_apply_skin()
	EventBus.skin_changed.connect(_on_skin_changed)


## Forgets everything drawn before (new level, maybe a new size) and draws `state` without sliding.
## `look`: the level JSON "look" block (room 3 decorations), {} for none.
func rebuild(state: SimState, look: Dictionary = {}) -> void:
	_look_data = look
	end_rotation()
	_hurt_until = 0.0
	_end_death()
	_end_lift(false)
	for sprite: Sprite2D in _sprites.values():
		_objects.remove_child(sprite)
		sprite.queue_free()
	_sprites.clear()
	for fx in _effects.get_children():
		fx.queue_free()
	for fx in _overlay.get_children():
		fx.queue_free()
	for fx in _floor_sprites.get_children():
		fx.queue_free()
	_gate_hint = null
	_set_art(ThemeArt.for_theme(state.theme))
	if _scene_background == Color.TRANSPARENT:
		_scene_background = _background.color
	_background.color = ThemeArt.BACKGROUNDS.get(state.theme, _scene_background)
	if look.has("background"):
		_background.color = Color(str(look["background"]))
	_build_plates(state)
	_build_checkpoints(state)
	_build_sun_plates(state)
	_build_exit_sprites(state)
	_spikes.setup(_art, state)
	_companions.setup(_art, state)
	_water.setup(_art, state)
	_friend.setup(_art)
	_terrain.clear()
	_floors.clear()
	_drawn_terrain = PackedByteArray()
	_drawn_hidden = PackedByteArray()
	_drawn_floors = PackedByteArray()
	_level_size = Vector2(state.width, state.height) * Consts.TILE
	_background.size = _level_size
	_fill_ground(Rect2i(0, 0, state.width, state.height))
	_build_facade(state)
	_build_look(state)
	_debug_grid.level_cells = Vector2i(state.width, state.height)
	_hero.play(&"idle")
	draw(state, 0.0)


## `alpha` (0..1) is how far we are into the current tick, for smooth sliding.
func draw(state: SimState, alpha: float) -> void:
	_last_state = state
	if _rot_pivot == null:  # while a chamber turns its tiles live on the pivot
		_sync_terrain(state)
		_sync_floors(state)
	_sync_gate(state)
	_sync_checkpoints(state)
	_sync_sun_plates(state)
	_sync_exit_sprites(state)
	_spikes.sync(state)
	_companions.sync(state)
	_sync_objects(state, alpha)
	_water.sync(state)
	_friend.sync(state, alpha)
	_sync_hero(state, alpha)
	_sync_cave(state)
	_rest_on_hero(state)
	_update_lift()
	if not state.hero_dead and WaterRules.rows_left(state) == 1:
		_hero.modulate = _hero.modulate * WATER_WARN_TINT


func level_size() -> Vector2:
	return _level_size


## Level pixels above row 0 that belong to the level picture (temple facade), 0 = none.
func level_top() -> float:
	return _top_margin


## Centre of the exit gate in Level-local pixels (camera intro), or null without a facade.
func gate_center() -> Variant:
	if _gate == null:
		return null
	return _facade.position + (_gate.position + _gate.get_rect().size * 0.5) * _facade.scale


## Which picture a terrain cell shows: "wall", "wall_note", "wall_top", "bush", "secret",
## "secret_top", "wall_message_paper", "wall_message_sign", "thin_ice", "thin_ice_cracked", "ice_hole",
## "frozen" or "" (tests, debug).
func terrain_tile_name(cell: Vector2i) -> String:
	var source := _terrain.get_cell_source_id(cell)
	if source == -1:
		return ""
	var col := _terrain.get_cell_atlas_coords(cell).x
	if source == ThemeArt.SRC_TALL:
		return "secret_top" if col == ThemeArt.COL_SECRET_TOP else "wall_top"
	match col:
		ThemeArt.COL_THIN_ICE:
			return "thin_ice"
		ThemeArt.COL_THIN_CRACKED:
			return "thin_ice_cracked"
		ThemeArt.COL_ICE_HOLE:
			return "ice_hole"
		ThemeArt.COL_FROZEN:
			return "frozen"
		ThemeArt.COL_ESCAPE_ICE:
			return "escape_ice"
		ThemeArt.COL_THIN_CRACK_2:
			return "thin_ice_crack_2"
		ThemeArt.COL_THIN_CRACK_3:
			return "thin_ice_crack_3"
	if col == ThemeArt.COL_MSG_PAPER:
		return "wall_message_paper"
	if col == ThemeArt.COL_MSG_SIGN:
		return "wall_message_sign"
	if col == ThemeArt.COL_SECRET:
		return "secret"
	if col == ThemeArt.COL_CRACK:
		return "crack"
	if col == ThemeArt.COL_DOOR:
		return "door"
	if col >= ThemeArt.COL_BUSH:
		return "bush"
	return "wall_note" if col >= ThemeArt.COL_NOTE else "wall"


func theme_art() -> ThemeArt:
	return _art


## The hero blinks for `time` s (snake bite).
func show_hero_hurt(time: float) -> void:
	_hurt_until = Time.get_ticks_msec() / 1000.0 + time


## One-off: a squashed snake where a boulder killed one (snake_killed). Plays the squash animation
## once (startled, sinks, flat with crossed-out eyes), facing the way the snake went; the flat
## snake then fades. Without the animation, the old flat picture.
func show_squashed_snake(cell: Vector2i, facing_left := false) -> void:
	if _art == null:
		return
	var frames := _art.snake_squash_frames
	if frames.is_empty() and _art.snake_squashed == null:
		return
	var sprite := Sprite2D.new()
	sprite.texture = frames[0] if not frames.is_empty() else _art.snake_squashed
	sprite.flip_h = facing_left  # the art faces right
	sprite.scale = Vector2.ONE * ThemeArt.ART_SCALE
	sprite.position = (Vector2(cell) + Vector2(0.5, 0.5)) * Consts.TILE
	_effects.add_child(sprite)
	var tween := sprite.create_tween()
	for i in range(1, frames.size()):
		tween.tween_interval(SQUASH_FRAME)
		tween.tween_callback(func() -> void: sprite.texture = frames[i])
	tween.tween_interval(SQUASHED_TIME * 0.6)
	tween.tween_property(sprite, "modulate:a", 0.0, SQUASHED_TIME * 0.4)
	tween.tween_callback(sprite.queue_free)


## One-off: a boulder shatters on the hero's shield (shield_saved): rock chunks fly off and fall,
## dust, and a blue ring flashes round the hero.
func show_shield_block(boulder_cell: Vector2i, hero_cell: Vector2i) -> void:
	var at := (Vector2(boulder_cell) + Vector2(0.5, 0.75)) * Consts.TILE
	for i in SHIELD_CHUNKS:
		var chunk := Polygon2D.new()
		var r := randf_range(4.0, 9.0)
		var points := PackedVector2Array()
		for k in 6:
			points.append(Vector2.from_angle(TAU * k / 6.0 + randf_range(-0.3, 0.3)) * r * randf_range(0.6, 1.0))
		chunk.polygon = points
		chunk.color = Color(0.42, 0.39, 0.35).lerp(Color(0.66, 0.62, 0.55), randf())
		chunk.position = at + Vector2(randf_range(-14, 14), randf_range(-10, 6))
		_overlay.add_child(chunk)   # over the hero and the boulders
		var start := chunk.position
		var vel := Vector2(randf_range(-170, 170), randf_range(-240, -90))
		var spin := randf_range(-8.0, 8.0)
		var tween := chunk.create_tween()
		tween.tween_method(func(t: float) -> void:
			chunk.position = start + vel * t + Vector2(0, 0.5 * SHIELD_CHUNK_GRAVITY * t * t)
			chunk.rotation = spin * t, 0.0, SHIELD_CHUNK_TIME, SHIELD_CHUNK_TIME)
		tween.parallel().tween_property(chunk, "modulate:a", 0.0, SHIELD_CHUNK_TIME * 0.5).set_delay(SHIELD_CHUNK_TIME * 0.5)
		tween.tween_callback(chunk.queue_free)
	_dust(at, 20)
	var ring := Line2D.new()
	ring.width = 5.0
	ring.default_color = Color(0.56, 0.84, 1.0, 0.95)
	var circle := PackedVector2Array()
	for k in 33:
		circle.append(Vector2.from_angle(TAU * k / 32.0) * Consts.TILE * 0.62)
	ring.points = circle
	ring.position = (Vector2(hero_cell) + Vector2(0.5, 0.5)) * Consts.TILE
	ring.scale = Vector2.ONE * 0.7
	_overlay.add_child(ring)
	var flash := ring.create_tween().set_parallel(true)
	flash.tween_property(ring, "scale", Vector2.ONE * 1.5, 0.45).set_ease(Tween.EASE_OUT)
	flash.tween_property(ring, "modulate:a", 0.0, 0.45)
	flash.chain().tween_callback(ring.queue_free)


## One-off: small ice shards burst from a cell and fade (thin ice broken, icicle shattered, bat
## killed). Placeholder until the designer's shard art.
func show_ice_shards(cell: Vector2i, count: int = ICE_SHARDS, big: float = 1.0) -> void:
	var centre := (Vector2(cell) + Vector2(0.5, 0.5)) * Consts.TILE
	for i in count:
		var shard := Polygon2D.new()
		var size := randf_range(2.5, 5.0) * big
		shard.polygon = PackedVector2Array([Vector2(0, -size), Vector2(size * 0.6, 0), Vector2(0, size), Vector2(-size * 0.6, 0)])
		shard.color = Color(0.8, 0.92, 1.0).lerp(Color(0.5, 0.7, 0.95), randf())
		shard.position = centre + Vector2(randf_range(-8, 8), randf_range(-8, 8))
		shard.rotation = randf() * TAU
		_overlay.add_child(shard)
		var away := Vector2.from_angle(TAU * (i + randf() * 0.5) / count) * randf_range(14, 26) * big
		var tween := shard.create_tween().set_parallel()
		tween.tween_property(shard, "position", shard.position + away + Vector2(0, 10), ICE_SHARD_TIME).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
		tween.tween_property(shard, "modulate:a", 0.0, ICE_SHARD_TIME).set_ease(Tween.EASE_IN)
		tween.chain().tween_callback(shard.queue_free)


## A few small chips off thin ice whose crack just grew (_sync_cracking).
func show_ice_chips(cell: Vector2i) -> void:
	show_ice_shards(cell, ICE_CHIPS, 0.5)


## Shows `frame` (0 off, 1..3 glow) on the plates of `chamber` and "off" on the others.
func set_plate_frame(chamber: int, frame: int) -> void:
	if _plate_frames.is_empty() or _last_state == null:
		return
	for cell: Vector2i in _plate_sprites:
		var lit: bool = _last_state.plates.get(cell, -1) == chamber
		_plate_sprites[cell].texture = _plate_frames[frame if lit else 0]


## Texture name on the plate at `cell` ("" if it has no plate sprite), for tests.
func plate_frame_name(cell: Vector2i) -> String:
	if not _plate_sprites.has(cell):
		return ""
	return PLATE_FILES[_plate_frames.find(_plate_sprites[cell].texture)]


## Plate sprites (96 x 96 art scaled to one tile) on the plates outside their chamber. Plates inside
## a chamber keep the floor tile so they turn with it.
func _build_plates(state: SimState) -> void:
	_plate_sprites.clear()   # the sprites live in _effects, which rebuild() empties
	if _plate_frames.is_empty():
		for f in PLATE_FILES:
			var path := PLATE_DIR + f + ".png"
			if not ResourceLoader.exists(path):
				_plate_frames.clear()
				return
			_plate_frames.append(load(path) as Texture2D)
	for cell: Vector2i in state.plates:
		var sprite := Sprite2D.new()
		sprite.texture = _plate_frames[0]
		sprite.scale = Vector2.ONE * Consts.TILE / float(_plate_frames[0].get_width())
		sprite.position = (Vector2(cell) + Vector2(0.5, 0.5)) * Consts.TILE
		_effects.add_child(sprite)
		_plate_sprites[cell] = sprite


## Checkpoint sprites on the floor (Effects layer, under objects and the hero).
func _build_checkpoints(state: SimState) -> void:
	_checkpoint_sprites.clear()   # the sprites live in _effects, which rebuild() empties
	if _checkpoint_textures.is_empty():
		for path in [CHECKPOINT_INACTIVE, CHECKPOINT_ACTIVE]:
			if not ResourceLoader.exists(path):
				_checkpoint_textures.clear()
				break
			_checkpoint_textures.append(load(path) as Texture2D)
	for cell in state.checkpoints:
		var sprite := Sprite2D.new()
		if _checkpoint_textures.is_empty():
			sprite.texture = PlaceholderArt.object_texture(SimTypes.Kind.DIAMOND)
		else:
			sprite.texture = _checkpoint_textures[0]
		sprite.scale = Vector2.ONE * Consts.TILE / float(sprite.texture.get_width())
		sprite.position = (Vector2(cell) + Vector2(0.5, 0.5)) * Consts.TILE
		_effects.add_child(sprite)
		_checkpoint_sprites.append(sprite)


func _sync_checkpoints(state: SimState) -> void:
	if _checkpoint_textures.is_empty():
		return
	for i in _checkpoint_sprites.size():
		_checkpoint_sprites[i].texture = _checkpoint_textures[1 if i == state.checkpoint else 0]


## "active" / "inactive" on the checkpoint at cell ("" if there is none), for tests.
func checkpoint_frame_name(cell: Vector2i) -> String:
	if _last_state == null or _checkpoint_textures.is_empty():
		return ""
	var i := _last_state.checkpoints.find(cell)
	if i < 0 or i >= _checkpoint_sprites.size():
		return ""
	return "active" if _checkpoint_sprites[i].texture == _checkpoint_textures[1] else "inactive"


## One-off: the checkpoint the hero just reached lights up with a bright pulse.
func show_checkpoint_reached(cell: Vector2i) -> void:
	if _last_state == null:
		return
	var i := _last_state.checkpoints.find(cell)
	if i < 0 or i >= _checkpoint_sprites.size():
		return
	var glow := Sprite2D.new()
	glow.texture = _checkpoint_sprites[i].texture if _checkpoint_textures.is_empty() else _checkpoint_textures[1]
	glow.scale = _checkpoint_sprites[i].scale
	glow.position = _checkpoint_sprites[i].position
	var additive := CanvasItemMaterial.new()
	additive.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	glow.material = additive
	_overlay.add_child(glow)
	var tween := glow.create_tween().set_parallel()
	tween.tween_property(glow, "scale", glow.scale * 1.6, CHECKPOINT_PULSE_TIME).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	tween.tween_property(glow, "modulate:a", 0.0, CHECKPOINT_PULSE_TIME).set_ease(Tween.EASE_IN)
	tween.chain().tween_callback(glow.queue_free)


## One-off: the cracked walls of a found secret passage crumble away (secret_found).
func show_secret_reveal(cells: Array) -> void:
	if _art == null or _art.secret_wall == null:
		return
	for c: Vector2i in cells:
		var sprite := Sprite2D.new()
		sprite.texture = _art.secret_wall
		sprite.scale = Vector2.ONE * ThemeArt.ART_SCALE
		sprite.position = (Vector2(c) + Vector2(0.5, 0.5)) * Consts.TILE
		_effects.add_child(sprite)
		var tween := sprite.create_tween().set_parallel()
		tween.tween_property(sprite, "modulate:a", 0.0, REVEAL_TIME)
		tween.tween_property(sprite, "scale", sprite.scale * 1.15, REVEAL_TIME)
		tween.chain().tween_callback(sprite.queue_free)


## Key diamond out of the main chest (guide section 5): the hero lifts it over his head
## (show_chest_reward), then it flies to the HUD key slot at `hud` (level pixels).
func show_key_reward(cell: Vector2i, hud: Vector2) -> void:
	if _art == null:
		return
	var tex: Texture2D = _art.key_frames[0] if not _art.key_frames.is_empty() else PlaceholderArt.object_texture(SimTypes.Kind.BIG_DIAMOND)
	var base := ThemeArt.ART_SCALE if not _art.key_frames.is_empty() else 0.5
	show_chest_reward(cell, [tex], base * LIFT_ITEM_SCALE, Color(0.7, 0.9, 1.0), hud, _art.key_frames)


## Fragments out of a gold chest (guide section 5): the hero lifts them over his head as a small
## fan (show_chest_reward), then they fly one after another to the HUD counter at `hud`.
func show_fragment_burst(cell: Vector2i, count: int, hud: Vector2) -> void:
	if _art == null:
		return
	var textures: Array[Texture2D] = []
	for i in count:
		var tex := _art.fragment_frame(i * 3, 0.0, 0.0)
		textures.append(tex if tex != null else _art.diamond_frames[0])
	show_chest_reward(cell, textures, ThemeArt.ART_SCALE * LIFT_ITEM_SCALE * 0.9, Color(0.85, 0.6, 1.0), hud)


## A heart out of a heart chest: lifted like the other rewards, then it flies to the HUD heart at `hud`.
func show_heart_reward(cell: Vector2i, hud: Vector2) -> void:
	if _art == null:
		return
	var tex: Texture2D = load(HUD_HEART) if ResourceLoader.exists(HUD_HEART) else _art.heart
	var tex_scale := Consts.TILE * 0.75 / tex.get_width()
	show_chest_reward(cell, [tex], tex_scale, Color(1.0, 0.45, 0.5), hud)


## Seconds a chest reward keeps the hero busy (lift, hold, flight); the controller locks input.
func chest_reward_time() -> float:
	return _lift_up_time() + LIFT_HOLD_TIME + REWARD_FLY_TIME


## "Item get": the hero (standing on the open chest) plays "lift"; the reward comes out of the
## chest and rests in his hands as they rise, frame by frame (like the boulder on a crushed hero),
## flashes when the arms are up, is shown for LIFT_HOLD_TIME, then flies to `hud`.
## `shine`: optional frames cycled on a single reward (the key diamond's shine).
func show_chest_reward(cell: Vector2i, textures: Array[Texture2D], tex_scale: float, color: Color, hud: Vector2, shine: Array[Texture2D] = []) -> void:
	_end_lift(false)
	var chest := (Vector2(cell) + Vector2(0.5, 0.5)) * Consts.TILE
	var glow := Sprite2D.new()
	glow.texture = _art.glow
	glow.position = chest
	glow.scale = Vector2.ONE * 0.2
	glow.modulate = Color(color, 0.0)
	_overlay.add_child(glow)
	var rays := Sprite2D.new()   # a second, wider glow that turns slowly behind the reward
	rays.texture = _art.glow
	rays.position = chest
	rays.scale = Vector2(1.2, 0.28)
	rays.modulate = Color(color, 0.0)
	_overlay.add_child(rays)
	var items: Array[Sprite2D] = []
	for tex in textures:
		var item := Sprite2D.new()
		item.texture = tex
		item.position = chest
		item.scale = Vector2.ONE * tex_scale * 0.3
		_overlay.add_child(item)
		items.append(item)
	_lift = { "start": _now(), "chest": chest, "items": items, "scale": tex_scale, "glow": glow,
		"rays": rays, "color": color, "hud": hud, "shine": shine, "up": _lift_up_time(), "flashed": false }
	if _hero.sprite_frames != null and _hero.sprite_frames.has_animation(&"lift"):
		_hero.play(&"lift")
		_hero.frame = 0
	_sparkles(chest + Vector2(0, -Consts.TILE * 0.3), color)


func _lifting() -> bool:
	return not _lift.is_empty()


func _now() -> float:
	return Time.get_ticks_msec() / 1000.0


## Time until the arms are fully up: every lift frame but the last.
func _lift_up_time() -> float:
	var frames := _hero.sprite_frames
	if frames == null or not frames.has_animation(&"lift"):
		return LIFT_RISE_TIME
	var total := 0.0
	for i in frames.get_frame_count(&"lift") - 1:
		total += frames.get_frame_duration(&"lift", i)
	return total / frames.get_animation_speed(&"lift")


## Keeps the lifted reward in the hero's hands (called every frame from draw()).
func _update_lift() -> void:
	if _lift.is_empty():
		return
	var t := _now() - float(_lift["start"])
	var up: float = _lift["up"]
	var items: Array[Sprite2D] = _lift["items"]
	var base: float = _lift["scale"]
	# top of the hero's picture this frame = where his hands are once they are raised
	var frame := _hero.sprite_frames.get_frame_texture(_hero.animation, _hero.frame) if _hero.sprite_frames != null else null
	var hands := _hero.position.y - Consts.TILE * 0.5
	if frame != null:
		var origin := -frame.get_size() * 0.5 if _hero.centered else Vector2.ZERO
		hands = _hero.position.y + (_hero.offset.y + origin.y + _used_rect(frame).position.y) * _hero.scale.y
	# out of the chest while he crouches, into his hands exactly when the arms are up
	var rise := clampf(t / up, 0.0, 1.0)
	rise = rise * rise * (3.0 - 2.0 * rise)
	var pop := 1.0 + 0.3 * exp(-maxf(t - up, 0.0) * 9.0) * (1.0 if t >= up else 0.0)
	var bob := sin(maxf(t - up, 0.0) * 6.0) * 1.5 if t >= up else 0.0
	var n := items.size()
	var centre := Vector2.ZERO
	for i in n:
		var item := items[i]
		var off := i - (n - 1) * 0.5
		var size := item.texture.get_size().y * base if item.texture != null else Consts.TILE * 0.5
		var rest := Vector2(_hero.position.x + off * Consts.TILE * 0.42,
			hands - size * 0.42 + LIFT_GRIP_PX + absf(off) * Consts.TILE * 0.12 + bob)
		item.position = (_lift["chest"] as Vector2).lerp(rest, rise)
		item.scale = Vector2.ONE * base * lerpf(0.3, 1.0, rise) * pop
		item.rotation = off * 0.18 * rise
		centre += item.position / n
	var shine: Array[Texture2D] = _lift["shine"]
	if n == 1 and shine.size() > 1 and t >= up:
		items[0].texture = shine[int((t - up) / 0.09) % shine.size()]
	var glow: Sprite2D = _lift["glow"]
	var rays: Sprite2D = _lift["rays"]
	var color: Color = _lift["color"]
	glow.position = centre
	rays.position = centre
	glow.modulate = Color(color, clampf(t / up, 0.0, 1.0) * (0.85 + 0.15 * sin(t * 10.0)))
	glow.scale = Vector2.ONE * lerpf(0.25, 0.75, rise) * pop
	rays.modulate = Color(color, 0.55 * clampf((t - up) / 0.2, 0.0, 1.0))
	rays.rotation = t * 1.4
	if t >= up and not _lift["flashed"]:
		_lift["flashed"] = true
		_sparkles(centre, color)
		_sparkles(centre, Color.WHITE)
		_hero.modulate = Color(1.6, 1.6, 1.6)
	if t >= up + LIFT_HOLD_TIME:
		_end_lift(true)


## Ends the lift: the rewards fly to the HUD (`fly`) or are dropped (room reloaded / next chest).
func _end_lift(fly: bool) -> void:
	if _lift.is_empty():
		return
	var items: Array[Sprite2D] = _lift["items"]
	for fx: Sprite2D in [_lift["glow"], _lift["rays"]]:
		if is_instance_valid(fx):
			var g := fx.create_tween()
			g.tween_property(fx, "modulate:a", 0.0, 0.2)
			g.tween_callback(fx.queue_free)
	for i in items.size():
		var item := items[i]
		if not is_instance_valid(item):
			continue
		if not fly:
			item.queue_free()
			continue
		var tween := item.create_tween()
		tween.tween_interval(i * 0.08)
		_fly_to_hud(item, _lift["hud"], tween)
	_lift = {}


## Appends "fly to `hud`, shrink, fade, free" to `tween` for `sprite`.
func _fly_to_hud(sprite: Sprite2D, hud: Vector2, tween: Tween) -> void:
	tween.tween_property(sprite, "position", hud, REWARD_FLY_TIME).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.parallel().tween_property(sprite, "scale", sprite.scale * 0.5, REWARD_FLY_TIME)
	tween.tween_property(sprite, "modulate:a", 0.0, 0.08)
	tween.tween_callback(sprite.queue_free)


## Short sparkle burst (0.2 s) of small light squares.
func _sparkles(at: Vector2, color: Color) -> void:
	var p := CPUParticles2D.new()
	p.position = at
	p.one_shot = true
	p.emitting = true
	p.amount = 16
	p.lifetime = 0.45
	p.explosiveness = 1.0
	p.spread = 180.0
	p.initial_velocity_min = 40.0
	p.initial_velocity_max = 110.0
	p.gravity = Vector2(0, 60)
	p.scale_amount_min = 2.0
	p.scale_amount_max = 3.5
	p.color = color
	_overlay.add_child(p)
	get_tree().create_timer(1.0).timeout.connect(p.queue_free)


## Dust puff (door, bite, slam).
func _dust(at: Vector2, amount: int = 14) -> void:
	var p := CPUParticles2D.new()
	p.position = at
	p.one_shot = true
	p.emitting = true
	p.amount = amount
	p.lifetime = 0.6
	p.explosiveness = 0.9
	p.direction = Vector2.UP
	p.spread = 70.0
	p.initial_velocity_min = 20.0
	p.initial_velocity_max = 60.0
	p.gravity = Vector2(0, 40)
	p.scale_amount_min = 2.0
	p.scale_amount_max = 4.0
	p.color = Color(0.55, 0.48, 0.38, 0.8)
	_effects.add_child(p)
	get_tree().create_timer(1.2).timeout.connect(p.queue_free)


## The stone door slides up into the ceiling (door_opened).
func show_door_open(cell: Vector2i) -> void:
	if _art == null or _art.door_slab == null:
		return
	var slab := Sprite2D.new()
	slab.texture = _art.door_slab
	slab.scale = Vector2.ONE * ThemeArt.ART_SCALE
	slab.position = (Vector2(cell) + Vector2(0.5, 0.5)) * Consts.TILE
	_effects.add_child(slab)
	var tween := slab.create_tween().set_parallel()
	tween.tween_property(slab, "position:y", slab.position.y - Consts.TILE * 0.9, 0.5).set_trans(Tween.TRANS_SINE)
	tween.tween_property(slab, "modulate:a", 0.0, 0.5).set_delay(0.2)
	tween.chain().tween_callback(slab.queue_free)
	_dust(slab.position + Vector2(0, Consts.TILE * 0.5))


## The stone door drops back with a thud (door_slammed).
func show_door_slam(cell: Vector2i) -> void:
	var at := (Vector2(cell) + Vector2(0.5, 0.5)) * Consts.TILE
	if _art != null and _art.door_slab != null:
		var slab := Sprite2D.new()
		slab.texture = _art.door_slab
		slab.scale = Vector2.ONE * ThemeArt.ART_SCALE
		slab.position = at - Vector2(0, Consts.TILE)
		_effects.add_child(slab)
		var tween := slab.create_tween()
		tween.tween_property(slab, "position", at, 0.12).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tween.tween_callback(slab.queue_free)
	_dust(at + Vector2(0, Consts.TILE * 0.5), 24)


func show_splash(cell: Vector2i) -> void:
	_water.splash(cell)


func start_water_leaks() -> void:
	if _last_state != null:
		_water.start_leaks(_last_state)


func show_friend_heart() -> void:
	_friend.show_heart()


## Short text over the exit gate (or the first exit cell) for `time` seconds.
func show_gate_hint(text: String, time: float) -> void:
	var at: Vector2
	if gate_center() != null:
		at = gate_center()
	elif _last_state != null:
		for i in _last_state.floors.size():
			if _last_state.floors[i] == SimTypes.Floor.EXIT:
				at = (Vector2(_last_state.cell_at(i)) + Vector2(0.5, 0.0)) * Consts.TILE
				break
	if _gate_hint != null:
		_gate_hint.queue_free()
	_gate_hint = _make_label(text, 18)
	_gate_hint.position = at + Vector2(-_gate_hint.size.x * 0.5, Consts.TILE * 0.2)
	_overlay.add_child(_gate_hint)
	var tween := _gate_hint.create_tween()
	_gate_hint.modulate.a = 0.0
	tween.tween_property(_gate_hint, "modulate:a", 1.0, 0.15)
	tween.tween_interval(time - 0.4)
	tween.tween_property(_gate_hint, "modulate:a", 0.0, 0.25)
	tween.tween_callback(_gate_hint.queue_free)


## Big text over the hero (e.g. "Try again"), placeholder until Developer B's screen.
func show_banner(text: String, time: float) -> void:
	var label := _make_label(text, 34)
	label.position = _hero_position - Vector2(label.size.x * 0.5, Consts.TILE * 1.8)
	_overlay.add_child(label)
	var tween := label.create_tween()
	tween.tween_interval(time)
	tween.tween_property(label, "modulate:a", 0.0, 0.3)
	tween.tween_callback(label.queue_free)


func gate_hint_text() -> String:
	return _gate_hint.text if _gate_hint != null and is_instance_valid(_gate_hint) else ""


static func _make_label(text: String, size: int) -> Label:
	var label := Label.new()
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", Color(1.0, 0.96, 0.8))
	label.add_theme_color_override("font_outline_color", Color(0.05, 0.05, 0.03))
	label.add_theme_constant_override("outline_size", 6)
	label.size = label.get_minimum_size()
	return label


## Centre of the drawn hero in Level-local pixels (the camera target).
func hero_position() -> Vector2:
	return _hero_position


func hero_node() -> AnimatedSprite2D:
	return _hero


func object_sprite_count() -> int:
	return _sprites.size()


func terrain_layer() -> TileMapLayer:
	return _terrain


func floor_layer() -> TileMapLayer:
	return _floors


func set_debug_visible(visible_on: bool) -> void:
	_debug_grid.visible = visible_on


func set_debug_view(rect: Rect2) -> void:
	_debug_grid.view_rect = rect


## Starts the visual turn of chamber `rect`: its terrain, floors and object sprites move onto a
## pivot at the chamber centre (the level background shows through behind it). The state is
## not rotated yet; call set_rotation_angle() every frame, then end_rotation().
func begin_rotation(state: SimState, rect: Rect2i) -> void:
	end_rotation()
	_rot_rect = rect
	var centre := (Vector2(rect.position) + Vector2(rect.size) * 0.5) * Consts.TILE
	_rot_pivot = Node2D.new()
	_rot_pivot.name = "ChamberPivot"
	_rot_pivot.position = centre
	add_child(_rot_pivot)
	move_child(_rot_pivot, _hero.get_index())  # above the objects, below the upright hero
	var offset := -centre
	var backing := ColorRect.new()
	backing.color = _background.color
	backing.position = Vector2(rect.position) * Consts.TILE + offset
	backing.size = Vector2(rect.size) * Consts.TILE
	_rot_pivot.add_child(backing)
	for source: TileMapLayer in [_ground, _floors, _terrain]:
		var copy := TileMapLayer.new()
		copy.tile_set = source.tile_set
		copy.scale = source.scale
		copy.y_sort_enabled = source.y_sort_enabled
		copy.position = offset
		for y in range(rect.position.y, rect.end.y):
			for x in range(rect.position.x, rect.end.x):
				var cell := Vector2i(x, y)
				if source.get_cell_source_id(cell) != -1:
					copy.set_cell(cell, source.get_cell_source_id(cell), source.get_cell_atlas_coords(cell))
					source.erase_cell(cell)
		_rot_pivot.add_child(copy)
	for obj: SimObject in state.objects.values():
		if rect.has_point(obj.cell) and _sprites.has(obj.id):
			var sprite := _sprites[obj.id]
			sprite.reparent(_rot_pivot, true)
			_rot_ids[obj.id] = true
	# The layers lost these cells: draw them again (rotated) after end_rotation().
	_drawn_terrain = PackedByteArray()
	_drawn_hidden = PackedByteArray()
	_drawn_floors = PackedByteArray()


## Angle of the turning chamber in radians (+ = clockwise).
func set_rotation_angle(angle: float) -> void:
	if _rot_pivot != null:
		_rot_pivot.rotation = angle


func is_rotating() -> bool:
	return _rot_pivot != null


## Puts the sprites back and removes the pivot. The next draw() shows the rotated state.
func end_rotation() -> void:
	if _rot_pivot == null:
		return
	for id: int in _rot_ids:
		if _sprites.has(id):
			var sprite := _sprites[id]
			sprite.reparent(_objects, false)
			sprite.rotation = 0.0
	_rot_ids.clear()
	_fill_ground(_rot_rect)
	remove_child(_rot_pivot)
	_rot_pivot.queue_free()
	_rot_pivot = null


## Top-left pixel of something sliding into `cell`: the cell changes at the start of a step,
## the drawing lags behind by the remaining part of the step.
static func slide_position(cell: Vector2i, dir: Vector2i, progress: int, alpha: float, step_ticks: int = Consts.STEP_TICKS) -> Vector2:
	var remaining := maxf(progress - alpha, 0.0) / step_ticks
	return (Vector2(cell) - Vector2(dir) * remaining) * Consts.TILE


func _sync_terrain(state: SimState) -> void:
	var full := _drawn_terrain.size() != state.terrain.size() or _drawn_hidden.size() != state.hidden.size()
	if not full and _drawn_terrain == state.terrain and _drawn_hidden == state.hidden:
		_sync_cracking(state)
		return
	for i in state.terrain.size():
		if full or _drawn_terrain[i] != state.terrain[i] or _drawn_hidden[i] != state.hidden[i]:
			var cell := state.cell_at(i)
			_draw_terrain_cell(state, cell)
			# a wall shows its grassy top only while the cell above is not a wall
			if not full and state.in_bounds(cell + SimTypes.DOWN):
				_draw_terrain_cell(state, cell + SimTypes.DOWN)
	_drawn_terrain = state.terrain.duplicate()
	_drawn_hidden = state.hidden.duplicate()
	_sync_cracking(state)


## Thin ice shows how far it is cracked (HeroRules.crack_stage, from SimState.ice_damage, which
## stays when the hero lets go); a few ice chips fall off every time a crack grows.
func _sync_cracking(state: SimState) -> void:
	if state.ice_damage == _drawn_damage:
		return
	var cells: Array = state.ice_damage.keys() + _crack_stages.keys()
	for cell: Vector2i in cells:
		var old: int = _crack_stages.get(cell, 0)
		var stage := HeroRules.crack_stage(state, cell) if state.in_bounds(cell) else 0
		if stage == old:
			continue
		if state.in_bounds(cell):
			_draw_terrain_cell(state, cell)
		if stage > old and old > 0:
			show_ice_chips(cell)
		if stage > 0:
			_crack_stages[cell] = stage
		else:
			_crack_stages.erase(cell)
	_drawn_damage = state.ice_damage.duplicate()

## Walls, secret walls and unfound secret rooms all look like rock from outside: a wall under any
## of them has no grassy top.
static func _looks_like_wall(state: SimState, cell: Vector2i) -> bool:
	if not state.in_bounds(cell):
		return false
	var terrain := state.get_terrain(cell)
	return terrain == SimTypes.Terrain.WALL or terrain == SimTypes.Terrain.SECRET or terrain == SimTypes.Terrain.SUN_DOOR \
		or terrain == SimTypes.Terrain.CRACK or terrain == SimTypes.Terrain.DOOR or state.is_hidden(cell)


func _draw_terrain_cell(state: SimState, cell: Vector2i) -> void:
	var above := cell + SimTypes.UP
	if state.is_hidden(cell):
		# an unfound secret room: plain rock
		if _looks_like_wall(state, above):
			var wall := ThemeArt.COL_WALL + ThemeArt.variant(cell.x, cell.y, ThemeArt.WALL_VARIANTS)
			_terrain.set_cell(cell, ThemeArt.SRC_SQUARE, Vector2i(wall, 0))
		else:
			_terrain.set_cell(cell, ThemeArt.SRC_TALL, Vector2i(ThemeArt.top_variant(cell.x, cell.y), 0))
		return
	if _decor_cells.has(cell):
		_terrain.erase_cell(cell)  # an altar or a statue stands here (drawn by the look)
		return
	match state.get_terrain(cell):
		SimTypes.Terrain.SUN_DOOR:
			_terrain.set_cell(cell, ThemeArt.SRC_SQUARE, Vector2i(ThemeArt.COL_SUN_DOOR, 0))
		SimTypes.Terrain.CRACK:
			_terrain.set_cell(cell, ThemeArt.SRC_SQUARE, Vector2i(ThemeArt.COL_CRACK, 0))
		SimTypes.Terrain.DOOR:
			_terrain.set_cell(cell, ThemeArt.SRC_SQUARE, Vector2i(ThemeArt.COL_DOOR, 0))
		SimTypes.Terrain.SECRET:
			if _looks_like_wall(state, above):
				_terrain.set_cell(cell, ThemeArt.SRC_SQUARE, Vector2i(ThemeArt.COL_SECRET, 0))
			else:
				_terrain.set_cell(cell, ThemeArt.SRC_TALL, Vector2i(ThemeArt.COL_SECRET_TOP, 0))
		SimTypes.Terrain.MESSAGE:
			var block_id := state.messages[state.index(cell)]
			var block_style: String = state.message_styles.get(block_id, "paper")
			_terrain.set_cell(cell, ThemeArt.SRC_SQUARE, Vector2i(ThemeArt.MESSAGE_COLUMNS.get(block_style, ThemeArt.COL_MSG_PAPER), 0))
		SimTypes.Terrain.WALL:
			var msg_id := state.messages[state.index(cell)]
			if not msg_id.is_empty():
				var style: String = state.message_styles.get(msg_id, "paper")
				_terrain.set_cell(cell, ThemeArt.SRC_SQUARE, Vector2i(ThemeArt.MESSAGE_COLUMNS.get(style, ThemeArt.COL_MSG_PAPER), 0))
			elif not _looks_like_wall(state, above):
				_terrain.set_cell(cell, ThemeArt.SRC_TALL, Vector2i(ThemeArt.top_variant(cell.x, cell.y), 0))
			else:
				_terrain.set_cell(cell, ThemeArt.SRC_SQUARE, Vector2i(_wall_column(state, cell), 0))
		SimTypes.Terrain.DIRT:
			var bush := ThemeArt.COL_BUSH + ThemeArt.variant(cell.x, cell.y, ThemeArt.BUSH_VARIANTS)
			_terrain.set_cell(cell, ThemeArt.SRC_SQUARE, Vector2i(bush, 0))
		SimTypes.Terrain.THIN_ICE:
			_terrain.set_cell(cell, ThemeArt.SRC_SQUARE, Vector2i(ThemeArt.COL_THIN_ICE, 0))
		SimTypes.Terrain.ESCAPE_ICE:
			_terrain.set_cell(cell, ThemeArt.SRC_SQUARE, Vector2i(ThemeArt.COL_ESCAPE_ICE, 0))
		SimTypes.Terrain.THIN_ICE_CRACKED:
			var stage := HeroRules.crack_stage(state, cell)
			_terrain.set_cell(cell, ThemeArt.SRC_SQUARE, Vector2i(ThemeArt.CRACK_STAGE_COLUMNS[stage - 1], 0))
		SimTypes.Terrain.ICE_HOLE:
			_terrain.set_cell(cell, ThemeArt.SRC_SQUARE, Vector2i(ThemeArt.COL_ICE_HOLE, 0))
		SimTypes.Terrain.FROZEN:
			_terrain.set_cell(cell, ThemeArt.SRC_SQUARE, Vector2i(ThemeArt.COL_FROZEN, 0))
		_:
			_terrain.erase_cell(cell)


## Wall picture of a cell: one of the plain ones; in the tomb about 10 % hieroglyph walls and, deep
## inside a wall mass (walls all round), about 6 % painted ones (README_LEVEL3 section 6).
func _wall_column(state: SimState, cell: Vector2i) -> int:
	var plain := ThemeArt.COL_WALL + ThemeArt.variant(cell.x, cell.y, ThemeArt.WALL_VARIANTS)
	if not _art.has_wall_extras:
		return plain
	var roll := posmod(cell.x * 37 + cell.y * 101 + cell.x * cell.y * 13, 100)
	if roll < 10:
		return ThemeArt.COL_WALL_GLYPH
	if roll < 16:
		for d in [Vector2i(-1, -1), Vector2i(0, -1), Vector2i(1, -1), Vector2i(-1, 0), Vector2i(1, 0), Vector2i(-1, 1), Vector2i(0, 1), Vector2i(1, 1)]:
			if not _looks_like_wall(state, cell + d):
				return plain
		return ThemeArt.COL_WALL_PAINT + roll % ThemeArt.PAINT_VARIANTS
	return plain


func _sync_floors(state: SimState) -> void:
	var full := _drawn_floors.size() != state.floors.size() or _drawn_exit_open != state.exit_open
	if not full and _drawn_floors == state.floors:
		return
	for i in state.floors.size():
		if full or _drawn_floors[i] != state.floors[i]:
			var cell := state.cell_at(i)
			if _plate_sprites.has(cell):
				_floors.erase_cell(cell)  # the plate sprite (Effects layer) shows it
				continue
			match state.floors[i]:
				SimTypes.Floor.ROT_CW:
					_floors.set_cell(cell, SOURCE_ID, Vector2i(PlaceholderArt.FloorTile.ROT_CW, 0))
				SimTypes.Floor.ROT_CCW:
					_floors.set_cell(cell, SOURCE_ID, Vector2i(PlaceholderArt.FloorTile.ROT_CCW, 0))
				SimTypes.Floor.EXIT:
					if _exit_sprites.has(cell) or (_gate != null and cell.y == 0):
						_floors.erase_cell(cell)  # the temple gate above shows this exit
					else:
						var tile := PlaceholderArt.FloorTile.EXIT_OPEN if state.exit_open else PlaceholderArt.FloorTile.EXIT_CLOSED
						_floors.set_cell(cell, SOURCE_ID, Vector2i(tile, 0))
				_:
					_floors.erase_cell(cell)
	_drawn_floors = state.floors.duplicate()
	_drawn_exit_open = state.exit_open


func _sync_objects(state: SimState, alpha: float) -> void:
	for id: int in _sprites.keys():
		if not state.objects.has(id):
			var gone := _sprites[id]
			_sprites.erase(id)
			_objects.remove_child(gone)
			gone.queue_free()
	for obj: SimObject in state.objects.values():
		if _rot_ids.has(obj.id):
			continue  # turning with the chamber pivot
		var sprite: Sprite2D = _sprites.get(obj.id)
		if sprite != null and sprite.get_meta(&"kind") != obj.kind:
			_objects.remove_child(sprite)  # same id, different object (a state swapped in by hand)
			sprite.queue_free()
			sprite = null
		if sprite == null:
			sprite = _make_object_sprite(obj)
			_objects.add_child(sprite)
			_sprites[obj.id] = sprite
		var t := Time.get_ticks_msec() / 1000.0
		var seed_offset := fposmod(obj.id * 0.618, 1.0)
		var top_left: Vector2
		if obj.kind == SimTypes.Kind.BAT:
			top_left = slide_position(obj.cell, obj.dir, obj.progress, alpha, BatRules.STEP_TICKS)
		elif obj.kind == SimTypes.Kind.ICICLE:
			top_left = slide_position(obj.cell, obj.dir, obj.progress, alpha, IcicleRules.FALL_TICKS)
			var shaking: bool = IcicleRules.is_shaking(obj) and _art.icicle_frames.size() > 1
			sprite.texture = _art.icicle_frames[int(t / ICICLE_SHAKE_SWAP) % 2 if shaking else 0]
			if shaking:
				top_left.x += sin(t * 70.0) * 1.5
		elif obj.kind == SimTypes.Kind.SNAKE or obj.kind == SimTypes.Kind.SCORPION:
			top_left = slide_position(obj.cell, obj.dir, obj.progress, alpha, SnakeRules.step_ticks(obj.kind))
			if obj.kind == SimTypes.Kind.SCORPION:
				var moving := obj.progress > 0
				sprite.texture = _art.scorpion_frame(moving, t, seed_offset)
				if moving:
					top_left.y -= absf(sin(t * ThemeArt.SCORPION_WALK_FPS * PI * 0.5)) * SCORPION_BOB_PX  # scuttles
			else:
				sprite.texture = _art.snake_frame(t, seed_offset)
			sprite.flip_h = obj.dir.x < 0  # the art faces right
			top_left += snake_offset(-1 if obj.dir.x < 0 else 1)
			var lunge := snake_strike_pose(int(obj.data.get("strike", 0)), int(obj.data.get("rest", 0)), alpha)
			top_left += Vector2(obj.dir.x * lunge.x, -lunge.y) * Consts.TILE
			sprite.modulate = Color(1.0, 1.0 - lunge.z * 0.55, 1.0 - lunge.z * 0.55)
		else:
			top_left = slide_position(obj.cell, obj.dir, obj.progress, alpha)
		match obj.kind:
			SimTypes.Kind.BIG_DIAMOND:
				top_left += BIG_DIAMOND_OFFSET
			SimTypes.Kind.DIAMOND:
				var fragment := _art.fragment_frame(obj.data.get("shape", obj.id), t, seed_offset)
				sprite.texture = fragment if fragment != null else _art.diamond_frame(t, seed_offset)
			SimTypes.Kind.BOULDER:
				# Rolls with its sideways movement (pushed, or rolling off a round object).
				sprite.rotation = top_left.x * ROLL_RADIANS_PER_PX
			SimTypes.Kind.CHEST_GOLD, SimTypes.Kind.CHEST_BLUE:
				_set_chest_texture(sprite, obj)
			SimTypes.Kind.BAT:
				sprite.texture = _art.bat_frame(t, seed_offset)
		if obj.wobble > 0:
			# Shake sideways once per tick so the player sees the roll coming.
			top_left.x += sin((obj.wobble - alpha) * PI) * WOBBLE_PX
		sprite.position = top_left + (Vector2.ONE * Consts.TILE * 0.5 if SnakeRules.is_patroller(obj.kind) else sprite_half_size(sprite))
		sprite.visible = not state.is_hidden(obj.cell)


## Strike pose of a snake: x = forward shift (tiles, negative = rearing back), y = lift (tiles),
## z = red glow 0..1. SnakeRules data: `strike` = ticks of wind-up left (0 = none), `rest` = ticks
## of rest after a bite (it starts in the bite pose and pulls back).
static func snake_strike_pose(strike: int, rest: int, alpha: float) -> Vector3:
	if rest > 0:
		var hold := rest - (SnakeRules.REST_TICKS - SnakeRules.BITE_POSE_TICKS) - alpha
		if hold <= 0.0:
			return Vector3.ZERO
		var b := clampf(hold / SnakeRules.BITE_POSE_TICKS, 0.0, 1.0)
		return Vector3(0.45 * b, 0.05 * b, b)   # bit: head in the hero's cell, then pulls back
	if strike == 0:
		return Vector3.ZERO
	var k := clampf((SnakeRules.STRIKE_TICKS - strike + alpha) / SnakeRules.STRIKE_TICKS, 0.0, 1.0)
	# rear back and up for 70 %, then snap forward
	if k < 0.7:
		var r := sin(k / 0.7 * PI * 0.5)
		return Vector3(-0.2 * r, 0.12 * r, r * 0.8)
	var f := (k - 0.7) / 0.3
	return Vector3(lerpf(-0.2, 0.45, f), lerpf(0.12, 0.05, f), 1.0)


## Shift of a (longer) snake picture so its head stays at the front of its cell; `facing` 1 = right.
static func snake_offset(facing: int) -> Vector2:
	return Vector2(-facing * Consts.TILE * (SNAKE_LENGTH.x - 1.0) * 0.35, -Consts.TILE * (SNAKE_LENGTH.y - 1.0) * 0.4)


## Chest picture: closed, the opening frame for CHEST_OPENING_TIME, then open; a hidden chest
## looks like a cracked wall. Placeholder chests until the art is there.
func _set_chest_texture(sprite: Sprite2D, obj: SimObject) -> void:
	var open := HeroRules.is_chest_open(obj)
	if HeroRules.is_chest_hidden(obj):
		sprite.texture = _art.secret_wall
		sprite.scale = Vector2.ONE * ThemeArt.ART_SCALE
		sprite.modulate = Color.WHITE
		return
	if _art.chest_frames.is_empty():
		sprite.texture = PlaceholderArt.chest_texture(obj.kind, open)
		sprite.scale = Vector2.ONE
		return
	var now := Time.get_ticks_msec() / 1000.0
	if open and not sprite.has_meta(&"opened_at"):
		sprite.set_meta(&"opened_at", now)
	elif not open and sprite.has_meta(&"opened_at"):
		sprite.remove_meta(&"opened_at")  # undo closed it again
	var frame := 0
	if open:
		frame = 1 if now - float(sprite.get_meta(&"opened_at")) < CHEST_OPENING_TIME else 2
	sprite.texture = _art.chest_frames[frame]
	sprite.scale = Vector2.ONE * ThemeArt.ART_SCALE
	sprite.modulate = MAIN_CHEST_TINT if obj.kind == SimTypes.Kind.CHEST_BLUE \
		else HEART_CHEST_TINT if HeroRules.is_heart_chest(obj) else Color.WHITE
	if HeroRules.is_heart_chest(obj):
		_heart_badge(sprite, not open, now)


## The small heart on a closed heart chest's front, beating gently (gone once it is open).
func _heart_badge(sprite: Sprite2D, show: bool, now: float) -> void:
	var badge := sprite.get_node_or_null(^"Heart") as Sprite2D
	if badge == null:
		if not show:
			return
		badge = Sprite2D.new()
		badge.name = "Heart"
		badge.texture = load(HUD_HEART) if ResourceLoader.exists(HUD_HEART) else _art.heart
		badge.position = Vector2(0, 12)   # on the lock, in the 96 px chest picture
		sprite.add_child(badge)
	badge.visible = show
	var size := Consts.TILE * 0.42 / badge.texture.get_width() / sprite.scale.x
	badge.scale = Vector2.ONE * size * (1.0 + 0.08 * sin(now * 5.0))
	badge.modulate = Color(1.0 / HEART_CHEST_TINT.r, 1.0 / HEART_CHEST_TINT.g, 1.0 / HEART_CHEST_TINT.b)   # not tinted twice


## Object sprites are centred (boulders roll around their middle): position = the top-left
## corner of the drawn picture + this.
static func sprite_half_size(sprite: Sprite2D) -> Vector2:
	return sprite.texture.get_size() * sprite.scale * 0.5


func _make_object_sprite(obj: SimObject) -> Sprite2D:
	var sprite := Sprite2D.new()
	sprite.name = "Obj%d" % obj.id
	sprite.set_meta(&"kind", obj.kind)
	var scale := 1.0
	match obj.kind:
		SimTypes.Kind.BOULDER:
			sprite.texture = _art.boulders[obj.id % _art.boulders.size()]
			scale = _art.boulder_scale
		SimTypes.Kind.DIAMOND:
			var fragment := _art.fragment_frame(obj.data.get("shape", obj.id), 0.0, 0.0)
			sprite.texture = fragment if fragment != null else _art.diamond_frames[0]
			scale = _art.fragment_scale if fragment != null else _art.diamond_scale
		SimTypes.Kind.SNAKE:
			sprite.texture = _art.snake_frames[0]
			scale = _art.snake_scale
		SimTypes.Kind.CHEST_GOLD, SimTypes.Kind.CHEST_BLUE:
			sprite.centered = true
			_set_chest_texture(sprite, obj)
			return sprite
		SimTypes.Kind.ICICLE:
			sprite.texture = _art.icicle_frames[0]
			scale = float(Consts.TILE) / sprite.texture.get_width()
		SimTypes.Kind.BAT:
			sprite.texture = _art.bat_frames[0]
			scale = float(Consts.TILE) / sprite.texture.get_width()
		SimTypes.Kind.CACTUS, SimTypes.Kind.SCORPION:
			var frames := _art.cactus_frames if obj.kind == SimTypes.Kind.CACTUS else _art.scorpion_frames
			if frames.is_empty():
				sprite.texture = PlaceholderArt.object_texture(SimTypes.Kind.SNAKE)
			else:
				sprite.texture = frames[obj.id % frames.size()]
				scale = float(Consts.TILE) / sprite.texture.get_width()
		_:
			sprite.texture = PlaceholderArt.object_texture(obj.kind)
	sprite.scale = Vector2.ONE * scale
	if obj.kind == SimTypes.Kind.SNAKE:
		sprite.scale = SNAKE_LENGTH * scale
	sprite.centered = true
	return sprite


func _sync_hero(state: SimState, alpha: float) -> void:
	var hero := state.hero
	_hero_position = slide_position(hero.cell, hero.dir, hero.progress, alpha) + Vector2.ONE * Consts.TILE * 0.5
	if _rot_pivot != null and _rot_rect.has_point(hero.cell):
		# Carried along the arc by the turning chamber, but the sprite itself stays upright.
		_hero_position = _rot_pivot.position + (_hero_position - _rot_pivot.position).rotated(_rot_pivot.rotation)
	var t := Time.get_ticks_msec() / 1000.0
	var danger := hold_danger(hero)
	# The camera follows _hero_position; lean and shake only move the sprite.
	var offset := push_lean(hero)
	offset.x += _push_touch_offset(state)
	if danger > 0.0 and not state.hero_dead:
		offset.x += sin(t * HOLD_SHAKE_HZ * TAU) * HOLD_SHAKE_PX * danger * danger
	_hero.position = _hero_position + offset
	_hero_shadow.position = _hero.position + Vector2(0.0, CompanionView.FEET_Y)
	_hero_shadow.visible = _hero.visible and not state.hero_dead
	if hero.facing.x != 0:
		_hero.flip_h = hero.facing.x < 0
	var crushed := state.hero_dead and state.death_cause == "crushed"
	var dying := state.hero_dead and not crushed
	if dying and _death_start < 0.0:
		_start_death(t)
	elif not dying and _death_start >= 0.0:
		_end_death()
	if dying:
		_update_death(t)
		return
	if not animation_locked:
		_play_hero(&"die" if crushed else (&"lift" if _lifting() and not state.hero_dead else hero_animation(hero)))
	# Crushed: B's die animation, untinted. Other deaths: _update_death.
	if crushed:
		_hero.modulate = Color.WHITE
	elif t < _hurt_until:
		# Bitten: blinks red and see-through while the snake rests.
		var on := fposmod(t * 10.0, 1.0) < 0.5
		_hero.modulate = Color(1.0, 0.45, 0.45, 0.55) if on else Color.WHITE
	elif danger > 0.0:
		# Pulses faster and redder as the 2 s under a boulder run out.
		var pulse := 0.5 + 0.5 * sin(t * TAU * lerpf(2.0, 8.0, danger))
		_hero.modulate = Color.WHITE.lerp(DEAD_TINT, danger * pulse)
	else:
		_hero.modulate = Color.WHITE


## Standard death, timed to fit Consts.DEATH_FX_TIME: a white hit flash and a small hop, then he
## topples over backwards, goes dark and fades while his ghost floats up out of him.
const DEATH_HOP_PX := 10.0
const DEATH_HOP_TIME := 0.18
const DEATH_FALL_TIME := 0.32
const DEATH_FADE_FROM := 0.65
const DEATH_GHOST_FROM := 0.45
const DEATH_GHOST_RISE := 1.1   # tiles
const DEATH_GHOST_COLOR := Color(0.55, 0.8, 1.0)   # added on top (glowing pale blue)

func _start_death(t: float) -> void:
	_death_start = t
	_hero.pause()   # the pose he had when he was hit
	_ghost = Sprite2D.new()
	_ghost.texture = _hero.sprite_frames.get_frame_texture(_hero.animation, _hero.frame) if _hero.sprite_frames != null else null
	_ghost.flip_h = _hero.flip_h
	_ghost.scale = _hero.scale
	_ghost.offset = _hero.offset
	var glow := CanvasItemMaterial.new()
	glow.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD   # a glowing spirit, not a second hero
	_ghost.material = glow
	_ghost.modulate = Color(DEATH_GHOST_COLOR, 0.0)
	_ghost.position = _hero_position
	_effects.add_child(_ghost)


func _end_death() -> void:
	_death_start = -1.0
	if _hero != null:
		_hero.rotation = 0.0
		_hero.modulate = Color.WHITE
		if not _hero.is_playing():
			_hero.play()
	if _ghost != null and is_instance_valid(_ghost):
		_ghost.queue_free()
	_ghost = null


func _update_death(t: float) -> void:
	var e := t - _death_start
	var total := Consts.DEATH_FX_TIME
	# hop up, then fall back to the floor while tipping over (away from where he faces)
	var hop := sin(clampf(e / DEATH_HOP_TIME, 0.0, 1.0) * PI) * DEATH_HOP_PX if e < DEATH_HOP_TIME else 0.0
	var fall := clampf((e - DEATH_HOP_TIME * 0.5) / DEATH_FALL_TIME, 0.0, 1.0)
	fall = 1.0 - pow(1.0 - fall, 3.0)   # fast at first, settles softly
	var away := 1.0 if _hero.flip_h else -1.0
	_hero.rotation = away * fall * PI * 0.5
	# lying down his picture is centred lower: keep him on the floor of his cell
	_hero.position = _hero_position + Vector2(away * fall * Consts.TILE * 0.12, fall * Consts.TILE * 0.22 - hop)
	# white flash, then red, then dark and fading out
	var col: Color
	if e < 0.08:
		col = Color(3, 3, 3)
	elif e < DEATH_FADE_FROM * total:
		col = Color.WHITE.lerp(DEAD_TINT, clampf((e - 0.08) / 0.2, 0.0, 1.0))
	else:
		var k := clampf((e - DEATH_FADE_FROM * total) / ((1.0 - DEATH_FADE_FROM) * total), 0.0, 1.0)
		col = DEAD_TINT.lerp(Color(0.25, 0.1, 0.1), k)
		col.a = 1.0 - k
	_hero.modulate = col
	if _ghost == null or not is_instance_valid(_ghost):
		return
	var g := clampf((e - DEATH_GHOST_FROM * total) / ((1.0 - DEATH_GHOST_FROM) * total), 0.0, 1.0)
	_ghost.visible = g > 0.0
	_ghost.position = _hero_position + Vector2(sin(g * TAU * 1.5) * Consts.TILE * 0.1, -g * DEATH_GHOST_RISE * Consts.TILE)
	_ghost.modulate = Color(DEATH_GHOST_COLOR, 0.8 * sin(g * PI))
	_ghost.scale = _hero.scale * (1.0 + g * 0.15)


## The boulder over a hero who holds it up (or is being crushed by it) rests on his picture: its
## visible bottom on the hero's visible top, so it sits in his raised hands, shakes with him and
## sinks with him frame by frame while the die animation squashes him. Drawing only: in the sim
## the boulder stays in the cell above.
func _rest_on_hero(state: SimState) -> void:
	var hero := state.hero
	var crushed := state.hero_dead and state.death_cause == "crushed"
	if hero.hold_ticks <= 0 and not crushed:
		return
	var obj := state.object_at(hero.cell + Vector2i.UP)
	if obj == null or obj.kind == SimTypes.Kind.SNAKE or not _sprites.has(obj.id):
		return
	var stone := _sprites[obj.id]
	var frame := _hero.sprite_frames.get_frame_texture(_hero.animation, _hero.frame) if _hero.sprite_frames != null else null
	if frame == null or stone.texture == null:
		return
	var hero_origin := -frame.get_size() * 0.5 if _hero.centered else Vector2.ZERO
	var hero_top := _hero.position.y + (_hero.offset.y + hero_origin.y + _used_rect(frame).position.y) * _hero.scale.y
	var stone_bottom := (-stone.texture.get_size().y * 0.5 + _used_rect(stone.texture).end.y) * stone.scale.y
	stone.position.y = maxf(stone.position.y, hero_top - stone_bottom + GRIP_PX)  # only ever lower
	stone.position.x += _hero.position.x - _hero_position.x  # the hold shake


## Visible rows of a picture (x spans the whole width), in texture units: a 96 px image shown as a
## 48 px texture gives half the pixel numbers.
func _used_rect(texture: Texture2D) -> Rect2:
	if not _used_rects.has(texture):
		var image := texture.get_image()
		if image == null or image.is_empty():
			_used_rects[texture] = Rect2(Vector2.ZERO, texture.get_size())
		else:
			# Rows with clearly visible pixels only: faint shadow / anti-alias pixels do not count.
			if image.is_compressed():
				image = image.duplicate()
				image.decompress()
			var top := image.get_height()
			var bottom := 0
			for y in image.get_height():
				for x in image.get_width():
					if image.get_pixel(x, y).a > VISIBLE_ALPHA:
						top = mini(top, y)
						bottom = y + 1
						break
			var k := texture.get_size() / Vector2(image.get_size())
			_used_rects[texture] = Rect2(0.0, top * k.y, texture.get_size().x, maxf(bottom - top, 0) * k.y)
	return _used_rects[texture]


## While the push pose shows: how far (px) the hero's picture moves sideways so the front of his push
## frames meets the visible edge of the boulder he pushes. The boulder pictures differ per room (the
## jungle and ice ones have a wide transparent margin), so without this he pushed thin air in some.
func _push_touch_offset(state: SimState) -> float:
	var hero := state.hero
	var face := hero.facing.x
	if face == 0 or state.hero_dead or hero_animation(hero) != &"push" or _hero.sprite_frames == null:
		return 0.0
	var boulder := state.object_at(hero.cell + Vector2i(face, 0))
	if boulder == null or boulder.kind != SimTypes.Kind.BOULDER or not _sprites.has(boulder.id):
		return 0.0
	var sprite: Sprite2D = _sprites[boulder.id]
	var cols := _visible_columns(sprite.texture)
	var half := (cols.y - cols.x) * 0.5 * absf(sprite.scale.x)   # round: the same however it has turned
	var edge := sprite.position.x - face * half
	var front := _push_front() * absf(_hero.scale.x)
	var hands := _hero_position.x + face * front
	var overlap: float = PUSH_TOUCH_OVERLAP_THEME.get(_art.theme if _art != null else "", PUSH_TOUCH_OVERLAP)
	return clampf(edge - hands + face * overlap, -PUSH_TOUCH_MAX, PUSH_TOUCH_MAX)


## The push frames' front edge (px right of the picture's centre, the art faces right): the furthest
## of all frames, so the hero does not jitter as the frames change.
func _push_front() -> float:
	var frames := _hero.sprite_frames
	if _push_fronts.has(frames):
		return _push_fronts[frames]
	var front := 0.0
	if frames.has_animation(&"push"):
		for i in frames.get_frame_count(&"push"):
			var tex := frames.get_frame_texture(&"push", i)
			if tex != null:
				front = maxf(front, _visible_columns(tex).y - tex.get_width() * 0.5)
	_push_fronts[frames] = front
	return front


## First and last+1 column with clearly visible pixels (texture px).
func _visible_columns(texture: Texture2D) -> Vector2:
	if _columns.has(texture):
		return _columns[texture]
	var cols := Vector2(0, texture.get_width())
	var image := texture.get_image()
	if image != null and not image.is_empty():
		if image.is_compressed():
			image = image.duplicate()
			image.decompress()
		var left := image.get_width()
		var right := 0
		for y in image.get_height():
			for x in image.get_width():
				if image.get_pixel(x, y).a > VISIBLE_ALPHA:
					left = mini(left, x)
					right = maxi(right, x + 1)
		var k := texture.get_width() / float(image.get_width())
		if right > left:
			cols = Vector2(left * k, right * k)
	_columns[texture] = cols
	return cols


## 0 = safe .. 1 = about to be crushed by the boulder the hero is holding up.
static func hold_danger(hero: SimHero) -> float:
	return clampf(float(hero.hold_ticks) / Consts.HOLD_TICKS, 0.0, 1.0)


## Room 3's side caves: dark from outside; inside, the head lamp lights the way he faces.
func _sync_cave(state: SimState) -> void:
	var now := Time.get_ticks_msec()
	var delta := minf((now - _cave_msec) / 1000.0, 0.1)
	_cave_msec = now
	var inside := _cave_dark != null and is_instance_valid(_cave_dark) and _cave_dark.contains(_hero_position) 		and not state.hero_dead
	var facing := Vector2(state.hero.facing)
	if facing == Vector2.ZERO:
		facing = Vector2.LEFT if _hero.flip_h else Vector2.RIGHT
	var centre := _hero.position + _hero.offset
	if _cave_dark != null and is_instance_valid(_cave_dark):
		_cave_dark.update(centre, facing, inside, delta)
	_lamp.update(centre, facing, inside, delta)


## Sprite offset toward the boulder while the push charges (grows as the charge empties).
static func push_lean(hero: SimHero) -> Vector2:
	if not hero.pushing or hero.progress > 0 or hero.push_charge >= Consts.PUSH_CHARGE_TICKS:
		return Vector2.ZERO
	var charged := 1.0 - float(hero.push_charge) / Consts.PUSH_CHARGE_TICKS
	return Vector2(hero.facing) * PUSH_LEAN_PX * charged


## Animation name for the hero state (contract 7.3 names).
static func hero_animation(hero: SimHero) -> StringName:
	if hero.pushing and (hero.progress > 0 or hero.push_charge < Consts.PUSH_CHARGE_TICKS):
		return &"push"
	if hero.progress > 0:
		return &"climb" if hero.dir.y != 0 else &"walk"
	if hero.hold_ticks > 0:
		return &"hold"
	return &"idle"


func _play_hero(anim: StringName) -> void:
	if _hero.animation != anim and _hero.sprite_frames.has_animation(anim):
		_hero.play(anim)


func _apply_skin() -> void:
	var anim := _hero.animation
	_hero.sprite_frames = Skins.get_hero_frames()
	_hero.material = Skins.get_hero_material()
	if _hero.sprite_frames.has_animation(anim):
		_hero.play(anim)
	else:
		_hero.play(&"idle")


func _on_skin_changed(_skin_id: String) -> void:
	_apply_skin()


## Tile sets of a theme; tile layers draw the 96 px art at half scale.
func _set_art(art: ThemeArt) -> void:
	if _art == art:
		return
	_art = art
	_ground.tile_set = art.ground_set
	_terrain.tile_set = art.terrain_set
	_ground.scale = Vector2.ONE * ThemeArt.ART_SCALE
	_terrain.scale = Vector2.ONE * ThemeArt.ART_SCALE


## Floor picture under every cell of `rect` (walls and bushes are drawn on top of it).
func _fill_ground(rect: Rect2i) -> void:
	for y in range(rect.position.y, rect.end.y):
		for x in range(rect.position.x, rect.end.x):
			_ground.set_cell(Vector2i(x, y), ThemeArt.SRC_SQUARE, Vector2i(ThemeArt.variant(x, y, ThemeArt.FLOOR_VARIANTS), 0))


## Temple wall across the level width and the gate centred over the exit cells in row 0.
func _build_facade(state: SimState) -> void:
	for child in _facade.get_children():
		_facade.remove_child(child)
		child.queue_free()
	_gate = null
	_top_margin = 0.0
	var exits: Array[int] = []
	for x in state.width:
		if state.get_floor(Vector2i(x, 0)) == SimTypes.Floor.EXIT:
			exits.append(x)
	if exits.is_empty() and not _exit_sprites.is_empty():
		# the exit is inside the level (room 3's altar gate): the facade's gate stands over its columns
		for cell: Vector2i in _exit_sprites:
			exits.append(cell.x)
		exits.sort()
	if not _art.has_facade() or exits.is_empty():
		return
	var height := _art.temple_wall.get_height()
	_facade.scale = Vector2.ONE * ThemeArt.ART_SCALE
	_facade.position = Vector2(0, -height * ThemeArt.ART_SCALE)
	_top_margin = height * ThemeArt.ART_SCALE
	var wall := Sprite2D.new()
	wall.name = "TempleWall"
	wall.texture = _art.temple_wall
	wall.centered = false
	wall.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	wall.region_enabled = true
	wall.region_rect = Rect2(0, 0, state.width * ThemeArt.SOURCE, height)
	_facade.add_child(wall)
	_gate = Sprite2D.new()
	_gate.name = "Gate"
	_gate.texture = _art.gate_open if state.exit_open else _art.gate_closed
	_gate.centered = false
	var exit_centre := (exits[0] + exits[-1] + 1) * 0.5 * ThemeArt.SOURCE
	_gate.position = Vector2(exit_centre - _gate.texture.get_width() * 0.5, height - _gate.texture.get_height())
	_facade.add_child(_gate)
	_gate_open_drawn = state.exit_open


## Gate picture follows the exit; it flashes when the exit opens during play (not after undo).
func _sync_gate(state: SimState) -> void:
	if _gate == null or _gate_open_drawn == state.exit_open:
		return
	_gate_open_drawn = state.exit_open
	_gate.texture = _art.gate_open if state.exit_open else _art.gate_closed
	if state.exit_open:
		_gate.modulate = GATE_FLASH
		_gate.create_tween().tween_property(_gate, "modulate", Color.WHITE, GATE_FLASH_TIME)
	else:
		_gate.modulate = Color.WHITE


static func _make_tile_set(texture: Texture2D, count: int) -> TileSet:
	var tile_set := TileSet.new()
	tile_set.tile_size = Vector2i(Consts.TILE, Consts.TILE)
	var source := TileSetAtlasSource.new()
	source.texture = texture
	source.texture_region_size = Vector2i(Consts.TILE, Consts.TILE)
	for i in count:
		source.create_tile(Vector2i(i, 0))
	tile_set.add_source(source, SOURCE_ID)
	return tile_set


# ---- room 3: sun plates, the altar gate, the tomb look, crush effects ----

func _build_sun_plates(state: SimState) -> void:
	_sun_plate_sprites.clear()   # in _floor_sprites, which rebuild() empties
	_plate_down_since.clear()
	if _art.sun_plate_frames.size() < 2:
		return
	for cell in state.sun_plates:
		var sprite := Sprite2D.new()
		sprite.texture = _art.sun_plate_frames[0]
		sprite.scale = Vector2.ONE * float(Consts.TILE) / sprite.texture.get_width()
		sprite.position = (Vector2(cell) + Vector2(0.5, 0.5)) * Consts.TILE
		_floor_sprites.add_child(sprite)
		_sun_plate_sprites[cell] = sprite


func _sync_sun_plates(state: SimState) -> void:
	var now := Time.get_ticks_msec() / 1000.0
	for cell: Vector2i in _sun_plate_sprites:
		if not state.plates_pressed.has(cell):
			_plate_down_since.erase(cell)
			_sun_plate_sprites[cell].texture = _art.sun_plate_frames[0]
			continue
		# held down: pressed, then glowing (pressed, glow_1, glow_2, glow_1, ...) from the moment it went down
		if not _plate_down_since.has(cell):
			_plate_down_since[cell] = now
		var glow := _art.sun_plate_glow
		if glow.is_empty():
			_sun_plate_sprites[cell].texture = _art.sun_plate_frames[1]
		else:
			_sun_plate_sprites[cell].texture = glow[int((now - _plate_down_since[cell]) / PLATE_GLOW_FRAME) % glow.size()]


## "pressed" / "up" on the sun plate at cell ("" without one), for tests.
func sun_plate_frame_name(cell: Vector2i) -> String:
	if not _sun_plate_sprites.has(cell):
		return ""
	return "up" if _sun_plate_sprites[cell].texture == _art.sun_plate_frames[0] else "pressed"


## Exit cells below row 0 get the theme's gate picture (room 3: the altar gate) while closed.
func _build_exit_sprites(state: SimState) -> void:
	_exit_sprites.clear()   # in _floor_sprites, which rebuild() empties
	if _art.exit_closed == null:
		return
	for i in state.floors.size():
		var cell := state.cell_at(i)
		if state.floors[i] != SimTypes.Floor.EXIT or cell.y == 0:
			continue
		var sprite := Sprite2D.new()
		sprite.texture = _art.exit_closed
		sprite.scale = Vector2.ONE * float(Consts.TILE) / sprite.texture.get_width()
		sprite.position = (Vector2(cell) + Vector2(0.5, 0.5)) * Consts.TILE
		_floor_sprites.add_child(sprite)
		_exit_sprites[cell] = sprite
	_exit_sprites_open = state.exit_open
	for sprite: Sprite2D in _exit_sprites.values():
		sprite.visible = not state.exit_open


## The gate sinks away when the exit opens during play (undo shows it again at once).
func _sync_exit_sprites(state: SimState) -> void:
	if _exit_sprites.is_empty() or _exit_sprites_open == state.exit_open:
		return
	_exit_sprites_open = state.exit_open
	for sprite: Sprite2D in _exit_sprites.values():
		if not state.exit_open:
			sprite.visible = true
			sprite.modulate = Color.WHITE
			continue
		sprite.modulate = GATE_FLASH
		var tween := sprite.create_tween()
		tween.tween_property(sprite, "modulate", Color(1, 1, 1, 0), GATE_FLASH_TIME * 1.5)
		tween.tween_callback(func() -> void: sprite.visible = false)
		_dust(sprite.position + Vector2(0, Consts.TILE * 0.4), 18)


## Whether the exit gate picture at `cell` shows (tests).
func exit_gate_shown(cell: Vector2i) -> bool:
	return _exit_sprites.has(cell) and _exit_sprites[cell].visible


## The level JSON "look" (README_LEVEL3 section 6): decorations over cells (they replace the wall
## picture there), the side caves darkened, soft sunbeams, the gold pyramid outline.
func _build_look(state: SimState) -> void:
	_cave_dark = null
	for layer: Node2D in [_look, _beams]:
		for child in layer.get_children():
			layer.remove_child(child)
			child.queue_free()
	var had_decor := not _decor_cells.is_empty()
	_decor_cells.clear()
	var t := float(Consts.TILE)
	for entry: Variant in _look_data.get("decor", []):
		if not (entry is Dictionary):
			continue
		var tex := _art.decor_texture(str(entry.get("art", "")))
		var origin := Vector2i(int(entry.get("x", 0)), int(entry.get("y", 0)))
		var size := Vector2i(int(entry.get("w", 1)), int(entry.get("h", 1)))
		for dy in size.y:
			for dx in size.x:
				_decor_cells[origin + Vector2i(dx, dy)] = true
		if tex == null:
			continue
		var sprite := Sprite2D.new()
		sprite.texture = tex
		sprite.centered = false
		sprite.flip_h = bool(entry.get("flip", false))
		sprite.position = Vector2(origin) * t
		sprite.scale = Vector2(size) * t / tex.get_size()
		_look.add_child(sprite)
	if had_decor or not _decor_cells.is_empty():
		_drawn_terrain = PackedByteArray()  # redraw: decor cells show the floor
	var outline: Array = _look_data.get("outline", [])
	var points := PackedVector2Array()
	for p: Variant in outline:
		if p is Array and (p as Array).size() == 2:
			points.append(Vector2(float(p[0]), float(p[1])) * t)
	if _look_data.has("cave_tint") and points.size() >= 2:
		# everything above the pyramid's stepped edge is the darker side caves
		var cave := Polygon2D.new()
		var poly := points.duplicate()
		poly.append(Vector2(points[-1].x, 0))
		poly.append(Vector2(points[0].x, 0))
		cave.polygon = poly
		cave.color = Color(str(_look_data["cave_tint"]))
		var mul := CanvasItemMaterial.new()
		mul.blend_mode = CanvasItemMaterial.BLEND_MODE_MUL
		cave.material = mul
		_look.add_child(cave)
		# and they are a secret: pitch dark until the hero walks in with his torch
		_cave_dark = CaveView.make_darkness(poly, state)
		_look.add_child(_cave_dark)
	for entry: Variant in _look_data.get("sunbeams", []):
		if entry is Dictionary:
			var beam := Sprite2D.new()
			beam.texture = _sunbeam_texture()
			var rect := Rect2(float(entry.get("x", 0)), float(entry.get("y", 0)), float(entry.get("w", 1)), float(entry.get("h", 1)))
			beam.position = rect.get_center() * t
			beam.scale = rect.size * t / Vector2(beam.texture.get_size()) * 1.3
			beam.modulate = SUNBEAM_COLOR
			_beams.add_child(beam)
	if points.size() >= 2:
		var scale := t / ThemeArt.SOURCE   # the guide's widths are for 96 px tiles
		for spec: Array in [[OUTLINE_DARK, 18.0], [OUTLINE_GOLD, 10.0]]:
			var line := Line2D.new()
			line.points = points
			line.width = float(spec[1]) * scale
			line.default_color = spec[0]
			line.joint_mode = Line2D.LINE_JOINT_SHARP
			_look.add_child(line)


const SUNBEAM_COLOR := Color(1.0, 0.93, 0.67, 0.27)
const OUTLINE_GOLD := Color("#ECBE5A")
const OUTLINE_DARK := Color("#3C220A")


static func _sunbeam_texture() -> Texture2D:
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 1))
	g.add_point(0.55, Color(1, 1, 1, 0.7))
	g.set_color(g.get_point_count() - 1, Color(1, 1, 1, 0))
	var tex := GradientTexture2D.new()
	tex.gradient = g
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	tex.width = 128
	tex.height = 128
	return tex


## Number of children the look drew (tests): decorations, cave tint, beams, outline lines.
func look_node_count() -> int:
	return _look.get_child_count() + _beams.get_child_count()


## The hero (or the friend snake) cut a bush / broke a snow drift / broke sand at `cell`: its break
## frames play on the floor, under objects and the hero (he walks in on frame 1), then it is empty
## floor. Themes without the frames: the tile just disappears, as before.
func show_terrain_break(cell: Vector2i) -> void:
	var frames := _art.break_frames(cell) if _art != null else ([] as Array[Texture2D])
	if frames.is_empty():
		return
	var sprite := Sprite2D.new()
	sprite.texture = frames[0]
	sprite.centered = false
	sprite.scale = Vector2.ONE * float(Consts.TILE) / sprite.texture.get_width()
	sprite.position = Vector2(cell) * Consts.TILE
	sprite.set_meta(&"break_cell", cell)
	_floor_sprites.add_child(sprite)
	var step: float = BREAK_FRAME_TIMES.get(_art.theme, BREAK_FRAME_TIME)
	var tween := sprite.create_tween()
	for f in range(1, frames.size()):
		tween.tween_interval(step)
		tween.tween_callback(sprite.set.bind(&"texture", frames[f]))
	tween.tween_interval(step)
	tween.tween_property(sprite, "modulate:a", 0.0, step)
	tween.tween_callback(sprite.queue_free)


## Undo / rewind: a bush that comes back must not have its break still playing over it.
func stop_terrain_breaks() -> void:
	for child in _floor_sprites.get_children():
		if child.has_meta(&"break_cell"):
			child.queue_free()


## Break animations playing right now (tests).
func terrain_breaks_playing() -> int:
	var n := 0
	for child in _floor_sprites.get_children():
		if child.has_meta(&"break_cell") and not child.is_queued_for_deletion():
			n += 1
	return n


func companions() -> CompanionView:
	return _companions


## A cactus or scorpion a boulder fell on: its picture squashes flat and fades in a puff of sand.
## A scorpion with its own squashed picture lies flat under the boulder a moment, then fades.
func show_crushed(cell: Vector2i, kind: SimTypes.Kind, facing_left := false) -> void:
	var frames := _art.cactus_frames if kind == SimTypes.Kind.CACTUS else _art.scorpion_frames
	var at := (Vector2(cell) + Vector2(0.5, 0.5)) * Consts.TILE
	_dust(at + Vector2(0, Consts.TILE * 0.3), 18)
	var dying := _art.scorpion_squash_frames
	if kind == SimTypes.Kind.SCORPION and (not dying.is_empty() or _art.scorpion_squashed != null):
		# its squash animation (startled, sinks, flat), else the old flat picture
		var flat := Sprite2D.new()
		flat.texture = dying[0] if not dying.is_empty() else _art.scorpion_squashed
		flat.scale = Vector2.ONE * ThemeArt.ART_SCALE  # 96 px art; the squash frames are wider
		flat.flip_h = facing_left  # the art faces right
		flat.position = at
		_floor_sprites.add_child(flat)  # under the boulder that landed on it
		var fade := flat.create_tween()
		for i in range(1, dying.size()):
			fade.tween_interval(SQUASH_FRAME)
			fade.tween_callback(flat.set.bind(&"texture", dying[i]))
		fade.tween_interval(SQUASHED_STAY)
		fade.tween_property(flat, "modulate:a", 0.0, 0.5)
		fade.tween_callback(flat.queue_free)
		return
	if kind == SimTypes.Kind.CACTUS and _art.cactus_crush.size() > 1:
		# README_CACTUS: its crush frames on the floor, the boulder falling on through it drawn on top
		var crush := Sprite2D.new()
		crush.texture = _art.cactus_crush[0]
		crush.scale = Vector2.ONE * float(Consts.TILE) / crush.texture.get_width()
		crush.position = at
		_floor_sprites.add_child(crush)
		var anim := crush.create_tween()
		for f in range(1, _art.cactus_crush.size()):
			anim.tween_interval(CACTUS_CRUSH_FRAME)
			anim.tween_callback(crush.set.bind(&"texture", _art.cactus_crush[f]))
		anim.tween_interval(CACTUS_CRUSH_FRAME)
		anim.tween_property(crush, "modulate:a", 0.0, 0.15)
		anim.tween_callback(crush.queue_free)
		return
	if frames.is_empty():
		return
	var sprite := Sprite2D.new()
	sprite.texture = frames[0]
	sprite.scale = Vector2.ONE * float(Consts.TILE) / sprite.texture.get_width()
	sprite.position = at
	_effects.add_child(sprite)
	var squash := Vector2(sprite.scale.x * 1.3, sprite.scale.y * 0.2)
	var tween := sprite.create_tween().set_parallel()
	tween.tween_property(sprite, "scale", squash, 0.15).set_ease(Tween.EASE_OUT)
	tween.tween_property(sprite, "position:y", at.y + Consts.TILE * 0.4, 0.15)
	tween.tween_property(sprite, "modulate:a", 0.0, 0.5).set_delay(0.4)
	tween.chain().tween_callback(sprite.queue_free)
