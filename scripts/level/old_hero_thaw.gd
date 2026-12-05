class_name OldHeroThaw
extends Node2D
## Room 2 ending (assets/story/room2_ending/README_WORLD2_ENDING.md): the hero comes back with the
## red diamond, its warmth melts the frozen old hero and he wakes up grey. Then the player walks
## out himself; the old hero follows one tile behind. Drawing and timing only: the sim keeps the rules
## (IceEscapeRules: old_hero_thaw, finish_thaw; the exit waits for the thaw).
##
## LevelController adds it to the world on old_hero_thaw and calls play(). The player has no
## input until the thaw is over (controller.cutscene_active).
## After the thaw it stays as the follower: one tile behind, walk/idle frames, fades over to the
## hero when his tile is out of reach (a rewind, a restart of the walk).

signal finished

const ART := "res://assets/story/room2_ending/small/"   # the old hero at the smaller size (make_small.gd)
const FRAME := 96.0
## Timeline (s from the start, README "Thaw cutscene").
const T_DIAMOND := 0.5
const T_LIGHT := 1.0
const T_MELT := 2.0
const MELT_FRAME_TIME := 0.4
const T_SHARDS := 3.6
const T_SHIVER := 4.0
const SHIVER_TIME := 0.8
const T_TALK := 4.8
const LIGHT_COLOR := Color(1.0, 0.55, 0.3)
const LIGHT_RADIUS := 2.0      # tiles
const DIAMOND_FLOAT := 0.9     # tiles above the hero
const SHARDS := 8
const WALK_FRAME_TIME := 0.12
const THAW_LINES: PackedStringArray = ["r2_thaw_1"]

var controller: Node = null          # LevelController
var frozen_cell := Vector2i.ZERO

var _old: AnimatedSprite2D
var _diamond: Sprite2D
var _light: Sprite2D
var _following := false
var _target := Vector2.ZERO
var _last_hero_cell := Vector2i(-999, -999)
var _jumping := false


func _ready() -> void:
	z_index = 5
	_old = AnimatedSprite2D.new()
	_old.sprite_frames = _frames()
	_old.scale = Vector2.ONE * Consts.TILE / FRAME
	_old.position = _center(frozen_cell)
	_old.play(&"ice")
	add_child(_old)
	_target = _old.position


## The whole ending: thaw, then walking out if the gate opened. Await it or use `finished`.
func play() -> void:
	var state: SimState = controller.state
	# 1: the hero turns to the ice; the music fades
	await _wait_for_dialog()   # "Wait... someone is frozen in the ice!" plays first
	state.hero.facing = frozen_cell - state.hero.cell
	Audio.stop_music(1.0)
	await _sleep(T_DIAMOND)
	# 2: the red diamond rises from the HUD and floats over the hero
	Audio.play_sfx(&"warm_hum")
	_diamond = Sprite2D.new()
	var keys: Array = controller.get_key_textures()
	_diamond.texture = keys[0] if not keys.is_empty() else null
	_diamond.scale = Vector2.ONE * Consts.TILE / FRAME * 0.8
	_diamond.position = controller.hud_world_point(0.556)
	add_child(_diamond)
	var over := _hero_center() + Vector2(0, -DIAMOND_FLOAT * Consts.TILE)
	var rise := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	rise.tween_property(_diamond, "position", over, T_LIGHT - T_DIAMOND)
	await _sleep(T_LIGHT - T_DIAMOND)
	# 3: warm light grows round the diamond and the ice
	_light = Sprite2D.new()
	_light.texture = _glow_texture()
	var glow := CanvasItemMaterial.new()
	glow.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_light.material = glow
	_light.modulate = Color(LIGHT_COLOR, 0.75)
	_light.position = (over + _center(frozen_cell)) * 0.5
	_light.scale = Vector2.ZERO
	add_child(_light)
	move_child(_light, 0)
	var light_full := Vector2.ONE * LIGHT_RADIUS * 2.0 * Consts.TILE / _light.texture.get_width()
	create_tween().tween_property(_light, "scale", light_full, T_MELT - T_LIGHT).set_trans(Tween.TRANS_SINE)
	await _sleep(T_MELT - T_LIGHT)
	# 4: the ice melts (the block tile goes, the melt frames play on its cell)
	state.set_terrain(frozen_cell, SimTypes.Terrain.NONE)
	_old.play(&"melt")
	Audio.play_sfx(&"ice_drip")
	await _sleep(T_SHARDS - T_MELT)
	# 5: the rest of the ice breaks
	_shatter()
	Audio.play_sfx(&"ice")
	controller.shake_camera(3.0, 0.2)
	await _sleep(T_SHIVER - T_SHARDS)
	# 6: he shivers
	_old.play(&"shiver")
	await _sleep(SHIVER_TIME)
	# 7: he looks at the hero and speaks
	_old.play(&"idle")
	_old.flip_h = state.hero.cell.x < frozen_cell.x
	controller.start_story_dialog(THAW_LINES)
	await _wait_for_dialog()
	# 8: the diamond flies back to the HUD, the light fades, the gate opens
	var back := create_tween().set_parallel(true).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	back.tween_property(_diamond, "position", controller.hud_world_point(0.556), 0.5)
	back.tween_property(_diamond, "scale", _diamond.scale * 0.6, 0.5)
	back.tween_property(_light, "modulate:a", 0.0, 0.5)
	await _sleep(0.5)
	_diamond.queue_free()
	_light.queue_free()
	controller.finish_thaw()
	Audio.play_sfx(&"gate_rumble" if state.exit_open else &"jingle")
	# 9: the player walks out himself; the old hero follows one tile behind
	_start_following()
	finished.emit()


