extends TestCase
## HUD bottom right and top: the stone restart button next to pause (one click = the R key, the
## room from its start), and the room gems in the rooms' colours.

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
		texts.append(b.caption if b is StoneButton else b.text)   # stone buttons draw their text (caption)
	assert_eq(texts, [Texts.t("pause_resume"), Texts.t("pause_settings"), Texts.t("pause_main_menu")] as Array[String], "RESUME, SETTINGS, MAIN MENU")
	pause.get_parent().remove_child(pause)
	pause.free()


func test_the_room_gems_are_green_blue_yellow() -> void:
	var main: Node = MAIN.instantiate()
	main.play_intro = false
	Engine.get_main_loop().root.add_child(main)
	var gems: Array = main._hud._gems
	assert_eq(gems.size(), 3, "three rooms, three gems")
	var hues: Array[float] = []
	for g: TextureRect in gems:
		assert_true(g.texture != null, "gem art")
		hues.append(UiKit.main_colour(g.texture.get_image()).h)
	assert_true(hues[0] > 0.25 and hues[0] < 0.45, "first green (%.2f)" % hues[0])
	assert_true(hues[1] > 0.5 and hues[1] < 0.65, "second blue (%.2f)" % hues[1])
	assert_true(hues[2] > 0.1 and hues[2] < 0.18, "third yellow (%.2f)" % hues[2])
	main.get_parent().remove_child(main)
	main.free()
