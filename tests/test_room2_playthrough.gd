extends TestCase
## Plays levels/room2 (Ice Hall) from the start to the gate through the real Sim without losing a
## heart. A small bot walks to waypoints by shortest path (BFS; thin ice counts as walkable: holding
## the key breaks it). Near danger (a bat, an icicle above, the running escape) it first plays each
## move on a copy of the state for LOOKAHEAD ticks and only takes one that nobody hits.
## If the level changes, update the route here; if this test fails, the room can no longer be won.

const MAX_TICKS_PER_LEG := 3000
const LOOKAHEAD := 48
const MAX_WAIT := 24
## Snow drifts that hold a boulder up, and the two that keep the snow-field bat boxed in.
const HOLDING := [Vector2i(3, 20), Vector2i(7, 20), Vector2i(9, 21), Vector2i(3, 7), Vector2i(6, 7),
	Vector2i(9, 8), Vector2i(4, 11), Vector2i(8, 12), Vector2i(34, 16), Vector2i(5, 11), Vector2i(5, 13)]

var _s: SimState
var _error := ""
var _log: PackedStringArray = []
var _events: Array[String] = []


func test_room2_full_playthrough() -> void:
	var result := LevelLoader.load_level("room2")
	assert_true(result.ok(), result.error)
	_s = result.state
	var avoid: Array = HOLDING
	# start cave: three fragments
	_go(Vector2i(1, 20), avoid)
	_go(Vector2i(5, 21), avoid)
	_go(Vector2i(9, 24), avoid)
	# snow field, up the column at x = 2
	_go(Vector2i(5, 14), avoid)
	_go(Vector2i(9, 15), avoid)
	_go(Vector2i(7, 9), avoid)
	_go(Vector2i(2, 8), avoid)
	# the icicle hall: two fragments, then down through the thin ice to the one under the floor
	_go(Vector2i(23, 22), avoid)
	_go(Vector2i(34, 22), avoid)
	_go(Vector2i(13, 24), avoid)
	# up the shaft into the thin ice room: three fragments
	_go(Vector2i(13, 17), avoid)
	_go(Vector2i(24, 16), avoid)
	_go(Vector2i(17, 15), avoid)
	_go(Vector2i(20, 12), avoid)
	# the chest room: a fragment, then the red diamond
	_go(Vector2i(34, 13), avoid)
	_go(Vector2i(31, 13), avoid)
	_expect_event("key_collected")
	assert_eq(_s.diamonds_collected, 14, "every fragment outside the last chamber")
	# the escape: up the shaft and along the cracking path into the last chamber
	_go(Vector2i(18, 3), avoid)
	_expect_event("ice_escape_started")
	_expect_event("ice_hole_opened")
	_expect_event("ice_escape_finished")
	# the old hero, the chamber's two fragments, out through the gate
	_go(Vector2i(14, 2), avoid)
	_expect_event("frozen_hero_found")
	# with the red diamond he thaws (the controller plays it, then calls finish_thaw)
	_expect_event("old_hero_thaw")
	var thaw: Array[Dictionary] = []
	IceEscapeRules.finish_thaw(_s, thaw)
	for e in thaw:
		_events.append(e["type"])
	_go(Vector2i(16, 4), avoid)
	_go(Vector2i(19, 1), avoid)
	_go(Vector2i(17, 1), avoid)
	_go(Vector2i(17, 0), avoid)
	assert_eq(_error, "", "playthrough failed:\n        " + "\n        ".join(_log))
	assert_true(_s.has_key, "red diamond")
	assert_eq(_s.diamonds_collected, 16, "all 16 fragments")
	assert_true(_s.completed, "room completed")


# ---- bot ----

func _go(target: Vector2i, avoid: Array = []) -> void:
	if not _error.is_empty():
		return
	_log.append("go %s from %s (fragments %d)" % [target, _s.hero.cell, _s.diamonds_collected])
	var dir := Vector2i.ZERO
	for i in MAX_TICKS_PER_LEG:
		if _s.hero.cell == target and _s.hero.progress == 0:
			return
		if _s.hero.progress <= 1:
			dir = _choose(target, avoid)
		_tick(SimInput.new(dir))
		if not _error.is_empty():
			return
	_fail("timeout going to %s, stuck at %s" % [target, _s.hero.cell])


## The shortest-path step, or (near danger) the first plan that stays safe for LOOKAHEAD ticks:
## go now, wait a few ticks and then go (timing a bat), or step aside.
func _choose(target: Vector2i, avoid: Array) -> Vector2i:
	var best := _first_step(_s, _s.hero.cell, target, avoid)
	if not _danger_near(_s):
		return best
	for wait in MAX_WAIT + 1:
		if _safe(Vector2i.ZERO if wait > 0 else best, wait, target, avoid):
			return Vector2i.ZERO if wait > 0 else best
	for d: Vector2i in SimTypes.DIRS:
		if d != best and _safe(d, 0, target, avoid):
			return d
	return best


