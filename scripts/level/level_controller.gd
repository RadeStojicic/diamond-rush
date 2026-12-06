class_name LevelController
extends Node2D
## Root of level.tscn. Owns the SimState, offers the LevelAPI (contract 7.4) and is the only
## place that emits EventBus signals for the core. Runs Sim.tick at Consts.TICK_HZ and draws the
## state every frame, interpolated between ticks.
##
## Debug keys (debug builds only): F1 cell grid, F2 camera fly mode, F5 reload level file, F6 next room,
## F7 rotation sandbox level; Ctrl+1 / 2 / 3 jump to room 1 / 2 / 3, Ctrl+Right / Ctrl+Left the hero to
## the next / previous checkpoint of the room, Ctrl+G every fragment and the key diamond (gate open).
## Starting straight in a room: debug_level.tscn (Run Current Scene, F6 in the editor) with the
## Level node's autoload_room / start_checkpoint, or from the command line:
##   godot --path . res://scenes/level/debug_level.tscn -- --room=room3 --checkpoint=2

## Room 1 guide signals for Developer B (HUD, dialog, sound). Level-local until the next sync
## moves them to EventBus; connect to them on the level instance.
signal lives_changed(lives: int)
## Out of lives: the room is reloaded with full lives right after this.
signal game_over()
signal key_collected(cell: Vector2i)
signal chest_opened(cell: Vector2i, kind: int, fragments: int)
signal secret_found(cell: Vector2i)
## The hero walked into the closed gate: what is still missing (shown over the gate for 2 s).
signal gate_locked(fragments_missing: int, key_missing: bool)
signal friend_freed()
signal escape_started()
## The hero climbed out of the flooding zone.
signal escape_finished()
## Story lines to show one after another; the sim waits until dialog_finished() is called.
## With use_builtin_dialog the level shows them itself (placeholder panel).
signal dialog_requested(lines: PackedStringArray)
## Room 2 (ice) signals for Developer B's sounds and effects, level-local like the ones above.
## The hero reached a checkpoint (it is now the one he starts at after losing every heart).
signal checkpoint_reached(cell: Vector2i)
signal thin_ice_cracked(cell: Vector2i)
signal thin_ice_broken(cell: Vector2i)
signal icicle_shaking(cell: Vector2i)
signal icicle_shattered(cell: Vector2i)
signal hole_filled(cell: Vector2i)
signal bat_killed(cell: Vector2i)
## The ice cracks behind the hero (room 2 escape) / he reached the last chamber.
signal ice_escape_started()
signal ice_escape_finished()
## A cell of the escape path breaks into a hole (crack sound + splash).
signal ice_hole_opened(cell: Vector2i)
## The hero first stands next to the frozen old hero (B: short glitch).
signal frozen_hero_found(cell: Vector2i)
## Room 3 (tomb) signals for Developer B's sounds and music, level-local like the ones above.
## A falling boulder crushed a cactus (a scorpion also emits EventBus.snake_killed: enemy squashed).
signal cactus_crushed(cell: Vector2i)
signal scorpion_killed(cell: Vector2i)
## A sun plate went down / came up (click), a stone door opened / closed / slammed for good.
signal sun_plate_changed(cell: Vector2i, pressed: bool)
signal sun_door_changed(cell: Vector2i, open: bool)
## Floor 4: the spiked walls started (fast drums), moved one column (stone grind), stopped (calm).
signal walls_started()
signal walls_moved(step: int)
signal walls_stopped()

## Room loaded automatically on _ready (debug_level.tscn sets "room1"; Developer B's flow leaves it empty).
@export var autoload_room := ""   # room1, room2, room3, sandbox (levels/<name>.txt)
## Debug builds: with autoload_room, start on this checkpoint of the room (0 = the first in the level
## JSON, -1 = the room's start).
@export var start_checkpoint := -1
## Show dialog lines in a simple built-in panel. Developer B sets this false and shows them in the
## real UI (dialog_requested), then calls dialog_finished().
@export var use_builtin_dialog := true
## Show the debug info text (debug builds only). F1 toggles the cell-coordinate grid.
@export var show_debug_hud := false
## On load, fly the camera from the exit gate down to the hero (levels with a temple facade).
@export var play_intro := true

const FLY_SPEED := 900.0  # px/s
## After a long frame (loading, debugger break) at most this many ticks are caught up, the rest dropped.
const MAX_TICKS_PER_FRAME := 5
## Undo snapshots kept (Plan A section 7); the oldest is dropped beyond this.
const MAX_UNDO := 300
## Camera shake when a boulder lands on screen.
const LAND_SHAKE_PX := 3.0
const LAND_SHAKE_TIME := 0.15
## Gentle camera shake while a rotation block glows (Plan A 6.1).
const ROT_SHAKE_PX := 2.0
## Rotation plate glow (s): glow_1 at the start of the warning and the end of the turn, glow_3 at
## the start of the turn, glow_2 in between and while the chamber is busy.
const PLATE_FLASH := 0.09
## Debug level with a rotation chamber (F7).
const SANDBOX_ROOM := "sandbox"

## Intro fly-over: look at the gate, then glide to the hero. Any key skips it.
const INTRO_HOLD := 0.6
const INTRO_TIME := 2.5
## Input locked while a chest opens and its reward flies to the HUD (guide section 5).
const CHEST_LOCK_TIME := 1.5
## Screen x (part of the width) of the three HUD hearts (hud.gd HEART_POS, bar scaled 0.75 round the middle).
const HEART_HUD_PARTS: Array[float] = [0.254, 0.293, 0.334]
## A heart chest found with every heart full gives a shield round the hearts: one more life, the
## first one lost; a boulder that would crush the hero shatters on it. Only in this room (a new room,
## a restart from the start or a checkpoint: 3 again).
const MAX_LIVES := SimTypes.LIVES + 1
const GATE_HINT_TIME := 2.0
## Water escape: camera rumble (screen px) normally, 2 rows from the water, 1 row from it.
const RUMBLE_PX: Array[float] = [3.0, 6.0, 9.0]
## Story lines when the door slams shut: text ids (data/texts.json, Developer B).
const ESCAPE_LINES: PackedStringArray = ["r1_escape_1", "r1_escape_2", "r1_escape_3"]
## Room 2 tablet messages (text ids, Developer B): the ice escape, the frozen old hero.
const ICE_ESCAPE_MESSAGE := "r2_escape"
## A small jolt when thin ice gives way.
const ICE_BREAK_SHAKE_PX := 3.0
const ICE_BREAK_SHAKE_TIME := 0.12
const FROZEN_HERO_MESSAGES: PackedStringArray = ["r2_old_hero_0", "r2_old_hero_1", "r2_old_hero_2"]
## Room 3 texts (levels/room3.json "texts" until B adds them to data/texts.json).
const TOMB_START_LINES: PackedStringArray = ["r3_old_hero_start"]
const TOMB_DOOR_FRAGMENTS := "r3_door_fragments"
const TOMB_DOOR_SEALED := "r3_door_sealed"
const TOMB_WALLS := "r3_walls"
const TOMB_GATE_OPEN := "r3_gate_open"
const WALL_STEP_SHAKE_PX := 5.0
const WALL_STEP_SHAKE_TIME := 0.15
## The story flag B's flow sets when the old hero thawed in room 2 (he follows in room 3).
const OLD_HERO_FLAG := "old_hero_thawed"

