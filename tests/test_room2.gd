extends TestCase
## Room 2 (Ice Hall, Developer guide room 2): the map loads as the guide's table says.


func _load() -> SimState:
	var result := LevelLoader.load_level("room2")
	assert_true(result.ok(), result.error)
	return result.state


func _count_terrain(s: SimState, terrain: SimTypes.Terrain) -> int:
	var n := 0
	for t in s.terrain:
		if t == terrain:
			n += 1
	return n


func test_room2_loads_as_in_the_guide() -> void:
	var s := _load()
	assert_eq(Vector2i(s.width, s.height), Vector2i(36, 26), "36 x 26")
	assert_eq(s.theme, "ice", "ice theme")
	assert_eq(s.hero.cell, Vector2i(2, 23), "hero start")
	assert_eq(s.diamonds_total, 16, "16 fragments")
	assert_eq(s.needed(), 16, "every fragment is needed: 16")
	assert_true(s.key_required, "the gate needs the red diamond")
	assert_eq(s.object_at(Vector2i(31, 13)).kind, SimTypes.Kind.CHEST_BLUE, "main chest")
	assert_eq(_count_terrain(s, SimTypes.Terrain.THIN_ICE), 72, "thin ice")
	assert_eq(_count_terrain(s, SimTypes.Terrain.ESCAPE_ICE), 22, "escape path")
	assert_eq(s.get_terrain(Vector2i(13, 2)), SimTypes.Terrain.FROZEN, "old hero")
	assert_eq(s.get_terrain(Vector2i(15, 1)), SimTypes.Terrain.MESSAGE, "message block")
	assert_eq(s.count_objects(SimTypes.Kind.ICICLE), 11, "icicles")
	assert_eq(s.count_objects(SimTypes.Kind.BAT), 3, "bats")
	assert_eq(s.count_objects(SimTypes.Kind.BOULDER), 9, "boulders")
	assert_eq(s.get_floor(Vector2i(17, 0)), SimTypes.Floor.EXIT, "gate")
	assert_eq(s.get_floor(Vector2i(18, 0)), SimTypes.Floor.EXIT, "gate")


func test_icicles_hang_without_filling_their_cell() -> void:
	var s := _load()
	var icicle_cell := Vector2i(15, 21)
	assert_true(s.object_at(icicle_cell) == null, "not in the grid: bats and the hero pass under it")
	assert_true(HeroRules.can_enter(s, icicle_cell), "hero may walk there")


func test_holes_thin_ice_and_the_old_hero_block_the_hero() -> void:
	var s := _load()
	assert_true(not HeroRules.can_enter(s, Vector2i(14, 12)), "thin ice is solid until broken")
	assert_true(HeroRules.can_enter(s, Vector2i(33, 10)), "so can the escape path")
	assert_true(not HeroRules.can_enter(s, Vector2i(13, 2)), "the frozen hero is solid")
	s.set_terrain(Vector2i(14, 12), SimTypes.Terrain.ICE_HOLE)
	assert_true(not HeroRules.can_enter(s, Vector2i(14, 12)), "a hole blocks")
	s.set_terrain(Vector2i(14, 12), SimTypes.Terrain.THIN_ICE_CRACKED)
	assert_true(not HeroRules.can_enter(s, Vector2i(14, 12)), "cracked ice blocks")


func test_room2_follows_room1() -> void:
	assert_eq(LevelController.next_room("room1", Consts.ROOMS, func(id: String) -> bool: return FileAccess.file_exists("res://levels/%s.txt" % id)), "room2", "room 1 exit leads to room 2")


# ---- thin ice, bats, icicles (small maps) ----

func _parse(txt: String) -> SimState:
	var result := LevelLoader.parse("test", txt)
	assert_true(result.ok(), result.error)
	return result.state


func _ticks(s: SimState, n: int, dir: Vector2i = Vector2i.ZERO) -> Array[String]:
	var types: Array[String] = []
	for i in n:
		for e in Sim.tick(s, SimInput.new(dir, dir if i == 0 else Vector2i.ZERO)):
			types.append(e["type"])
	return types


func _events(s: SimState, n: int, dir: Vector2i = Vector2i.ZERO) -> Array[Dictionary]:
	var all: Array[Dictionary] = []
	for i in n:
		all.append_array(Sim.tick(s, SimInput.new(dir)))
	return all


