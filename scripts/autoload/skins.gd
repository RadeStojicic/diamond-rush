extends Node
## Skins API (contract 7.3). Owner: Developer B. Developer A uses get_hero_frames() / get_hero_material().
## Palette skins reuse the default frames and only change colours via shaders/palette_swap.gdshader.

signal skin_changed(skin_id: String)

const ANIMATIONS: Array[StringName] = [&"idle", &"walk", &"climb", &"push", &"hold", &"win"]
const PALETTE_SHADER: Shader = preload("res://shaders/palette_swap.gdshader")

## Display data for each skin. Prices live ONLY on the backend (catalog.js).
## frames: optional SpriteFrames path; missing = default frames. palette: null = no material.
const REGISTRY: Dictionary = {
	"default": { "frames": "res://assets/hero/default/hero.tres", "palette": null },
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
			_default_frames = _make_placeholder_frames()
	return _default_frames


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
