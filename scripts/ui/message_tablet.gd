class_name MessageTablet
extends Control
## Carved stone tablet at the bottom of the screen for short messages (README_TABLET.md):
## message blocks, the friendly snake's lines, hints and warnings, fragment pickups.
## Owner: Developer B. Lives on the HUD CanvasLayer (screen space, base 1280 x 720).
##
## show_message(): the tablet slides up from below the screen (0.25 s), the text types in
## (40 letters/s, soft "tick"), stays 3.5 s or until Enter / Space / click, then slides down.
## Messages wait in a queue, never two at once; with no message the tablet is hidden.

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
const HOLD_TIME := 3.5
## Icon names: msg_icon_<name>.png.
const ICONS: Array[StringName] = [&"snake", &"warning", &"note", &"fragment"]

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
	_hide_now()


## Queues a message. `icon`: snake, warning, note or fragment. A message with a `tag` that is
## showing or waiting is updated instead of queued again (e.g. "Fragment 6 / 15" replaces
## "Fragment 5 / 15"). `on_done` runs when this message has slid away.
func show_message(text: String, icon: StringName = &"note", tag: String = "", on_done := Callable()) -> void:
	if not tag.is_empty():
		if _current.get("tag", "") == tag and _phase != Phase.SLIDING_OUT:
			_current["text"] = text
			_label.text = text
			_label.visible_characters = -1
			_typed = 1e6  # no typing again for an update
			_phase = Phase.HOLDING if _phase == Phase.TYPING else _phase
			_hold = HOLD_TIME
			return
		for entry in _queue:
			if entry["tag"] == tag:
				entry["text"] = text
				return
	_queue.append({ "text": text, "icon": icon, "tag": tag, "on_done": on_done })
	if _phase == Phase.HIDDEN:
		_next()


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
			_hold = HOLD_TIME
		Phase.HOLDING:
			_slide_out()


func _unhandled_input(event: InputEvent) -> void:
	if _phase == Phase.HIDDEN or _phase == Phase.SLIDING_OUT or not event.is_pressed() or event.is_echo():
		return
	var mouse := event is InputEventMouseButton and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT
	if event.is_action_pressed(&"ui_accept") or mouse:
		skip()
		get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	match _phase:
		Phase.TYPING:
			var before := int(_typed)
			_typed += delta * LETTERS_PER_SECOND
			var total := _label.get_total_character_count()
			var shown := mini(int(_typed), total)
			if shown > before and shown % 2 == 0 and _label.text.substr(shown - 1, 1) != " ":
				Audio.play_sfx(&"type", 0.15)
			_label.visible_characters = shown
			if shown >= total:
				_label.visible_characters = -1
				_phase = Phase.HOLDING
				_hold = HOLD_TIME
		Phase.HOLDING:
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
	_holder.visible = true
	_phase = Phase.SLIDING_IN
	_start_tween().tween_property(_panel, "position:y", 0.0, SLIDE_TIME).from(_hidden_y())
	_tween.tween_callback(func() -> void:
		if _phase == Phase.SLIDING_IN:
			_phase = Phase.TYPING)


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
