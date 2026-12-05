class_name GameSettings
extends RefCounted
## Player settings in user://settings.cfg (ConfigFile): music and sound volume (0-10) and
## fullscreen. Owner: Developer B. main_flow.gd calls load_and_apply() at start.

const PATH := "user://settings.cfg"
const MAX_VOLUME := 10

static var music := 8
static var sound := 8
static var fullscreen := true
static var path := PATH  # tests point this elsewhere


static func load_and_apply() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(path) == OK:
		music = clampi(int(cfg.get_value("audio", "music", music)), 0, MAX_VOLUME)
		sound = clampi(int(cfg.get_value("audio", "sound", sound)), 0, MAX_VOLUME)
		fullscreen = bool(cfg.get_value("display", "fullscreen", fullscreen))
		apply_fullscreen()
	else:
		fullscreen = is_fullscreen()
	apply_audio()


static func save() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("audio", "music", music)
	cfg.set_value("audio", "sound", sound)
	cfg.set_value("display", "fullscreen", fullscreen)
	cfg.save(path)


static func set_music(value: int) -> void:
	music = clampi(value, 0, MAX_VOLUME)
	apply_audio()
	save()


static func set_sound(value: int) -> void:
	sound = clampi(value, 0, MAX_VOLUME)
	apply_audio()
	save()


static func set_fullscreen(on: bool) -> void:
	fullscreen = on
	apply_fullscreen()
	save()


static func apply_audio() -> void:
	Audio.set_volumes(float(music) / MAX_VOLUME, float(sound) / MAX_VOLUME)


static func apply_fullscreen() -> void:
	if DisplayServer.get_name() == "headless" or is_fullscreen() == fullscreen:
		return
	Display.toggle_fullscreen()


static func is_fullscreen() -> bool:
	return DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
