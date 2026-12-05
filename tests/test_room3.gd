extends TestCase
## Room 3 (pyramid tomb) rules on small maps: cacti, scorpions, sun plates and doors, the mirage,
## the old hero follower and the closing spiked walls (README_LEVEL3 section 4 and 5).


func _parse(map: String, json: String = "") -> SimState:
	var result := LevelLoader.parse("t", map, json)
	assert_true(result.ok(), result.error)
	return result.state


func _run(s: SimState, ticks: int, dir := Vector2i.ZERO) -> Array[String]:
	var types: Array[String] = []
	for i in ticks:
		for e in Sim.tick(s, SimInput.new(dir)):
			types.append(e["type"])
	return types


## Walks one cell in `dir` and stops there (lets go on the last tick of the step).
func _step(s: SimState, dir: Vector2i) -> Array[String]:
	var types: Array[String] = []
	var target := s.hero.cell + dir
	for i in 40:
		if s.hero.cell == target and s.hero.progress == 0:
			break
		var held := Vector2i.ZERO if s.hero.cell == target and s.hero.progress <= 1 else dir
		for e in Sim.tick(s, SimInput.new(held)):
			types.append(e["type"])
	return types


# ---- cactus ----

func test_walking_into_a_cactus_costs_a_heart_and_he_stays() -> void:
	var s := _parse("#####\n#PC-#\n#####")
	var events := _run(s, 10, Vector2i.RIGHT)
	assert_eq(events.count("hero_bitten"), 1, "one hit")
	assert_eq(s.hero.cell, Vector2i(1, 1), "he does not walk in")
	events = _run(s, HeroRules.CACTUS_HURT_TICKS, Vector2i.RIGHT)
	assert_eq(events.count("hero_bitten"), 1, "held against it, it hurts again after a while")


func test_a_falling_boulder_crushes_a_cactus_and_falls_on() -> void:
	var s := _parse("#####\n#-O-#\n#---#\n#-C-#\n#---#\n#P--#\n#####")
	s.object_at(Vector2i(2, 1)).fall_count = 1  # dropped from above
	var events := _run(s, 30)
	assert_true(events.has("cactus_crushed"), "crushed")
	assert_eq(s.count_objects(SimTypes.Kind.CACTUS), 0, "gone")
	assert_true(s.object_at(Vector2i(2, 5)) != null and s.object_at(Vector2i(2, 5)).kind == SimTypes.Kind.BOULDER, "fell on to the floor")


func test_a_resting_boulder_stays_on_a_cactus_and_cannot_be_pushed_into_one() -> void:
	var s := _parse("######\n#-O--#\n#-C--#\n#PCO-#\n######")
	_run(s, 30)
	assert_eq(s.object_at(Vector2i(2, 1)).kind, SimTypes.Kind.BOULDER, "rests on the cactus")
	assert_eq(s.count_objects(SimTypes.Kind.CACTUS), 2, "both cacti still there")


# ---- scorpion ----

func test_a_scorpion_walks_right_on_floor_and_turns_at_sand() -> void:
	var s := _parse("#######\n#Y--.P#\n#######")
	var scorpion := s.object_at(Vector2i(1, 1))
	_run(s, SnakeRules.SCORPION_STEP_TICKS)
	assert_eq(scorpion.cell, Vector2i(2, 1), "one cell right after 6 ticks")
	var turned := false
	for i in SnakeRules.SCORPION_STEP_TICKS * 6:
		Sim.tick(s, SimInput.new())
		assert_true(scorpion.cell.x <= 3, "never into the sand")
		turned = turned or scorpion.dir == Vector2i.LEFT
	assert_true(turned, "turned round at the sand")


func test_a_scorpion_bite_costs_a_heart() -> void:
	var s := _parse("######\n#Y-P-#\n######")
	var bites: Array = []
	for i in 40:
		for e in Sim.tick(s, SimInput.new()):
			if e["type"] == "hero_bitten":
				bites.append(e)
	assert_eq(bites.size(), 1, "bitten once")
	assert_eq(bites[0].get("cause"), "scorpion", "by the scorpion")


func test_a_falling_boulder_kills_a_scorpion() -> void:
	var s := _parse("#####\n#-O-#\n#---#\n#-Y-#\n#P--#\n#####")
	s.object_at(Vector2i(2, 1)).fall_count = 1
	s.object_at(Vector2i(2, 3)).progress = 99  # holds still under the boulder
	var events := _run(s, 20)
	assert_true(events.has("scorpion_killed"), "killed")
	assert_eq(s.count_objects(SimTypes.Kind.SCORPION), 0, "gone")


# ---- sun plates and doors ----

