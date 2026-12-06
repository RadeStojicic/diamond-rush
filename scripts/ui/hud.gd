extends Control
## In-room HUD: stone bar at the top (portrait, lives, fragments, key diamond, room gems, compass)
## and stone restart + pause buttons bottom right (restart = the R key). Art: assets/ui/hud (cut from
## assets/_docs/hud/hud_mockup.png). Owner: Developer B.
## Short messages (message blocks, the snake's lines, hints) go to the stone tablet at the bottom
## (MessageTablet). Lives on a CanvasLayer (screen space), so it does not scroll with the camera.
##
## Animations: the bar slides in on every room; hearts beat (fast when one is left) and a lost
## heart pops off; fragments bump and sparkle, gold when the gate has enough; the key diamond drops
## into its slot and shines; the gem of the current room pulses; the compass needle swings toward
## the exit gate and spins when it opens; the buttons squash on press.

const NOTICE_TIME := 2.0
## Seconds a message-block text stays after the hero steps off the block.
const MESSAGE_LINGER := 0.5
const ART := "res://assets/ui/hud/"
## Bar layout (px in bar.png, 1280 x 160).
const BAR_SIZE := Vector2(1280, 160)
## The bar and the buttons are drawn at this scale (the art is cut at full mockup size).
const HUD_SCALE := 0.75
const BAR_TOP := 6.0
## Gap between the pause button and the screen corner (screen px).
const BUTTON_MARGIN := Vector2(18, 14)
## Gap between the restart button and the pause button (unscaled art px).
const BUTTON_GAP := 14.0
const PORTRAIT_POS := Vector2(28, 11)
const HEART_POS: Array[Vector2] = [Vector2(185, 35), Vector2(253, 35), Vector2(321, 35)]
## The shield bubble round the three hearts (heart_shield.png, bar px): a heart chest found with
## every heart full, the 4th life (lives > 3), lost first.
const SHIELD_POS := Vector2(171, 25)
const SHIELD_COLOR := Color("#8ED6FF")
const FRAGMENT_ICON_POS := Vector2(537, 31)
const FRAGMENT_BOX := Rect2(596, 51, 93, 29)
## Centre and size of the diamond outline on bar.png (57 x 49 px around 735.5, 66.5); the key
## pictures are 96 px with an 80 x 68 diamond in the middle, so 68 px fills the outline.
const KEY_CENTER := Vector2(735.5, 66.5)
const KEY_SIZE := 68.0
const GEM_POS: Array[Vector2] = [Vector2(978, 48), Vector2(1020, 48), Vector2(1064, 48)]
## One gem per room in the room's colour: green jungle, blue ice, yellow tomb (the blue and yellow
## are made from gem_green by make_room_gems.py, so all three have the same cut).
const GEM_FILES: Array[String] = ["gem_green", "gem_room_blue", "gem_room_yellow"]
const NEEDLE_POS := Vector2(1160, 40)
## Seconds from key_collected until the diamond's flight reaches the bar (lift + hold + flight).
const KEY_ARRIVAL := 1.9
## Fallback key pictures when the level gives none (get_key_textures(): the room's key colour).
const KEY_ICON := "res://assets/objects/diamond_blue_big.png"
const KEY_SHINE := "res://assets/objects/diamond_blue_big_shine_%d.png"
const TEXT_COLOR := Color("#ECE2C4")
const TEXT_GOLD := Color("#FFD966")
const OUTLINE := Color("#1E1812")
const GEM_DIM := Color(0.32, 0.32, 0.36)
const BEAT_PERIOD := 1.6
const BEAT_PERIOD_DANGER := 0.55
## Compass needle spring.
const NEEDLE_STIFFNESS := 60.0
const NEEDLE_DAMPING := 7.0

var level: Node = null:  # LevelController (LevelAPI, contract 7.4); set by main_flow.gd
	set = _set_level

