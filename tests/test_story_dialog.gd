extends TestCase
## Story lines on the message tablet wait for Enter (ENTER prompt), and the game over card.

const LEVEL_SCENE := preload("res://scenes/level/level.tscn")


func test_a_story_line_waits_for_enter_with_a_prompt() -> void:
	var tablet := _make_tablet()
	tablet.show_message("Wait! The temple is waking up.", &"snake", "", Callable(), true)
	_run(tablet, 0.3)  # slid in
	tablet._phase = MessageTablet.Phase.TYPING if tablet._phase == MessageTablet.Phase.SLIDING_IN else tablet._phase
	_run(tablet, 30.0)
	assert_eq(tablet._phase, MessageTablet.Phase.HOLDING, "still there after 30 s: no timer")
	assert_true(tablet._prompt.visible, "ENTER prompt shown")
	tablet.skip()
	assert_eq(tablet._phase, MessageTablet.Phase.SLIDING_OUT, "Enter: on to the next line")
	_free(tablet)


func test_the_prompt_counts_the_story_lines() -> void:
	var tablet := _make_tablet()
	tablet.show_message("Line one.", &"snake", "", Callable(), true, "1/3")
	tablet._phase = MessageTablet.Phase.TYPING
	_run(tablet, 3.0)
	assert_true(tablet._prompt.visible, "prompt")
	assert_eq(tablet._prompt_page.text, "1/3", "page count")
	assert_true(tablet._label.size.x < MessageTablet.TEXT_WIDTH, "the text makes room for the prompt")
	_free(tablet)


func test_the_hero_finishes_his_step_and_stands_still_during_a_story() -> void:
	var level: LevelController = LEVEL_SCENE.instantiate()
	Engine.get_main_loop().root.add_child(level)
	level.load_room("room2")
	level.skip_intro()
	level.state.hero.cell = Vector2i(12, 22)
	level.run_tick(SimInput.new(Vector2i.RIGHT, Vector2i.RIGHT))
	assert_true(level.state.hero.progress > 0, "mid-step")
	level._start_dialog(PackedStringArray(["a", "b"]))
	var frozen_water := level.state.water_timer
	for i in 20:
		level._process(0.05)
	assert_eq(level.state.hero.progress, 0, "the step ended")
	assert_eq(LevelRenderer.hero_animation(level.state.hero), &"idle", "idle, not running on the spot")
	assert_eq(level.state.water_timer, frozen_water, "nothing else moved")
	level.dialog_finished()
	level.get_parent().remove_child(level)
	level.free()


func test_an_ordinary_message_still_closes_by_itself_without_a_prompt() -> void:
	var tablet := _make_tablet()
	tablet.show_message("A note on the wall.")
	tablet._phase = MessageTablet.Phase.TYPING
	_run(tablet, MessageTablet.HOLD_TIME + 3.0)
	assert_true(not tablet._prompt.visible, "no prompt")
	assert_eq(tablet._phase, MessageTablet.Phase.SLIDING_OUT, "closed after HOLD_TIME")
	_free(tablet)


## Stacked messages: the first waits for Enter (prompt) while more are queued; the last closes by itself.
func test_stacked_messages_wait_for_enter() -> void:
	var tablet := _make_tablet()
	tablet.show_message("First note.")
	tablet.show_message("Second note.")
	tablet._phase = MessageTablet.Phase.TYPING
	_run(tablet, MessageTablet.HOLD_TIME + 5.0)
	assert_eq(tablet._phase, MessageTablet.Phase.HOLDING, "the first waits while another is queued")
	assert_true(tablet._prompt.visible, "ENTER prompt on a stack")
	tablet.skip()
	assert_eq(tablet._phase, MessageTablet.Phase.SLIDING_OUT, "Enter: slides away")
	tablet._on_slid_out()  # the slide tween does not run here
	assert_eq(tablet.current_text(), "Second note.", "then the next one")
	tablet._phase = MessageTablet.Phase.TYPING
	_run(tablet, MessageTablet.HOLD_TIME + 1.0)
	assert_eq(tablet._phase, MessageTablet.Phase.SLIDING_OUT, "the last closes by itself")
	_free(tablet)


