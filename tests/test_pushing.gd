extends TestCase
## Pushing boulders (Plan A block 3.2 and the push checklist in section 9).

const R := Vector2i(1, 0)
const L := Vector2i(-1, 0)
const D := Vector2i(0, 1)
const CHARGE := Consts.PUSH_CHARGE_TICKS
const BOULDER := SimTypes.Kind.BOULDER


func _state(txt: String) -> SimState:
	var result := LevelLoader.parse("test", txt)
	assert_true(result.ok(), result.error)
	return result.state


func _hold(s: SimState, dir: Vector2i, n: int, first_is_press: bool = true) -> Array[Dictionary]:
	var all: Array[Dictionary] = []
	for i in n:
		var pressed := dir if (i == 0 and first_is_press) else Vector2i.ZERO
		all.append_array(Sim.tick(s, SimInput.new(dir, pressed)))
	return all


func _kind_at(s: SimState, cell: Vector2i) -> int:
	var obj := s.object_at(cell)
	return obj.kind if obj != null else -1


func test_first_push_needs_the_full_charge() -> void:
	var s := _state("#######\n#PO---#\n#######")
	_hold(s, R, CHARGE - 1)
	assert_eq(_kind_at(s, Vector2i(2, 1)), BOULDER, "not yet after %d attempts" % (CHARGE - 1))
	assert_eq(s.hero.cell, Vector2i(1, 1), "hero waits")
	var events := _hold(s, R, 1, false)
	assert_eq(_kind_at(s, Vector2i(3, 1)), BOULDER, "moves on attempt %d" % CHARGE)
	assert_eq(s.hero.cell, Vector2i(2, 1), "hero moves in the same tick")
	assert_true(events.has({ "type": "boulder_pushed", "from": Vector2i(2, 1), "to": Vector2i(3, 1) }), "boulder_pushed")
	assert_true(events.has({ "type": "hero_moved", "from": Vector2i(1, 1), "to": Vector2i(2, 1) }), "hero_moved")


func test_holding_keeps_pushing_without_waiting() -> void:
	var s := _state("#######\n#PO---#\n#######")
	_hold(s, R, CHARGE)
	_hold(s, R, Consts.STEP_TICKS, false)
	assert_eq(_kind_at(s, Vector2i(4, 1)), BOULDER, "second push right after the first step")
	assert_eq(s.hero.cell, Vector2i(3, 1), "hero follows")


func test_an_idle_tick_restores_the_wait() -> void:
	var s := _state("#######\n#PO---#\n#######")
	_hold(s, R, CHARGE - 2)
	_hold(s, Vector2i.ZERO, 1, false)
	_hold(s, R, CHARGE - 1)
	assert_eq(_kind_at(s, Vector2i(2, 1)), BOULDER, "charge started over")
	_hold(s, R, 1, false)
	assert_eq(_kind_at(s, Vector2i(3, 1)), BOULDER, "pushed after a full new charge")


func test_turning_toward_a_boulder_comes_first() -> void:
	var s := _state("#######\n#-OP--#\n#######")
	_hold(s, L, SimTypes.HERO_TURN_TICKS + CHARGE)
	assert_eq(_kind_at(s, Vector2i(1, 1)), BOULDER, "turn, charge, push left")


func test_no_pushing_up_or_down() -> void:
	var s := _state("####\n#P-#\n#O-#\n#.-#\n####")
	_hold(s, D, 40)
	assert_eq(_kind_at(s, Vector2i(1, 2)), BOULDER, "boulder stays")
	assert_eq(s.hero.cell, Vector2i(1, 1), "hero only turns")
	assert_eq(s.hero.facing, D, "facing down")


func test_cannot_push_into_walls_objects_vines_or_the_exit() -> void:
	for behind in ["#", "O", "*", ".", "X"]:
		var s := _state("######\n#PO%s-#\n######" % behind)
		_hold(s, R, 40)
		assert_eq(_kind_at(s, Vector2i(2, 1)), BOULDER, "blocked by '%s'" % behind)
		assert_eq(s.hero.cell, Vector2i(1, 1), "hero stays ('%s')" % behind)
	# a snake no longer blocks a push: it is crushed (test_a_pushed_boulder_crushes_a_snake_a_bat_and_a_scorpion)


