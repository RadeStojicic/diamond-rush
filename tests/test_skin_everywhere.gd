extends TestCase
## The selected skin shows on every picture of the hero: the room sprite (material), the HUD
## portrait and the dialogue faces (recoloured inside their stone ring, the ring keeps its colour).

const MAIN := preload("res://scenes/main.tscn")
const TMP := "user://test_skin_save.json"


func _with_skin(skin: String, body: Callable) -> void:
	var sd: Node = Engine.get_main_loop().root.get_node("SaveData")
	var old_path: String = sd.save_path
	sd.save_path = TMP   # never the player's own save
	sd.load_save()
	var owned: Array[String] = ["default", skin]
	sd.owned_skins = owned
	sd.selected_skin = skin
	body.call()
	sd.selected_skin = "default"
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TMP))
	sd.save_path = old_path
	sd.load_save()


func test_recolor_tints_inside_the_ring_only() -> void:
	var art: Texture2D = load(PortraitFaces.HERO_PORTRAIT)
	_with_skin("gold", func() -> void:
		var tinted: Image = Skins.recolor(art, PortraitFaces.FRAME_CENTER, PortraitFaces.FRAME_INNER).get_image()
		var plain := art.get_image()
		plain.decompress()
		var c := Vector2i(PortraitFaces.FRAME_CENTER)
		assert_true(not tinted.get_pixelv(c).is_equal_approx(plain.get_pixelv(c)), "the face takes the skin")
		var ring := Vector2i(c.x, c.y - int(PortraitFaces.FRAME_INNER) - 6)
		assert_true(tinted.get_pixelv(ring).is_equal_approx(plain.get_pixelv(ring)), "the stone ring stays")
		Skins.set_skin("default")
		assert_eq(Skins.recolor(art, PortraitFaces.FRAME_CENTER, PortraitFaces.FRAME_INNER), art, "default skin: the picture as drawn"))


func test_hud_portrait_and_faces_follow_the_skin() -> void:
	_with_skin("neon", func() -> void:
		var main: Node = MAIN.instantiate()
		main.play_intro = false
		Engine.get_main_loop().root.add_child(main)
		var portrait: TextureRect = main._hud._portrait
		var art: Texture2D = load(PortraitFaces.HERO_PORTRAIT)
		assert_true(portrait.texture != art, "HUD portrait in the neon skin")
		var neon_face := PortraitFaces.face(&"hero_surprised")
		Skins.set_skin("default")
		assert_eq(portrait.texture, art, "switching back redraws the portrait")
		assert_true(PortraitFaces.face(&"hero_surprised") != neon_face, "the dialogue face follows too")
		main.get_parent().remove_child(main)
		main.free())