## The room's own fallback texts (levels/<room>.json "texts"), see _show_message.
var _room_texts: Dictionary = {}

enum RotPhase { NONE, WARNING, TURNING }

var state: SimState = null
var room_id := ""
## Last load error, "" if the last load_room() succeeded.
var last_error := ""

var _initial: SimState = null
var _undo_stack: Array[SimState] = []
## The room as it was when the hero reached the current checkpoint (null = none yet this room).
var _checkpoint_state: SimState = null
## Room 3: the state when the spiked walls started (a crush starts floor 4 again from here), and
## the old hero's line that waits until the player has control.
var _trap_state: SimState = null
var _start_lines_pending := false
var _door_hint_cooldown := 0.0
## Game over card (_show_try_again): under the HUD's layer 5.
const TRY_AGAIN_LAYER := 4
const TRY_AGAIN_HOLD := 1.1
const TRY_AGAIN_SHADE := Color(0.08, 0.0, 0.0, 0.6)
const TRY_AGAIN_GOLD := Color("#F2D27A")
## The checkpoint card: its top edge (px from the top of the screen, under B's HUD bar and room title) and how long
## it stays before fading.
const CHECKPOINT_CARD_TOP := 158.0
const CHECKPOINT_CARD_HOLD := 1.0
var _checkpoint_card: CanvasLayer = null
var _input_enabled := true
var _anim_locked := false
## Debug camera fly mode (F2): the hero gets no input while the camera flies.
var _fly_mode := false
var _fly_point := Vector2.ZERO
var _grid_visible := false
var _pending_room := ""
var _debug_checkpoint := -1   # the checkpoint Ctrl+Right / Left went to last
var _tick_acc := 0.0
var _input := InputReader.new()
var _death_timer := 0.0
var _intro_time := -1.0  # < 0: no intro playing
var _intro_from := Vector2.ZERO
var _rot_phase := RotPhase.NONE
## Chamber whose plate glows (-1 = none): kept after the turn until the chamber has settled.
var _plate_chamber := -1
var _rot_time := 0.0
## Wall message Developer B is showing (message_nearby sent, message_left not yet), "" = none.
var _shown_message := ""
## Message block whose bubble was shown for the hero standing on it now (NONE when he is off every
## block): stepping onto a block again shows it again.
var _bubble_cell := MessageRules.NONE
## Lives left in this room (guide: 3; undo never gives one back). MAX_LIVES (4) = 3 hearts + the shield.
var lives := SimTypes.LIVES
var _lock_time := 0.0
## Room 2 ending (OldHeroThaw): the player has no input while it plays.
var cutscene_active := false
var _thaw: OldHeroThaw = null
## The old hero was thawed in this room (main_flow keeps it in the save).
var old_hero_thawed := false
var _gate_hint_cooldown := 0.0
var _dialog: PackedStringArray = []
var _dialog_index := -1
var _escape_shaking := false
var _dialog_layer: CanvasLayer = null
var _dialog_label: Label = null

@onready var _world: LevelRenderer = $World
@onready var _camera: CameraRig = $CameraRig
@onready var _debug_hud: CanvasLayer = $DebugHud
@onready var _debug_label: Label = $DebugHud/Label


func _ready() -> void:
	_debug_hud.visible = show_debug_hud and OS.is_debug_build()
	if not _pending_room.is_empty():
		load_room(_pending_room)
	elif not autoload_room.is_empty():
		var start := _debug_start()
		load_room(start[0])
		if start[1] >= 0:
			skip_intro()
			debug_go_to_checkpoint(start[1])


## [room, checkpoint] for a debug start: autoload_room / start_checkpoint, overridden by the command
## line (after "--"): --room=room3 --checkpoint=2.
func _debug_start() -> Array:
	var room := autoload_room
	var checkpoint := start_checkpoint
	if OS.is_debug_build():
		for arg in OS.get_cmdline_user_args():
			if arg.begins_with("--room="):
				room = arg.trim_prefix("--room=")
			elif arg.begins_with("--checkpoint=") and arg.trim_prefix("--checkpoint=").is_valid_int():
				checkpoint = int(arg.trim_prefix("--checkpoint="))
	return [room, checkpoint if OS.is_debug_build() else -1]


func _process(delta: float) -> void:
	if state == null:
		return
	if _fly_mode:
		var v := Input.get_vector(&"move_left", &"move_right", &"move_up", &"move_down")
		_fly_point = CameraRig.clamp_center(_fly_point + v * FLY_SPEED * delta, _camera.view_size(), _world.level_size(), _world.level_top())
	_lock_time = maxf(_lock_time - delta, 0.0)
	_gate_hint_cooldown = maxf(_gate_hint_cooldown - delta, 0.0)
	_door_hint_cooldown = maxf(_door_hint_cooldown - delta, 0.0)
	if _start_lines_pending and _input_enabled and not is_intro_playing() and not is_dialog_open():
		_start_lines_pending = false
		_start_dialog(TOMB_START_LINES)  # "I'm coming with you..." once the player can play
	if not is_dialog_open():
		_advance(delta)
	else:
		_finish_hero_step(delta)
	_update_message_bubble()
	_update_escape_rumble()
	_world.animation_locked = _anim_locked
	_world.draw(state, _tick_acc / Consts.TICK)
	_update_plates()
	if is_intro_playing():
		_camera.follow_exact = true
		_camera.target = _advance_intro(delta)
	else:
		_camera.follow_exact = _fly_mode
		_camera.target = _fly_point if _fly_mode else _world.hero_position()
	if _grid_visible:
		_world.set_debug_view(_camera.visible_rect())
	if _debug_hud.visible:
		_update_debug_label()


func _unhandled_input(event: InputEvent) -> void:
	# before the move keys: Godot matches Ctrl+Right to move_right too
	if OS.is_debug_build() and _debug_ctrl_key(event):
		get_viewport().set_input_as_handled()
		return
	if is_dialog_open():
		if use_builtin_dialog and event.is_pressed() and not event.is_echo() \
				and (event is InputEventKey or event is InputEventJoypadButton or event is InputEventMouseButton):
			_next_dialog_line()
			get_viewport().set_input_as_handled()
		return
	if is_intro_playing() and event.is_pressed() and not event.is_echo() \
			and (event is InputEventKey or event is InputEventJoypadButton or event is InputEventMouseButton):
		skip_intro()  # the key still reaches the game below (a move key walks right away)
	if _input.handle_event(event):
		if event.is_pressed() and not event.is_echo() and _hero_waiting_for_input(_event_dir(event)):
			# Start the step now instead of at the next 20 Hz tick (up to 50 ms later): zero input lag.
			run_tick(_read_input())
			_tick_acc = 0.0
		return  # not marked handled: UI that listens for the same keys still gets them
	if _input_enabled and not _fly_mode and not is_rotating() and not is_intro_playing() and not cutscene_active:
		if event.is_action_pressed(&"restart_room"):
			restart_room()
			get_viewport().set_input_as_handled()
			return
	if not OS.is_debug_build():
		return
	if event.is_action_pressed(&"debug_overlay"):
		_grid_visible = not _grid_visible
		_world.set_debug_visible(_grid_visible)
	elif event.is_action_pressed(&"debug_reload"):
		if not room_id.is_empty():
			load_room(room_id)
	elif event.is_action_pressed(&"debug_next_room"):
		load_room(next_room(room_id, Consts.ROOMS, _level_file_exists))
	elif event is InputEventKey and event.pressed and not event.echo and (event as InputEventKey).physical_keycode == KEY_F7:
		load_room(SANDBOX_ROOM)
	elif event is InputEventKey and event.pressed and not event.echo and (event as InputEventKey).physical_keycode == KEY_F2:
		_fly_mode = not _fly_mode
		_fly_point = _camera.position
	else:
		return
	get_viewport().set_input_as_handled()


