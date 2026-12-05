class_name LevelLoader
extends RefCounted
## Builds a SimState from levels/<id>.txt (+ optional levels/<id>.json), format of contract 7.5,
## extended to any W×H as long as every row has the same length.
## Errors name the file, line and column, e.g. "res://levels/room1.txt:4:7: unknown character 'Q'".

const LEVELS_DIR := "res://levels"


class Result:
	extends RefCounted
	var state: SimState = null
	var error: String = ""

	func ok() -> bool:
		return error.is_empty()

	static func fail(message: String) -> Result:
		var r := Result.new()
		r.error = message
		return r


## Loads levels/<id>.txt and, if present, levels/<id>.json from `dir`.
static func load_level(id: String, dir: String = LEVELS_DIR) -> Result:
	var txt_path := dir.path_join(id + ".txt")
	if not FileAccess.file_exists(txt_path):
		return Result.fail("%s: level file not found" % txt_path)
	var txt := FileAccess.get_file_as_string(txt_path)
	var json_path := dir.path_join(id + ".json")
	var json_text := ""
	if FileAccess.file_exists(json_path):
		json_text = FileAccess.get_file_as_string(json_path)
	return parse(id, txt, json_text, txt_path, json_path)


## Parses level text and optional JSON text. `txt_source` / `json_source` only label error messages.
static func parse(id: String, txt: String, json_text: String = "", txt_source: String = "", json_source: String = "") -> Result:
	if txt_source.is_empty():
		txt_source = id + ".txt"
	if json_source.is_empty():
		json_source = id + ".json"

	var rows := _split_rows(txt)
	if rows.is_empty():
		return Result.fail("%s: level is empty" % txt_source)

	# Pass 1: shape and characters.
	var width := rows[0].length()
	var hero_count := 0
	for y in rows.size():
		var row := rows[y]
		if row.length() != width:
			return Result.fail("%s:%d: row has %d characters, expected %d (same as line 1)" % [txt_source, y + 1, row.length(), width])
		for x in width:
			var ch := row[x]
			if not SimTypes.VALID_CHARS.contains(ch):
				return Result.fail("%s:%d:%d: unknown character '%s'" % [txt_source, y + 1, x + 1, ch])
			if ch == SimTypes.CHAR_HERO:
				hero_count += 1
				if hero_count > 1:
					return Result.fail("%s:%d:%d: second hero start 'P' (only one allowed)" % [txt_source, y + 1, x + 1])
	if hero_count == 0:
		return Result.fail("%s: no hero start 'P'" % txt_source)

	# Pass 2: build the state (row-major, so object ids are deterministic).
	var state := SimState.new()
	state.room_id = id
	state.setup(width, rows.size())
	var message_walls: Array[Vector2i] = []
	for y in state.height:
		for x in width:
			var cell := Vector2i(x, y)
			match rows[y][x]:
				SimTypes.CHAR_WALL:
					state.set_terrain(cell, SimTypes.Terrain.WALL)
				SimTypes.CHAR_MESSAGE:
					state.set_terrain(cell, SimTypes.Terrain.MESSAGE)
					message_walls.append(cell)
				SimTypes.CHAR_DIRT:
					state.set_terrain(cell, SimTypes.Terrain.DIRT)
				SimTypes.CHAR_BOULDER:
					state.add_object(SimTypes.Kind.BOULDER, cell)
				SimTypes.CHAR_DIAMOND:
					# Fragment shapes go round in reading order (guide: fragment i uses shape i % 10).
					var fragment := state.add_object(SimTypes.Kind.DIAMOND, cell)
					fragment.data["shape"] = state.diamonds_total % SimTypes.FRAGMENT_SHAPES
					state.diamonds_total += 1
				SimTypes.CHAR_SNAKE:
					state.add_object(SimTypes.Kind.SNAKE, cell).dir = SimTypes.SNAKE_START_DIR
				SimTypes.CHAR_BIG_DIAMOND:
					state.add_object(SimTypes.Kind.BIG_DIAMOND, cell)
				SimTypes.CHAR_SECRET:
					state.set_terrain(cell, SimTypes.Terrain.SECRET)
				SimTypes.CHAR_CHEST_GOLD:
					state.add_object(SimTypes.Kind.CHEST_GOLD, cell)
					state.diamonds_total += SimTypes.GOLD_CHEST_DIAMONDS
				SimTypes.CHAR_CHEST_BLUE:
					state.add_object(SimTypes.Kind.CHEST_BLUE, cell)
					state.key_required = true
				SimTypes.CHAR_HIDDEN_CHEST:
					state.add_object(SimTypes.Kind.CHEST_GOLD, cell).data["hidden"] = true
					state.diamonds_total += SimTypes.GOLD_CHEST_DIAMONDS
				SimTypes.CHAR_FRIEND:
					state.friend.state = SimFriend.State.TRAPPED
					state.friend.cell = cell
				SimTypes.CHAR_CRACK:
					state.set_terrain(cell, SimTypes.Terrain.CRACK)
				SimTypes.CHAR_DOOR:
					state.set_terrain(cell, SimTypes.Terrain.DOOR)
				SimTypes.CHAR_HERO:
					state.hero.cell = cell
				SimTypes.CHAR_ROT_CW:
					state.set_floor(cell, SimTypes.Floor.ROT_CW)
				SimTypes.CHAR_ROT_CCW:
					state.set_floor(cell, SimTypes.Floor.ROT_CCW)
				SimTypes.CHAR_EXIT:
					state.set_floor(cell, SimTypes.Floor.EXIT)
				SimTypes.CHAR_THIN_ICE:
					state.set_terrain(cell, SimTypes.Terrain.THIN_ICE)
				SimTypes.CHAR_ESCAPE_ICE:
					state.set_terrain(cell, SimTypes.Terrain.ESCAPE_ICE)
				SimTypes.CHAR_FROZEN:
					state.set_terrain(cell, SimTypes.Terrain.FROZEN)
					state.frozen_cell = cell
				SimTypes.CHAR_ICICLE:
					state.add_object(SimTypes.Kind.ICICLE, cell, 0)  # hangs: not in the grid
				SimTypes.CHAR_BAT:
					state.add_object(SimTypes.Kind.BAT, cell).dir = SimTypes.BAT_START_DIR
				SimTypes.CHAR_ICE:
					# Cells already taken belong to a block that starts above or to the left.
					if state.object_id_at(cell) == -1:
						if not _is_free_ice_block(rows, state, cell):
							return Result.fail("%s:%d:%d: ice 'I' must form an exact 2x2 block starting at its top-left cell" % [txt_source, y + 1, x + 1])
						state.add_object(SimTypes.Kind.ICE, cell, SimTypes.ICE_SIZE)

	mark_hidden_rooms(state)

	if not json_text.strip_edges().is_empty():
		var json_error := _apply_json(state, json_text, json_source)
		if not json_error.is_empty():
			return Result.fail(json_error)
	for cell in message_walls:
		if state.messages[state.index(cell)].is_empty():
			return Result.fail("%s:%d:%d: message wall 'N' has no entry in %s messages" % [txt_source, cell.y + 1, cell.x + 1, json_source])
	state.exit_open = state.exit_ready()  # nothing to collect: the exit starts open

	var result := Result.new()
	result.state = state
	return result


