class_name Sim
extends RefCounted
## One simulation tick (20 Hz). Pure: changes the SimState and returns events, never touches nodes.
##
## Fixed rule order: objects (gravity, M5+), then the hero, then snakes (M9).
##
## Events are Dictionaries with a "type" named after the EventBus signal they become:
##   { type: "hero_moved",  from: Vector2i, to: Vector2i }
##   { type: "hero_turned", dir: Vector2i }
##   { type: "dirt_cut",    cell: Vector2i }
## LevelController is the only place that turns them into EventBus signals (contract 7.2).


static func tick(state: SimState, input: SimInput) -> Array[Dictionary]:
	var events: Array[Dictionary] = []
	state.tick += 1
	HeroRules.tick(state, input, events)
	return events
