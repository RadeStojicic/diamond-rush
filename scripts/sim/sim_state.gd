class_name SimState
extends RefCounted
## The whole simulation state of one level. Every per-cell layer is indexed x + y * width,
## so undo is a deep copy and chamber rotation is a remap of each layer.

var room_id: String = ""
var theme: String = SimTypes.DEFAULT_THEME
var width: int = 0
var height: int = 0

## SimTypes.Terrain per cell (walls, vines).
var terrain: PackedByteArray = PackedByteArray()
## SimTypes.Floor per cell (rotation blocks, exit).
var floors: PackedByteArray = PackedByteArray()
## Object id per cell, -1 = no object. Multi-cell objects fill every cell they cover.
var grid: PackedInt32Array = PackedInt32Array()
## Wall message id per cell, "" = none (rotates with its chamber).
var messages: PackedStringArray = PackedStringArray()
## 1 = the cell lies in a secret room that is not found yet: drawn as rock, objects in it hidden.
## Only the renderer cares; it lives here so undo and chamber rotation carry it.
var hidden: PackedByteArray = PackedByteArray()

var objects: Dictionary[int, SimObject] = {}
var hero: SimHero = SimHero.new()
## Square rotation chambers (size.x == size.y), declared in the level JSON.
var chambers: Array[Rect2i] = []

var diamonds_total: int = 0
var diamonds_collected: int = 0
var exit_open: bool = false
## The hero finished a step on the open exit (room_completed was emitted).
var completed: bool = false
## The hero died this tick; the sim is frozen until the controller rewinds.
var hero_dead: bool = false
var death_cause: String = ""
## Requested chamber rotation (RotationRules): chamber index or -1 = none.
var rot_chamber: int = -1
var rot_clockwise: bool = true
## The R/L block that requested it.
var rot_cell: Vector2i = Vector2i.ZERO
## Ticks spent waiting for the chamber to settle.
var rot_wait: int = 0
## The chamber is settled: the sim is frozen until the controller calls RotationRules.apply().
var rot_ready: bool = false
var tick: int = 0
var next_id: int = 0


## Allocates empty layers for a width × height level.
func setup(p_width: int, p_height: int) -> void:
	width = p_width
	height = p_height
	var count := width * height
	terrain = PackedByteArray()
	terrain.resize(count)
	terrain.fill(SimTypes.Terrain.NONE)
	floors = PackedByteArray()
	floors.resize(count)
	floors.fill(SimTypes.Floor.NONE)
	grid = PackedInt32Array()
	grid.resize(count)
	grid.fill(-1)
	messages = PackedStringArray()
	messages.resize(count)
	hidden = PackedByteArray()
	hidden.resize(count)
	hidden.fill(0)
	objects.clear()
	next_id = 0


func in_bounds(cell: Vector2i) -> bool:
	return cell.x >= 0 and cell.y >= 0 and cell.x < width and cell.y < height


func index(cell: Vector2i) -> int:
	return cell.x + cell.y * width


@warning_ignore("integer_division")
func cell_at(i: int) -> Vector2i:
	return Vector2i(i % width, i / width)


func get_terrain(cell: Vector2i) -> SimTypes.Terrain:
	return terrain[index(cell)] as SimTypes.Terrain


func set_terrain(cell: Vector2i, value: SimTypes.Terrain) -> void:
	terrain[index(cell)] = value


func is_hidden(cell: Vector2i) -> bool:
	return in_bounds(cell) and hidden[index(cell)] != 0


func get_floor(cell: Vector2i) -> SimTypes.Floor:
	return floors[index(cell)] as SimTypes.Floor


func set_floor(cell: Vector2i, value: SimTypes.Floor) -> void:
	floors[index(cell)] = value


## Object id at the cell, or -1 (also -1 outside the level).
func object_id_at(cell: Vector2i) -> int:
	if not in_bounds(cell):
		return -1
	return grid[index(cell)]


## Object at the cell, or null.
func object_at(cell: Vector2i) -> SimObject:
	var id := object_id_at(cell)
	if id < 0:
		return null
	return objects[id]


## Creates an object, gives it the next id and puts it in the grid. Its cells must be free.
func add_object(kind: SimTypes.Kind, cell: Vector2i, footprint: int = 1) -> SimObject:
	var obj := SimObject.new(next_id, kind, cell, footprint)
	next_id += 1
	objects[obj.id] = obj
	for c in obj.cells():
		assert(object_id_at(c) == -1, "cell %s is already occupied" % c)
		grid[index(c)] = obj.id
	return obj


func remove_object(obj: SimObject) -> void:
	for c in obj.cells():
		if grid[index(c)] == obj.id:
			grid[index(c)] = -1
	objects.erase(obj.id)


## Moves a one-cell object to a free cell (grid and obj.cell together).
func move_object(obj: SimObject, to: Vector2i) -> void:
	assert(obj.footprint == 1, "move_object only moves one-cell objects")
	assert(object_id_at(to) == -1, "cell %s is already occupied" % to)
	grid[index(obj.cell)] = -1
	grid[index(to)] = obj.id
	obj.cell = to


func count_objects(kind: SimTypes.Kind) -> int:
	var n := 0
	for obj: SimObject in objects.values():
		if obj.kind == kind:
			n += 1
	return n


## Full independent copy: layers, every SimObject and the hero (undo and rewind depend on this).
func duplicate_deep() -> SimState:
	var copy := SimState.new()
	copy.room_id = room_id
	copy.theme = theme
	copy.width = width
	copy.height = height
	copy.terrain = terrain.duplicate()
	copy.floors = floors.duplicate()
	copy.grid = grid.duplicate()
	copy.messages = messages.duplicate()
	copy.hidden = hidden.duplicate()
	for id: int in objects:
		copy.objects[id] = objects[id].duplicate_object()
	copy.hero = hero.duplicate_hero()
	copy.chambers = chambers.duplicate()
	copy.diamonds_total = diamonds_total
	copy.diamonds_collected = diamonds_collected
	copy.exit_open = exit_open
	copy.completed = completed
	copy.hero_dead = hero_dead
	copy.death_cause = death_cause
	copy.rot_chamber = rot_chamber
	copy.rot_clockwise = rot_clockwise
	copy.rot_cell = rot_cell
	copy.rot_wait = rot_wait
	copy.rot_ready = rot_ready
	copy.tick = tick
	copy.next_id = next_id
	return copy
