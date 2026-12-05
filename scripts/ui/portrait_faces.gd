class_name PortraitFaces
extends RefCounted
## Speaker faces for story lines on the message tablet. Owner: Developer B.
##
## face(id) returns assets/ui/portraits/<id>.png when a designer has drawn one; until then the
## faces are made from existing art:
##   hero_neutral, hero_surprised, hero_sad, hero_happy: the HUD portrait (assets/ui/hud/portrait.png,
##     144 x 144) with its brows and mouth repainted;
##   old_hero_cold: the old hero's head from the title screen in the same round frame, frosted;
##   old_hero_grey: the same, thawed but grey (he gets his colours back at the sun altar).
## The mood is the part after the last "_" (surprised, sad, cold ...): the tablet animates by it.

const PORTRAIT_DIR := "res://assets/ui/portraits/"
const HERO_PORTRAIT := "res://assets/ui/hud/portrait.png"
const OLD_HERO_ART := "res://assets/ui/main_menu/ui/old_hero_title_192.png"
## Face pixels in portrait.png (144 x 144).
const SKIN_AT := Vector2i(80, 89)
const MOUTH_AT := Vector2i(80, 95)
const MOUTH_ZONE := Rect2i(64, 89, 30, 10)
const BROW_ZONE_L := Rect2i(60, 66, 21, 6)
const BROW_ZONE_R := Rect2i(86, 66, 15, 6)
const FRAME_CENTER := Vector2(72, 72)
const FRAME_INNER := 57.0   # radius inside the round frame

static var _cache: Dictionary = {}


## The picture for `id`, or null when nothing can be made.
static func face(id: StringName) -> Texture2D:
	var hero := String(id).begins_with("hero_")
	var key := "%s@%s" % [id, Skins.current_skin()] if hero else String(id)   # the hero wears the skin
	if _cache.has(key):
		return _cache[key]
	var tex: Texture2D = null
	var path := PORTRAIT_DIR + String(id) + ".png"
	if ResourceLoader.exists(path):
		tex = load(path)
	elif String(id).begins_with("hero_"):
		tex = _hero(String(id).trim_prefix("hero_"))
	elif String(id).begins_with("old_hero"):
		tex = _old_hero(mood(id) != "grey")
	if hero:
		tex = Skins.recolor(tex, FRAME_CENTER, FRAME_INNER)
	_cache[key] = tex
	return tex


## "surprised" for hero_surprised.
static func mood(id: StringName) -> String:
	var s := String(id)
	return s.substr(s.rfind("_") + 1)


static func _image(path: String) -> Image:
	if not ResourceLoader.exists(path):
		return null
	var img: Image = (load(path) as Texture2D).get_image().duplicate()   # never paint on the shared copy
	img.decompress()
	img.convert(Image.FORMAT_RGBA8)
	return img


static func _hero(m: String) -> Texture2D:
	var img := _image(HERO_PORTRAIT)
	if img == null:
		return null
	var skin := img.get_pixelv(SKIN_AT)
	var line := img.get_pixelv(MOUTH_AT).darkened(0.15)
	var inside := Color(0.42, 0.13, 0.12)
	match m:
		"surprised":
			_erase(img, MOUTH_ZONE, skin)
			_erase(img, BROW_ZONE_L, skin)
			_erase(img, BROW_ZONE_R, skin)
			# brows raised high and round
			_curve(img, 61, 77, func(x: float) -> float: return 66.0 - 2.0 * (1.0 - pow((x - 69.0) / 8.0, 2.0)), line)
			_curve(img, 88, 99, func(x: float) -> float: return 66.0 - 2.0 * (1.0 - pow((x - 93.5) / 5.5, 2.0)), line)
			# mouth: a round "O"
			_ellipse(img, Vector2(80, 95), Vector2(4.5, 4.5), line, inside)
		"sad":
			_erase(img, MOUTH_ZONE, skin)
			_erase(img, BROW_ZONE_L, skin)
			_erase(img, BROW_ZONE_R, skin)
			# brows: the inner ends go up
			_curve(img, 61, 78, func(x: float) -> float: return lerpf(71.0, 66.5, (x - 61.0) / 17.0), line)
			_curve(img, 88, 99, func(x: float) -> float: return lerpf(66.5, 71.0, (x - 88.0) / 11.0), line)
			# mouth: a small frown
			_curve(img, 73, 88, func(x: float) -> float: return 93.0 + 3.0 * pow((x - 80.5) / 7.5, 2.0), line)
		"happy":
			_erase(img, MOUTH_ZONE, skin)
			# open smile: flat top, round bottom
			for x in range(72, 90):
				var bottom := 93.0 + 4.0 * (1.0 - pow((x - 80.5) / 9.0, 2.0))
				for y in range(92, int(bottom) + 1):
					img.set_pixel(x, y, inside)
			for x in range(73, 89):
				img.set_pixel(x, 93, Color(0.97, 0.95, 0.9))   # teeth
			_curve(img, 71, 90, func(x: float) -> float: return 93.0 + 4.0 * (1.0 - pow((x - 80.5) / 9.0, 2.0)), line)
			_curve(img, 71, 90, func(_x: float) -> float: return 92.0, line)
	return ImageTexture.create_from_image(img)


