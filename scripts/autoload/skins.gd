extends Node
## Skins API (contract 7.3). Owner: Developer B. Developer A uses get_hero_frames() / get_hero_material().
## Palette skins reuse the default frames and only change colours via shaders/palette_swap.gdshader.

signal skin_changed(skin_id: String)

const ANIMATIONS: Array[StringName] = [&"idle", &"walk", &"climb", &"push", &"hold", &"win"]
const PALETTE_SHADER: Shader = preload("res://shaders/palette_swap.gdshader")

## Hero pictures (see assets/hero/default/README.md): <anim>_0.png, <anim>_1.png, ... or one strip
## <anim>.png with square frames side by side. Every frame is fitted to one tile (Consts.TILE high).
const FRAME_FPS := 10.0   # the designers' walk GIFs use 100 ms per frame
## Per-animation speed where the GIF timing differs (idle breathing: 180 ms, push: 110 ms,
## hold: 120 ms per frame).
const ANIM_FPS: Dictionary = {
	&"idle": 5.5, &"idle_front": 5.5, &"idle_back": 5.5, &"idle_side": 5.5, &"push": 9.0, &"hold": 8.3,
	&"lift": 6.25,
}
## Per-frame length (x 1 / fps) where the GIF frames differ: the death GIF slows down and stays
## on the last frame (110,110,110,100,90,90,100,750 ms at 10 fps).
## Lift (chest reward, GIF 160 ms per frame): a quick crouch, a held squat, a fast spring up, then
## the arms stay up.
const FRAME_DURATIONS: Dictionary = {
	&"die": [1.1, 1.1, 1.1, 1.0, 0.9, 0.9, 1.0, 7.5],
	&"lift": [0.7, 0.6, 0.6, 1.2, 0.5, 0.5, 0.6, 8.0],
}
## Animations that play once and stop on the last frame.
const NO_LOOP: Array[StringName] = [&"win", &"die", &"lift"]
## Moves the picture forward (toward the facing side) by this part of a tile, so the hands touch
## the boulder: the push art has a gap in front of the hands, the boulder art one behind it.
const FORWARD_SHIFT: Dictionary = { &"push": 0.25 }
const FRAME_EXTENSIONS: Array[String] = ["png", "webp"]
const FRAME_PREFIXES: Array[String] = ["", "hero_"]   # walk_1.png or hero_walk_1.png
## File names accepted for each animation, first match wins (designers use up/down/idle_front).
const FILE_NAMES: Dictionary = {
	&"idle": ["idle", "idle_side", "idle_front"],
	&"walk": ["walk", "side"],
	&"climb": ["climb", "up", "down"],
	&"push": ["push"],
	&"hold": ["hold"],
	&"win": ["win"],
	# extras beyond contract 7.3 (only added when pictures exist; A may play them if has_animation)
	&"climb_up": ["climb_up", "up"],
	&"climb_down": ["climb_down", "down"],
	&"idle_front": ["idle_front"],
	&"idle_back": ["idle_back"],
	&"idle_side": ["idle_side"],
	&"die": ["die", "hold_death"],   # crushed under the boulder (plays once)
	&"lift": ["lift", "lifting_gem"],   # lifts a chest reward over his head (plays once)
}
const EXTRA_ANIMATIONS: Array[StringName] = [
	&"climb_up", &"climb_down", &"idle_front", &"idle_back", &"idle_side", &"die", &"lift",
]
## A's renderer plays one "idle" and one "climb" for every direction (contract 7.3), so the pictures
## inside them are swapped to the view of the hero's last direction: up = back, down = front.
const VIEW_SOURCES: Dictionary = {
	&"climb": { "up": &"climb_up", "down": &"climb_down" },
	&"idle": { "up": &"idle_back", "down": &"idle_front", "side": &"idle_side" },
}

