extends Control
## Ending sequence (ENDING SEQUENCE brief, assets/story/videos/end/). Owner: Developer B.
##   1. ending_part1 (24.8 s): diamonds, assembly, dialogue. No UI, gameplay input is off.
##   2. ending_choice_loop (4 s) on loop; after 0.5 s the CHOICE OVERLAY fades in (0.5 s).
##   3. OVERWRITE -> ending_overwrite, RESTORE -> ending_restore (overlay fades out 0.3 s first).
##   4. The ending finishes -> 1 s black -> `finished` (main_flow returns to the main menu).
## The clips share their first / last frames: every switch is instant (the next clip is shown
## only once its first frame is decoded, so there is never a black frame between them).
## Esc skips: part 1 -> the choice; an ending -> the main menu.
## Every clip has its own sound track (music + sound effects), <clip>_music.ogg next to it, as long
## as the clip: started on the same frame; the choice loop's 4 s sound loops with it. Part 1 ends
## on the chord the loop starts with, so the cuts are seamless in sound too. No other music plays.
## Godot plays Ogg Theora only: the clips are read as .ogv with the brief's names. A missing
## clip is skipped (black), so the flow still works before the videos are converted.

signal finished

enum Phase { PART1, CHOICE, ENDING, DONE }

const VIDEO_DIR := "res://assets/story/videos/end/"
const PART1 := "ending_part1"
const LOOP := "ending_choice_loop"
const ENDINGS := { "overwrite": "ending_overwrite", "restore": "ending_restore" }
const STAGE := Vector2(1280, 720)
const BLACK_HOLD := 1.0
const OVERLAY_DELAY := 0.5
const OVERLAY_FADE_IN := 0.5
const OVERLAY_FADE_OUT := 0.3

var phase := Phase.PART1
## "overwrite" or "restore" once the player has chosen.
var choice := ""

var _stage: Control
var _video: VideoStreamPlayer = null      # the clip on screen
var _incoming: VideoStreamPlayer = null   # the next clip, shown once its first frame is there
var _overlay: EndingChoice = null
var _sound: AudioStreamPlayer = null      # the sound track of the clip playing


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var black := ColorRect.new()
	black.color = Color.BLACK
	black.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	black.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(black)
	# the 1280 x 720 film in the middle; wider screens get black bars
	_stage = Control.new()
	_stage.set_anchors_preset(Control.PRESET_CENTER)
	_stage.offset_left = -STAGE.x / 2
	_stage.offset_right = STAGE.x / 2
	_stage.offset_top = -STAGE.y / 2
	_stage.offset_bottom = STAGE.y / 2
	_stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_stage)
	_play_part1()


static func video_path(clip: String) -> String:
	return VIDEO_DIR + clip + ".ogv"


static func sound_path(clip: String) -> String:
	return VIDEO_DIR + clip + "_music.ogg"


static func has_video(clip: String) -> bool:
	return ResourceLoader.exists(video_path(clip))


# ---------------------------------------------------------------- flow

func _play_part1() -> void:
	phase = Phase.PART1
	if not _switch_to(PART1, false, _on_part1_finished):
		_on_part1_finished.call_deferred()


func _on_part1_finished() -> void:
	if phase != Phase.PART1:
		return
	_show_choice()


func _show_choice() -> void:
	phase = Phase.CHOICE
	_switch_to(LOOP, true)
	_overlay = EndingChoice.new()
	_overlay.modulate.a = 0.0
	_overlay.chosen.connect(_on_chosen)
	_stage.add_child(_overlay)
	var tw := _overlay.create_tween()
	tw.tween_interval(OVERLAY_DELAY)
	tw.tween_property(_overlay, "modulate:a", 1.0, OVERLAY_FADE_IN)
	tw.tween_callback(func() -> void: _overlay.accepting = true)


func _on_chosen(which: String) -> void:
	if phase != Phase.CHOICE:
		return
	choice = which
	SaveData.set_last_ending(which)
	phase = Phase.ENDING
	# the loop keeps playing while the overlay fades out, then the ending starts at once
	var tw := _overlay.create_tween()
	tw.tween_property(_overlay, "modulate:a", 0.0, OVERLAY_FADE_OUT)
	tw.tween_callback(func() -> void:
		_overlay.queue_free()
		_overlay = null
		if phase != Phase.ENDING:
			return   # skipped with Esc meanwhile
		if not _switch_to(ENDINGS[which], false, _on_ending_finished):
			_on_ending_finished())


func _on_ending_finished() -> void:
	if phase == Phase.DONE:
		return
	phase = Phase.DONE
	_clear_videos()   # black
	await get_tree().create_timer(BLACK_HOLD).timeout
	finished.emit()


# ---------------------------------------------------------------- video switching

## Starts `clip` over the current one. Returns false when the file does not exist.
func _switch_to(clip: String, loop: bool, on_finished: Callable = Callable()) -> bool:
	if not has_video(clip):
		_clear_videos()
		return false
	var stream := load(video_path(clip)) as VideoStream
	if stream == null:
		_clear_videos()
		return false
	if _incoming != null:
		_incoming.queue_free()
	var player := VideoStreamPlayer.new()
	player.name = clip
	player.stream = stream
	player.loop = loop
	player.expand = true
	player.size = STAGE
	player.mouse_filter = Control.MOUSE_FILTER_IGNORE
	player.modulate.a = 0.0 if _video != null else 1.0   # under it the old clip holds its last frame
	if on_finished.is_valid():
		player.finished.connect(on_finished)
	_stage.add_child(player)
	if _overlay != null:
		_stage.move_child(_overlay, -1)
	player.play()
	_play_sound(clip, loop)   # the same frame as the picture
	if _video == null:
		_video = player
	else:
		_incoming = player
	return true


func _process(_delta: float) -> void:
	# the next clip's first frame is decoded: show it, drop the old clip
	if _incoming != null and _incoming.stream_position > 0.0:
		_incoming.modulate.a = 1.0
		if _video != null:
			_video.queue_free()
		_video = _incoming
		_incoming = null


## The clip's sound track replaces the one playing (the clips cut on matching chords).
func _play_sound(clip: String, loop: bool) -> void:
	_stop_sound()
	_sound = Audio.film_sound(sound_path(clip), loop)
	if _sound != null:
		_sound.name = clip + "_sound"
		add_child(_sound)
		_sound.play()


func _stop_sound(fade: float = 0.0) -> void:
	if _sound == null:
		return
	var old := _sound
	_sound = null
	if fade <= 0.0:
		old.queue_free()
		return
	var tw := create_tween()
	tw.tween_property(old, "volume_db", Audio.SILENT_DB, fade)
	tw.tween_callback(old.queue_free)


func _clear_videos() -> void:
	_stop_sound(0.3)
	for p: VideoStreamPlayer in [_video, _incoming]:
		if p != null:
			p.queue_free()
	_video = null
	_incoming = null


# ---------------------------------------------------------------- skipping

func _unhandled_input(event: InputEvent) -> void:
	if not (event.is_action_pressed(&"pause") or event.is_action_pressed(&"ui_cancel")):
		return
	match phase:
		Phase.PART1:
			get_viewport().set_input_as_handled()
			_show_choice()
		Phase.ENDING:
			get_viewport().set_input_as_handled()
			_on_ending_finished()
