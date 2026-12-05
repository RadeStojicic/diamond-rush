extends TestCase
## The designer's break animations (assets/_docs/anims): a bush cut (room 1), a snow drift (room 2)
## and sand (room 3) play 8 frames from the very tile picture, under the hero; the scorpion walks
## through 4 frames only while it steps and lies squashed under a boulder.

const LEVEL_SCENE := preload("res://scenes/level/level.tscn")


func test_every_theme_has_a_break_animation_starting_from_its_tile() -> void:
	for theme in ["jungle", "ice", "tomb"]:
		var art := ThemeArt.for_theme(theme)
		assert_true(not art.break_sets.is_empty(), "%s: break frames found" % theme)
		for frames: Array in art.break_sets:
			assert_eq(frames.size(), ThemeArt.BREAK_FRAMES, "%s: 8 frames" % theme)
	assert_eq(ThemeArt.for_theme("jungle").break_sets.size(), 2, "bush_1 and bush_2")
	assert_eq(ThemeArt.for_theme("ice").break_sets.size(), 2, "snow_1 and snow_2")
	assert_eq(ThemeArt.for_theme("tomb").break_sets.size(), 1, "one sand")


func test_the_cut_bush_plays_its_frames_then_is_floor() -> void:
	var level := _level("room1")
	var world: LevelRenderer = level.get_room_container()
	var s := level.state
	# any bush with open floor beside it and nothing that could fall on either
	var at := _bush_next_to_floor(s)
	assert_true(at[0] != Vector2i(-1, -1), "a bush to cut")
	s.hero.cell = at[0]
	var dir: Vector2i = at[1] - at[0]
	var shown := world.terrain_tile_name(at[1])
	for i in Consts.STEP_TICKS + 1:
		level.run_tick(SimInput.new(dir if i == 0 else Vector2i.ZERO, dir if i == 0 else Vector2i.ZERO))
	assert_eq(s.get_terrain(at[1]), SimTypes.Terrain.NONE, "cut in the sim")
	assert_eq(world.terrain_breaks_playing(), 1, "its break animation plays (was %s)" % shown)
	level.undo()
	assert_eq(world.terrain_breaks_playing(), 0, "undo: the bush is back, no animation over it")
	_free(level)


func test_room3_sand_is_the_new_sand_tile() -> void:
	var art := ThemeArt.for_theme("tomb")
	var tile := load("res://assets/tiles/tomb/tomb_sand.png") as Texture2D
	var first: Texture2D = art.break_frames(Vector2i(4, 2))[0]
	var a := first.get_image()
	var b := tile.get_image()
	a.convert(Image.FORMAT_RGBA8)
	b.convert(Image.FORMAT_RGBA8)
	assert_true(a.get_data() == b.get_data(), "frame 1 is the sand tile")
	assert_eq(art._tile_path("bush", 1), "res://assets/tiles/tomb/tomb_sand.png", "the sand drawn in room 3")


func test_a_scorpion_walks_only_while_it_steps() -> void:
	var art := ThemeArt.for_theme("tomb")
	assert_eq(art.scorpion_frames.size(), 4, "4 walk frames")
	assert_true(art.scorpion_squashed != null, "squashed picture")
	assert_eq(art.scorpion_frame(false, 0.37, 0.2), art.scorpion_frames[0], "standing: frame 1")
	var seen := {}
	for i in 8:
		seen[art.scorpion_frame(true, i * 0.1, 0.0)] = true
	assert_eq(seen.size(), 4, "walking: all four frames")


func test_a_crushed_scorpion_says_which_way_it_faced() -> void:
	# the scorpion is boxed in by walls, the boulder above it falls as soon as the sim runs
	var r := LevelLoader.parse("test", "#####\n#-O-#\n#---#\n##Y##\n#P--#\n#####", "{}")
	assert_true(r.ok(), r.error)
	var s := r.state
	s.object_at(Vector2i(2, 3)).dir = Vector2i.LEFT
	var events: Array[Dictionary] = []
	for i in 40:
		events.append_array(Sim.tick(s, SimInput.new()))
	var killed := events.filter(func(e: Dictionary) -> bool: return e["type"] == "scorpion_killed")
	assert_eq(killed.size(), 1, "crushed")
	assert_eq(killed[0].get("left"), true, "it faced left")