## Ctrl+1..9 room N, Ctrl+Right / Left next / previous checkpoint, Ctrl+G fragments and key.
## True if the key was one of them.
func _debug_ctrl_key(event: InputEvent) -> bool:
	if not (event is InputEventKey) or not event.pressed or event.echo or not (event as InputEventKey).ctrl_pressed:
		return false
	var key := (event as InputEventKey).physical_keycode
	if key >= KEY_1 and key <= KEY_9:
		var i := key - KEY_1
		if i < Consts.ROOMS.size():
			debug_jump_to_room(Consts.ROOMS[i])
		return true
	match key:
		KEY_RIGHT:
			debug_go_to_checkpoint(_debug_checkpoint + 1)
		KEY_LEFT:
			debug_go_to_checkpoint(_debug_checkpoint - 1)
		KEY_G:
			debug_collect_everything()
		_:
			return false
	return true


## Debug: loads `id` ready to play (no camera intro). Developer B's HUD and music follow room_loaded.
func debug_jump_to_room(id: String) -> void:
	load_room(id)
	skip_intro()
	set_input_enabled(true)


## Debug: the hero (and the old hero) to checkpoint `i` of this room (wraps round); stepping on it
## makes it the current checkpoint as usual. Nothing else in the room changes.
func debug_go_to_checkpoint(i: int) -> void:
	if state == null or state.checkpoints.is_empty() or state.hero_dead or is_rotating():
		return
	_debug_checkpoint = posmod(i, state.checkpoints.size())
	var cell := state.checkpoints[_debug_checkpoint]
	state.hero.cell = cell
	state.hero.progress = 0
	state.hero.pushing = false
	state.hero.buffered = Vector2i.ZERO
	if state.follower.x >= 0:
		state.follower = cell
	state.checkpoint = -1  # so the next tick reaches it (card, saved room) even if it was current
	_undo_stack.clear()
	_input.clear()
	_reset_timing()
	_snap_camera()
	_world.draw(state, 0.0)
	run_tick(SimInput.new())


## Debug: every fragment the gate needs and the key diamond; the gate opens.
func debug_collect_everything() -> void:
	if state == null:
		return
	state.diamonds_collected = maxi(state.diamonds_collected, state.needed())
	EventBus.diamond_collected.emit(state.hero.cell, state.diamonds_collected, state.needed())
	if state.key_required and not state.has_key:
		state.has_key = true
		key_collected.emit(state.hero.cell)
	var events: Array[Dictionary] = []
	HeroRules.update_exit(state, events)
	_emit(events)


# ---- LevelAPI (contract 7.4) ----

## Loads levels/<room_id>.txt (+ .json). On error keeps the current level and reports it.
func load_room(p_room_id: String) -> void:
	if not is_node_ready():
		_pending_room = p_room_id
		return
	var result := LevelLoader.load_level(p_room_id)
	if not result.ok():
		last_error = result.error
		push_error(result.error)
		return
	last_error = ""
	room_id = p_room_id
	_end_thaw()
	old_hero_thawed = false
	_room_texts = _read_room_texts(p_room_id)
	_bubble_cell = MessageRules.NONE
	lives = SimTypes.LIVES
	lives_changed.emit(lives)
	_close_dialog()
	_escape_shaking = false
	_initial = result.state
	if _initial.follower.x >= 0 and not _old_hero_with_us():
		_initial.follower = Vector2i(-1, -1)  # a debug start: he never thawed in this run
	_start_lines_pending = _initial.follower.x >= 0
	state = _initial.duplicate_deep()
	_undo_stack.clear()
	_checkpoint_state = null
	_trap_state = null
	_debug_checkpoint = -1
	_reset_timing()
	_world.rebuild(state, _read_room_json(p_room_id).get("look", {}))
	_camera.level_size = _world.level_size()
	_camera.level_top = _world.level_top()
	_snap_camera()
	if play_intro and _world.gate_center() != null:
		_intro_time = 0.0
		_intro_from = _world.gate_center()
	EventBus.room_loaded.emit(room_id)
	_sync_message()


func get_hero_cell() -> Vector2i:
	return state.hero.cell if state != null else Vector2i.ZERO


## Centre of a cell in global coordinates (particles, HUD fly-to effects).
func cell_to_global(cell: Vector2i) -> Vector2:
	return _world.to_global((Vector2(cell) + Vector2(0.5, 0.5)) * Consts.TILE)


## Node that holds the drawn level; Developer B can attach things that belong to the world here.
func get_room_container() -> Node2D:
	return _world


func get_hero_node() -> Node2D:
	return _world.hero_node()


## Developer B turns player control off during intro/ending. Re-enabling also unlocks the animation.
func set_input_enabled(enabled: bool) -> void:
	_input_enabled = enabled
	_input.clear()
	if enabled:
		_anim_locked = false


func is_input_enabled() -> bool:
	return _input_enabled


## (collected, needed): needed = what the gate wants (all 18 fragments in room 1; every diamond in a
## room without "fragments_needed"). The same total diamond_collected reports.
func get_diamonds() -> Vector2i:
	if state == null:
		return Vector2i.ZERO
	return Vector2i(state.diamonds_collected, state.needed())


func get_fragments_needed() -> int:
	return state.needed() if state != null else 0


## Lives left in this room (3 after loading; lives_changed reports every change).
func get_lives() -> int:
	return lives


## One fragment picture of this room's theme (purple neon in room 1, aqua in room 2), for the HUD
## to match its colour. null before a room is loaded or when the art is missing.
func get_fragment_texture() -> Texture2D:
	if _world == null or _world.theme_art() == null or _world.theme_art().fragment_frames.is_empty():
		return null
	var first = _world.theme_art().fragment_frames[0]
	if first is Array:
		return first[0] as Texture2D if not first.is_empty() else null
	return first as Texture2D


## The room's key diamond pictures: [still, shine_1 .. shine_4] in the theme's key colour
## (blue in room 1, red in room 2). Empty before a room is loaded or when the art is missing.
func get_key_textures() -> Array[Texture2D]:
	var out: Array[Texture2D] = []
	if _world != null and _world.theme_art() != null:
		for t in _world.theme_art().key_frames:
			if t is Texture2D:
				out.append(t)
	return out


## The room's key diamond (blue chest) is taken. Rooms without one: false.
func has_key() -> bool:
	return state != null and state.has_key


