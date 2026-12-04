class_name RotationRules
extends RefCounted
## Rotation chambers (Plan A section 6, proposal 1.2 and 2).
##
## - The hero finishes a step onto an R (clockwise) or L (counter-clockwise) block that lies inside
##   a chamber, or onto a chamber's plate outside it (level JSON "plate"), and the block has not been used since the hero stepped onto it: a rotation is
##   requested (SimState.rot_chamber). R/L blocks outside every chamber do nothing.
## - While it is requested the hero takes no input; everything else keeps ticking until the
##   chamber is settled (see is_settled). Then the sim emits "rotation_ready" and freezes
##   (SimState.rot_ready) until the controller has played the animation and calls apply().
## - apply() turns everything inside the chamber 90° (terrain, floors, messages, objects, hero).
##   The hero stays upright (only its cell changes). Snakes keep patrolling sideways.
## - After ROT_MAX_WAIT_TICKS without settling the request is dropped (no rotation); the hero has
##   to step off the block and on again.

## 5 s at 20 Hz: something keeps moving in the chamber, give up instead of locking the player.
const ROT_MAX_WAIT_TICKS := 100


## Called when the hero has just finished a step. Returns true if a rotation was requested.
static func try_request(state: SimState) -> bool:
	var hero := state.hero
	var floor_kind := state.get_floor(hero.cell)
	if floor_kind != SimTypes.Floor.ROT_CW and floor_kind != SimTypes.Floor.ROT_CCW:
		return false
	if hero.on_rot_block_used:
		return false
	var chamber: int = state.plates.get(hero.cell, chamber_at(state, hero.cell))
	if chamber < 0:
		return false
	hero.on_rot_block_used = true
	state.rot_chamber = chamber
	state.rot_clockwise = floor_kind == SimTypes.Floor.ROT_CW
	state.rot_cell = hero.cell
	state.rot_wait = 0
	state.rot_ready = false
	return true


## Index of the chamber that contains `cell`, or -1.
static func chamber_at(state: SimState, cell: Vector2i) -> int:
	for i in state.chambers.size():
		if state.chambers[i].has_point(cell):
			return i
	return -1


## Runs at the end of every tick while a rotation is requested.
static func update(state: SimState, events: Array[Dictionary]) -> void:
	if state.rot_chamber < 0 or state.rot_ready or state.hero_dead:
		return
	if is_settled(state, state.chambers[state.rot_chamber]):
		state.rot_ready = true
		events.append({ "type": "rotation_ready", "cell": state.rot_cell, "clockwise": state.rot_clockwise })
		return
	state.rot_wait += 1
	if state.rot_wait >= ROT_MAX_WAIT_TICKS:
		cancel(state)


static func cancel(state: SimState) -> void:
	state.rot_chamber = -1
	state.rot_wait = 0
	state.rot_ready = false


## The chamber may turn: no boulder/diamond inside is sliding, wobbling or about to fall or roll,
## and nothing (snakes included) is half-way across the chamber edge. Snakes inside the chamber
## are not waited for; they are put at rest by apply().
static func is_settled(state: SimState, rect: Rect2i) -> bool:
	for obj: SimObject in state.objects.values():
		var inside := _covers(obj, obj.cell, rect)
		if obj.progress > 0 and inside != _covers(obj, obj.cell - obj.dir, rect):
			return false  # crossing the edge
		if not inside or obj.kind == SimTypes.Kind.SNAKE:
			continue
		if obj.progress > 0 or obj.wobble > 0:
			return false
		if GravityRules.is_heavy(obj.kind):
			if GravityRules.is_open(state, obj.cell + SimTypes.DOWN) or GravityRules.roll_side(state, obj) != 0:
				return false
	return true


## Turns the requested chamber by 90° and clears the request. Call only when rot_ready.
static func apply(state: SimState) -> void:
	assert(state.rot_chamber >= 0, "no rotation requested")
	rotate_chamber(state, state.chambers[state.rot_chamber], state.rot_clockwise)
	cancel(state)


## Rotates every layer, object and the hero inside the square `rect` by 90°.
## Objects must lie fully inside or fully outside the chamber (the loader checks multi-cell ones,
## is_settled() makes sure nothing is crossing the edge).
static func rotate_chamber(state: SimState, rect: Rect2i, clockwise: bool) -> void:
	var size := rect.size.x
	var terrain := state.terrain.duplicate()
	var floors := state.floors.duplicate()
	var messages := state.messages.duplicate()
	var hidden := state.hidden.duplicate()
	for y in range(rect.position.y, rect.end.y):
		for x in range(rect.position.x, rect.end.x):
			var from := Vector2i(x, y)
			var i := state.index(rotate_cell_in(from, clockwise, rect.position, size))
			var j := state.index(from)
			terrain[i] = state.terrain[j]
			floors[i] = state.floors[j]
			messages[i] = state.messages[j]
			hidden[i] = state.hidden[j]
			state.grid[j] = -1
	state.terrain = terrain
	state.floors = floors
	state.messages = messages
	state.hidden = hidden

	for obj: SimObject in state.objects.values():
		if not rect.has_point(obj.cell):
			continue
		# The new top-left of a multi-cell object is the smallest rotated cell.
		var top_left := Vector2i(1 << 30, 1 << 30)
		for c in obj.cells():
			var r := rotate_cell_in(c, clockwise, rect.position, size)
			top_left = Vector2i(mini(top_left.x, r.x), mini(top_left.y, r.y))
		obj.cell = top_left
		obj.progress = 0
		obj.wobble = 0
		obj.roll_dir = 0
		obj.fall_count = 0
		obj.moved_this_tick = false
		if obj.kind == SimTypes.Kind.SNAKE:
			var d := rotate_dir(obj.dir, clockwise)
			obj.dir = d if d.y == 0 and d != Vector2i.ZERO else SimTypes.SNAKE_START_DIR
			obj.wait = 0
		else:
			obj.dir = Vector2i.ZERO
		for c in obj.cells():
			state.grid[state.index(c)] = obj.id

	var hero := state.hero
	if rect.has_point(hero.cell):
		hero.cell = rotate_cell_in(hero.cell, clockwise, rect.position, size)
		hero.progress = 0
		hero.hold_ticks = 0
		hero.pushing = false
		hero.push_charge = SimHero.C.PUSH_CHARGE_TICKS
		hero.buffered = Vector2i.ZERO
		if hero.has_pending_cut and rect.has_point(hero.pending_cut):
			hero.pending_cut = rotate_cell_in(hero.pending_cut, clockwise, rect.position, size)


## Same formula as GridMath.rotate_cell_in (the sim cannot call autoload nodes; a test keeps them equal).
static func rotate_cell_in(c: Vector2i, clockwise: bool, origin: Vector2i, size: int) -> Vector2i:
	var l := c - origin
	var r := Vector2i(size - 1 - l.y, l.x) if clockwise else Vector2i(l.y, size - 1 - l.x)
	return r + origin


## A direction turned 90° (y down: clockwise turns RIGHT into DOWN).
static func rotate_dir(d: Vector2i, clockwise: bool) -> Vector2i:
	return Vector2i(-d.y, d.x) if clockwise else Vector2i(d.y, -d.x)


static func _covers(obj: SimObject, top_left: Vector2i, rect: Rect2i) -> bool:
	return rect.intersects(Rect2i(top_left, Vector2i(obj.footprint, obj.footprint)))