var _top: Control
var _bar: TextureRect   # bar.png; its painted fragment crystal is recoloured per room
var _portrait: TextureRect
var _portrait_art: Texture2D   # portrait.png as drawn; the portrait shows it in the hero's skin
var _hearts: Array[TextureRect] = []
var _hearts_empty: Array[TextureRect] = []
var _shield: TextureRect
var _fragment_icon: TextureRect
var _fragment_label: Label
var _key: TextureRect
var _fragment_color := Color("#D9A6FF")  # sparkle colour, follows the room's fragments
var _key_icon: Texture2D = null          # still picture of the room's key diamond
var _key_frames: Array[Texture2D] = []  # its shine frames
var _gems: Array[TextureRect] = []
var _needle: TextureRect
var _buttons: Control
var _pause_button: TextureButton
var _restart_button: TextureButton
var _room_banner: Label
var _notice: Label
var _notice_tween: Tween
var _tablet: MessageTablet

var _room_id := ""
var _collected := 0
var _total := 0
var _lives := 3
var _has_key := false
var _exit_cell := Vector2i(-1, -1)
var _time := 0.0
var _needle_angle := 0.0
var _needle_speed := 0.0
var _needle_spin := 0.0       # extra turns still to spin (exit opened)


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build_bar()
	_build_buttons()

	_room_banner = _label("", 22, TEXT_COLOR)
	_room_banner.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_room_banner.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_room_banner.offset_top = BAR_TOP + BAR_SIZE.y * HUD_SCALE + 4
	_room_banner.modulate.a = 0.0
	add_child(_room_banner)

	_notice = _label("", 30, TEXT_COLOR)
	_notice.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_notice.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_notice.offset_top = BAR_TOP + BAR_SIZE.y * HUD_SCALE + 44
	_notice.modulate.a = 0.0
	add_child(_notice)

	_tablet = MessageTablet.new()
	_tablet.name = "MessageTablet"
	add_child(_tablet)

	EventBus.room_loaded.connect(_on_room_loaded)
	EventBus.skin_changed.connect(_show_skin.unbind(1))
	EventBus.message_shown.connect(func(id: String) -> void: show_message(Texts.t(id), &"note", "msg_" + id))
	# stepping off a message block closes its text soon (MESSAGE_LINGER s)
	EventBus.message_left.connect(func(id: String) -> void: _tablet.dismiss("msg_" + id, MESSAGE_LINGER))
	EventBus.diamond_collected.connect(_on_diamond_collected)
	EventBus.exit_opened.connect(_on_exit_opened)
	EventBus.rewound.connect(_sync_from_level.unbind(1))
	EventBus.room_restarted.connect(_sync_from_level.unbind(1))
	Texts.language_changed.connect(func(_l: String) -> void: _refresh())
	_refresh()


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	_time += delta
	_animate_hearts()
	_animate_needle(delta)
	_animate_gems()
	_animate_key()
	_animate_fragments()


## The portrait in the selected skin's colours (inside its ring), like the hero in the room.
func _show_skin() -> void:
	if _portrait != null:
		_portrait.texture = Skins.recolor(_portrait_art, PortraitFaces.FRAME_CENTER, PortraitFaces.FRAME_INNER)


## While the welcome / controls window is open (main_flow.gd): the restart and pause buttons and the
## room name would sit on the window, so they wait hidden until it closes.
func set_tutorial_open(open: bool) -> void:
	_buttons.visible = not open
	_room_banner.visible = not open


