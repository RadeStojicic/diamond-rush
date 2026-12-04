class_name LevelRenderer
extends Node2D
## Draws a SimState every frame. Static terrain and floors go to TileMapLayers (only changed
## cells are rewritten); every object gets one Sprite2D keyed by object id; the hero is an
## AnimatedSprite2D with the frames from the Skins API. Events are never needed to draw.

const SOURCE_ID := 0
const DEAD_TINT := Color(1.0, 0.3, 0.3)
const WOBBLE_PX := 3.0
const PUSH_LEAN_PX := 5.0
const HOLD_SHAKE_PX := 3.0
const HOLD_SHAKE_HZ := 12.0
## The big diamond is one cell in the sim but drawn 2x2 cells large, centred, resting on its cell.
const BIG_DIAMOND_OFFSET := Vector2(-0.5, -1.0) * Consts.TILE

@onready var _background: ColorRect = $Background
@onready var _floors: TileMapLayer = $Floors
@onready var _terrain: TileMapLayer = $Terrain
@onready var _objects: Node2D = $Objects
@onready var _hero: AnimatedSprite2D = $Hero
@onready var _debug_grid: DebugGrid = $DebugGrid

var _sprites: Dictionary[int, Sprite2D] = {}
var _drawn_terrain := PackedByteArray()
var _drawn_floors := PackedByteArray()
var _drawn_exit_open := false
var _level_size := Vector2.ZERO
var _hero_position := Vector2.ZERO
## While a chamber turns: its tiles and object sprites are moved onto this pivot (chamber centre).
var _rot_pivot: Node2D = null
var _rot_ids: Dictionary[int, bool] = {}
var _rot_rect := Rect2i()

## While true the hero animation is left alone (Developer B plays e.g. "win" with input disabled).
var animation_locked := false


func _ready() -> void:
	_terrain.tile_set = _make_tile_set(PlaceholderArt.terrain_atlas(), PlaceholderArt.TERRAIN_TILE_COUNT)
	_floors.tile_set = _make_tile_set(PlaceholderArt.floor_atlas(), PlaceholderArt.FLOOR_TILE_COUNT)
	_apply_skin()
	EventBus.skin_changed.connect(_on_skin_changed)


## Forgets everything drawn before (new level, maybe a new size) and draws `state` without sliding.
func rebuild(state: SimState) -> void:
	end_rotation()
	for sprite: Sprite2D in _sprites.values():
		_objects.remove_child(sprite)
		sprite.queue_free()
	_sprites.clear()
	_terrain.clear()
	_floors.clear()
	_drawn_terrain = PackedByteArray()
	_drawn_floors = PackedByteArray()
	_level_size = Vector2(state.width, state.height) * Consts.TILE
	_background.size = _level_size
	_debug_grid.level_cells = Vector2i(state.width, state.height)
	_hero.play(&"idle")
	draw(state, 0.0)


## `alpha` (0..1) is how far we are into the current tick, for smooth sliding.
func draw(state: SimState, alpha: float) -> void:
	if _rot_pivot == null:  # while a chamber turns its tiles live on the pivot
		_sync_terrain(state)
		_sync_floors(state)
	_sync_objects(state, alpha)
	_sync_hero(state, alpha)


func level_size() -> Vector2:
	return _level_size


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
	for source: TileMapLayer in [_floors, _terrain]:
		var copy := TileMapLayer.new()
		copy.tile_set = source.tile_set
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
	remove_child(_rot_pivot)
	_rot_pivot.queue_free()
	_rot_pivot = null


## Top-left pixel of something sliding into `cell`: the cell changes at the start of a step,
## the drawing lags behind by the remaining part of the step.
static func slide_position(cell: Vector2i, dir: Vector2i, progress: int, alpha: float, step_ticks: int = Consts.STEP_TICKS) -> Vector2:
	var remaining := maxf(progress - alpha, 0.0) / step_ticks
	return (Vector2(cell) - Vector2(dir) * remaining) * Consts.TILE


func _sync_terrain(state: SimState) -> void:
	var full := _drawn_terrain.size() != state.terrain.size()
	if not full and _drawn_terrain == state.terrain:
		return
	for i in state.terrain.size():
		if full or _drawn_terrain[i] != state.terrain[i]:
			var cell := state.cell_at(i)
			match state.terrain[i]:
				SimTypes.Terrain.WALL:
					_terrain.set_cell(cell, SOURCE_ID, Vector2i(PlaceholderArt.TerrainTile.WALL, 0))
				SimTypes.Terrain.DIRT:
					_terrain.set_cell(cell, SOURCE_ID, Vector2i(PlaceholderArt.TerrainTile.DIRT, 0))
				_:
					_terrain.erase_cell(cell)
	_drawn_terrain = state.terrain.duplicate()


func _sync_floors(state: SimState) -> void:
	var full := _drawn_floors.size() != state.floors.size() or _drawn_exit_open != state.exit_open
	if not full and _drawn_floors == state.floors:
		return
	for i in state.floors.size():
		if full or _drawn_floors[i] != state.floors[i]:
			var cell := state.cell_at(i)
			match state.floors[i]:
				SimTypes.Floor.ROT_CW:
					_floors.set_cell(cell, SOURCE_ID, Vector2i(PlaceholderArt.FloorTile.ROT_CW, 0))
				SimTypes.Floor.ROT_CCW:
					_floors.set_cell(cell, SOURCE_ID, Vector2i(PlaceholderArt.FloorTile.ROT_CCW, 0))
				SimTypes.Floor.EXIT:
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
		if sprite == null:
			sprite = Sprite2D.new()
			sprite.centered = false
			sprite.texture = PlaceholderArt.object_texture(obj.kind)
			sprite.name = "Obj%d" % obj.id
			_objects.add_child(sprite)
			_sprites[obj.id] = sprite
		if obj.kind == SimTypes.Kind.SNAKE:
			sprite.position = slide_position(obj.cell, obj.dir, obj.progress, alpha, Consts.SNAKE_STEP_TICKS)
			sprite.flip_h = obj.dir.x < 0  # placeholder art faces right
			continue
		sprite.position = slide_position(obj.cell, obj.dir, obj.progress, alpha)
		if obj.kind == SimTypes.Kind.BIG_DIAMOND:
			sprite.position += BIG_DIAMOND_OFFSET
		if obj.wobble > 0:
			# Shake sideways once per tick so the player sees the roll coming.
			sprite.position.x += sin((obj.wobble - alpha) * PI) * WOBBLE_PX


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
	if danger > 0.0 and not state.hero_dead:
		offset.x += sin(t * HOLD_SHAKE_HZ * TAU) * HOLD_SHAKE_PX * danger * danger
	_hero.position = _hero_position + offset
	if hero.facing.x != 0:
		_hero.flip_h = hero.facing.x < 0
	if not animation_locked:
		_play_hero(hero_animation(hero))
	# Placeholder death feedback until Developer B's glitch effect plays on hero_died.
	if state.hero_dead:
		_hero.modulate = DEAD_TINT
	elif danger > 0.0:
		# Pulses faster and redder as the 2 s under a boulder run out.
		var pulse := 0.5 + 0.5 * sin(t * TAU * lerpf(2.0, 8.0, danger))
		_hero.modulate = Color.WHITE.lerp(DEAD_TINT, danger * pulse)
	else:
		_hero.modulate = Color.WHITE


## 0 = safe .. 1 = about to be crushed by the boulder the hero is holding up.
static func hold_danger(hero: SimHero) -> float:
	return clampf(float(hero.hold_ticks) / Consts.HOLD_TICKS, 0.0, 1.0)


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
