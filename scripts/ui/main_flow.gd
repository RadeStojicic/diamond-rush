extends Node
## Root of the game (main.tscn): the game-flow state machine. Owner: Developer B.
##   TITLE (title, main menu) -> ROOM (room1 .. room3, "room complete" panel between rooms)
##   -> ENDING -> CREDITS ("THE END", then the roll) -> TITLE. The menu's CREDITS plaque opens the roll too.
## NEW GAME starts room1 (the story intro scene comes later); CONTINUE starts the saved room.
## Both play the level's camera fly-over. The run is saved when a room starts and is completed.
## The level is Developer A's level.tscn, used only through the LevelAPI (contract 7.4).
## Until A's level is merged (Sync 1) level.tscn is an empty stub: the flow still runs and
## F8 (debug builds) finishes the current room.

enum State { TITLE, ROOM, ENDING, CREDITS, INTRO }

const TITLE_SCENE: PackedScene = preload("res://scenes/ui/title.tscn")
const PAUSE_SCENE: PackedScene = preload("res://scenes/ui/pause.tscn")
const SHOP_SCENE: PackedScene = preload("res://scenes/ui/shop.tscn")
const ENDING_SCENE: PackedScene = preload("res://scenes/ui/ending.tscn")
const CREDITS_SCENE: PackedScene = preload("res://scenes/ui/credits.tscn")
const LEVEL_FILE := "res://levels/%s.txt"
const DEBUG_FINISH_KEY := KEY_F8
const TUTORIAL_FLAG := "tutorial_seen"

var state: State = State.TITLE
var room_id := ""

@onready var level: Node = $Level
@onready var _hud: Control = $HUD/Hud
@onready var _overlays: CanvasLayer = $Overlays
@onready var _transition: ColorRect = $Overlays/Transition

var _screen: Control = null   # title / ending / credits, whichever is showing
var _pause: Control = null
var _shop: Control = null
var _complete: Control = null # "room complete" panel
var _tutorial: TutorialPopup = null   # the welcome / controls window on NEW GAME
var _busy := false            # a transition is running: ignore input and signals that start another
var _sounds: LevelSounds = null   # the game's sounds and music (scripts/fx/level_sounds.gd)


## The intro film plays when the game starts (scripts that test the menu turn it off first).
var play_intro := true


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS   # Esc must work while paused; Level stays PAUSABLE
	level.process_mode = Node.PROCESS_MODE_PAUSABLE
	_hud.level = level
	GameSettings.load_and_apply()
	EventBus.room_completed.connect(_on_room_completed)
	EventBus.final_diamond_touched.connect(_on_final_diamond_touched)
	_sounds = LevelSounds.new()
	add_child(_sounds)
	_sounds.attach(level)
	if play_intro:
		_show_intro()   # the intro film when the game starts, then the title
	else:
		_show_title()


func has_level() -> bool:
	return level.has_method("load_room")


# ---------------------------------------------------------------- states

func _show_title() -> void:
	state = State.TITLE
	_sounds.active = false   # room1 runs silently behind the menu
	_close_room_complete()
	_set_paused(false)
	_hud.hide()
	_load_room(Consts.ROOMS[0], false)   # room1 runs behind the menu, without input
	Audio.play_music(&"title")
	var title := TITLE_SCENE.instantiate()
	title.new_game_pressed.connect(_on_new_game)
	title.continue_pressed.connect(_on_continue)
	title.shop_pressed.connect(open_shop)
	title.quit_pressed.connect(func() -> void: get_tree().quit())
	title.credits_pressed.connect(func() -> void: _with_fade(_show_credits.bind(false)))
	_set_screen(title)


## NEW GAME: forget the saved run and start room1, then the welcome / controls window.
func _on_new_game() -> void:
	SaveData.clear_progress()
	await _with_fade(func() -> void:
		_set_screen(null)
		_enter_room(Consts.ROOMS[0]))
	if tutorial_due():
		show_tutorial()


## True right after NEW GAME has put the player in room1 with a run that hasn't seen the window.
func tutorial_due() -> bool:
	return state == State.ROOM and room_id == Consts.ROOMS[0] and _tutorial == null 			and not SaveData.get_flag(TUTORIAL_FLAG)


