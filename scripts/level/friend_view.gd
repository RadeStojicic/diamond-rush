class_name FriendView
extends Node2D
## Draws the friendly snake (SimState.friend): the normal snake art, longer like the others,
## warmer gold-green once it is free, hidden while it is inside the wall crack, a heart now and then.

const FRIENDLY := Color(1.15, 1.25, 0.8)
## Heart over its head when the hero walks past (IDLE), at most this often.
const HEART_EVERY := 2.5
## When the hero stands in its cell (end of the guide path) it slides this far aside.
const MAKE_ROOM := Consts.TILE * 0.55

var _art: ThemeArt = null
var _sprite: Sprite2D = null
var _heart_cooldown := 0.0
var _last_msec := 0
var _aside := 0.0


func setup(art: ThemeArt) -> void:
	_art = art
	if _sprite == null:
		_sprite = Sprite2D.new()
		_sprite.centered = true
		add_child(_sprite)
	_sprite.visible = false
	_last_msec = Time.get_ticks_msec()


func sync(state: SimState, alpha: float) -> void:
	var f := state.friend
	var now := Time.get_ticks_msec()
	var delta := minf((now - _last_msec) / 1000.0, 0.1)
	_last_msec = now
	if _art == null or not f.is_active():
		_sprite.visible = false
		return
	_sprite.visible = true
	var t := now / 1000.0
	var moving := f.progress > 0 or f.state == SimFriend.State.TRAPPED or f.state == SimFriend.State.DOOR
	_sprite.texture = _art.snake_frame(t if moving else 0.0, 0.37)
	var facing := f.dir.x if f.dir.x != 0 else 1
	_sprite.flip_h = facing < 0
	_sprite.scale = LevelRenderer.SNAKE_LENGTH * _art.snake_scale
	var top_left := LevelRenderer.slide_position(f.cell, f.dir, f.progress, alpha)
	var pos := top_left + Vector2.ONE * Consts.TILE * 0.5 + LevelRenderer.snake_offset(facing)
	if f.state == SimFriend.State.DOOR:
		pos.x += sin(t * 30.0) * 2.0  # pulling the bolt
	_aside = move_toward(_aside, MAKE_ROOM if state.hero.cell == f.cell else 0.0, MAKE_ROOM * 4.0 * delta)
	pos.x += _aside
	_sprite.position = pos
	var fade := _sprite.modulate.a
	fade = move_toward(fade, 0.0 if f.is_hidden() else 1.0, delta / 0.5)  # 0.5 s into / out of the crack
	_sprite.modulate = Color(Color.WHITE if f.state == SimFriend.State.TRAPPED else FRIENDLY, fade)
	_heart_cooldown = maxf(_heart_cooldown - delta, 0.0)
	if f.state == SimFriend.State.IDLE and _heart_cooldown <= 0.0 and (state.hero.cell - f.cell).length_squared() <= 2:
		show_heart()
		_heart_cooldown = HEART_EVERY


## A heart pops over the snake for 1 s.
func show_heart() -> void:
	if _art == null or _sprite == null:
		return
	var heart := Sprite2D.new()
	heart.texture = _art.heart
	heart.position = _sprite.position + Vector2(0, -Consts.TILE * 0.6)
	heart.scale = Vector2.ONE * 0.3
	add_child(heart)
	var tween := heart.create_tween()
	tween.tween_property(heart, "scale", Vector2.ONE * 0.75, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.parallel().tween_property(heart, "position:y", heart.position.y - 10.0, 1.0)
	tween.tween_interval(0.5)
	tween.tween_property(heart, "modulate:a", 0.0, 0.3)
	tween.tween_callback(heart.queue_free)
