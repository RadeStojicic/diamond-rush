class_name CaveView
extends RefCounted
## Room 3's side caves (README_LEVEL3: "two dark side caves left and right of the pyramid"): a
## secret. Everything outside the pyramid stays as darkened blocks, but the caves' open ground (every
## cell there that is not wall) is almost black, so from outside you cannot see what is in them.
## Inside one, the hero switches on the head lamp on his hat: a soft glow round him and a beam
## shining the way he faces show the cave. Two nodes, made by the renderer:
## - `darkness` (CaveDarkness): over the terrain and objects, under the hero, covering everything
##   above the pyramid's outline;
## - `lamp` (CaveHeadlamp): over the hero, the lamp on the front of his hat and its beam.

## How dark (alpha) the walls round the caves are, and the caves' open ground.
const SURROUND_DARK := 0.42
const ROOM_DARK := 0.95
## The lamp's light: a soft glow round the hero (radius, tiles) and a beam the way he faces
## (length in tiles, half its opening angle in degrees).
const GLOW_RADIUS := 1.7
const BEAM_LENGTH := 4.6
const BEAM_HALF_ANGLE := 30.0
## Seconds to switch the lamp on when the hero walks in (and off when he leaves).
const FADE_TIME := 0.3
## Where the lamp sits on his hat (px from the middle of his picture): looking right (mirrored
## for left), looking down at the camera (the middle of the hat's front) and looking away (behind
## his head, hidden: only its light shows).
const LAMP_SIDE := Vector2(5, -19)
const LAMP_DOWN := Vector2(0, -17)
const LAMP_UP := Vector2(0, -17)
## The lit area starts this far (tiles) behind the lamp, so it opens wide instead of from a point.
const BEAM_BACK := 0.8

const DARK_SHADER := "
shader_type canvas_item;
uniform sampler2D room_mask : filter_nearest;   // 1 = the caves' open ground, per cell
uniform vec2 level_px = vec2(1.0);
uniform float surround = 0.42;
uniform float room = 0.95;
uniform vec2 light_pos;       // the hero
uniform vec2 lamp_pos;        // where the lit area starts (just behind the lamp)
uniform vec2 beam_dir = vec2(1.0, 0.0);
uniform float glow_radius = 80.0;
uniform float beam_length = 220.0;
uniform float beam_cos = 0.87;
uniform float beam_back = 38.0;   // the lit area only counts from about the lamp onward (no tip)
uniform float lit = 0.0;      // 0 = lamp off (outside), 1 = on
uniform vec3 dark_color : source_color = vec3(0.03, 0.02, 0.012);
varying vec2 local_pos;
void vertex() {
	local_pos = VERTEX;
}
void fragment() {
	float m = texture(room_mask, clamp(local_pos / level_px, vec2(0.0), vec2(1.0))).r;
	float base = mix(surround, room, m);
	// soft glow round the hero
	float glow = 1.0 - smoothstep(glow_radius * 0.35, glow_radius, distance(local_pos, light_pos));
	// the beam: inside the cone, fading with distance and toward its edges
	vec2 to = local_pos - lamp_pos;
	float dist = length(to);
	float along = dot(to / max(dist, 0.001), beam_dir);
	float cone = smoothstep(beam_cos - 0.16, beam_cos + 0.08, along);
	float reach = 1.0 - smoothstep(beam_length * 0.35, beam_length, dist);
	float ahead = smoothstep(beam_back * 0.6, beam_back * 1.3, dot(to, beam_dir));
	float beam = cone * reach * ahead;
	float light = clamp(max(glow, beam), 0.0, 1.0);
	COLOR = vec4(dark_color, base * (1.0 - light * lit));
}
"


## The area above the pyramid outline (renderer coordinates) as darkness; the open cells inside it
## (not wall at load) are the caves' ground and get ROOM_DARK.
static func make_darkness(polygon: PackedVector2Array, state: SimState) -> CaveDarkness:
	var d := CaveDarkness.new()
	d.name = "CaveDarkness"
	d.polygon = polygon
	var mask := Image.create(maxi(state.width, 1), maxi(state.height, 1), false, Image.FORMAT_L8)
	for y in state.height:
		for x in state.width:
			var cell := Vector2i(x, y)
			var centre := (Vector2(cell) + Vector2(0.5, 0.5)) * Consts.TILE
			if state.get_terrain(cell) != SimTypes.Terrain.WALL and Geometry2D.is_point_in_polygon(centre, polygon):
				mask.set_pixel(x, y, Color.WHITE)
	var mat := ShaderMaterial.new()
	var shader := Shader.new()
	shader.code = DARK_SHADER
	mat.shader = shader
	mat.set_shader_parameter(&"room_mask", ImageTexture.create_from_image(mask))
	mat.set_shader_parameter(&"level_px", Vector2(state.width, state.height) * Consts.TILE)
	mat.set_shader_parameter(&"surround", SURROUND_DARK)
	mat.set_shader_parameter(&"room", ROOM_DARK)
	d.material = mat
	return d


