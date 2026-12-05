extends TestCase
## Instantiates level.tscn headless and checks the LevelAPI (contract 7.4) and the renderer.

const LEVEL_SCENE := preload("res://scenes/level/level.tscn")


func _make_level() -> LevelController:
	var level: LevelController = LEVEL_SCENE.instantiate()
	Engine.get_main_loop().root.add_child(level)
	return level


func _free_level(level: LevelController) -> void:
	level.get_parent().remove_child(level)
	level.free()


func test_room1_file_is_valid() -> void:
	var result := LevelLoader.load_level("room1")
	assert_true(result.ok(), "room1 must load: " + result.error)
	if result.ok():
		assert_eq(result.state.theme, "jungle", "theme")
		assert_true(result.state.width * Consts.TILE > 1280, "level wider than the screen (camera must scroll)")
		assert_true(result.state.height * Consts.TILE > 720, "level taller than the screen")


func test_level_api_after_load() -> void:
	var level := _make_level()
	level.load_room("room1")
	var expected := LevelLoader.load_level("room1").state
	assert_eq(level.last_error, "", "no load error")
	assert_eq(level.get_hero_cell(), expected.hero.cell, "hero cell")
	assert_eq(level.get_diamonds(), Vector2i(0, expected.needed()), "diamonds: collected, needed")
	assert_eq(level.get_fragments_needed(), expected.needed(), "fragments needed")
	assert_eq(level.get_lives(), SimTypes.LIVES, "full lives")
	assert_true(not level.has_key(), "no key yet")
	assert_eq(level.cell_to_global(Vector2i(2, 3)), Vector2(2.5, 3.5) * Consts.TILE, "cell_to_global")
	assert_eq(level.get_room_container(), level.get_node("World"), "room container")
	assert_true(level.get_hero_node() is AnimatedSprite2D, "hero node")
	assert_eq(level.is_ice_intact(), expected.count_objects(SimTypes.Kind.ICE) > 0, "is_ice_intact matches the level")
	level.state = LevelLoader.parse("ice", "#####\n#PII#\n#-II#\n#####").state
	assert_true(level.is_ice_intact(), "ice intact")
	level.state.remove_object(level.state.object_at(Vector2i(2, 1)))
	assert_true(not level.is_ice_intact(), "ice gone")
	level.set_input_enabled(false)
	assert_eq(level.is_input_enabled(), false, "input disabled")
	level.play_hero_animation("win")
	assert_eq(String((level.get_hero_node() as AnimatedSprite2D).animation), "win", "win animation")
	_free_level(level)


func test_load_room_emits_room_loaded() -> void:
	var level := _make_level()
	var got: Array[String] = []
	var on_loaded := func(id: String) -> void: got.append(id)
	EventBus.room_loaded.connect(on_loaded)
	level.load_room("room1")
	EventBus.room_loaded.disconnect(on_loaded)
	assert_eq(got, ["room1"] as Array[String], "room_loaded")
	_free_level(level)


func test_load_room_three_times_leaves_no_stale_sprites() -> void:
	var level := _make_level()
	for i in 3:
		level.load_room("room1")
	var renderer: LevelRenderer = level.get_node("World")
	assert_eq(renderer.object_sprite_count(), level.state.objects.size(), "one sprite per object")
	assert_eq(level.get_node("World/Objects").get_child_count(), level.state.objects.size(), "no leftover nodes")
	_free_level(level)


func test_room2_escape_path_looks_like_clear_ice_not_cracked() -> void:
	var level := _make_level()
	level.load_room("room2")
	var renderer: LevelRenderer = level.get_node("World")
	assert_eq(renderer.terrain_tile_name(Vector2i(33, 10)), "escape_ice", "the escape path: clear ice, walkable")
	assert_eq(renderer.terrain_tile_name(Vector2i(13, 23)), "thin_ice", "thin ice: a block to break")
	level.state.set_terrain(Vector2i(33, 10), SimTypes.Terrain.THIN_ICE_CRACKED)
	renderer.rebuild(level.state)
	assert_eq(renderer.terrain_tile_name(Vector2i(33, 10)), "thin_ice_cracked", "cracks only once the escape runs")
	_free_level(level)


