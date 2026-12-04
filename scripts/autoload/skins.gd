extends Node
## Skins API (contract 7.3). Owner: Developer B. Developer A uses get_hero_frames() / get_hero_material().
## Palette skins reuse the default frames and only change colours via shaders/palette_swap.gdshader.

signal skin_changed(skin_id: String)

const ANIMATIONS: Array[StringName] = [&"idle", &"walk", &"climb", &"push", &"hold", &"win"]
const PALETTE_SHADER: Shader = preload("res://shaders/palette_swap.gdshader")

## Hero pictures (see assets/hero/default/README.md): <anim>_0.png, <anim>_1.png, ... or one strip
## <anim>.png with square frames side by side. Every frame is fitted to one tile (Consts.TILE high).
const FRAME_FPS := 8.0
const FRAME_EXTENSIONS: Array[String] = ["png", "webp"]
const FRAME_PREFIXES: Array[String] = ["", "hero_"]   # walk_1.png or hero_walk_1.png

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


## Builds SpriteFrames from the pictures in `dir`; null if it has none.
## Missing animations reuse the first idle frame (or the first frame found).
func load_folder_frames(dir: String) -> SpriteFrames:
	var found: Dictionary = {}   # anim -> Array[Texture2D]
	for anim in ANIMATIONS:
		for prefix in FRAME_PREFIXES:
			var base := dir + prefix + String(anim)
			var textures := _numbered_frames(base)
			if textures.is_empty():
				var strip := _find_picture(base)
				if strip != null:
					textures = _split_strip(strip)
			if not textures.is_empty():
				found[anim] = textures
				break
	if found.is_empty():
		return null
	var fallback: Texture2D = (found[&"idle"] if found.has(&"idle") else found.values()[0])[0]
	var frames := SpriteFrames.new()
	frames.remove_animation(&"default")
	for anim in ANIMATIONS:
		frames.add_animation(anim)
		frames.set_animation_speed(anim, FRAME_FPS)
		frames.set_animation_loop(anim, anim != &"win")
		for tex: Texture2D in found.get(anim, [fallback]):
			frames.add_frame(anim, tex)
	var missing := ANIMATIONS.filter(func(a: StringName) -> bool: return not found.has(a))
	if not missing.is_empty():
		print("Skins: %s has no pictures for %s, using the first %s frame" % [dir, missing, "idle" if found.has(&"idle") else "found"])
	return frames


## anim_0, anim_1, ... (numbering may also start at 1).
func _numbered_frames(base: String) -> Array[Texture2D]:
	var result: Array[Texture2D] = []
	var i := 0 if _find_picture("%s_0" % base) != null else 1
	while true:
		var tex := _find_picture("%s_%d" % [base, i])
		if tex == null:
			break
		result.append(_fit_to_tile(tex.get_image()))
		i += 1
	return result


func _find_picture(path_no_ext: String) -> Texture2D:
	for ext in FRAME_EXTENSIONS:
		var path := "%s.%s" % [path_no_ext, ext]
		if ResourceLoader.exists(path):
			return load(path) as Texture2D
	return null


## A strip of square frames side by side (frame width = picture height).
func _split_strip(tex: Texture2D) -> Array[Texture2D]:
	var result: Array[Texture2D] = []
	var image := tex.get_image()
	var h := image.get_height()
	for k in maxi(1, image.get_width() / h):
		result.append(_fit_to_tile(image.get_region(Rect2i(k * h, 0, h, h))))
	return result


## Scales a frame to one tile high (A's renderer draws the hero at texture size).
func _fit_to_tile(image: Image) -> Texture2D:
	image = image.duplicate()
	if image.is_compressed():
		image.decompress()
	var t := Consts.TILE
	if image.get_height() != t:
		var w := maxi(1, roundi(image.get_width() * float(t) / image.get_height()))
		# exact multiples (96, 144, 192 px pixel art) stay crisp with nearest; other sizes are smoothed
		var exact := image.get_height() % t == 0 and image.get_width() % t == 0
		image.resize(w, t, Image.INTERPOLATE_NEAREST if exact else Image.INTERPOLATE_LANCZOS)
	return ImageTexture.create_from_image(image)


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
