extends TestCase
## The stone restart button bottom right, next to pause: one click = the R key (the room from its start).

const MAIN := preload("res://scenes/main.tscn")


func test_restart_sits_left_of_pause_and_restarts_the_room() -> void:
	var main: Node = MAIN.instantiate()
	main.play_intro = false   # no intro film, straight to the room
	Engine.get_main_loop().root.add_child(main)
	main._set_screen(null)
	main.state = 2   # ROOM
	main._load_room("room1", true)
	var level: LevelController = main.level
	level.skip_intro()
	var hud: Control = main._hud
	var restart: TextureButton = hud._restart_button
	var pause: TextureButton = hud._pause_button
	assert_true(restart != null and restart.texture_normal != null, "restart button with its art")
	assert_true(restart.position.x + restart.size.x < pause.position.x, "left of pause")
	assert_true(absf((restart.position.y + restart.size.y) - (pause.position.y + pause.size.y)) < 0.5, "on the same bottom line")

	var start := level.state.hero.cell
	level.state.hero.cell = start + Vector2i.RIGHT   # anywhere else
	restart.pressed.emit()
	Input.flush_buffered_events()
	assert_eq(level.state.hero.cell, start, "back at the start of the room")

	main.get_parent().remove_child(main)
	main.free()


func test_the_pause_menu_has_no_restart_any_more() -> void:
	var pause: Control = preload("res://scenes/ui/pause.tscn").instantiate()
	Engine.get_main_loop().root.add_child(pause)
	var texts: Array[String] = []
	for b: Button in pause._buttons:
		texts.append(b.text)
	assert_eq(texts, [Texts.t("pause_resume"), Texts.t("pause_settings"), Texts.t("pause_main_menu")] as Array[String], "RESUME, SETTINGS, MAIN MENU")
	pause.get_parent().remove_child(pause)
	pause.free()