## The old hero (title-screen art) in the hero's round frame: cold blue and frosted, or grey.
static func _old_hero(frozen: bool = true) -> Texture2D:
	var frame := _image(HERO_PORTRAIT)
	var art := _image(OLD_HERO_ART)
	if frame == null or art == null:
		return null
	var head := art.get_region(Rect2i(28, 8, 136, 118))   # hat to shoulders
	head.resize(126, 109, Image.INTERPOLATE_NEAREST)
	var back_top := Color(0.30, 0.42, 0.52) if frozen else Color(0.42, 0.36, 0.30)
	var back_bottom := Color(0.16, 0.24, 0.33) if frozen else Color(0.22, 0.18, 0.15)
	var origin := Vector2i(9, 22)
	for y in frame.get_height():
		for x in frame.get_width():
			if Vector2(x, y).distance_to(FRAME_CENTER) > FRAME_INNER:
				continue   # the frame stays
			var c := back_top.lerp(back_bottom, float(y) / frame.get_height())
			var p := Vector2i(x, y) - origin
			if p.x >= 0 and p.y >= 0 and p.x < head.get_width() and p.y < head.get_height():
				var h := head.get_pixelv(p)
				if h.a > 0.5 and not frozen:
					var v := h.get_luminance()
					c = Color(v, v, v).lerp(Color(1.0, 0.9, 0.8), 0.08)   # grey, a touch of warmth
				elif h.a > 0.5:
					# frozen: blue, pale, frost speckles
					c = h.lerp(Color(0.62, 0.84, 1.0), 0.28)
					if h.v > 0.45 and (x * 7 + y * 13) % 61 == 0:
						c = Color(0.92, 0.97, 1.0)
			frame.set_pixel(x, y, c)
	return ImageTexture.create_from_image(frame)


## Pixels of `rect` darker than the skin (brows, mouth lines) become skin.
static func _erase(img: Image, rect: Rect2i, skin: Color) -> void:
	for y in range(rect.position.y, rect.end.y):
		for x in range(rect.position.x, rect.end.x):
			var c := img.get_pixel(x, y)
			if c.get_luminance() < skin.get_luminance() - 0.025 and c.a > 0.5 and not _is_hair(c) and not _is_eye(c):
				img.set_pixel(x, y, skin)


static func _is_hair(c: Color) -> bool:
	return c.h > 0.1 and c.h < 0.2 and c.s > 0.5 and c.v > 0.6


static func _is_eye(c: Color) -> bool:
	return c.b > c.r + 0.1 or (c.v > 0.9 and c.s < 0.15)


## A 2 px thick line along y = f(x) for x in [x0, x1].
static func _curve(img: Image, x0: int, x1: int, f: Callable, col: Color) -> void:
	for x in range(x0, x1 + 1):
		var y := roundi(f.call(float(x)))
		img.set_pixel(x, y, col)
		img.set_pixel(x, y + 1, col)


static func _ellipse(img: Image, center: Vector2, radius: Vector2, outline: Color, fill: Color) -> void:
	for y in range(int(center.y - radius.y - 1), int(center.y + radius.y + 2)):
		for x in range(int(center.x - radius.x - 1), int(center.x + radius.x + 2)):
			var d := pow((x - center.x) / radius.x, 2.0) + pow((y - center.y) / radius.y, 2.0)
			if d <= 0.45:
				img.set_pixel(x, y, fill)
			elif d <= 1.15:
				img.set_pixel(x, y, outline)