## Marks secret rooms: open cells next to a secret wall that the hero cannot reach from the start
## without going through a secret wall (objects and vines count as passable here). The renderer
## draws them as rock until HeroRules.reveal_secret() uncovers them.
static func mark_hidden_rooms(state: SimState) -> void:
	var reachable := _flood(state, [state.hero.cell], PackedByteArray())
	for i in state.terrain.size():
		if state.terrain[i] != SimTypes.Terrain.SECRET:
			continue
		var seeds: Array[Vector2i] = []
		for d in SimTypes.DIRS:
			var n := state.cell_at(i) + d
			if _passable(state, n) and reachable[state.index(n)] == 0 and state.hidden[state.index(n)] == 0:
				seeds.append(n)
		if seeds.is_empty():
			continue
		var room := _flood(state, seeds, reachable)
		for j in room.size():
			if room[j] != 0:
				state.hidden[j] = 1


static func _passable(state: SimState, cell: Vector2i) -> bool:
	if not state.in_bounds(cell):
		return false
	var terrain := state.get_terrain(cell)
	return terrain == SimTypes.Terrain.NONE or terrain == SimTypes.Terrain.DIRT or terrain == SimTypes.Terrain.MESSAGE \
		or terrain == SimTypes.Terrain.THIN_ICE or terrain == SimTypes.Terrain.ESCAPE_ICE