## Short centred message that fades out (exit open, missing level, ...).
func show_notice(text: String, time: float = NOTICE_TIME) -> void:
	_notice.text = text
	if _notice_tween:
		_notice_tween.kill()
	_notice.modulate.a = 1.0
	_notice.pivot_offset = _notice.size / 2
	_notice.scale = Vector2.ONE * 1.3
	_notice_tween = create_tween()
	_notice_tween.tween_property(_notice, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_notice_tween.tween_interval(time)
	_notice_tween.tween_property(_notice, "modulate:a", 0.0, 0.5)


## Queues a message on the stone tablet (see MessageTablet.show_message).
func show_message(text: String, icon: StringName = &"note", tag: String = "", on_done := Callable()) -> void:
	_tablet.show_message(text, icon, tag, on_done)


func tablet() -> MessageTablet:
	return _tablet


## Text of the fragment counter ("" in a room without fragments).
func fragment_text() -> String:
	return _fragment_label.text if _fragment_label.visible else ""


## Whether the shield round the hearts is shown (for tests).
func shield_shown() -> bool:
	return _shield.visible


## Hearts shown full (for tests).
func lives_shown() -> int:
	var n := 0
	for h in _hearts:
		if h.visible:
			n += 1
	return n


func has_key_shown() -> bool:
	return _key.visible


# ---------------------------------------------------------------- level

func _set_level(value: Node) -> void:
	level = value
	if level == null:
		return
	if level.has_signal("gate_locked") and not level.gate_locked.is_connected(_on_gate_locked):
		level.gate_locked.connect(_on_gate_locked)
	if level.has_signal("dialog_requested") and not level.dialog_requested.is_connected(_on_dialog_requested):
		level.dialog_requested.connect(_on_dialog_requested)
	if level.has_signal("lives_changed") and not level.lives_changed.is_connected(_on_lives_changed):
		level.lives_changed.connect(_on_lives_changed)
	if level.has_signal("key_collected") and not level.key_collected.is_connected(_on_key_collected):
		level.key_collected.connect(_on_key_collected)


## Who says a story line, with which face (PortraitFaces); lines not listed show the snake icon.
const DIALOG_FACES := {
	"r2_old_hero_0": &"hero_surprised",
	"r2_old_hero_1": &"old_hero_cold",
	"r2_old_hero_2": &"hero_sad",
	"r2_thaw_1": &"old_hero_grey",
}
## Lines said with a small icon in the snake's place instead of a big face (message_tablet ICONS).
const DIALOG_ICONS := {
	"r3_old_hero_start": &"old_hero",
}


## The level waits until dialog_finished(): one tablet message per line, with the speaker's face,
## each waiting for Enter (ENTER prompt, "1/3" page count) so the player knows how to go on.
func _on_dialog_requested(lines: PackedStringArray) -> void:
	for i in lines.size():
		var last := i == lines.size() - 1
		var done := _finish_dialog if last else Callable()
		var page := "%d/%d" % [i + 1, lines.size()] if lines.size() > 1 else ""
		var face: StringName = DIALOG_FACES.get(lines[i], &"")
		var text: String = level.get_text(lines[i]) if level != null and level.has_method("get_text") else Texts.t(lines[i])
		if face != &"":
			_tablet.show_line(text, face, done, true, page)
		else:
			_tablet.show_message(text, DIALOG_ICONS.get(lines[i], &"snake"), "", done, true, page)


func _finish_dialog() -> void:
	if level != null and level.has_method("dialog_finished"):
		level.dialog_finished()


## Walked into the closed gate: the missing parts of the bar shake.
func _on_gate_locked(fragments_missing: int, key_missing: bool) -> void:
	var id := "hint_gate_both" if fragments_missing > 0 and key_missing else ("hint_gate_key" if key_missing else "hint_gate_fragments")
	show_message(Texts.t(id, { "n": fragments_missing }), &"warning", "gate")
	if fragments_missing > 0:
		_wiggle(_fragment_label)
	if key_missing:
		_flash_key_slot()


func _on_room_loaded(room_id: String) -> void:
	_room_id = room_id
	_tablet.clear()
	_exit_cell = _find_exit()
	_needle_spin = 0.0
	_load_key_art()
	_load_fragment_art()
	_sync_from_level(true)
	_slide_in()


func _on_diamond_collected(_cell: Vector2i, collected: int, total: int) -> void:
	var reached := collected >= total and _collected < total
	_collected = collected
	_total = total
	_refresh()
	_bump(_fragment_icon, 1.45)
	_bump(_fragment_label, 1.3)
	_bump(_portrait, 1.08)
	_sparkle(FRAGMENT_ICON_POS + _fragment_icon.size / 2, _fragment_color, 8)
	if reached:
		_sparkle(FRAGMENT_BOX.get_center(), TEXT_GOLD, 16)


func _on_lives_changed(lives: int) -> void:
	var before := _lives
	_lives = lives
	var hearts := _hearts.size()
	if lives < before:
		_hurt()
		if before > hearts and lives <= hearts:
			_break_shield()
		for i in range(lives, mini(before, hearts)):
			_break_heart(i)
	elif lives > before:
		for i in range(before, mini(lives, hearts)):
			_hearts[i].visible = true
			_bump(_hearts[i], 1.5)
			_sparkle(HEART_POS[i] + _hearts[i].size / 2, Color("#FF7A7A"), 6)
		if lives > hearts and before <= hearts:
			_raise_shield()


func _on_key_collected(_cell: Vector2i) -> void:
	if _has_key:
		return
	_has_key = true
	# the hero lifts the diamond over his head first; it drops into the slot when its flight lands
	_key.visible = true
	_key.scale = Vector2.ONE * 2.2
	_key.modulate = Color(3, 3, 3, 0)
	var tw := create_tween().set_parallel(true)
	tw.tween_property(_key, "scale", Vector2.ONE, 0.45).set_delay(KEY_ARRIVAL).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	tw.tween_property(_key, "modulate", Color.WHITE, 0.45).set_delay(KEY_ARRIVAL)
	tw.chain().tween_callback(func() -> void:
		_sparkle(KEY_CENTER, Color("#9EE7FF"), 14)
		_bump(_portrait, 1.1))


func _on_exit_opened(_cell: Vector2i) -> void:
	show_notice(Texts.t("hud_exit_open"))
	_needle_spin = TAU * 2.0
	_needle.modulate = Color(1.6, 1.4, 0.7)
	create_tween().tween_property(_needle, "modulate", Color.WHITE, 1.6)


func _sync_from_level(snap := false) -> void:
	if level != null and level.has_method("get_diamonds"):
		var d: Vector2i = level.get_diamonds()
		_collected = d.x
		_total = d.y
		# The goal is the fragments that open the gate (room1: 15 of 18), the same number the
		# diamond_collected event carries.
		var sim = level.get("state")
		if sim != null:
			if sim.has_method("needed"):
				_total = sim.needed()
			_has_key = bool(sim.get("has_key"))
		var lives = level.get("lives")
		if lives != null:
			_lives = int(lives)
	_key.visible = _has_key
	_key.scale = Vector2.ONE
	_key.modulate = Color.WHITE
	for i in _hearts.size():
		_hearts[i].visible = i < _lives
		_hearts[i].modulate = Color.WHITE
	_shield.visible = _lives > _hearts.size()
	_shield.scale = Vector2.ONE
	_shield.modulate = Color.WHITE
	if snap:
		_needle_angle = _target_angle()
		_needle_speed = 0.0
	_refresh()


func _refresh() -> void:
	# spare fragments (room 1 has 18, room 2 has 16 for 15 needed) do not count past the gate's number
	_fragment_label.text = "%d / %d" % [mini(_collected, _total), _total]
	_fragment_label.visible = _total > 0
	var n := Consts.ROOMS.find(_room_id) + 1
	_room_banner.text = Texts.t("hud_room", { "n": n, "name": Texts.t("room_name_" + _room_id) }) if n > 0 else ""


func _find_exit() -> Vector2i:
	var sim = level.get("state") if level != null else null
	if sim == null:
		return Vector2i(-1, -1)
	var floors: PackedByteArray = sim.floors
	for i in floors.size():
		if floors[i] == SimTypes.Floor.EXIT:
			return sim.cell_at(i)
	return Vector2i(-1, -1)


# ---------------------------------------------------------------- building

func _build_bar() -> void:
	# fixed, scaled anchor at the top centre; _top inside it slides and shakes
	var anchor := Control.new()
	anchor.mouse_filter = Control.MOUSE_FILTER_IGNORE
	anchor.set_anchors_preset(Control.PRESET_CENTER_TOP)
	anchor.offset_left = -BAR_SIZE.x * HUD_SCALE / 2
	anchor.offset_right = anchor.offset_left + BAR_SIZE.x
	anchor.offset_top = BAR_TOP
	anchor.offset_bottom = BAR_TOP + BAR_SIZE.y
	anchor.scale = Vector2.ONE * HUD_SCALE
	add_child(anchor)
	_top = Control.new()
	_top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_top.size = BAR_SIZE
	anchor.add_child(_top)
	_bar = _art("bar", Vector2.ZERO)
	_top.add_child(_bar)
	_portrait = _art("portrait", PORTRAIT_POS)
	_portrait_art = _portrait.texture
	_show_skin()
	_top.add_child(_portrait)
	for i in HEART_POS.size():
		var empty := _art("heart_empty_%d" % (i + 1), HEART_POS[i])
		_top.add_child(empty)
		_hearts_empty.append(empty)
		var full := _art("heart_%d" % (i + 1), HEART_POS[i])
		_top.add_child(full)
		_hearts.append(full)
	_shield = _art("heart_shield", SHIELD_POS)
	_shield.visible = false
	_top.add_child(_shield)
	_fragment_icon = _art("fragment_icon", FRAGMENT_ICON_POS)
	_top.add_child(_fragment_icon)
	_fragment_label = _label("", 20, TEXT_COLOR)
	_fragment_label.position = FRAGMENT_BOX.position
	_fragment_label.size = FRAGMENT_BOX.size
	_top.add_child(_fragment_label)

	_key = TextureRect.new()
	_key.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_key.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_key.size = Vector2(KEY_SIZE, KEY_SIZE)
	_key.position = KEY_CENTER - _key.size / 2
	_key.pivot_offset = _key.size / 2
	_key.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_key.visible = false
	_top.add_child(_key)
	_load_key_art()
	_load_fragment_art()

	for i in GEM_POS.size():
		var gem := _art(GEM_FILES[i], GEM_POS[i])
		_top.add_child(gem)
		_gems.append(gem)
	_needle = _art("compass_needle", NEEDLE_POS)
	_needle.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR   # it turns: smooth edges
	_top.add_child(_needle)


func _build_buttons() -> void:
	_buttons = Control.new()
	_buttons.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_buttons.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)   # slides down as a whole
	add_child(_buttons)
	# scaled around the bottom-right corner of the screen
	var corner := Control.new()
	corner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	corner.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	corner.scale = Vector2.ONE * HUD_SCALE
	_buttons.add_child(corner)
	_pause_button = _button(corner, "button_pause", func() -> void:
		_press_anim(_pause_button)
		var press := InputEventAction.new()
		press.action = &"pause"
		press.pressed = true
		Input.parse_input_event(press)
		var release := InputEventAction.new()
		release.action = &"pause"
		Input.parse_input_event(release))
	# in the corner (unscaled px, from the corner)
	_pause_button.position = -BUTTON_MARGIN / HUD_SCALE - _pause_button.size
	# restart the room (same as the R key) just left of it
	_restart_button = _button(corner, "button_restart", func() -> void:
		_press_anim(_restart_button)
		_send_action(&"restart_room"))
	_restart_button.position = _pause_button.position - Vector2(_restart_button.size.x + BUTTON_GAP, 0) \
		+ Vector2(0, _pause_button.size.y - _restart_button.size.y)


