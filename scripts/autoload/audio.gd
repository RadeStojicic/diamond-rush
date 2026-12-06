extends Node
## Music and sound effects. Owner: Developer B.
## Files are looked up by name, so designers only drop them in:
##   res://assets/audio/music/<file>.(ogg|mp3|wav)   track names map to files in MUSIC_FILES
##   res://assets/audio/sfx/<file>.(ogg|wav|mp3)     sound names map to files in SFX_ALIASES
## A missing file is silent (no error), so the game runs before the audio exists.
## Music always loops; sounds loop only when their file name ends in "_loop" (start_loop / stop_loop).
## Which game event plays which sound: scripts/fx/level_sounds.gd. The list: assets/audio/README.md.

const MUSIC_DIR := "res://assets/audio/music/"
const SFX_DIR := "res://assets/audio/sfx/"
const EXTENSIONS: Array[String] = ["ogg", "mp3", "wav"]
const SFX_VOICES := 12
const SILENT_DB := -60.0
## The music sits this far under the sounds, so the effects stay clear over it.
const MUSIC_HEADROOM_DB := -8.0
## Music turned down by this much under the death and key-diamond sounds (-8 - 12 = -20 dB).
const DUCK_DB := -12.0

## Track name -> music file. Names without an entry use their own name as the file name.
const MUSIC_FILES: Dictionary[StringName, String] = {
	&"title": "menu_theme",
	&"room1": "level1_music",
	&"room2": "level2_ice",
	&"room3": "level3_pyramid",
	&"walls": "level3_walls",   # room 3, floor 4, while the spiked walls move
}

## Volume of each music file (dB, added to the music volume): the tracks are mastered differently
## loud, so they are evened out here (level1_music is mastered loud).
const MUSIC_VOLUME_DB: Dictionary[StringName, float] = {
	&"level1_music": -2.0,
}

## Sound name used in the code -> sound file (older names, kept so callers need no change).
const SFX_ALIASES: Dictionary[StringName, StringName] = {
	&"click": &"menu_move",
	&"confirm": &"menu_select",
	&"message": &"tablet_message",
	&"ice": &"ice_shatter",          # the old hero's ice block breaks (thaw)
	&"ice_drip": &"ice_melt",        # the old hero's ice melts (thaw)
	&"gate_rumble": &"gate_open",    # the ice gate opens after the thaw
}

## Volume of each sound file (dB, added to the sound volume from the settings). The files are all
## normalised to about -1 dB peak, so loud, sharp or often repeated ones are turned down here.
const SFX_VOLUME_DB: Dictionary[StringName, float] = {
	&"menu_move": -9.0,
	&"menu_select": -6.0,
	&"type": 0.0,
	&"tablet_message": -3.0,
	&"footstep_1": -9.0,
	&"footstep_2": -8.0,
	&"fragment_pickup": -2.0,
	&"break_bush": -3.0,
	&"break_snow": -3.0,
	&"break_sandstone": -2.0,
	&"boulder_land": -4.0,
	&"boulder_push": -3.0,
	&"plate_press": -4.0,
	&"door_open": -1.0,
	&"door_close": -1.0,
	&"chest_open": -2.0,
	&"key_diamond": -3.0,
	&"gate_open": -1.0,
	&"undo_rewind": -6.0,
	&"checkpoint": -3.0,
	&"hero_death": -3.0,
	&"game_over": -4.0,
	&"level_complete": -4.0,
	&"water_rush_loop": -10.0,
	&"ice_crack": -3.0,
	&"ice_shatter": -1.0,
	&"icicle_fall": -2.0,
	&"bat_squeak": -8.0,
	&"ice_melt": -3.0,
	&"spike_wall_move": -5.0,
	&"scorpion_click": -6.0,
	&"mirage_shimmer_loop": -14.0,
}

## Shortest time (s) between two plays of one sound, for sounds that can pile up in one moment
## (a chest full of fragments, several boulders landing together).
const SFX_MIN_GAP: Dictionary[StringName, float] = {
	&"fragment_pickup": 0.12,
	&"boulder_land": 0.08,
	&"ice_crack": 0.1,
	&"menu_move": 0.03,
}

