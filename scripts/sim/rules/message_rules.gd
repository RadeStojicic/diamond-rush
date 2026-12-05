class_name MessageRules
extends RefCounted
## Message blocks (room1 'N', paper or sign): the hero walks onto the block and its text shows.
## The message is "nearby" while the hero's cell is a message cell (older levels with a message
## carved into a '#' wall: the hero can not stand on it, so those never show).
## Pure query: the controller compares the result with what is shown and emits
## message_nearby / message_left, so undo, restart and rotation never leave a stale panel.

const NONE := Vector2i(-1, -1)


## Id of the message the hero stands on, or "" if there is none.
static func nearby(state: SimState) -> String:
	var cell := nearby_cell(state)
	return state.messages[state.index(cell)] if cell != NONE else ""


## Message cell the hero stands on, or NONE.
static func nearby_cell(state: SimState) -> Vector2i:
	var cell := state.hero.cell
	if state.in_bounds(cell) and not state.messages[state.index(cell)].is_empty():
		return cell
	return NONE