func test_thin_ice_cracks_on_touch_and_breaks_after_a_short_push() -> void:
	var s := _parse("#####\n#PT-#\n#####")
	var events := _hold_into(s, 1)
	assert_eq(s.get_terrain(Vector2i(2, 1)), SimTypes.Terrain.THIN_ICE_CRACKED, "cracked at the first touch")
	assert_true(events.has("thin_ice_cracked"), "thin_ice_cracked")
	assert_eq(s.hero.cell, Vector2i(1, 1), "still blocked")
	events = _hold_into(s, HeroRules.ICE_BREAK_TICKS - 2)
	assert_true(not events.has("thin_ice_broken"), "not yet")
	events = _hold_into(s, 1)
	assert_true(events.has("thin_ice_broken"), "broken after holding ICE_BREAK_TICKS (0.3 s)")
	assert_eq(s.get_terrain(Vector2i(2, 1)), SimTypes.Terrain.NONE, "open floor now")
	assert_eq(s.hero.cell, Vector2i(2, 1), "and the hero walks in")
	assert_true(s.ice_damage.is_empty(), "nothing left to remember")


func test_the_crack_grows_through_three_stages_while_holding() -> void:
	var s := _parse("#####\n#PT-#\n#####")
	var ice := Vector2i(2, 1)
	assert_eq(HeroRules.crack_stage(s, ice), 0, "whole")
	var stages: Array[int] = []
	for i in HeroRules.ICE_BREAK_TICKS - 1:
		_hold_into(s, 1)
		stages.append(HeroRules.crack_stage(s, ice))
	assert_eq(stages, [1, 1, 2, 2, 3] as Array[int], "cracked, then the two bigger cracks")
	assert_eq(HeroRules.crack_stage(s, Vector2i(3, 1)), 0, "not thin ice")


func test_letting_go_keeps_the_crack() -> void:
	var s := _parse("#####\n#PT-#\n#####")
	_hold_into(s, 3)
	assert_eq(HeroRules.crack_stage(s, Vector2i(2, 1)), 2, "half broken")
	_ticks(s, 40)
	assert_eq(HeroRules.crack_stage(s, Vector2i(2, 1)), 2, "still half broken after letting go")
	var events := _hold_into(s, HeroRules.ICE_BREAK_TICKS - 3)
	assert_true(events.has("thin_ice_broken"), "only the rest of the push is needed")


func test_each_tap_cracks_it_one_stage_further() -> void:
	var s := _parse("#####\n#PT-#\n#####")
	var ice := Vector2i(2, 1)
	_tap(s, Vector2i.RIGHT)
	assert_eq(HeroRules.crack_stage(s, ice), 1, "one tap: cracked")
	_tap(s, Vector2i.RIGHT)
	assert_eq(HeroRules.crack_stage(s, ice), 2, "two taps: the bigger crack, kept")
	_tap(s, Vector2i.RIGHT)
	assert_eq(s.get_terrain(ice), SimTypes.Terrain.NONE, "three taps: broken")


## Holds RIGHT for `n` ticks without a fresh press (the key stays down).
func _hold_into(s: SimState, n: int) -> Array[String]:
	var types: Array[String] = []
	for i in n:
		for e in Sim.tick(s, SimInput.new(Vector2i.RIGHT)):
			types.append(e["type"])
	return types


## A quick tap: pressed and released within one tick, then a few idle ticks.
func _tap(s: SimState, dir: Vector2i) -> void:
	Sim.tick(s, SimInput.new(Vector2i.ZERO, dir))
	_ticks(s, 5)

func test_thin_ice_holds_objects_up() -> void:
	var s := _parse("#####\n#PO-#\n#-T-#\n#####")
	_ticks(s, 10)
	assert_eq(s.object_at(Vector2i(2, 1)).kind, SimTypes.Kind.BOULDER, "boulder rests on the thin ice")


func test_bats_fly_up_and_down_and_turn() -> void:
	var s := _parse("#####\n#-A-#\n#---#\n#---#\n#P--#\n#####")
	var bat := s.object_at(Vector2i(2, 1))
	_ticks(s, 1)
	assert_eq(bat.cell, Vector2i(2, 2), "first step down")
	_ticks(s, 2 * BatRules.STEP_TICKS)
	assert_eq(bat.cell, Vector2i(2, 4), "down to the bottom")
	_ticks(s, 2 * BatRules.STEP_TICKS)
	assert_eq(bat.dir, SimTypes.UP, "turned at the wall")
	assert_true(not s.hero_dead, "never touched the hero beside its column")