## The button does what its key does: a press and a release of `action`.
func _send_action(action: StringName) -> void:
	var press := InputEventAction.new()
	press.action = action
	press.pressed = true
	Input.parse_input_event(press)
	var release := InputEventAction.new()
	release.action = action
	Input.parse_input_event(release)


func _art(file: String, pos: Vector2) -> TextureRect:
	var t := TextureRect.new()
	var path := ART + file + ".png"
	t.texture = load(path) if ResourceLoader.exists(path) else null
	t.position = pos
	if t.texture != null:
		t.size = t.texture.get_size()
	t.pivot_offset = t.size / 2
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return t


func _button(parent: Control, file: String, on_pressed: Callable) -> TextureButton:
	var b := TextureButton.new()
	var path := ART + file + ".png"
	b.texture_normal = load(path) if ResourceLoader.exists(path) else null
	var size := b.texture_normal.get_size() if b.texture_normal != null else Vector2(96, 96)
	b.size = size
	b.pivot_offset = b.size / 2
	b.focus_mode = Control.FOCUS_NONE   # arrows keep moving the hero
	b.mouse_filter = Control.MOUSE_FILTER_STOP
	b.pressed.connect(func() -> void:
		Audio.play_sfx(&"click")
		on_pressed.call())
	b.mouse_entered.connect(func() -> void:
		create_tween().tween_property(b, "modulate", Color(1.25, 1.25, 1.15), 0.1))
	b.mouse_exited.connect(func() -> void:
		create_tween().tween_property(b, "modulate", Color.WHITE, 0.15))
	b.button_down.connect(func() -> void: b.scale = Vector2(1.08, 0.88))
	b.button_up.connect(func() -> void:
		create_tween().tween_property(b, "scale", Vector2.ONE, 0.2).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT))
	parent.add_child(b)
	return b


