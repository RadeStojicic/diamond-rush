extends TestCase
## Heart chests (level JSON "heart_chests"): a gold chest with a life inside instead of fragments.

const LEVEL_SCENE := preload("res://scenes/level/level.tscn")


func _parse(txt: String, hearts: Array) -> LevelLoader.Result:
	return LevelLoader.parse("t", txt, JSON.stringify({ "heart_chests": hearts }))


func test_each_room_has_one_heart_chest_on_open_floor() -> void:
	for room: String in ["room1", "room2"]:
		var result := LevelLoader.load_level(room)
		assert_true(result.ok(), result.error)
		if not result.ok():
			continue
		var hearts := result.state.objects.values().filter(
			func(o: SimObject) -> bool: return HeroRules.is_heart_chest(o))
		assert_eq(hearts.size(), 1, "%s: one heart chest" % room)


func test_a_heart_chest_holds_no_fragments() -> void:
	var plain := _parse("#####\n#P-*#\n#####", [])
	var with_heart := _parse("#####\n#P-*#\n#####", [{ "x": 2, "y": 1 }])
	assert_true(with_heart.ok(), with_heart.error)
	assert_eq(with_heart.state.diamonds_total, plain.state.diamonds_total, "not in the fragment total")
	var chest := with_heart.state.object_at(Vector2i(2, 1))
	assert_eq(chest.kind, SimTypes.Kind.CHEST_GOLD, "a gold chest")
	assert_true(HeroRules.is_heart_chest(chest), "with a heart")


func test_a_heart_chest_on_a_wall_is_an_error() -> void:
	var result := _parse("#####\n#P-*#\n#####", [{ "x": 0, "y": 1 }])
	assert_true(not result.ok(), "wall rejected")


func test_opening_it_gives_a_heart_not_fragments() -> void:
	var s := _parse("#####\n#P-*#\n#####", [{ "x": 2, "y": 1 }]).state
	var events: Array[Dictionary] = []
	for i in 20:
		events.append_array(Sim.tick(s, SimInput.new(Vector2i.RIGHT if i == 0 else Vector2i.ZERO)))
	var types := events.map(func(e: Dictionary) -> String: return e["type"])
	assert_true(HeroRules.is_chest_open(s.object_at(Vector2i(2, 1))), "opened")
	assert_eq(types.count("heart_found"), 1, "heart_found once")
	assert_eq(types.count("diamond_collected"), 0, "no fragments")
	assert_eq(s.diamonds_collected, 0, "nothing counted")


func test_the_controller_gives_a_life_back_and_a_shield_when_full() -> void:
	var level: LevelController = LEVEL_SCENE.instantiate()
	Engine.get_main_loop().root.add_child(level)
	level.load_room("room1")
	level.skip_intro()
	level.state = _parse("######\n#P--*#\n######", [{ "x": 2, "y": 1 }, { "x": 3, "y": 1 }]).state
	level.get_node("World").rebuild(level.state)
	level.lives = 1
	_walk(level, Vector2i.RIGHT)
	assert_eq(level.lives, 2, "one heart back")
	level.lives = SimTypes.LIVES
	_walk(level, Vector2i.RIGHT)
	assert_eq(level.lives, SimTypes.LIVES + 1, "with every heart full: the shield, a 4th life")
	level.get_parent().remove_child(level)
	level.free()


func test_the_shield_is_one_extra_life_and_breaks_first() -> void:
	var level: LevelController = LEVEL_SCENE.instantiate()
	Engine.get_main_loop().root.add_child(level)
	level.load_room("room1")
	level.skip_intro()
	level.state = _parse("#######
#P---*#
#######", [{ "x": 2, "y": 1 }, { "x": 3, "y": 1 }]).state
	level.get_node("World").rebuild(level.state)
	level.lives = SimTypes.LIVES
	_walk(level, Vector2i.RIGHT)
	_walk(level, Vector2i.RIGHT)
	assert_eq(level.lives, LevelController.MAX_LIVES, "a second chest: still one shield")
	level._emit([{ "type": "hero_bitten", "cause": "snake" }])
	assert_eq(level.lives, SimTypes.LIVES, "a bite breaks the shield, the hearts stay full")
	assert_true(not level.state.hero_dead, "still alive")
	level.get_parent().remove_child(level)
	level.free()


func _walk(level: LevelController, dir: Vector2i) -> void:
	level._lock_time = 0.0
	level.run_tick(SimInput.new(dir, dir))
	for i in Consts.STEP_TICKS + 2:
		level.run_tick(SimInput.new())
