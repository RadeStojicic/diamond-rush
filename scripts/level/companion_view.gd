class_name CompanionView
extends Node2D
## Room 3's old hero (SimState.follower), who walks with the hero but takes no part in the rules:
## grey, one tile behind, idle / walk frames, flipped when he walks left, gliding to his cell at
## the hero's walking speed; when his tile is out of reach (a rewind, a door, the walls) he fades
## over (0.2 s).

const WALK_FPS := 8.0
const IDLE_FPS := 2.0
## Farther than this from his tile (in tiles) the old hero fades over instead of walking.
const JUMP_TILES := 1.6
## Standing figures (hero, old hero) are drawn this many px higher than the cell centre, so
## their feet stand inside the floor tile and not on its lower edge, where the wall below starts
## (that edge made them look as if they walked along the top of the wall).
const FIGURE_LIFT := 10.0
## The feet of a lifted figure, below the cell centre (the pictures' feet are 2 px above the cell edge).
const FEET_Y := Consts.TILE * 0.5 - 2.0 - FIGURE_LIFT
## Soft shadow on the floor under the feet: width (tiles), height (px), darkness.
const SHADOW_HEIGHT := 9.0
const SHADOW_ALPHA := 0.6
const OLD_SHADOW_WIDTH := 0.42

var _art: ThemeArt = null
var _old: Sprite2D
var _old_shadow: Sprite2D
static var _shadow_tex: Texture2D = null
var _old_target := Vector2.ZERO
var _jumping := false
var _walk_time := 0.0
var _last_msec := 0


func setup(art: ThemeArt, state: SimState) -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	_art = art
	_jumping = false
	_last_msec = Time.get_ticks_msec()
	_old_shadow = make_shadow(OLD_SHADOW_WIDTH)
	add_child(_old_shadow)
	_old = _sprite(art.old_hero_idle)
	_old.position = _center(state.follower)
	_old_target = _old.position
	sync(state)


func sync(state: SimState) -> void:
	if _art == null:
		return
	var now := Time.get_ticks_msec()
	var delta := minf((now - _last_msec) / 1000.0, 0.1)
	_last_msec = now
	var t := now / 1000.0
	var speed := Consts.TILE / (Consts.STEP_TICKS * Consts.TICK) * delta
	_sync_old(state, delta, speed, t)


## The old hero is shown (tests).
func old_hero_visible() -> bool:
	return _old != null and _old.visible


func _sync_old(state: SimState, delta: float, speed: float, t: float) -> void:
	_old.visible = state.follower.x >= 0 and not _art.old_hero_idle.is_empty()
	_old_shadow.visible = _old.visible
	if not _old.visible:
		return
	_old_shadow.position = _old.position + Vector2(0.0, FEET_Y)
	_old_shadow.modulate.a = _old.modulate.a
	var target := _center(state.follower)
	if target != _old_target:
		_old_target = target
		if _old.position.distance_to(target) > Consts.TILE * JUMP_TILES and not _jumping:
			_fade_to(target)
	var to := _old_target - _old.position
	if _jumping:
		return
	if to.length() > 0.5:
		_old.position += to.limit_length(speed)
		_walk_time += delta
		if absf(to.x) > 0.1:
			_old.flip_h = to.x < 0.0
		var walk := _art.old_hero_walk if not _art.old_hero_walk.is_empty() else _art.old_hero_idle
		_old.texture = walk[int(_walk_time * WALK_FPS) % walk.size()]
	else:
		_old.position = _old_target
		_walk_time = 0.0
		_old.texture = _art.old_hero_idle[int(t * IDLE_FPS) % _art.old_hero_idle.size()]
		var hero_x := (state.hero.cell.x + 0.5) * Consts.TILE
		if absf(hero_x - _old.position.x) > 1.0:
			_old.flip_h = hero_x < _old.position.x  # looks at the hero


func _fade_to(to: Vector2) -> void:
	_jumping = true
	var tw := create_tween()
	tw.tween_property(_old, "modulate:a", 0.0, 0.1)
	tw.tween_callback(func() -> void: _old.position = to)
	tw.tween_property(_old, "modulate:a", 1.0, 0.1)
	tw.tween_callback(func() -> void: _jumping = false)


func _sprite(frames: Array[Texture2D]) -> Sprite2D:
	var s := Sprite2D.new()
	s.texture = frames[0] if not frames.is_empty() else null
	s.scale = Vector2.ONE * ThemeArt.ART_SCALE
	s.offset = Vector2(0.0, -FIGURE_LIFT) / s.scale.y   # feet inside the floor tile
	s.visible = false
	add_child(s)
	return s


static func _center(cell: Vector2i) -> Vector2:
	return (Vector2(cell) + Vector2(0.5, 0.5)) * Consts.TILE


## A soft dark oval for the floor under a standing figure, `width_tiles` wide (the hero uses it too).
static func make_shadow(width_tiles: float) -> Sprite2D:
	if _shadow_tex == null:
		var g := Gradient.new()
		g.set_color(0, Color(0, 0, 0, 1))
		g.set_color(1, Color(0, 0, 0, 0))
		g.add_point(0.55, Color(0, 0, 0, 0.75))
		var tex := GradientTexture2D.new()
		tex.gradient = g
		tex.fill = GradientTexture2D.FILL_RADIAL
		tex.fill_from = Vector2(0.5, 0.5)
		tex.fill_to = Vector2(1.0, 0.5)
		tex.width = 64
		tex.height = 64
		_shadow_tex = tex
	var s := Sprite2D.new()
	s.texture = _shadow_tex
	s.scale = Vector2(width_tiles * Consts.TILE, SHADOW_HEIGHT) / 64.0
	s.self_modulate = Color(1, 1, 1, SHADOW_ALPHA)
	s.visible = false
	return s
