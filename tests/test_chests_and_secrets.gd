extends TestCase
## Chests (gold = diamonds, blue = the room's main diamond) and secret passages (S walls).

const LEVEL_SCENE := preload("res://scenes/level/level.tscn")


func _state(txt: String) -> SimState:
	var result := LevelLoader.parse("t", txt)
	assert_true(result.ok(), result.error)
	return result.state


func _run(s: SimState, ticks: int, input := SimInput.new()) -> Array[Dictionary]:
	var events: Array[Dictionary] = []
	for i in ticks:
		events.append_array(Sim.tick(s, input))
	return events


static func _of_type(events: Array[Dictionary], type: String) -> Array[Dictionary]:
	return events.filter(func(e: Dictionary) -> bool: return e["type"] == type)


func test_chests_count_towards_the_total() -> void:
	var s := _state("#######\n#PG-B*#\n#######")
	assert_eq(s.diamonds_total, SimTypes.GOLD_CHEST_DIAMONDS + SimTypes.BLUE_CHEST_DIAMONDS + 1, "chest contents + loose diamond")
	assert_eq(s.count_objects(SimTypes.Kind.CHEST_GOLD), 1, "gold chest")
	assert_eq(s.count_objects(SimTypes.Kind.CHEST_BLUE), 1, "blue chest")
	assert_true(not s.exit_open, "exit starts closed")


func test_standing_on_a_gold_chest_opens_it_once() -> void:
	var s := _state("#####\n#PG-#\n#####")
	var chest := s.object_at(Vector2i(2, 1))
	var events := _run(s, 2, SimInput.new(Vector2i.RIGHT))
	assert_eq(s.hero.cell, Vector2i(2, 1), "the hero walks onto the chest")
	assert_true(not HeroRules.is_chest_open(chest), "still closed while he is walking onto it")
	events.append_array(_run(s, 20))  # standing on it
	var opened := _of_type(events, "chest_opened")
	assert_eq(opened.size(), 1, "chest_opened once")
	if opened.size() == 1:
		assert_eq(opened[0]["diamonds"], SimTypes.GOLD_CHEST_DIAMONDS, "gold chest holds its diamonds")
	assert_eq(_of_type(events, "diamond_collected").size(), SimTypes.GOLD_CHEST_DIAMONDS, "one diamond_collected per diamond")
	assert_eq(s.diamonds_collected, SimTypes.GOLD_CHEST_DIAMONDS, "counted")
	assert_true(HeroRules.is_chest_open(chest), "open")
	assert_true(s.exit_open, "last diamonds open the exit")
	events.append_array(_run(s, 20, SimInput.new(Vector2i.RIGHT)))
	assert_eq(s.hero.cell, Vector2i(3, 1), "he walks on over it")
	assert_eq(s.object_at(Vector2i(2, 1)), chest, "the chest stays in its cell")
	assert_eq(_of_type(events, "chest_opened").size(), 1, "opens only once")


func test_running_onto_a_chest_stops_on_it() -> void:
	var s := _state("######\n#PG--#\n######")
	var chest := s.object_at(Vector2i(2, 1))
	var events: Array[Dictionary] = []
	var held := SimInput.new(Vector2i.RIGHT)
	held.dir = Vector2i.RIGHT   # the key stays down the whole time
	for i in 60:
		events.append_array(Sim.tick(s, held))
		if not _of_type(events, "chest_opened").is_empty():
			break
	assert_true(HeroRules.is_chest_open(chest), "opened")
	assert_eq(s.hero.cell, Vector2i(2, 1), "stopped on the chest in the tick it opened")
	assert_eq(s.hero.progress, 0, "not already stepping off it")


func test_boulder_rests_on_a_chest_the_hero_stands_on() -> void:
	var s := _state("#####\n#-O-#\n#PG-#\n#####")
	_run(s, 2, SimInput.new(Vector2i.RIGHT))
	_run(s, Consts.HOLD_TICKS + 20)
	assert_eq(s.hero.cell, Vector2i(2, 2), "on the chest, under the boulder")
	assert_true(not s.hero_dead, "the chest holds the boulder, not the hero")
	assert_eq(s.hero.hold_ticks, 0, "he is not holding it")


func test_blue_chest_holds_the_key_diamond() -> void:
	var s := _state("#####\n#PB-#\n#####")
	var events := _run(s, 20, SimInput.new(Vector2i.RIGHT))
	var opened := _of_type(events, "chest_opened")
	assert_eq(opened.size(), 1, "chest_opened")
	if opened.size() == 1:
		assert_eq(opened[0]["kind"], SimTypes.Kind.CHEST_BLUE, "blue")
		assert_eq(opened[0]["diamonds"], 0, "no fragments inside")
	assert_eq(_of_type(events, "key_collected").size(), 1, "key_collected")
	assert_true(s.has_key, "the hero has the key diamond")
	assert_eq(s.diamonds_collected, 0, "the key is not a fragment")


