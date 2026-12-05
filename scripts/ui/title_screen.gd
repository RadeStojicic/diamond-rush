extends Control
## Title screen and main menu (one scene, menu_mockup_v2.png). Owner: Developer B.
##   Title: background, logo, tagline, "PRESS ANY KEY" blinking.
##   Any key -> main menu: dark overlay, the buttons slide up and fade in.
## Settings, the NEW GAME confirmation and the login open on top of it; main_flow.gd
## reacts to the signals (NEW GAME, CONTINUE, SHOP, QUIT).
## CONTINUE is the first button (disabled without a saved game). LOG IN / LOG OUT: a guest can
## play everything, an account is needed to buy skins. The banner top left shows who is playing.
## Menu look (temple stone, StoneButton): the column CONTINUE, NEW GAME, SHOP, SETTINGS, QUIT in
## the middle; the PLAYING AS plaque top left and the LOG IN plaque top right, on one line.
## Up / Down moves through the column; Right from it, or Up from its first button, goes to LOG IN.
## CREDITS is a plaque bottom right, mirroring LOG IN (the column is full); Down from the last
## button goes to it.
## Art and placement: assets/ui/main_menu/stone/README.txt. Its 1920 x 1080 numbers are divided
## by 1.5 here (the 1280 x 720 stage).
##
## Until the clean background (title_bg.png) arrives, title_placeholder_full.png is used: logo,
## tagline and both heroes are baked into it, so the animated layers are not drawn.

signal new_game_pressed
signal continue_pressed
signal shop_pressed
signal quit_pressed
signal credits_pressed

const STAGE := Vector2(1280, 720)
const MENU_X := 640.0
const MENU_FIRST_Y := 316.0   # centre of the first button (474 at 1080p)
const MENU_STEP := 79.0       # 118 at 1080p (474, 591, 709, 831, 948)
const MENU_FONT_SIZE := 23    # ~34 at 1080p
const PRESS_Y := 660.0
const BANNER_POS := Vector2(23, 17) / 1.5     # sprite corner; the stone at x 31-398, y 25-133
const LOGIN_POS := Vector2(1514, 17) / 1.5    # the stone at x 1522-1889, same line
const LOGIN_ICON_AT := Vector2(1592 - 1514, 63 - 17) / 1.5   # key, in the plaque
const LOGIN_TEXT_AT := Vector2(1732 - 1514, 75 - 17) / 1.5   # centre of "LOG IN", in the plaque
const PLAQUE_FONT_SIZE := 20  # ~30 at 1080p
const NAME_FONT_SIZE := 24    # "GUEST" ~36 at 1080p
const PLAQUE_SMALL_SIZE := 12 # "PLAYING AS" ~18 at 1080p
## Vines and moss on different corners of different slabs, as in the designer's preview.
const DECOR := {
	"continue": [["vine_corner_a.png", "top_right"]],
	"new_game": [["vine_corner_b.png", "top_left"]],
	"shop": [],
	"settings": [["vine_corner_a.png", "top_right"]],
	"quit": [["moss_patch.png", "bottom"]],
	"login": [["vine_corner_a.png", "top_right"]],
	"credits": [["moss_patch.png", "bottom"]],
	"banner": [],
}
## The menu column, top to bottom (LOG IN is the plaque top right, not in the column).
const COLUMN: Array[String] = ["continue", "new_game", "shop", "settings", "quit"]
const TAGLINE_Y := 210.0
const TAGLINE_COLOR := Color("#B8F0F0")
const LOGO_CENTER := Vector2(640, 120)
const NEW_HERO_FEET := Vector2(515, 570)
const OLD_HERO_FEET := Vector2(780, 570)
const CRACK_COLOR := Color(0.45, 1.0, 1.0)
## The glowing crack through the middle of the picture (title art coordinates).
const CRACK: PackedVector2Array = [
	Vector2(712, 0), Vector2(695, 70), Vector2(706, 140), Vector2(680, 200), Vector2(672, 260),
	Vector2(648, 320), Vector2(662, 380), Vector2(640, 440), Vector2(652, 500), Vector2(630, 560),
	Vector2(648, 620), Vector2(660, 720),
]

enum Mode { PRESS, MENU }

var mode := Mode.PRESS
## Buttons by id (continue, new_game, shop, login, settings, quit). The credits play after the ending.
var buttons: Dictionary = {}