# ---- helpers ----

func _level(room: String) -> LevelController:
	var level: LevelController = LEVEL_SCENE.instantiate()
	level.use_builtin_dialog = false
	Engine.get_main_loop().root.add_child(level)
	level.load_room(room)
	level.skip_intro()
	return level


func _free(level: LevelController) -> void:
	level.get_parent().remove_child(level)
	level.free()


## [open floor cell, the bush cell next to it on the same row] with nothing on either, or [(-1,-1)].
func _bush_next_to_floor(s: SimState) -> Array:
	for y in s.height:
		for x in range(1, s.width - 1):
			var c := Vector2i(x, y)
			if s.get_terrain(c) != SimTypes.Terrain.DIRT or s.object_at(c) != null:
				continue
			if s.object_at(c + Vector2i.UP) != null:
				continue  # nothing that would fall in
			for d: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT]:
				var from := c + d
				if s.in_bounds(from) and HeroRules.can_enter(s, from) and s.get_terrain(from) == SimTypes.Terrain.NONE \
						and s.object_at(from) == null and s.object_at(from + Vector2i.UP) == null \
						and s.get_floor(from) == SimTypes.Floor.NONE:
					return [from, c]
	return [Vector2i(-1, -1), Vector2i(-1, -1)]


# ---- room 3: cactus, sun plate, boulder (README_CACTUS, README_SUN_PLATE, README_BOULDER) ----

func test_room3_uses_the_new_cactus_plate_and_boulder() -> void:
	var art := ThemeArt.for_theme("tomb")
	assert_eq(art.cactus_frames.size(), 1, "one cactus picture")
	assert_true(art.cactus_frames[0].resource_path.ends_with("tomb/cactus.png"), art.cactus_frames[0].resource_path)
	assert_eq(art.cactus_crush.size(), 8, "8 crush frames")
	assert_eq(art.sun_plate_glow.size(), 4, "pressed, glow 1, glow 2, glow 1")
	assert_eq(art.sun_plate_glow[0], art.sun_plate_frames[1], "the loop starts on the pressed picture")
	assert_eq(art.sun_plate_glow[1], art.sun_plate_glow[3], "glow 1 twice")
	assert_true(art.boulders[0].resource_path.ends_with("tomb/tomb_boulder.png"), "the sandstone boulder, uncut")


func test_a_held_plate_glows_and_goes_dark_when_let_go() -> void:
	var level := _level("room3")
	var world: LevelRenderer = level.get_room_container()
	var plate := Vector2i(5, 20)
	var art := world.theme_art()
	level.state.hero.cell = plate
	level.run_tick(SimInput.new())
	world.draw(level.state, 0.0)
	assert_eq(world.sun_plate_frame_name(plate), "pressed", "down")
	world._plate_down_since[plate] -= LevelRenderer.PLATE_GLOW_FRAME * 1.5
	world.draw(level.state, 0.0)
	assert_eq(world._sun_plate_sprites[plate].texture, art.sun_plate_glow[1], "glowing after 0.2 s")
	assert_eq(world.sun_plate_frame_name(plate), "pressed", "still counts as pressed")
	level.state.hero.cell = plate + Vector2i.RIGHT
	level.run_tick(SimInput.new())
	world.draw(level.state, 0.0)
	assert_eq(world.sun_plate_frame_name(plate), "up", "let go")
	_free(level)


func test_a_crushed_cactus_plays_its_frames_under_the_boulder() -> void:
	var level := _level("room3")
	var world: LevelRenderer = level.get_room_container()
	var before := world.get_node("FloorSprites").get_child_count()
	world.show_crushed(Vector2i(3, 23), SimTypes.Kind.CACTUS)
	assert_eq(world.get_node("FloorSprites").get_child_count(), before + 1, "the crush frames on the floor layer")
	_free(level)
