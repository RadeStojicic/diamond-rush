class_name SnakeRules
extends RefCounted
## Snakes (Plan A block 5.1, proposal section 2).
##
## - Patrol left/right, one cell per SNAKE_STEP_TICKS. No gravity.
## - Blocked by anything but an empty cell (vines are walls for snakes): stand for one step's
##   time, then turn around.
## - Bite: the drawn snake touches the drawn hero (see bites()) -> hero_died("snake").
## - A falling boulder that reaches a snake kills it (GravityRules, snake_killed).
## Runs after the hero each tick, in object-id order (deterministic).

const C := preload("res://scripts/autoload/consts.gd")
## Rounding slack for the touch test.
const BITE_EPSILON := 0.0001


static func tick(state: SimState, events: Array[Dictionary]) -> void:
	if state.hero_dead or state.completed:
		return
	var ids: Array[int] = []
	for obj: SimObject in state.objects.values():
		if obj.kind == SimTypes.Kind.SNAKE:
			ids.append(obj.id)
	ids.sort()
	for id in ids:
		var snake := state.objects[id]
		_update(state, snake)
		if bites(state, snake):
			HeroRules.kill_hero(state, "snake", events)
			return


## Whether this snake touches the hero, measured where both are drawn (a step moves the cell at
## once and then slides, so cells alone would bite up to two cells early): on the same row, its
## head has reached the hero's cell (at most one cell ahead of it), or the two overlap.
static func bites(state: SimState, snake: SimObject) -> bool:
	return touches(state, snake, C.SNAKE_STEP_TICKS)


## The touch test of bites() for any enemy patrolling along `enemy.dir` (snakes sideways, ice
## bats up and down), one cell per `step_ticks`: in line with the hero (less than half a cell
## across), and its front has reached the hero's cell or the two overlap.
static func touches(state: SimState, enemy: SimObject, step_ticks: int) -> bool:
	var hero := state.hero
	var h := Vector2(hero.cell) - Vector2(hero.dir) * (float(hero.progress) / C.STEP_TICKS)
	var e := Vector2(enemy.cell) - Vector2(enemy.dir) * (float(enemy.progress) / step_ticks)
	var axis := Vector2(enemy.dir.abs()) if enemy.dir != Vector2i.ZERO else Vector2.RIGHT
	var across := Vector2(axis.y, axis.x)
	if absf((h - e).dot(across)) >= 0.5:
		return false
	var along := (h - e).dot(axis)
	var ahead := (h - e).dot(Vector2(enemy.dir))  # how far the hero is in front of it
	return absf(along) < 0.5 or (ahead >= 0.0 and ahead <= 1.0 + BITE_EPSILON)


## Cells a snake can walk into (the hero's cell counts as open: walking into the hero bites).
static func is_open(state: SimState, cell: Vector2i) -> bool:
	return state.in_bounds(cell) \
		and state.get_terrain(cell) == SimTypes.Terrain.NONE \
		and state.object_id_at(cell) == -1


static func _update(state: SimState, snake: SimObject) -> void:
	if snake.dir.x == 0:
		snake.dir = SimTypes.SNAKE_START_DIR
	if snake.progress > 0:
		snake.progress -= 1
		if snake.progress > 0:
			return
	if snake.wait > 0:
		snake.wait -= 1
		if snake.wait > 0:
			return
		snake.dir = -snake.dir
	var next := snake.cell + snake.dir
	if next == state.hero.cell:
		return  # bites() handles it; the snake does not walk through the hero
	if is_open(state, next):
		state.move_object(snake, next)
		snake.progress = C.SNAKE_STEP_TICKS
	else:
		snake.wait = C.SNAKE_STEP_TICKS