class CaveDarkness extends Polygon2D:
	## 0 = outside (no torch) .. 1 = inside with the torch lit.
	var lit := 0.0

	## `hero` = the middle of his picture; `face` = the way he looks; `inside` = in a cave now.
	func update(hero: Vector2, face: Vector2, inside: bool, delta: float) -> void:
		lit = move_toward(lit, 1.0 if inside else 0.0, delta / FADE_TIME)
		var dir := face.normalized() if face != Vector2.ZERO else Vector2.RIGHT
		var mat := material as ShaderMaterial
		mat.set_shader_parameter(&"light_pos", hero)
		mat.set_shader_parameter(&"lamp_pos", hero + CaveView.lamp_offset(dir) - dir * BEAM_BACK * Consts.TILE)
		mat.set_shader_parameter(&"beam_dir", dir)
		mat.set_shader_parameter(&"glow_radius", GLOW_RADIUS * Consts.TILE)
		mat.set_shader_parameter(&"beam_length", BEAM_LENGTH * Consts.TILE)
		mat.set_shader_parameter(&"beam_cos", cos(deg_to_rad(BEAM_HALF_ANGLE)))
		mat.set_shader_parameter(&"beam_back", BEAM_BACK * Consts.TILE)
		mat.set_shader_parameter(&"lit", lit)

	func contains(point: Vector2) -> bool:
		return Geometry2D.is_point_in_polygon(point, polygon)


## The lamp on the hat, from the middle of the hero's picture, for the way he faces.
static func lamp_offset(dir: Vector2) -> Vector2:
	if absf(dir.y) > absf(dir.x):
		return LAMP_DOWN if dir.y > 0.0 else LAMP_UP
	return Vector2(LAMP_SIDE.x * (-1.0 if dir.x < 0.0 else 1.0), LAMP_SIDE.y)


## The head lamp, part of the hero's picture in the caves: a small brass lamp with a bright lens on
## the front of his hat and a soft glow round the lens. Seen from the side it sits on the hat's
## front edge; facing the camera, in the middle of the hat with the lens looking at you; facing
## away it is behind his head and nothing shows on the hat. No visible beam:
## the light shows in the darkness (CaveDarkness), on the ground it lights.
class CaveHeadlamp extends Node2D:
	const BODY := Color("#8C7A5A")
	const BODY_DARK := Color("#3E3322")
	const LENS := Color("#FFF6C8")
	const LENS_RIM := Color("#C9B98A")
	var shown := 0.0
	var _dir := Vector2.RIGHT
	var _lens_glow: Sprite2D

	func _init() -> void:
		name = "CaveHeadlamp"
		_lens_glow = Sprite2D.new()
		var g := Gradient.new()
		g.set_color(0, Color(1.0, 0.95, 0.72, 0.8))
		g.set_color(1, Color(1.0, 0.85, 0.5, 0.0))
		var tex := GradientTexture2D.new()
		tex.gradient = g
		tex.fill = GradientTexture2D.FILL_RADIAL
		tex.fill_from = Vector2(0.5, 0.5)
		tex.fill_to = Vector2(1.0, 0.5)
		tex.width = 32
		tex.height = 32
		_lens_glow.texture = tex
		var add := CanvasItemMaterial.new()
		add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		_lens_glow.material = add
		_lens_glow.scale = Vector2.ONE * 0.4
		add_child(_lens_glow)

	## `centre` = the middle of the hero's picture; `face` = the way he looks; `inside` = in a cave.
	func update(centre: Vector2, face: Vector2, inside: bool, delta: float) -> void:
		shown = move_toward(shown, 1.0 if inside else 0.0, delta / FADE_TIME)
		_dir = face.normalized() if face != Vector2.ZERO else Vector2.RIGHT
		var away := _dir.y < 0.0 and absf(_dir.y) > absf(_dir.x)
		visible = shown > 0.0 and not away   # facing away: the lamp is behind his head
		position = centre + CaveView.lamp_offset(_dir)
		modulate.a = shown
		var down := _dir.y > 0.0 and absf(_dir.y) > absf(_dir.x)
		_lens_glow.position = Vector2.ZERO if down else Vector2(1.6 * signf(_dir.x), 0.0)
		_lens_glow.scale = Vector2.ONE * (0.3 if down else 0.4)
		queue_redraw()

	func _draw() -> void:
		if absf(_dir.y) > absf(_dir.x):
			# facing the camera: a small round lamp in the middle of the hat, the lens looking at you
			draw_circle(Vector2.ZERO, 2.4, BODY_DARK)
			draw_circle(Vector2.ZERO, 1.9, LENS_RIM)
			draw_circle(Vector2.ZERO, 1.3, LENS)
			return
		var side := -1.0 if _dir.x < 0.0 else 1.0
		# from the side: the lamp body on the hat's front edge, the lens facing forward
		draw_rect(Rect2(Vector2(-2.5 if side > 0 else -1.5, -2.0), Vector2(4.0, 4.0)), BODY_DARK)
		draw_rect(Rect2(Vector2(-2.0 if side > 0 else -1.0, -1.5), Vector2(3.0, 3.0)), BODY)
		draw_circle(Vector2(1.6 * side, 0.0), 1.5, LENS)
