extends Node
## Music and sound effects. Owner: Developer B.
## Files are looked up by name, so designers only drop them in:
##   res://assets/audio/music/<track>.(ogg|mp3|wav)   e.g. title, room1, room2, room3, ending, credits
##   res://assets/audio/sfx/<name>.(ogg|wav|mp3)      names in SIGNAL_SFX plus "click", "type", "glitch"
## A missing file is silent (no error), so the game runs before the audio exists.

const MUSIC_DIR := "res://assets/audio/music/"
const SFX_DIR := "res://assets/audio/sfx/"
const EXTENSIONS: Array[String] = ["ogg", "mp3", "wav"]
const SFX_VOICES := 8
const SILENT_DB := -60.0

var music_volume_db := -6.0
var sfx_volume_db := 0.0

var _music_a: AudioStreamPlayer
var _music_b: AudioStreamPlayer
var _music_active: AudioStreamPlayer
var _music_track: StringName = &""
var _music_tween: Tween
var _sfx_pool: Array[AudioStreamPlayer] = []
var _sfx_next := 0
var _cache: Dictionary = {}   # path prefix -> AudioStream or null (missing)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS   # menu clicks and music keep working while paused
	_music_a = _make_player()
	_music_b = _make_player()
	_music_active = _music_a
	for i in SFX_VOICES:
		_sfx_pool.append(_make_player())
	_connect_signals()


## Cross-fades to `track` (no-op if it is already playing). Empty track = fade out.
func play_music(track: StringName, fade: float = 1.0) -> void:
	if track == _music_track:
		return
	_music_track = track
	var stream := _find(MUSIC_DIR, track) if track != &"" else null
	var old := _music_active
	var new := _music_b if old == _music_a else _music_a
	if _music_tween:
		_music_tween.kill()
	_music_tween = create_tween().set_parallel(true)
	_music_tween.tween_interval(fade)   # keeps the tween valid even when there is nothing to fade
	if stream != null:
		new.stream = stream
		new.volume_db = SILENT_DB
		new.play()
		_music_tween.tween_property(new, "volume_db", music_volume_db, fade)
		_music_active = new
	if old.playing:
		_music_tween.tween_property(old, "volume_db", SILENT_DB, fade)
		_music_tween.chain().tween_callback(old.stop)


## Volumes from the settings, 0..1 each (0 = silent). Music keeps its -6 dB headroom.
func set_volumes(music: float, sfx: float) -> void:
	music_volume_db = _to_db(music) + (-6.0 if music > 0.0 else 0.0)
	sfx_volume_db = _to_db(sfx)
	if _music_active.playing and (_music_tween == null or not _music_tween.is_running()):
		_music_active.volume_db = music_volume_db


func _to_db(linear: float) -> float:
	return SILENT_DB if linear <= 0.0 else maxf(linear_to_db(linear), SILENT_DB)


func stop_music(fade: float = 1.0) -> void:
	play_music(&"", fade)


func current_music() -> StringName:
	return _music_track


## Plays a short sound on the next free voice (oldest voice is reused when all are busy).
func play_sfx(sfx: StringName, pitch_jitter: float = 0.0) -> void:
	var stream := _find(SFX_DIR, sfx)
	if stream == null or sfx_volume_db <= SILENT_DB:
		return
	var player := _sfx_pool[_sfx_next]
	_sfx_next = (_sfx_next + 1) % _sfx_pool.size()
	player.stream = stream
	player.volume_db = sfx_volume_db
	player.pitch_scale = 1.0 + randf_range(-pitch_jitter, pitch_jitter)
	player.play()


func _connect_signals() -> void:
	EventBus.hero_moved.connect(func(_f: Vector2i, _t: Vector2i) -> void: play_sfx(&"step", 0.08))
	EventBus.dirt_cut.connect(func(_c: Vector2i) -> void: play_sfx(&"cut", 0.1))
	EventBus.boulder_pushed.connect(func(_f: Vector2i, _t: Vector2i) -> void: play_sfx(&"push"))
	EventBus.object_landed.connect(func(_c: Vector2i, _k: int) -> void: play_sfx(&"land", 0.1))
	EventBus.diamond_collected.connect(func(_c: Vector2i, _n: int, _t: int) -> void: play_sfx(&"diamond"))
	EventBus.exit_opened.connect(func(_c: Vector2i) -> void: play_sfx(&"exit_open"))
	EventBus.rotation_warning.connect(func(_c: Vector2i, _cw: bool) -> void: play_sfx(&"rotation_warning"))
	EventBus.rotation_started.connect(func(_cw: bool) -> void: play_sfx(&"rotation"))
	EventBus.hero_died.connect(func(_cause: String) -> void: play_sfx(&"glitch"))
	EventBus.undo_performed.connect(func(_c: Vector2i) -> void: play_sfx(&"undo"))
	EventBus.snake_killed.connect(func(_c: Vector2i) -> void: play_sfx(&"snake_killed"))
	EventBus.ice_broken.connect(func(_c: Vector2i) -> void: play_sfx(&"ice"))
	EventBus.room_completed.connect(func(_r: String) -> void: play_sfx(&"room_complete"))
	EventBus.message_shown.connect(func(_id: String) -> void: play_sfx(&"message", 0.05))
	EventBus.room_loaded.connect(func(room_id: String) -> void: play_music(StringName(room_id)))
	EventBus.purchase_state_changed.connect(func(_o: String, state: String) -> void:
		if state == "paid":
			play_sfx(&"purchase"))


func _find(dir: String, sound: StringName) -> AudioStream:
	var key := dir + String(sound)
	if _cache.has(key):
		return _cache[key]
	var stream: AudioStream = null
	for ext in EXTENSIONS:
		var path := "%s.%s" % [key, ext]
		if ResourceLoader.exists(path):
			stream = load(path) as AudioStream
			break
	_cache[key] = stream
	return stream


func _make_player() -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	add_child(p)
	return p