## Same as the R key: back to the state the level was loaded in.
func restart_room() -> void:
	if _initial == null:
		return
	_end_thaw()
	state = _initial.duplicate_deep()
	_undo_stack.clear()
	_checkpoint_state = null  # R starts the whole room again
	_trap_state = null
	_reset_timing()
	_world.draw(state, 0.0)
	_snap_camera()
	EventBus.room_restarted.emit(state.hero.cell)
	_sync_message()


func is_ice_intact() -> bool:
	return state != null and state.count_objects(SimTypes.Kind.ICE) > 0


## Plays a hero animation; while input is disabled the core will not replace it.
func play_hero_animation(anim: String) -> void:
	var hero := _world.hero_node()
	if hero.sprite_frames.has_animation(anim):
		hero.play(anim)
		_anim_locked = not _input_enabled


## Runs exactly one simulation tick with the given input and emits its events.
## Used by the frame loop; tests call it directly.
func run_tick(input: SimInput) -> void:
	# Snapshot only on ticks where the hero could start a step (copying every tick is wasteful).
	state.shield = lives > SimTypes.LIVES   # the 4th life: a boulder shatters on it (HeroRules.shield_blocks)
	var before: SimState = state.duplicate_deep() if _may_step(input) else null
	var events := Sim.tick(state, input)
	if before != null and events.any(_is_hero_step):
		_push_undo(before)
	_emit(events)
	_sync_message()


## Z: back to the state before the last hero step (a turn in place is not a step).
## Ignored while dead, after completion or when the stack is empty.
func undo() -> void:
	if state == null or _undo_stack.is_empty() or state.hero_dead or state.completed:
		return
	_restore(_undo_stack.pop_back())
	EventBus.undo_performed.emit(state.hero.cell)


## The camera is still flying from the exit gate to the hero (the hero takes no input).
func is_intro_playing() -> bool:
	return _intro_time >= 0.0


func skip_intro() -> void:
	if not is_intro_playing():
		return
	_intro_time = -1.0
	_snap_camera()


## A chamber rotation is requested, glowing or turning (undo and restart wait for it).
func is_rotating() -> bool:
	return _rot_phase != RotPhase.NONE or (state != null and state.rot_chamber >= 0)


func get_undo_depth() -> int:
	return _undo_stack.size()


## F6: the next room in `rooms` (cyclic) whose level file exists, or `current` if there is none.
static func next_room(current: String, rooms: Array, exists: Callable) -> String:
	var start := rooms.find(current)
	for k in range(1, rooms.size() + 1):
		var candidate: String = rooms[(start + k) % rooms.size()]
		if exists.call(candidate):
			return candidate
	return current


# ---- internals ----

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_input.clear()  # key releases are not delivered while the window is in the background


static func _level_file_exists(id: String) -> bool:
	return FileAccess.file_exists(LevelLoader.LEVELS_DIR.path_join(id + ".txt"))

## While a dialog holds the level the sim waits, but a hero caught mid-step (the door slams as he
## walks through) still slides to the end of his step at walking speed and then stands idle,
## instead of running on the spot. Nothing else moves; no input is taken.
func _finish_hero_step(delta: float) -> void:
	var hero := state.hero
	if hero.progress <= 0:
		_tick_acc = 0.0
		return
	_tick_acc += delta
	while _tick_acc >= Consts.TICK and hero.progress > 0:
		_tick_acc -= Consts.TICK
		hero.progress -= 1
	if hero.progress <= 0:
		_tick_acc = 0.0
		hero.buffered = Vector2i.ZERO


func _advance(delta: float) -> void:
	if state.hero_dead:
		# Frozen for DEATH_FX_TIME so the death animation plays to the end, then rewind. A boulder
		# death has emptied every heart: back to the start of the room with full hearts.
		_death_timer -= delta
		if _death_timer <= 0.0:
			if state.death_cause == "spikes" and lives > 0 and _trap_state != null:
				_restart_trap()
			elif state.death_cause == "crushed":
				_restart_after_crush()
			else:
				_rewind_after_death()
		return
	if _rot_phase != RotPhase.NONE:
		_advance_rotation(delta)
		return
	_tick_acc += delta
	var ticks := 0
	while _tick_acc >= Consts.TICK:
		_tick_acc -= Consts.TICK
		ticks += 1
		if ticks > MAX_TICKS_PER_FRAME:
			_tick_acc = 0.0
			break
		run_tick(_read_input())
		if _rot_phase != RotPhase.NONE:
			_tick_acc = 0.0  # the sim is frozen until the chamber has turned
			break


## Rotation plate frame: glow_1 -> glow_2 (warning), glow_3 -> glow_2 -> glow_1 (turn), glow_2 while
## the chamber waits to settle or things in it still fall after the turn, else off.
func _update_plates() -> void:
	var frame := 0
	match _rot_phase:
		RotPhase.WARNING:
			frame = 1 if Consts.ROT_WARN_TIME - _rot_time < PLATE_FLASH else 2
		RotPhase.TURNING:
			if _rot_time < PLATE_FLASH:
				frame = 3
			elif _rot_time > Consts.ROT_TIME - PLATE_FLASH:
				frame = 1
			else:
				frame = 2
		_:
			if state.rot_chamber >= 0:
				_plate_chamber = state.rot_chamber
				frame = 2
			elif _plate_chamber >= 0 and _plate_chamber < state.chambers.size() \
					and not RotationRules.is_settled(state, state.chambers[_plate_chamber]):
				frame = 2
			else:
				_plate_chamber = -1
	if state.rot_chamber >= 0:
		_plate_chamber = state.rot_chamber
	_world.set_plate_frame(_plate_chamber, frame)


## Warning glow (ROT_WARN_TIME), then the chamber turns (ROT_TIME), then the data is rotated.
func _advance_rotation(delta: float) -> void:
	var clockwise := state.rot_clockwise
	if _rot_phase == RotPhase.WARNING:
		_rot_time -= delta
		if _rot_time > 0.0:
			return
		_rot_phase = RotPhase.TURNING
		_rot_time = 0.0
		_world.begin_rotation(state, state.chambers[state.rot_chamber])
		EventBus.rotation_started.emit(clockwise)
		return
	_rot_time += delta
	var k := clampf(_rot_time / Consts.ROT_TIME, 0.0, 1.0)
	_world.set_rotation_angle(smoothstep(0.0, 1.0, k) * PI * 0.5 * (1.0 if clockwise else -1.0))
	if k < 1.0:
		return
	RotationRules.apply(state)
	_world.end_rotation()
	_rot_phase = RotPhase.NONE
	_rot_time = 0.0
	EventBus.rotation_finished.emit(clockwise)
	_sync_message()


## Camera point of the intro at this moment: the gate, then a smooth glide to the hero.
func _advance_intro(delta: float) -> Vector2:
	_intro_time += delta
	var k := clampf((_intro_time - INTRO_HOLD) / INTRO_TIME, 0.0, 1.0)
	var eased := 0.5 - 0.5 * cos(k * PI)  # sine in-out
	var point := _intro_from.lerp(_world.hero_position(), eased)
	if k >= 1.0:
		_intro_time = -1.0
	return point