func test_messages_hold_the_shorter_time() -> void:
	assert_eq(MessageTablet.HOLD_TIME, 2.5, "every message holds 2.5 s, face lines too")


func test_a_face_line_waits_for_enter_with_a_page_count() -> void:
	var tablet := _make_tablet()
	tablet.show_line("Wait... someone is frozen!", &"hero_surprised", Callable(), true, "1/3")
	tablet._phase = MessageTablet.Phase.TYPING
	_run(tablet, 10.0)
	assert_eq(tablet._phase, MessageTablet.Phase.HOLDING, "waits")
	assert_true(tablet._prompt.visible, "prompt")
	assert_eq(tablet._prompt_page.text, "1/3", "page count")
	_free(tablet)


func test_game_over_shows_the_try_again_card() -> void:
	var level: LevelController = LEVEL_SCENE.instantiate()
	Engine.get_main_loop().root.add_child(level)
	level.load_room("room2")
	level.skip_intro()
	level._start_again()
	var texts := _card_texts(level)
	assert_true(texts.has("TRY AGAIN") or texts.has(Texts.t("try_again")), "title: %s" % [texts])
	assert_true(texts.has("Back to the start of the room") or texts.has(Texts.t("try_again_start")), "no checkpoint yet: %s" % [texts])
	level.state.hero.cell = Vector2i(11, 22)
	level.run_tick(SimInput.new(Vector2i.RIGHT, Vector2i.RIGHT))
	for i in Consts.STEP_TICKS:
		level.run_tick(SimInput.new())
	level._start_again()
	texts = _card_texts(level)
	assert_true(texts.has("Back to the last checkpoint") or texts.has(Texts.t("try_again_checkpoint")), "after a checkpoint: %s" % [texts])
	level.get_parent().remove_child(level)
	level.free()


func test_the_try_again_card_is_centred_on_screen() -> void:
	var level: LevelController = LEVEL_SCENE.instantiate()
	Engine.get_main_loop().root.add_child(level)
	level.load_room("room2")
	level.skip_intro()
	level._start_again()
	var layer: CanvasLayer = level.get_children().filter(func(n: Node) -> bool: return n is CanvasLayer and (n as CanvasLayer).layer == LevelController.TRY_AGAIN_LAYER)[-1]
	var box: VBoxContainer = layer.find_children("*", "VBoxContainer", true, false)[0]
	box.notification(Container.NOTIFICATION_SORT_CHILDREN)  # lay it out now (normally next frame)
	var screen := level.get_viewport().get_visible_rect()
	for label: Label in box.get_children():
		var rect := label.get_global_rect()
		var centre := rect.position + Vector2(rect.size.x / 2.0, rect.size.y / 2.0)
		assert_true(screen.has_point(centre), "'%s' on screen: %s in %s" % [label.text, rect, screen])
		assert_true(absf(centre.x - screen.get_center().x) < 2.0, "'%s' centred: %s" % [label.text, centre])
	level.get_parent().remove_child(level)
	level.free()


# ---- helpers ----

func _make_tablet() -> MessageTablet:
	var tablet := MessageTablet.new()
	Engine.get_main_loop().root.add_child(tablet)
	return tablet


func _run(tablet: MessageTablet, seconds: float) -> void:
	var t := 0.0
	while t < seconds:
		tablet._process(0.05)
		t += 0.05


func _free(tablet: MessageTablet) -> void:
	tablet.get_parent().remove_child(tablet)
	tablet.free()


## Texts of the newest game over card's labels.
func _card_texts(level: LevelController) -> Array[String]:
	var texts: Array[String] = []
	var layers := level.get_children().filter(func(n: Node) -> bool: return n is CanvasLayer and (n as CanvasLayer).layer == LevelController.TRY_AGAIN_LAYER)
	if layers.is_empty():
		return texts
	for label in (layers[-1] as Node).find_children("*", "Label", true, false):
		texts.append((label as Label).text)
	return texts
