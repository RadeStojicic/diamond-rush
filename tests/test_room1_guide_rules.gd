extends TestCase
## Rules from the room 1 Developer guide: exit = fragments + key diamond, hidden chest, rotation
## plate outside its room, rising water, the friendly snake.


func _state(txt: String, json := "") -> SimState:
	var result := LevelLoader.parse("t", txt, json)
	assert_true(result.ok(), result.error)
	return result.state


func _run(s: SimState, ticks: int, input := SimInput.new()) -> Array[Dictionary]:
	var events: Array[Dictionary] = []
	for i in ticks:
		if s.rot_ready:
			RotationRules.apply(s)
		events.append_array(Sim.tick(s, input))
	return events


static func _types(events: Array[Dictionary]) -> Array[String]:
	var out: Array[String] = []
	for e in events:
		out.append(e["type"])
	return out


func test_exit_needs_the_fragments_and_the_key_diamond() -> void:
	var s := _state("######\n#P*-X#\n#B####\n######")
	assert_true(s.key_required, "a main chest makes the key required")
	_run(s, 12, SimInput.new(Vector2i.RIGHT))
	assert_eq(s.diamonds_collected, 1, "fragment taken")
	assert_true(not s.exit_open, "still closed without the key")
	var bump := _run(s, 30, SimInput.new(Vector2i.RIGHT))
	assert_true(_types(bump).has("exit_locked"), "walking into the closed gate says so")
	_run(s, 40, SimInput.new(Vector2i.LEFT))
	var events := _run(s, 12, SimInput.new(Vector2i.DOWN))
	assert_true(s.has_key, "key from the main chest")
	assert_true(_types(events).has("exit_opened"), "the key opens the exit")


func test_fragments_needed_is_less_than_all() -> void:
	var s := _state("#######\n#P**-X#\n#######", "{\"fragments_needed\": 1}")
	assert_eq(s.needed(), 1, "1 of 2")
	var events := _run(s, 6, SimInput.new(Vector2i.RIGHT))
	assert_true(s.exit_open, "open after the first fragment")
	var collected := events.filter(func(e: Dictionary) -> bool: return e["type"] == "diamond_collected")
	assert_eq(collected[0]["total"], 1, "the HUD counts towards fragments_needed")


func test_fragments_get_the_ten_shapes_in_reading_order() -> void:
	var s := _state("##############\n#P***********#\n##############")
	assert_eq(s.object_at(Vector2i(2, 1)).data["shape"], 0, "first")
	assert_eq(s.object_at(Vector2i(11, 1)).data["shape"], 9, "tenth")
	assert_eq(s.object_at(Vector2i(12, 1)).data["shape"], 0, "eleventh starts again")


func test_hidden_chest_opens_only_after_it_is_revealed() -> void:
	var s := _state("#####\n#PH-#\n#####")
	var chest := s.object_at(Vector2i(2, 1))
	assert_true(HeroRules.is_chest_hidden(chest), "hidden")
	assert_eq(s.diamonds_total, SimTypes.GOLD_CHEST_DIAMONDS, "its fragments count")
	_run(s, 20, SimInput.new(Vector2i.RIGHT))
	assert_true(not HeroRules.is_chest_open(chest), "a wall does not open")
	assert_eq(s.hero.cell, Vector2i(1, 1), "a hidden chest is a wall: the hero can not get onto it")
	chest.data.erase("hidden")
	_run(s, 1 + Consts.STEP_TICKS, SimInput.new(Vector2i.RIGHT))
	assert_true(HeroRules.is_chest_open(chest), "opens once revealed and the hero stands on it")
	assert_eq(s.diamonds_collected, 3, "3 fragments")


func test_plate_outside_turns_its_room() -> void:
	var json := "{\"chambers\": [{\"x\": 1, \"y\": 1, \"size\": 3, \"plate\": {\"x\": 4, \"y\": 3}}]}"
	var s := _state("#######\n#--#--#\n#--#P-#\n#--#R-#\n#######", json)
	assert_eq(s.plates.get(Vector2i(4, 3), -1), 0, "plate belongs to chamber 0")
	var events := _run(s, 20, SimInput.new(Vector2i.DOWN))
	assert_true(_types(events).has("rotation_ready"), "stepping on the plate turns the room")
	_run(s, 2)
	assert_eq(s.get_terrain(Vector2i(1, 3)), SimTypes.Terrain.WALL, "the wall column is now the bottom row")
	assert_eq(s.hero.cell, Vector2i(4, 3), "the hero stays outside")
	var again := _run(s, 20, SimInput.new(Vector2i.DOWN))
	assert_true(not _types(again).has("rotation_ready"), "standing on it does not turn it again")


