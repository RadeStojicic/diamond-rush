class_name SimHero
extends RefCounted
## The hero's simulation state. The hero is not in the object grid; rules check SimHero.cell.

## Constants are read from the script, not the Consts autoload node (the sim never touches nodes).
const C := preload("res://scripts/autoload/consts.gd")

var cell: Vector2i = Vector2i.ZERO
var facing: Vector2i = SimTypes.RIGHT
## Direction of the current step.
var dir: Vector2i = Vector2i.ZERO
## Ticks left in the current step: STEP_TICKS..0.
var progress: int = 0
## Ticks left of turning in place.
var turn_ticks: int = 0
## Push charge, counts down from PUSH_CHARGE_TICKS while pushing against a boulder.
var push_charge: int = C.PUSH_CHARGE_TICKS
## Ticks spent holding a resting boulder overhead (death at HOLD_TICKS).
var hold_ticks: int = 0
## True after a rotation block under the hero was used; cleared when the hero steps off.
var on_rot_block_used: bool = false
## One move pressed while busy (walking or turning), used as soon as the hero is free; ZERO = none.
var buffered: Vector2i = Vector2i.ZERO
## Vines in this cell disappear on the next tick (the hero entered them this tick).
## The current step (or charge) is a push; only used to pick the push animation.
var pushing: bool = false
var has_pending_cut: bool = false
var pending_cut: Vector2i = Vector2i.ZERO
## Ticks spent pressing into the thin ice at break_cell (it shatters at HeroRules.ICE_BREAK_TICKS).
var break_charge: int = 0
var break_cell: Vector2i = Vector2i(-1, -1)


func is_moving() -> bool:
	return progress > 0


func duplicate_hero() -> SimHero:
	var copy := SimHero.new()
	copy.cell = cell
	copy.facing = facing
	copy.dir = dir
	copy.progress = progress
	copy.turn_ticks = turn_ticks
	copy.push_charge = push_charge
	copy.hold_ticks = hold_ticks
	copy.on_rot_block_used = on_rot_block_used
	copy.buffered = buffered
	copy.pushing = pushing
	copy.has_pending_cut = has_pending_cut
	copy.pending_cut = pending_cut
	copy.break_charge = break_charge
	copy.break_cell = break_cell
	return copy