func test_thin_ice_shows_the_crack_growing_while_the_hero_pushes() -> void:
	var level := _make_level()
	level.load_room("room2")
	var renderer: LevelRenderer = level.get_node("World")
	var ice := Vector2i(13, 23)
	level.state.hero.cell = ice + SimTypes.UP  # standing on (13,22), pressing down into the thin ice
	level.state.hero.progress = 0
	var names: Array[String] = []
	for i in HeroRules.ICE_BREAK_TICKS - 1:
		level.run_tick(SimInput.new(SimTypes.DOWN))
		renderer.draw(level.state, 0.0)
		names.append(renderer.terrain_tile_name(ice))
	assert_eq(names[0], "thin_ice_cracked", "first touch")
	assert_true(names.has("thin_ice_crack_2"), "middle stage: %s" % [names])
	assert_eq(names[-1], "thin_ice_crack_3", "last stage")
	level.run_tick(SimInput.new())
	renderer.draw(level.state, 0.0)
	assert_eq(renderer.terrain_tile_name(ice), "thin_ice_crack_3", "let go: the crack stays")
	_free_level(level)


func test_renderer_draws_terrain_floors_and_objects() -> void:
	var level := _make_level()
	level.load_room("room1")
	var s := level.state
	var renderer: LevelRenderer = level.get_node("World")
	var terrain := renderer.terrain_layer()
	assert_eq(renderer.terrain_tile_name(Vector2i(0, 1)), "wall", "wall with a wall above")
	assert_eq(renderer.terrain_tile_name(Vector2i(1, 0)), "wall_top", "top row: grassy wall top")
	assert_eq(renderer.terrain_tile_name(Vector2i(4, 21)), "wall_message_paper", "paper message wall r1_msg_start")
	assert_eq(renderer.terrain_tile_name(Vector2i(4, 18)), "wall_message_sign", "sign message wall r1_msg_friend")
	assert_eq(renderer.terrain_tile_name(Vector2i(2, 1)), "bush", "vines are bushes")
	for i in s.terrain.size():
		var cell := s.cell_at(i)
		var drawn := terrain.get_cell_source_id(cell) != -1
		if drawn != (s.terrain[i] != SimTypes.Terrain.NONE or s.hidden[i] != 0):  # hidden rooms look like rock
			assert_true(false, "terrain cell %s drawn=%s" % [cell, drawn])
			break
	var gate := level.get_node_or_null("World/Facade/Gate") as Sprite2D
	assert_true(gate != null, "room1 exit is in row 0: temple gate drawn above it")
	assert_true(renderer.level_top() > 0.0, "camera may show the facade")
	for i in s.floors.size():
		if s.floors[i] == SimTypes.Floor.EXIT:
			assert_eq(renderer.floor_layer().get_cell_source_id(s.cell_at(i)), -1, "no exit tile under the gate")
	if gate != null:
		assert_eq(gate.texture, renderer.theme_art().gate_closed, "gate closed")

	# Cutting a vine and opening the exit are picked up on the next draw.
	var vine := s.cell_at(s.terrain.find(SimTypes.Terrain.DIRT))
	s.set_terrain(vine, SimTypes.Terrain.NONE)
	s.exit_open = true
	renderer.draw(s, 0.0)
	assert_eq(terrain.get_cell_source_id(vine), -1, "cut vine erased")
	if gate != null:
		assert_eq(gate.texture, renderer.theme_art().gate_open, "gate open")

	# Object sprites follow the state; removed objects lose their sprite.
	var boulder := s.objects.values()[0] as SimObject
	var sprite := level.get_node("World/Objects/Obj%d" % boulder.id) as Sprite2D
	assert_eq(sprite.position, (Vector2(boulder.cell) + Vector2(0.5, 0.5)) * Consts.TILE, "sprite centred on its cell")
	s.remove_object(boulder)
	renderer.draw(s, 0.0)
	assert_eq(renderer.object_sprite_count(), s.objects.size(), "sprite removed")
	_free_level(level)


func test_restart_room_restores_the_loaded_state() -> void:
	var level := _make_level()
	level.load_room("room1")
	var start := level.get_hero_cell()
	var count := level.state.objects.size()
	level.state.hero.cell = Vector2i(1, 1)
	level.state.remove_object(level.state.objects.values()[0])
	var got: Array[Vector2i] = []
	var on_restart := func(cell: Vector2i) -> void: got.append(cell)
	EventBus.room_restarted.connect(on_restart)
	level.restart_room()
	EventBus.room_restarted.disconnect(on_restart)
	assert_eq(level.get_hero_cell(), start, "hero back at start")
	assert_eq(level.state.objects.size(), count, "objects back")
	assert_eq(got, [start] as Array[Vector2i], "room_restarted")
	_free_level(level)


