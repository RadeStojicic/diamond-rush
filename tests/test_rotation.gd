extends TestCase
## Rotation chambers: request, settle wait, data rotation, re-arming, loader checks, controller
## signals and undo (Plan A section 6 checklist).

const LEVEL_SCENE := preload("res://scenes/level/level.tscn")

## The whole inside is one 5x5 chamber at (1,1). Hero at (1,3), R block at (3,3) (the centre).
const ROOM := "#######\n#-----#\n#-----#\n#P-R--#\n#-----#\n#O---*#\n#######"
const ROOM_JSON := '{"chambers":[{"x":1,"y":1,"size":5}]}'
const R_CELL := Vector2i(3, 3)


func _state(txt: String = ROOM, json: String = ROOM_JSON) -> SimState:
	var result := LevelLoader.parse("t", txt, json)
	assert_true(result.ok(), result.error)
	return result.state


## Holds `dir` until the hero rests on `target` (max 200 ticks). Returns every event.
func _walk_to(s: SimState, dir: Vector2i, target: Vector2i) -> Array[Dictionary]:
	var events: Array[Dictionary] = []
	for i in 200:
		if s.hero.cell == target and s.hero.progress == 0:
			break
		events.append_array(Sim.tick(s, SimInput.new(dir)))
	return events


static func _types(events: Array[Dictionary]) -> Array[String]:
	var out: Array[String] = []
	for e in events:
		out.append(e["type"])
	return out


func _layout(s: SimState) -> String:
	var cells := PackedStringArray()
	for obj: SimObject in s.objects.values():
		cells.append("%d:%s@%s" % [obj.id, obj.kind, obj.cell])
	cells.sort()
	return "%s|%s|%s|%s|%s|%s" % [s.terrain.hex_encode(), s.floors.hex_encode(), str(s.grid), str(s.messages), ",".join(cells), s.hero.cell]


func test_sim_formula_matches_grid_math() -> void:
	var grid_math: Node = Engine.get_main_loop().root.get_node("GridMath")
	var origin := Vector2i(4, 7)
	for cw: bool in [true, false]:
		for y in 5:
			for x in 5:
				var c := origin + Vector2i(x, y)
				assert_eq(RotationRules.rotate_cell_in(c, cw, origin, 5), grid_math.rotate_cell_in(c, cw, origin, 5), "cell %s cw=%s" % [c, cw])
	assert_eq(RotationRules.rotate_dir(Vector2i.RIGHT, true), Vector2i.DOWN, "right turns down (cw)")
	assert_eq(RotationRules.rotate_dir(Vector2i.RIGHT, false), Vector2i.UP, "right turns up (ccw)")


func test_four_turns_restore_the_layout() -> void:
	var s := _state("#########\n#-------#\n#.O#*--E#\n#--II---#\n#P-II---#\n#########",
		'{"chambers":[{"x":1,"y":0,"size":5}]}')
	s.messages[s.index(Vector2i(3, 2))] = "m"
	var before := _layout(s)
	for cw: bool in [true, false]:
		for i in 4:
			RotationRules.rotate_chamber(s, s.chambers[0], cw)
			_check_grid_consistent(s)
		assert_eq(_layout(s), before, "4 turns cw=%s" % cw)


func test_one_turn_moves_layers_objects_and_messages() -> void:
	var s := _state("#########\n#-------#\n#.O#*--E#\n#--II---#\n#P-II---#\n#########",
		'{"chambers":[{"x":1,"y":0,"size":5}]}')
	s.messages[s.index(Vector2i(3, 2))] = "m"  # on the wall at (3,2)
	var ice := s.object_at(Vector2i(3, 3))
	var outside_snake := s.object_at(Vector2i(7, 2))
	RotationRules.rotate_chamber(s, s.chambers[0], true)
	# chamber origin (1,0), size 5: local (x,y) -> (4-y, x)
	assert_eq(s.get_terrain(Vector2i(3, 0)), SimTypes.Terrain.DIRT, "vine (1,2) = local (0,2) -> local (2,0) = (3,0)")
	assert_eq(s.get_terrain(Vector2i(1, 2)), SimTypes.Terrain.NONE, "the empty cell (1,3) moved there")
	assert_eq(s.messages[s.index(Vector2i(3, 2))], "m", "the centre cell keeps its message")
	assert_eq(ice.cell, Vector2i(1, 2), "ice keeps a valid 2x2 top-left")
	for c in ice.cells():
		assert_eq(s.object_id_at(c), ice.id, "ice cell %s" % c)
	assert_eq(s.hero.cell, RotationRules.rotate_cell_in(Vector2i(1, 4), true, Vector2i(1, 0), 5), "hero turned with the chamber")
	assert_eq(outside_snake.cell, Vector2i(7, 2), "objects outside stay")
	_check_grid_consistent(s)
	var vine_message := Vector2i(1, 2)
	s.messages[s.index(vine_message)] = "v"
	RotationRules.rotate_chamber(s, s.chambers[0], false)
	assert_eq(s.messages[s.index(RotationRules.rotate_cell_in(vine_message, false, Vector2i(1, 0), 5))], "v", "a message moves with its cell")


