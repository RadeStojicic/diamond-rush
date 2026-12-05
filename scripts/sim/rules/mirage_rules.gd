class_name MirageRules
extends RefCounted
## Room 3 mirage (level JSON "mirage", README_LEVEL3 section 4): a see-through copy of the hero that
## repeats his moves mirage_delay ticks later. Every tick the hero's cell goes into a history; the
## mirage stands on the oldest one. It shows, and presses sun plates, only inside mirage_zone
## (floor 3), so it cannot open doors on other floors. No collision, it cannot be hurt.
## Runs after the hero moved and before SunDoorRules.


static func tick(state: SimState) -> void:
	if state.mirage_delay <= 0:
		return
	state.mirage_history.append(state.hero.cell)
	while state.mirage_history.size() > state.mirage_delay + 1:
		state.mirage_history.pop_front()
	var cell := Vector2i(-1, -1)
	if state.mirage_history.size() > state.mirage_delay and state.mirage_zone.has_point(state.mirage_history[0]):
		cell = state.mirage_history[0]
	state.mirage_cell = cell