var _stage: Control
var _dim: ColorRect
var _press: Label
var _menu: Control
var _popup: Control = null    # settings / confirm on top
var _blink := 0.0
var _menu_tween: Tween
var _last_focus: Control = null
var _final_art := false
# animated layers (final art only)
var _crack: Line2D
var _flicker_wait := 0.0
var _spark_wait := 0.0
var _sparks: Array[Dictionary] = []   # { sprite, t }
var _heroes: Array[Dictionary] = []   # { rect, frames, t }
var _new_hero: TextureRect = null      # the player's hero: wears the selected skin (the old hero never)
var _logo: TextureRect
var _logo_ghost: TextureRect
var _glitch_wait := 5.0
var _glitch_left := 0.0
var _banner: StoneButton


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP   # nothing behind the title gets clicks
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_final_art = UiKit.menu_art("title_bg.png") != null
	_build()
	Texts.language_changed.connect(func(_l: String) -> void: _update_texts())
	EventBus.skin_changed.connect(_show_skin.unbind(1))   # bought or picked in the shop over the menu


func _build() -> void:
	# picture behind the 1280 x 720 stage on wider screens (darkened copy, cropped)
	var filler := TextureRect.new()
	filler.texture = _background()
	filler.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	filler.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	filler.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	filler.modulate = Color(0.5, 0.5, 0.5)
	filler.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(filler)

	_stage = Control.new()
	_stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage.set_anchors_preset(Control.PRESET_CENTER)
	_stage.offset_left = -STAGE.x / 2
	_stage.offset_right = STAGE.x / 2
	_stage.offset_top = -STAGE.y / 2
	_stage.offset_bottom = STAGE.y / 2
	add_child(_stage)

	var bg := TextureRect.new()
	bg.texture = _background()
	bg.size = STAGE
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage.add_child(bg)

	if _final_art:
		_build_animated_layers()

	_press = UiKit.menu_label("", 20)
	_press.add_theme_font_override(&"font", StoneButton.font())   # the menu font, not the old one
	_press.size = Vector2(STAGE.x, 40)
	_press.position = Vector2(0, PRESS_Y - 20)
	_stage.add_child(_press)

	_dim = ColorRect.new()
	_dim.color = Color(0, 0, 0, 0.45)
	_dim.modulate.a = 0.0
	_dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_dim)

	# the menu sits above the dark overlay, in the stage's coordinates
	_menu = Control.new()
	_menu.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_menu.set_anchors_preset(Control.PRESET_CENTER)
	_menu.offset_left = -STAGE.x / 2
	_menu.offset_right = STAGE.x / 2
	_menu.offset_top = -STAGE.y / 2
	_menu.offset_bottom = STAGE.y / 2
	_menu.visible = false
	add_child(_menu)
	var actions := {
		"continue": continue_pressed.emit,
		"new_game": _on_new_game,
		"shop": shop_pressed.emit,
		"login": _on_login,
		"settings": open_settings,
		"quit": quit_pressed.emit,
		"credits": credits_pressed.emit,
	}
	for id: String in actions:
		var plaque := id == "login" or id == "credits"
		var b := StoneButton.create("", actions[id], "plaque" if plaque else "button", Vector2.ZERO, DECOR.get(id, []))
		b.caption_size = PLAQUE_FONT_SIZE if plaque else MENU_FONT_SIZE
		b.focus_entered.connect(func() -> void: _last_focus = b)
		_menu.add_child(b)
		buttons[id] = b
	var login: StoneButton = buttons["login"]
	login.icon_texture = StoneButton._load("icon_key.png")
	login.icon_at = LOGIN_ICON_AT
	login.caption_center = LOGIN_TEXT_AT
	buttons["login"].shard_sides = [-1]   # at the screen's right edge
	buttons["credits"].shard_sides = [-1]
	buttons["quit"].visible = not OS.has_feature("web")
	_build_banner()
	SaveData.account_changed.connect(_update_texts)
	_update_texts()


func _background() -> Texture2D:
	var final := UiKit.menu_art("title_bg.png")
	return final if final != null else UiKit.menu_art("title_placeholder_full.png")


