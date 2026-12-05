extends Control
## Credits roll (assets/ui/credits/README: credits.txt + credits_preview.mp4). Owner: Developer B.
## The column starts just below the screen and moves up at SPEED px/s, constant; holding Down,
## Space or Enter makes it FAST_MULTIPLIER times faster. When the last line ("— THANK YOU FOR
## REMEMBERING —") reaches the middle of the screen it stops there, pulses for HOLD_TIME s, then
## `finished` (main_flow fades to the main menu). Esc or a click ends it early; after the ending
## (`from_ending`) only once SKIP_LOCK s have passed, and "THE END" shows first.
## The text comes from credits.txt, so the team edits that file, not this script:
##   first line = title; lines before the first "—" = lines under the title; "— X —" = section
##   title; "Role ...... Name" or "Role  Name" = a role/name row; a line starting with spaces =
##   another name for the role above; anything else = a centred note.

signal finished

const CREDITS_FILE := "res://assets/ui/credits/credits.txt"
const FONT_TITLE: Font = preload("res://assets/fonts/PressStart2P-Regular.ttf")
const FONT_PIXEL: Font = preload("res://assets/fonts/PixelifySans.ttf")
const FONT_VT: Font = preload("res://assets/fonts/VT323-Regular.ttf")

const SPEED := 55.0              # px/s
const FAST_MULTIPLIER := 4.0     # while Down / Space / Enter is held
const COLUMN_WIDTH := 760.0
const ROW_GAP := 24.0            # between the role and the name
const LINE_GAP := 12
const SECTION_BEFORE := 64.0
const SECTION_AFTER := 16.0
const HOLD_TIME := 4.0           # the last line pulses this long in the middle
const PULSE_TIME := 1.5          # alpha 0.7 <-> 1.0, one full pulse
const SKIP_LOCK := 3.0           # after the ending: no skipping in the first seconds
const THE_END_TIME := 2.0        # "THE END" fades in and out before the roll (after the ending)

const BACKGROUND := Color("#0E0A06")
const GOLD := Color("#ECBE5A")
const GOLD_OUTLINE := Color("#3C220A")
const SOFT := Color("#BFAF90")
const SUB := Color("#D8CBB0")
const WHITE := Color("#FFFFFF")

enum Phase { THE_END, SCROLL, HOLD, DONE }

## Opened after the ending film: "THE END" first, and Esc / click work only after SKIP_LOCK s.
var from_ending := false
var phase := Phase.SCROLL
var column: VBoxContainer
var last_line: Control
var _time := 0.0
var _hold_left := 0.0
var _pulse: Tween


static func create(after_ending := false) -> Control:
	var c: Control = load("res://scenes/ui/credits.tscn").instantiate()
	c.from_ending = after_ending
	return c


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP   # clicks come to _gui_input
	var bg := ColorRect.new()
	bg.color = BACKGROUND
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	column = VBoxContainer.new()
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_theme_constant_override(&"separation", LINE_GAP)
	add_child(column)
	_build(FileAccess.get_file_as_string(CREDITS_FILE))
	column.size = Vector2(COLUMN_WIDTH, column.get_combined_minimum_size().y)
	_place_start()
	resized.connect(func() -> void: column.position.x = (size.x - COLUMN_WIDTH) * 0.5)
	if from_ending:
		_show_the_end()


## The top of the column on the bottom edge of the screen: it starts empty and the title rises in.
func _place_start() -> void:
	var view := get_viewport_rect().size
	column.position = Vector2((view.x - COLUMN_WIDTH) * 0.5, view.y)


func _process(delta: float) -> void:
	_time += delta
	match phase:
		Phase.SCROLL:
			column.position.y -= SPEED * (FAST_MULTIPLIER if is_fast() else 1.0) * delta
			# stop exactly when the last line's middle reaches the middle of the screen
			var middle := get_viewport_rect().size.y * 0.5
			var last_center := column.position.y + last_line.position.y + last_line.size.y * 0.5
			if last_center <= middle:
				column.position.y += middle - last_center
				_start_hold()
		Phase.HOLD:
			_hold_left -= delta
			if _hold_left <= 0.0:
				_finish()


## Down, Space or Enter held: the roll runs FAST_MULTIPLIER times faster.
func is_fast() -> bool:
	return Input.is_action_pressed(&"ui_down") or Input.is_action_pressed(&"move_down") \
		or Input.is_action_pressed(&"ui_accept") or Input.is_action_pressed(&"confirm")


func can_skip() -> bool:
	return not from_ending or _time > SKIP_LOCK


