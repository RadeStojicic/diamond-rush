extends TestCase

const FIXTURES := "res://tests/fixtures"

const SAMPLE := "#######\n#P.O*-#\n#..*-X#\n#R-II-#\n#L-IIE#\n#######\n"


func _parse(txt: String, json_text: String = "") -> LevelLoader.Result:
	return LevelLoader.parse("test", txt, json_text)


func _assert_error(result: LevelLoader.Result, fragment: String, label: String) -> void:
	assert_true(not result.ok(), "%s: expected an error" % label)
	assert_true(result.error.contains(fragment), "%s: error '%s' should contain '%s'" % [label, result.error, fragment])


func test_valid_level_loads_layers_and_objects() -> void:
	var result := _parse(SAMPLE)
	assert_true(result.ok(), "unexpected error: " + result.error)
	var s := result.state
	assert_eq(s.room_id, "test", "room_id")
	assert_eq(Vector2i(s.width, s.height), Vector2i(7, 6), "size")
	assert_eq(s.hero.cell, Vector2i(1, 1), "hero")
	assert_eq(s.get_terrain(Vector2i(0, 0)), SimTypes.Terrain.WALL, "wall")
	assert_eq(s.get_terrain(Vector2i(2, 1)), SimTypes.Terrain.DIRT, "vines")
	assert_eq(s.get_terrain(Vector2i(5, 1)), SimTypes.Terrain.NONE, "empty")
	assert_eq(s.get_floor(Vector2i(1, 3)), SimTypes.Floor.ROT_CW, "R")
	assert_eq(s.get_floor(Vector2i(1, 4)), SimTypes.Floor.ROT_CCW, "L")
	assert_eq(s.get_floor(Vector2i(5, 2)), SimTypes.Floor.EXIT, "X")
	assert_eq(s.object_at(Vector2i(3, 1)).kind, SimTypes.Kind.BOULDER, "boulder")
	assert_eq(s.object_at(Vector2i(4, 1)).kind, SimTypes.Kind.DIAMOND, "diamond")
	assert_eq(s.object_at(Vector2i(5, 4)).kind, SimTypes.Kind.SNAKE, "snake")
	assert_eq(s.diamonds_total, 2, "diamonds_total")
	assert_eq(s.diamonds_collected, 0, "diamonds_collected")
	assert_eq(s.exit_open, false, "exit_open")
	assert_eq(s.objects.size(), 5, "object count (O, 2x*, I block, E)")
	assert_eq(s.theme, "jungle", "default theme without JSON")


func test_ice_block_is_one_object_on_four_cells() -> void:
	var s := _parse(SAMPLE).state
	var ice := s.object_at(Vector2i(3, 3))
	assert_eq(ice.kind, SimTypes.Kind.ICE, "ice kind")
	assert_eq(ice.cell, Vector2i(3, 3), "ice top-left")
	assert_eq(ice.footprint, 2, "ice footprint")
	for c: Vector2i in [Vector2i(4, 3), Vector2i(3, 4), Vector2i(4, 4)]:
		assert_eq(s.object_id_at(c), ice.id, "ice cell %s" % c)
	assert_eq(s.count_objects(SimTypes.Kind.ICE), 1, "one ice object")


func test_object_ids_are_row_major_and_deterministic() -> void:
	var a := _parse(SAMPLE).state
	var b := _parse(SAMPLE).state
	assert_eq(a.object_id_at(Vector2i(3, 1)), 0, "first object is the top-left-most")
	for id: int in a.objects:
		assert_eq(b.objects[id].cell, a.objects[id].cell, "object %d" % id)


func test_crlf_and_trailing_blank_lines_are_accepted() -> void:
	var result := _parse(SAMPLE.replace("\n", "\r\n") + "\r\n\r\n")
	assert_true(result.ok(), "unexpected error: " + result.error)
	assert_eq(result.state.height, 6, "height")


func test_any_rectangular_size_is_allowed() -> void:
	var rows := PackedStringArray()
	for y in 36:
		rows.append("P" + "-".repeat(55) if y == 0 else "-".repeat(56))
	var result := _parse("\n".join(rows))
	assert_true(result.ok(), "unexpected error: " + result.error)
	assert_eq(Vector2i(result.state.width, result.state.height), Vector2i(56, 36), "size")


