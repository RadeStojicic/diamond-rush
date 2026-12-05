extends TestCase
## The credits roll (scripts/ui/credits.gd) built from assets/ui/credits/credits.txt.

const CREDITS := preload("res://scenes/ui/credits.tscn")


func test_built_from_the_text_file() -> void:
	var c: Control = CREDITS.instantiate()
	Engine.get_main_loop().root.add_child(c)
	var first := c.column.get_child(0) as Label
	assert_eq(first.text, "LOST FRAGMENT", "the title first")
	assert_eq((c.last_line as Label).text, "— THANK YOU FOR REMEMBERING —", "the line that stops in the middle")
	var names: Array[String] = []
	for child in c.column.get_children():
		if child is HBoxContainer:
			names.append((child.get_child(1) as Label).text)
	assert_true(names.has("Nikola Todorović"), "role rows keep š, ć, č")
	assert_true(c.column.position.y >= c.get_viewport_rect().size.y, "starts below the screen")
	c.free()


func test_after_the_ending_the_end_shows_first_and_skipping_waits() -> void:
	var c: Control = CREDITS.instantiate()
	c.from_ending = true
	Engine.get_main_loop().root.add_child(c)
	assert_eq(c.phase, c.Phase.THE_END, "THE END first")
	assert_true(not c.can_skip(), "no skipping in the first 3 s")
	c._time = 3.5
	assert_true(c.can_skip(), "then Esc / click work")
	c.free()