func test_bat_flies_over_thin_ice_and_bites_once_on_touch() -> void:
	var s := _parse("#####\n#-A-#\n#-T-#\n#-P-#\n#####")
	var events: Array[Dictionary] = []
	for i in 3 * BatRules.STEP_TICKS:
		events = _events(s, 1)
		if not events.is_empty() and events[0]["type"] == "hero_bitten":
			break
	assert_true(events.has({ "type": "hero_bitten", "cell": Vector2i(2, 2), "cause": "bat" }), "bitten: one heart")
	assert_true(not s.hero_dead, "not a death (the controller takes a heart)")
	events = _events(s, SnakeRules.REST_TICKS - 1)
	assert_eq(events.filter(func(e: Dictionary) -> bool: return e["type"] == "hero_bitten").size(), 0, "no second bite while it rests")


func test_bat_does_not_bite_from_two_cells_away() -> void:
	var s := _parse("######\n#-A--#\n#----#\n#----#\n#-P--#\n######")
	var types := _ticks(s, 1 + BatRules.STEP_TICKS)  # cell at (2,3) already, drawn almost at (2,2)
	assert_true(not types.has("hero_bitten"), "not touching yet")


func test_icicle_shakes_then_falls_and_kills_the_hero_below() -> void:
	var s := _parse("#####\n#-V-#\n#---#\n#---#\n#-P-#\n#####")
	var ic := s.objects.values().filter(func(o: SimObject) -> bool: return o.kind == SimTypes.Kind.ICICLE)[0] as SimObject
	var types := _ticks(s, 1)
	assert_true(types.has("icicle_shaking"), "the hero is under it: it shakes")
	_ticks(s, IcicleRules.SHAKE_TICKS - 2)
	assert_eq(ic.cell, Vector2i(2, 1), "still hanging while it shakes")
	var events := _events(s, 2 + 3 * IcicleRules.FALL_TICKS)
	assert_true(events.has({ "type": "hero_bitten", "cell": Vector2i(2, 4), "cause": "icicle" }), "hit: one heart")
	assert_true(not s.hero_dead, "not a death")
	assert_eq(s.count_objects(SimTypes.Kind.ICICLE), 0, "the icicle shattered on him")


func test_stepping_away_while_it_shakes_is_safe() -> void:
	var s := _parse("#####\n#-V-#\n#---#\n#---#\n#-P-#\n#####")
	_ticks(s, 2)
	_ticks(s, Consts.STEP_TICKS, Vector2i.RIGHT)
	var types := _ticks(s, 20)
	assert_true(not types.has("hero_bitten"), "out of the way")
	assert_true(types.has("icicle_shattered"), "it shatters on the floor")
	assert_eq(s.count_objects(SimTypes.Kind.ICICLE), 0, "gone for good")


func test_walking_into_a_hanging_icicle_costs_a_heart() -> void:
	var s := _parse("######\n#P-V-#\n######")
	var types := _ticks(s, 1, Vector2i.RIGHT)
	assert_true(not types.has("hero_bitten"), "one cell away: no hit")
	var events := _events(s, 2 * Consts.STEP_TICKS, Vector2i.RIGHT)
	assert_true(events.has({ "type": "hero_bitten", "cell": Vector2i(3, 1), "cause": "icicle" }), "walked into it: one heart")
	assert_true(not s.hero_dead, "not a death")
	assert_eq(s.count_objects(SimTypes.Kind.ICICLE), 0, "it shattered")


func test_icicle_line_is_blocked_by_walls_snow_and_thin_ice() -> void:
	for between in ["#", ".", "T"]:
		var s := _parse("#####\n#-V-#\n#-%s-#\n#-P-#\n#####" % between)
		var types := _ticks(s, 5)
		assert_true(not types.has("icicle_shaking"), "blocked by '%s'" % between)


func test_icicle_kills_a_bat_below() -> void:
	var s := _parse("#####\n#-V-#\n#---#\n#-A-#\n#-#-#\n#-P-#\n#####")
	s.objects.values().filter(func(o: SimObject) -> bool: return o.kind == SimTypes.Kind.ICICLE)[0].wait = 1
	var types := _ticks(s, 20)
	assert_true(types.has("bat_killed"), "bat killed")
	assert_eq(s.count_objects(SimTypes.Kind.BAT), 0, "bat gone")


