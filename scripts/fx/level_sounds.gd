class_name LevelSounds
extends Node
## Which game event plays which sound or music (the sound pack's list). Owner: Developer B.
## main_flow adds one and attach()es it to the level; it plays only while `active` (a room is
## being played, not the room behind the title menu). It only listens: EventBus, the level's own
## signals (contract 7.4) and reads of level.state for what has no signal (bats, scorpions,
## water). Volumes per sound: Audio.SFX_VOLUME_DB.

## Ground the hero cuts through, per room.
const BREAK_SFX: Dictionary[String, StringName] = {
	"room1": &"break_bush",
	"room2": &"break_snow",
	"room3": &"break_sandstone",
}
## Bats and scorpions make a sound at most this often (s).
const CREATURE_GAP := 2.0
## A bat this many cells from the hero (or closer) squeaks when it gets there.
const BAT_NEAR := 2
## The key diamond sound starts this long after the chest opens.
const KEY_DELAY := 0.35
## Room 3: the green diamond opens gate Z this long after it is taken.
const GATE_Z_DELAY := 1.2

## Off: no sounds (the menu runs room 1 behind it), the loops stop.
var active := false:
	set(value):
		active = value
		if not active:
			_stop_loops()

var level: Node = null
var room_id := ""
var _lives := -1
var _step := 0                     # alternates footstep_1 / footstep_2
var _bat_dirs: Dictionary = {}     # object id -> last dir
var _bats_near: Dictionary = {}    # object id -> true while near the hero
var _scorpion_dirs: Dictionary = {}
var _bat_time := -100.0            # seconds (Time) of the last squeak
var _scorpion_time := -100.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE   # stops watching the level while the game is paused
	EventBus.room_loaded.connect(_on_room_loaded)
	EventBus.hero_moved.connect(func(_f: Vector2i, to: Vector2i) -> void:
		_step = 1 - _step
		_sfx(&"footstep_1" if _step == 0 else &"footstep_2", 0.05)
		_check_checkpoint(to))
	EventBus.dirt_cut.connect(func(_c: Vector2i) -> void:
		_sfx(BREAK_SFX.get(room_id, &"break_bush"), 0.05))
	EventBus.boulder_pushed.connect(func(_f: Vector2i, _t: Vector2i) -> void: _sfx(&"boulder_push", 0.04))
	EventBus.object_landed.connect(func(_c: Vector2i, kind: int) -> void:
		if kind == SimTypes.Kind.BOULDER:
			_sfx(&"boulder_land", 0.05))
	EventBus.snake_killed.connect(func(_c: Vector2i) -> void: _sfx(&"boulder_land", 0.05))   # snake or scorpion crushed
	EventBus.diamond_collected.connect(func(_c: Vector2i, _n: int, _t: int) -> void: _sfx(&"fragment_pickup", 0.05))
	EventBus.exit_opened.connect(func(_c: Vector2i) -> void: _sfx(&"gate_open"))
	EventBus.rotation_warning.connect(func(_c: Vector2i, _cw: bool) -> void: _sfx(&"rotation_warning"))
	EventBus.rotation_started.connect(func(_cw: bool) -> void: _sfx(&"rotation"))
	EventBus.undo_performed.connect(func(_c: Vector2i) -> void: _sfx(&"undo_rewind"))
	EventBus.rewound.connect(func(_c: Vector2i) -> void:
		_sfx(&"undo_rewind")
		_sync_music())
	EventBus.room_restarted.connect(func(_c: Vector2i) -> void: _sync_music())
	EventBus.ice_broken.connect(func(_c: Vector2i) -> void: _sfx(&"ice_shatter"))
	EventBus.message_shown.connect(func(_id: String) -> void: _sfx(&"tablet_message"))
	EventBus.room_completed.connect(func(r: String) -> void:
		if active:
			Audio.stop_music(0.5)
			if not is_last_room(r):   # the ending's videos have their own sound
				_sfx(&"level_complete"))
	EventBus.game_paused.connect(func(paused: bool) -> void: Audio.pause_loops(paused))


## Listens to the level's own signals (the room's guide, ice and tomb signals).
func attach(p_level: Node) -> void:
	level = p_level
	var hooks := {
		&"lives_changed": _on_lives_changed,
		&"game_over": func() -> void: _sfx(&"game_over"),
		&"chest_opened": func(_c: Vector2i, _k: int, _f: int) -> void: _sfx(&"chest_open"),
		&"key_collected": _on_key_collected,
		&"thin_ice_cracked": func(_c: Vector2i) -> void: _sfx(&"ice_crack", 0.05),
		&"ice_hole_opened": func(_c: Vector2i) -> void: _sfx(&"ice_crack", 0.05),
		&"thin_ice_broken": func(_c: Vector2i) -> void: _sfx(&"ice_shatter"),
		&"icicle_shattered": func(_c: Vector2i) -> void: _sfx(&"icicle_fall"),
		&"bat_killed": func(_c: Vector2i) -> void: _sfx(&"boulder_land", 0.05),
		&"cactus_crushed": func(_c: Vector2i) -> void: _sfx(&"boulder_land", 0.05),
		&"sun_plate_changed": func(_c: Vector2i, pressed: bool) -> void:
			if pressed:
				_sfx(&"plate_press", 0.05),
		&"sun_door_changed": func(_c: Vector2i, open: bool) -> void: _sfx(&"door_open" if open else &"door_close"),
		&"walls_started": func() -> void:
			if active:
				Audio.play_music(&"walls", 0.3, true),   # from the start again after a floor 4 restart
		&"walls_moved": func(_s: int) -> void: _sfx(&"spike_wall_move"),
	}
	for sig: StringName in hooks:
		if level.has_signal(sig):
			level.connect(sig, hooks[sig])


