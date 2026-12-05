class_name FollowerRules
extends RefCounted
## Room 3: the thawed old hero follows one tile behind (README_LEVEL3 section 4). Each time the hero
## starts a step into a new tile, the old hero goes to the tile the hero just left. He has no
## collision and is never hurt (boulders, cacti, scorpions and the spiked walls ignore him), never
## presses plates, and is part of the state, so undo and the death rewind take him back too.
## The renderer fades him over when he has to jump (his tile was blocked, a rewind).


## Called by Sim.tick with the hero's cell from before HeroRules ran.
static func after_hero(state: SimState, hero_before: Vector2i) -> void:
	if state.follower.x < 0 or state.hero.cell == hero_before:
		return
	state.follower = hero_before
