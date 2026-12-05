extends TestCase
## Message blocks ('N'): the hero walks onto them, the text shows every time he arrives
## (message_shown, Developer B's tablet), message_nearby / message_left on walking, undo and restart; solid for objects.

const LEVEL_SCENE := preload("res://scenes/level/level.tscn")

## Corridor with a message block at (3,1); the hero starts at (1,1).
const CORRIDOR := "#######\n#P-N--#\n#######"
const CORRIDOR_JSON := '{"messages":[{"x":3,"y":1,"id":"m"}]}'


func _state() -> SimState:
	var result := LevelLoader.parse("t", CORRIDOR, CORRIDOR_JSON)
	assert_true(result.ok(), result.error)
	return result.state


## Ticks the level until the hero rests on `cell` (walking in `dir`), calling the bubble check
## every tick like _process does.
func _walk_to(level: LevelController, cell: Vector2i, dir: Vector2i) -> void:
	for i in 200:
		if level.state.hero.cell == cell and level.state.hero.progress == 0:
			break
		# press only while standing: a held key chains steps and would walk past `cell`
		level.run_tick(SimInput.new(dir if level.state.hero.progress == 0 else Vector2i.ZERO))
		level._update_message_bubble()
	level._update_message_bubble()


func test_message_block_char_and_style() -> void:
	var map := "#NN#\n#P-#\n####"
	var json := '{"messages":[{"x":1,"y":0,"id":"a","style":"sign"},{"x":2,"y":0,"id":"b"}]}'
	var result := LevelLoader.parse("t", map, json)
	assert_true(result.ok(), result.error)
	var s := result.state
	assert_eq(s.get_terrain(Vector2i(1, 0)), SimTypes.Terrain.MESSAGE, "N is a message block")
	assert_eq(s.message_styles.get("a"), "sign", "style from JSON")
	assert_eq(s.message_styles.get("b"), "paper", "paper by default")
	assert_true(HeroRules.can_enter(s, Vector2i(1, 0)), "the hero can step onto a message block")
	var missing := LevelLoader.parse("t", map, '{"messages":[{"x":1,"y":0,"id":"a"}]}')
	assert_true(missing.error.contains("has no entry"), "an N without a message is an error: " + missing.error)
	var bad := LevelLoader.parse("t", map, '{"messages":[{"x":1,"y":0,"id":"a","style":"stone"},{"x":2,"y":0,"id":"b"}]}')
	assert_true(bad.error.contains("style"), "unknown style is an error: " + bad.error)


func test_nearby_only_on_the_block() -> void:
	var s := _state()
	var expected := { 1: "", 2: "", 3: "m", 4: "", 5: "" }
	for x: int in expected:
		s.hero.cell = Vector2i(x, 1)
		assert_eq(MessageRules.nearby(s), expected[x], "hero at x=%d" % x)


func test_block_is_solid_for_boulders_and_safe_for_the_hero() -> void:
	var s := LevelLoader.parse("t", "#####\n#-O-#\n#PN-#\n#####", '{"messages":[{"x":2,"y":2,"id":"m"}]}').state
	for i in 2:
		Sim.tick(s, SimInput.new(Vector2i.RIGHT))
	for i in Consts.HOLD_TICKS + 20:
		Sim.tick(s, SimInput.new())
	assert_eq(s.hero.cell, Vector2i(2, 2), "on the block, under the boulder")
	assert_eq(s.object_at(Vector2i(2, 1)).kind, SimTypes.Kind.BOULDER, "the boulder rests on the block")
	assert_true(not s.hero_dead, "the hero is not crushed")


func test_room1_message_blocks_can_be_walked_onto() -> void:
	var s := LevelLoader.load_level("room1").state
	var ids: Array[String] = []
	for i in s.messages.size():
		if not s.messages[i].is_empty():
			assert_true(HeroRules.can_enter(s, s.cell_at(i)), "%s at %s is walkable" % [s.messages[i], s.cell_at(i)])
			ids.append(s.messages[i])
	ids.sort()
	assert_eq(ids, ["r1_msg_boulder", "r1_msg_friend", "r1_msg_hero", "r1_msg_start", "r1_msg_stuck", "r1_msg_welcome"] as Array[String], "room1 messages")


