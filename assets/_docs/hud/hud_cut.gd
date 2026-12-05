extends SceneTree
## Cuts assets/_docs/hud/hud_mockup.png (pink background) into HUD pieces in assets/ui/hud/.
const SRC := "C:/Users/AsusTuf/DiamondRush/diamond-rush/assets/_docs/hud/hud_mockup.png"
const DST := "C:/Users/AsusTuf/DiamondRush/diamond-rush/assets/ui/hud/"
## Inside of the "1/3" box (mockup px), filled flat.
const BOX_INNER := Rect2i(641, 55, 100, 31)
const PINK := Color(0.965, 0.004, 0.927)
var F := 1280.0 / 1376.0
var img: Image

func _initialize() -> void:
	var src := Image.load_from_file(SRC)
	src.convert(Image.FORMAT_RGBA8)
	src.resize(1280, int(round(768 * F)), Image.INTERPOLATE_LANCZOS)
	img = _despill(_key(src))
	var orig := img.duplicate() as Image
	# ---- pieces cut from the untouched keyed image
	for i in 3:
		var r := _r(Rect2i([199, 272, 346][i], 38, 74, 68))
		var heart := _mask_cut(r, func(c: Color) -> bool: return c.r > 0.45 and c.r > c.g + 0.2 and c.r > c.b + 0.12)
		heart.save_png(DST + "heart_%d.png" % (i + 1))
		_empty_heart(heart).save_png(DST + "heart_empty_%d.png" % (i + 1))
		print("heart_%d " % (i + 1), r.position)
	var fr := _r(Rect2i(578, 34, 60, 72))
	_mask_cut(fr, func(c: Color) -> bool: return c.b > c.g + 0.12 and c.r > c.g and c.get_luminance() > 0.18).save_png(DST + "fragment_icon.png")
	print("fragment_icon ", fr.position)
	var names := ["gem_green", "gem_blue", "gem_purple"]
	for i in 3:
		var g := _r(Rect2i([1052, 1097, 1144][i], 52, 37, 37))
		orig.get_region(g).save_png(DST + names[i] + ".png")
		print(names[i], " ", g.position)
	var c := Vector2(1284, 80) * F
	var rad := 37.0 * F
	var nr := Rect2i(Vector2i(c - Vector2(rad, rad)), Vector2i(ceil(rad * 2), ceil(rad * 2)))
	var disc_fill := _median(Rect2i(nr.position, nr.size), func(p: Color) -> bool:
		var l := p.get_luminance()
		return l > 0.22 and l < 0.42)
	var half_w := 17.0 * F
	var needle := orig.get_region(nr)
	for y in needle.get_height():
		for x in needle.get_width():
			var d := Vector2(x + 0.5, y + 0.5).distance_to(Vector2(rad, rad))
			var p := needle.get_pixel(x, y)
			var diff := absf(p.get_luminance() - disc_fill.get_luminance())
			var keep := absf(x + 0.5 - rad) < half_w and d < rad and diff > 0.07
			p.a = 1.0 if keep else 0.0
			needle.set_pixel(x, y, p)
	needle.save_png(DST + "compass_needle.png")
	print("compass_center ", c, " needle_rect ", nr.position)
	# (the undo button was removed from the game: not cut any more)
	var pz := _r(Rect2i(1144, 604, 104, 110))
	orig.get_region(pz).save_png(DST + "button_pause.png")
	print("button_pause ", pz.position, " ", pz.size)
	var pc := Vector2(108, 89) * F
	var pr := 77.0 * F
	var prect := Rect2i(Vector2i(pc - Vector2(pr, pr)), Vector2i(ceil(pr * 2), ceil(pr * 2)))
	var portrait := orig.get_region(prect)
	for y in portrait.get_height():
		for x in portrait.get_width():
			var q := portrait.get_pixel(x, y)
			q.a *= clampf(pr - Vector2(x + 0.5, y + 0.5).distance_to(Vector2(pr, pr)), 0.0, 1.0)
			portrait.set_pixel(x, y, q)
	portrait.save_png(DST + "portrait.png")
	print("portrait ", prect.position, " ", prect.size)
	# ---- the bar, with the "1/3" text and the compass needle painted over
	var bar_r := _r(Rect2i(0, 0, 1376, 172))
	var box := _r(Rect2i(650, 55, 80, 35))
	var fill := _median(box, func(p: Color) -> bool: return p.get_luminance() < 0.45)
	var inner := _r(Rect2i(BOX_INNER.position, BOX_INNER.size))
	for y in range(inner.position.y, inner.end.y):
		for x in range(inner.position.x, inner.end.x):
			img.set_pixel(x, y, fill)
	for y in range(nr.position.y, nr.end.y):
		for x in range(nr.position.x, nr.end.x):
			var d := Vector2(x + 0.5, y + 0.5).distance_to(c)
			if d < rad - 1.0 and absf(x + 0.5 - c.x) < half_w + 1.0:
				img.set_pixel(x, y, disc_fill)
	img.get_region(bar_r).save_png(DST + "bar.png")
	print("bar ", bar_r.size, " text_box ", box.position, " ", box.size)
	quit()

func _r(r: Rect2i) -> Rect2i:
	return Rect2i(Vector2i(Vector2(r.position) * F), Vector2i((Vector2(r.size) * F).ceil()))

