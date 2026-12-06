class_name Sim
extends RefCounted
## One simulation tick (20 Hz). Pure: changes the SimState and returns events, never touches nodes.
##
## Fixed rule order: objects (gravity), then the hero (movement, then the hold timer),
## then icicles, snakes and ice bats. Once the hero is dead the sim is frozen until the controller rewinds.
##
## Events are Dictionaries with a "type" named after the EventBus signal they become:
##   { type: "hero_moved",  from: Vector2i, to: Vector2i }
##   { type: "hero_turned", dir: Vector2i }
##   { type: "dirt_cut",    cell: Vector2i }
##   { type: "boulder_pushed", from: Vector2i, to: Vector2i }
##   { type: "diamond_collected", cell: Vector2i, collected: int, total: int }
##   { type: "exit_opened", cell: Vector2i }       (one per exit tile)
##   { type: "room_completed" }                    (controller adds the room id)
##   { type: "object_landed", cell: Vector2i, kind: SimTypes.Kind }
##   { type: "hero_died",   cause: String }        ("crushed" | "snake" | "fall"; bat, icicle, water only as the last heart)
##   { type: "hero_bitten", cell: Vector2i, cause? }  (snake, bat, icicle or water: costs a life, not a
##                                                 death; cause "bat" / "icicle" / "water", none = snake)
##   { type: "snake_killed", cell: Vector2i }
##   { type: "shield_saved", cell: Vector2i, hero: Vector2i }  (a boulder that would crush the hero
##                                                 shattered on the shield at `cell`; SimState.shield is off)
##   { type: "rotation_ready", cell: Vector2i, clockwise: bool }  (chamber settled; sim frozen)
##   { type: "ice_broken",  cell: Vector2i }       (top-left cell of the 2×2 ice block)
##   { type: "final_diamond_touched" }             (the hero reached the big diamond)
##   { type: "chest_opened", cell: Vector2i, kind: SimTypes.Kind, diamonds: int }
##                                                 (followed by one diamond_collected per diamond)
##   { type: "secret_found", cell: Vector2i, cells: Array[Vector2i] }  (the passage is open now)
##   { type: "key_collected", cell: Vector2i }   (the main chest gave its key diamond)
##   { type: "exit_locked", cell: Vector2i }     (the hero walked into the closed gate)
##   friend snake (FriendRules): friend_freed, friend_crack, door_opening, door_opened,
##     door_slammed, escape_started, friend_cut, friend_bite, hidden_chest_revealed (all with cell)
##   { type: "water_rose", row: int }            (WaterRules; in the water: hero_bitten cause "water")
##   room 2: thin_ice_cracked, thin_ice_broken (HeroRules), icicle_shaking, icicle_shattered,
##     hole_filled (IcicleRules, GravityRules), bat_killed, ice_escape_started, ice_escape_cracked,
##     ice_hole_opened, ice_escape_finished, frozen_hero_found, old_hero_thaw (IceEscapeRules; all with cell);
##     hero_died cause "fall" (the escape's hole opened under him)
##   { type: "checkpoint_reached", cell: Vector2i, index: int }   (CheckpointRules)
##   room 3: hero_bitten cause "cactus" / "scorpion"; cactus_crushed, scorpion_killed (GravityRules);
##     sun_door_locked (HeroRules); sun_plate_pressed, sun_plate_released, sun_door_opened,
##     sun_door_closed (SunDoorRules); trap_started, sun_door_slammed, trap_step { step, left, right },
##     trap_stopped (SpikeWallRules); hero_died cause "spikes"; all with cell unless noted
## LevelController is the only place that turns them into EventBus signals (contract 7.2).
## While a rotation is ready the sim does nothing until RotationRules.apply() is called.


static func tick(state: SimState, input: SimInput) -> Array[Dictionary]:
	var events: Array[Dictionary] = []
	if state.hero_dead or state.rot_ready:
		return events
	state.tick += 1
	GravityRules.tick(state, events)
	var hero_before := state.hero.cell
	HeroRules.tick(state, input, events)
	FollowerRules.after_hero(state, hero_before)
	HeroRules.update_hold(state, events)
	SunDoorRules.tick(state, events)
	SpikeWallRules.tick(state, events)
	CheckpointRules.tick(state, events)
	IcicleRules.tick(state, events)
	SnakeRules.tick(state, events)
	BatRules.tick(state, events)
	FriendRules.tick(state, events)
	WaterRules.tick(state, events)
	IceEscapeRules.tick(state, events)
	RotationRules.update(state, events)
	return events
