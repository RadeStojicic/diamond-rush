class_name SpikeWallView
extends Node2D
## Draws room 3's two spiked walls (SimState.trap_*, SpikeWallRules). Each wall is a column of spike
## faces at its front and stone body behind it over the columns it has swallowed. The sim moves a
## wall one column at a time; here it slides there in SLIDE_TIME, and its spikes tremble for the
## last WARN_TICKS before the next step.

const SLIDE_TIME := 0.3
const WARN_TICKS := 10
const TREMBLE_PX := 1.5

var _art: ThemeArt = null
var _zone := Rect2i()
var _left: Node2D
var _right: Node2D
var _left_body: Sprite2D
var _right_body: Sprite2D
var _shown := 0.0   # steps drawn (slides towards SimState.trap_step)
var _last_msec := 0


func setup(art: ThemeArt, state: SimState) -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	_art = art
	_zone = state.trap_zone
	_shown = state.trap_step
	_last_msec = Time.get_ticks_msec()
	visible = _zone.has_area() and art.spike_body != null and art.spike_face_left != null and art.spike_face_right != null
	if not visible:
		return
	_left_body = _body()
	_right_body = _body()
	_left = _face(art.spike_face_right)
	_right = _face(art.spike_face_left)
	_place()


func sync(state: SimState) -> void:
	if not visible:
		return
	var now := Time.get_ticks_msec()
	var delta := minf((now - _last_msec) / 1000.0, 0.1)
	_last_msec = now
	var target := float(state.trap_step)
	_shown = target if target < _shown else move_toward(_shown, target, delta / SLIDE_TIME)  # a rewind jumps back
	_place()
	var warn := state.trap_state == SpikeWallRules.RUNNING and SpikeWallRules.ticks_to_step(state) <= WARN_TICKS
	var shake := sin(now * 0.08) * TREMBLE_PX if warn else 0.0
	_left.position.x += shake
	_right.position.x -= shake


## Left wall's spike column x (level px) and the right one's, from the steps drawn.
func _place() -> void:
	var t := Consts.TILE
	var top := _zone.position.y * t
	var left_x := (_zone.position.x - 1 + _shown) * t
	var right_x := (_zone.end.x - _shown) * t
	_left.position = Vector2(left_x, top)
	_right.position = Vector2(right_x, top)
	var body_w := _shown * t
	_left_body.visible = body_w > 0.5
	_right_body.visible = body_w > 0.5
	_left_body.position = Vector2(left_x - body_w, top)
	_right_body.position = Vector2(right_x + t, top)
	var src := ThemeArt.SOURCE
	_left_body.region_rect = Rect2(0, 0, body_w / ThemeArt.ART_SCALE, _zone.size.y * src)
	_right_body.region_rect = _left_body.region_rect


func _body() -> Sprite2D:
	var s := Sprite2D.new()
	s.texture = _art.spike_body
	s.centered = false
	s.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	s.region_enabled = true
	s.scale = Vector2.ONE * ThemeArt.ART_SCALE
	add_child(s)
	return s


func _face(texture: Texture2D) -> Node2D:
	var s := Sprite2D.new()
	s.texture = texture
	s.centered = false
	s.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	s.region_enabled = true
	s.region_rect = Rect2(0, 0, ThemeArt.SOURCE, _zone.size.y * ThemeArt.SOURCE)
	s.scale = Vector2.ONE * ThemeArt.ART_SCALE
	add_child(s)
	return s
