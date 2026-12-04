extends TestCase
## Plays levels/room1 from the start to the exit through the real Sim: every diamond, no death.
## A small "bot" walks to waypoints by shortest path (BFS over cells the hero may enter) and
## waits for snakes where timing matters, like a player would. If the level changes, update the
## route here; if this test fails, the level is not completable the intended way.

const MAX_TICKS_PER_LEG := 3000

## Corridors the bot must not walk along (snakes patrol there).
const SNAKE_CORRIDOR_B := Rect2i(13, 33, 18, 1)
const SNAKE_CORRIDOR_D := Rect2i(36, 21, 17, 1)
## The rotation chamber (room1.json) and its R block; other legs must not wander through it.
const CHAMBER := Rect2i(36, 5, 7, 7)
const CHAMBER_R := Vector2i(39, 8)

var _s: SimState
var _error := ""
var _log: PackedStringArray = []
var _rotations := 0


func test_room1_can_be_completed() -> void:
	var result := LevelLoader.load_level("room1")
	assert_true(result.ok(), result.error)
	_s = result.state
	var total := _s.diamonds_total
	assert_true(total >= 10, "enough diamonds to explore for (%d)" % total)

	# A: starting cave
	_go(Vector2i(9, 33))
	_go(Vector2i(13, 30))
	# B: tunnel above the snake corridor, drop the boulder once the snake is on the left
	_go(Vector2i(18, 32), [SNAKE_CORRIDOR_B])
	_wait_for_snake(Vector2i(22, 33), func(snake: SimObject) -> bool: return snake.cell.x <= 16 and snake.dir.x < 0)
	_go(Vector2i(20, 32), [SNAKE_CORRIDOR_B])
	_go(Vector2i(26, 32), [SNAKE_CORRIDOR_B])
	_go(Vector2i(26, 33))
	_go(Vector2i(30, 33))
	_expect_object(Vector2i(19, 33), SimTypes.Kind.BOULDER, "dropped boulder cuts the corridor")
	# push the boulder that blocks the way to the right-hand cave
	_go(Vector2i(33, 33))
	_push(Vector2i.RIGHT, 4)
	# F: right-hand cave, then the shaft up
	_go(Vector2i(44, 33))
	_go(Vector2i(47, 23))
	# D: around the snake ledge, drop the boulder once the snake is on the left
	_go(Vector2i(53, 20), [SNAKE_CORRIDOR_D])
	_wait_for_snake(Vector2i(40, 21), func(snake: SimObject) -> bool: return snake.cell.x <= 40 and snake.dir.x < 0)
	_go(Vector2i(43, 20), [SNAKE_CORRIDOR_D])
	_idle(2 * Consts.STEP_TICKS)  # let it fall into the corridor
	_expect_object(Vector2i(44, 21), SimTypes.Kind.BOULDER, "dropped boulder cuts the ledge corridor")
	_go(Vector2i(52, 21), [Rect2i(36, 21, 8, 1)])
	_go(Vector2i(38, 18), [SNAKE_CORRIDOR_D])
	# C: rolling hall (take a diamond from under its boulder and step away)
	_go(Vector2i(18, 21), [SNAKE_CORRIDOR_D])
	_go(Vector2i(16, 21))
	_go(Vector2i(18, 21))
	_go(Vector2i(21, 21))
	_go(Vector2i(24, 22))
	# up to the top layer, around the boulder over the shaft
	_go(Vector2i(30, 8))
	_go(Vector2i(31, 4))
	# G: rotation chamber. Turn it so the sealed niche drops its diamond onto the hero,
	# then step off and on again: the second turn brings the side doorways back.
	_go(Vector2i(35, 8), [CHAMBER])
	var before := _s.diamonds_collected
	_go(CHAMBER_R)
	_expect_rotations(1)
	_idle(6 * Consts.STEP_TICKS)  # the niche diamond falls through the open roof
	if _error.is_empty() and _s.diamonds_collected != before + 1:
		_fail("the niche diamond did not reach the hero")
	_go(CHAMBER_R + Vector2i.LEFT)
	_go(CHAMBER_R)
	_expect_rotations(2)
	_idle(4 * Consts.STEP_TICKS)  # let the loose boulder land
	_go(Vector2i(35, 8))
	# E: vault
	_go(Vector2i(11, 8), [CHAMBER])
	_go(Vector2i(8, 8))
	_go(Vector2i(5, 8))
	# exit
	assert_eq(_s.diamonds_collected, total, "all diamonds before the exit")
	assert_true(_s.exit_open, "exit open")
	_go(Vector2i(50, 0), [CHAMBER])  # the exit under the temple gate
	_idle(Consts.STEP_TICKS + 1)

	assert_eq(_error, "", "playthrough failed:\n        " + "\n        ".join(_log))
	assert_true(_s.completed, "level completed")


# ---- bot ----

func _go(target: Vector2i, avoid: Array = []) -> void:
	if not _error.is_empty():
		return
	_log.append("go %s (diamonds %d/%d)" % [target, _s.diamonds_collected, _s.diamonds_total])
	var dir := Vector2i.ZERO
	for i in MAX_TICKS_PER_LEG:
		if _s.hero.cell == target and _s.hero.progress == 0:
			return
		if _s.hero.progress <= 1:
			dir = _first_step(_s.hero.cell, target, avoid)
			if dir == Vector2i.ZERO and _s.hero.cell != target:
				_fail("no path from %s to %s" % [_s.hero.cell, target])
				return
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
	if _s.hero_dead and _error.is_empty():
		_fail("hero died (%s) at %s" % [_s.death_cause, _s.hero.cell])
	return events


func _fail(message: String) -> void:
	_error = message
	_log.append("FAILED: " + message)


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
	return HeroRules.can_enter(_s, cell)
