extends TestCase
## Main menu in temple stone (title_screen.gd, StoneButton): the column CONTINUE, NEW GAME, SHOP,
## SETTINGS, QUIT in the middle, LOG IN as a plaque top right on the PLAYING AS line, and the keys
## Up / Down through the column, Right or Up from the top to LOG IN.

const TITLE := preload("res://scenes/ui/title.tscn")


func test_the_column_and_the_two_plaques() -> void:
	var t := _menu()
	var col: Array[Button] = _column(t)
	assert_true(col.size() >= 4, "the column")
	assert_eq(col[0], t.buttons["continue"], "CONTINUE first")
	for i in range(1, col.size()):
		assert_true(col[i].position.y > col[i - 1].position.y, "top to bottom")
		assert_true((col[i].size - col[0].size).length() < 0.01, "every slab the same size")
		assert_true(absf(col[i].position.x + col[i].size.x / 2.0 - 640.0) < 1.0, "centred")
	var login: StoneButton = t.buttons["login"]
	var banner: Control = t._banner
	assert_true(not col.has(login), "LOG IN is not in the column")
	assert_eq(login.position.y, banner.position.y, "on the PLAYING AS line")
	assert_eq(login.size, banner.size, "same size as the plaque")
	assert_true(absf(banner.position.x - (1280.0 - login.position.x - login.size.x)) < 1.0, "mirrored margins")
	# LOG OUT when the save running the tests is logged in
	var expected := Texts.t("menu_logout") if SaveData.is_logged_in() else Texts.t("menu_login")
	assert_eq(login.caption, expected, "LOG IN / LOG OUT text drawn in code")
	assert_eq(login.text, "", "no plain button text under the carving")
	_free(t)


func test_keys_move_through_the_column_and_to_log_in() -> void:
	var t := _menu()
	var col: Array[Button] = _column(t)
	var first := col[0] if not col[0].disabled else col[1]
	var login: Button = t.buttons["login"]
	assert_eq(first.get_node(first.focus_neighbor_top), login, "Up from the first button: LOG IN")
	for b in col:
		if not b.disabled:
			assert_eq(b.get_node(b.focus_neighbor_right), login, "Right from %s: LOG IN" % b.caption)
	assert_eq(login.get_node(login.focus_neighbor_bottom), first, "Down from LOG IN: back to the column")
	assert_eq(login.get_node(login.focus_neighbor_left), first, "Left too")
	var second := col[col.find(first) + 1]
	assert_eq(first.get_node(first.focus_neighbor_bottom), second, "Down through the column")
	_free(t)


func test_selected_swaps_in_the_ring_sprite_with_shards() -> void:
	var t := _menu()
	var shop: StoneButton = t.buttons["shop"]
	assert_true(not shop.is_selected(), "not selected yet")
	assert_true(not shop._ring.visible, "no ring")
	shop.grab_focus()
	assert_true(shop.is_selected(), "selected")
	assert_true(shop._ring.visible, "the *_selected sprite on top")
	assert_true(shop._ring.texture.resource_path.ends_with("button_stone_selected.png"), "the designer's ring")
	var a := shop.ring_alpha()
	assert_true(a >= StoneButton.RING_LOW - 0.001 and a <= StoneButton.RING_HIGH + 0.001, "ring pulse 75-100 %")
	var shards := shop._shards.filter(func(r: TextureRect) -> bool: return r.visible)
	assert_eq(shards.size(), 2, "a shard each side")
	var size_before := shop.size
	shop._darken()
	assert_eq(shop.size, size_before, "pressed: the size does not change")
	assert_true(shop.pressed_darkened(), "pressed: the stone darkens")
	var login: StoneButton = t.buttons["login"]
	login.grab_focus()
	assert_true(login._ring.texture.resource_path.ends_with("plaque_stone_selected.png"), "the plaque's ring")
	_free(t)


func test_the_sprites_sit_where_the_readme_says() -> void:
	var t := _menu()
	# 1920 x 1080 numbers / 1.5: button sprite 516 x 112 centred on (960, 474), (960, 591) ...
	var cont: StoneButton = t.buttons["continue"]
	assert_true((cont.size - Vector2(516, 112) / 1.5).length() < 0.01, "native sprite size")
	var centre := cont.position + cont.size / 2.0
	assert_true((centre - Vector2(960, 474) / 1.5).length() < 0.6, "CONTINUE at (960, 474)")
	var login: StoneButton = t.buttons["login"]
	assert_true((login.position - Vector2(1514, 17) / 1.5).length() < 0.01, "LOG IN sprite at (1514, 17)")
	assert_true((t._banner.position - Vector2(23, 17) / 1.5).length() < 0.01, "GUEST sprite at (23, 17)")
	_free(t)


func test_login_labels_sit_above_their_fields() -> void:
	var p: Control = load("res://scripts/ui/login_panel.gd").new()
	Engine.get_main_loop().root.add_child(p)
	for edit: LineEdit in [p._username, p._email]:
		var box := edit.get_parent()
		var label := box.get_child(edit.get_index() - 1) as Label
		assert_true(label != null, "a label right before the field")
		assert_true(box is VBoxContainer, "label and field stacked, not side by side")
		assert_eq(edit.custom_minimum_size.x, p.PANEL_SIZE.x - 2 * p.MARGIN, "the field is the full width")
	assert_eq((p._username.get_parent().get_child(p._username.get_index() - 1) as Label).text, Texts.t("login_username"), "Username")
	p.get_parent().remove_child(p)
	p.free()


# ---- helpers ----

func _menu() -> Control:
	var t: Control = TITLE.instantiate()
	Engine.get_main_loop().root.add_child(t)
	t.open_menu()
	if t._menu_tween:
		t._menu_tween.custom_step(10.0)   # the slide-in is over
	return t


func _column(t: Control) -> Array[Button]:
	var col: Array[Button] = []
	for id: String in t.COLUMN:
		if (t.buttons[id] as Button).visible:
			col.append(t.buttons[id])
	return col


func _free(t: Control) -> void:
	t.get_parent().remove_child(t)
	t.free()
