extends Node
## Player save file (user://save.json). Owner: Developer B.
## Owned skins are a local cache only: the backend (/api/entitlements) is the source of truth.

## Login (username + email, no password: a demo account). Every username is its own account on
## the backend (bought skins belong to it); a guest plays with the device id and cannot buy.
signal account_changed

const DEFAULT_PATH := "user://save.json"
const FREE_SKINS: Array[String] = ["default"]
const USERNAME_RE := "^[A-Za-z0-9_]{3,20}$"
const EMAIL_RE := "^[^\\s@]+@[^\\s@]+\\.[^\\s@]+$"

var save_path: String = DEFAULT_PATH
## The id the backend knows this player by: the account of the logged-in username, else guest_id.
var player_id: String = ""
## This device's guest id (made on the first run).
var guest_id: String = ""
## Logged-in username; empty = guest.
var username: String = ""
var owned_skins: Array[String] = FREE_SKINS.duplicate()
var selected_skin: String = "default"
var language: String = "sr"
var email: String = ""
var player_name: String = ""
## The run in progress, {room, fragments, has_key_diamond, lives, room_state}; empty = no
## saved game (CONTINUE is disabled). Written when a room starts and when it is completed.
var progress: Dictionary = {}
## The ending the player got last ("overwrite" / "restore"; "" = not finished yet). Kept by NEW GAME.
var last_ending: String = ""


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
	guest_id = str(data.get("player_id", ""))
	username = str(data.get("username", ""))
	owned_skins = _to_skin_list(data.get("owned_skins", []))
	selected_skin = str(data.get("selected_skin", "default"))
	language = str(data.get("language", "sr"))
	email = str(data.get("email", ""))
	player_name = str(data.get("player_name", ""))
	last_ending = str(data.get("last_ending", ""))
	var p: Variant = data.get("progress", {})
	progress = p if p is Dictionary and str((p as Dictionary).get("room", "")) != "" else {}
	if not owned_skins.has(selected_skin):
		selected_skin = "default"
	if not is_valid_username(username):
		username = ""
	var fresh := guest_id.is_empty()
	if fresh:
		guest_id = Crypto.new().generate_random_bytes(16).hex_encode()
	player_id = account_id(username) if is_logged_in() else guest_id
	if fresh:
		save()


func save() -> void:
	var file := FileAccess.open(save_path, FileAccess.WRITE)
	if file == null:
		push_error("SaveData: cannot write %s (%s)" % [save_path, error_string(FileAccess.get_open_error())])
		return
	file.store_string(JSON.stringify({
		"player_id": guest_id,
		"username": username,
		"owned_skins": owned_skins,
		"selected_skin": selected_skin,
		"language": language,
		"email": email,
		"player_name": player_name,
		"progress": progress,
		"last_ending": last_ending,
	}, "\t"))


func is_logged_in() -> bool:
	return not username.is_empty()


## The backend id of a username's account (the same name in any case is the same account).
static func account_id(name: String) -> String:
	return "user-" + name.to_lower()


static func is_valid_username(name: String) -> bool:
	return RegEx.create_from_string(USERNAME_RE).search(name) != null


static func is_valid_email(address: String) -> bool:
	return RegEx.create_from_string(EMAIL_RE).search(address) != null


## Logs in (no password). The owned skins start from the free ones until the backend answers
## (ShopService.refresh_entitlements), so the guest's skins never show up in the account.
func login(name: String, address: String) -> bool:
	name = name.strip_edges()
	address = address.strip_edges()
	if not is_valid_username(name) or not is_valid_email(address):
		return false
	username = name
	email = address
	player_name = name
	_switch_player(account_id(name))
	return true


## Back to playing as a guest (the device id and its skins).
func logout() -> void:
	username = ""
	email = ""
	player_name = ""
	_switch_player(guest_id)


func _switch_player(id: String) -> void:
	player_id = id
	owned_skins = FREE_SKINS.duplicate()
	selected_skin = "default"
	save()
	account_changed.emit()


func set_last_ending(which: String) -> void:
	last_ending = which
	save()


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