func test_stepping_on_r_requests_and_freezes_when_settled() -> void:
	var s := _state()
	var events := _walk_to(s, Vector2i.RIGHT, R_CELL)
	assert_true(_types(events).has("rotation_ready"), "rotation_ready after the step")
	assert_true(s.rot_ready and s.rot_clockwise, "ready, clockwise")
	assert_eq(s.rot_cell, R_CELL, "block cell")
	var tick := s.tick
	assert_eq(Sim.tick(s, SimInput.new(Vector2i.LEFT, Vector2i.LEFT)), [] as Array[Dictionary], "frozen: no events")
	assert_eq(s.tick, tick, "frozen: no tick")
	assert_eq(s.hero.cell, R_CELL, "hero did not move")


func test_after_the_turn_heavy_things_fall_to_the_new_down() -> void:
	var s := _state()
	_walk_to(s, Vector2i.RIGHT, R_CELL)
	var boulder := s.object_at(Vector2i(1, 5))
	RotationRules.apply(s)
	assert_eq(boulder.cell, Vector2i(1, 1), "bottom-left corner -> top-left (cw)")
	assert_eq(s.hero.cell, R_CELL, "hero on the centre block stays put")
	assert_true(not s.rot_ready and s.rot_chamber == -1, "request cleared")
	for i in 3 * Consts.STEP_TICKS:
		Sim.tick(s, SimInput.new())
	assert_true(boulder.cell.y > 1, "boulder falls after the turn (now %s)" % boulder.cell)
	assert_true(not s.hero_dead, "hero alive")


func test_block_rearms_only_after_stepping_off() -> void:
	var s := _state()
	_walk_to(s, Vector2i.RIGHT, R_CELL)
	RotationRules.apply(s)
	for i in 4 * Consts.STEP_TICKS:  # let the boulder settle
		Sim.tick(s, SimInput.new())
	assert_eq(s.rot_chamber, -1, "standing on the block does not rotate again")
	# turning in place on the block does not rotate either
	Sim.tick(s, SimInput.new(Vector2i.UP, Vector2i.UP))
	for i in SimTypes.HERO_TURN_TICKS + 1:
		Sim.tick(s, SimInput.new())
	assert_eq(s.rot_chamber, -1, "turning in place does not rotate")
	var off := R_CELL + Vector2i.RIGHT
	_walk_to(s, Vector2i.RIGHT, off)
	_walk_to(s, Vector2i.LEFT, R_CELL)
	assert_eq(s.rot_chamber, 0, "stepping back on requests a rotation again")


func test_waits_for_a_falling_boulder_inside() -> void:
	var s := _state("#######\n#O----#\n#-----#\n#P-R--#\n#-----#\n#-----#\n#######")
	# the boulder at (1,1) falls as soon as the sim runs; the hero reaches R while it falls
	var events := _walk_to(s, Vector2i.RIGHT, R_CELL)
	assert_true(not _types(events).has("rotation_ready"), "not while the boulder is still falling")
	assert_true(s.rot_chamber == 0 and not s.rot_ready, "requested, waiting")
	var ready := false
	for i in 40:
		if _types(Sim.tick(s, SimInput.new(Vector2i.LEFT))).has("rotation_ready"):
			ready = true
			break
	assert_true(ready, "ready once it has landed")
	assert_eq(s.object_at(Vector2i(1, 5)).kind, SimTypes.Kind.BOULDER, "boulder landed before the turn")
	assert_eq(s.hero.cell, R_CELL, "no input while waiting")


func test_waits_while_something_crosses_the_edge() -> void:
	var s := _state()
	var rect := s.chambers[0]
	assert_true(RotationRules.is_settled(s, rect), "settled at start")
	var outside := s.add_object(SimTypes.Kind.SNAKE, Vector2i(6, 3))  # pretend: in the wall column, just stepped out
	outside.dir = Vector2i.RIGHT
	outside.progress = 3
	assert_true(not RotationRules.is_settled(s, rect), "snake half-way out of the chamber")
	outside.progress = 0
	assert_true(RotationRules.is_settled(s, rect), "snake fully outside")


func test_gives_up_when_it_never_settles() -> void:
	var s := _state()
	var stuck := s.add_object(SimTypes.Kind.SNAKE, Vector2i(6, 3))  # frozen half-way out of the chamber
	stuck.dir = Vector2i.RIGHT
	stuck.progress = 2
	s.rot_chamber = 0
	var events: Array[Dictionary] = []
	for i in RotationRules.ROT_MAX_WAIT_TICKS - 1:
		RotationRules.update(s, events)
	assert_eq(s.rot_chamber, 0, "still waiting")
	RotationRules.update(s, events)
	assert_eq(s.rot_chamber, -1, "request dropped after ROT_MAX_WAIT_TICKS")
	assert_eq(events, [] as Array[Dictionary], "no rotation_ready")


