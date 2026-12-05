class_name MessageTablet
extends Control
## Carved stone tablet at the bottom of the screen for short messages (README_TABLET.md):
## message blocks, the friendly snake's lines, hints and warnings, fragment pickups.
## Owner: Developer B. Lives on the HUD CanvasLayer (screen space, base 1280 x 720).
##
## show_message(): the tablet slides up from below the screen (0.25 s), the text types in
## (40 letters/s, soft "tick"), stays 2.5 s or until Enter / Space / click, then slides down.
## Messages wait in a queue, never two at once; with no message the tablet is hidden.
## A story line that holds the hero (show_message(..., wait = true)) shows a blinking ENTER prompt
## and stays until the player presses Enter / Space / click (no timer), so it can not be missed.
## A message with more queued behind it waits for Enter the same way (no page count), so a stack
## of messages is read one by one instead of rushing past.

## Emitted when a message has slid away (its `tag`, "" if none).
signal message_finished(tag: String)

const ART_DIR := "res://assets/ui/message_tablet/"
const TABLET_SIZE := Vector2(920, 112)
const BOTTOM_GAP := 16.0
## Icon and text inside the tablet (screen (224, 632) and x = 272 with the tablet at (180, 592)).
const ICON_POS := Vector2(44, 40)
const TEXT_X := 92.0
const TEXT_WIDTH := 760.0
const FONT_SIZE := 20
const TEXT_COLOR := Color("#ECE2C4")
const OUTLINE_COLOR := Color("#1E1812")
const OUTLINE_SIZE := 4  # 2 px on each side
const SLIDE_TIME := 0.25
const LETTERS_PER_SECOND := 40.0
const HOLD_TIME := 2.5
## Prompt of a story line, right side of the tablet: "1/3" [ENTER] > (key cap, bobbing arrow).
const PROMPT_GOLD := Color("#F2D27A")
const PROMPT_DIM := Color("#B8AC8C")
const PROMPT_KEY_BG := Color("#2B241B")
const PROMPT_KEY_BORDER := Color("#C9A54A")
const PROMPT_RIGHT := 44.0       # gap from the tablet's right edge (clear of the carved ring)
const PROMPT_TEXT_ROOM := 150.0  # the text gets this much narrower while the prompt shows
const PROMPT_BLINK := 1.2        # soft pulses per second
const PROMPT_BOB_PX := 3.0
## Icon names: msg_icon_<name>.png.
const ICONS: Array[StringName] = [&"snake", &"warning", &"note", &"fragment", &"old_hero"]
## Story lines with a speaker (show_line): a big face sticks out of the tablet's left end and the
## text moves right. The face moves by its mood (PortraitFaces.mood): surprised jumps with a "!",
## sad droops, cold shivers, happy bobs; the text types faster or slower to match.
const FACE_SIZE := 132.0
const FACE_POS := Vector2(-14, -46)
const FACE_TEXT_X := 136.0
const MOOD_LETTERS := { "surprised": 60.0, "sad": 34.0, "cold": 32.0, "happy": 50.0, "grey": 46.0 }
const MOOD_EMOTE := { "surprised": "!", "sad": "...", "cold": "..." }

enum Phase { HIDDEN, SLIDING_IN, TYPING, HOLDING, SLIDING_OUT }

