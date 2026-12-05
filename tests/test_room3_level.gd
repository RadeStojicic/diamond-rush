extends TestCase
## Room 3 in the real level scene: the tomb look, plates and the altar gate drawn, the old hero
## only when he thawed in this run (with his line), a spike crush restarting floor 4, door hints.

const LEVEL_SCENE := preload("res://scenes/level/level.tscn")


func _level(with_old_hero: bool) -> LevelController:
	var flags: Dictionary = SaveData.progress.get("flags", {})
	var had: bool = flags.get(LevelController.OLD_HERO_FLAG, false)
	# in memory only: never written to the player's save
	flags[LevelController.OLD_HERO_FLAG] = with_old_hero
	SaveData.progress["flags"] = flags
	var level: LevelController = LEVEL_SCENE.instantiate()
	level.use_builtin_dialog = false
	Engine.get_main_loop().root.add_child(level)
	level.load_room("room3")
	flags[LevelController.OLD_HERO_FLAG] = had
	return level


func _free(level: LevelController) -> void:
	level.get_parent().remove_child(level)
	level.free()


func test_room3_draws_the_tomb() -> void:
	var level := _level(false)
	var world: LevelRenderer = level.get_room_container()
	assert_eq(level.last_error, "", "loads")
	assert_true(world.theme_art().has_tiles, "tomb tiles found")
	assert_eq(world.sun_plate_frame_name(Vector2i(5, 20)), "up", "plate q drawn up")
	assert_true(world.exit_gate_shown(Vector2i(17, 4)), "the altar gate is closed")
	assert_true(world.look_node_count() >= 7, "decor, cave tint, sunbeams and the outline")
	assert_eq(world.terrain_tile_name(Vector2i(17, 2)), "", "the altar stands where the map has wall")
	assert_true(world.gate_center() != null, "the facade gate stands over the altar gate (camera intro)")
	assert_eq(level.get_key_textures().size(), 5, "the green diamond pictures")
	_free(level)


func test_the_old_hero_only_walks_along_after_the_thaw() -> void:
	var level := _level(false)
	assert_eq(level.state.follower, Vector2i(-1, -1), "a debug start: no old hero")
	_free(level)
	level = _level(true)
	assert_eq(level.state.follower, Vector2i(1, 24), "left of the hero")
	var lines: Array = []
	level.dialog_requested.connect(func(l: PackedStringArray) -> void: lines.append(l))
	level.skip_intro()
	level._process(0.016)
	assert_eq(lines.size(), 1, "his line once the player can play")
	assert_eq(lines[0], LevelController.TOMB_START_LINES, "I'm coming with you")
	assert_true(not level.get_text("r3_old_hero_start").begins_with("r3_"), "a real sentence")
	var icons: Dictionary = load("res://scripts/ui/hud.gd").DIALOG_ICONS
	assert_eq(icons.get("r3_old_hero_start"), &"old_hero", "said by the little old hero, not the snake")
	assert_true(ResourceLoader.exists("res://assets/ui/message_tablet/msg_icon_old_hero.png"), "his snake-sized icon")
	var view: CompanionView = (level.get_room_container() as LevelRenderer).companions()
	assert_true(view.old_hero_visible(), "drawn")
	level.dialog_finished()
	_free(level)


func test_the_spiked_walls_cost_a_heart_and_floor_4_starts_again() -> void:
	var level := _level(false)
	level.skip_intro()
	var s := level.state
	# put the hero just inside floor 4 with enough fragments; the door behind him slams
	s.diamonds_collected = 15
	s.hero.cell = Vector2i(24, 9)
	level.run_tick(SimInput.new())
	assert_eq(s.trap_state, SpikeWallRules.RUNNING, "the walls started")
	var started_at := level._trap_state.duplicate_deep()
	for i in s.trap_ticks + 1:
		level.run_tick(SimInput.new())
	assert_true(level.state.hero_dead, "column 24 swallowed him")
	assert_eq(level.get_lives(), SimTypes.LIVES - 1, "one heart")
	level._advance(Consts.DEATH_FX_TIME + 0.1)
	assert_true(not level.state.hero_dead, "alive again")
	assert_eq(level.state.hero.cell, Vector2i(24, 9), "at the start of floor 4")
	assert_eq(level.state.trap_step, 0, "walls back where they started")
	assert_eq(level.state.trap_timer, started_at.trap_timer, "and their timer")
	assert_eq(level.get_lives(), SimTypes.LIVES - 1, "the heart stays lost")
	_free(level)


func test_a_closed_door_says_what_it_needs() -> void:
	var level := _level(false)
	level.skip_intro()
	var shown: Array[String] = []
	var on_shown := func(id: String) -> void: shown.append(id)
	EventBus.message_shown.connect(on_shown)
	level.state.hero.cell = Vector2i(24, 11)
	level.run_tick(SimInput.new(Vector2i.UP, Vector2i.UP))
	assert_eq(shown.size(), 1, "one hint")
	assert_true(shown[0].contains("sealed") or shown[0] == "r3_door_sealed", "sealed: no plates pressed, got %s" % [shown])
	level._door_hint_cooldown = 0.0
	level.state.plates_latched[Vector2i(14, 14)] = true
	level.run_tick(SimInput.new())
	level.run_tick(SimInput.new(Vector2i.UP, Vector2i.UP))
	assert_eq(shown.size(), 2, "a second hint")
	assert_true(shown[1].contains("fragments") or shown[1] == "r3_door_fragments", "plates fine, fragments missing, got %s" % [shown])
	EventBus.message_shown.disconnect(on_shown)
	_free(level)
