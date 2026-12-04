class_name SimObject
extends RefCounted
## One dynamic thing in the level: boulder, diamond, snake, ice block or big diamond.
## Walls and vines are not objects; they live in SimState.terrain.

var id: int = -1
var kind: SimTypes.Kind = SimTypes.Kind.EMPTY
## Current cell; for multi-cell objects (ice) the top-left cell.
var cell: Vector2i = Vector2i.ZERO
## Side length of the square the object covers (1, or SimTypes.ICE_SIZE for ice).
var footprint: int = 1
## Direction of the current step (falling, rolling, pushed, snake patrol).
var dir: Vector2i = Vector2i.ZERO
## Ticks left in the current step: STEP_TICKS..0. The cell changes at the start of a step.
var progress: int = 0
## Ticks left of the wobble before rolling.
var wobble: int = 0
## -1 = rolling left, 1 = rolling right, 0 = not rolling.
var roll_dir: int = 0
## Number of cells fallen in the current fall (0 = was resting).
var fall_count: int = 0
## Snake: ticks left standing still before turning around (blocked), 0 = not waiting.
var wait: int = 0
var moved_this_tick: bool = false
## Free-form extra data. Must only hold value types (it is duplicated deeply).
var data: Dictionary = {}


func _init(p_id: int = -1, p_kind: SimTypes.Kind = SimTypes.Kind.EMPTY, p_cell: Vector2i = Vector2i.ZERO, p_footprint: int = 1) -> void:
	id = p_id
	kind = p_kind
	cell = p_cell
	footprint = p_footprint


## All cells the object covers.
func cells() -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	for dy in footprint:
		for dx in footprint:
			result.append(cell + Vector2i(dx, dy))
	return result


func is_moving() -> bool:
	return progress > 0


func duplicate_object() -> SimObject:
	var copy := SimObject.new(id, kind, cell, footprint)
	copy.dir = dir
	copy.progress = progress
	copy.wobble = wobble
	copy.roll_dir = roll_dir
	copy.fall_count = fall_count
	copy.wait = wait
	copy.moved_this_tick = moved_this_tick
	copy.data = data.duplicate(true)
	return copy