## Cells reachable from `seeds` over passable cells, never entering cells set in `blocked`.
static func _flood(state: SimState, seeds: Array[Vector2i], blocked: PackedByteArray) -> PackedByteArray:
	var seen := PackedByteArray()
	seen.resize(state.terrain.size())
	seen.fill(0)
	var queue: Array[Vector2i] = []
	for s in seeds:
		if _passable(state, s):
			seen[state.index(s)] = 1
			queue.append(s)
	while not queue.is_empty():
		var c: Vector2i = queue.pop_back()
		for d in SimTypes.DIRS:
			var n := c + d
			if not _passable(state, n) or seen[state.index(n)] != 0:
				continue
			if not blocked.is_empty() and blocked[state.index(n)] != 0:
				continue
			seen[state.index(n)] = 1
			queue.append(n)
	return seen


## Splits text into rows; accepts \n and \r\n and ignores trailing empty lines only.
static func _split_rows(txt: String) -> PackedStringArray:
	var rows := txt.replace("\r", "").split("\n")
	while not rows.is_empty() and rows[rows.size() - 1].strip_edges().is_empty():
		rows.remove_at(rows.size() - 1)
	return rows


static func _is_free_ice_block(rows: PackedStringArray, state: SimState, top_left: Vector2i) -> bool:
	for dy in SimTypes.ICE_SIZE:
		for dx in SimTypes.ICE_SIZE:
			var c := top_left + Vector2i(dx, dy)
			if not state.in_bounds(c) or rows[c.y][c.x] != SimTypes.CHAR_ICE or state.object_id_at(c) != -1:
				return false
	return true


