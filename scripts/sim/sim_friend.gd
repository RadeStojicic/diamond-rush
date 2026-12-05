class_name SimFriend
extends RefCounted
## The friendly snake of room 1 (Developer guide section 6). Not in the object grid: it never blocks
## the hero, boulders, the water or anything else; it only walks its own routes.

enum State { NONE, TRAPPED, FOLLOW, CRACK, DOOR, WAIT, GUIDE, REVEAL, IDLE }

var state: State = State.NONE
var cell := Vector2i.ZERO
## Direction of the current step (drawing: slide and facing).
var dir := Vector2i.LEFT
## Ticks left in the current step (STEP_TICKS..0).
var progress := 0
## Ticks left in a scripted pause (crack, door, reveal).
var timer := 0
## FOLLOW: cells the hero left, walked in order.
var trail: Array[Vector2i] = []
## GUIDE: index of the path cell the snake stands on (-1 = not on the path yet).
var path_index := -1
## GUIDE: furthest path index the hero has reached.
var hero_index := -1
## FOLLOW: the way to the hidden chest when the hero brought the snake there without the trap
## (FriendRules.SEEK_NEAR); walked to its end, then REVEAL.
var route: Array[Vector2i] = []


func is_active() -> bool:
	return state != State.NONE


## Hidden from view (inside the wall crack).
func is_hidden() -> bool:
	return state == State.CRACK


func duplicate_friend() -> SimFriend:
	var copy := SimFriend.new()
	copy.state = state
	copy.cell = cell
	copy.dir = dir
	copy.progress = progress
	copy.timer = timer
	copy.trail = trail.duplicate()
	copy.path_index = path_index
	copy.hero_index = hero_index
	copy.route = route.duplicate()
	return copy