func _start_hold() -> void:
	phase = Phase.HOLD
	_hold_left = HOLD_TIME
	_pulse = create_tween().set_loops()
	_pulse.tween_property(last_line, "modulate:a", 0.7, PULSE_TIME / 2.0).set_trans(Tween.TRANS_SINE)
	_pulse.tween_property(last_line, "modulate:a", 1.0, PULSE_TIME / 2.0).set_trans(Tween.TRANS_SINE)


## After the ending: "THE END" fades in and out over THE_END_TIME s, then the roll starts.
func _show_the_end() -> void:
	phase = Phase.THE_END
	column.visible = false
	var label := _label("THE END", _settings(FONT_TITLE, 40, GOLD, 8, GOLD_OUTLINE))
	label.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	label.grow_horizontal = Control.GROW_DIRECTION_BOTH
	label.grow_vertical = Control.GROW_DIRECTION_BOTH
	label.modulate.a = 0.0
	add_child(label)
	var tw := create_tween()
	tw.tween_property(label, "modulate:a", 1.0, THE_END_TIME * 0.3)
	tw.tween_interval(THE_END_TIME * 0.4)
	tw.tween_property(label, "modulate:a", 0.0, THE_END_TIME * 0.3)
	tw.tween_callback(func() -> void:
		label.queue_free()
		column.visible = true
		if phase == Phase.THE_END:
			phase = Phase.SCROLL)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		accept_event()
		if can_skip():
			_finish()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"pause") or event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		if can_skip():
			_finish()


func _finish() -> void:
	if phase == Phase.DONE:
		return
	phase = Phase.DONE
	finished.emit()


# ---------------------------------------------------------------- building from credits.txt

func _build(text: String) -> void:
	var row_re := RegEx.new()
	row_re.compile("^(.+?)\\s*(\\.{3,}|\\s{2,})\\s*(.+)$")   # "Role ....... Name" or "Role  Name"
	var first := true
	var in_header := true
	for raw: String in text.replace("\r", "").split("\n"):
		var line := raw.rstrip(" \t")
		var s := line.strip_edges()
		if s.is_empty():
			continue
		if first:   # the game's title
			column.add_child(_label(s, _settings(FONT_TITLE, 40, GOLD, 8, GOLD_OUTLINE)))
			column.add_child(_spacer(LINE_GAP))
			first = false
		elif s.begins_with("—"):   # a section title; "THANK YOU" is the last line
			in_header = false
			var is_last := s.contains("THANK YOU")
			column.add_child(_spacer(SECTION_BEFORE))
			var title := _label(s, _settings(FONT_TITLE, 24 if is_last else 20, GOLD))
			column.add_child(title)
			column.add_child(_spacer(SECTION_AFTER))
			if is_last:
				last_line = title
		elif in_header:   # the lines under the title
			column.add_child(_label(s, _settings(FONT_PIXEL, 20, SUB)))
		elif line.begins_with(" ") or line.begins_with("\t"):   # another name for the role above
			column.add_child(_row("", s))
		else:
			var m := row_re.search(s)
			if m != null:
				column.add_child(_row(m.get_string(1).strip_edges(), m.get_string(3).strip_edges()))
			else:   # notes, thanks, the Gameloft lines
				column.add_child(_label(s, _settings(FONT_VT, 24, SOFT)))
	if last_line == null and column.get_child_count() > 0:
		last_line = column.get_child(column.get_child_count() - 1)
	elif last_line == null:
		last_line = _spacer(1)
		column.add_child(last_line)


func _settings(font: Font, size_px: int, color: Color, outline := 0, outline_color := Color.BLACK) -> LabelSettings:
	var ls := LabelSettings.new()
	ls.font = font
	ls.font_size = size_px
	ls.font_color = color
	ls.outline_size = outline
	ls.outline_color = outline_color
	return ls


func _label(text: String, ls: LabelSettings, align := HORIZONTAL_ALIGNMENT_CENTER) -> Label:
	var l := Label.new()
	l.text = text
	l.label_settings = ls
	l.horizontal_alignment = align
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = COLUMN_WIDTH
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func _spacer(h: float) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(COLUMN_WIDTH, h)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c


## Role (right-aligned) and name (left-aligned) in two halves with a ROW_GAP between them.
func _row(role: String, who: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", int(ROW_GAP))
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var half := (COLUMN_WIDTH - ROW_GAP) * 0.5
	var r := _label(role, _settings(FONT_VT, 28, SOFT), HORIZONTAL_ALIGNMENT_RIGHT)
	r.custom_minimum_size.x = half
	r.autowrap_mode = TextServer.AUTOWRAP_OFF
	var n := _label(who, _settings(FONT_VT, 28, WHITE), HORIZONTAL_ALIGNMENT_LEFT)
	n.custom_minimum_size.x = half
	n.autowrap_mode = TextServer.AUTOWRAP_OFF
	row.add_child(r)
	row.add_child(n)
	return row