func _label(text: String, size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_override(&"font", UiKit.pixel_font())
	l.add_theme_font_size_override(&"font_size", size)
	l.add_theme_color_override(&"font_color", color)
	l.add_theme_color_override(&"font_outline_color", OUTLINE)
	l.add_theme_constant_override(&"outline_size", 4)
	return l


# ---------------------------------------------------------------- animation

## Bar drops in from above, buttons rise from below, the room name fades in under the bar.
func _slide_in() -> void:
	_top.position = Vector2(0, -BAR_SIZE.y - BAR_TOP / HUD_SCALE)
	_buttons.position.y = 140.0
	var tw := create_tween().set_parallel(true).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(_top, "position:y", 0.0, 0.55).set_delay(0.15)
	tw.tween_property(_buttons, "position:y", 0.0, 0.45).set_delay(0.35)
	if _room_banner.text.is_empty():
		return
	var banner := create_tween()
	_room_banner.modulate.a = 0.0
	banner.tween_interval(0.6)
	banner.tween_property(_room_banner, "modulate:a", 1.0, 0.4)
	banner.tween_interval(2.2)
	banner.tween_property(_room_banner, "modulate:a", 0.0, 0.6)


func _animate_hearts() -> void:
	var danger := _lives == 1
	var period := BEAT_PERIOD_DANGER if danger else BEAT_PERIOD
	for i in _hearts.size():
		var h := _hearts[i]
		if not h.visible:
			continue
		# a quick double thump, each heart a bit after the one before it
		var t := fposmod(_time / period - i * 0.12, 1.0)
		var k := maxf(0.0, sin(t * TAU * 2.0)) * (1.0 if t < 0.5 else 0.0)
		h.scale = Vector2.ONE * (1.0 + k * (0.14 if danger else 0.07))
		h.modulate = Color(1.0 + k * 0.6, 1.0, 1.0) if danger else Color.WHITE
	if _shield.visible and _shield.scale == Vector2.ONE:
		_shield.modulate.a = 0.82 + sin(_time * 3.0) * 0.18   # it shimmers


func _animate_needle(delta: float) -> void:
	if _needle_spin > 0.0:
		var step := minf(_needle_spin, delta * TAU * 2.5)
		_needle_spin -= step
		_needle_angle += step
		_needle_speed = 0.0
	else:
		var target := _target_angle() + sin(_time * 1.7) * 0.05   # it never sits perfectly still
		var diff := wrapf(target - _needle_angle, -PI, PI)
		_needle_speed += (diff * NEEDLE_STIFFNESS - _needle_speed * NEEDLE_DAMPING) * delta
		_needle_angle += _needle_speed * delta
	_needle.rotation = _needle_angle


## Up = 0; points from the hero to the exit gate.
func _target_angle() -> float:
	var sim = level.get("state") if level != null else null
	if sim == null or _exit_cell.x < 0:
		return sin(_time * 0.6) * 0.6   # no exit: it wanders
	var d := Vector2(_exit_cell - (sim.hero.cell as Vector2i))
	return 0.0 if d == Vector2.ZERO else atan2(d.x, -d.y)


func _animate_gems() -> void:
	var current := Consts.ROOMS.find(_room_id)
	for i in _gems.size():
		var g := _gems[i]
		if i < current:
			# rooms already done: bright, a twinkle now and then
			var tw := maxf(0.0, sin(_time * 2.3 + i * 2.1)) ** 12
			g.modulate = Color(1, 1, 1) * (1.0 + tw * 0.8)
			g.scale = Vector2.ONE
		elif i == current:
			var p := 0.5 + 0.5 * sin(_time * 3.0)
			g.modulate = Color(1, 1, 1) * (0.85 + p * 0.55)
			g.scale = Vector2.ONE * (1.0 + p * 0.08)
		else:
			g.modulate = GEM_DIM
			g.scale = Vector2.ONE


func _animate_key() -> void:
	if not _key.visible or _key_frames.is_empty():
		return
	# the shine sweeps over the diamond every 2.5 s
	var t := fposmod(_time, 2.5)
	var frame := int(t / 0.08)
	if frame < _key_frames.size():
		_key.texture = _key_frames[frame]
	else:
		_key.texture = _key_icon


## Key pictures in the room's key colour (red in the Ice Hall), else the blue files.
func _load_key_art() -> void:
	var textures: Array[Texture2D] = []
	if level != null and level.has_method("get_key_textures"):
		textures = level.get_key_textures()
	if textures.is_empty():
		for path in [KEY_ICON] + Array(range(1, 5)).map(func(i: int) -> String: return KEY_SHINE % i):
			if ResourceLoader.exists(path):
				textures.append(load(path))
	_key_icon = textures[0] if not textures.is_empty() else null
	_key_frames = textures.slice(1)
	if _key != null:
		_key.texture = _key_icon


## Test helper: the picture the key slot shows when still.
func key_texture() -> Texture2D:
	return _key_icon


## The bar's fragment icon recoloured to the room's fragments (get_fragment_texture()): same
## shape, their hue and saturation. bar.png has the same crystal painted under the icon, so that
## spot of the bar is recoloured too. Room 1 keeps the purple pictures as drawn.
func _load_fragment_art() -> void:
	var path := ART + "fragment_icon.png"
	var bar_path := ART + "bar.png"
	if _fragment_icon == null or not ResourceLoader.exists(path):
		return
	var base := load(path) as Texture2D
	_fragment_icon.texture = base
	if _bar != null and ResourceLoader.exists(bar_path):
		_bar.texture = load(bar_path)
	_fragment_color = Color("#D9A6FF")
	var room_tex: Texture2D = null
	if level != null and level.has_method("get_fragment_texture"):
		room_tex = level.get_fragment_texture()
	if room_tex == null:
		return
	var icon := base.get_image()
	icon.decompress()
	icon.convert(Image.FORMAT_RGBA8)
	var have := UiKit.main_colour(icon)
	var want := UiKit.main_colour(room_tex.get_image())
	if have.a == 0.0 or want.a == 0.0:
		return
	var hue_shift := want.h - have.h
	var sat_ratio := want.s / maxf(have.s, 0.01)
	_fragment_color = Color.from_hsv(want.h, want.s * 0.45, 1.0)
	if absf(wrapf(hue_shift, -0.5, 0.5)) < 0.03:
		return   # already the right colour
	UiKit.recolour(icon, Rect2i(Vector2i.ZERO, icon.get_size()), want.h, sat_ratio, -1.0)
	_fragment_icon.texture = ImageTexture.create_from_image(icon)
	if _bar != null and _bar.texture != null:
		var bar := _bar.texture.get_image()
		bar.decompress()
		bar.convert(Image.FORMAT_RGBA8)
		# only the crystal's purples and pinks; the olive bar around it keeps its colour
		var spot := Rect2i(Vector2i(FRAGMENT_ICON_POS) - Vector2i(6, 6), icon.get_size() + Vector2i(12, 12))
		UiKit.recolour(bar, spot, want.h, sat_ratio, have.h)
		_bar.texture = ImageTexture.create_from_image(bar)


## Test helper: the sparkle colour of the fragment icon (follows the room's fragments).
func fragment_colour() -> Color:
	return _fragment_color


func _animate_fragments() -> void:
	var done := _total > 0 and _collected >= _total
	if done:
		var p := 0.5 + 0.5 * sin(_time * 4.0)
		_fragment_label.add_theme_color_override(&"font_color", TEXT_COLOR.lerp(TEXT_GOLD, 0.6 + p * 0.4))
		_fragment_icon.modulate = Color(1, 1, 1) * (1.0 + p * 0.35)
	else:
		_fragment_label.add_theme_color_override(&"font_color", TEXT_COLOR)
		_fragment_icon.modulate = Color.WHITE


## A heart flies off: red copy pops up, spins away and fades; the stone heart stays.
func _break_heart(i: int) -> void:
	var h := _hearts[i]
	h.visible = false
	var ghost := TextureRect.new()
	ghost.texture = h.texture
	ghost.position = HEART_POS[i]
	ghost.size = h.size
	ghost.pivot_offset = h.size / 2
	ghost.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_top.add_child(ghost)
	var tw := create_tween().set_parallel(true)
	tw.tween_property(ghost, "scale", Vector2.ONE * 1.6, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(ghost, "position:y", ghost.position.y + 70, 0.6).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_property(ghost, "rotation", 0.9, 0.6)
	tw.tween_property(ghost, "modulate", Color(2, 0.6, 0.6, 0), 0.6)
	tw.chain().tween_callback(ghost.queue_free)
	_sparkle(HEART_POS[i] + h.size / 2, Color("#FF5050"), 10)


## The shield appears round the hearts: it pops in bright and settles, sparkling.
func _raise_shield() -> void:
	_shield.visible = true
	_shield.scale = Vector2.ONE * 1.35
	_shield.modulate = Color(2.5, 2.5, 2.5, 0.0)
	var tw := create_tween().set_parallel(true)
	tw.tween_property(_shield, "scale", Vector2.ONE, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(_shield, "modulate", Color.WHITE, 0.45)
	var centre := SHIELD_POS + _shield.size / 2
	_sparkle(centre, SHIELD_COLOR, 18)
	for i in _hearts.size():
		_bump(_hearts[i], 1.2)


## The shield takes the hit: it flashes, swells and fades away; the hearts stay full.
func _break_shield() -> void:
	_shield.visible = false
	var ghost := TextureRect.new()
	ghost.texture = _shield.texture
	ghost.position = SHIELD_POS
	ghost.size = _shield.size
	ghost.pivot_offset = _shield.size / 2
	ghost.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ghost.modulate = Color(2.5, 2.5, 2.5)
	_top.add_child(ghost)
	var tw := create_tween().set_parallel(true)
	tw.tween_property(ghost, "scale", Vector2.ONE * 1.5, 0.4).set_ease(Tween.EASE_OUT)
	tw.tween_property(ghost, "modulate", Color(1.5, 2, 2.5, 0), 0.4)
	tw.chain().tween_callback(ghost.queue_free)
	_sparkle(SHIELD_POS + _shield.size / 2, SHIELD_COLOR, 22)


## The bar shakes and the portrait flashes red.
func _hurt() -> void:
	var tw := create_tween()
	for k in 6:
		tw.tween_property(_top, "position:x", (8.0 if k % 2 == 0 else -8.0) * (1.0 - k / 6.0), 0.04)
	tw.tween_property(_top, "position:x", 0.0, 0.04)
	_portrait.modulate = Color(2.2, 0.5, 0.5)
	create_tween().tween_property(_portrait, "modulate", Color.WHITE, 0.5)


func _flash_key_slot() -> void:
	if _key.visible:
		return
	var ring := ColorRect.new()
	ring.color = Color(0.6, 0.9, 1.0, 0.0)
	ring.size = Vector2(KEY_SIZE, KEY_SIZE) * 1.2
	ring.position = KEY_CENTER - ring.size / 2
	ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_top.add_child(ring)
	var tw := create_tween()
	for k in 3:
		tw.tween_property(ring, "color:a", 0.45, 0.1)
		tw.tween_property(ring, "color:a", 0.0, 0.15)
	tw.tween_callback(ring.queue_free)


func _press_anim(b: Control) -> void:
	b.scale = Vector2(1.1, 0.86)
	create_tween().tween_property(b, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)


func _bump(node: Control, amount: float = 1.25) -> void:
	node.pivot_offset = node.size / 2
	var tw := create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(node, "scale", Vector2.ONE * amount, 0.08)
	tw.tween_property(node, "scale", Vector2.ONE, 0.25)


func _wiggle(node: Control) -> void:
	node.pivot_offset = node.size / 2
	var tw := create_tween()
	for k in 4:
		tw.tween_property(node, "rotation", 0.12 if k % 2 == 0 else -0.12, 0.05)
	tw.tween_property(node, "rotation", 0.0, 0.05)


## Little stars bursting from `at` (bar coordinates).
func _sparkle(at: Vector2, color: Color, count: int) -> void:
	for k in count:
		var s := ColorRect.new()
		var size := randf_range(3.0, 6.0)
		s.size = Vector2(size, size)
		s.pivot_offset = s.size / 2
		s.position = at - s.size / 2
		s.color = color.lightened(randf() * 0.4)
		s.rotation = PI / 4
		s.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_top.add_child(s)
		var dir := Vector2.from_angle(TAU * k / count + randf() * 0.5)
		var dist := randf_range(26.0, 54.0)
		var tw := create_tween().set_parallel(true)
		tw.tween_property(s, "position", s.position + dir * dist, 0.5).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_property(s, "scale", Vector2.ZERO, 0.5).set_delay(0.15)
		tw.chain().tween_callback(s.queue_free)
