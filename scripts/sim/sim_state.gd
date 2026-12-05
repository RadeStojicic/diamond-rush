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
## Look of each message wall: message id -> "paper" | "sign" (set on load, never changes).
var message_styles: Dictionary[String, String] = {}
## 1 = the cell lies in a secret room that is not found yet: drawn as rock, objects in it hidden.
## Only the renderer cares; it lives here so undo and chamber rotation carry it.
var hidden: PackedByteArray = PackedByteArray()

var objects: Dictionary[int, SimObject] = {}
var hero: SimHero = SimHero.new()
## Square rotation chambers (size.x == size.y), declared in the level JSON.
var chambers: Array[Rect2i] = []

## Fragments ('*' and those inside gold chests). Names kept from the diamond days (contract 7.2).
var diamonds_total: int = 0
var diamonds_collected: int = 0
## How many fragments open the exit; 0 = all of them (diamonds_total).
var fragments_needed: int = 0
## The room has a main (blue) chest: its key diamond is needed for the exit too.
var key_required: bool = false
var has_key: bool = false
var exit_open: bool = false

## Water escape (room1.json "water"): zone, rising surface. water_row = highest flooded row
## (zone.end.y = dry); the hero drowns in the zone at or below it.
var water_zone: Rect2i = Rect2i()
var water_ticks: int = 28
var water_row: int = 0
var water_timer: int = 0
var water_running: bool = false
## Ticks until the water can hurt the hero again (WaterRules.HURT_TICKS after each hit).
var water_hurt: int = 0

## Friendly snake (room1.json "friend") and its script cells.
var friend: SimFriend = SimFriend.new()
var friend_crack: Vector2i = Vector2i(-1, -1)
var friend_door: Vector2i = Vector2i(-1, -1)
var friend_inside: Vector2i = Vector2i(-1, -1)
var friend_trigger: Vector2i = Vector2i(-1, -1)
var friend_path: Array[Vector2i] = []
var friend_reveal: Vector2i = Vector2i(-1, -1)
## Ice escape (room2.json "escape", IceEscapeRules): the escape-path cells in the order the crack
## front breaks them, the chamber that ends it, ticks per cell, and progress.
var ice_path: Array[Vector2i] = []
var ice_chamber: Rect2i = Rect2i()
var ice_ticks: int = 8
## IceEscapeRules.IDLE / ARMED (red diamond taken) / RUNNING / DONE.
var ice_escape: int = 0
## Index of the next path cell to crack; the one before it breaks into a hole on the next beat.
var ice_front: int = 0
var ice_timer: int = 0
## The hero has stood next to the frozen old hero (his messages were shown).
var frozen_found: bool = false
## The frozen old hero's cell (-1, -1 = none in this room). While he is there the exit also
## waits for the thaw (IceEscapeRules): thaw_state 0 = frozen, 1 = thawing (the controller plays
## it), 2 = thawed.
var frozen_cell := Vector2i(-1, -1)
var thaw_state: int = 0
## Thin ice the hero has pushed into: cell -> ticks of breaking done (HeroRules.ICE_BREAK_TICKS breaks it).
## Kept when he lets go, so the crack stays and he can finish it later.
var ice_damage: Dictionary = {}
## Checkpoints of the room (level JSON "checkpoints"), and the index of the one the hero touched
## last (-1 = none yet): losing the last heart starts him again there (CheckpointRules).
var checkpoints: Array[Vector2i] = []
var checkpoint: int = -1
## Room 3 sun plates ('W') and stone doors ('M', level JSON "doors"; SunDoorRules). A door is
## { cell, plates: Array[Vector2i], fragments: int } and is open while every one of its plates is
## pressed (hero, mirage or a boulder) and the hero has `fragments` fragments.
var sun_plates: Array[Vector2i] = []
var sun_doors: Array[Dictionary] = []
## Plates pressed now (cell -> true), and plates a boulder came to rest on: pressed for good.
var plates_pressed: Dictionary = {}
var plates_latched: Dictionary = {}
## Doors slammed shut for good (door index -> true): the spiked-wall room behind the hero.
var doors_slammed: Dictionary = {}
## Mirage (level JSON "mirage", MirageRules): a see-through copy of the hero that stands where he
## stood mirage_delay ticks ago. It only shows (and presses plates) inside mirage_zone.
var mirage_delay: int = 0
var mirage_zone: Rect2i = Rect2i()
var mirage_history: Array[Vector2i] = []
var mirage_cell := Vector2i(-1, -1)
## The old hero following one tile behind (-1, -1 = not in this room; FollowerRules). No collision,
## never hurt, never presses plates.
var follower := Vector2i(-1, -1)
## Spiked walls (level JSON "trap", SpikeWallRules): when the hero reaches trap_zone the door behind
## him slams and every trap_ticks both walls move one column inward, swallowing everything there.
var trap_zone: Rect2i = Rect2i()
var trap_door: int = -1
var trap_ticks: int = 50
## SpikeWallRules.IDLE / RUNNING / STOPPED, columns swallowed from each side, ticks to the next step.
var trap_state: int = 0
var trap_step: int = 0
var trap_timer: int = 0
## Ticks until a cactus can hurt the hero again (HeroRules.CACTUS_HURT_TICKS after each touch).
var cactus_hurt: int = 0
## Rotation plates outside their chamber: plate cell -> chamber index.
var plates: Dictionary[Vector2i, int] = {}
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