## Display data for each skin. Prices live ONLY on the backend (catalog.js).
## frames: optional SpriteFrames .tres, else a folder of pictures, else default frames.
## palette: null = no material.
const REGISTRY: Dictionary = {
	"default": { "frames": "res://assets/hero/default/hero.tres", "folder": "res://assets/hero/default/", "palette": null },
	"gold": { "frames": "", "palette": { "hue_shift": 0.0, "tint": Color(1.0, 0.82, 0.25) } },
	"neon": { "frames": "", "palette": { "hue_shift": 0.0, "tint": Color(0.25, 1.0, 0.85) } },
}

var _default_frames: SpriteFrames
var _frames_cache: Dictionary = {}    # skin_id -> SpriteFrames
var _material_cache: Dictionary = {}  # skin_id -> ShaderMaterial
var _recolor_cache: Dictionary = {}   # "picture|skin|circle" -> Texture2D
var _view_of: Dictionary = {}         # "idle"/"climb" -> view whose pictures it holds now


func _ready() -> void:
	EventBus.hero_moved.connect(func(from_cell: Vector2i, to_cell: Vector2i) -> void: face(to_cell - from_cell))
	EventBus.hero_turned.connect(face)
	# rooms start with the hero facing right (SimHero default)
	EventBus.room_loaded.connect(func(_id: String) -> void: face(Vector2i.RIGHT))
	EventBus.room_restarted.connect(func(_c: Vector2i) -> void: face(Vector2i.RIGHT))


func current_skin() -> String:
	var id := SaveData.selected_skin
	return id if REGISTRY.has(id) and SaveData.has_skin(id) else "default"


func is_known(skin_id: String) -> bool:
	return REGISTRY.has(skin_id)


## Frames for the currently selected skin (contract 7.3).
func get_hero_frames() -> SpriteFrames:
	return get_frames_for(current_skin())


## null or ShaderMaterial for the currently selected skin (contract 7.3).
func get_hero_material() -> Material:
	return get_material_for(current_skin())


func get_frames_for(skin_id: String) -> SpriteFrames:
	if _frames_cache.has(skin_id):
		return _frames_cache[skin_id]
	var frames: SpriteFrames = null
	var path: String = REGISTRY.get(skin_id, {}).get("frames", "")
	if not path.is_empty() and ResourceLoader.exists(path):
		frames = load(path) as SpriteFrames
	if frames == null:
		frames = _get_default_frames()
	_frames_cache[skin_id] = frames
	return frames


func get_material_for(skin_id: String) -> Material:
	var palette: Variant = REGISTRY.get(skin_id, {}).get("palette")
	if palette == null:
		return null
	if not _material_cache.has(skin_id):
		var mat := ShaderMaterial.new()
		mat.shader = PALETTE_SHADER
		mat.set_shader_parameter("hue_shift", palette["hue_shift"])
		mat.set_shader_parameter("tint", palette["tint"])
		_material_cache[skin_id] = mat
	return _material_cache[skin_id]


## A hero picture in the current skin's colours, only inside the circle (`center`, `radius` in the
## picture's pixels): the HUD portrait and the dialogue faces, whose stone ring keeps its colour. The
## same hue shift and tint as palette_swap.gdshader, done once per picture and skin.
func recolor(picture: Texture2D, center: Vector2, radius: float) -> Texture2D:
	var skin := current_skin()
	var palette: Variant = REGISTRY.get(skin, {}).get("palette")
	if picture == null or palette == null:
		return picture
	var key := "%d|%s|%s|%s" % [picture.get_instance_id(), skin, center, radius]
	if _recolor_cache.has(key):
		return _recolor_cache[key]
	var img: Image = picture.get_image().duplicate()   # get_image can share the texture's own copy
	img.decompress()
	img.convert(Image.FORMAT_RGBA8)
	var shift: float = palette["hue_shift"]
	var tint: Color = palette["tint"]
	for y in img.get_height():
		for x in img.get_width():
			if Vector2(x + 0.5, y + 0.5).distance_to(center) > radius:
				continue
			var c := img.get_pixel(x, y)
			if c.a <= 0.0:
				continue
			var shifted := Color.from_hsv(fposmod(c.h + shift, 1.0), c.s, c.v, c.a)
			img.set_pixel(x, y, Color(shifted.r * tint.r, shifted.g * tint.g, shifted.b * tint.b, c.a * tint.a))
	var tex := ImageTexture.create_from_image(img)
	_recolor_cache[key] = tex
	return tex


