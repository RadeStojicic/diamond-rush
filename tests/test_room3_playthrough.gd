extends TestCase
## Plays levels/room3 (the pyramid tomb) from the start through gate Z with the real Sim, without
## losing a heart, following the guide's intended solution (README_LEVEL3 section 3):
## floor 1 cactus and the boulder on the scorpion, floor 2 three boulders and plate q, floor 3
## boulder on t and the mirage on r, three cave fragments, floor 4 the closing walls.
## A small bot walks to waypoints by shortest path (BFS; sand counts as walkable) and near a
## scorpion first plays each move on a copy of the state and only takes one that stays safe.
## The puzzles are scripted moves. If the level changes, update the route; if this test fails, the
## room can no longer be won.

const MAX_TICKS_PER_LEG := 3000
const LOOKAHEAD := 40
const MAX_WAIT := 40

var _s: SimState
var _error := ""
var _log: PackedStringArray = []
var _events: Array[String] = []


func test_room3_full_playthrough() -> void:
	var result := LevelLoader.load_level("room3")
	assert_true(result.ok(), result.error)
	_s = result.state
	_play()
	assert_eq(_error, "", "playthrough failed:\n        " + "\n        ".join(_log))
	assert_true(_s.has_key, "green diamond")
	assert_true(_s.diamonds_collected >= 15, "15 fragments, got %d" % _s.diamonds_collected)
	assert_true(_s.completed, "through gate Z")
	assert_eq(_s.trap_state, SpikeWallRules.STOPPED, "the walls stopped")


func _play() -> void:
	# ---- floor 1: two fragments, then the boulder over the exit cactus
	_go(Vector2i(5, 22))
	_go(Vector2i(9, 23))
	_go(Vector2i(13, 22))  # under the boulder: it rests in his hands
	_go(Vector2i(12, 22))  # step back: it falls, crushes the cactus (13, 23) into the pocket
	_settle()
	_expect_event("cactus_crushed")
	# the ledge boulder: push it east into the hole, timed to land on the scorpion
	_go(Vector2i(15, 22))
	_push(Vector2i.RIGHT, 4)
	_push_onto_scorpion(Vector2i.RIGHT)
	_expect_event("scorpion_killed")
	# down into the corridor, push it on so (24, 24) is free, out up to the right part
	_go(Vector2i(16, 24))
	_go(Vector2i(20, 24))
	_push(Vector2i.RIGHT, 4)
	_go(Vector2i(27, 22))
	_go(Vector2i(31, 20))
	# ---- floor 2: fragments, then C and B into the pits and A west onto plate q
	_go(Vector2i(29, 17))
	_go(Vector2i(27, 19))
	_go(Vector2i(16, 20))
	_go(Vector2i(6, 18))
	_drop_boulder(Vector2i(9, 17), Vector2i.LEFT)   # C into pit (9, 21)
	_drop_boulder(Vector2i(7, 17), Vector2i.RIGHT)  # B through cactus (7, 20) into pit (7, 21)
	_drop_boulder(Vector2i(11, 17), Vector2i.LEFT)  # A into the lane (11, 20)
	_go(Vector2i(12, 20))
	_push(Vector2i.LEFT, 6)
	_settle()
	_expect_event("sun_door_opened")
	# ---- floor 3: through E, boulder onto t
	_go(Vector2i(7, 15))
	_go(Vector2i(8, 12))
	_push(Vector2i.RIGHT, 5)
	_settle()
	if _error.is_empty():
		assert_true(_s.plates_latched.has(Vector2i(14, 14)), "boulder on t")
	_go(Vector2i(9, 14))
	# the left caves: two fragments
	_go(Vector2i(3, 13))
	_go(Vector2i(4, 6))
	# floor 3 fragments
	_go(Vector2i(20, 11))
	_go(Vector2i(24, 14))
	_go(Vector2i(27, 15))
	# the right cave: one fragment (15 now)
	_go(Vector2i(34, 12))
	if _error.is_empty():
		assert_true(_s.diamonds_collected >= 15, "15 fragments before floor 4, got %d" % _s.diamonds_collected)
	# the mirage: stand on r, then run to F; it opens while the mirage stands on r
	_go(Vector2i(8, 15))
	_wait(40)
	_go(Vector2i(24, 11))
	_go(Vector2i(24, 9))
	_expect_event("trap_started")
	# ---- floor 4: along the bottom (round the cactus at (19, 9)), up the gap, the chest, the gate
	_go(Vector2i(20, 9))
	_go(Vector2i(20, 8))
	_go(Vector2i(18, 8))
	_go(Vector2i(18, 9))
	_go(Vector2i(14, 9))
	_go(Vector2i(14, 6))
	_go(Vector2i(13, 6))
	_go(Vector2i(13, 5))
	_expect_event("key_collected")
	_go(Vector2i(14, 5))
	_go(Vector2i(17, 5))
	_go(Vector2i(17, 4))


# ---- puzzle moves ----