## The welcome / controls window over room1: the game waits paused until it is closed, then the
## run's save remembers it (NEW GAME clears that, CONTINUE / respawn / restart never show it).
func show_tutorial() -> void:
	if _tutorial != null:
		return
	_set_paused(true)
	_tutorial = TutorialPopup.new()
	_hud.set_tutorial_open(true)
	_tutorial.closed.connect(func() -> void:
		_tutorial = null
		_hud.set_tutorial_open(false)
		SaveData.set_flag(TUTORIAL_FLAG)
		if state == State.ROOM and _pause == null:
			_set_paused(false))
	add_child(_tutorial)


## The intro film (assets/story/videos/start) when the game starts; then the title screen.
func _show_intro() -> void:
	state = State.INTRO
	_sounds.active = false
	_hud.hide()
	Audio.stop_music(0.5)
	var film := Film.create(Film.INTRO, Film.INTRO_CUT_END, Film.INTRO_SOUND)   # without its last 5 s
	film.finished.connect(_on_intro_finished)
	_set_screen(film)


func _on_intro_finished() -> void:
	while _busy:   # a missing film ends while the fade into it still runs
		await get_tree().process_frame
	if state != State.INTRO:
		return
	await _with_fade(_show_title)


## Old name, kept for scripts that start a game directly.
func _on_play() -> void:
	await _on_new_game()


## CONTINUE: the saved room (room1 if the saved room has no level file any more).
func _on_continue() -> void:
	if not SaveData.has_progress():
		return
	var id := str(SaveData.progress.get("room", ""))
	if not Consts.ROOMS.has(id) or not FileAccess.file_exists(LEVEL_FILE % id):
		id = Consts.ROOMS[0]
	await _with_fade(func() -> void:
		_set_screen(null)
		_enter_room(id))


func _enter_room(id: String) -> void:
	state = State.ROOM
	_sounds.active = true   # before loading: the room's music starts with it
	_close_room_complete()
	_load_room(id, true)
	_hud.show()
	SaveData.save_progress(id)
	if not has_level():
		_hud.show_notice(Texts.t("hud_level_missing"), 4.0)


func _on_room_completed(completed_id: String) -> void:
	if state != State.ROOM or _busy or _complete != null:
		return
	_set_input(false)
	var next := next_room(completed_id)
	var got := _room_result()
	if next.is_empty():
		# the last room (the third diamond is in place): straight into the ending film, no panel
		SaveData.clear_progress()   # the game is finished
		Audio.stop_music(_transition.DEFAULT_TIME)   # the level music fades with the screen
		await _with_fade(_show_ending)
		return
	else:
		SaveData.save_progress(next, got["fragments"], got["key"])
		if bool(level.get("old_hero_thawed")):
			SaveData.set_flag("old_hero_thawed")   # he follows the hero in room 3
	if level.has_method("play_hero_animation"):
		level.play_hero_animation("win")
	_complete = RoomCompletePanel.create(got["fragments"], got["needed"], got["key"], next.is_empty(),
		got["key_texture"], got["fragment_texture"])
	_complete.next_pressed.connect(func() -> void:
		_with_fade(func() -> void:
			_close_room_complete()
			if next.is_empty():
				_show_ending()
			else:
				_enter_room(next)))
	_overlays.add_child(_complete)
	_overlays.move_child(_complete, _transition.get_index())


## Fragments collected, fragments needed and the key diamond of the room just played.
func _room_result() -> Dictionary:
	var got := { "fragments": 0, "needed": 0, "key": false, "key_texture": null, "fragment_texture": null }
	# the room's colours for the panel icons (red key and aqua fragments in the Ice Hall)
	if level.has_method("get_key_textures"):
		var keys: Array = level.get_key_textures()
		got["key_texture"] = keys[0] if not keys.is_empty() else null
	if level.has_method("get_fragment_texture"):
		got["fragment_texture"] = level.get_fragment_texture()
	if level.has_method("get_diamonds"):
		var d: Vector2i = level.get_diamonds()
		got["fragments"] = d.x
		got["needed"] = d.y
	var sim = level.get("state")
	if sim != null:
		if sim.has_method("needed"):
			got["needed"] = sim.needed()
		got["key"] = bool(sim.get("has_key"))
	return got


func _close_room_complete() -> void:
	if _complete != null:
		_complete.queue_free()
		_complete = null


## The room after `id`, or "" when there is none (or its level file does not exist yet).
func next_room(id: String) -> String:
	var i := Consts.ROOMS.find(id)
	if i < 0 or i + 1 >= Consts.ROOMS.size():
		return ""
	var next: String = Consts.ROOMS[i + 1]
	return next if FileAccess.file_exists(LEVEL_FILE % next) else ""