func test_slide_position_interpolates_toward_the_new_cell() -> void:
	var cell := Vector2i(5, 5)
	var t := float(Consts.TILE)
	assert_eq(LevelRenderer.slide_position(cell, Vector2i.DOWN, 0, 0.0), Vector2(5, 5) * t, "at rest")
	assert_eq(LevelRenderer.slide_position(cell, Vector2i.DOWN, Consts.STEP_TICKS, 0.0), Vector2(5, 4) * t, "step just started")
	assert_eq(LevelRenderer.slide_position(cell, Vector2i.DOWN, 2, 0.0), Vector2(5, 4.5) * t, "half way")
	assert_eq(LevelRenderer.slide_position(cell, Vector2i.RIGHT, 1, 0.5), Vector2(5 - 0.125, 5) * t, "alpha inside the tick")


func test_sim_events_become_eventbus_signals() -> void:
	var level := _make_level()
	level.load_room("room1")
	var start := level.get_hero_cell()
	var moved: Array[Vector2i] = []
	var on_moved := func(from: Vector2i, to: Vector2i) -> void: moved.append_array([from, to])
	EventBus.hero_moved.connect(on_moved)
	level.state.hero.facing = Vector2i.RIGHT
	level.run_tick(SimInput.new(Vector2i.RIGHT, Vector2i.RIGHT))
	EventBus.hero_moved.disconnect(on_moved)
	assert_eq(moved, [start, start + Vector2i.RIGHT] as Array[Vector2i], "hero_moved(from, to)")
	_free_level(level)


func test_hero_animation_follows_movement() -> void:
	var hero := SimHero.new()
	assert_eq(LevelRenderer.hero_animation(hero), &"idle", "idle")
	hero.progress = 2
	hero.dir = Vector2i.LEFT
	assert_eq(LevelRenderer.hero_animation(hero), &"walk", "horizontal")
	hero.dir = Vector2i.UP
	assert_eq(LevelRenderer.hero_animation(hero), &"climb", "vertical")


func test_diamond_and_completion_signals() -> void:
	var level := _make_level()
	level.load_room("room1")
	level.state = LevelLoader.parse("tiny", "#####\n#P*X#\n#####").state
	var got: Array = []
	var on_diamond := func(cell: Vector2i, collected: int, total: int) -> void: got.append(["diamond", cell, collected, total])
	var on_exit := func(cell: Vector2i) -> void: got.append(["exit", cell])
	var on_done := func(id: String) -> void: got.append(["done", id])
	EventBus.diamond_collected.connect(on_diamond)
	EventBus.exit_opened.connect(on_exit)
	EventBus.room_completed.connect(on_done)
	for i in 1 + 2 * Consts.STEP_TICKS:
		level.run_tick(SimInput.new(Vector2i.RIGHT, Vector2i.RIGHT if i == 0 else Vector2i.ZERO))
	EventBus.diamond_collected.disconnect(on_diamond)
	EventBus.exit_opened.disconnect(on_exit)
	EventBus.room_completed.disconnect(on_done)
	assert_eq(got, [["diamond", Vector2i(2, 1), 1, 1], ["exit", Vector2i(3, 1)], ["done", "room1"]], "signals in order")
	assert_eq(level.get_diamonds(), Vector2i(1, 1), "get_diamonds")
	_free_level(level)


func test_crushed_death_freezes_then_restarts_the_room() -> void:
	var level := _make_level()
	level.load_room("room1")
	var start := level.get_hero_cell()
	level.state = LevelLoader.parse("tiny", "###\n#O#\n#-#\n#P#\n###").state
	var got: Array = []
	var on_died := func(cause: String) -> void: got.append(["died", cause])
	var on_restarted := func(cell: Vector2i) -> void: got.append(["restarted", cell])
	EventBus.hero_died.connect(on_died)
	EventBus.room_restarted.connect(on_restarted)
	for i in 1 + Consts.STEP_TICKS:
		level.run_tick(SimInput.new())
	assert_eq(got, [["died", "crushed"]], "hero_died")
	level._process(Consts.DEATH_FX_TIME * 0.5)
	assert_true(level.state.hero_dead, "still frozen during the effect")
	level._process(Consts.DEATH_FX_TIME * 0.6)
	EventBus.hero_died.disconnect(on_died)
	EventBus.room_restarted.disconnect(on_restarted)
	assert_eq(got, [["died", "crushed"], ["restarted", start]], "a boulder death restarts the room after DEATH_FX_TIME")
	assert_true(not level.state.hero_dead, "alive again")
	_free_level(level)
