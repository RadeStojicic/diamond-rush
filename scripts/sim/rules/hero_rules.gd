class_name HeroRules
extends RefCounted
## Hero movement: turning in place, walking, blocking, cutting vines (Plan A block 1 and 2.1).
##
## - 4 directions, no gravity. A new step starts only when the previous one is finished.
## - Standing still, a new direction first turns the hero in place (HERO_TURN_TICKS); holding walks.
## - Changing direction while walking (the step finishes this tick) is immediate, no turn.
## - Holding a key walks without a pause between cells.
## - One move pressed while busy is remembered and used next (it wins over the held key once).
## - Walls and objects block: the hero only turns to face them.
## - Vines can be entered; they disappear one tick after the hero enters (dirt_cut).

## Constants come from the script, not the Consts autoload node (the sim never touches nodes).
const C := preload("res://scripts/autoload/consts.gd")


static func tick(state: SimState, input: SimInput, events: Array[Dictionary]) -> void:
	var hero := state.hero
	_apply_pending_cut(state, events)

	if input.pressed != Vector2i.ZERO:
		hero.buffered = input.pressed

	var walking := false
	if hero.progress > 0:
		hero.progress -= 1
		if hero.progress > 0:
			return
		walking = true  # the step finished this tick; the next one may start right away

	if hero.turn_ticks > 0:
		hero.turn_ticks -= 1
		if hero.turn_ticks > 0:
			return

	var want := hero.buffered if hero.buffered != Vector2i.ZERO else input.dir
	hero.buffered = Vector2i.ZERO
	if want == Vector2i.ZERO:
		return

	if want != hero.facing:
		hero.facing = want
		events.append({ "type": "hero_turned", "dir": want })
		if not walking:
			hero.turn_ticks = SimTypes.HERO_TURN_TICKS
			return

	var to := hero.cell + want
	if can_enter(state, to):
		_start_step(state, to, want, events)


## Whether the hero may step into `cell` (M3: walls and every object block).
static func can_enter(state: SimState, cell: Vector2i) -> bool:
	if not state.in_bounds(cell):
		return false
	if state.get_terrain(cell) == SimTypes.Terrain.WALL:
		return false
	return state.object_id_at(cell) == -1


static func _start_step(state: SimState, to: Vector2i, dir: Vector2i, events: Array[Dictionary]) -> void:
	var hero := state.hero
	var from := hero.cell
	hero.cell = to
	hero.dir = dir
	hero.progress = C.STEP_TICKS
	events.append({ "type": "hero_moved", "from": from, "to": to })
	if state.get_terrain(to) == SimTypes.Terrain.DIRT:
		hero.has_pending_cut = true
		hero.pending_cut = to


static func _apply_pending_cut(state: SimState, events: Array[Dictionary]) -> void:
	var hero := state.hero
	if not hero.has_pending_cut:
		return
	hero.has_pending_cut = false
	if state.get_terrain(hero.pending_cut) == SimTypes.Terrain.DIRT:
		state.set_terrain(hero.pending_cut, SimTypes.Terrain.NONE)
		events.append({ "type": "dirt_cut", "cell": hero.pending_cut })