## Reads theme, messages and chambers into the state. Returns "" or an error message.
static func _apply_json(state: SimState, json_text: String, source: String) -> String:
	var json := JSON.new()
	if json.parse(json_text) != OK:
		return "%s:%d: invalid JSON: %s" % [source, json.get_error_line(), json.get_error_message()]
	if not (json.data is Dictionary):
		return "%s: top level must be an object" % source
	var data: Dictionary = json.data

	if data.has("theme"):
		var theme: Variant = data["theme"]
		if not (theme is String) or not SimTypes.THEMES.has(theme):
			return "%s: theme must be one of %s, got %s" % [source, SimTypes.THEMES, str(theme)]
		state.theme = theme

	if data.has("messages"):
		if not (data["messages"] is Array):
			return "%s: messages must be an array" % source
		var messages: Array = data["messages"]
		for i in messages.size():
			var where := "%s: messages[%d]" % [source, i]
			var entry: Variant = messages[i]
			if not (entry is Dictionary):
				return "%s: must be an object" % where
			var cell_or_error: Variant = _read_cell(entry, where)
			if cell_or_error is String:
				return cell_or_error
			var cell: Vector2i = cell_or_error
			var id: Variant = (entry as Dictionary).get("id")
			if not (id is String) or (id as String).is_empty():
				return "%s: id must be a non-empty string" % where
			if not state.in_bounds(cell):
				return "%s: cell %s is outside the level" % [where, cell]
			var t := state.get_terrain(cell)
			if t != SimTypes.Terrain.WALL and t != SimTypes.Terrain.MESSAGE:
				return "%s: cell %s is not a wall '#' or a message block 'N'" % [where, cell]
			var style: Variant = (entry as Dictionary).get("style", "paper")
			if not SimTypes.MESSAGE_STYLES.has(style):
				return "%s: style must be one of %s" % [where, SimTypes.MESSAGE_STYLES]
			state.messages[state.index(cell)] = id
			state.message_styles[id] = style

	if data.has("chambers"):
		if not (data["chambers"] is Array):
			return "%s: chambers must be an array" % source
		var chambers: Array = data["chambers"]
		var level_rect := Rect2i(0, 0, state.width, state.height)
		for i in chambers.size():
			var where := "%s: chambers[%d]" % [source, i]
			var entry: Variant = chambers[i]
			if not (entry is Dictionary):
				return "%s: must be an object" % where
			var cell_or_error: Variant = _read_cell(entry, where)
			if cell_or_error is String:
				return cell_or_error
			var size: Variant = (entry as Dictionary).get("size")
			if not _is_whole_number(size) or int(size) < 2:
				return "%s: size must be a whole number >= 2" % where
			var origin: Vector2i = cell_or_error
			var rect := Rect2i(origin, Vector2i(int(size), int(size)))
			if not level_rect.encloses(rect):
				return "%s: chamber %s does not fit inside the %dx%d level" % [where, rect, state.width, state.height]
			for other in state.chambers:
				if other.intersects(rect):
					return "%s: chamber %s overlaps chamber %s" % [where, rect, other]
			state.chambers.append(rect)
			if (entry as Dictionary).has("plate"):
				# A rotation plate outside the chamber turns it; the hero stays outside.
				var plate_or_error: Variant = _read_cell((entry as Dictionary)["plate"], where + ".plate")
				if plate_or_error is String:
					return plate_or_error
				var plate: Vector2i = plate_or_error
				var plate_floor := state.get_floor(plate) if state.in_bounds(plate) else SimTypes.Floor.NONE
				if plate_floor != SimTypes.Floor.ROT_CW and plate_floor != SimTypes.Floor.ROT_CCW:
					return "%s: plate %s is not an R or L cell" % [where, plate]
				if rect.has_point(plate):
					return "%s: plate %s must lie outside its chamber" % [where, plate]
				state.plates[plate] = state.chambers.size() - 1
		# A multi-cell object (ice) must turn as a whole: fully inside a chamber or fully outside.
		for obj: SimObject in state.objects.values():
			if obj.footprint == 1:
				continue
			var area := Rect2i(obj.cell, Vector2i(obj.footprint, obj.footprint))
			for rect in state.chambers:
				if rect.intersects(area) and not rect.encloses(area):
					return "%s: the %s at %s crosses the edge of chamber %s" % [source, SimTypes.Kind.keys()[obj.kind], obj.cell, rect]
	if data.has("snake_dir"):
		# Which way hostile snakes start (guide room 1: "right"); default left.
		var d: Variant = data["snake_dir"]
		if d != "left" and d != "right":
			return "%s: snake_dir must be \"left\" or \"right\"" % source
		for obj: SimObject in state.objects.values():
			if obj.kind == SimTypes.Kind.SNAKE:
				obj.dir = Vector2i.RIGHT if d == "right" else Vector2i.LEFT

	if data.has("fragments_needed"):
		var needed: Variant = data["fragments_needed"]
		if not _is_whole_number(needed) or int(needed) < 1 or int(needed) > state.diamonds_total:
			return "%s: fragments_needed must be 1..%d (fragments in the room)" % [source, state.diamonds_total]
		state.fragments_needed = int(needed)

	if data.has("water"):
		var water: Variant = data["water"]
		if not (water is Dictionary):
			return "%s: water must be an object" % source
		var origin_or_error: Variant = _read_cell(water, source + ": water")
		if origin_or_error is String:
			return origin_or_error
		var w: Variant = (water as Dictionary).get("w")
		var h: Variant = (water as Dictionary).get("h")
		if not _is_whole_number(w) or not _is_whole_number(h) or int(w) < 1 or int(h) < 1:
			return "%s: water w and h must be whole numbers >= 1" % source
		state.water_zone = Rect2i(origin_or_error, Vector2i(int(w), int(h)))
		if not Rect2i(0, 0, state.width, state.height).encloses(state.water_zone):
			return "%s: water zone %s is outside the level" % [source, state.water_zone]
		state.water_row = state.water_zone.end.y
		state.water_ticks = int((water as Dictionary).get("ticks", state.water_ticks))

	if data.has("checkpoints"):
		var checkpoint_error := _read_checkpoints(state, data["checkpoints"], source + ": checkpoints")
		if not checkpoint_error.is_empty():
			return checkpoint_error

	if data.has("heart_chests"):
		var heart_error := _read_heart_chests(state, data["heart_chests"], source + ": heart_chests")
		if not heart_error.is_empty():
			return heart_error

	if data.has("escape"):
		var escape_error := _read_ice_escape(state, data["escape"], source + ": escape")
		if not escape_error.is_empty():
			return escape_error

	if data.has("friend"):
		var error := _read_friend(state, data["friend"], source + ": friend")
		if not error.is_empty():
			return error
	return ""