var _queue: Array[Dictionary] = []  # { text, icon, tag, on_done }
var _current: Dictionary = {}
var _phase := Phase.HIDDEN
var _typed := 0.0
var _hold := 0.0
var _tween: Tween
var _holder: Control
var _panel: TextureRect
var _icon: TextureRect
var _label: Label
var _icons: Dictionary = {}  # StringName -> Texture2D
var _face: TextureRect
var _emote: Label
var _mood := ""
var _mood_time := 0.0
var _face_tween: Tween
var _prompt: HBoxContainer
var _prompt_page: Label
var _prompt_key: PanelContainer
var _prompt_arrow: Label
var _blink := 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	process_mode = Node.PROCESS_MODE_PAUSABLE  # freezes with the game while paused
	for icon in ICONS:
		var path := ART_DIR + "msg_icon_%s.png" % icon
		if ResourceLoader.exists(path):
			_icons[icon] = load(path)

	# bottom-centre slot of the tablet; the panel slides inside it
	_holder = Control.new()
	_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_holder.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_holder.offset_left = -TABLET_SIZE.x / 2
	_holder.offset_right = TABLET_SIZE.x / 2
	_holder.offset_top = -TABLET_SIZE.y - BOTTOM_GAP
	_holder.offset_bottom = -BOTTOM_GAP
	add_child(_holder)

	_panel = TextureRect.new()
	_panel.texture = load(ART_DIR + "message_tablet.png") if ResourceLoader.exists(ART_DIR + "message_tablet.png") else null
	_panel.size = TABLET_SIZE
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_holder.add_child(_panel)

	_icon = TextureRect.new()
	_icon.position = ICON_POS
	_icon.size = Vector2(32, 32)
	_panel.add_child(_icon)

	_label = Label.new()
	_label.position = Vector2(TEXT_X, 0)
	_label.size = Vector2(TEXT_WIDTH, TABLET_SIZE.y)
	_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_label.max_lines_visible = 2
	_label.visible_characters_behavior = TextServer.VC_CHARS_AFTER_SHAPING  # wrap as the full text
	_label.add_theme_font_override(&"font", UiKit.pixel_font())
	_label.add_theme_font_size_override(&"font_size", FONT_SIZE)
	_label.add_theme_color_override(&"font_color", TEXT_COLOR)
	_label.add_theme_color_override(&"font_outline_color", OUTLINE_COLOR)
	_label.add_theme_constant_override(&"outline_size", OUTLINE_SIZE)
	_panel.add_child(_label)

	_face = TextureRect.new()
	_face.size = Vector2(FACE_SIZE, FACE_SIZE)
	_face.position = FACE_POS
	_face.pivot_offset = _face.size * Vector2(0.5, 0.9)
	_face.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_face.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_face.visible = false
	_panel.add_child(_face)
	_emote = UiKit.menu_label("", 56, UiKit.ACCENT)
	_emote.size = Vector2(110, 64)
	_emote.pivot_offset = _emote.size / 2
	_emote.position = FACE_POS + Vector2(FACE_SIZE - 50, -34)
	_emote.visible = false
	_panel.add_child(_emote)
	_build_prompt()
	_hide_now()


## Queues a message. `icon`: snake, warning, note or fragment. A message with a `tag` that is
## showing or waiting is updated instead of queued again (e.g. "Fragment 6 / 15" replaces
## "Fragment 5 / 15"). `on_done` runs when this message has slid away. `wait`: a story line that
## holds the hero: ENTER prompt, stays until the player moves on; `page` (e.g. "1/3") shows beside it.
func show_message(text: String, icon: StringName = &"note", tag: String = "", on_done := Callable(), wait := false, page := "") -> void:
	if not tag.is_empty():
		if _current.get("tag", "") == tag and _phase != Phase.SLIDING_OUT:
			_current["text"] = text
			_label.text = text
			_label.visible_characters = -1
			_typed = 1e6  # no typing again for an update
			_phase = Phase.HOLDING if _phase == Phase.TYPING else _phase
			_hold = _hold_time()
			return
		for entry in _queue:
			if entry["tag"] == tag:
				entry["text"] = text
				return
	_queue.append({ "text": text, "icon": icon, "tag": tag, "on_done": on_done, "face": &"", "wait": wait, "page": page })
	if _phase == Phase.HIDDEN:
		_next()


## Queues a story line said by `face` (PortraitFaces id, e.g. hero_surprised, old_hero_cold).
## `wait` and `page` as in show_message.
func show_line(text: String, face: StringName, on_done := Callable(), wait := false, page := "") -> void:
	_queue.append({ "text": text, "icon": &"", "tag": "", "on_done": on_done, "face": face, "wait": wait, "page": page })
	if _phase == Phase.HIDDEN:
		_next()


