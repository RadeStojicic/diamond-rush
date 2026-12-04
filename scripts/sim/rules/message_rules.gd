class_name MessageRules
extends RefCounted
## Wall messages (proposal section 2): a message carved into a wall is "nearby" while the hero is
## within one cell of that wall, diagonals included. Developer B shows the text in a screen panel.
## Pure query: the controller compares the result with what is shown and emits
## message_nearby / message_left, so undo, restart and rotation never leave a stale panel.

## Neighbours checked in this order: sides first, then diagonals (one message at a time).
const NEIGHBOURS: Array[Vector2i] = [
	Vector2i(0, -1), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(1, 0),
	Vector2i(-1, -1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(1, 1),
]


## Id of the message next to the hero, or "" if there is none.
static func nearby(state: SimState) -> String:
	for d in NEIGHBOURS:
		var cell := state.hero.cell + d
		if state.in_bounds(cell):
			var id := state.messages[state.index(cell)]
			if not id.is_empty():
				return id
	return ""