var music_volume_db := MUSIC_HEADROOM_DB
var _track_db := 0.0   # MUSIC_VOLUME_DB of the track playing
var sfx_volume_db := 0.0

var _music_a: AudioStreamPlayer
var _music_b: AudioStreamPlayer
var _music_active: AudioStreamPlayer
var _music_track: StringName = &""
var _music_tween: Tween
var _duck_tween: Tween   # music turned down under a loud sound (the hero's death)
var _sfx_pool: Array[AudioStreamPlayer] = []
var _sfx_next := 0
var _last_played: Dictionary = {}   # sound file -> Time.get_ticks_msec() of its last play
var _loops: Dictionary = {}         # sound file -> AudioStreamPlayer of a running loop
var _loop_tweens: Dictionary = {}   # sound file -> Tween fading that loop
var _cache: Dictionary = {}   # path prefix -> AudioStream or null (missing)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS   # menu clicks and music keep working while paused
	_music_a = _make_player()
	_music_b = _make_player()
	_music_active = _music_a
	for i in SFX_VOICES:
		_sfx_pool.append(_make_player())
	EventBus.purchase_state_changed.connect(func(_o: String, state: String) -> void:
		if state == "paid":
			play_sfx(&"purchase"))


## Cross-fades to `track` (no-op if it is already playing, unless `restart`). Empty track = fade out.
func play_music(track: StringName, fade: float = 1.0, restart: bool = false) -> void:
	if track == _music_track and not restart:
		return
	_music_track = track
	var file := StringName(MUSIC_FILES.get(track, String(track)))
	var stream := _find(MUSIC_DIR, file) if track != &"" else null
	_track_db = float(MUSIC_VOLUME_DB.get(file, 0.0))
	_set_loop(stream, true)
	if _duck_tween != null:
		_duck_tween.kill()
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
		_music_tween.tween_property(new, "volume_db", music_volume_db + _track_db, fade)
		_music_active = new
	if old.playing:
		_music_tween.tween_property(old, "volume_db", SILENT_DB, fade)
		_music_tween.chain().tween_callback(old.stop)


## Volumes from the settings, 0..1 each (0 = silent). Music keeps its headroom under the sounds.
func set_volumes(music: float, sfx: float) -> void:
	music_volume_db = _to_db(music) + (MUSIC_HEADROOM_DB if music > 0.0 else 0.0)
	sfx_volume_db = _to_db(sfx)
	if _music_active.playing and (_music_tween == null or not _music_tween.is_running()):
		_music_active.volume_db = music_volume_db + _track_db
	for file in _loops:
		(_loops[file] as AudioStreamPlayer).volume_db = _sfx_db(file)


func _to_db(linear: float) -> float:
	return SILENT_DB if linear <= 0.0 else maxf(linear_to_db(linear), SILENT_DB)


## A film's own sound track (intro, ending): a player at the music volume from the settings
## (no headroom: the film has no other sound to stay under). `loop` for the ending's choice loop.
## Returns null when the file is missing or the music is off. The caller adds it and plays it.
func film_sound(path: String, loop: bool = false) -> AudioStreamPlayer:
	if not ResourceLoader.exists(path) or music_volume_db <= SILENT_DB:
		return null
	var stream := load(path) as AudioStream
	if stream == null:
		return null
	_set_loop(stream, loop)
	var p := AudioStreamPlayer.new()
	p.stream = stream
	p.volume_db = music_volume_db - MUSIC_HEADROOM_DB
	return p


func stop_music(fade: float = 1.0) -> void:
	play_music(&"", fade)


func current_music() -> StringName:
	return _music_track


## Plays a short sound on the next free voice (oldest voice is reused when all are busy).
## `pitch_jitter` 0.05 = a random pitch 0.95..1.05, so repeated sounds do not sound the same.
func play_sfx(sfx: StringName, pitch_jitter: float = 0.0) -> void:
	var file := sound_file(sfx)
	var stream := _find(SFX_DIR, file)
	if stream == null or sfx_volume_db <= SILENT_DB:
		return
	var now := Time.get_ticks_msec()
	if SFX_MIN_GAP.has(file) and now - int(_last_played.get(file, -100000)) < int(SFX_MIN_GAP[file] * 1000.0):
		return
	_last_played[file] = now
	var player := _sfx_pool[_sfx_next]
	_sfx_next = (_sfx_next + 1) % _sfx_pool.size()
	player.stream = stream
	player.volume_db = _sfx_db(file)
	player.pitch_scale = 1.0 + randf_range(-pitch_jitter, pitch_jitter)
	player.play()


