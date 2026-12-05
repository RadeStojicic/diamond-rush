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
	assert_eq(s.needed(), 15, "15 needed")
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


func _events(s: SimState, n: int) -> Array[Dictionary]:
	var all: Array[Dictionary] = []
	for i in n:
		all.append_array(Sim.tick(s, SimInput.new()))
	return all


func test_thin_ice_cracks_on_touch_and_breaks_after_a_short_push() -> void:
	var s := _parse("#####\n#PT-#\n#####")
	var events := _ticks(s, 1, Vector2i.RIGHT)
	assert_eq(s.get_terrain(Vector2i(2, 1)), SimTypes.Terrain.THIN_ICE_CRACKED, "cracked at the first touch")
	assert_true(events.has("thin_ice_cracked"), "thin_ice_cracked")
	assert_eq(s.hero.cell, Vector2i(1, 1), "still blocked")
	events = _ticks(s, HeroRules.ICE_BREAK_TICKS - 1, Vector2i.RIGHT)
	assert_true(events.has("thin_ice_broken"), "broken after ICE_BREAK_TICKS (0.2 s)")
	assert_eq(s.get_terrain(Vector2i(2, 1)), SimTypes.Terrain.NONE, "open floor now")
	assert_eq(s.hero.cell, Vector2i(2, 1), "and the hero walks in")


func test_letting_go_of_thin_ice_starts_the_push_again() -> void:
	var s := _parse("#####\n#PT-#\n#####")
	_ticks(s, HeroRules.ICE_BREAK_TICKS - 1, Vector2i.RIGHT)
	_ticks(s, 1)
	_ticks(s, HeroRules.ICE_BREAK_TICKS - 1, Vector2i.RIGHT)
	assert_eq(s.get_terrain(Vector2i(2, 1)), SimTypes.Terrain.THIN_ICE_CRACKED, "not broken: the push was interrupted")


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