## Selects a skin the player owns. Returns false if unknown or not owned.
func set_skin(skin_id: String) -> bool:
	if not REGISTRY.has(skin_id) or not SaveData.has_skin(skin_id):
		return false
	var changed := SaveData.selected_skin != skin_id
	SaveData.selected_skin = skin_id
	SaveData.save()
	if changed:
		skin_changed.emit(skin_id)
		EventBus.skin_changed.emit(skin_id)
	return true


func _get_default_frames() -> SpriteFrames:
	if _default_frames == null:
		var path: String = REGISTRY["default"]["frames"]
		if ResourceLoader.exists(path):
			_default_frames = load(path) as SpriteFrames
		if _default_frames == null:
			_default_frames = load_folder_frames(REGISTRY["default"]["folder"])
		if _default_frames == null:
			_default_frames = _make_placeholder_frames()
	return _default_frames


## Shows the hero's view for direction `dir` (up = back, down = front, left/right = side) in the
## "idle" and "climb" animations. Every skin shares the default SpriteFrames, so palette skins follow.
func face(dir: Vector2i) -> void:
	if dir == Vector2i.ZERO:
		return
	var view := "side" if dir.x != 0 else ("up" if dir.y < 0 else "down")
	var frames := _get_default_frames()
	for target: StringName in VIEW_SOURCES:
		var source: StringName = VIEW_SOURCES[target].get(view, &"")
		if source == &"" or not frames.has_animation(source) or _view_of.get(target) == view:
			continue
		_view_of[target] = view
		frames.clear(target)
		for i in frames.get_frame_count(source):
			frames.add_frame(target, frames.get_frame_texture(source, i))


## Builds SpriteFrames from the pictures in `dir`; null if it has none.
## Missing animations reuse the first idle frame (or the first frame found).
func load_folder_frames(dir: String) -> SpriteFrames:
	var found: Dictionary = {}   # anim -> Array[Texture2D]
	for anim: StringName in FILE_NAMES:
		var textures := _find_frames(dir, FILE_NAMES[anim], FORWARD_SHIFT.get(anim, 0.0))
		if not textures.is_empty():
			found[anim] = textures
	if found.is_empty():
		return null
	var fallback: Texture2D = (found[&"idle"] if found.has(&"idle") else found.values()[0])[0]
	var frames := SpriteFrames.new()
	frames.remove_animation(&"default")
	for anim in ANIMATIONS + EXTRA_ANIMATIONS:
		if anim in EXTRA_ANIMATIONS and not found.has(anim):
			continue
		frames.add_animation(anim)
		frames.set_animation_speed(anim, ANIM_FPS.get(anim, FRAME_FPS))
		frames.set_animation_loop(anim, anim not in NO_LOOP)
		var durations: Array = FRAME_DURATIONS.get(anim, [])
		var textures: Array = found.get(anim, [fallback])
		for i in textures.size():
			frames.add_frame(anim, textures[i], durations[i] if i < durations.size() else 1.0)
	var missing := ANIMATIONS.filter(func(a: StringName) -> bool: return not found.has(a))
	if not missing.is_empty():
		print("Skins: %s has no pictures for %s, using the first %s frame" % [dir, missing, "idle" if found.has(&"idle") else "found"])
	return frames


## First file name (with or without "hero_") that has pictures: numbered frames, else one picture/strip.
func _find_frames(dir: String, names: Array, shift := 0.0) -> Array[Texture2D]:
	for file_name: String in names:
		for prefix in FRAME_PREFIXES:
			var base := dir + prefix + file_name
			var textures := _numbered_frames(base, shift)
			if textures.is_empty():
				var single := _find_picture(base)
				if single != null:
					textures = _split_strip(single, shift)
			if not textures.is_empty():
				return textures
	return []