func test_snake_keeps_patrolling_sideways() -> void:
	var s := _state("#######\n#-----#\n#-----#\n#P-R--#\n#-----#\n#E----#\n#######")
	var snake := s.object_at(Vector2i(1, 5))
	snake.dir = Vector2i.RIGHT
	RotationRules.rotate_chamber(s, s.chambers[0], true)
	assert_eq(snake.dir.y, 0, "horizontal after cw (right -> down -> reset)")
	snake.dir = Vector2i.UP
	RotationRules.rotate_chamber(s, s.chambers[0], true)
	assert_eq(snake.dir, Vector2i.RIGHT, "up turns right (cw)")
	assert_eq(snake.progress, 0, "at rest")


func test_r_outside_every_chamber_does_nothing() -> void:
	var s := _state("######\n#P-R-#\n######", "")
	var events := _walk_to(s, Vector2i.RIGHT, Vector2i(3, 1))
	assert_eq(s.rot_chamber, -1, "no chamber, no rotation")
	assert_true(not _types(events).has("rotation_ready"), "no event")


func test_loader_rejects_bad_chambers() -> void:
	var txt := "########\n#P-----#\n#--II--#\n#--II--#\n#------#\n########"
	var overlap := LevelLoader.parse("t", txt, '{"chambers":[{"x":1,"y":1,"size":2},{"x":2,"y":2,"size":2}]}')
	assert_true(not overlap.ok() and overlap.error.contains("overlaps"), "overlap: " + overlap.error)
	var cut_ice := LevelLoader.parse("t", txt, '{"chambers":[{"x":1,"y":1,"size":3}]}')
	assert_true(not cut_ice.ok() and cut_ice.error.contains("crosses the edge"), "ice cut by chamber: " + cut_ice.error)
	assert_true(LevelLoader.parse("t", txt, '{"chambers":[{"x":1,"y":1,"size":4}]}').ok(), "ice fully inside")


func test_sandbox_level_loads() -> void:
	var result := LevelLoader.load_level("sandbox")
	assert_true(result.ok(), result.error)
	if result.ok():
		var s := result.state
		assert_eq(s.chambers.size(), 1, "one chamber")
		assert_eq(RotationRules.chamber_at(s, Vector2i(11, 6)), 0, "R inside the chamber")


# ---- controller: signals, animation, undo ----

func test_controller_plays_warning_turn_finish_and_undo_restores() -> void:
	var level: LevelController = LEVEL_SCENE.instantiate()
	Engine.get_main_loop().root.add_child(level)
	level.load_room("room1")
	level.state = _state()
	var got: Array = []
	var on_warn := func(cell: Vector2i, cw: bool) -> void: got.append(["warning", cell, cw])
	var on_start := func(cw: bool) -> void: got.append(["started", cw, level.state.hero.cell])
	var on_finish := func(cw: bool) -> void: got.append(["finished", cw, level.state.object_at(Vector2i(1, 1)) != null])
	EventBus.rotation_warning.connect(on_warn)
	EventBus.rotation_started.connect(on_start)
	EventBus.rotation_finished.connect(on_finish)

	var before := ""
	for i in 200:
		if level.is_rotating():
			break
		if before.is_empty() and level.state.hero.cell == R_CELL - Vector2i.RIGHT:
			before = _layout(level.state)  # just before the step onto the block
		level.run_tick(SimInput.new(Vector2i.RIGHT))
	assert_true(level.is_rotating(), "rotation requested")
	assert_eq(got, [["warning", R_CELL, true]], "warning first")
	level._process(Consts.ROT_WARN_TIME * 0.5)
	assert_eq(got.size(), 1, "still glowing")
	level._process(Consts.ROT_WARN_TIME * 0.6)
	assert_eq(got.size(), 2, "turn started")
	var pivot := level.get_node_or_null("World/ChamberPivot") as Node2D
	assert_true(pivot != null, "chamber pivot exists while turning")
	level._process(Consts.ROT_TIME * 0.5)
	if pivot != null:
		assert_true(pivot.rotation > 0.1 and pivot.rotation < PI * 0.5, "half-way angle %f" % pivot.rotation)
	level._process(Consts.ROT_TIME * 0.6)
	EventBus.rotation_warning.disconnect(on_warn)
	EventBus.rotation_started.disconnect(on_start)
	EventBus.rotation_finished.disconnect(on_finish)
	assert_eq(got, [["warning", R_CELL, true], ["started", true, R_CELL], ["finished", true, true]], "signal order; data rotated at finish")
	assert_true(not level.is_rotating(), "done")
	assert_true(level.get_node_or_null("World/ChamberPivot") == null, "pivot removed")
	var renderer: LevelRenderer = level.get_node("World")
	assert_eq(renderer.object_sprite_count(), level.state.objects.size(), "sprites back")
	assert_eq(level.get_node("World/Objects").get_child_count(), level.state.objects.size(), "sprites under Objects again")

	level.undo()
	assert_eq(_layout(level.state), before, "one Z undoes the step onto the block and the rotation")
	level.get_parent().remove_child(level)
	level.free()


func _check_grid_consistent(s: SimState) -> void:
	var expected := PackedInt32Array()
	expected.resize(s.width * s.height)
	expected.fill(-1)
	for obj: SimObject in s.objects.values():
		for c in obj.cells():
			expected[s.index(c)] = obj.id
	assert_eq(s.grid, expected, "grid matches the objects")
