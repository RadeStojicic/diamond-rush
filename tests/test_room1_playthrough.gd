extends TestCase
## Plays levels/room1 (the Developer Guide map) from the start to the gate through the real Sim,
## no death. A small "bot" walks to waypoints by shortest path (BFS over cells the hero may enter,
## keeping clear of snakes), pushes where told, and crushes snakes by looking ahead on a copy of
## the state, like a player who has learned the timing. If the level changes, update the route
## here; if this test fails, the level can no longer be finished.
##
## The start cave is sealed once the water escape begins; the right half is reachable both through
## the bottom snake corridor and over the top (see the story-first test).

const MAX_TICKS_PER_LEG := 3000
## Cells this close to a snake on its row are no-go for the bot.
const SNAKE_SAFE := 2

## Bushes that hold a boulder up: the bot walks around them (cutting one drops the boulder).
const HOLDING := [Rect2i(1, 23, 1, 1), Rect2i(3, 20, 1, 1), Rect2i(6, 20, 1, 1), Rect2i(8, 21, 1, 1),
	Rect2i(5, 8, 1, 1), Rect2i(7, 6, 1, 1), Rect2i(10, 7, 1, 1), Rect2i(12, 7, 1, 1)]
## Dead ends the guide leaves open during the water escape (they look easier than the real path).
const FAKE_PATHS := [Rect2i(2, 16, 4, 1), Rect2i(4, 11, 1, 1), Rect2i(8, 13, 1, 1)]
## The snake corridor at the bottom of the start cave.
const SNAKE_CORRIDOR := Rect2i(10, 22, 14, 1)
## Waypoints of the escape, along the friend snake's guide path.
const ESCAPE := [Vector2i(11, 16), Vector2i(11, 14), Vector2i(2, 14), Vector2i(2, 12), Vector2i(7, 12),
	Vector2i(7, 10), Vector2i(5, 10), Vector2i(5, 9), Vector2i(2, 9), Vector2i(2, 8)]

var _s: SimState
var _error := ""
var _log: PackedStringArray = []
var _rotations := 0
var _chests := 0
var _secrets := 0
var _events: Array[String] = []