func test_rising_water_costs_a_heart_and_the_hero_keeps_moving() -> void:
	var s := _state("#####\n#---#\n#---#\n#P--#\n#####", "{\"water\": {\"x\": 1, \"y\": 1, \"w\": 3, \"h\": 3, \"ticks\": 2}}")
	assert_eq(s.water_row, 4, "dry")
	_run(s, 10)
	assert_eq(s.water_row, 4, "does not rise before the escape starts")
	s.water_running = true
	var before := s.duplicate_deep()
	var events := _run(s, 3)
	assert_eq(s.water_row, 3, "one row per water_ticks")
	assert_true(events.has({ "type": "hero_bitten", "cell": Vector2i(1, 3), "cause": "water" }), "in the water: one heart")
	assert_true(not s.hero_dead, "not a death")
	assert_true(_types(events).has("water_rose"), "water_rose")
	assert_eq(before.water_row, 4, "snapshots keep their water level")
	var moved := false
	for e in _run(s, Consts.STEP_TICKS + 1, SimInput.new(Vector2i.RIGHT)):
		moved = moved or e["type"] == "hero_moved"
	assert_true(moved, "he can still walk in the water")


func test_staying_in_the_water_hurts_again_after_a_while() -> void:
	var s := _state("#####\n#---#\n#---#\n#P--#\n#####", "{\"water\": {\"x\": 1, \"y\": 1, \"w\": 3, \"h\": 3, \"ticks\": 1}}")
	s.water_running = true
	var hits := 0
	for e in _run(s, WaterRules.HURT_TICKS * 2 + 2):
		if e["type"] == "hero_bitten":
			hits += 1
	assert_eq(hits, 3, "a hit at once, then one every HURT_TICKS")


func test_water_stops_at_the_top_of_its_zone() -> void:
	var s := _state("#####\n#-P-#\n#---#\n#---#\n#####", "{\"water\": {\"x\": 1, \"y\": 2, \"w\": 3, \"h\": 2, \"ticks\": 1}}")
	s.water_running = true
	_run(s, 10)
	assert_eq(s.water_row, 2, "stops at the zone top")
	assert_true(not s.hero_dead, "the hero above the zone is safe")


func test_friend_snake_is_freed_by_cutting_a_bush_next_to_it() -> void:
	var s := _state("#######\n#F.---#\n#-P---#\n#######")
	assert_eq(s.friend.state, SimFriend.State.TRAPPED, "trapped")
	assert_true(HeroRules.can_enter(s, Vector2i(1, 1)), "it never blocks the hero")
	var events := _run(s, 10, SimInput.new(Vector2i.UP))
	events.append_array(_run(s, 2))
	assert_true(_types(events).has("friend_freed"), "friend_freed")
	assert_eq(s.friend.state, SimFriend.State.FOLLOW, "follows after the bush next to it is cut")
	_run(s, 30, SimInput.new(Vector2i.RIGHT))
	_run(s, 20)
	assert_eq(s.hero.cell, Vector2i(5, 1), "hero walked to the end")
	assert_true(s.friend.cell.x >= 3 and s.friend.cell.x <= 4, "snake 1-2 cells behind: %s" % s.friend.cell)



## Room 1 without the trap: the snake is freed far from the hidden chest (top left) and the hero
## walks round to the chest another way, never through the trap door.
const NO_TRAP_LEVEL := "############\n#H---------#\n#----------#\n#----------#\n#--------F-#\n#--------.P#\n###KQ#######\n#----------#\n############"
const NO_TRAP_JSON := "{\"friend\": {\"trigger\": {\"x\": 3, \"y\": 5}, \"crack\": {\"x\": 3, \"y\": 6}, \"inside\": {\"x\": 3, \"y\": 7}, \"door\": {\"x\": 4, \"y\": 6}, \"reveal\": {\"x\": 1, \"y\": 1}, \"path\": [[3, 1], [2, 1]]}}"


func test_friend_snake_opens_the_hidden_chest_without_the_trap() -> void:
	var s := _state(NO_TRAP_LEVEL, NO_TRAP_JSON)
	var chest := s.object_at(Vector2i(1, 1))
	assert_true(chest != null and HeroRules.is_chest_hidden(chest), "the chest starts hidden")
	var events := _run(s, 12, SimInput.new(Vector2i.LEFT))   # cuts the bush next to the snake
	assert_eq(s.friend.state, SimFriend.State.FOLLOW, "freed, follows")
	events.append_array(_run(s, 40, SimInput.new(Vector2i.UP)))     # up to the top row
	events.append_array(_run(s, 100, SimInput.new(Vector2i.LEFT)))  # along it to the chest
	events.append_array(_run(s, 60))
	assert_true(_types(events).has("hidden_chest_revealed"), "the snake bit the chest open")
	assert_true(not HeroRules.is_chest_hidden(chest), "the chest shows")
	assert_true(not _types(events).has("door_opened"), "the trap door was never used")
	assert_eq(s.friend.state, SimFriend.State.IDLE, "then it rests")
	assert_eq(s.friend.cell, Vector2i(2, 1), "it bit from the end of its guide path")


func test_friend_snake_keeps_following_away_from_the_hidden_chest() -> void:
	var s := _state(NO_TRAP_LEVEL, NO_TRAP_JSON)
	_run(s, 12, SimInput.new(Vector2i.LEFT))
	_run(s, 60)
	assert_eq(s.friend.state, SimFriend.State.FOLLOW, "still following")
	assert_true(HeroRules.is_chest_hidden(s.object_at(Vector2i(1, 1))), "the chest stays hidden")
