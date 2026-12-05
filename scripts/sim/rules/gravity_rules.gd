class_name GravityRules
extends RefCounted
## Falling boulders and diamonds (Plan A block 2.4 and 3.3, proposal section 2).
##
## - Scan bottom-to-top, left-to-right; every object is handled at most once per tick.
## - Constant speed: one cell per STEP_TICKS. A falling object goes on to the next cell on the
##   tick its step ends, so a long fall has no pauses.
## - Falls into a cell with no terrain, no object and no exit (the exit is solid for objects).
##   R/L floor tiles count as empty.
## - A resting object never starts falling into the hero's cell.
## - An object that is already falling and reaches the hero: a boulder crushes the hero,
##   a diamond is collected.
## - When a fall ends on something: object_landed.
## - A falling boulder that reaches a snake kills it (snake_killed) and keeps falling; an ice bat too
##   (bat_killed). A boulder above a hole in the ice drops in and fills it (hole_filled).
## - A falling boulder that lands on the 2×2 ice block shatters it (ice_broken) and keeps falling.
## - Room 3: a falling boulder crushes a cactus (cactus_crushed) or a scorpion (scorpion_killed) and
##   keeps falling. Anything resting stays on a cactus.
## - Rolling (Plan A 3.1): an object resting on a resting boulder/diamond rolls left first, then
##   right, after a short wobble. Never off walls, vines, snakes, ice or the hero.

const C := preload("res://scripts/autoload/consts.gd")


static func tick(state: SimState, events: Array[Dictionary]) -> void:
	var heavy: Array[SimObject] = []
	for obj: SimObject in state.objects.values():
		obj.moved_this_tick = false
		if is_heavy(obj.kind):
			heavy.append(obj)
	heavy.sort_custom(_bottom_up_left_to_right)
	for obj in heavy:
		if state.hero_dead:
			return
		if state.objects.has(obj.id):  # not collected earlier this tick
			_update(state, obj, events)


## Only a boulder that has really fallen onto the ice breaks it: not one pushed onto it, not a
## diamond, not one that only rolled sideways onto it.
static func breaks_ice(obj: SimObject) -> bool:
	return obj.kind == SimTypes.Kind.BOULDER and obj.fall_count > 0 and obj.dir == SimTypes.DOWN


static func is_heavy(kind: SimTypes.Kind) -> bool:
	return kind == SimTypes.Kind.BOULDER or kind == SimTypes.Kind.DIAMOND


## Whether a falling object may enter `cell` (the hero's cell is handled separately).
static func is_open(state: SimState, cell: Vector2i) -> bool:
	return state.in_bounds(cell) \
		and cell != state.hero.cell \
		and state.get_terrain(cell) == SimTypes.Terrain.NONE \
		and state.get_floor(cell) != SimTypes.Floor.EXIT \
		and state.object_id_at(cell) == -1


static func _update(state: SimState, obj: SimObject, events: Array[Dictionary]) -> void:
	if obj.progress > 0:
		obj.progress -= 1
		if obj.progress > 0:
			return
	var below := obj.cell + SimTypes.DOWN

	# On a chest or a message block the hero is safe: the object lands on that instead.
	if below == state.hero.cell and not HeroRules.stands_on_support(state):
		if obj.fall_count == 0:
			return  # resting: never starts falling into the hero
		if obj.kind == SimTypes.Kind.DIAMOND:
			HeroRules.collect_diamond(state, obj, events)
		else:
			obj.fall_count = 0
			HeroRules.kill_hero(state, "crushed", events)
		return

	var under := state.object_at(below)
	if under != null and under.kind == SimTypes.Kind.ICE and breaks_ice(obj):
		# A boulder falling onto the ice block shatters all of it and keeps falling (Plan A 5.2).
		state.remove_object(under)
		events.append({ "type": "ice_broken", "cell": under.cell })
		under = null

	if under != null and under.kind == SimTypes.Kind.SNAKE and obj.kind == SimTypes.Kind.BOULDER and obj.fall_count > 0:
		# A falling boulder kills the snake and keeps falling (Plan A 5.1).
		state.remove_object(under)
		events.append({ "type": "snake_killed", "cell": below })
	elif under != null and under.kind == SimTypes.Kind.BAT and obj.kind == SimTypes.Kind.BOULDER and obj.fall_count > 0:
		BatRules.kill(state, under, events)  # same for an ice bat (room 2)
	elif under != null and (under.kind == SimTypes.Kind.CACTUS or under.kind == SimTypes.Kind.SCORPION) \
			and obj.kind == SimTypes.Kind.BOULDER and obj.fall_count > 0:
		# room 3: a cactus or a scorpion under a falling boulder is gone, the boulder falls on
		state.remove_object(under)
		if under.kind == SimTypes.Kind.CACTUS:
			events.append({ "type": "cactus_crushed", "cell": below })
		else:
			events.append({ "type": "scorpion_killed", "cell": below, "left": under.dir.x < 0 })

	if obj.kind == SimTypes.Kind.BOULDER and state.in_bounds(below) and state.get_terrain(below) == SimTypes.Terrain.ICE_HOLE \
			and state.object_id_at(below) == -1:
		# A boulder drops into a hole in the ice and fills it: floor again, the boulder is gone.
		state.set_terrain(below, SimTypes.Terrain.NONE)
		state.remove_object(obj)
		events.append({ "type": "hole_filled", "cell": below })
		return

	if is_open(state, below):
		state.move_object(obj, below)
		obj.dir = SimTypes.DOWN
		obj.progress = C.STEP_TICKS
		obj.fall_count += 1
		obj.wobble = 0
		obj.roll_dir = 0
		obj.moved_this_tick = true
		return

	if obj.fall_count > 0:
		obj.fall_count = 0
		events.append({ "type": "object_landed", "cell": obj.cell, "kind": obj.kind })

	_update_roll(state, obj)


## Resting on a resting round object: wobble ROLL_WOBBLE_TICKS, then roll to the side (left first).
## The wobble restarts if the chosen side changes and stops if no side is free any more.
static func _update_roll(state: SimState, obj: SimObject) -> void:
	var side := roll_side(state, obj)
	if side == 0:
		obj.wobble = 0
		obj.roll_dir = 0
		return
	if obj.roll_dir != side:
		obj.roll_dir = side
		obj.wobble = SimTypes.ROLL_WOBBLE_TICKS
		return
	obj.wobble -= 1
	if obj.wobble > 0:
		return
	var dir := Vector2i(side, 0)
	state.move_object(obj, obj.cell + dir)
	obj.dir = dir
	obj.progress = C.STEP_TICKS
	obj.fall_count = 1  # moving: if the hero steps under it, it crushes like a falling object
	obj.roll_dir = 0
	obj.moved_this_tick = true


## -1 / 1 if the object can roll left / right off what it rests on, 0 if not.
## Only off a boulder or diamond that is itself at rest; the side cell and the cell diagonally
## below it must both be open (no hero in either).
static func roll_side(state: SimState, obj: SimObject) -> int:
	var support := state.object_at(obj.cell + SimTypes.DOWN)
	if support == null or not is_heavy(support.kind) or support.progress > 0:
		return 0
	for side: int in [-1, 1]:
		var side_cell := obj.cell + Vector2i(side, 0)
		if is_open(state, side_cell) and is_open(state, side_cell + SimTypes.DOWN):
			return side
	return 0


static func _bottom_up_left_to_right(a: SimObject, b: SimObject) -> bool:
	if a.cell.y != b.cell.y:
		return a.cell.y > b.cell.y
	return a.cell.x < b.cell.x
