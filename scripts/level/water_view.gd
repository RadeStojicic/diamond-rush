class_name WaterView
extends Node2D
## Draws the rising water of the escape (SimState.water_*): a tiled, animated body clipped to the
## zone, a wavy surface strip, rising bubbles and leaks pouring from the bottom walls.
## Sits under the terrain layer, so walls cover it and it fills only the open cells of the zone;
## the leaks pour out of the walls and are drawn above them (z_index 1).

## Surface strip: 24 source px, drawn half size, its middle on the water line.
const SURFACE_RISE := 6.0
## The drawn surface follows water_row at this speed (one row in 0.3 s).
const RISE_SPEED := Consts.TILE / 0.3
const BUBBLE_EVERY := 0.22
const LEAK_FPS := 10.0

var _art: ThemeArt = null
var _zone := Rect2i()
var _clip: Control = null
var _body: TextureRect = null
var _surface: TextureRect = null
var _leaks: Array[Sprite2D] = []
var _y := 0.0
var _bubble_time := 0.0
var _last_msec := 0


func setup(art: ThemeArt, state: SimState) -> void:
	for child in get_children():
		child.queue_free()
	_leaks.clear()
	_art = art
	_zone = state.water_zone
	_clip = null
	visible = false
	if not _zone.has_area() or art.water_body.is_empty():
		return
	var t := float(Consts.TILE)
	_clip = Control.new()
	_clip.clip_contents = true
	_clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_clip.position = Vector2(_zone.position) * t - Vector2(0, SURFACE_RISE)
	_clip.size = Vector2(_zone.size) * t + Vector2(0, SURFACE_RISE)
	add_child(_clip)
	_body = TextureRect.new()
	_body.stretch_mode = TextureRect.STRETCH_TILE
	_body.texture = art.water_body[0]
	_body.scale = Vector2.ONE * ThemeArt.ART_SCALE
	_body.size = Vector2(_zone.size) * t / ThemeArt.ART_SCALE
	_body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_clip.add_child(_body)
	_surface = TextureRect.new()
	_surface.stretch_mode = TextureRect.STRETCH_TILE
	_surface.texture = art.water_surface[0] if not art.water_surface.is_empty() else null
	_surface.scale = Vector2.ONE * ThemeArt.ART_SCALE
	_surface.size = Vector2(_zone.size.x * t / ThemeArt.ART_SCALE, 24)
	_surface.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_clip.add_child(_surface)
	_y = _zone.end.y * t
	_last_msec = Time.get_ticks_msec()


## Water pours from the bottom walls of the zone once the escape starts.
func start_leaks(state: SimState) -> void:
	if _clip == null or _art.water_leak.is_empty() or not _leaks.is_empty():
		return
	var row := _zone.end.y - 1
	var spots: Array[Vector2i] = []
	for x in range(_zone.position.x, _zone.end.x):
		var c := Vector2i(x, row)
		if state.get_terrain(c) == SimTypes.Terrain.WALL and state.in_bounds(c + Vector2i.UP) \
				and state.get_terrain(c + Vector2i.UP) != SimTypes.Terrain.WALL:
			spots.append(c)
	for i in mini(spots.size(), 3):
		var c := spots[i * spots.size() / mini(spots.size(), 3)]
		var leak := Sprite2D.new()
		leak.texture = _art.water_leak[0]
		leak.scale = Vector2.ONE * ThemeArt.ART_SCALE
		leak.z_index = 1  # out of the wall, over the terrain
		leak.position = (Vector2(c) + Vector2(0.5, 0.5)) * Consts.TILE
		add_child(leak)
		_leaks.append(leak)


## One-off splash on the surface (the hero drowned, something fell in).
func splash(cell: Vector2i) -> void:
	if _art == null or _art.water_splash.is_empty():
		return
	var sprite := Sprite2D.new()
	sprite.scale = Vector2.ONE * ThemeArt.ART_SCALE
	sprite.position = Vector2((cell.x + 0.5) * Consts.TILE, _y - 6.0)
	sprite.texture = _art.water_splash[0]
	add_child(sprite)
	var tween := sprite.create_tween()
	for i in range(1, _art.water_splash.size()):
		tween.tween_interval(1.0 / 12.0)
		tween.tween_callback(func() -> void: sprite.texture = _art.water_splash[i])
	tween.tween_interval(1.0 / 12.0)
	tween.tween_callback(sprite.queue_free)


func sync(state: SimState) -> void:
	if _clip == null:
		return
	var now := Time.get_ticks_msec()
	var delta := minf((now - _last_msec) / 1000.0, 0.1)
	_last_msec = now
	var t := now / 1000.0
	var target := float(state.water_row * Consts.TILE)
	if absf(target - _y) > Consts.TILE * 1.5:
		_y = target  # undo, rewind, restart: no slow drain
	else:
		_y = move_toward(_y, target, RISE_SPEED * delta)
	var wet := _y < _zone.end.y * Consts.TILE - 0.5
	visible = wet
	if not wet:
		for leak in _leaks:
			leak.queue_free()
		_leaks.clear()
		return
	var top := _y - _clip.position.y
	_body.position.y = top
	_surface.position.y = top - SURFACE_RISE * 2.0
	_body.texture = ThemeArt.anim_frame(_art.water_body, t, ThemeArt.WATER_BODY_FPS)
	if not _art.water_surface.is_empty():
		_surface.texture = ThemeArt.anim_frame(_art.water_surface, t, ThemeArt.WATER_SURFACE_FPS)
	var still := state.water_row <= _zone.position.y
	for leak in _leaks:
		leak.texture = ThemeArt.anim_frame(_art.water_leak, t, LEAK_FPS)
		leak.visible = not still
	_bubble_time -= delta
	if _bubble_time <= 0.0 and not _art.water_bubble.is_empty():
		_bubble_time = BUBBLE_EVERY
		_spawn_bubble()


func _spawn_bubble() -> void:
	var t := float(Consts.TILE)
	var depth := (_zone.end.y * t) - _y
	if depth < t * 0.5:
		return
	var bubble := Sprite2D.new()
	bubble.texture = _art.water_bubble[randi() % _art.water_bubble.size()]
	bubble.scale = Vector2.ONE * ThemeArt.ART_SCALE * randf_range(0.6, 1.0)
	bubble.position = Vector2(randf_range(_zone.position.x * t + 8, _zone.end.x * t - 8), _y + randf_range(16, minf(depth, t * 2.0)))
	bubble.modulate.a = 0.0
	add_child(bubble)
	var rise := randf_range(15.0, 20.0)
	var tween := bubble.create_tween().set_parallel()
	tween.tween_property(bubble, "position:y", bubble.position.y - rise, 0.9)
	tween.tween_property(bubble, "modulate:a", 0.9, 0.25)
	tween.chain().tween_property(bubble, "modulate:a", 0.0, 0.2)
	tween.chain().tween_callback(bubble.queue_free)