func test_controller_signals_on_walk_undo_and_restart() -> void:
	var level: LevelController = LEVEL_SCENE.instantiate()
	Engine.get_main_loop().root.add_child(level)
	level.load_room("room1")
	level.state = _state()
	level._initial = level.state.duplicate_deep()
	level._sync_message()
	var got: Array[String] = []
	var on_near := func(id: String) -> void: got.append("near " + id)
	var on_left := func(id: String) -> void: got.append("left " + id)
	EventBus.message_nearby.connect(on_near)
	EventBus.message_left.connect(on_left)

	_walk_to(level, Vector2i(3, 1), Vector2i.RIGHT)
	_walk_to(level, Vector2i(4, 1), Vector2i.RIGHT)
	assert_eq(got, ["near m", "left m"] as Array[String], "walking over the block")
	got.clear()
	level.undo()
	assert_eq(got, ["near m"] as Array[String], "undo back onto the block")
	got.clear()
	level.restart_room()
	assert_eq(got, ["left m"] as Array[String], "restart away from the block")

	EventBus.message_nearby.disconnect(on_near)
	EventBus.message_left.disconnect(on_left)
	level.get_parent().remove_child(level)
	level.free()


## Ids missing from data/texts.json show the room's own text (levels/room2.json "texts"), never the bare id.
func test_room_texts_fill_in_for_missing_ids() -> void:
	var level: LevelController = LEVEL_SCENE.instantiate()
	Engine.get_main_loop().root.add_child(level)
	var shown: Array[String] = []
	var on_shown := func(id: String) -> void: shown.append(id)
	EventBus.message_shown.connect(on_shown)
	level.load_room("room2")
	for id in ["r2_msg_saved", "r2_escape", "r2_old_hero_0", "r2_old_hero_1", "r2_old_hero_2"]:
		level._show_message(id)
	assert_eq(shown.size(), 5, "all five shown")
	assert_eq(level.get_text("r2_old_hero_0"), "Wait... someone is frozen in the ice!", "get_text reads the room texts too")
	for i in shown.size():
		var text := Texts.t(shown[i])
		assert_true(not text.begins_with("r2_") and text.length() > 10, "a real sentence, got '%s'" % text)
	level._room_texts = {}
	shown.clear()
	level._show_message("m")
	assert_eq(shown, ["m"] as Array[String], "no room text: the id as before")
	EventBus.message_shown.disconnect(on_shown)
	level.get_parent().remove_child(level)
	level.free()


## message_shown (the HUD tablet shows the text) every time the hero arrives on a block, once per visit; not during the
## intro or without input (the title menu runs the room behind it).
func test_message_shown_every_time_the_hero_steps_on_it() -> void:
	var level: LevelController = LEVEL_SCENE.instantiate()
	Engine.get_main_loop().root.add_child(level)
	var shown: Array[String] = []
	var on_shown := func(id: String) -> void: shown.append(id)
	EventBus.message_shown.connect(on_shown)

	level.load_room("room1")
	level.state = _state()
	level._initial = level.state.duplicate_deep()
	level.state.hero.cell = Vector2i(3, 1)  # already on the block
	level._update_message_bubble()
	assert_eq(shown, [] as Array[String], "not during the camera intro")
	level.skip_intro()
	level.set_input_enabled(false)
	level._update_message_bubble()
	assert_eq(shown, [] as Array[String], "not while the player has no control (title menu)")
	level.set_input_enabled(true)
	level._update_message_bubble()
	assert_eq(shown, ["m"] as Array[String], "shown once the player can play")
	for i in 30:
		level.run_tick(SimInput.new())
		level._update_message_bubble()
	assert_eq(shown.size(), 1, "standing still does not repeat it")

	_walk_to(level, Vector2i(4, 1), Vector2i.RIGHT)
	_walk_to(level, Vector2i(3, 1), Vector2i.LEFT)
	assert_eq(shown.size(), 2, "stepping off and on again shows it again")
	_walk_to(level, Vector2i(2, 1), Vector2i.LEFT)
	_walk_to(level, Vector2i(3, 1), Vector2i.RIGHT)
	assert_eq(shown.size(), 3, "every time")

	EventBus.message_shown.disconnect(on_shown)
	level.get_parent().remove_child(level)
	level.free()
