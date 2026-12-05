class_name SnakeRules
extends RefCounted
## Snakes (Plan A block 5.1, proposal section 2).
##
## - Patrol left/right, one cell per SNAKE_STEP_TICKS. No gravity.
## - Blocked by anything but an empty cell (vines are walls for snakes): stand for one step's
##   time, then turn around.
## - Strike: when the snake has fully arrived in its cell and the hero is right in front of it (or
##   in its cell), STRIKE_TICKS of wind-up (data "strike" counts down; the renderer rears it back
##   and lunges), then the bite if the hero is still there. Stepping away makes it miss.
## - A bite is not a death: event hero_bitten (the controller takes a life; the last life is a
##   real death). The snake then rests REST_TICKS (data "rest"): it holds the bite pose for
##   BITE_POSE_TICKS, then patrols again but does not strike, so the hero can get away.
## - A falling boulder that reaches a snake kills it (GravityRules, snake_killed).
## Runs after the hero each tick, in object-id order (deterministic).
## Room 3 scorpions follow the same rules (start right, one cell per SCORPION_STEP_TICKS, their bite
## has cause "scorpion"); a falling boulder kills them too (GravityRules, scorpion_killed).

const C := preload("res://scripts/autoload/consts.gd")
## Rounding slack for the touch test.
const BITE_EPSILON := 0.0001
## Wind-up of a strike (0.25 s at 20 ticks/s).
const STRIKE_TICKS := 5
## After a bite the snake does not strike for 2 s.
const REST_TICKS := 40
## The first ticks of the rest it stays in the bite pose (drawn), then pulls back.
const BITE_POSE_TICKS := 6
## Scorpions walk one cell every 6 ticks (README_LEVEL3).
const SCORPION_STEP_TICKS := 6


## Ticks per cell of a snake or a scorpion.
static func step_ticks(kind: SimTypes.Kind) -> int:
	return SCORPION_STEP_TICKS if kind == SimTypes.Kind.SCORPION else C.SNAKE_STEP_TICKS


static func is_patroller(kind: SimTypes.Kind) -> bool:
	return kind == SimTypes.Kind.SNAKE or kind == SimTypes.Kind.SCORPION


static func tick(state: SimState, events: Array[Dictionary]) -> void:
	if state.hero_dead or state.completed:
		return
	var ids: Array[int] = []
	for obj: SimObject in state.objects.values():
		if is_patroller(obj.kind):
			ids.append(obj.id)
	ids.sort()
	for id in ids:
		var snake := state.objects[id]
		var rest := int(snake.data.get("rest", 0))
		if rest > 0:
			rest -= 1
			if rest > 0:
				snake.data["rest"] = rest
			else:
				snake.data.erase("rest")
			if rest < REST_TICKS - BITE_POSE_TICKS:
				_update(state, snake)
			continue
		if int(snake.data.get("strike", 0)) <= 0:
			snake.data.erase("strike")
			_update(state, snake)
		if _strike(state, snake):
			snake.data.erase("strike")
			snake.data["rest"] = REST_TICKS
			var bite := { "type": "hero_bitten", "cell": snake.cell }
			if snake.kind == SimTypes.Kind.SCORPION:
				bite["cause"] = "scorpion"
			events.append(bite)
			return


## Whether this snake could strike now: the hero is in its cell, or right in front of it and the
## snake is not still sliding into its cell.
static func bites(state: SimState, snake: SimObject) -> bool:
	var hero := state.hero.cell
	return hero == snake.cell or (snake.dir != Vector2i.ZERO and snake.progress == 0 and hero == snake.cell + snake.dir)


## Advances the strike; true when the snake bites this tick.
static func _strike(state: SimState, snake: SimObject) -> bool:
	var left := int(snake.data.get("strike", 0))
	if not bites(state, snake):
		snake.data.erase("strike")   # the hero got away: missed
		return false
	if left <= 0:
		snake.data["strike"] = STRIKE_TICKS
		return false
	left -= 1
	if left > 0:
		snake.data["strike"] = left
		return false
	return true


## Touch test for an enemy patrolling along `enemy.dir` (ice bats up and down; snakes strike
## instead, see bites()), one cell per `step_ticks`: in line with the hero (less than half a cell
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
		snake.dir = SimTypes.SCORPION_START_DIR if snake.kind == SimTypes.Kind.SCORPION else SimTypes.SNAKE_START_DIR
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
		snake.progress = step_ticks(snake.kind)
	else:
		snake.wait = step_ticks(snake.kind)
