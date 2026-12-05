extends TestCase
## The welcome / controls window (scripts/ui/tutorial_popup.gd, assets/ui/tutorial): once per run,
## after NEW GAME, over room1; the game waits paused under it.

const MAIN := preload("res://scenes/main.tscn")
const TMP := "user://test_tutorial_save.json"


func _with_main(body: Callable) -> void:
	var sd: Node = Engine.get_main_loop().root.get_node("SaveData")
	var old_path: String = sd.save_path
	sd.save_path = TMP
	sd.load_save()
	sd.clear_progress()   # what NEW GAME does
	var main: Node = MAIN.instantiate()
	main.play_intro = false
	Engine.get_main_loop().root.add_child(main)
	main._set_screen(null)
	main._enter_room("room1")
	body.call(main, sd)
	if main._tutorial != null:
		main._tutorial.free()
	main.get_parent().remove_child(main)
	main.free()
	Engine.get_main_loop().paused = false
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TMP))
	sd.save_path = old_path
	sd.load_save()


func test_new_game_shows_it_paused_with_the_hud_buttons_hidden() -> void:
	_with_main(func(main: Node, _sd: Node) -> void:
		assert_true(main.tutorial_due(), "due in room1 of a fresh run")
		main.show_tutorial()
		var popup: TutorialPopup = main._tutorial
		assert_true(popup != null and popup.is_inside_tree(), "window open")
		assert_true(Engine.get_main_loop().paused, "game paused")
		assert_true(popup.layer < main.get_node("HUD").layer, "under the HUD")
		assert_true(not (main._hud._buttons.visible), "restart / pause hidden while it is open")
		assert_true(not (main.tutorial_due()), "not twice"))


func test_closing_unpauses_and_remembers_it_for_the_run() -> void:
	_with_main(func(main: Node, sd: Node) -> void:
		main.show_tutorial()
		main._tutorial.closed.emit()
		assert_true(not (Engine.get_main_loop().paused), "game runs again")
		assert_true(main._hud._buttons.visible, "buttons back")
		assert_true(sd.get_flag("tutorial_seen"), "flag saved")
		assert_true(not (main.tutorial_due()), "CONTINUE, respawn or restart: no window"))


func test_keys_do_nothing_in_the_first_half_second() -> void:
	_with_main(func(main: Node, _sd: Node) -> void:
		main.show_tutorial()
		var popup: TutorialPopup = main._tutorial
		var enter := InputEventAction.new()
		enter.action = &"ui_accept"
		enter.pressed = true
		popup._unhandled_input(enter)
		assert_true(not (popup._closing), "held key from the menu ignored")
		popup._ready_for_input = true
		popup._unhandled_input(enter)
		assert_true(popup._closing, "ENTER closes it"))


func test_not_in_other_rooms() -> void:
	_with_main(func(main: Node, _sd: Node) -> void:
		main._enter_room("room2")
		assert_true(not (main.tutorial_due()), "only room1"))


func test_text_fits_inside_the_window() -> void:
	for lang: String in Texts.LANGUAGES:
		var old := SaveData.language
		SaveData.language = lang
		var popup := TutorialPopup.new()
		Engine.get_main_loop().root.add_child(popup)
		var bottom := 0.0
		for c in popup._root.get_children():
			if c is Label:
				var l := c as Label
				assert_true(l.get_line_count() == l.text.count("\n") + 1, "%s: no extra wrapping in \"%s\"" % [lang, l.text])
				bottom = maxf(bottom, l.position.y + l.get_line_count() * TutorialPopup.LINE_HEIGHT)
		assert_true(bottom < TutorialPopup.ENTER_AT.y, "%s: text ends above ENTER (%d)" % [lang, bottom])
		popup.free()
		SaveData.language = old
