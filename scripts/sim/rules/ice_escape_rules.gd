class_name IceEscapeRules
extends RefCounted
## Room 2 story (Developer guide room 2, section 5): the cracking-ice escape and the frozen old hero.
##
## Escape (room2.json "escape"):
## - Taking the red diamond arms it. It starts when the hero steps onto the escape path
##   (ice_escape_started), so he always has a head start.
## - A crack front runs along SimState.ice_path: every ice_ticks the next cell cracks
##   (THIN_ICE_CRACKED, ice_escape_cracked) and the cell cracked one beat before breaks into a
##   hole (ice_hole_opened). Holes are permanent and block the hero.
## - The hole opening under the hero: he falls in, a real death ("fall"); the death rewind
##   rewinds the front too (it lives in SimState).
## - Reaching the last chamber (ice_chamber) ends it (ice_escape_finished); the front stops.
## Frozen old hero: the first time the hero stands next to the FROZEN block: frozen_hero_found.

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
	if state.frozen_found or state.hero.progress > 0:
		return
	for d in SimTypes.DIRS:
		var c := state.hero.cell + d
		if state.in_bounds(c) and state.get_terrain(c) == SimTypes.Terrain.FROZEN:
			state.frozen_found = true
			events.append({ "type": "frozen_hero_found", "cell": c })
			return