## Room 2: { "start": {x, y}, "ticks": 8, "chamber": {x, y, w, h} }. The path is every escape-ice
## cell 'Z', followed cell by cell from "start"; it must be one line without branches.
## "checkpoints": [{ "x", "y" }, ...]: each on open floor (no wall, vines, ice, object or special floor).
static func _read_checkpoints(state: SimState, list: Variant, where: String) -> String:
	if not (list is Array):
		return "%s: must be a list" % where
	for i in (list as Array).size():
		if not (list[i] is Dictionary):
			return "%s[%d]: must be { x, y }" % [where, i]
		var cell_or_error: Variant = _read_cell(list[i], "%s[%d]" % [where, i])
		if cell_or_error is String:
			return cell_or_error
		var cell: Vector2i = cell_or_error
		if not state.in_bounds(cell):
			return "%s[%d]: %s is outside the level" % [where, i, cell]
		if state.get_terrain(cell) != SimTypes.Terrain.NONE or state.get_floor(cell) != SimTypes.Floor.NONE \
				or state.object_at(cell) != null:
			return "%s[%d]: %s is not open floor" % [where, i, cell]
		if state.checkpoints.has(cell):
			return "%s[%d]: %s twice" % [where, i, cell]
		state.checkpoints.append(cell)
	return ""


## "heart_chests": [{ "x", "y" }, ...]: a gold chest with a heart instead of fragments (it gives a
## life back, HeroRules.open_chest). Each on open floor, not on a checkpoint; not in the fragment total.
static func _read_heart_chests(state: SimState, list: Variant, where: String) -> String:
	if not (list is Array):
		return "%s: must be a list" % where
	for i in (list as Array).size():
		if not (list[i] is Dictionary):
			return "%s[%d]: must be { x, y }" % [where, i]
		var cell_or_error: Variant = _read_cell(list[i], "%s[%d]" % [where, i])
		if cell_or_error is String:
			return cell_or_error
		var cell: Vector2i = cell_or_error
		if not state.in_bounds(cell):
			return "%s[%d]: %s is outside the level" % [where, i, cell]
		if state.get_terrain(cell) != SimTypes.Terrain.NONE or state.get_floor(cell) != SimTypes.Floor.NONE \
				or state.object_at(cell) != null or state.checkpoints.has(cell):
			return "%s[%d]: %s is not open floor" % [where, i, cell]
		state.add_object(SimTypes.Kind.CHEST_GOLD, cell).data["heart"] = true
	return ""


