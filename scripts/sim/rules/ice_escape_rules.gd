class_name IceEscapeRules
extends RefCounted
## Room 2 story (Developer guide room 2, section 5): the cracking-ice escape and the frozen old hero.
##
## Escape (room2.json "escape"):
## - Taking the red diamond arms it. It starts when the hero steps onto the escape path
##   (ice_escape_started), so he always has a head start.
## - A crack front runs along SimState.ice_path: every ice_ticks the next cell cracks
##   (THIN_ICE_CRACKED, ice_escape_cracked) and the cell cracked one beat before breaks into a
##   hole (ice_hole_opened). Holes are permanent; walking into one is a death ("fall", HeroRules).
## - The hole opening under the hero: he falls in, a real death ("fall"); the death rewind
##   rewinds the front too (it lives in SimState).
## - Reaching the last chamber (ice_chamber) ends it (ice_escape_finished); the front stops.
## Frozen old hero: the first time the hero stands next to the FROZEN block: frozen_hero_found.
## Standing next to it with the red diamond starts the thaw once (old_hero_thaw, thaw_state 1);
## the controller plays it and calls finish_thaw(): the block is gone (he follows the hero from
## then on, drawing only) and the exit, which waits for the thaw, opens if the rest is done.

enum { IDLE, ARMED, RUNNING, DONE }


static func tick(state: SimState, events: Array[Dictionary]) -> void:
	if state.hero_dead or state.completed:
		return
	_check_frozen_hero(state, events)
	if state.ice_path.is_empty():
		return
	match state.ice_escape:
		IDLE:
			if state.has_key:
				state.ice_escape = ARMED
		ARMED:
			if state.ice_path.has(state.hero.cell):
				state.ice_escape = RUNNING
				state.ice_front = 0
				state.ice_timer = 0
				events.append({ "type": "ice_escape_started", "cell": state.hero.cell })
				_run(state, events)
		RUNNING:
			_run(state, events)


## Cells between the crack front and the hero along the path (1 = the cell right behind him is
## breaking), or -1 when the escape is not running or the hero is off the path.
static func front_gap(state: SimState) -> int:
	if state.ice_escape != RUNNING:
		return -1
	var at := state.ice_path.find(state.hero.cell)
	return at - (state.ice_front - 1) if at >= 0 else -1


static func _run(state: SimState, events: Array[Dictionary]) -> void:
	if state.ice_chamber.has_point(state.hero.cell):
		state.ice_escape = DONE
		events.append({ "type": "ice_escape_finished", "cell": state.hero.cell })
		return
	state.ice_timer -= 1
	if state.ice_timer > 0:
		return
	state.ice_timer = state.ice_ticks
	var breaking := state.ice_front - 1
	if breaking >= 0 and breaking < state.ice_path.size():
		var cell := state.ice_path[breaking]
		state.set_terrain(cell, SimTypes.Terrain.ICE_HOLE)
		events.append({ "type": "ice_hole_opened", "cell": cell })
		if state.hero.cell == cell:
			HeroRules.kill_hero(state, "fall", events)
			return
	if state.ice_front < state.ice_path.size():
		var next := state.ice_path[state.ice_front]
		state.set_terrain(next, SimTypes.Terrain.THIN_ICE_CRACKED)
		events.append({ "type": "ice_escape_cracked", "cell": next })
	state.ice_front += 1
	if state.ice_front > state.ice_path.size():
		state.ice_escape = DONE  # the whole path is gone


static func _check_frozen_hero(state: SimState, events: Array[Dictionary]) -> void:
	if state.hero.progress > 0 or state.thaw_state != 0:
		return
	for d in SimTypes.DIRS:
		var c := state.hero.cell + d
		if not state.in_bounds(c) or state.get_terrain(c) != SimTypes.Terrain.FROZEN:
			continue
		if not state.frozen_found:
			state.frozen_found = true
			events.append({ "type": "frozen_hero_found", "cell": c })
		if state.has_key:
			# the red diamond's warmth melts the ice
			state.thaw_state = 1
			events.append({ "type": "old_hero_thaw", "cell": c })
		return


## The thaw is over (the controller calls it at the end of the melting): the ice block is gone
## and the exit opens if the fragments are there too.
static func finish_thaw(state: SimState, events: Array[Dictionary]) -> void:
	if state.thaw_state == 2:
		return
	state.thaw_state = 2
	if state.frozen_cell.x >= 0 and state.get_terrain(state.frozen_cell) == SimTypes.Terrain.FROZEN:
		state.set_terrain(state.frozen_cell, SimTypes.Terrain.NONE)
	HeroRules.update_exit(state, events)