const DOOR_MAP := "#######\n#-W---#\n###M###\n#P----#\n#######"
const DOOR_JSON := '{"doors":[{"x":3,"y":2,"plates":[{"x":2,"y":1}]}]}'


func test_a_door_is_open_only_while_its_plate_is_pressed() -> void:
	var s := _parse(DOOR_MAP, DOOR_JSON)
	assert_eq(s.get_terrain(Vector2i(3, 2)), SimTypes.Terrain.SUN_DOOR, "closed")
	s.mirage_cell = Vector2i(2, 1)  # something stands on the plate
	s.mirage_delay = 0
	var events := _run(s, 1)
	assert_true(events.has("sun_door_opened"), "opened")
	assert_true(HeroRules.can_enter(s, Vector2i(3, 2)), "walkable")
	s.mirage_cell = Vector2i(-1, -1)
	events = _run(s, 1)
	assert_true(events.has("sun_door_closed"), "closed again when it is let go")


func test_a_boulder_resting_on_a_plate_keeps_it_pressed_for_good() -> void:
	var s := _parse("#######\n#-W-O-#\n###M###\n#----P#\n#######", DOOR_JSON)
	s.hero.cell = Vector2i(5, 1)
	for i in 3:
		_step(s, Vector2i.LEFT)  # charge, push it onto the plate
	_run(s, 10)
	assert_true(s.plates_latched.has(Vector2i(2, 1)), "latched")
	assert_eq(s.get_terrain(Vector2i(3, 2)), SimTypes.Terrain.NONE, "the door is open")


func test_a_door_closing_on_the_hero_pushes_him_back() -> void:
	var s := _parse(DOOR_MAP, DOOR_JSON)
	s.hero.cell = Vector2i(3, 3)
	s.plates_latched[Vector2i(2, 1)] = true
	_run(s, 1)
	Sim.tick(s, SimInput.new(Vector2i.UP))
	assert_eq(s.hero.cell, Vector2i(3, 2), "walking into the doorway")
	s.plates_latched.clear()
	_run(s, 1)
	assert_eq(s.hero.cell, Vector2i(3, 3), "pushed back where he came from")
	assert_eq(s.get_terrain(Vector2i(3, 2)), SimTypes.Terrain.SUN_DOOR, "closed")


func test_a_door_that_needs_fragments_stays_shut_and_says_so() -> void:
	var s := _parse("#######\n#-W*--#\n###M###\n#--P--#\n#######",
		'{"doors":[{"x":3,"y":2,"plates":[{"x":2,"y":1}],"fragments":1}]}')
	s.plates_latched[Vector2i(2, 1)] = true
	var events: Array[String] = []
	for e in Sim.tick(s, SimInput.new(Vector2i.UP, Vector2i.UP)):
		events.append(e["type"])
	assert_eq(s.get_terrain(Vector2i(3, 2)), SimTypes.Terrain.SUN_DOOR, "shut without the fragment")
	assert_true(events.has("sun_door_locked"), "the controller is told")
	assert_eq(SunDoorRules.fragments_missing(s, 0), 1, "one missing")
	s.diamonds_collected = 1
	_run(s, 1)
	assert_eq(s.get_terrain(Vector2i(3, 2)), SimTypes.Terrain.NONE, "open with it")


func test_a_door_and_plates_must_belong_together() -> void:
	var no_entry := LevelLoader.parse("t", DOOR_MAP, "")
	assert_true(no_entry.error.contains("no entry"), "a door without JSON: " + no_entry.error)
	var lonely := LevelLoader.parse("t", "#####\n#PW-#\n#####", "")
	assert_true(lonely.error.contains("no door"), "a plate without a door: " + lonely.error)


# ---- mirage ----

func test_the_mirage_stands_where_the_hero_was_and_presses_plates() -> void:
	var s := _parse(DOOR_MAP, '{"doors":[{"x":3,"y":2,"plates":[{"x":2,"y":1}]}],"mirage":{"delay":10,"x":1,"y":1,"w":5,"h":1}}')
	s.hero.cell = Vector2i(2, 1)  # on the plate
	_run(s, 5)
	assert_eq(s.mirage_cell, Vector2i(-1, -1), "not yet: the history is shorter than the delay")
	s.hero.cell = Vector2i(1, 3)  # walks away (out of the zone)
	var events := _run(s, 6)
	assert_eq(s.mirage_cell, Vector2i(2, 1), "the mirage stands on the plate 10 ticks later")
	assert_eq(s.get_terrain(Vector2i(3, 2)), SimTypes.Terrain.NONE, "and holds the door open")
	_run(s, 10)
	assert_eq(s.mirage_cell, Vector2i(-1, -1), "out of the zone it is gone")
	assert_true(events.has("sun_door_opened"), "opened")


