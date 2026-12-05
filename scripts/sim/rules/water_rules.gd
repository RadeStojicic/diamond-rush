class_name WaterRules
extends RefCounted
## Rising water of the escape (Developer guide section 7). Once running, the surface rises one
## row every water_ticks until it covers the top row of the zone; it stays there. Boulders, bushes,
## fragments and the friend snake ignore the water.
##
## The hero in the water (his cell in the zone at or below the surface) loses one heart, like a
## snake bite (hero_bitten, cause "water"), and keeps moving; staying in it hurts again every
## HURT_TICKS. The last heart is a real death (the controller's game over).

## 1.5 s between two hits while the hero stays in the water.
const HURT_TICKS := 30


static func tick(state: SimState, events: Array[Dictionary]) -> void:
	if state.water_hurt > 0:
		state.water_hurt -= 1
	if not state.water_running or state.hero_dead or state.completed:
		return
	if state.water_row > state.water_zone.position.y:
		state.water_timer += 1
		if state.water_timer >= state.water_ticks:
			state.water_timer = 0
			state.water_row -= 1
			events.append({ "type": "water_rose", "row": state.water_row })
	if state.hero_in_water() and state.water_hurt == 0:
		state.water_hurt = HURT_TICKS
		events.append({ "type": "hero_bitten", "cell": state.hero.cell, "cause": "water" })


## Rows of dry zone left under the hero (the shake grows as this shrinks); -1 = not in the zone.
static func rows_left(state: SimState) -> int:
	var hero := state.hero.cell
	if not state.water_running or hero.x < state.water_zone.position.x or hero.x >= state.water_zone.end.x \
			or hero.y < state.water_zone.position.y:
		return -1
	return state.water_row - hero.y