func test_ragged_row_reports_its_line() -> void:
	_assert_error(_parse("#####\n#P--#\n#--#\n#####"), ":3:", "short row")
	_assert_error(_parse("#####\n#P--#\n#####\n\n#####"), ":4:", "blank line inside the level")


func test_unknown_character_reports_line_and_column() -> void:
	var result := _parse("#####\n#P--#\n#-Q-#\n#####")
	_assert_error(result, ":3:3:", "unknown char")
	_assert_error(result, "'Q'", "unknown char names the character")


func test_hero_start_is_required_and_unique() -> void:
	_assert_error(_parse("####\n#--#\n####"), "no hero", "missing P")
	_assert_error(_parse("####\n#PP#\n####"), ":2:3:", "second P")


func test_ice_must_be_exact_2x2() -> void:
	_assert_error(_parse("#####\n#PI-#\n#---#\n#####"), ":2:3:", "single I")
	_assert_error(_parse("#####\n#PII#\n#-I-#\n#####"), ":2:3:", "L-shaped I")
	_assert_error(_parse("######\n#PIII#\n#-III#\n######"), ":2:5:", "3 wide")
	assert_true(_parse("######\n#PIII#\n#-II-#\n######").error.contains(":2:5:"), "leftover I on the right")
	assert_true(_parse("######\n#PII-#\n#-II-#\n######").ok(), "valid 2x2")


func test_empty_level_is_rejected() -> void:
	_assert_error(_parse("\n\n"), "empty", "empty text")


func test_json_sets_theme_messages_and_chambers() -> void:
	var json := '{"theme":"ice","messages":[{"x":0,"y":2,"id":"m1"}],"chambers":[{"x":1,"y":1,"size":4}]}'
	var result := _parse(SAMPLE, json)
	assert_true(result.ok(), "unexpected error: " + result.error)
	var s := result.state
	assert_eq(s.theme, "ice", "theme")
	assert_eq(s.messages[s.index(Vector2i(0, 2))], "m1", "message on wall")
	assert_eq(s.messages[s.index(Vector2i(1, 2))], "", "no message elsewhere")
	assert_eq(s.chambers, [Rect2i(1, 1, 4, 4)] as Array[Rect2i], "chambers")


func test_bad_json_is_rejected_with_a_reason() -> void:
	_assert_error(_parse(SAMPLE, "{ not json"), "invalid JSON", "syntax error")
	_assert_error(_parse(SAMPLE, "[1, 2]"), "top level", "not an object")
	_assert_error(_parse(SAMPLE, '{"theme":"lava"}'), "theme", "unknown theme")
	_assert_error(_parse(SAMPLE, '{"messages":[{"x":2,"y":1,"id":"m"}]}'), "not a wall", "message on vines")
	_assert_error(_parse(SAMPLE, '{"messages":[{"x":9,"y":1,"id":"m"}]}'), "outside", "message out of bounds")
	_assert_error(_parse(SAMPLE, '{"messages":[{"x":0,"y":0}]}'), "messages[0]: id", "message without id")
	_assert_error(_parse(SAMPLE, '{"messages":[{"x":0.5,"y":0,"id":"m"}]}'), "whole numbers", "fractional x")
	_assert_error(_parse(SAMPLE, '{"chambers":[{"x":4,"y":0,"size":4}]}'), "does not fit", "chamber too far right")
	_assert_error(_parse(SAMPLE, '{"chambers":[{"x":0,"y":0,"size":1}]}'), "size", "chamber too small")


func test_load_level_from_files() -> void:
	var result := LevelLoader.load_level("sample", FIXTURES)
	assert_true(result.ok(), "unexpected error: " + result.error)
	var s := result.state
	assert_eq(s.room_id, "sample", "room_id")
	assert_eq(s.hero.cell, Vector2i(1, 1), "hero")
	assert_eq(s.messages[s.index(Vector2i(3, 0))], "test_msg_top", "message from JSON file")
	assert_eq(s.chambers.size(), 1, "chamber from JSON file")


func test_missing_level_file_is_reported() -> void:
	_assert_error(LevelLoader.load_level("does_not_exist", FIXTURES), "not found", "missing file")


func test_file_errors_name_the_file() -> void:
	var result := LevelLoader.parse("x", "#\n##", "", "res://levels/x.txt")
	_assert_error(result, "res://levels/x.txt:2:", "file name and line")