## Start cave, bottom corridor and right side; then the story of the guide: free the snake, it
## opens the door, the water escape along its path, the hidden chest it reveals; then the turned
## rotation chamber with the key chest, the last fragments, and out through the gate with all 18.
func test_room1_full_playthrough() -> void:
	var result := LevelLoader.load_level("room1")
	assert_true(result.ok(), result.error)
	_s = result.state
	assert_eq(_s.needed(), 18, "every fragment is needed: 18")
	assert_eq(_s.diamonds_total, 18, "15 on the map + 3 in the hidden chest")
	var avoid := HOLDING + [SNAKE_CORRIDOR]
	# the friend snake at (2,18) is freed by cutting the bush beside it: (3,18) or (2,19)
	var keep_friend := avoid + [Rect2i(3, 18, 1, 1), Rect2i(2, 19, 1, 1)]

	# start cave: three fragments, leaving the snake trapped for now
	_go(Vector2i(5, 24), keep_friend)
	_go(Vector2i(6, 22), keep_friend)
	_go(Vector2i(3, 21), keep_friend)
	# the snake corridor: wait until its snake heads away, slip up into the bush row above it,
	# then cut the bush under a boulder the moment the snake passes below: crushed
	_go(Vector2i(8, 22), keep_friend + [Rect2i(9, 22, 1, 1)])
	_wait_for_snake(Vector2i(16, 22), func(sn: SimObject) -> bool: return sn.cell.x >= 18 and sn.dir.x > 0)
	_go(Vector2i(12, 21), HOLDING)
	_go(Vector2i(13, 21), HOLDING)
	_crush_snake(14)
	_expect_event("snake_killed")
	# along the bush row (its boulders drop into the empty corridor), the second snake the same way;
	# the boulders at (23,20) and (29,20) stay up, or they would block the way back
	var bottom := HOLDING + [Rect2i(23, 21, 1, 1), Rect2i(29, 21, 1, 1), Rect2i(32, 21, 1, 1)]
	_go(Vector2i(24, 21), bottom)
	_go(Vector2i(25, 21), bottom)
	_crush_snake(26)
	_go(Vector2i(34, 22), bottom)
	_go(Vector2i(31, 23), bottom)
	# up the right column: dig under the boulder that plugs row 16, step aside, let it drop
	_go(Vector2i(33, 17), bottom)
	_go(Vector2i(34, 17), bottom)
	_idle(6 * Consts.STEP_TICKS)
	_go(Vector2i(28, 14), bottom)
	# the plate turns the chamber a quarter each time the hero steps on it: in, take the fragment
	# that turned next to the entrance, and out again (half a turn: its top opening now leads
	# down to the key chest, see the end of the route)
	_go(Vector2i(21, 16), bottom)
	_go(Vector2i(20, 16), bottom)
	_go(Vector2i(23, 16), bottom)
	_expect_rotations(2)
	# the boulder from (26,14) fell into row 16 behind the hero: push it aside
	_go(Vector2i(25, 16), bottom)
	_push(Vector2i.RIGHT, 1)
	# back down the column; the boulder that plugged row 16 now sits in the corridor at (33,22):
	# push it west twice: it drops into the pit where the (31,23) fragment was
	_go(Vector2i(34, 22), bottom)
	_push(Vector2i.LEFT, 2)
	_go(Vector2i(28, 21), bottom)
	# back to the start cave and free the friend (cut the bush under it)
	_go(Vector2i(2, 19), bottom)
	_expect_event("friend_freed")
	# under the crack: the snake slips in and opens the stone door from inside
	_go(Vector2i(5, 18), avoid)
	_idle(FriendRules.CRACK_TICKS + FriendRules.DOOR_TICKS + 4)
	_expect_event("door_opened")
	# through the door: it slams shut and the water starts
	_go(Vector2i(6, 17), avoid)
	_go(Vector2i(6, 16), avoid)
	_expect_event("door_slammed")
	_expect_event("escape_started")
	for wp: Vector2i in ESCAPE:
		_go(wp, avoid + FAKE_PATHS)
	assert_true(_s.water_running, "the water is rising")
	# the snake bites the hidden wall: the hidden chest
	_idle(FriendRules.REVEAL_TICKS + 2 * Consts.STEP_TICKS)
	_expect_event("hidden_chest_revealed")
	_open(Vector2i.LEFT)
	_go(Vector2i(3, 8), avoid)
	assert_eq(_s.diamonds_collected, 13, "3 start + 3 bottom + 2 right + 1 escape + 3 hidden chest + 1 upper left")
	# down through the top opening of the half-turned chamber: two fragments on its left side,
	# then around through its right side to open the key chest from below
	_go(Vector2i(15, 13), avoid)
	_go(Vector2i(14, 15), avoid)
	_go(Vector2i(17, 16), avoid)
	_open(Vector2i.UP)
	_expect_event("key_collected")
	# the gate wants all 18: the last three fragments up in the top right and above the chamber
	_go(Vector2i(27, 7), avoid)
	_go(Vector2i(29, 2), avoid)
	_top_shaft_fragment(avoid)
	_expect_event("exit_opened")
	# out: up to row 1 and into the gate
	_go(Vector2i(17, 1), avoid)
	_go(Vector2i(17, 0), avoid)
	assert_eq(_error, "", "playthrough failed:\n        " + "\n        ".join(_log))
	assert_eq(_chests, 3, "hidden chest + main chest + heart chest")
	assert_true(_s.has_key, "key diamond")
	assert_eq(_s.water_row, _s.water_zone.position.y, "the zone stays flooded")
	assert_eq(_s.diamonds_collected, 18, "all 18, as the gate needs")
	assert_true(_s.completed, "room completed")

