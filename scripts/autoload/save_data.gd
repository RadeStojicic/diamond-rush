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