## anim_0, anim_1, ... (numbering may also start at 1).
func _numbered_frames(base: String, shift := 0.0) -> Array[Texture2D]:
	var result: Array[Texture2D] = []
	var i := 0 if _find_picture("%s_0" % base) != null else 1
	while true:
		var tex := _find_picture("%s_%d" % [base, i])
		if tex == null:
			break
		result.append(_fit_to_tile(tex.get_image(), shift))
		i += 1
	return result


func _find_picture(path_no_ext: String) -> Texture2D:
	for ext in FRAME_EXTENSIONS:
		var path := "%s.%s" % [path_no_ext, ext]
		if ResourceLoader.exists(path):
			return load(path) as Texture2D
	return null


## A strip of square frames side by side (frame width = picture height).
func _split_strip(tex: Texture2D, shift := 0.0) -> Array[Texture2D]:
	var result: Array[Texture2D] = []
	var image := tex.get_image()
	var h := image.get_height()
	for k in maxi(1, image.get_width() / h):
		result.append(_fit_to_tile(image.get_region(Rect2i(k * h, 0, h, h)), shift))
	return result


## Makes a frame draw one tile high (A's renderer draws the hero at texture size) while keeping
## all pixels: a 96 px picture is drawn in 48 world px, so it stays sharp with the 1.5x camera
## zoom and on big screens. Pictures larger than MAX_FRAME_PX are shrunk to save memory.
const MAX_FRAME_PX := 192

## `shift` (part of a tile) moves the picture forward: the hero sprite is drawn centred, so
## transparent space twice the shift is added behind him.
func _fit_to_tile(image: Image, shift := 0.0) -> Texture2D:
	image = image.duplicate()
	if image.is_compressed():
		image.decompress()
	if shift > 0.0:
		image.convert(Image.FORMAT_RGBA8)
		var pad := roundi(image.get_height() * shift) * 2
		var padded := Image.create(image.get_width() + pad, image.get_height(), false, Image.FORMAT_RGBA8)
		padded.blit_rect(image, Rect2i(Vector2i.ZERO, image.get_size()), Vector2i(pad, 0))
		image = padded
	if image.get_height() > MAX_FRAME_PX:
		var w := maxi(1, roundi(image.get_width() * float(MAX_FRAME_PX) / image.get_height()))
		image.resize(w, MAX_FRAME_PX, Image.INTERPOLATE_LANCZOS)
	var tex := ImageTexture.create_from_image(image)
	var t := Consts.TILE
	if image.get_height() != t:
		tex.set_size_override(Vector2i(maxi(1, roundi(image.get_width() * float(t) / image.get_height())), t))
	return tex


## Until the designers deliver the hero: a light-grey figure (so palette tints are visible).
func _make_placeholder_frames() -> SpriteFrames:
	var t := Consts.TILE
	var image := Image.create(t, t, false, Image.FORMAT_RGBA8)
	image.fill(Color(0, 0, 0, 0))
	image.fill_rect(Rect2i(t / 3, 2, t / 3, t / 3), Color(0.92, 0.92, 0.92))         # head
	image.fill_rect(Rect2i(t / 4, t / 3 + 4, t / 2, t / 3), Color(0.8, 0.8, 0.8))     # body
	image.fill_rect(Rect2i(t / 4, t * 2 / 3 + 4, t / 6, t / 3 - 6), Color(0.65, 0.65, 0.65))   # legs
	image.fill_rect(Rect2i(t * 7 / 12, t * 2 / 3 + 4, t / 6, t / 3 - 6), Color(0.65, 0.65, 0.65))
	image.fill_rect(Rect2i(t / 2 + 2, 8, 3, 3), Color(0.1, 0.1, 0.1))                # eye, facing right
	var texture := ImageTexture.create_from_image(image)
	var frames := SpriteFrames.new()
	frames.remove_animation(&"default")
	for anim in ANIMATIONS:
		frames.add_animation(anim)
		frames.add_frame(anim, texture)
	return frames
