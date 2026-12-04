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

	if below == state.hero.cell:
		if obj.fall_count == 0:
			return  # resting: never starts falling into the hero
		if obj.kind == SimTypes.Kind.DIAMOND:
			HeroRules.collect_diamond(state, obj, events)
		else:
			obj.fall_count = 0
			HeroRules.kill_hero(state, "crushed", events)
		return

	if is_open(state, below):
		state.move_object(obj, below)
		obj.dir = SimTypes.DOWN
		obj.progress = C.STEP_TICKS
		obj.fall_count += 1
		obj.moved_this_tick = true
		return

	if obj.fall_count > 0:
		obj.fall_count = 0
		events.append({ "type": "object_landed", "cell": obj.cell, "kind": obj.kind })


static func _bottom_up_left_to_right(a: SimObject, b: SimObject) -> bool:
	if a.cell.y != b.cell.y:
		return a.cell.y > b.cell.y
	return a.cell.x < b.cell.x