static func _read_ice_escape(state: SimState, escape: Variant, where: String) -> String:
	if not (escape is Dictionary):
		return "%s: must be an object" % where
	var start_or_error: Variant = _read_cell((escape as Dictionary).get("start", {}), where + ".start")
	if start_or_error is String:
		return start_or_error
	var start: Vector2i = start_or_error
	if not state.in_bounds(start) or state.get_terrain(start) != SimTypes.Terrain.ESCAPE_ICE:
		return "%s.start: %s is not an escape-ice cell 'Z'" % [where, start]
	var room: Variant = (escape as Dictionary).get("chamber")
	if not (room is Dictionary):
		return "%s.chamber: must be {x, y, w, h}" % where
	var origin_or_error: Variant = _read_cell(room, where + ".chamber")
	if origin_or_error is String:
		return origin_or_error
	var w: Variant = (room as Dictionary).get("w")
	var h: Variant = (room as Dictionary).get("h")
	if not _is_whole_number(w) or not _is_whole_number(h) or int(w) < 1 or int(h) < 1:
		return "%s.chamber: w and h must be whole numbers >= 1" % where
	state.ice_chamber = Rect2i(origin_or_error, Vector2i(int(w), int(h)))
	state.ice_ticks = int((escape as Dictionary).get("ticks", state.ice_ticks))
	var path: Array[Vector2i] = [start]
	while true:
		var next: Array[Vector2i] = []
		for d in SimTypes.DIRS:
			var n := path[-1] + d
			if state.in_bounds(n) and state.get_terrain(n) == SimTypes.Terrain.ESCAPE_ICE and not path.has(n):
				next.append(n)
		if next.is_empty():
			break
		if next.size() > 1:
			return "%s: the escape path branches at %s" % [where, path[-1]]
		path.append(next[0])
	var total := 0
	for t in state.terrain:
		if t == SimTypes.Terrain.ESCAPE_ICE:
			total += 1
	if total != path.size():
		return "%s: %d escape-ice cells, but only %d are on one path from the start" % [where, total, path.size()]
	state.ice_path = path
	return ""


static func _read_friend(state: SimState, friend: Variant, where: String) -> String:
	if not (friend is Dictionary):
		return "%s: must be an object" % where
	if not state.friend.is_active():
		return "%s: the level has no friend snake 'F'" % where
	var cells := {}
	for key: String in ["crack", "door", "inside", "trigger", "reveal"]:
		var c: Variant = _read_cell((friend as Dictionary).get(key, {}), "%s.%s" % [where, key])
		if c is String:
			return c
		if not state.in_bounds(c):
			return "%s.%s: %s is outside the level" % [where, key, c]
		cells[key] = c
	if state.get_terrain(cells["crack"]) != SimTypes.Terrain.CRACK:
		return "%s.crack: %s is not a crack 'K'" % [where, cells["crack"]]
	if state.get_terrain(cells["door"]) != SimTypes.Terrain.DOOR:
		return "%s.door: %s is not a door 'Q'" % [where, cells["door"]]
	state.friend_crack = cells["crack"]
	state.friend_door = cells["door"]
	state.friend_inside = cells["inside"]
	state.friend_trigger = cells["trigger"]
	state.friend_reveal = cells["reveal"]
	var path: Variant = (friend as Dictionary).get("path")
	if not (path is Array) or (path as Array).is_empty():
		return "%s.path: must be a non-empty array of [x, y]" % where
	for i in (path as Array).size():
		var p: Variant = path[i]
		if not (p is Array) or (p as Array).size() != 2 or not _is_whole_number(p[0]) or not _is_whole_number(p[1]):
			return "%s.path[%d]: must be [x, y]" % [where, i]
		var c := Vector2i(int(p[0]), int(p[1]))
		if i > 0:
			var step: Vector2i = (c - state.friend_path[i - 1]).abs()
			if step.x + step.y != 1:
				return "%s.path[%d]: %s is not next to the cell before it" % [where, i, c]
		state.friend_path.append(c)
	return ""


## Returns Vector2i(x, y) from an {"x":…, "y":…} object, or an error String.
static func _read_cell(entry: Dictionary, where: String) -> Variant:
	var x: Variant = entry.get("x")
	var y: Variant = entry.get("y")
	if not _is_whole_number(x) or not _is_whole_number(y):
		return "%s: x and y must be whole numbers" % where
	return Vector2i(int(x), int(y))


static func _is_whole_number(v: Variant) -> bool:
	if v is int:
		return true
	return v is float and is_equal_approx(v, roundf(v))
