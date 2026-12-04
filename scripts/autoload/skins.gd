extends Node
## Skins API (contract 7.3). Owner: Developer B.
## BOOTSTRAP STUB: returns grey-square frames so Developer A can draw the hero right away.

signal skin_changed(skin_id: String)

const ANIMATIONS: Array[StringName] = [&"idle", &"walk", &"climb", &"push", &"hold", &"win"]

var _frames: SpriteFrames


func get_hero_frames() -> SpriteFrames:
	if _frames == null:
		_frames = _make_placeholder_frames()
	return _frames


func get_hero_material() -> Material:
	return null


func _make_placeholder_frames() -> SpriteFrames:
	var image := Image.create(Consts.TILE, Consts.TILE, false, Image.FORMAT_RGBA8)
	image.fill(Color(0.85, 0.85, 0.85))
	var texture := ImageTexture.create_from_image(image)
	var frames := SpriteFrames.new()
	frames.remove_animation(&"default")
	for anim in ANIMATIONS:
		frames.add_animation(anim)
		frames.add_frame(anim, texture)
	return frames