## The fragment at the top of the shaft at x = 17 (18th of 18): from the message block at (16,9)
## dig up under the shaft's boulder, drop back and step aside onto the block; the boulder falls
## past and the shaft is open up to the fragment.
func _top_shaft_fragment(avoid: Array) -> void:
	_go(Vector2i(16, 9), avoid)
	_step_to(Vector2i(17, 9))
	_step_to(Vector2i(17, 8))
	# straight back down and aside with no pause between the steps (keys held), ahead of the boulder
	_log.append("run from the boulder")
	for i in 4 * Consts.STEP_TICKS:
		if not _error.is_empty() or (_s.hero.cell == Vector2i(16, 9) and _s.hero.progress == 0):
			break
		var dir := Vector2i.DOWN if _s.hero.cell == Vector2i(17, 8) else Vector2i.LEFT
		_tick(SimInput.new(dir))
	_idle(6 * Consts.STEP_TICKS)
	_go(Vector2i(17, 5), avoid)


## One step to the neighbouring `target` (no path finding, no avoiding).
func _step_to(target: Vector2i) -> void:
	if not _error.is_empty():
		return
	_log.append("step %s -> %s" % [_s.hero.cell, target])
	for i in 4 * Consts.STEP_TICKS:
		if _s.hero.cell == target and _s.hero.progress == 0:
			return
		_tick(SimInput.new(target - _s.hero.cell if _s.hero.cell != target else Vector2i.ZERO))
		if not _error.is_empty():
			return
	_fail("could not step to %s" % target)

# ---- bot ----

func _go(target: Vector2i, avoid: Array = []) -> void:
	if not _error.is_empty():
		return
	_log.append("go %s from %s (diamonds %d/%d)" % [target, _s.hero.cell, _s.diamonds_collected, _s.diamonds_total])
	var dir := Vector2i.ZERO
	for i in MAX_TICKS_PER_LEG:
		if _s.hero.cell == target and _s.hero.progress == 0:
			return
		if _s.hero.progress <= 1:
			# no safe path (a snake in the way): wait for it, like a player would
			dir = _first_step(_s.hero.cell, target, avoid)
		_tick(SimInput.new(dir))
		if not _error.is_empty():
			return
	_fail("timeout going to %s, stuck at %s" % [target, _s.hero.cell])


func _push(dir: Vector2i, pushes: int) -> void:
	if not _error.is_empty():
		return
	_log.append("push %s x%d" % [dir, pushes])
	var done := 0
	for i in MAX_TICKS_PER_LEG:
		for e in _tick(SimInput.new(dir)):
			if e["type"] == "boulder_pushed":
				done += 1
		if not _error.is_empty():
			return
		if done >= pushes:
			_idle(Consts.STEP_TICKS)
			return
	_fail("could only push %d of %d times" % [done, pushes])


## Walks into the chest in `dir` (the hero stands next to it) until it opens.
func _open(dir: Vector2i) -> void:
	if not _error.is_empty():
		return
	_log.append("open chest %s" % dir)
	var before := _chests
	for i in 40:
		_tick(SimInput.new(dir))
		if _chests > before or not _error.is_empty():
			return
	_fail("no chest opened at %s" % (_s.hero.cell + dir))


func _expect_event(type: String) -> void:
	if _error.is_empty() and not _events.has(type):
		_fail("no %s event" % type)


func _expect_secrets(count: int) -> void:
	if _error.is_empty() and _secrets < count:
		_fail("found %d secret passages, expected %d" % [_secrets, count])


## The hero stands in the bush row beside column `col`, whose bush holds a boulder over the snake
## corridor. Each tick it tries, on a copy of the state, to step under the boulder and back: the
## moment that copy crushes a snake (and not the hero), it does the same for real.
func _crush_snake(col: int) -> void:
	if not _error.is_empty():
		return
	var stand := _s.hero.cell
	var under := Vector2i(col, stand.y)
	_log.append("crush snake under column %d from %s" % [col, stand])
	for i in MAX_TICKS_PER_LEG:
		var plan := _drop_plan(_s.duplicate_deep(), under, stand)
		if not plan.is_empty():
			for input: SimInput in plan:
				_tick(input)
			return
		_tick(SimInput.new())
		if not _error.is_empty():
			return
	_fail("never found the moment to crush the snake under column %d" % col)