## The hero would act on this key right now: he stands still, or it turns him around mid-step
## (nothing else holds the sim).
func _hero_waiting_for_input(dir: Vector2i) -> bool:
	if state == null or state.hero_dead or state.completed or state.rot_chamber >= 0 \
			or _rot_phase != RotPhase.NONE or is_dialog_open() or not _input_enabled or _fly_mode \
			or is_intro_playing() or _lock_time > 0.0 or cutscene_active:
		return false
	return state.hero.progress == 0 or (dir == -state.hero.dir and HeroRules.can_turn_back(state))


static func _event_dir(event: InputEvent) -> Vector2i:
	for action: StringName in InputReader.ACTIONS:
		if event.is_action_pressed(action, false):
			return InputReader.ACTIONS[action]
	return Vector2i.ZERO


func _read_input() -> SimInput:
	_input.drop_released(Input.is_action_pressed)
	var input := _input.read()
	if not _input_enabled or _fly_mode or is_intro_playing() or _lock_time > 0.0 or cutscene_active:
		return SimInput.new()
	return input



func _reset_timing() -> void:
	_tick_acc = 0.0
	_death_timer = 0.0
	_rot_phase = RotPhase.NONE
	_rot_time = 0.0
	_world.end_rotation()
	_input.clear()


## Squashed by a boulder: every heart is gone, so game over (see _start_again).
func _restart_after_crush() -> void:
	_start_again()


## Game over (every heart gone): back to the last checkpoint the hero reached, or to the start of
## the room if he has reached none, with full hearts.
func _start_again() -> void:
	game_over.emit()
	_show_try_again(_checkpoint_state != null)
	if _checkpoint_state != null:
		_undo_stack.clear()
		_restore(_checkpoint_state.duplicate_deep())
		_snap_camera()
		EventBus.rewound.emit(state.hero.cell)
	else:
		restart_room()
	lives = SimTypes.LIVES
	lives_changed.emit(lives)


## Room 3: the spiked walls caught the hero but he has hearts left: floor 4 starts again from the
## moment the walls started (walls, chest and boulders as they were).
func _restart_trap() -> void:
	_undo_stack.clear()
	_restore(_trap_state.duplicate_deep())
	_snap_camera()
	EventBus.rewound.emit(state.hero.cell)
	walls_started.emit()


## The old hero thawed earlier in this run (B's save flag), so he walks with the hero in room 3.
static func _old_hero_with_us() -> bool:
	return is_instance_valid(SaveData) and SaveData.get_flag(OLD_HERO_FLAG)


## After a death: go back DEATH_REWIND_MOVES hero steps (or to the oldest snapshot / the level
## start if there are fewer). No lives, no game over (Plan A section 7).
func _rewind_after_death() -> void:
	if lives <= 0:
		_start_again()  # out of lives: the last checkpoint, or the start of the room
		return
	var target: SimState = null
	for i in Consts.DEATH_REWIND_MOVES:
		if _undo_stack.is_empty():
			break
		target = _undo_stack.pop_back()
	_restore(target if target != null else _initial.duplicate_deep())
	EventBus.rewound.emit(state.hero.cell)


## Makes `snapshot` the live state and redraws it. The hero is put at rest (no half-finished step
## or turn), so a restored state never slides in from somewhere else.
func _restore(snapshot: SimState) -> void:
	state = snapshot
	state.hero.progress = 0
	state.hero.turn_ticks = 0
	state.hero.buffered = Vector2i.ZERO
	_reset_timing()
	_world.stop_terrain_breaks()
	_world.draw(state, 0.0)
	_sync_message()


## Tells Developer B which wall message is next to the hero now (message_left, then message_nearby).
func _sync_message() -> void:
	var now := MessageRules.nearby(state) if state != null else ""
	if now == _shown_message:
		return
	var old := _shown_message
	_shown_message = now
	if not old.is_empty():
		EventBus.message_left.emit(old)
	if not now.is_empty():
		EventBus.message_nearby.emit(now)


## message_shown every time the hero arrives on a message block (once per arrival, not again
## while he stays); Developer B shows the text on the message tablet. Waits while the player
## cannot play (title menu behind, intro, dialog, rotation, death).
func _update_message_bubble() -> void:
	var cell := MessageRules.nearby_cell(state)
	if cell == MessageRules.NONE:
		_bubble_cell = MessageRules.NONE
		return
	if cell == _bubble_cell:
		return  # already shown for this visit (also when he only walks over it)
	if not _input_enabled or is_intro_playing() or is_dialog_open() or is_rotating() or state.hero_dead:
		return
	_bubble_cell = cell
	_show_message(state.messages[state.index(cell)])


## Shows a text on Developer B's tablet (EventBus.message_shown). Ids that data/texts.json does not
## know yet fall back to the room's own "texts" in levels/<room>.json, so the player never sees a
## bare id; once B adds the id, texts.json wins.
func _show_message(id: String) -> void:
	if Texts.t(id) == id:
		id = get_text(id)
	EventBus.message_shown.emit(id)


## Text of `id` in the player's language: data/texts.json, else this room's "texts" block
## (levels/<room>.json), else the id itself. For B's dialog UI (dialog_requested gives ids).
func get_text(id: String) -> String:
	var text := Texts.t(id)
	if text != id:
		return text
	var lang: String = SaveData.language if is_instance_valid(SaveData) else "en"
	var own: Dictionary = _room_texts.get(lang, {})
	var english: Dictionary = _room_texts.get("en", {})
	return str(own.get(id, english.get(id, id)))


## The "texts" block of levels/<room>.json ({ lang: { id: text } }), or {}.
static func _read_room_texts(p_room_id: String) -> Dictionary:
	var texts: Variant = _read_room_json(p_room_id).get("texts")
	return texts if texts is Dictionary else {}


## levels/<room>.json as a Dictionary ({} without one). The loader reads the rules from it; the
## controller only its texts and the renderer's "look".
static func _read_room_json(p_room_id: String) -> Dictionary:
	var path := LevelLoader.LEVELS_DIR.path_join(p_room_id + ".json")
	if not FileAccess.file_exists(path):
		return {}
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	return data if data is Dictionary else {}


# ---- room 1 guide: dialog, rumble, hints ----

## A dialog is showing: the sim waits.
func is_dialog_open() -> bool:
	return _dialog_index >= 0


# ---- room 2 ending: the old hero thaws (OldHeroThaw) ----

func _start_thaw(cell: Vector2i) -> void:
	_end_thaw()
	cutscene_active = true
	_input.clear()
	_thaw = OldHeroThaw.new()
	_thaw.controller = self
	_thaw.frozen_cell = cell
	_world.add_child(_thaw)
	_thaw.finished.connect(func() -> void: cutscene_active = false)
	_thaw.play()


## Drops the ending (new room, restart): no cutscene, no follower.
func _end_thaw() -> void:
	cutscene_active = false
	if _thaw != null and is_instance_valid(_thaw):
		_thaw.queue_free()
	_thaw = null


## The cutscene's step 8: the ice is gone, the exit opens if the fragments are there.
func finish_thaw() -> void:
	var events: Array[Dictionary] = []
	IceEscapeRules.finish_thaw(state, events)
	old_hero_thawed = true
	_emit(events)


