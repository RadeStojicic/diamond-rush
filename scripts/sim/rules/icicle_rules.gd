class_name IcicleRules
extends RefCounted
## Icicles (room 2 guide). An icicle hangs in its cell without filling it (footprint 0, not in the
## grid), so the hero and bats pass under it.
##
## - Trigger: the hero is in the same column below it, at most TRIGGER_RANGE cells, and every cell
##   between them is open (no wall, snow drift, thin ice or object in between).
## - Then it shakes SHAKE_TICKS (0.5 s), then falls one cell per FALL_TICKS (twice a boulder's speed).
## - Walking into a hanging icicle (halfway into its cell) shatters it and costs one heart too.
## - Falling into the hero's cell (or the hero stepping into a falling icicle) shatters it and costs
##   him one heart, like a snake bite (hero_bitten, cause "icicle"; the last heart is a real death).
## - Falling onto a bat kills the bat (bat_killed); onto a hole fills it (hole_filled, floor again);
##   onto anything else it shatters (icicle_shattered). It never comes back (undo keeps it).
## Runs after the hero each tick, in object-id order (deterministic).
##
## Icicle state lives in SimObject fields: wait = shake ticks left, fall_count > 0 = falling,
## progress = ticks left of the current fall step, dir = DOWN while falling.

const C := preload("res://scripts/autoload/consts.gd")

const TRIGGER_RANGE := 6
const SHAKE_TICKS := 10
const FALL_TICKS := 2


static func tick(state: SimState, events: Array[Dictionary]) -> void:
	if state.hero_dead or state.completed:
		return
	var ids: Array[int] = []
	for obj: SimObject in state.objects.values():
		if obj.kind == SimTypes.Kind.ICICLE:
			ids.append(obj.id)
	ids.sort()
	for id in ids:
		if state.hero_dead:
			return
		_update(state, state.objects[id], events)


static func is_falling(icicle: SimObject) -> bool:
	return icicle.fall_count > 0


static func is_shaking(icicle: SimObject) -> bool:
	return icicle.wait > 0


## The hero is below the icicle in its column, close enough, with nothing in between.
static func should_fall(state: SimState, icicle: SimObject) -> bool:
	var hero := state.hero.cell
	var ic := icicle.cell
	if hero.x != ic.x or hero.y <= ic.y or hero.y - ic.y > TRIGGER_RANGE:
		return false
	for y in range(ic.y + 1, hero.y):
		var c := Vector2i(ic.x, y)
		if state.get_terrain(c) != SimTypes.Terrain.NONE or state.object_at(c) != null:
			return false
	return true


static func _update(state: SimState, icicle: SimObject, events: Array[Dictionary]) -> void:
	if not is_falling(icicle):
		if _hero_walks_into(state, icicle):
			_shatter(state, icicle, events)
			_hit_hero(state, events)
		elif is_shaking(icicle):
			icicle.wait -= 1
			if icicle.wait == 0:
				icicle.fall_count = 1  # starts falling now
				icicle.dir = SimTypes.DOWN
				_fall_step(state, icicle, events)
		elif should_fall(state, icicle):
			icicle.wait = SHAKE_TICKS
			events.append({ "type": "icicle_shaking", "cell": icicle.cell })
		return
	if _hits_at_own_cell(state, icicle, events):
		return
	icicle.progress -= 1
	if icicle.progress <= 0:
		_fall_step(state, icicle, events)


## The hero is at least halfway into a hanging icicle's cell (drawn touching it).
static func _hero_walks_into(state: SimState, icicle: SimObject) -> bool:
	return state.hero.cell == icicle.cell and state.hero.progress * 2 <= C.STEP_TICKS


## Something got into the falling icicle's cell (the hero stepped in, a bat flew in).
static func _hits_at_own_cell(state: SimState, icicle: SimObject, events: Array[Dictionary]) -> bool:
	if state.hero.cell == icicle.cell:
		_shatter(state, icicle, events)
		_hit_hero(state, events)
		return true
	var other := state.object_at(icicle.cell)
	if other != null and other.kind == SimTypes.Kind.BAT:
		BatRules.kill(state, other, events)
		_shatter(state, icicle, events)
		return true
	return false


## Moves one cell down, or ends the fall on what is below.
static func _fall_step(state: SimState, icicle: SimObject, events: Array[Dictionary]) -> void:
	var below := icicle.cell + SimTypes.DOWN
	if below == state.hero.cell:
		icicle.cell = below
		_shatter(state, icicle, events)
		_hit_hero(state, events)
		return
	var obj := state.object_at(below)
	if obj != null:
		if obj.kind == SimTypes.Kind.BAT:
			BatRules.kill(state, obj, events)
		_shatter(state, icicle, events)
		return
	if not state.in_bounds(below):
		_shatter(state, icicle, events)
		return
	match state.get_terrain(below):
		SimTypes.Terrain.NONE:
			if state.get_floor(below) == SimTypes.Floor.EXIT:
				_shatter(state, icicle, events)
				return
			icicle.cell = below
			icicle.progress = FALL_TICKS
			icicle.fall_count += 1
		SimTypes.Terrain.ICE_HOLE:
			state.set_terrain(below, SimTypes.Terrain.NONE)
			state.remove_object(icicle)
			events.append({ "type": "hole_filled", "cell": below })
		_:
			_shatter(state, icicle, events)


static func _hit_hero(state: SimState, events: Array[Dictionary]) -> void:
	events.append({ "type": "hero_bitten", "cell": state.hero.cell, "cause": "icicle" })


static func _shatter(state: SimState, icicle: SimObject, events: Array[Dictionary]) -> void:
	state.remove_object(icicle)
	events.append({ "type": "icicle_shattered", "cell": icicle.cell })