## Breaks the two sand cells under `boulder` one by one, each time stepping in from the `from_side`
## neighbour and back out, so the boulder drops a cell at a time until nothing holds it.
func _drop_boulder(boulder: Vector2i, from_side: Vector2i) -> void:
	for dy in [1, 2]:
		var under: Vector2i = boulder + Vector2i(0, dy)
		if _s.get_terrain(under) != SimTypes.Terrain.DIRT:
			continue
		var beside: Vector2i = under + from_side
		_go(beside)
		_go(under)
		_go(beside)
		_settle()


## Pushes `n` times in `dir` (the hero stands next to the boulder).
func _push(dir: Vector2i, n: int) -> void:
	for i in n:
		if not _error.is_empty():
			return
		var target := _s.hero.cell + dir
		for t in MAX_TICKS_PER_LEG:
			if _s.hero.cell == target and _s.hero.progress == 0:
				break
			# let go on the last tick of the step: a held key would chain the next push
			_tick(SimInput.new(Vector2i.ZERO if _s.hero.cell == target and _s.hero.progress <= 1 else dir))
			if not _error.is_empty():
				return
		if _s.hero.cell != target:
			_fail("push %s from %s did not move" % [dir, _s.hero.cell])
	_log.append("pushed %d x %s, hero at %s" % [n, dir, _s.hero.cell])


## The last push of the ledge boulder: wait until pushing now drops it onto the scorpion.
func _push_onto_scorpion(dir: Vector2i) -> void:
	for wait in 200:
		var copy := _s.duplicate_deep()
		var killed := false
		for t in 30:
			for e in Sim.tick(copy, SimInput.new(dir if t < 12 else Vector2i.ZERO)):
				killed = killed or e["type"] == "scorpion_killed"
		if killed:
			_push(dir, 1)
			_settle()
			return
		_tick(SimInput.new())
	_fail("the scorpion never came under the hole")


func _wait(ticks: int) -> void:
	for i in ticks:
		_tick(SimInput.new())


func _settle() -> void:
	_wait(24)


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


## The shortest-path step, or near a scorpion the first plan that stays safe for LOOKAHEAD ticks.
func _choose(target: Vector2i, avoid: Array) -> Vector2i:
	var best := _first_step(_s, _s.hero.cell, target, avoid)
	if not _danger_near(_s):
		return best
	for wait in MAX_WAIT + 1:
		if _safe(Vector2i.ZERO if wait > 0 else best, wait, target, avoid):
			return Vector2i.ZERO if wait > 0 else best
	return best


func _danger_near(s: SimState) -> bool:
	for obj: SimObject in s.objects.values():
		if obj.kind == SimTypes.Kind.SCORPION and absi(obj.cell.x - s.hero.cell.x) + absi(obj.cell.y - s.hero.cell.y) <= 4:
			return true
	return false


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


## First direction of a shortest path (BFS from the target) over cells the hero may enter.
func _first_step(s: SimState, from: Vector2i, to: Vector2i, avoid: Array) -> Vector2i:
	var came: Dictionary = { to: to }
	var queue: Array[Vector2i] = [to]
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
			if avoid.has(next) or not HeroRules.can_enter(s, next):
				continue
			came[next] = cell
			queue.append(next)
	return Vector2i.ZERO


func _expect_event(type: String) -> void:
	if _error.is_empty() and not _events.has(type):
		_fail("no %s event" % type)


func _tick(input: SimInput) -> void:
	for e in Sim.tick(_s, input):
		_events.append(e["type"])
		if e["type"] == "hero_bitten" and _error.is_empty():
			_fail("hurt by a %s at %s" % [e.get("cause", "snake"), _s.hero.cell])
	if _s.hero_dead and _error.is_empty():
		_fail("hero died (%s) at %s" % [_s.death_cause, _s.hero.cell])


func _fail(message: String) -> void:
	_error = message
	_log.append("FAILED: " + message)
	_log.append_array(_dump())


## The map as the sim sees it now (@ hero, Y scorpion, C cactus), for the failure message.
func _dump() -> PackedStringArray:
	var rows := PackedStringArray()
	for y in _s.height:
		var row := ""
		for x in _s.width:
			var c := Vector2i(x, y)
			var obj := _s.object_at(c)
			if c == _s.hero.cell:
				row += "@"
			elif obj != null:
				row += { SimTypes.Kind.BOULDER: "O", SimTypes.Kind.DIAMOND: "*", SimTypes.Kind.CACTUS: "C",
					SimTypes.Kind.SCORPION: "Y", SimTypes.Kind.CHEST_BLUE: "B" }.get(obj.kind, "?")
			else:
				row += { SimTypes.Terrain.WALL: "#", SimTypes.Terrain.DIRT: ".", SimTypes.Terrain.SUN_DOOR: "M",
					SimTypes.Terrain.MESSAGE: "N" }.get(_s.get_terrain(c), "-")
		rows.append("%2d %s" % [y, row])
	return rows
