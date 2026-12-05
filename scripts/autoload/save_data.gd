extends Node
## Player save file (user://save.json). Owner: Developer B.
## Owned skins are a local cache only: the backend (/api/entitlements) is the source of truth.

const DEFAULT_PATH := "user://save.json"
const FREE_SKINS: Array[String] = ["default"]

var save_path: String = DEFAULT_PATH
var player_id: String = ""
var owned_skins: Array[String] = FREE_SKINS.duplicate()
var selected_skin: String = "default"
var language: String = "sr"
var email: String = ""
var player_name: String = ""
## The run in progress, {room, fragments, has_key_diamond, lives, room_state}; empty = no
## saved game (CONTINUE is disabled). Written when a room starts and when it is completed.
var progress: Dictionary = {}


func _ready() -> void:
	load_save()


## Loads the save file; creates a new player id on first run.
func load_save() -> void:
	var data: Dictionary = {}
	if FileAccess.file_exists(save_path):
		var json := JSON.new()
		if json.parse(FileAccess.get_file_as_string(save_path)) == OK and json.data is Dictionary:
			data = json.data
		else:
			push_warning("SaveData: %s is corrupt, starting fresh" % save_path)
	player_id = str(data.get("player_id", ""))
	owned_skins = _to_skin_list(data.get("owned_skins", []))
	selected_skin = str(data.get("selected_skin", "default"))
	language = str(data.get("language", "sr"))
	email = str(data.get("email", ""))
	player_name = str(data.get("player_name", ""))
	var p: Variant = data.get("progress", {})
	progress = p if p is Dictionary and str((p as Dictionary).get("room", "")) != "" else {}
	if not owned_skins.has(selected_skin):
		selected_skin = "default"
	if player_id.is_empty():
		player_id = Crypto.new().generate_random_bytes(16).hex_encode()
		save()


func save() -> void:
	var file := FileAccess.open(save_path, FileAccess.WRITE)
	if file == null:
		push_error("SaveData: cannot write %s (%s)" % [save_path, error_string(FileAccess.get_open_error())])
		return
	file.store_string(JSON.stringify({
		"player_id": player_id,
		"owned_skins": owned_skins,
		"selected_skin": selected_skin,
		"language": language,
		"email": email,
		"player_name": player_name,
		"progress": progress,
	}, "\t"))


func has_skin(skin_id: String) -> bool:
	return owned_skins.has(skin_id)


## Adds skins (keeps existing ones). Used after a purchase.
func add_skins(skin_ids: Array) -> void:
	for id in skin_ids:
		var s := str(id)
		if not owned_skins.has(s):
			owned_skins.append(s)
	save()


## Replaces the owned list with what the server says (free skins are always kept).
func set_owned_skins(skin_ids: Array) -> void:
	owned_skins = _to_skin_list(skin_ids)
	if not owned_skins.has(selected_skin):
		selected_skin = "default"
	save()


func _to_skin_list(value: Variant) -> Array[String]:
	var result: Array[String] = FREE_SKINS.duplicate()
	if value is Array:
		for id in value:
			var s := str(id)
			if not result.has(s):
				result.append(s)
	return result


## True when there is a game to continue.
func has_progress() -> bool:
	return not progress.is_empty()


## Saves the run: the room to continue in and what the player has collected.
## `room_state` is reserved for a mid-room snapshot (unused: rooms restart from the start).
func save_progress(room: String, fragments: int = 0, has_key_diamond: bool = false, lives: int = 3) -> void:
	var flags: Dictionary = progress.get("flags", {})   # story flags stay for the whole run
	progress = {
		"flags": flags,
		"room": room,
		"fragments": fragments,
		"has_key_diamond": has_key_diamond,
		"lives": lives,
		"room_state": {},
	}
	save()


## A story flag of this run (e.g. "old_hero_thawed"); saved at once, cleared by NEW GAME.
func set_flag(flag: String, value: bool = true) -> void:
	var flags: Dictionary = progress.get("flags", {})
	flags[flag] = value
	progress["flags"] = flags
	save()


func get_flag(flag: String) -> bool:
	return bool(progress.get("flags", {}).get(flag, false))


## NEW GAME (and the end of the game): forget the run, keep skins and settings.
func clear_progress() -> void:
	progress = {}
	save()