func test_ice_blocks_and_cannot_be_pushed() -> void:
	var s := _state("######\n#PII-#\n#-II-#\n######")
	_hold(s, R, 40)
	assert_eq(s.hero.cell, Vector2i(1, 1), "ice is not pushed")


func test_pushed_boulder_falls_off_a_ledge_when_the_slide_ends() -> void:
	var s := _state("######\n#PO--#\n##.-.#\n#----#\n######")
	_hold(s, R, CHARGE)
	assert_eq(_kind_at(s, Vector2i(3, 1)), BOULDER, "pushed over the gap")
	_hold(s, Vector2i.ZERO, Consts.STEP_TICKS - 1, false)
	assert_eq(_kind_at(s, Vector2i(3, 1)), BOULDER, "still sliding")
	_hold(s, Vector2i.ZERO, 1, false)
	assert_eq(_kind_at(s, Vector2i(3, 2)), BOULDER, "falls as soon as the slide ends")


func test_a_moving_boulder_cannot_be_pushed() -> void:
	var s := _state("#######\n#PO---#\n#######")
	s.object_at(Vector2i(2, 1)).progress = 2  # pretend it is still sliding
	s.object_at(Vector2i(2, 1)).dir = R
	var events := _hold(s, R, 1)
	assert_true(not events.any(func(e: Dictionary) -> bool: return e["type"] == "boulder_pushed"), "no push")
	assert_eq(s.hero.push_charge, CHARGE, "no charge either")


func test_diamonds_are_collected_not_pushed() -> void:
	var s := _state("######\n#P*--#\n######")
	_hold(s, R, 1)
	assert_eq(s.diamonds_collected, 1, "collected on the first tick")


func test_push_animation_while_charging_and_pushing() -> void:
	var s := _state("#######\n#PO---#\n#######")
	_hold(s, R, 2)
	assert_eq(LevelRenderer.hero_animation(s.hero), &"push", "charging")
	_hold(s, R, CHARGE - 2, false)
	assert_eq(LevelRenderer.hero_animation(s.hero), &"push", "pushing")
	_hold(s, Vector2i.ZERO, Consts.STEP_TICKS + 1, false)
	assert_eq(LevelRenderer.hero_animation(s.hero), &"idle", "idle again")


## A pushed boulder crushes an enemy behind it (snake, ice bat, scorpion) like a falling one does,
## and slides into its cell. Each enemy is boxed in, so it waits there while the hero charges.
func test_a_pushed_boulder_crushes_a_snake_a_bat_and_a_scorpion() -> void:
	for c in [["E", "snake_killed"], ["A", "bat_killed"], ["Y", "scorpion_killed"]]:
		var s := _state("#####\n#PO%s#\n#####" % c[0])
		var events := _hold(s, R, CHARGE)
		assert_eq(_kind_at(s, Vector2i(3, 1)), BOULDER, "%s: the boulder slides into its cell" % c[0])
		assert_eq(s.hero.cell, Vector2i(2, 1), "%s: the hero follows the boulder" % c[0])
		assert_true(events.any(func(e: Dictionary) -> bool: return e["type"] == c[1] and e["cell"] == Vector2i(3, 1)), "%s: %s" % [c[0], c[1]])
		assert_true(not s.hero_dead, "%s: the hero is fine" % c[0])


func test_a_cactus_still_blocks_a_push() -> void:
	var s := _state("#####\n#POC#\n#####")
	_hold(s, R, CHARGE * 2)
	assert_eq(_kind_at(s, Vector2i(2, 1)), BOULDER, "the boulder stays")
	assert_eq(SimTypes.Kind.CACTUS, _kind_at(s, Vector2i(3, 1)), "the cactus stays")
