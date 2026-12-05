extends TestCase
## The ending sequence (scripts/ui/ending.gd) and its choice overlay (EndingChoice).

const ENDING := preload("res://scripts/ui/ending.gd")


func test_clips_are_read_as_ogv_with_the_briefs_names() -> void:
	assert_eq(ENDING.video_path("ending_part1"), "res://assets/story/videos/end/ending_part1.ogv", "part 1")
	assert_eq(ENDING.ENDINGS["overwrite"], "ending_overwrite", "overwrite ending")
	assert_eq(ENDING.ENDINGS["restore"], "ending_restore", "restore ending")


func test_buttons_sit_where_the_brief_says() -> void:
	assert_eq(EndingChoice.button_rect(0), Rect2(200, 572, 400, 96), "OVERWRITE: centre (400, 620), 400 x 96")
	assert_eq(EndingChoice.button_rect(1), Rect2(680, 572, 400, 96), "RESTORE: centre (880, 620), 400 x 96")
	assert_eq(EndingChoice.BUTTONS[0]["id"], "overwrite", "new hero on the left")
	assert_eq(EndingChoice.BUTTONS[1]["id"], "restore", "old hero on the right")


func test_a_choice_is_reported_after_the_flash() -> void:
	var c := EndingChoice.new()
	Engine.get_main_loop().root.add_child(c)
	var got: Array[String] = []
	c.chosen.connect(func(which: String) -> void: got.append(which))
	assert_eq(c.selected, -1, "nothing selected at first")
	c.accepting = true
	c._press(1)
	c._process(0.016)
	assert_true(got.is_empty(), "the white flash lasts 2 frames")
	c._process(0.016)
	assert_eq(got, ["restore"] as Array[String], "then RESTORE is chosen")
	c.free()


func test_the_intro_film_finishes_at_once_without_its_video() -> void:
	var f := Film.create("res://assets/story/videos/start/missing.ogv")
	Engine.get_main_loop().root.add_child(f)
	var done: Array[bool] = []
	f.finished.connect(func() -> void: done.append(true))
	f._finish()   # what the deferred call does when there is no video
	f._finish()
	assert_eq(done.size(), 1, "finished once")
	assert_true(not f.is_playing(), "nothing plays")
	f.free()
	assert_eq(Film.INTRO, "res://assets/story/videos/start/lost_fragment_intro.ogv", "the intro's .ogv")
