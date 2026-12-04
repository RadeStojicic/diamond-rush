extends Control
## Skin shop screen. Owner: Developer B.
## Grey placeholder UI built in code; designers' graphics replace the styles later (B6).
## Emits `closed` when the player presses Back (the caller decides where to go).

signal closed

const CARD_SIZE := Vector2(220, 300)
const PREVIEW_SCALE := 3.0
const EMAIL_RE := "^[^\\s@]+@[^\\s@]+\\.[^\\s@]+$"

var _status: Label
var _cards_box: HBoxContainer
var _retry_btn: Button
var _email_edit: LineEdit
var _name_edit: LineEdit
var _waiting: Control
var _waiting_label: Label
var _email_re := RegEx.create_from_string(EMAIL_RE)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_build_ui()
	EventBus.purchase_state_changed.connect(_on_purchase_state_changed)
	EventBus.skin_changed.connect(func(_id: String) -> void: _rebuild_cards())
	refresh()


## Reloads catalog and owned skins from the backend and redraws the cards.
func refresh() -> void:
	_set_status(Texts.t("shop_loading"))
	_retry_btn.hide()
	_clear_cards()
	var ok: bool = await ShopService.fetch_catalog()
	if ok:
		await ShopService.refresh_entitlements()
	if not ok:
		_set_status(Texts.t("shop_offline"))
		_retry_btn.show()
		return
	_set_status("")
	_rebuild_cards()
	if ShopService.is_buying():
		_show_waiting(true)


func _build_ui() -> void:
	var bg := ColorRect.new()
	bg.color = Color(0.08, 0.08, 0.1, 0.96)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var root := VBoxContainer.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_theme_constant_override("separation", 18)
	root.alignment = BoxContainer.ALIGNMENT_CENTER
	add_child(root)

	var title := Label.new()
	title.text = Texts.t("shop_title")
	title.add_theme_font_size_override("font_size", 44)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	root.add_child(title)

	_cards_box = HBoxContainer.new()
	_cards_box.alignment = BoxContainer.ALIGNMENT_CENTER
	_cards_box.add_theme_constant_override("separation", 24)
	root.add_child(_cards_box)

	_status = Label.new()
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.custom_minimum_size = Vector2(700, 0)
	_status.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	root.add_child(_status)

	_retry_btn = Button.new()
	_retry_btn.text = Texts.t("shop_retry")
	_retry_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_retry_btn.pressed.connect(refresh)
	root.add_child(_retry_btn)

	var form := GridContainer.new()
	form.columns = 2
	form.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	form.add_theme_constant_override("h_separation", 12)
	root.add_child(form)
	_email_edit = _add_field(form, Texts.t("shop_email"), SaveData.email, "player@example.com")
	_name_edit = _add_field(form, Texts.t("shop_name"), SaveData.player_name, "Player")

	var back := Button.new()
	back.text = Texts.t("shop_back")
	back.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	back.custom_minimum_size = Vector2(160, 0)
	back.pressed.connect(func() -> void: closed.emit())
	root.add_child(back)

	_build_waiting_overlay()


func _add_field(parent: Control, label_text: String, value: String, placeholder: String) -> LineEdit:
	var label := Label.new()
	label.text = label_text
	parent.add_child(label)
	var edit := LineEdit.new()
	edit.text = value
	edit.placeholder_text = placeholder
	edit.custom_minimum_size = Vector2(320, 0)
	parent.add_child(edit)
	return edit


func _build_waiting_overlay() -> void:
	_waiting = ColorRect.new()
	(_waiting as ColorRect).color = Color(0, 0, 0, 0.8)
	_waiting.set_anchors_preset(Control.PRESET_FULL_RECT)
	_waiting.mouse_filter = Control.MOUSE_FILTER_STOP   # block clicks on the cards behind
	add_child(_waiting)

	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_CENTER)
	box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	box.grow_vertical = Control.GROW_DIRECTION_BOTH
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 14)
	_waiting.add_child(box)

	_waiting_label = Label.new()
	_waiting_label.add_theme_font_size_override("font_size", 28)
	_waiting_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_waiting_label)

	var hint := Label.new()
	hint.text = Texts.t("shop_waiting_hint")
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(hint)

	var buttons := HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	buttons.add_theme_constant_override("separation", 16)
	box.add_child(buttons)
	var reopen := Button.new()
	reopen.text = Texts.t("shop_reopen")
	reopen.pressed.connect(ShopService.reopen_payment_page)
	buttons.add_child(reopen)
	var cancel := Button.new()
	cancel.text = Texts.t("shop_cancel")
	cancel.pressed.connect(ShopService.cancel)
	buttons.add_child(cancel)

	_waiting.hide()