func _process(delta: float) -> void:
	if not _following or controller == null or controller.state == null:
		return
	var state: SimState = controller.state
	var hero_cell := state.hero.cell
	if hero_cell != _last_hero_cell:
		# the hero started a step: the old hero goes to the tile he just left
		if _last_hero_cell.x > -999 and _last_hero_cell != hero_cell:
			_target = _center(_last_hero_cell)
		_last_hero_cell = hero_cell
	var to := _target - _old.position
	if to.length() > Consts.TILE * 1.6 and not _jumping:
		_fade_jump(_target)
		return
	var speed := Consts.TILE / (Consts.STEP_TICKS * Consts.TICK)
	if to.length() > 0.5:
		_old.position += to.limit_length(speed * delta)
		_play(&"walk")
		if absf(to.x) > 0.1:
			_old.flip_h = to.x < 0.0
	else:
		_old.position = _target
		_play(&"idle")
		var hero_x := _hero_center().x
		if absf(hero_x - _old.position.x) > 1.0:
			_old.flip_h = hero_x < _old.position.x


func _start_following() -> void:
	_following = true
	_target = _old.position
	_last_hero_cell = controller.state.hero.cell


## Out of reach (a rewind, a door): fade out, appear on the target, fade in (0.2 s).
func _fade_jump(to: Vector2) -> void:
	_jumping = true
	var tw := create_tween()
	tw.tween_property(_old, "modulate:a", 0.0, 0.1)
	tw.tween_callback(func() -> void: _old.position = to)
	tw.tween_property(_old, "modulate:a", 1.0, 0.1)
	tw.tween_callback(func() -> void: _jumping = false)


func _play(anim: StringName) -> void:
	if _old.animation != anim:
		_old.play(anim)


func _shatter() -> void:
	var shard_tex := load(ART.get_base_dir().get_base_dir() + "/ice_shard.png") as Texture2D
	var from := _center(frozen_cell)
	for i in SHARDS:
		var s := Sprite2D.new()
		s.texture = shard_tex
		s.scale = Vector2.ONE * Consts.TILE / FRAME * randf_range(0.8, 1.3)
		s.position = from
		s.rotation = randf() * TAU
		add_child(s)
		var angle := TAU * i / SHARDS + randf_range(-0.3, 0.3)
		var dist := Consts.TILE * randf_range(0.7, 1.2)
		var tw := create_tween().set_parallel(true)
		tw.tween_property(s, "position", from + Vector2.from_angle(angle) * dist, 0.4).set_ease(Tween.EASE_OUT)
		tw.tween_property(s, "rotation", s.rotation + randf_range(-4.0, 4.0), 0.4)
		tw.tween_property(s, "modulate:a", 0.0, 0.4).set_ease(Tween.EASE_IN)
		tw.chain().tween_callback(s.queue_free)


func _frames() -> SpriteFrames:
	var f := SpriteFrames.new()
	f.remove_animation(&"default")
	var anims := {
		&"ice": [["old_hero_in_ice"], 1.0, false],
		&"melt": [["old_hero_ice_melt_1", "old_hero_ice_melt_2", "old_hero_ice_melt_3", "old_hero_ice_melt_4"], 1.0 / MELT_FRAME_TIME, false],
		&"shiver": [["old_hero_shiver_1", "old_hero_shiver_2"], 4.0 / SHIVER_TIME, true],
		&"idle": [["old_hero_grey_idle_1", "old_hero_grey_idle_2"], 2.0, true],
		&"walk": [["old_hero_grey_walk_1", "old_hero_grey_walk_2", "old_hero_grey_walk_3", "old_hero_grey_walk_4"], 1.0 / WALK_FRAME_TIME, true],
	}
	for anim: StringName in anims:
		var spec: Array = anims[anim]
		f.add_animation(anim)
		f.set_animation_speed(anim, spec[1])
		f.set_animation_loop(anim, spec[2])
		for file: String in spec[0]:
			var path := ART + file + ".png"
			if ResourceLoader.exists(path):
				f.add_frame(anim, load(path))
	return f


static func _glow_texture() -> Texture2D:
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 1))
	g.set_color(1, Color(1, 1, 1, 0))
	var t := GradientTexture2D.new()
	t.gradient = g
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(1.0, 0.5)
	t.width = 128
	t.height = 128
	return t


func _wait_for_dialog() -> void:
	while is_instance_valid(controller) and controller.is_dialog_open():
		await get_tree().process_frame


func _sleep(t: float) -> void:
	await get_tree().create_timer(t, false).timeout   # stops while the game is paused


func _hero_center() -> Vector2:
	return controller.hero_world_position()


static func _center(cell: Vector2i) -> Vector2:
	return Vector2(cell) * Consts.TILE + Vector2.ONE * Consts.TILE * 0.5