## A story dialog (dialog_requested) started by a cutscene.
func start_story_dialog(lines: PackedStringArray) -> void:
	_start_dialog(lines)


## World position of the HUD bar at `x_part` of the screen width (the key slot is 0.556).
func hud_world_point(x_part: float) -> Vector2:
	return _hud_point(x_part)


func hero_world_position() -> Vector2:
	return _world.hero_node().position


func shake_camera(px: float, time: float) -> void:
	_camera.shake(px, time)


## The old hero thaw cutscene or its follower, or null (for tests).
func old_hero() -> OldHeroThaw:
	return _thaw if _thaw != null and is_instance_valid(_thaw) else null


## Developer B's dialog UI calls this when the player has read every line.
func dialog_finished() -> void:
	_close_dialog()


func _start_dialog(lines: PackedStringArray) -> void:
	_dialog = lines
	_dialog_index = 0
	_input.clear()
	dialog_requested.emit(lines)
	if use_builtin_dialog:
		_show_dialog_line()


func _next_dialog_line() -> void:
	_dialog_index += 1
	if _dialog_index >= _dialog.size():
		_close_dialog()
	else:
		_show_dialog_line()


func _close_dialog() -> void:
	_dialog_index = -1
	_dialog = []
	_input.clear()
	if _dialog_layer != null:
		_dialog_layer.visible = false


