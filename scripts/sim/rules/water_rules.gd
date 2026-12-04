class_name WaterRules
extends RefCounted
## Rising water of the escape (Developer guide section 7). Once running, the surface rises one
## row every water_ticks until it covers the top row of the zone; it stays there. The hero drowns
## when his cell is in the zone at or below the surface. Boulders, bushes, fragments and the
## friend snake ignore the water.


static func tick(state: SimState, events: Array[Dictionary]) -> void:
	if not state.water_running or state.hero_dead or state.completed:
		return
	if state.water_row > state.water_zone.position.y:
		state.water_timer += 1
		if state.water_timer >= state.water_ticks:
			state.water_timer = 0
			state.water_row -= 1
			events.append({ "type": "water_rose", "row": state.water_row })
	if state.hero_in_water():
		HeroRules.kill_hero(state, "water", events)


## Rows of dry zone left under the hero (the shake grows as this shrinks); -1 = not in the zone.
static func rows_left(state: SimState) -> int:
	var hero := state.hero.cell
	if not state.water_running or hero.x < state.water_zone.position.x or hero.x >= state.water_zone.end.x \
			or hero.y < state.water_zone.position.y:
		return -1
	return state.water_row - hero.y