func _process(_delta: float) -> void:
	if not active or level == null:
		return
	var state = level.get("state")
	if state == null:
		return
	# water escape (room 1): the rushing water while the water rises
	if bool(state.water_running):
		Audio.start_loop(&"water_rush_loop", 0.5)
	else:
		Audio.stop_loop(&"water_rush_loop", 1.0)
	# (the room 3 mirage and its shimmer loop are gone: A removed the mirage, only the old hero walks)
	_watch_creatures(state)


## Bats squeak when they turn around or come near the hero, scorpions click when they turn; only on
## screen and at most once every CREATURE_GAP seconds.
func _watch_creatures(state) -> void:
	var now := Time.get_ticks_msec() / 1000.0
	var hero_cell: Vector2i = state.hero.cell
	for id in state.objects:
		var o = state.objects[id]
		if o.kind == SimTypes.Kind.BAT:
			var turned: bool = _bat_dirs.has(id) and _bat_dirs[id] != o.dir and o.dir != Vector2i.ZERO
			_bat_dirs[id] = o.dir
			var d: Vector2i = (o.cell as Vector2i) - hero_cell
			var near: bool = absi(d.x) + absi(d.y) <= BAT_NEAR
			var came_near: bool = near and not _bats_near.has(id)
			if near:
				_bats_near[id] = true
			else:
				_bats_near.erase(id)
			if (turned or came_near) and now - _bat_time >= CREATURE_GAP and _on_screen(o.cell):
				_bat_time = now
				_sfx(&"bat_squeak", 0.06)
		elif o.kind == SimTypes.Kind.SCORPION:
			var turned_s: bool = _scorpion_dirs.has(id) and _scorpion_dirs[id] != o.dir and o.dir != Vector2i.ZERO
			_scorpion_dirs[id] = o.dir
			if turned_s and now - _scorpion_time >= CREATURE_GAP and _on_screen(o.cell):
				_scorpion_time = now
				_sfx(&"scorpion_click", 0.06)


func _on_screen(cell: Vector2i) -> bool:
	var canvas: Node2D = level as Node2D
	if canvas == null:
		return true
	var point := canvas.get_global_transform_with_canvas() * ((Vector2(cell) + Vector2(0.5, 0.5)) * Consts.TILE)
	return canvas.get_viewport_rect().has_point(point)


func _on_room_loaded(id: String) -> void:
	room_id = id
	_bat_dirs.clear()
	_bats_near.clear()
	_scorpion_dirs.clear()
	_stop_loops()
	if active:
		Audio.play_music(StringName(id), 1.0)   # the level track fades in over 1 s


## Every heart the hero loses (boulder, cactus, scorpion, thin ice, spiked walls, ...) plays the
## death sound, the last one (game over) too. Hearts coming back (a heart chest, a restart) do not.
func _on_lives_changed(lives: int) -> void:
	if active and _lives >= 0 and lives < _lives:
		Audio.play_hero_death()
	_lives = lives


## The key diamond comes out of the main chest (chest_open plays first): its sound with the music
## turned down. Room 3: the green diamond also opens gate Z while the spiked walls run.
func _on_key_collected(_cell: Vector2i) -> void:
	if not active:
		return
	var walls_running := _walls_running()
	await get_tree().create_timer(KEY_DELAY, false).timeout
	if not active:
		return
	Audio.play_sfx_ducked(&"key_diamond")
	if walls_running:
		await get_tree().create_timer(GATE_Z_DELAY, false).timeout
		if active:
			_sfx(&"gate_open")


## After a rewind or restart: the room's own track again unless the spiked walls still run.
func _sync_music() -> void:
	if not active:
		return
	if _walls_running():
		return
	if Audio.current_music() == &"walls":
		Audio.play_music(StringName(room_id), 0.5)


## Every step onto a checkpoint (the current one again too) plays its sound as the hero arrives.
func _check_checkpoint(to: Vector2i) -> void:
	var state = level.get("state") if active and level != null else null
	if state == null or not (state.checkpoints as Array).has(to):
		return
	await get_tree().create_timer(Consts.STEP_TICKS * Consts.TICK, false).timeout   # the step's end
	_sfx(&"checkpoint")


## The room after which the ending comes (no next room, or its level file is not there yet).
static func is_last_room(id: String) -> bool:
	var i := Consts.ROOMS.find(id)
	return i < 0 or i + 1 >= Consts.ROOMS.size() or not FileAccess.file_exists("res://levels/%s.txt" % Consts.ROOMS[i + 1])


func _walls_running() -> bool:
	var state = level.get("state") if level != null else null
	return state != null and int(state.trap_state) == SpikeWallRules.RUNNING


func _sfx(sfx: StringName, pitch_jitter: float = 0.0) -> void:
	if active:
		Audio.play_sfx(sfx, pitch_jitter)


func _stop_loops() -> void:
	Audio.stop_loop(&"water_rush_loop", 0.3)
	Audio.stop_loop(&"mirage_shimmer_loop", 0.3)