## Game over card: the screen darkens, TRY AGAIN punches in with where the hero starts again
## under it, then everything fades. Screen space, under the HUD (layer 5) so the hearts refilling
## stay visible. Texts come from data/texts.json when B adds the ids, else English.
func _show_try_again(at_checkpoint: bool) -> void:
	var layer := CanvasLayer.new()
	layer.layer = TRY_AGAIN_LAYER
	add_child(layer)
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(root)
	var shade := ColorRect.new()
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.color = TRY_AGAIN_SHADE
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(shade)
	# the column fills the screen and centres its lines itself (no position maths)
	var box := VBoxContainer.new()
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_theme_constant_override(&"separation", 6)
	root.add_child(box)
	var title := _card_label(_game_text("try_again", "TRY AGAIN"), 64, TRY_AGAIN_GOLD, 10)
	box.add_child(title)
	var sub_id := "try_again_checkpoint" if at_checkpoint else "try_again_start"
	var sub_text := "Back to the last checkpoint" if at_checkpoint else "Back to the start of the room"
	box.add_child(_card_label(_game_text(sub_id, sub_text), 22, Color(0.92, 0.9, 0.84), 6))
	title.resized.connect(func() -> void: title.pivot_offset = title.size / 2.0)  # punch from its centre
	root.modulate.a = 0.0
	title.scale = Vector2.ONE * 1.5
	var tween := root.create_tween()
	tween.tween_property(root, "modulate:a", 1.0, 0.15)
	tween.parallel().tween_property(title, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_interval(TRY_AGAIN_HOLD)
	tween.tween_property(root, "modulate:a", 0.0, 0.45).set_ease(Tween.EASE_IN)
	tween.tween_callback(layer.queue_free)


## "CHECKPOINT" card: the try-again card's gold title punching in at the top of the screen, with
## what it means under it, then it fades. No shade and no input lock: he keeps walking.
func _show_checkpoint_card() -> void:
	if is_instance_valid(_checkpoint_card):
		_checkpoint_card.queue_free()
	var layer := CanvasLayer.new()
	layer.layer = TRY_AGAIN_LAYER
	add_child(layer)
	_checkpoint_card = layer
	var box := VBoxContainer.new()
	box.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	box.offset_top = CHECKPOINT_CARD_TOP
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_theme_constant_override(&"separation", 2)
	layer.add_child(box)
	var title := _card_label(_game_text("checkpoint_title", "CHECKPOINT"), 40, TRY_AGAIN_GOLD, 8)
	box.add_child(title)
	box.add_child(_card_label(_game_text("checkpoint_sub", "You start here if you lose every heart"), 18, Color(0.92, 0.9, 0.84), 5))
	title.resized.connect(func() -> void: title.pivot_offset = title.size / 2.0)  # punch from its centre
	box.modulate.a = 0.0
	title.scale = Vector2.ONE * 1.5
	var tween := box.create_tween()
	tween.tween_property(box, "modulate:a", 1.0, 0.15)
	tween.parallel().tween_property(title, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_interval(CHECKPOINT_CARD_HOLD)
	tween.tween_property(box, "modulate:a", 0.0, 0.45).set_ease(Tween.EASE_IN)
	tween.tween_callback(layer.queue_free)


## The checkpoint card is showing (tests).
func is_checkpoint_card_shown() -> bool:
	return is_instance_valid(_checkpoint_card)


static func _card_label(text: String, size: int, color: Color, outline: int) -> Label:
	var label := Label.new()
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_override(&"font", UiKit.pixel_font())
	label.add_theme_font_size_override(&"font_size", size)
	label.add_theme_color_override(&"font_color", color)
	label.add_theme_color_override(&"font_outline_color", Color(0.08, 0.05, 0.02))
	label.add_theme_constant_override(&"outline_size", outline)
	label.add_theme_color_override(&"font_shadow_color", Color(0, 0, 0, 0.6))
	label.add_theme_constant_override(&"shadow_offset_y", 4)
	return label


## A game-wide text from data/texts.json, or english while B has not added id yet.
static func _game_text(id: String, english: String) -> String:
	var text := Texts.t(id)
	return english if text == id else text


## Placeholder dialog panel (Developer B replaces it with the real one).
func _show_dialog_line() -> void:
	if _dialog_layer == null:
		_dialog_layer = CanvasLayer.new()
		_dialog_layer.layer = 50
		var panel := PanelContainer.new()
		var style := StyleBoxFlat.new()
		style.bg_color = Color(0.04, 0.06, 0.05, 0.88)
		style.border_color = Color(0.85, 0.95, 0.6)
		style.set_border_width_all(2)
		style.set_corner_radius_all(6)
		style.set_content_margin_all(18)
		panel.add_theme_stylebox_override("panel", style)
		panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
		panel.offset_left = -420
		panel.offset_right = 420
		panel.offset_top = -170
		panel.offset_bottom = -40
		_dialog_label = Label.new()
		_dialog_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_dialog_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_dialog_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		_dialog_label.add_theme_font_size_override("font_size", 26)
		panel.add_child(_dialog_label)
		_dialog_layer.add_child(panel)
		add_child(_dialog_layer)
	_dialog_layer.visible = true
	_dialog_label.text = "%s\n[any key]" % get_text(_dialog[_dialog_index])
	_dialog_label.visible_ratio = 0.0
	_dialog_label.create_tween().tween_property(_dialog_label, "visible_ratio", 1.0, 0.5)


## Camera rumble during the water escape: stronger as the water gets closer; stops once the hero
## has climbed out of the zone.
func _update_escape_rumble() -> void:
	if state != null and state.ice_escape == IceEscapeRules.RUNNING and not state.hero_dead:
		# room 2: stronger as the crack front gets closer behind the hero
		var gap := IceEscapeRules.front_gap(state)
		_camera.rumble = RUMBLE_PX[2 if gap >= 0 and gap <= 1 else (1 if gap == 2 else 0)]
		return
	if state == null or not _escape_shaking:
		_camera.rumble = 0.0
		return
	if not state.water_running or state.hero.cell.y < state.water_zone.position.y:
		_escape_shaking = state.water_running and state.hero.cell.y >= state.water_zone.position.y
		_camera.rumble = 0.0
		if not _escape_shaking:
			escape_finished.emit()
		return
	var rows := WaterRules.rows_left(state)
	var level := 2 if rows >= 0 and rows <= 1 else (1 if rows >= 0 and rows <= 2 else 0)
	_camera.rumble = 0.0 if is_dialog_open() else RUMBLE_PX[level]


## Level point where the HUD shows its counters (reward fly-to target): near the top-left of the view.
func _emit_lives() -> void:
	lives_changed.emit(lives)


func _hud_point(x_part: float) -> Vector2:
	var view := _camera.visible_rect()
	return view.position + Vector2(view.size.x * x_part, view.size.y * 0.072)


static func _gate_hint_text(missing: int, no_key: bool) -> String:
	if missing > 0 and no_key:
		return "The gate needs %d more fragments\nand the blue diamond." % missing
	if missing > 0:
		return "The gate needs %d more fragments." % missing
	return "The gate needs the blue diamond."


## Id of the wall message currently announced with message_nearby, "" = none.
func get_shown_message() -> String:
	return _shown_message


func _may_step(input: SimInput) -> bool:
	var hero := state.hero
	if state.hero_dead or state.completed or state.rot_chamber >= 0 or hero.progress > 1 or hero.turn_ticks > 1:
		return false
	return input.dir != Vector2i.ZERO or input.pressed != Vector2i.ZERO or hero.buffered != Vector2i.ZERO


static func _is_hero_step(e: Dictionary) -> bool:
	return e["type"] == "hero_moved"


func _push_undo(snapshot: SimState) -> void:
	_undo_stack.push_back(snapshot)
	if _undo_stack.size() > MAX_UNDO:
		_undo_stack.pop_front()


## Sim events -> EventBus signals (names and parameters exactly as contract 7.2).
func _emit(events: Array[Dictionary]) -> void:
	for e in events:
		match e["type"]:
			"hero_moved":
				EventBus.hero_moved.emit(e["from"], e["to"])
			"hero_turned":
				EventBus.hero_turned.emit(e["dir"])
			"dirt_cut":
				_world.show_terrain_break(e["cell"])
				EventBus.dirt_cut.emit(e["cell"])
			"boulder_pushed":
				EventBus.boulder_pushed.emit(e["from"], e["to"])
			"diamond_collected":
				EventBus.diamond_collected.emit(e["cell"], e["collected"], e["total"])
			"exit_opened":
				EventBus.exit_opened.emit(e["cell"])
			"room_completed":
				EventBus.room_completed.emit(room_id)
			"object_landed":
				var cell: Vector2i = e["cell"]
				EventBus.object_landed.emit(cell, e["kind"])
				if e["kind"] == SimTypes.Kind.BOULDER and _camera.visible_rect().has_point((Vector2(cell) + Vector2(0.5, 0.5)) * Consts.TILE):
					_camera.shake(LAND_SHAKE_PX, LAND_SHAKE_TIME)
			"shield_saved":
				# a boulder that would have crushed the hero shattered on the shield: it is gone,
				# the three hearts stay
				lives = mini(lives, SimTypes.LIVES)
				lives_changed.emit(lives)
				_world.show_shield_block(e["cell"], e["hero"])
				_camera.shake(7.0, 0.3)
			"snake_killed":
				_world.show_squashed_snake(e["cell"], e.get("left", false))
				EventBus.snake_killed.emit(e["cell"])
			"hero_died":
				_death_timer = Consts.DEATH_FX_TIME
				if e["cause"] == "spikes":
					_camera.shake(9.0, 0.4)
				# a boulder (falling on him or the 2 s hold running out) or a hole in the broken ice of
				# room 2 (deep water) takes every heart: back to the checkpoint / start
				lives = 0 if e["cause"] == "crushed" or e["cause"] == "fall" else lives - 1
				lives_changed.emit(lives)
				if e["cause"] == "water":
					_world.show_splash(state.hero.cell)
				EventBus.hero_died.emit(e["cause"])
			"hero_bitten":
				# A snake/bat bite, an icicle or the water costs a life but is not a death (no rewind):
				# the hero keeps moving; the snake or bat rests 2 s, the water waits 1.5 s.
				# The last life: a real death (game over, the room starts again).
				lives -= 1
				lives_changed.emit(lives)
				_camera.shake(4.0, 0.25)
				_world.show_hero_hurt(SnakeRules.REST_TICKS * Consts.TICK)
				if e.get("cause", "") == "water":
					_world.show_splash(state.hero.cell)
				if lives <= 0:
					state.hero_dead = true
					state.death_cause = e.get("cause", "snake")
					_death_timer = Consts.DEATH_FX_TIME
					EventBus.hero_died.emit(state.death_cause)
			"key_collected":
				_lock_time = maxf(CHEST_LOCK_TIME, _world.chest_reward_time())  # the hero lifts the reward
				_input.clear()  # no key pressed during the walk onto the chest carries him off it
				_world.show_key_reward(e["cell"], _hud_point(0.556))  # the key slot in the HUD bar
				key_collected.emit(e["cell"])
				if state.trap_state == SpikeWallRules.RUNNING:
					_show_message(TOMB_GATE_OPEN)  # room 3: the green diamond opened the altar gate
			"exit_locked":
				if _gate_hint_cooldown <= 0.0:
					_gate_hint_cooldown = GATE_HINT_TIME
					var missing := maxi(state.needed() - state.diamonds_collected, 0)
					var no_key := state.key_required and not state.has_key
					if use_builtin_dialog:  # else Developer B's message tablet shows it (gate_locked)
						_world.show_gate_hint(_gate_hint_text(missing, no_key), GATE_HINT_TIME)
					gate_locked.emit(missing, no_key)
			"friend_freed":
				_world.show_friend_heart()
				friend_freed.emit()
			"door_opening":
				_camera.shake(2.0, 0.6)
			"door_opened":
				_world.show_door_open(e["cell"])
				_camera.shake(4.0, 0.3)
			"door_slammed":
				_world.show_door_slam(e["cell"])
				_camera.shake(7.0, 0.5)
			"escape_started":
				_escape_shaking = true
				_world.start_water_leaks()
				escape_started.emit()
				_start_dialog(ESCAPE_LINES)
			"friend_cut":
				_world.show_terrain_break(e["cell"])
				EventBus.dirt_cut.emit(e["cell"])
			"friend_bite":
				_camera.shake(3.0, 0.3)
			"hidden_chest_revealed":
				_world.show_secret_reveal([e["cell"]])
				_camera.shake(LAND_SHAKE_PX * 2.0, LAND_SHAKE_TIME * 2.0)
			"water_rose", "friend_crack":
				pass  # drawn from the state
			"ice_broken":
				_camera.shake(LAND_SHAKE_PX * 2.0, LAND_SHAKE_TIME * 2.0)
				EventBus.ice_broken.emit(e["cell"])
			"chest_opened":
				# The fragments inside reach the HUD through the diamond_collected events that follow.
				_lock_time = maxf(CHEST_LOCK_TIME, _world.chest_reward_time())  # the hero lifts the reward
				_input.clear()  # no key pressed during the walk onto the chest carries him off it
				if e["diamonds"] > 0:
					_world.show_fragment_burst(e["cell"], e["diamonds"], _hud_point(0.456))  # the fragment icon in the HUD bar
				_camera.shake(LAND_SHAKE_PX, LAND_SHAKE_TIME)
				chest_opened.emit(e["cell"], e["kind"], e["diamonds"])
			"heart_found":
				# a heart chest: the hero lifts a heart, it flies to the next empty heart in the HUD;
				# with every heart full it becomes the shield round them (flies to the middle heart)
				var slot := lives if lives < SimTypes.LIVES else 1
				_world.show_heart_reward(e["cell"], _hud_point(HEART_HUD_PARTS[clampi(slot, 0, HEART_HUD_PARTS.size() - 1)]))
				lives = mini(lives + 1, MAX_LIVES)
				# the HUD shows it when it lands
				get_tree().create_timer(_world.chest_reward_time(), false).timeout.connect(_emit_lives)
			"secret_found":
				_world.show_secret_reveal(e["cells"])
				_camera.shake(LAND_SHAKE_PX, LAND_SHAKE_TIME)
				secret_found.emit(e["cell"])
			"final_diamond_touched":
				set_input_enabled(false)  # Plan A 5.3: the ending takes over (Developer B)
				EventBus.final_diamond_touched.emit()
			"rotation_ready":
				_rot_phase = RotPhase.WARNING
				_rot_time = Consts.ROT_WARN_TIME
				_camera.shake(ROT_SHAKE_PX, Consts.ROT_WARN_TIME)
				EventBus.rotation_warning.emit(e["cell"], e["clockwise"])
			"checkpoint_reached":
				_checkpoint_state = state.duplicate_deep()
				# reached as he steps onto it: he starts again standing on it, not mid-step
				_checkpoint_state.hero.progress = 0
				_checkpoint_state.hero.pushing = false
				_checkpoint_state.hero.buffered = Vector2i.ZERO
				_world.show_checkpoint_reached(e["cell"])
				_show_checkpoint_card()
				checkpoint_reached.emit(e["cell"])
			"thin_ice_cracked":
				thin_ice_cracked.emit(e["cell"])
			"thin_ice_broken":
				_world.show_ice_shards(e["cell"], LevelRenderer.ICE_BREAK_SHARDS, LevelRenderer.ICE_BREAK_SHARD_SIZE)
				_camera.shake(ICE_BREAK_SHAKE_PX, ICE_BREAK_SHAKE_TIME)
				thin_ice_broken.emit(e["cell"])
			"icicle_shaking":
				icicle_shaking.emit(e["cell"])
			"icicle_shattered":
				_world.show_ice_shards(e["cell"])
				icicle_shattered.emit(e["cell"])
			"hole_filled":
				_camera.shake(LAND_SHAKE_PX, LAND_SHAKE_TIME)
				hole_filled.emit(e["cell"])
			"ice_escape_started":
				_camera.shake(9.0, 0.6)
				_show_message(ICE_ESCAPE_MESSAGE)
				ice_escape_started.emit()
			"ice_escape_cracked":
				pass  # drawn from the state
			"ice_hole_opened":
				_world.show_ice_shards(e["cell"])
				ice_hole_opened.emit(e["cell"])
			"ice_escape_finished":
				_camera.rumble = 0.0
				ice_escape_finished.emit()
			"old_hero_thaw":
				_start_thaw(e["cell"])
			"frozen_hero_found":
				_camera.shake(3.0, 0.15)
				_start_dialog(FROZEN_HERO_MESSAGES)   # a short talk with faces; the sim waits for it
				frozen_hero_found.emit(e["cell"])
			"bat_killed":
				_world.show_ice_shards(e["cell"])
				bat_killed.emit(e["cell"])
			"cactus_crushed":
				_world.show_crushed(e["cell"], SimTypes.Kind.CACTUS)
				_camera.shake(LAND_SHAKE_PX, LAND_SHAKE_TIME)
				cactus_crushed.emit(e["cell"])
			"scorpion_killed":
				_world.show_crushed(e["cell"], SimTypes.Kind.SCORPION, e.get("left", false))
				EventBus.snake_killed.emit(e["cell"])  # the enemy-squashed sound
				scorpion_killed.emit(e["cell"])
			"sun_plate_pressed", "sun_plate_released":
				sun_plate_changed.emit(e["cell"], e["type"] == "sun_plate_pressed")
			"sun_door_opened":
				_world.show_door_open(e["cell"])
				_camera.shake(2.0, 0.3)
				sun_door_changed.emit(e["cell"], true)
			"sun_door_closed":
				_world.show_door_slam(e["cell"])
				_camera.shake(3.0, 0.2)
				sun_door_changed.emit(e["cell"], false)
			"sun_door_slammed":
				_world.show_door_slam(e["cell"])
				_camera.shake(7.0, 0.5)
				sun_door_changed.emit(e["cell"], false)
			"sun_door_locked":
				if _door_hint_cooldown <= 0.0:
					_door_hint_cooldown = GATE_HINT_TIME
					var door := SunDoorRules.door_at(state, e["cell"])
					var sealed := door >= 0 and not SunDoorRules.plates_ready(state, door)
					_show_message(TOMB_DOOR_SEALED if sealed else TOMB_DOOR_FRAGMENTS)
			"trap_started":
				_trap_state = state.duplicate_deep()
				_camera.shake(6.0, 0.4)
				_show_message(TOMB_WALLS)
				walls_started.emit()
			"trap_step":
				_camera.shake(WALL_STEP_SHAKE_PX, WALL_STEP_SHAKE_TIME)
				walls_moved.emit(e["step"])
			"trap_stopped":
				walls_stopped.emit()
			_:
				push_warning("unhandled sim event: %s" % e)


func _snap_camera() -> void:
	_fly_point = _world.hero_position()
	_camera.target = _fly_point
	_camera.snap_to_target()
	_fly_point = _camera.position


func _update_debug_label() -> void:
	var view := _camera.view_size()
	var status := "COMPLETED" if state.completed else ("exit OPEN" if state.exit_open else "exit closed")
	if is_rotating():
		status += "  ROTATING"
	if not _shown_message.is_empty():
		status += "  msg " + _shown_message
	_debug_label.text = "%s  %dx%d  hero %s  diamonds %d/%d  %s\ncamera %s  view %dx%d  %d fps\nF1 grid   F2 fly/follow   F5 reload file   F6 next room   F7 sandbox   F11 fullscreen
Ctrl+1/2/3 room   Ctrl+Left/Right checkpoint   Ctrl+G fragments + key" % [
		room_id, state.width, state.height, state.hero.cell, state.diamonds_collected, state.diamonds_total, status,
		"FLY (arrows/WASD)" if _fly_mode else "follow hero", view.x, view.y, Engine.get_frames_per_second()]