# ---- old hero ----

func test_the_old_hero_follows_one_tile_behind_and_undo_takes_him_back() -> void:
	var s := _parse("#######\n#P----#\n#######", '{"follower":{"x":2,"y":1}}')
	s.follower = Vector2i(1, 1)
	var before := s.duplicate_deep()
	_step(s, Vector2i.RIGHT)
	_step(s, Vector2i.RIGHT)
	assert_eq(s.hero.cell, Vector2i(3, 1), "hero")
	assert_eq(s.follower, Vector2i(2, 1), "the old hero one tile behind")
	assert_eq(before.follower, Vector2i(1, 1), "the snapshot keeps his tile")
	assert_true(not s.plates_pressed.has(s.follower), "he never presses plates")


# ---- spiked walls ----

const TRAP_MAP := "#########\n#-------#\n####M####\n#P------#\n#########"
const TRAP_JSON := '{"doors":[{"x":4,"y":2,"plates":[{"x":1,"y":3}]}],"trap":{"x":1,"y":1,"w":7,"h":1,"door":{"x":4,"y":2},"ticks":10}}'


func _trap_state() -> SimState:
	var s := _parse(TRAP_MAP.replace("#P------#", "#W--P---#"), TRAP_JSON)
	s.plates_latched[Vector2i(1, 3)] = true
	_run(s, 1)
	return s


func test_entering_the_floor_slams_the_door_and_starts_the_walls() -> void:
	var s := _trap_state()
	var events := _step(s, Vector2i.UP)
	events.append_array(_step(s, Vector2i.UP))
	assert_eq(s.hero.cell, Vector2i(4, 1), "in")
	assert_true(events.has("trap_started"), "started")
	assert_true(events.has("sun_door_slammed"), "slammed")
	assert_eq(s.get_terrain(Vector2i(4, 2)), SimTypes.Terrain.SUN_DOOR, "shut for good")
	events = _run(s, 10)
	assert_true(events.has("trap_step"), "the walls move")
	assert_eq(s.get_terrain(Vector2i(1, 1)), SimTypes.Terrain.WALL, "the left column is wall")
	assert_eq(s.get_terrain(Vector2i(7, 1)), SimTypes.Terrain.WALL, "the right column is wall")


func test_the_walls_crush_the_hero_in_a_swallowed_column() -> void:
	var s := _trap_state()
	_step(s, Vector2i.UP)
	_step(s, Vector2i.UP)
	_run(s, 30)  # three steps: columns 1-3 and 5-7 gone, the hero stands in column 4
	assert_true(not s.hero_dead, "still alive in the middle")
	_run(s, 10)
	assert_true(s.hero_dead, "crushed when they meet")
	assert_eq(s.death_cause, "spikes", "by the spikes")


func test_the_walls_stop_when_the_room_is_completed_and_swallow_objects() -> void:
	var s := _trap_state()
	s.add_object(SimTypes.Kind.DIAMOND, Vector2i(1, 1))
	_step(s, Vector2i.UP)
	_step(s, Vector2i.UP)
	s.follower = Vector2i(7, 1)  # standing where the right wall comes
	_run(s, 10)
	assert_eq(s.object_at(Vector2i(1, 1)), null, "the fragment is gone")
	assert_eq(s.follower, s.hero.cell, "the old hero jumped to the hero")
	s.completed = true
	var events := _run(s, 30)
	assert_true(events.has("trap_stopped"), "stopped")
	assert_eq(s.trap_step, 1, "no more steps")


# ---- the real room ----

func test_room3_loads_with_its_doors_plates_and_old_hero() -> void:
	var s := LevelLoader.load_level("room3").state
	assert_eq(s.theme, "tomb", "theme")
	assert_eq(s.sun_doors.size(), 2, "doors E and F")
	assert_eq(s.sun_plates.size(), 3, "plates q, r, t")
	assert_eq(s.diamonds_total, 20, "20 fragments")
	assert_eq(s.needed(), 15, "15 needed")
	assert_eq(s.count_objects(SimTypes.Kind.CACTUS), 22, "cacti")
	assert_eq(s.count_objects(SimTypes.Kind.SCORPION), 8, "scorpions")
	assert_eq(s.follower, Vector2i(1, 24), "the old hero left of the hero")
	assert_eq(s.hero.cell, Vector2i(2, 24), "start")
	assert_true(s.key_required, "the green diamond chest")
	var settled := s.duplicate_deep()
	var events := _run(settled, 40)
	assert_true(not events.has("object_landed"), "nothing falls at the start")