func test_icicle_and_boulder_fill_holes() -> void:
	var s := _parse("#####\n#-V-#\n#---#\n#-P-#\n#####")
	s.set_terrain(Vector2i(2, 3), SimTypes.Terrain.ICE_HOLE)
	s.hero.cell = Vector2i(1, 3)
	var ic := s.objects.values().filter(func(o: SimObject) -> bool: return o.kind == SimTypes.Kind.ICICLE)[0] as SimObject
	ic.wait = 1
	var types := _ticks(s, 10)
	assert_true(types.has("hole_filled"), "icicle filled the hole")
	assert_eq(s.get_terrain(Vector2i(2, 3)), SimTypes.Terrain.NONE, "floor again")
	s = _parse("#####\n#-O-#\n#---#\n#P--#\n#####")
	s.set_terrain(Vector2i(2, 3), SimTypes.Terrain.ICE_HOLE)
	types = _ticks(s, 12)
	assert_true(types.has("hole_filled"), "boulder filled the hole")
	assert_eq(s.count_objects(SimTypes.Kind.BOULDER), 0, "boulder used up")


func test_falling_boulder_kills_a_bat() -> void:
	var s := _parse("#####\n#-O-#\n#-.-#\n#-A-#\n#-#-#\n#P--#\n#####")
	s.set_terrain(Vector2i(2, 2), SimTypes.Terrain.NONE)
	var types := _ticks(s, 6)
	assert_true(types.has("bat_killed"), "bat_killed")

# ---- red-diamond escape, frozen old hero ----

func _hold(s: SimState, dir: Vector2i, ticks: int) -> Array[String]:
	var types: Array[String] = []
	for i in ticks:
		for e in Sim.tick(s, SimInput.new(dir)):
			types.append(e["type"])
	return types


func test_escape_path_runs_up_the_shaft_and_left_to_the_last_chamber() -> void:
	var s := _load()
	assert_eq(s.ice_path.size(), 22, "22 escape cells")
	assert_eq(s.ice_path[0], Vector2i(33, 10), "starts at the bottom of the shaft")
	assert_eq(s.ice_path[7], Vector2i(33, 3), "up to row 3")
	assert_eq(s.ice_path[-1], Vector2i(19, 3), "then left to the chamber")
	assert_eq(s.ice_chamber, Rect2i(13, 1, 7, 4), "last chamber")


func test_escape_needs_the_red_diamond() -> void:
	var s := _load()
	s.hero.cell = Vector2i(33, 11)
	s.set_terrain(Vector2i(33, 11), SimTypes.Terrain.NONE)
	var types := _hold(s, Vector2i.UP, 3 * Consts.STEP_TICKS)
	assert_true(not types.has("ice_escape_started"), "no red diamond: the path is just floor")
	assert_eq(s.get_terrain(Vector2i(33, 10)), SimTypes.Terrain.ESCAPE_ICE, "untouched")


func _armed_at_the_shaft() -> SimState:
	var s := _load()
	s.has_key = true
	s.hero.cell = Vector2i(33, 11)
	s.set_terrain(Vector2i(33, 11), SimTypes.Terrain.NONE)
	_ticks(s, 1)
	return s


func test_the_ice_breaks_behind_the_running_hero() -> void:
	var s := _armed_at_the_shaft()
	assert_eq(s.ice_escape, IceEscapeRules.ARMED, "armed by the red diamond")
	var types := _hold(s, Vector2i.UP, 1)
	assert_true(types.has("ice_escape_started"), "starts when he steps onto the path")
	types = _hold(s, Vector2i.UP, 7 * Consts.STEP_TICKS)
	assert_eq(s.hero.cell, Vector2i(33, 3), "ran up the shaft")
	assert_true(types.has("ice_hole_opened"), "holes behind him")
	assert_eq(s.get_terrain(Vector2i(33, 10)), SimTypes.Terrain.ICE_HOLE, "the start is a hole now")
	assert_true(not s.hero_dead, "faster than the front")
	assert_true(not HeroRules.can_enter(s, Vector2i(33, 10)), "no way back (walking into it is a fall)")
	_hold(s, Vector2i.LEFT, 14 * Consts.STEP_TICKS + 2)
	assert_eq(s.ice_escape, IceEscapeRules.DONE, "reached the last chamber: over")
	var front := s.ice_front
	_ticks(s, 3 * s.ice_ticks)
	assert_eq(s.ice_front, front, "the front stopped")


func test_standing_still_on_the_path_falls_in() -> void:
	var s := _armed_at_the_shaft()
	_hold(s, Vector2i.UP, 1)
	var types := _ticks(s, 3 * s.ice_ticks)
	assert_true(s.hero_dead, "the hole opened under him")
	assert_eq(s.death_cause, "fall", "cause")
	assert_true(types.has("hero_died"), "hero_died")