func _on_final_diamond_touched() -> void:
	if state != State.ROOM or _busy:
		return
	_set_input(false)
	Audio.stop_music(_transition.DEFAULT_TIME)   # the level music fades with the screen
	await _with_fade(_show_ending)


func _show_ending() -> void:
	state = State.ENDING
	_sounds.active = false
	SaveData.clear_progress()   # the game is finished: CONTINUE is off again
	_hud.hide()
	_set_input(false)
	Audio.stop_music(0.3)   # the ending videos have their own sound (no music under them)
	var ending := ENDING_SCENE.instantiate()
	ending.finished.connect(func() -> void: _with_fade(_show_credits.bind(true)))   # "THE END", then the roll
	_set_screen(ending)


## The credits roll; `after_ending`: "THE END" first and no skipping in the first seconds.
func _show_credits(after_ending: bool = false) -> void:
	state = State.CREDITS
	_hud.hide()
	Audio.play_music(&"title")   # the menu theme, which then simply goes on in the menu
	var credits := CREDITS_SCENE.instantiate()
	credits.from_ending = after_ending
	credits.finished.connect(func() -> void: _with_fade(_show_title))
	_set_screen(credits)


# ---------------------------------------------------------------- pause and shop

func _unhandled_input(event: InputEvent) -> void:
	if _busy or _tutorial != null:
		return
	if event.is_action_pressed(&"pause"):
		if _shop != null:
			if _shop.has_popup():
				return   # the login panel on top closes itself
			close_shop()
		elif _pause != null:
			resume()
		elif state == State.ROOM and _complete == null:
			pause()
		else:
			return
		get_viewport().set_input_as_handled()
	elif OS.is_debug_build() and state == State.ROOM and _pause == null and event is InputEventKey \
			and event.pressed and not event.echo and (event as InputEventKey).physical_keycode == DEBUG_FINISH_KEY:
		EventBus.room_completed.emit(room_id)   # debug: pretend the hero reached the exit
		get_viewport().set_input_as_handled()


func pause() -> void:
	if _pause != null:
		return
	_set_paused(true)
	_pause = PAUSE_SCENE.instantiate()
	_pause.resume_pressed.connect(resume)
	_pause.restart_pressed.connect(func() -> void:
		resume()
		if level.has_method("restart_room"):
			level.restart_room())
	_pause.title_pressed.connect(func() -> void: _with_fade(_show_title))
	_overlays.add_child(_pause)
	_overlays.move_child(_pause, _transition.get_index())   # keep the fade on top


func resume() -> void:
	_set_paused(false)


func open_shop() -> void:
	if _shop != null:
		return
	_shop = SHOP_SCENE.instantiate()
	_shop.closed.connect(close_shop)
	_overlays.add_child(_shop)
	_overlays.move_child(_shop, _transition.get_index())
	if _pause != null:
		_pause.hide()
	elif _screen != null:
		_screen.hide()


func close_shop() -> void:
	if _shop == null:
		return
	_shop.queue_free()
	_shop = null
	if _pause != null:
		_pause.show()
		_pause.focus()
	elif _screen != null:
		_screen.show()
		if _screen.has_method("focus"):
			_screen.focus()


# ---------------------------------------------------------------- helpers

func _set_paused(paused: bool) -> void:
	if not paused:
		if _shop != null:
			close_shop()
		if _pause != null:
			_pause.queue_free()
			_pause = null
	if get_tree().paused != paused:
		get_tree().paused = paused
		EventBus.game_paused.emit(paused)


func _set_screen(screen: Control) -> void:
	if _shop != null:
		close_shop()
	if _screen != null:
		_screen.queue_free()
	_screen = screen
	if screen != null:
		_overlays.add_child(screen)
		_overlays.move_child(screen, _transition.get_index())


func _load_room(id: String, input: bool) -> void:
	room_id = id
	if has_level():
		level.load_room(id)
	else:
		EventBus.room_loaded.emit(id)   # stub level: keep HUD and music working
	_set_input(input)


func _set_input(enabled: bool) -> void:
	if level.has_method("set_input_enabled"):
		level.set_input_enabled(enabled)


## Fade out, run `change`, fade in. Ignores calls while another transition runs.
func _with_fade(change: Callable) -> void:
	if _busy:
		return
	_busy = true
	await _transition.fade_out()
	_set_paused(false)
	change.call()
	await _transition.fade_in()
	_busy = false
