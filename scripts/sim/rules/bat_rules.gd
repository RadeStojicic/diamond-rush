class_name BatRules
extends RefCounted
## Ice bats (room 2). The snake's patrol, turned upright:
##
## - Fly up and down, one cell per STEP_TICKS, starting downwards. No gravity.
## - Fly over thin ice, holes and the escape path; turn (after standing for one step) at anything
##   else: walls, snow drifts, the frozen hero, boulders, chests, other bats.
## - Bite the hero on touch, measured where both are drawn (SnakeRules.touches): like a snake bite
##   it costs one heart, not a death (hero_bitten, cause "bat"). The bat then rests
##   SnakeRules.REST_TICKS (data "rest"): it keeps flying but does not bite, so the hero can get away.
## - Die when a falling boulder (GravityRules) or icicle (IcicleRules) reaches them: bat_killed.
## Runs after the hero each tick, in object-id order (deterministic).

## A bit faster than a snake (guide: 1 cell every 5 ticks).
const STEP_TICKS := 5


static func tick(state: SimState, events: Array[Dictionary]) -> void:
	if state.hero_dead or state.completed:
		return
	var ids: Array[int] = []
	for obj: SimObject in state.objects.values():
		if obj.kind == SimTypes.Kind.BAT:
			ids.append(obj.id)
	ids.sort()
	for id in ids:
		var bat := state.objects[id]
		var rest := int(bat.data.get("rest", 0))
		if rest > 1:
			bat.data["rest"] = rest - 1
		else:
			bat.data.erase("rest")
		_update(state, bat)
		if rest == 0 and SnakeRules.touches(state, bat, STEP_TICKS):
			bat.data["rest"] = SnakeRules.REST_TICKS
			events.append({ "type": "hero_bitten", "cell": bat.cell, "cause": "bat" })
			return


## Cells a bat can fly into (the hero's cell is handled by the touch test).
static func is_open(state: SimState, cell: Vector2i) -> bool:
	if not state.in_bounds(cell) or state.object_id_at(cell) != -1:
		return false
	match state.get_terrain(cell):
		SimTypes.Terrain.NONE, SimTypes.Terrain.THIN_ICE, SimTypes.Terrain.THIN_ICE_CRACKED, \
				SimTypes.Terrain.ICE_HOLE, SimTypes.Terrain.ESCAPE_ICE:
			return true
	return false


static func kill(state: SimState, bat: SimObject, events: Array[Dictionary]) -> void:
	state.remove_object(bat)
	events.append({ "type": "bat_killed", "cell": bat.cell })


static func _update(state: SimState, bat: SimObject) -> void:
	if bat.dir.y == 0:
		bat.dir = SimTypes.BAT_START_DIR
	if bat.progress > 0:
		bat.progress -= 1
		if bat.progress > 0:
			return
	if bat.wait > 0:
		bat.wait -= 1
		if bat.wait > 0:
			return
		bat.dir = -bat.dir
	var next := bat.cell + bat.dir
	if next == state.hero.cell:
		return  # the touch test handles it; bats do not fly through the hero
	if is_open(state, next):
		state.move_object(bat, next)
		bat.progress = STEP_TICKS
	else:
		bat.wait = STEP_TICKS