func test_walking_into_a_hole_is_a_death_at_once() -> void:
	var s := _armed_at_the_shaft()
	_hold(s, Vector2i.UP, 3 * s.ice_ticks)
	assert_true(not s.hero_dead, "ran ahead of the front")
	while s.hero.progress > 0:
		_ticks(s, 1)
	var hole := s.hero.cell + Vector2i.DOWN
	while s.get_terrain(hole) != SimTypes.Terrain.ICE_HOLE and not s.hero_dead:
		_ticks(s, 1)
	assert_true(not s.hero_dead, "the hole opened behind him")
	var types := _hold(s, Vector2i.DOWN, 1)
	assert_true(s.hero_dead, "one press into the hole")
	assert_eq(s.death_cause, "fall", "cause")
	assert_eq(s.hero.cell, hole, "drawn in the hole")
	assert_true(types.has("hero_died"), "hero_died")


func test_a_hole_takes_every_heart() -> void:
	var level: LevelController = preload("res://scenes/level/level.tscn").instantiate()
	level.use_builtin_dialog = false
	Engine.get_main_loop().root.add_child(level)
	level.load_room("room2")
	level.skip_intro()
	var start := level.state.hero.cell
	level.state.set_terrain(start + Vector2i.RIGHT, SimTypes.Terrain.ICE_HOLE)
	level.run_tick(SimInput.new(Vector2i.RIGHT, Vector2i.RIGHT))
	assert_true(level.state.hero_dead, "fell in")
	assert_eq(level.lives, 0, "all three hearts at once")
	level._process(Consts.DEATH_FX_TIME + 0.01)
	assert_true(not level.state.hero_dead, "alive again")
	assert_eq(level.get_hero_cell(), start, "back at the start of the room")
	assert_eq(level.lives, SimTypes.LIVES, "full hearts again")
	level.get_parent().remove_child(level)
	level.free()


func test_frozen_old_hero_is_found_once() -> void:
	var s := _load()
	s.hero.cell = Vector2i(14, 2)
	var types := _ticks(s, 2)
	assert_eq(types.count("frozen_hero_found"), 1, "found once")
	types = _ticks(s, 5)
	assert_true(not types.has("frozen_hero_found"), "not again")
	assert_true(s.duplicate_deep().frozen_found, "kept in undo snapshots")

# ---- room 2 ending: the old hero thaws ----

func test_no_thaw_without_the_red_diamond() -> void:
	var s := _load()
	s.hero.cell = Vector2i(14, 2)
	var types := _ticks(s, 5)
	assert_true(not types.has("old_hero_thaw"), "no thaw before the red diamond")
	assert_eq(s.thaw_state, 0, "still frozen")
	assert_eq(s.get_terrain(Vector2i(13, 2)), SimTypes.Terrain.FROZEN, "the ice block stays")


func test_the_red_diamond_thaws_him_once_and_the_gate_waits_for_it() -> void:
	var s := _load()
	assert_eq(s.frozen_cell, Vector2i(13, 2), "the loader knows where he is")
	s.has_key = true
	s.diamonds_collected = s.needed()
	assert_true(not s.exit_ready(), "the gate waits for the thaw")
	s.hero.cell = Vector2i(13, 3)   # any tile next to him
	var types := _ticks(s, 2)
	assert_eq(types.count("frozen_hero_found"), 1, "found (his lines first)")
	assert_eq(types.count("old_hero_thaw"), 1, "the thaw starts")
	assert_eq(s.thaw_state, 1, "thawing")
	types = _ticks(s, 5)
	assert_true(not types.has("old_hero_thaw"), "only once")
	assert_true(not s.exit_open, "closed while he thaws")
	var events: Array[Dictionary] = []
	IceEscapeRules.finish_thaw(s, events)
	assert_eq(s.thaw_state, 2, "thawed")
	assert_eq(s.get_terrain(Vector2i(13, 2)), SimTypes.Terrain.NONE, "the ice block is gone")
	assert_true(s.exit_open, "the gate opens")
	assert_true(events.any(func(e: Dictionary) -> bool: return e["type"] == "exit_opened"), "exit_opened")
	assert_eq(s.duplicate_deep().thaw_state, 2, "kept in snapshots")


func test_thaw_without_every_fragment_keeps_the_gate_closed() -> void:
	var s := _load()
	s.has_key = true
	s.diamonds_collected = s.needed() - 1
	s.hero.cell = Vector2i(14, 2)
	_ticks(s, 2)
	var events: Array[Dictionary] = []
	IceEscapeRules.finish_thaw(s, events)
	assert_true(not s.exit_open, "one fragment missing: still closed")
	s.diamonds_collected += 1
	HeroRules.update_exit(s, events)
	assert_true(s.exit_open, "the last fragment opens it")