func test_chests_do_not_fall_and_hold_boulders() -> void:
	var s := _state("#####\n#-O-#\n#-G-#\n#---#\n#P--#\n#####")
	_run(s, 40)
	assert_eq(s.object_at(Vector2i(2, 2)).kind, SimTypes.Kind.CHEST_GOLD, "chest stays")
	assert_eq(s.object_at(Vector2i(2, 1)).kind, SimTypes.Kind.BOULDER, "boulder rests on it")


func test_chest_comes_back_closed_after_undo() -> void:
	var s := _state("#####\n#PG-#\n#####")
	var before := s.duplicate_deep()
	_run(s, 20, SimInput.new(Vector2i.RIGHT))
	assert_true(HeroRules.is_chest_open(s.object_at(Vector2i(2, 1))), "open")
	assert_true(not HeroRules.is_chest_open(before.object_at(Vector2i(2, 1))), "the snapshot is still closed")
	assert_eq(before.diamonds_collected, 0, "and has no diamonds counted")


func test_secret_wall_opens_the_whole_passage() -> void:
	var s := _state("#######\n#PSS-*#\n##S####\n#######")
	assert_true(HeroRules.can_enter(s, Vector2i(2, 1)), "the hero can walk into a secret wall")
	assert_true(s.is_hidden(Vector2i(4, 1)) and s.is_hidden(Vector2i(5, 1)), "the room behind it starts hidden")
	assert_true(not s.is_hidden(Vector2i(1, 1)), "the hero's side is not hidden")
	var before := s.duplicate_deep()
	var events := _run(s, 8, SimInput.new(Vector2i.RIGHT))
	var found := _of_type(events, "secret_found")
	assert_eq(found.size(), 1, "secret_found once")
	if found.size() == 1:
		assert_eq((found[0]["cells"] as Array).size(), 5, "every connected secret cell + the hidden room")
	for c: Vector2i in [Vector2i(2, 1), Vector2i(3, 1), Vector2i(2, 2)]:
		assert_eq(s.get_terrain(c), SimTypes.Terrain.NONE, "open at %s" % c)
	assert_true(not s.is_hidden(Vector2i(4, 1)) and not s.is_hidden(Vector2i(5, 1)), "the room is uncovered")
	assert_true(before.is_hidden(Vector2i(4, 1)), "undo snapshots keep it hidden")
	_run(s, 40, SimInput.new(Vector2i.RIGHT))
	assert_eq(s.diamonds_collected, 1, "the diamond behind it")


func test_secret_wall_is_solid_for_objects_and_snakes() -> void:
	var s := _state("#####\n#-O-#\n#-S-#\n#---#\n#P--#\n#####")
	_run(s, 40)
	assert_eq(s.object_at(Vector2i(2, 1)).kind, SimTypes.Kind.BOULDER, "a boulder does not fall into it")
	var snake := _state("######\n#S-E-#\n######\n#P---#\n######")
	var obj := snake.object_at(Vector2i(3, 1))
	_run(snake, 7 * 6)
	assert_true(obj.cell.x >= 2, "the snake turns at the secret wall")


func test_renderer_hides_the_secret_and_draws_chests() -> void:
	var level: LevelController = LEVEL_SCENE.instantiate()
	Engine.get_main_loop().root.add_child(level)
	level.load_room("room1")
	level.state = _state("######\n######\n#S####\n#P-G-#\n######")
	var renderer: LevelRenderer = level.get_node("World")
	renderer.rebuild(level.state)
	renderer.draw(level.state, 0.0)
	assert_eq(renderer.terrain_tile_name(Vector2i(1, 2)), "secret", "a cracked wall")
	assert_eq(renderer.terrain_tile_name(Vector2i(1, 0)), "wall_top", "top row keeps its grassy top")
	assert_eq(renderer.terrain_tile_name(Vector2i(2, 2)), "wall", "a plain wall next to it (no top: wall above)")

	var chest := level.state.object_at(Vector2i(3, 3))
	var sprite := level.get_node("World/Objects/Obj%d" % chest.id) as Sprite2D
	var frames := renderer.theme_art().chest_frames
	assert_eq(sprite.texture, frames[0], "closed chest art")
	chest.data["open"] = true
	renderer.draw(level.state, 0.0)
	assert_eq(sprite.texture, frames[1], "the opening frame first")
	sprite.set_meta(&"opened_at", -10.0)
	renderer.draw(level.state, 0.0)
	assert_eq(sprite.texture, frames[2], "then open")
	level.get_parent().remove_child(level)
	level.free()