## Inputs that step into `under` and back to `stand` and crush a snake within 40 ticks, or [].
func _drop_plan(s: SimState, under: Vector2i, stand: Vector2i) -> Array[SimInput]:
	var plan: Array[SimInput] = []
	var target := under
	for i in 40:
		if s.hero.cell == target and s.hero.progress == 0:
			target = stand
		var input := SimInput.new(target - s.hero.cell if s.hero.cell != target and s.hero.progress <= 1 else Vector2i.ZERO)
		plan.append(input)
		for e in Sim.tick(s, input):
			if e["type"] == "snake_killed" and not s.hero_dead:
				for j in 2 * Consts.STEP_TICKS:  # let the boulder settle before the bot moves on
					plan.append(SimInput.new())
				return plan
		if s.hero_dead:
			return []
	return []


func _wait_for_snake(start_cell: Vector2i, ready: Callable) -> void:
	if not _error.is_empty():
		return
	var snake := _snake_nearest(start_cell)
	if snake == null:
		return  # already gone
	for i in MAX_TICKS_PER_LEG:
		if not _s.objects.has(snake.id) or ready.call(snake):
			return
		_tick(SimInput.new())
		if not _error.is_empty():
			return
	_fail("snake never got into position")


func _idle(n: int) -> void:
	for i in n:
		_tick(SimInput.new())


func _tick(input: SimInput) -> Array[Dictionary]:
	if _s.rot_ready:
		# The controller would play the 0.85 s animation here; the bot turns the chamber at once.
		RotationRules.apply(_s)
		_rotations += 1
	var events := Sim.tick(_s, input)
	for e in events:
		_events.append(e["type"])
		if e["type"] == "chest_opened":
			_chests += 1
		elif e["type"] == "secret_found":
			_secrets += 1
	if _s.hero_dead and _error.is_empty():
		_fail("hero died (%s) at %s" % [_s.death_cause, _s.hero.cell])
	return events


func _fail(message: String) -> void:
	_error = message
	_log.append("FAILED: " + message)
	_log.append_array(_dump())


## The map as the sim sees it now (@ = hero), for the failure message.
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
				row += {SimTypes.Kind.BOULDER: "O", SimTypes.Kind.DIAMOND: "*", SimTypes.Kind.SNAKE: "E"}.get(obj.kind, "?")
			else:
				row += {SimTypes.Terrain.WALL: "#", SimTypes.Terrain.DIRT: "-", SimTypes.Terrain.NONE: "."}.get(_s.get_terrain(c), "+")
		rows.append("%2d %s" % [y, row])
	return rows


## Waits (max 100 ticks) until the chamber has turned `count` times in total.
func _expect_rotations(count: int) -> void:
	for i in 100:
		if not _error.is_empty() or _rotations >= count:
			break
		_tick(SimInput.new())
	if _error.is_empty() and _rotations < count:
		_fail("chamber turned %d times, expected %d" % [_rotations, count])


func _expect_object(cell: Vector2i, kind: SimTypes.Kind, what: String) -> void:
	if not _error.is_empty():
		return
	var obj := _s.object_at(cell)
	if obj == null or obj.kind != kind:
		_fail("%s: expected %s at %s" % [what, SimTypes.Kind.keys()[kind], cell])


func _snake_nearest(cell: Vector2i) -> SimObject:
	var best: SimObject = null
	for obj: SimObject in _s.objects.values():
		if obj.kind == SimTypes.Kind.SNAKE and (best == null or (obj.cell - cell).length_squared() < (best.cell - cell).length_squared()):
			best = obj
	return best


## First direction of a shortest path over cells the hero may enter (BFS), avoiding `avoid` rects.
func _first_step(from: Vector2i, to: Vector2i, avoid: Array) -> Vector2i:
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
			if not _walkable(next, avoid):
				continue
			came[next] = cell
			queue.append(next)
	return Vector2i.ZERO


