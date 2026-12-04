extends TestCase

const SAMPLE := "#######\n#P.O*-#\n#..*-X#\n#R-II-#\n#L-IIE#\n#######\n"


func _state() -> SimState:
	return LevelLoader.parse("test", SAMPLE).state


func test_duplicate_deep_copies_every_object() -> void:
	var original := _state()
	var copy := original.duplicate_deep()
	assert_eq(copy.objects.size(), original.objects.size(), "object count")
	for id: int in original.objects:
		assert_true(copy.objects[id] != original.objects[id], "object %d must be a new instance" % id)
		assert_eq(copy.objects[id].cell, original.objects[id].cell, "object %d cell" % id)
	assert_true(copy.hero != original.hero, "hero must be a new instance")


func test_changing_the_copy_leaves_the_original_untouched() -> void:
	var original := _state()
	var copy := original.duplicate_deep()

	var boulder := copy.object_at(Vector2i(3, 1))
	copy.move_object(boulder, Vector2i(5, 1))
	boulder.progress = 4
	boulder.data["x"] = 1
	copy.remove_object(copy.object_at(Vector2i(4, 1)))
	copy.hero.cell = Vector2i(2, 2)
	copy.hero.hold_ticks = 10
	copy.set_terrain(Vector2i(2, 1), SimTypes.Terrain.NONE)
	copy.set_floor(Vector2i(5, 2), SimTypes.Floor.NONE)
	copy.messages[0] = "changed"
	copy.chambers.append(Rect2i(0, 0, 2, 2))
	copy.diamonds_collected = 1
	copy.exit_open = true
	copy.tick = 99

	var b := original.object_at(Vector2i(3, 1))
	assert_eq(b.kind, SimTypes.Kind.BOULDER, "boulder still at its cell")
	assert_eq(b.progress, 0, "boulder progress")
	assert_true(b.data.is_empty(), "boulder data")
	assert_eq(original.object_id_at(Vector2i(5, 1)), -1, "grid of original")
	assert_eq(original.object_at(Vector2i(4, 1)).kind, SimTypes.Kind.DIAMOND, "diamond kept")
	assert_eq(original.objects.size(), 5, "object count")
	assert_eq(original.hero.cell, Vector2i(1, 1), "hero cell")
	assert_eq(original.hero.hold_ticks, 0, "hero hold")
	assert_eq(original.get_terrain(Vector2i(2, 1)), SimTypes.Terrain.DIRT, "terrain")
	assert_eq(original.get_floor(Vector2i(5, 2)), SimTypes.Floor.EXIT, "floor")
	assert_eq(original.messages[0], "", "messages")
	assert_eq(original.chambers.size(), 0, "chambers")
	assert_eq(original.diamonds_collected, 0, "diamonds")
	assert_eq(original.exit_open, false, "exit")
	assert_eq(original.tick, 0, "tick")


func test_copy_keeps_counters_and_next_id() -> void:
	var original := _state()
	original.tick = 7
	original.diamonds_collected = 1
	var copy := original.duplicate_deep()
	assert_eq(copy.tick, 7, "tick")
	assert_eq(copy.diamonds_collected, 1, "collected")
	assert_eq(copy.diamonds_total, 2, "total")
	assert_eq(copy.next_id, original.next_id, "next_id")
	assert_eq(copy.add_object(SimTypes.Kind.BOULDER, Vector2i(5, 3)).id, original.next_id, "new id continues")


func test_grid_helpers() -> void:
	var s := _state()
	assert_eq(s.object_id_at(Vector2i(-1, 0)), -1, "outside is -1")
	assert_eq(s.object_at(Vector2i(99, 99)), null, "outside is null")
	assert_eq(s.cell_at(s.index(Vector2i(4, 3))), Vector2i(4, 3), "index round trip")

	var obj := s.add_object(SimTypes.Kind.DIAMOND, Vector2i(5, 3))
	assert_eq(s.object_at(Vector2i(5, 3)), obj, "added")
	s.move_object(obj, Vector2i(2, 3))
	assert_eq(obj.cell, Vector2i(2, 3), "obj.cell moved")
	assert_eq(s.object_id_at(Vector2i(5, 3)), -1, "old cell cleared")
	assert_eq(s.object_at(Vector2i(2, 3)), obj, "new cell")
	s.remove_object(obj)
	assert_eq(s.object_id_at(Vector2i(2, 3)), -1, "removed from grid")
	assert_true(not s.objects.has(obj.id), "removed from objects")


func test_removing_ice_clears_all_four_cells() -> void:
	var s := _state()
	s.remove_object(s.object_at(Vector2i(3, 3)))
	for c: Vector2i in [Vector2i(3, 3), Vector2i(4, 3), Vector2i(3, 4), Vector2i(4, 4)]:
		assert_eq(s.object_id_at(c), -1, "ice cell %s" % c)
