class_name Film
extends Control
## One full-screen video, then `finished` (the intro after NEW GAME). Owner: Developer B.
## The 1280 x 720 film sits in the middle (black bars on wider screens). Esc, Enter or a click
## skips it. Godot plays Ogg Theora only: a missing .ogv finishes at once, so the game still
## starts before the video is converted.

signal finished

const STAGE := Vector2(1280, 720)
const INTRO := "res://assets/story/videos/start/lost_fragment_intro.ogv"

var path := ""
var _player: VideoStreamPlayer = null
var _done := false


static func create(video_path: String) -> Film:
	var f := Film.new()
	f.path = video_path
	return f


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var black := ColorRect.new()
	black.color = Color.BLACK
	black.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	black.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(black)
	var stream := load(path) as VideoStream if ResourceLoader.exists(path) else null
	if stream == null:
		_finish.call_deferred()
		return
	_player = VideoStreamPlayer.new()
	_player.stream = stream
	_player.expand = true
	_player.set_anchors_preset(Control.PRESET_CENTER)
	_player.offset_left = -STAGE.x / 2
	_player.offset_right = STAGE.x / 2
	_player.offset_top = -STAGE.y / 2
	_player.offset_bottom = STAGE.y / 2
	_player.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_player.finished.connect(_finish)
	add_child(_player)
	_player.play()


func is_playing() -> bool:
	return _player != null and _player.is_playing()


func _finish() -> void:
	if _done:
		return
	_done = true
	if _player != null:
		_player.stop()
	finished.emit()


func _unhandled_input(event: InputEvent) -> void:
	if _done:
		return
	if event.is_action_pressed(&"pause") or event.is_action_pressed(&"ui_cancel") or event.is_action_pressed(&"ui_accept"):
		get_viewport().set_input_as_handled()
		_finish()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and not _done:
		accept_event()
		_finish()