## Fragments that open the exit (fragments_needed, or all of them).
func needed() -> int:
	return fragments_needed if fragments_needed > 0 else diamonds_total


## The exit rule: enough fragments, and the key diamond if the room has a main chest.
func exit_ready() -> bool:
	return diamonds_collected >= needed() and (has_key or not key_required) 		and (frozen_cell.x < 0 or thaw_state == 2)


## The hero is under water.
func hero_in_water() -> bool:
	return water_zone.has_area() and water_zone.has_point(hero.cell) and hero.cell.y >= water_row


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
	copy.message_styles = message_styles  # never changes after loading: shared
	copy.hidden = hidden.duplicate()
	for id: int in objects:
		copy.objects[id] = objects[id].duplicate_object()
	copy.hero = hero.duplicate_hero()
	copy.chambers = chambers.duplicate()
	copy.diamonds_total = diamonds_total
	copy.diamonds_collected = diamonds_collected
	copy.fragments_needed = fragments_needed
	copy.key_required = key_required
	copy.has_key = has_key
	copy.water_zone = water_zone
	copy.water_ticks = water_ticks
	copy.water_row = water_row
	copy.water_timer = water_timer
	copy.water_running = water_running
	copy.water_hurt = water_hurt
	copy.friend = friend.duplicate_friend()
	copy.friend_crack = friend_crack
	copy.friend_door = friend_door
	copy.friend_inside = friend_inside
	copy.friend_trigger = friend_trigger
	copy.friend_path = friend_path  # never changes after loading: shared
	copy.friend_reveal = friend_reveal
	copy.plates = plates  # never changes after loading: shared
	copy.ice_path = ice_path  # never changes after loading: shared
	copy.ice_chamber = ice_chamber
	copy.ice_ticks = ice_ticks
	copy.ice_escape = ice_escape
	copy.ice_front = ice_front
	copy.ice_timer = ice_timer
	copy.frozen_found = frozen_found
	copy.frozen_cell = frozen_cell
	copy.thaw_state = thaw_state
	copy.ice_damage = ice_damage.duplicate()
	copy.checkpoints = checkpoints  # never changes after loading: shared
	copy.checkpoint = checkpoint
	copy.sun_plates = sun_plates  # never changes after loading: shared
	copy.sun_doors = sun_doors  # never changes after loading: shared
	copy.plates_pressed = plates_pressed.duplicate()
	copy.plates_latched = plates_latched.duplicate()
	copy.doors_slammed = doors_slammed.duplicate()
	copy.mirage_delay = mirage_delay
	copy.mirage_zone = mirage_zone
	copy.mirage_history = mirage_history.duplicate()
	copy.mirage_cell = mirage_cell
	copy.follower = follower
	copy.trap_zone = trap_zone
	copy.trap_door = trap_door
	copy.trap_ticks = trap_ticks
	copy.trap_state = trap_state
	copy.trap_step = trap_step
	copy.trap_timer = trap_timer
	copy.cactus_hurt = cactus_hurt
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
