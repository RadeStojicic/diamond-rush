class_name CameraRig
extends Camera2D
## Follows a target point (the drawn hero) with a dead zone, never shows outside the level
## and centres levels that are smaller than the view. Positions are in Level-local pixels.
## One tile is always Consts.TILE level pixels; the camera zoom then enlarges the world on screen.

## Camera zoom. Room 1 Developer guide: about 27x15 tiles on 1280x720 = zoom 1 with 48 px tiles;
## 1.9 (about 14x8 tiles) after playtest: close to the hero (Sync 1 had 1.5, about 17x10 tiles).
@export var zoom_level := 1.9
## Part of the view (per axis) the target can move inside without the camera following.
@export var dead_zone := Vector2(0.2, 0.2)

## Point to follow, set by LevelController every frame.
var target := Vector2.ZERO
## Centre exactly on the target (debug fly mode) instead of using the dead zone.
var follow_exact := false
## Level size in pixels.
var level_size := Vector2.ZERO
## Pixels above row 0 that may be shown too (the temple facade), 0 = none.
var level_top := 0.0
## Continuous shake in screen pixels (water escape), on top of shake(); 0 = off.
var rumble := 0.0

var _center := Vector2.ZERO
var _shake_strength := 0.0
var _shake_time := 0.0
var _shake_duration := 0.0


func _ready() -> void:
	anchor_mode = Camera2D.ANCHOR_MODE_DRAG_CENTER
	position_smoothing_enabled = false
	zoom = Vector2.ONE * zoom_level


func _process(delta: float) -> void:
	var view := view_size()
	if follow_exact:
		_center = target
	else:
		_center = follow(_center, target, view, dead_zone)
	_center = clamp_center(_center, view, level_size, level_top)
	position = _center.round()
	_update_shake(delta)


## Jumps to the target without following (after load, restart, undo).
func snap_to_target() -> void:
	_center = clamp_center(target, view_size(), level_size, level_top)
	position = _center.round()


## Visible size in level pixels (1280×720 / zoom on 16:9; wider on ultrawide).
func view_size() -> Vector2:
	return get_viewport_rect().size / zoom


## The part of the level currently on screen.
func visible_rect() -> Rect2:
	var view := view_size()
	return Rect2(_center - view * 0.5, view)


## Short camera shake (e.g. a boulder landing). Strength in pixels.
func shake(strength: float, duration: float) -> void:
	_shake_strength = strength
	_shake_duration = duration
	_shake_time = duration


func _update_shake(delta: float) -> void:
	var amount := rumble / zoom.x
	if _shake_time > 0.0:
		_shake_time -= delta
		amount += _shake_strength * maxf(_shake_time, 0.0) / _shake_duration
	if amount <= 0.0:
		offset = Vector2.ZERO
		return
	offset = Vector2(randf_range(-amount, amount), randf_range(-amount, amount)).round()


## Moves `center` the least amount needed to keep `target` inside the dead zone.
static func follow(center: Vector2, p_target: Vector2, view: Vector2, p_dead_zone: Vector2) -> Vector2:
	var half := view * p_dead_zone * 0.5
	return Vector2(
		clampf(center.x, p_target.x - half.x, p_target.x + half.x),
		clampf(center.y, p_target.y - half.y, p_target.y + half.y))


## Keeps the view inside the level (plus `top` pixels above row 0); on an axis where the level is
## smaller than the view, centres it.
static func clamp_center(center: Vector2, view: Vector2, p_level_size: Vector2, top: float = 0.0) -> Vector2:
	return Vector2(
		_clamp_axis(center.x, view.x, 0.0, p_level_size.x),
		_clamp_axis(center.y, view.y, -top, p_level_size.y))


static func _clamp_axis(c: float, view: float, start: float, end: float) -> float:
	if end - start <= view:
		return (start + end) * 0.5
	return clampf(c, start + view * 0.5, end - view * 0.5)