func _walkable(cell: Vector2i, avoid: Array) -> bool:
	for r: Rect2i in avoid:
		if r.has_point(cell):
			return false
	for obj: SimObject in _s.objects.values():
		if obj.kind == SimTypes.Kind.SNAKE and obj.cell.y == cell.y and absi(obj.cell.x - cell.x) <= SNAKE_SAFE:
			return false
	return HeroRules.can_enter(_s, cell)


## The order a first-time player is likely to take: free the snake and run the water escape first.
## The start cave is sealed after that, so the rest must still be reachable over the top: through the
## bush at (23,4)-(23,6) and down the free right column. No softlock, the room can still be finished.
func test_room1_story_first_has_no_softlock() -> void:
	var result := LevelLoader.load_level("room1")
	assert_true(result.ok(), result.error)
	_s = result.state
	_error = ""
	_log.clear()
	_events.clear()
	_rotations = 0
	_chests = 0
	var avoid := HOLDING + [SNAKE_CORRIDOR]
	_go(Vector2i(5, 24), avoid)
	_go(Vector2i(6, 22), avoid)
	_go(Vector2i(3, 21), avoid)
	_go(Vector2i(2, 19), avoid)
	_expect_event("friend_freed")
	_go(Vector2i(5, 18), avoid)
	_idle(FriendRules.CRACK_TICKS + FriendRules.DOOR_TICKS + 4)
	_go(Vector2i(6, 17), avoid)
	_go(Vector2i(6, 16), avoid)
	_expect_event("escape_started")
	for wp: Vector2i in ESCAPE:
		_go(wp, avoid + FAKE_PATHS)
	_idle(FriendRules.REVEAL_TICKS + 2 * Consts.STEP_TICKS)
	_open(Vector2i.LEFT)
	_go(Vector2i(3, 8), avoid)
	# the unturned chamber: key chest opened from above
	_go(Vector2i(17, 12), avoid)
	_open(Vector2i.DOWN)
	_expect_event("key_collected")
	# over the top to the right half; wait for the boulders over the top snake's row to settle
	_go(Vector2i(13, 3), avoid)
	_idle(4 * Consts.SNAKE_STEP_TICKS)
	_go(Vector2i(23, 3), avoid)
	_go(Vector2i(29, 2), avoid)
	_go(Vector2i(27, 7), avoid)
	# down the free right column (the boulders beside it stay put), then drop the boulder that
	# plugs row 16: dig under it, step back, let it fall
	var column := avoid + [Rect2i(33, 13, 1, 1), Rect2i(33, 17, 1, 1)]
	_go(Vector2i(34, 17), column)
	_go(Vector2i(33, 17), avoid)
	_go(Vector2i(34, 17), avoid)
	_idle(6 * Consts.STEP_TICKS)
	_go(Vector2i(28, 14), column)
	_go(Vector2i(21, 16), column)
	_go(Vector2i(20, 16), column)
	_go(Vector2i(23, 16), column)
	_go(Vector2i(25, 16), column)
	_push(Vector2i.RIGHT, 1)
	# the half-turned chamber: its two fragments, from above
	_go(Vector2i(15, 13), column)
	_go(Vector2i(14, 15), column)
	# the fragment at the bottom of the column, then back up and out through the gate
	_go(Vector2i(34, 22), column)
	# the gate wants all 18: the last three
	_go(Vector2i(31, 23), column)
	_go(Vector2i(24, 21), column)
	_top_shaft_fragment(column)
	_go(Vector2i(23, 3), column)
	_go(Vector2i(17, 1), column)
	_go(Vector2i(17, 0), column)
	assert_eq(_error, "", "story-first playthrough failed:\n        " + "\n        ".join(_log))
	assert_true(_s.has_key, "key diamond")
	assert_eq(_s.diamonds_collected, 18, "all 18 fragments for the gate")
	assert_true(_s.completed, "room completed")