## Face id of the line on the tablet (&"" for plain messages).
func current_face() -> StringName:
	return _current.get("face", &"") if is_showing() else &""


## Closes the message with `tag` soon: if it is showing, it stays at most `linger` seconds
## more (whole text shown), then slides down; if it is still waiting, it is dropped.
## Used when the hero steps off a message block.
func dismiss(tag: String, linger: float = 0.5) -> void:
	if tag.is_empty():
		return
	for i in range(_queue.size() - 1, -1, -1):
		if _queue[i]["tag"] == tag:
			_queue.remove_at(i)
	if _current.get("tag", "") != tag:
		return
	_current["dismissed"] = true
	match _phase:
		Phase.SLIDING_IN, Phase.TYPING:
			_label.visible_characters = -1
			_phase = Phase.HOLDING
			_hold = linger
		Phase.HOLDING:
			_hold = minf(_hold, linger)


## Drops every message without running their callbacks (new room).
func clear() -> void:
	_queue.clear()
	_current = {}
	_hide_now()


func is_showing() -> bool:
	return _phase != Phase.HIDDEN


## Text on the tablet now ("" when hidden).
func current_text() -> String:
	return str(_current.get("text", "")) if is_showing() else ""


func queued_count() -> int:
	return _queue.size()


## Enter / Space / click: show the whole text, or close the tablet if it is already shown.
func skip() -> void:
	match _phase:
		Phase.SLIDING_IN, Phase.TYPING:
			_label.visible_characters = -1
			_phase = Phase.HOLDING
			_hold = _hold_time()
		Phase.HOLDING:
			if _prompt.visible:
				_press_key()
			_slide_out()


func _unhandled_input(event: InputEvent) -> void:
	if _phase == Phase.HIDDEN or _phase == Phase.SLIDING_OUT or not event.is_pressed() or event.is_echo():
		return
	var mouse := event is InputEventMouseButton and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT
	if event.is_action_pressed(&"ui_accept") or mouse:
		skip()
		get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	_animate_mood(delta)
	match _phase:
		Phase.TYPING:
			var before := int(_typed)
			_typed += delta * float(MOOD_LETTERS.get(_mood, LETTERS_PER_SECOND))
			var total := _label.get_total_character_count()
			var shown := mini(int(_typed), total)
			if shown > before and shown % 2 == 0 and _label.text.substr(shown - 1, 1) != " ":
				Audio.play_sfx(&"type", 0.15)
			_label.visible_characters = shown
			if shown >= total:
				_label.visible_characters = -1
				_phase = Phase.HOLDING
				_hold = _hold_time()
		Phase.HOLDING:
			if _waits():
				_blink += delta  # a story line or a stack: no timer, the prompt pulses until Enter
				if not _prompt.visible:
					_prompt.visible = true
					_fit_label()  # a message queued after this one started: make room
				var wave := 0.5 + 0.5 * cos(_blink * TAU * PROMPT_BLINK)
				_prompt_key.modulate = Color.WHITE.lerp(Color(1.25, 1.15, 0.9), wave)
				_prompt_arrow.position.x = _prompt_arrow_x() + PROMPT_BOB_PX * (1.0 - wave)
			else:
				_prompt.visible = false
				_hold -= delta
				if _hold <= 0.0:
					_slide_out()


func _next() -> void:
	if _queue.is_empty():
		_hide_now()
		return
	_current = _queue.pop_front()
	_label.text = _current["text"]
	_label.visible_characters = 0
	_typed = 0.0
	_icon.texture = _icons.get(_current["icon"])
	_show_face(_current.get("face", &""))
	_prompt.visible = false  # appears once the whole line is shown
	_prompt_page.text = str(_current.get("page", ""))
	_prompt_page.visible = not _prompt_page.text.is_empty()
	_fit_label()
	_blink = 0.0
	_holder.visible = true
	_phase = Phase.SLIDING_IN
	_start_tween().tween_property(_panel, "position:y", 0.0, SLIDE_TIME).from(_hidden_y())
	_tween.tween_callback(func() -> void:
		if _phase == Phase.SLIDING_IN:
			_phase = Phase.TYPING)