func _danger_near(s: SimState) -> bool:
	if s.ice_escape == IceEscapeRules.RUNNING:
		return true
	var hero := s.hero.cell
	for obj: SimObject in s.objects.values():
		if obj.kind == SimTypes.Kind.BAT and absi(obj.cell.x - hero.x) + absi(obj.cell.y - hero.y) <= 5:
			return true
		if obj.kind == SimTypes.Kind.ICICLE and absi(obj.cell.x - hero.x) <= 1 and hero.y - obj.cell.y >= -1 and hero.y - obj.cell.y <= 7:
			return true
	return false


## Plays `first` (held for `hold` ticks when it is waiting), then the shortest path to `target`,
## on a copy: nobody hits the hero.
func _safe(first: Vector2i, hold: int, target: Vector2i, avoid: Array) -> bool:
	var s := _s.duplicate_deep()
	var dir := first
	for i in LOOKAHEAD + hold:
		if i >= maxi(hold, 1) and s.hero.progress <= 1:
			dir = Vector2i.ZERO if s.hero.cell == target else _first_step(s, s.hero.cell, target, avoid)
		for e in Sim.tick(s, SimInput.new(dir)):
			if e["type"] == "hero_bitten":
				return false
		if s.hero_dead:
			return false
	return true


## First direction of a shortest path (BFS) over cells the hero may enter or break into.
func _first_step(s: SimState, from: Vector2i, to: Vector2i, avoid: Array) -> Vector2i:
	var came: Dictionary = { to: to }
	var queue: Array[Vector2i] = [to]  # search backwards from the target
	var head := 0
	while head < queue.size():
		var cell := queue[head]
		head += 1
		for d: Vector2i in SimTypes.DIRS:
			var next := cell + d
			if came.has(next):
				continue
			if next == from:
				return cell - from
			if not _walkable(s, next, avoid):
				continue
			came[next] = cell
			queue.append(next)
	return Vector2i.ZERO


func _walkable(s: SimState, cell: Vector2i, avoid: Array) -> bool:
	if avoid.has(cell):
		return false
	for obj: SimObject in s.objects.values():
		if obj.kind == SimTypes.Kind.ICICLE and obj.cell == cell:
			return false  # walking into one costs a heart
	return HeroRules.can_enter(s, cell) or HeroRules.is_thin_ice(s, cell)


func _expect_event(type: String) -> void:
	if _error.is_empty() and not _events.has(type):
		_fail("no %s event" % type)


func _tick(input: SimInput) -> void:
	for e in Sim.tick(_s, input):
		_events.append(e["type"])
		if e["type"] == "hero_bitten" and _error.is_empty():
			_fail("hit by a %s at %s" % [e.get("cause", "snake"), _s.hero.cell])
	if _s.hero_dead and _error.is_empty():
		_fail("hero died (%s) at %s" % [_s.death_cause, _s.hero.cell])


func _fail(message: String) -> void:
	_error = message
	_log.append("FAILED: " + message)
	_log.append_array(_dump())


## The map as the sim sees it now (@ hero, A bat, V icicle), for the failure message.
func _dump() -> PackedStringArray:
	var rows := PackedStringArray()
	var icicles := {}
	for obj: SimObject in _s.objects.values():
		if obj.kind == SimTypes.Kind.ICICLE:
			icicles[obj.cell] = true
	for y in _s.height:
		var row := ""
		for x in _s.width:
			var c := Vector2i(x, y)
			var obj := _s.object_at(c)
			if c == _s.hero.cell:
				row += "@"
			elif obj != null:
				row += { SimTypes.Kind.BOULDER: "O", SimTypes.Kind.DIAMOND: "*", SimTypes.Kind.BAT: "A",
					SimTypes.Kind.CHEST_BLUE: "B" }.get(obj.kind, "?")
			elif icicles.has(c):
				row += "V"
			else:
				row += { SimTypes.Terrain.WALL: "#", SimTypes.Terrain.DIRT: ".", SimTypes.Terrain.THIN_ICE: "T",
					SimTypes.Terrain.THIN_ICE_CRACKED: "t", SimTypes.Terrain.ICE_HOLE: "o",
					SimTypes.Terrain.ESCAPE_ICE: "Z", SimTypes.Terrain.FROZEN: "U", SimTypes.Terrain.MESSAGE: "N" }.get(_s.get_terrain(c), "-")
		rows.append("%2d %s" % [y, row])
	return rows
