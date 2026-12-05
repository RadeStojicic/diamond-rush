class_name SpikeWallRules
extends RefCounted
## Room 3 floor 4: the closing spiked walls (level JSON "trap", README_LEVEL3 section 5).
##
## - When the hero stands in trap_zone for the first time, its door (trap_door) slams shut for good
##   and the walls start: trap_started, sun_door_slammed.
## - Every trap_ticks both walls move one column inward: the left wall stands at
##   zone.position.x - 1 + step, the right one at zone.end.x - step. Every cell of the swallowed
##   columns (the zone's rows) becomes wall and whatever was there is gone (sand, boulders, cacti,
##   scorpions, fragments, the chest): trap_step { step, left, right }.
## - The hero in a swallowed column is crushed: hero_died, cause "spikes" (the controller takes one
##   heart and starts the floor again). The old hero is never crushed: he jumps to the hero's tile.
## - The walls stop when the hero has left through the gate (completed) or when they meet:
##   trap_stopped.

const IDLE := 0
const RUNNING := 1
const STOPPED := 2


static func tick(state: SimState, events: Array[Dictionary]) -> void:
	if not state.trap_zone.has_area() or state.trap_state == STOPPED:
		return
	if state.trap_state == IDLE:
		if state.hero.progress == 0 and state.trap_zone.has_point(state.hero.cell):
			_start(state, events)
		return
	if state.completed:
		_stop(state, events)
		return
	state.trap_timer -= 1
	if state.trap_timer > 0:
		return
	state.trap_step += 1
	state.trap_timer = state.trap_ticks
	var left := left_column(state)
	var right := right_column(state)
	if left > right:
		state.trap_step -= 1
		_stop(state, events)
		return
	for x in ([left] if left == right else [left, right]):
		for y in range(state.trap_zone.position.y, state.trap_zone.end.y):
			_swallow(state, Vector2i(x, y), events)
	events.append({ "type": "trap_step", "step": state.trap_step, "left": left, "right": right })


## Column the left wall's spikes stand in now (the zone's left neighbour before the first step).
static func left_column(state: SimState) -> int:
	return state.trap_zone.position.x - 1 + state.trap_step


static func right_column(state: SimState) -> int:
	return state.trap_zone.end.x - state.trap_step


## Ticks left until the next step (for the renderer's warning), 0 when the walls do not move.
static func ticks_to_step(state: SimState) -> int:
	return state.trap_timer if state.trap_state == RUNNING else 0


static func _start(state: SimState, events: Array[Dictionary]) -> void:
	state.trap_state = RUNNING
	state.trap_step = 0
	state.trap_timer = state.trap_ticks
	events.append({ "type": "trap_started", "cell": state.hero.cell })
	if state.trap_door >= 0:
		state.doors_slammed[state.trap_door] = true
		var door: Vector2i = state.sun_doors[state.trap_door]["cell"]
		if state.get_terrain(door) != SimTypes.Terrain.SUN_DOOR and state.object_at(door) == null:
			state.set_terrain(door, SimTypes.Terrain.SUN_DOOR)
			events.append({ "type": "sun_door_slammed", "cell": door })


static func _stop(state: SimState, events: Array[Dictionary]) -> void:
	state.trap_state = STOPPED
	events.append({ "type": "trap_stopped" })


static func _swallow(state: SimState, cell: Vector2i, events: Array[Dictionary]) -> void:
	var obj := state.object_at(cell)
	if obj != null:
		state.remove_object(obj)
	state.set_terrain(cell, SimTypes.Terrain.WALL)
	if state.follower == cell:
		state.follower = state.hero.cell
	if state.hero.cell == cell:
		HeroRules.kill_hero(state, "spikes", events)