## Steps 2-6 of the title (only with the clean background): crack glow and sparks, both
## heroes breathing, the logo with its glitch, the tagline.
func _build_animated_layers() -> void:
	_crack = Line2D.new()
	_crack.points = CRACK
	_crack.width = 7.0
	_crack.default_color = CRACK_COLOR
	var add := CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_crack.material = add
	_stage.add_child(_crack)

	_add_hero(["new_hero_title_1.png", "new_hero_title_2.png"], NEW_HERO_FEET)
	_new_hero = _heroes[-1]["rect"] if not _heroes.is_empty() else null
	_show_skin()
	_add_hero(["old_hero_title_192.png", "old_hero_title_192_2.png"], OLD_HERO_FEET)

	var logo_tex := UiKit.menu_art("logo_lost_fragment_big.png")
	_logo_ghost = TextureRect.new()
	_logo_ghost.texture = logo_tex
	_logo_ghost.visible = false
	_stage.add_child(_logo_ghost)
	_logo = TextureRect.new()
	_logo.texture = logo_tex
	_stage.add_child(_logo)
	_place_logo(0.0)

	var tagline := UiKit.menu_label("Only one version can exist.", 22, TAGLINE_COLOR)
	tagline.add_theme_font_override(&"font", StoneButton.font())
	tagline.size = Vector2(STAGE.x, 40)
	tagline.position = Vector2(0, TAGLINE_Y - 20)
	_stage.add_child(tagline)


## The new hero in the selected skin's colours, like in the room and the shop.
func _show_skin() -> void:
	if _new_hero != null:
		_new_hero.material = Skins.get_hero_material()


func _add_hero(files: Array, feet: Vector2) -> void:
	var frames: Array[Texture2D] = []
	for f: String in files:
		var tex := UiKit.menu_art(f)
		if tex != null:
			frames.append(tex)
	if frames.is_empty():
		return
	var rect := TextureRect.new()
	rect.texture = frames[0]
	rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST   # the old hero must stay blocky
	rect.position = feet - Vector2(frames[0].get_width() / 2.0, frames[0].get_height())
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage.add_child(rect)
	_heroes.append({ "rect": rect, "frames": frames, "t": randf() })


func _place_logo(offset_x: float) -> void:
	if _logo == null or _logo.texture == null:
		return
	var s := _logo.texture.get_size()
	_logo.position = LOGO_CENTER - s / 2 + Vector2(offset_x, 0)


func _update_texts() -> void:
	_press.text = Texts.t("menu_press_any_key")
	var ids := { "new_game": "menu_new_game", "continue": "menu_continue", "shop": "menu_shop",
		"login": "menu_logout" if SaveData.is_logged_in() else "menu_login",
		"settings": "menu_settings", "quit": "menu_quit", "credits": "menu_credits" }
	for id: String in ids:
		(buttons[id] as StoneButton).caption = Texts.t(ids[id])
	_banner.small_caption = Texts.t("account_playing_as")
	_banner.caption = _fit(SaveData.username if SaveData.is_logged_in() else Texts.t("account_guest"))


## A long username is cut with "..." so it stays on the plaque.
func _fit(who: String) -> String:
	var fnt := StoneButton.font()
	var room := _banner.size.x - 40.0
	if fnt.get_string_size(who, HORIZONTAL_ALIGNMENT_LEFT, -1, NAME_FONT_SIZE).x <= room:
		return who
	while who.length() > 1 and fnt.get_string_size(who + "...", HORIZONTAL_ALIGNMENT_LEFT, -1, NAME_FONT_SIZE).x > room:
		who = who.left(-1)
	return who + "..."


## Top left of the menu: a stone plaque with "PLAYING AS" and the username, or GUEST.
func _build_banner() -> void:
	_banner = StoneButton.plaque(DECOR["banner"])
	_banner.caption_size = NAME_FONT_SIZE
	_banner.small_size = PLAQUE_SMALL_SIZE
	_banner.position = BANNER_POS
	_menu.add_child(_banner)


# ---------------------------------------------------------------- title <-> menu