## The file a sound name plays (the name itself unless it is in SFX_ALIASES).
static func sound_file(sfx: StringName) -> StringName:
	return SFX_ALIASES.get(sfx, sfx)


## The volume a sound file plays at (settings + its own SFX_VOLUME_DB).
func _sfx_db(file: StringName) -> float:
	return sfx_volume_db + float(SFX_VOLUME_DB.get(file, 0.0))


## The hero lost a heart (any cause): hero_death, with the music turned down while it plays.
func play_hero_death() -> void:
	play_sfx_ducked(&"hero_death")


## Plays a sound with the music DUCK_DB quieter until it ends, then brings the music back in 0.5 s
## (the track keeps playing).
func play_sfx_ducked(sfx: StringName, duck_db: float = DUCK_DB) -> void:
	var stream := _find(SFX_DIR, sound_file(sfx))
	play_sfx(sfx)
	if stream == null or not _music_active.playing:
		return
	if _music_tween != null and _music_tween.is_running():
		return   # a cross-fade is running: leave the music alone
	if _duck_tween != null:
		_duck_tween.kill()
	var music := _music_active
	_duck_tween = create_tween()
	_duck_tween.tween_property(music, "volume_db", music_volume_db + _track_db + duck_db, 0.1)
	_duck_tween.tween_interval(maxf(stream.get_length() - 0.1, 0.0))
	_duck_tween.tween_property(music, "volume_db", music_volume_db + _track_db, 0.5)


## Starts a looping sound (fades in over `fade` s). No-op while it already runs.
func start_loop(sfx: StringName, fade: float = 0.3) -> void:
	var file := sound_file(sfx)
	if _loops.has(file):
		var running: AudioStreamPlayer = _loops[file]
		if not _loop_tweens.has(file):
			return
		_kill_loop_tween(file)   # it was fading out: bring it back
		_fade_loop(file, running, _sfx_db(file), fade, false)
		return
	var stream := _find(SFX_DIR, file)
	if stream == null or sfx_volume_db <= SILENT_DB:
		return
	_set_loop(stream, true)
	var player := _make_player()
	player.stream = stream
	player.volume_db = SILENT_DB
	player.play()
	_loops[file] = player
	_fade_loop(file, player, _sfx_db(file), fade, false)


## Fades a looping sound out over `fade` s and frees its player.
func stop_loop(sfx: StringName, fade: float = 0.5) -> void:
	var file := sound_file(sfx)
	if not _loops.has(file) or _loop_tweens.has(file):
		return   # not running, or already fading out
	_fade_loop(file, _loops[file], SILENT_DB, fade, true)


func is_loop_playing(sfx: StringName) -> bool:
	return _loops.has(sound_file(sfx)) and not _loop_tweens.has(sound_file(sfx))


## Pauses or resumes every running loop (the game is paused).
func pause_loops(paused: bool) -> void:
	for file in _loops:
		(_loops[file] as AudioStreamPlayer).stream_paused = paused


func _fade_loop(file: StringName, player: AudioStreamPlayer, to_db: float, fade: float, free_after: bool) -> void:
	var tween := create_tween()
	tween.tween_property(player, "volume_db", to_db, maxf(fade, 0.01))
	if free_after:
		_loop_tweens[file] = tween
		tween.tween_callback(func() -> void:
			_loops.erase(file)
			_loop_tweens.erase(file)
			player.queue_free())


func _kill_loop_tween(file: StringName) -> void:
	if _loop_tweens.has(file):
		(_loop_tweens[file] as Tween).kill()
		_loop_tweens.erase(file)


func _set_loop(stream: AudioStream, on: bool) -> void:
	if stream != null and "loop" in stream:
		stream.set("loop", on)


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
