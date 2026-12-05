extends SceneTree
## Dev tool (not a test): renders a room to a PNG to look at the art. Not headless.
##   godot --path . -s tests/tools/level_shot.gd -- room3 out.png [cell_x cell_y zoom]
var _level: Node
var _frames := 0
var _args: PackedStringArray

func _init() -> void:
	_args = OS.get_cmdline_user_args()
	root.size = Vector2i(1728, 1392)

func _process(_d: float) -> bool:
	_frames += 1
	if _frames == 1:
		var flags: Dictionary = root.get_node("SaveData").progress.get("flags", {})
		flags["old_hero_thawed"] = true   # in memory only: shows the old hero
		root.get_node("SaveData").progress["flags"] = flags
		_level = load("res://scenes/level/level.tscn").instantiate()
		_level.set("play_intro", false)
		root.add_child(_level)
		_level.call("load_room", _args[0])
	if _frames == 4:
		var cam := Camera2D.new()
		_level.add_child(cam)
		var world: Node = _level.call("get_room_container")
		var size: Vector2 = world.call("level_size")
		var top: float = world.call("level_top")
		var tile: float = 48.0
		if _args.size() >= 5:
			cam.position = Vector2(float(_args[2]), float(_args[3])) * tile
			cam.zoom = Vector2.ONE * float(_args[4])
		else:
			cam.position = Vector2(size.x * 0.5, (size.y - top) * 0.5)
			var view := root.get_visible_rect().size
			cam.zoom = Vector2.ONE * minf(view.x / size.x, view.y / (size.y + top))
		cam.make_current()
	if _frames == 10:
		root.get_texture().get_image().save_png(_args[1])
		return true
	return false