## Any key on the title: dark overlay, the buttons slide up 40 px and fade in, one after another.
func open_menu() -> void:
	if mode == Mode.MENU:
		return
	mode = Mode.MENU
	_press.visible = false
	buttons["continue"].disabled = not SaveData.has_progress()
	(buttons["continue"] as StoneButton).refresh()
	_menu.visible = true
	var shown: Array = []
	var y := MENU_FIRST_Y
	for id: String in COLUMN:
		var b: Button = buttons[id]
		if not b.visible:
			continue
		b.position = Vector2(MENU_X - b.size.x / 2, y - b.size.y / 2)
		y += MENU_STEP
		shown.append(b)
	var login: Button = buttons["login"]
	login.position = LOGIN_POS
	var credits: Button = buttons["credits"]
	credits.position = Vector2(LOGIN_POS.x, STAGE.y - LOGIN_POS.y - credits.size.y)   # mirrors LOG IN
	if _menu_tween:
		_menu_tween.kill()
	_menu_tween = create_tween().set_parallel(true)
	_menu_tween.tween_property(_dim, "modulate:a", 1.0, 0.3)
	for plaque: Control in [_banner, login, credits]:
		plaque.modulate.a = 0.0
		_menu_tween.tween_property(plaque, "modulate:a", 1.0, 0.3)
	for i in shown.size():
		var b: Button = shown[i]
		var end_y := b.position.y
		b.position.y = end_y + 40
		b.modulate.a = 0.0
		_menu_tween.tween_property(b, "position:y", end_y, 0.3).set_delay(i * 0.05) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		_menu_tween.tween_property(b, "modulate:a", 1.0, 0.3).set_delay(i * 0.05)
	UiKit.link_focus(shown)
	_link_login(login)
	_link_credits(credits, shown)


## CREDITS sits under the column, bottom right: Down from the last button goes to it; Up or Left
## from it goes back. It keeps the column's wrap-around out of the way (Down from it: stay).
func _link_credits(credits: Button, shown: Array) -> void:
	UiKit.link_focus([credits], true, false)   # its click sound
	if shown.is_empty():
		return
	var last: Button = shown[shown.size() - 1]
	last.focus_neighbor_bottom = last.get_path_to(credits)
	last.focus_next = last.focus_neighbor_bottom
	for side in [&"focus_neighbor_top", &"focus_neighbor_left", &"focus_previous"]:
		credits.set(side, credits.get_path_to(last))
	credits.focus_neighbor_bottom = NodePath(".")
	credits.focus_neighbor_right = NodePath(".")
	credits.focus_next = credits.get_path_to(shown[0])


## LOG IN sits outside the column: Right from any column button, or Up from the first usable one,
## goes to it; Down or Left from it goes back to the first usable button.
func _link_login(login: Button) -> void:
	UiKit.link_focus([login], true, false)   # its click sound
	var usable: Array[Button] = []
	for id: String in COLUMN:
		var b: Button = buttons[id]
		if b.visible and not b.disabled:
			usable.append(b)
	if usable.is_empty():
		return
	for b in usable:
		b.focus_neighbor_right = b.get_path_to(login)
	usable[0].focus_neighbor_top = usable[0].get_path_to(login)
	usable[0].focus_previous = usable[0].focus_neighbor_top
	for side in [&"focus_neighbor_bottom", &"focus_neighbor_left", &"focus_next"]:
		login.set(side, login.get_path_to(usable[0]))
	login.focus_neighbor_top = NodePath(".")     # nothing above or right of it: stay
	login.focus_neighbor_right = NodePath(".")
	login.focus_previous = login.get_path_to(usable[usable.size() - 1])


## Esc in the menu: back to "PRESS ANY KEY".
func close_menu() -> void:
	if mode == Mode.PRESS:
		return
	mode = Mode.PRESS
	if _menu_tween:
		_menu_tween.kill()
	_menu.visible = false
	_press.visible = true
	_blink = 0.0
	_menu_tween = create_tween()
	_menu_tween.tween_property(_dim, "modulate:a", 0.0, 0.3)


## Focus back on the menu (after the shop closes).
func focus() -> void:
	if mode != Mode.MENU or _popup != null:
		return
	if is_instance_valid(_last_focus) and _last_focus.visible and not (_last_focus as Button).disabled:
		_last_focus.grab_focus.call_deferred()
	elif not (buttons["continue"] as Button).disabled:
		buttons["continue"].grab_focus.call_deferred()
	else:
		buttons["new_game"].grab_focus.call_deferred()


func _on_new_game() -> void:
	if not SaveData.has_progress():
		new_game_pressed.emit()
		return
	var dialog := ConfirmDialog.create(Texts.t("confirm_new_game"))
	dialog.answered.connect(func(yes: bool) -> void:
		_popup = null
		if yes:
			new_game_pressed.emit()
		else:
			focus())
	_open_popup(dialog)


