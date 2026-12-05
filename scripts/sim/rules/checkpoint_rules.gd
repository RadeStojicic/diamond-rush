class_name CheckpointRules
extends RefCounted
## Checkpoints (level JSON "checkpoints"). The hero stepping onto one, even walking straight over
## it with the key held, makes it the current checkpoint (SimState.checkpoint, event checkpoint_reached): only the one touched last counts,
## an earlier one becomes current again when he goes back to it. The controller keeps a copy of
## the room at that moment and starts him there, with full hearts, after losing the last heart.
## Runs right after the hero each tick.


static func tick(state: SimState, events: Array[Dictionary]) -> void:
	if state.hero_dead or state.completed or state.checkpoints.is_empty():
		return
	var at := state.checkpoints.find(state.hero.cell)
	if at < 0 or at == state.checkpoint:
		return
	state.checkpoint = at
	events.append({ "type": "checkpoint_reached", "cell": state.hero.cell, "index": at })