func _show_face(face: StringName) -> void:
	var tex := PortraitFaces.face(face) if face != &"" else null
	if _face_tween and _face_tween.is_valid():
		_face_tween.kill()
	_face.visible = tex != null
	_icon.visible = tex == null
	_label.position.x = FACE_TEXT_X if tex != null else TEXT_X
	_label.size.x = TEXT_WIDTH - (FACE_TEXT_X - TEXT_X) if tex != null else TEXT_WIDTH
	_mood = PortraitFaces.mood(face) if tex != null else ""
	_mood_time = 0.0
	_emote.visible = false
	if tex == null:
		return
	_face.texture = tex
	_face.position = FACE_POS
	_face.scale = Vector2.ONE
	_face.rotation = 0.0
	_face.modulate = Color.WHITE
	var emote: String = MOOD_EMOTE.get(_mood, "")
	_emote.text = emote
	_emote.add_theme_color_override(&"font_color", UiKit.ACCENT if _mood == "surprised" else Color("#CFE8FF"))
	_face_tween = null
	match _mood:
		"surprised":
			_face_tween = create_tween()
			# jumps up in shock, "!" pops over his head
			_face.scale = Vector2.ONE * 0.8
			_face_tween.set_parallel(true)
			_face_tween.tween_property(_face, "scale", Vector2.ONE, 0.35).set_delay(SLIDE_TIME).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			_face_tween.tween_property(_face, "position:y", FACE_POS.y - 22.0, 0.12).set_delay(SLIDE_TIME).set_ease(Tween.EASE_OUT)
			_face_tween.tween_property(_face, "position:y", FACE_POS.y, 0.3).set_delay(SLIDE_TIME + 0.12).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
			Audio.play_sfx(&"click")
		"sad":
			# sinks a little and loses colour
			_face_tween = create_tween()
			_face_tween.set_parallel(true)
			_face_tween.tween_property(_face, "position:y", FACE_POS.y + 8.0, 1.2).set_delay(SLIDE_TIME).set_trans(Tween.TRANS_SINE)
			_face_tween.tween_property(_face, "modulate", Color(0.82, 0.84, 0.95), 1.2).set_delay(SLIDE_TIME)
		"cold":
			_face.modulate = Color(0.85, 0.93, 1.0)
	if not emote.is_empty():
		_emote.visible = true
		_emote.scale = Vector2.ZERO
		if _face_tween == null:
			_face_tween = create_tween()
		_face_tween.chain().tween_property(_emote, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## Moods that keep moving while the line shows.
func _animate_mood(delta: float) -> void:
	if not _face.visible:
		return
	_mood_time += delta
	match _mood:
		"surprised":
			# the "!" trembles
			_emote.rotation = sin(_mood_time * 38.0) * 0.12 * exp(-_mood_time * 1.5)
		"cold":
			# shivers with cold, breath of "..." drifting
			_face.position.x = FACE_POS.x + sin(_mood_time * 45.0) * 1.6
			_emote.modulate.a = 0.55 + 0.45 * sin(_mood_time * 3.0)
		"happy":
			_face.position.y = FACE_POS.y - absf(sin(_mood_time * 5.0)) * 5.0
		"sad":
			_emote.modulate.a = 0.5 + 0.5 * sin(_mood_time * 2.0)


## How long the shown text stays (story lines with a face and plain messages alike).
func _hold_time() -> float:
	return HOLD_TIME


## The message on the tablet waits for Enter: a story line, or one with more queued behind it
## (unless the hero walked off its block: dismiss() closes it by the timer).
func _waits() -> bool:
	if _current.get("wait", false):
		return true
	return not _queue.is_empty() and not _current.get("dismissed", false)


## Text width: narrower beside a face, and narrower again while the ENTER prompt can show.
func _fit_label() -> void:
	var face := _face.visible
	_label.position.x = FACE_TEXT_X if face else TEXT_X
	_label.size.x = TEXT_WIDTH - ((FACE_TEXT_X - TEXT_X) if face else 0.0) - (PROMPT_TEXT_ROOM if _waits() else 0.0)


## The prompt: optional page count, a stone key cap with ENTER, a gold arrow.
func _build_prompt() -> void:
	_prompt = HBoxContainer.new()
	_prompt.add_theme_constant_override(&"separation", 8)
	_prompt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_prompt.visible = false
	_panel.add_child(_prompt)

	_prompt_page = _prompt_label("", 12, PROMPT_DIM)
	_prompt.add_child(_prompt_page)

	_prompt_key = PanelContainer.new()
	var cap := StyleBoxFlat.new()
	cap.bg_color = PROMPT_KEY_BG
	cap.border_color = PROMPT_KEY_BORDER
	cap.set_border_width_all(2)
	cap.border_width_bottom = 4  # a key you can press
	cap.set_corner_radius_all(4)
	cap.content_margin_left = 8
	cap.content_margin_right = 8
	cap.content_margin_top = 3
	cap.content_margin_bottom = 2
	_prompt_key.add_theme_stylebox_override(&"panel", cap)
	_prompt_key.add_child(_prompt_label("ENTER", 12, PROMPT_GOLD))
	_prompt.add_child(_prompt_key)

	# the arrow bobs by itself, so it sits in a fixed-width slot
	var slot := Control.new()
	slot.custom_minimum_size = Vector2(16, 0)
	_prompt.add_child(slot)
	_prompt_arrow = _prompt_label("▸", 16, PROMPT_GOLD)
	slot.add_child(_prompt_arrow)

	_prompt.reset_size()
	_prompt.position = Vector2(TABLET_SIZE.x - _prompt.size.x - PROMPT_RIGHT, (TABLET_SIZE.y - _prompt.size.y) / 2.0)
	_prompt_key.pivot_offset = _prompt_key.size / 2.0


func _prompt_label(text: String, size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override(&"font", UiKit.pixel_font())
	l.add_theme_font_size_override(&"font_size", size)
	l.add_theme_color_override(&"font_color", color)
	l.add_theme_color_override(&"font_outline_color", OUTLINE_COLOR)
	l.add_theme_constant_override(&"outline_size", OUTLINE_SIZE)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	return l


func _prompt_arrow_x() -> float:
	return 2.0


## Enter pressed: the key cap dips.
func _press_key() -> void:
	var t := _prompt_key.create_tween()
	t.tween_property(_prompt_key, "scale", Vector2(0.9, 0.85), 0.05)
	t.tween_property(_prompt_key, "scale", Vector2.ONE, 0.1)


func _slide_out() -> void:
	_phase = Phase.SLIDING_OUT
	_start_tween().tween_property(_panel, "position:y", _hidden_y(), SLIDE_TIME)
	_tween.tween_callback(_on_slid_out)


func _on_slid_out() -> void:
	var done := _current
	_current = {}
	_phase = Phase.HIDDEN
	_holder.visible = false
	message_finished.emit(str(done.get("tag", "")))
	var on_done: Callable = done.get("on_done", Callable())
	if on_done.is_valid():
		on_done.call()
	if not _queue.is_empty() and _phase == Phase.HIDDEN:
		_next()


func _hide_now() -> void:
	if _tween:
		_tween.kill()
	_phase = Phase.HIDDEN
	_panel.position.y = _hidden_y()
	_holder.visible = false


func _start_tween() -> Tween:
	if _tween:
		_tween.kill()
	_tween = create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	return _tween


## Panel y (inside its slot) that puts it just below the bottom of the screen.
func _hidden_y() -> float:
	return TABLET_SIZE.y + BOTTOM_GAP + 4.0