## LOG IN opens the login panel; LOG OUT asks first.
func _on_login() -> void:
	if not SaveData.is_logged_in():
		var panel := LoginPanel.new()
		panel.closed.connect(func(_ok: bool) -> void:
			_popup = null
			focus())
		_open_popup(panel)
		return
	var dialog := ConfirmDialog.create(Texts.t("logout_confirm", { "name": SaveData.username }))
	dialog.answered.connect(func(yes: bool) -> void:
		_popup = null
		if yes:
			SaveData.logout()
		focus())
	_open_popup(dialog)


func open_settings() -> void:
	var panel := SettingsPanel.new()
	panel.closed.connect(func() -> void:
		_popup = null
		focus())
	_open_popup(panel)


func _open_popup(popup: Control) -> void:
	_popup = popup
	add_child(popup)


func has_popup() -> bool:
	return _popup != null and is_instance_valid(_popup)


# ---------------------------------------------------------------- input and animation

func _unhandled_input(event: InputEvent) -> void:
	if has_popup() or not is_visible_in_tree():
		return
	var pressed := event.is_pressed() and not event.is_echo()
	if not pressed:
		return
	if mode == Mode.PRESS:
		if event is InputEventKey or event is InputEventJoypadButton or event is InputEventMouseButton:
			if event.is_action(&"toggle_fullscreen"):
				return
			get_viewport().set_input_as_handled()
			Audio.play_sfx(&"confirm")
			open_menu()
	elif event.is_action_pressed(&"pause") or event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		Audio.play_sfx(&"click")
		close_menu()


func _process(delta: float) -> void:
	if mode == Mode.PRESS:
		# 0.6 s on, 0.4 s off
		_blink = fmod(_blink + delta, 1.0)
		_press.modulate.a = 1.0 if _blink < 0.6 else 0.0
	if _final_art:
		_animate(delta)


func _animate(delta: float) -> void:
	# crack glow flickers between 0.6 and 1.0, a new value every 0.05-0.2 s
	_flicker_wait -= delta
	if _flicker_wait <= 0.0:
		_flicker_wait = randf_range(0.05, 0.2)
		_crack.modulate.a = randf_range(0.6, 1.0)
	# 2-4 sparks per second along the crack, 4 frames at 12 fps, once
	_spark_wait -= delta
	if _spark_wait <= 0.0:
		_spark_wait = 1.0 / randf_range(2.0, 4.0)
		_spawn_spark()
	for i in range(_sparks.size() - 1, -1, -1):
		var s: Dictionary = _sparks[i]
		s["t"] += delta
		var frame := int(s["t"] * 12.0)
		var frames: Array = s["frames"]
		if frame >= frames.size():
			(s["sprite"] as Node).queue_free()
			_sparks.remove_at(i)
		else:
			(s["sprite"] as Sprite2D).texture = frames[frame]
	# heroes breathe at 2 fps
	for h in _heroes:
		h["t"] += delta
		var frames: Array = h["frames"]
		(h["rect"] as TextureRect).texture = frames[int(h["t"] * 2.0) % frames.size()]
	# logo glitch: every 4-6 s for 0.15 s, shifted +-6 px with a cyan / magenta copy
	if _logo == null:
		return
	if _glitch_left > 0.0:
		_glitch_left -= delta
		if _glitch_left <= 0.0:
			_place_logo(0.0)
			_logo_ghost.visible = false
		elif Engine.get_process_frames() % 3 == 0:
			_place_logo(randf_range(-6.0, 6.0))
			_logo_ghost.visible = randf() < 0.7
			_logo_ghost.position = _logo.position + Vector2(randf_range(-6.0, 6.0), 0)
			_logo_ghost.modulate = Color(0.2, 1.0, 1.0, 0.6) if randf() < 0.5 else Color(1.0, 0.2, 1.0, 0.6)
	else:
		_glitch_wait -= delta
		if _glitch_wait <= 0.0:
			_glitch_wait = randf_range(4.0, 6.0)
			_glitch_left = 0.15


func _spawn_spark() -> void:
	var frames: Array[Texture2D] = []
	for i in range(1, 5):
		var tex := UiKit.menu_art("spark_%d.png" % i)
		if tex != null:
			frames.append(tex)
	if frames.is_empty():
		return
	var seg := randi() % (CRACK.size() - 1)
	var sprite := Sprite2D.new()
	sprite.texture = frames[0]
	sprite.position = CRACK[seg].lerp(CRACK[seg + 1], randf())
	sprite.rotation = randf() * TAU
	_stage.add_child(sprite)
	_sparks.append({ "sprite": sprite, "frames": frames, "t": 0.0 })