func _show_waiting(show_it: bool) -> void:
	_waiting_label.text = Texts.t("shop_waiting")
	_waiting.visible = show_it


func _clear_cards() -> void:
	for child in _cards_box.get_children():
		_cards_box.remove_child(child)   # remove now so new cards keep their names ("Card_gold")
		child.queue_free()


func _rebuild_cards() -> void:
	_clear_cards()
	for skin_id in ShopService.catalog:
		if Skins.is_known(skin_id):
			_cards_box.add_child(_make_card(skin_id, ShopService.catalog[skin_id]))


func _make_card(skin_id: String, info: Dictionary) -> Control:
	var card := PanelContainer.new()
	card.name = "Card_" + skin_id
	card.custom_minimum_size = CARD_SIZE
	var box := VBoxContainer.new()
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 10)
	card.add_child(box)

	var preview := TextureRect.new()
	var card_frames := Skins.get_frames_for(skin_id)
	var card_anim := &"idle_front" if card_frames.has_animation(&"idle_front") else &"idle"   # facing the player
	preview.texture = card_frames.get_frame_texture(card_anim, 0)
	preview.material = Skins.get_material_for(skin_id)
	preview.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	preview.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	preview.custom_minimum_size = Vector2.ONE * Consts.TILE * PREVIEW_SCALE
	box.add_child(preview)

	var name_label := Label.new()
	name_label.text = str(info.get("name", skin_id))
	name_label.add_theme_font_size_override("font_size", 22)
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(name_label)

	var price: Variant = info.get("price", 0)
	var price_label := Label.new()
	price_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	price_label.text = Texts.t("shop_free") if _is_free(price) else Texts.t("shop_price", { "price": _format_price(price) })
	box.add_child(price_label)

	var button := Button.new()
	button.custom_minimum_size = Vector2(140, 36)
	button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	if Skins.current_skin() == skin_id:
		button.text = Texts.t("shop_selected")
		button.disabled = true
	elif SaveData.has_skin(skin_id):
		button.text = Texts.t("shop_select")
		button.pressed.connect(func() -> void: Skins.set_skin(skin_id))
	else:
		button.text = Texts.t("shop_buy")
		button.pressed.connect(_on_buy_pressed.bind(skin_id))
	box.add_child(button)
	return card


func _on_buy_pressed(skin_id: String) -> void:
	var email := _email_edit.text.strip_edges()
	if not email.is_empty() and _email_re.search(email) == null:
		_set_status(Texts.t("shop_invalid_email"))
		return
	SaveData.email = email
	SaveData.player_name = _name_edit.text.strip_edges()
	SaveData.save()
	_set_status("")
	_show_waiting(true)
	var r: Dictionary = await ShopService.buy(skin_id)
	if r.ok:
		return   # waiting overlay stays until purchase_state_changed
	_show_waiting(false)
	match str(r.error):
		"already_owned":
			_set_status(Texts.t("shop_already_owned"))
			_rebuild_cards()
		"invalid_email":
			_set_status(Texts.t("shop_invalid_email"))
		"offline", "payment_unavailable":
			_set_status(Texts.t("shop_offline"))
		_:
			_set_status(Texts.t("shop_error", { "error": str(r.error) }))


func _on_purchase_state_changed(_order_id: String, state: String) -> void:
	match state:
		"waiting":
			_show_waiting(true)
		"paid":
			_show_waiting(false)
			var skin_id := ShopService.current_skin_id
			Skins.set_skin(skin_id)
			_rebuild_cards()
			_set_status(Texts.t("shop_paid", { "name": str(ShopService.catalog.get(skin_id, {}).get("name", skin_id)) }))
			_celebrate(skin_id)
		"failed":
			_show_waiting(false)
			var reason := ShopService.last_message
			if reason == "timeout":
				_set_status(Texts.t("shop_timeout"))
			elif reason.is_empty():
				_set_status(Texts.t("shop_failed_generic"))
			else:
				_set_status(Texts.t("shop_failed", { "reason": reason }))
		"cancelled":
			_show_waiting(false)
			_set_status(Texts.t("shop_cancelled"))


## Short pop on the newly bought card.
func _celebrate(skin_id: String) -> void:
	await get_tree().process_frame
	var card := _cards_box.get_node_or_null("Card_" + skin_id) as Control
	if card == null:
		return
	card.pivot_offset = card.size / 2
	var tw := create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(card, "scale", Vector2.ONE * 1.12, 0.15)
	tw.tween_property(card, "scale", Vector2.ONE, 0.25)


func _set_status(text: String) -> void:
	_status.text = text


func _is_free(price: Variant) -> bool:
	return float(str(price)) <= 0.0


func _format_price(price: Variant) -> String:
	var value := float(str(price))
	return str(int(value)) if is_equal_approx(value, roundf(value)) else "%.2f" % value