## Removes the pink cast within 3 px of transparent pixels (outlines that were mixed with pink).
func _despill(src: Image) -> Image:
	var out := src.duplicate() as Image
	var w := src.get_width()
	var h := src.get_height()
	for y in h:
		for x in w:
			var p := src.get_pixel(x, y)
			if p.a == 0.0:
				continue
			var m := minf(p.r, p.b) - p.g
			if m <= 0.02 or (p.get_luminance() > 0.22 and p.a > 0.99):
				continue
			var edge := false
			for dy in range(-3, 4):
				for dx in range(-3, 4):
					var q := Vector2i(x + dx, y + dy)
					if q.x >= 0 and q.y >= 0 and q.x < w and q.y < h and src.get_pixel(q.x, q.y).a < 0.99:
						edge = true
			if edge:
				out.set_pixel(x, y, Color(p.r - m, p.g, p.b - m, p.a))
	return out


## Pink -> transparent with soft edges; colour of half-pink pixels recovered (no pink fringe).
func _key(src: Image) -> Image:
	var out := src.duplicate() as Image
	for y in src.get_height():
		for x in src.get_width():
			var p := src.get_pixel(x, y)
			var d := Vector3(p.r - PINK.r, p.g - PINK.g, p.b - PINK.b).length()
			var a := clampf((d - 0.18) / 0.32, 0.0, 1.0)
			if a <= 0.0:
				out.set_pixel(x, y, Color(0, 0, 0, 0))
			elif a < 1.0:
				var q := Color((p.r - (1 - a) * PINK.r) / a, (p.g - (1 - a) * PINK.g) / a, (p.b - (1 - a) * PINK.b) / a, a)
				out.set_pixel(x, y, Color(clampf(q.r, 0, 1), clampf(q.g, 0, 1), clampf(q.b, 0, 1), a))
	return out

## The pixels of `r` that pass `test`, their holes filled, plus a dark outline ring (2 px).
func _mask_cut(r: Rect2i, test: Callable) -> Image:
	var w := r.size.x
	var h := r.size.y
	var m := PackedByteArray()
	m.resize(w * h)
	for y in h:
		for x in w:
			m[y * w + x] = 1 if test.call(img.get_pixel(r.position.x + x, r.position.y + y)) else 0
	# fill holes: background = flood from the border over non-mask pixels
	var outside := PackedByteArray()
	outside.resize(w * h)
	var stack: Array[Vector2i] = []
	for x in w:
		stack.append(Vector2i(x, 0)); stack.append(Vector2i(x, h - 1))
	for y in h:
		stack.append(Vector2i(0, y)); stack.append(Vector2i(w - 1, y))
	while not stack.is_empty():
		var p: Vector2i = stack.pop_back()
		if p.x < 0 or p.y < 0 or p.x >= w or p.y >= h:
			continue
		var i := p.y * w + p.x
		if outside[i] == 1 or m[i] == 1:
			continue
		outside[i] = 1
		stack.append(p + Vector2i.LEFT); stack.append(p + Vector2i.RIGHT); stack.append(p + Vector2i.UP); stack.append(p + Vector2i.DOWN)
	for i in w * h:
		if outside[i] == 0:
			m[i] = 1
	# outline: dark pixels up to 2 px around the shape
	for ring in 2:
		var add := PackedByteArray(m)
		for y in h:
			for x in w:
				if m[y * w + x] == 1:
					continue
				var touch := false
				for o in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
					var q: Vector2i = Vector2i(x, y) + o
					if q.x >= 0 and q.y >= 0 and q.x < w and q.y < h and m[q.y * w + q.x] == 1:
						touch = true
				if touch and img.get_pixel(r.position.x + x, r.position.y + y).get_luminance() < 0.3 + 0.1 * ring:
					add[y * w + x] = 1
		m = add
	var out := Image.create(w, h, false, Image.FORMAT_RGBA8)
	for y in h:
		for x in w:
			if m[y * w + x] == 1:
				out.set_pixel(x, y, img.get_pixel(r.position.x + x, r.position.y + y))
	return out

## Grey stone heart: the red turned dark grey, highlights kept faint.
func _empty_heart(full: Image) -> Image:
	var out := full.duplicate() as Image
	for y in out.get_height():
		for x in out.get_width():
			var p := out.get_pixel(x, y)
			if p.a == 0.0:
				continue
			var l := p.get_luminance()
			var g := 0.12 + l * 0.35
			out.set_pixel(x, y, Color(g, g * 1.02, g * 0.98, p.a))
	return out

func _median(r: Rect2i, test: Callable) -> Color:
	var rs: Array[float] = []
	var gs: Array[float] = []
	var bs: Array[float] = []
	for y in range(r.position.y, r.end.y):
		for x in range(r.position.x, r.end.x):
			var p := img.get_pixel(x, y)
			if p.a > 0.9 and test.call(p):
				rs.append(p.r); gs.append(p.g); bs.append(p.b)
	rs.sort(); gs.sort(); bs.sort()
	var k := rs.size() / 2
	return Color(rs[k], gs[k], bs[k])

func _near_light(x: int, y: int) -> bool:
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			if img.get_pixel(x + dx, y + dy).get_luminance() > 0.5:
				return true
	return false
