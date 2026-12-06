extends Control
## Skin shop screen. Owner: Developer B.
## Same look as the main menu: title picture under a dark overlay, stone panel, stone cards and
## buttons (assets/ui/main_menu/ui). Arrows move between the cards, LOG IN and BACK.
## Buying needs an account (SaveData.login): a guest sees "LOG IN TO BUY" on the cards, which opens
## the login panel. The receipt goes to the account's email, so the shop asks for nothing else.
## Emits `closed` when the player presses Back (the caller decides where to go).

signal closed

const PANEL_SIZE := Vector2(940, 640)
const CARD_SIZE := Vector2(236, 270)
const PREVIEW_SIZE := Vector2(112, 112)

var _status: Label
var _cards_box: HBoxContainer
var _retry_btn: Button
var _account: Label
var _login_btn: Button
var _login_panel: LoginPanel = null
var _back: Button
var _waiting: Control
var _waiting_label: Label
var _qr: TextureRect   # pay by link: the payment page as a QR code, for a phone
var _qr_hint: Label
var _waiting_hint: Label
var _method: Control   # how to pay: QR code (phone) or the browser (standard)
var _method_qr: Button
var _method_browser: Button
var _method_back: Button
var _method_skin := ""
var _by_qr := false    # the purchase running is paid by QR code
var _reopen: Button
var _cancel: Button


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_build_ui()
	EventBus.purchase_state_changed.connect(_on_purchase_state_changed)
	EventBus.skin_changed.connect(func(_id: String) -> void: _rebuild_cards())
	SaveData.account_changed.connect(_update_account)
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
		_link_focus()
		return
	_set_status("")
	_rebuild_cards()
	_link_focus(true)   # start on the first card
	if ShopService.is_buying():
		_show_waiting(true)


func _build_ui() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(UiKit.title_backdrop(0.7))
	var panel := UiKit.menu_panel(PANEL_SIZE)
	add_child(panel)

	var root := VBoxContainer.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.offset_left = 36
	root.offset_right = -36
	root.offset_top = 26
	root.offset_bottom = -26
	root.add_theme_constant_override("separation", 14)
	root.alignment = BoxContainer.ALIGNMENT_CENTER
	panel.add_child(root)

	root.add_child(UiKit.menu_label(Texts.t("menu_shop"), 28, UiKit.ACCENT))

	_cards_box = HBoxContainer.new()
	_cards_box.alignment = BoxContainer.ALIGNMENT_CENTER
	_cards_box.add_theme_constant_override("separation", 22)
	_cards_box.custom_minimum_size = Vector2(0, CARD_SIZE.y)
	root.add_child(_cards_box)

	_status = UiKit.menu_label("", 16)
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.custom_minimum_size = Vector2(760, 0)
	_status.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	root.add_child(_status)

	_retry_btn = UiKit.menu_button(Texts.t("shop_retry").to_upper(), refresh, Vector2(220, 46))
	root.add_child(_retry_btn)

	_account = UiKit.menu_label("", 15)
	_account.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_account.custom_minimum_size = Vector2(760, 0)
	_account.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	root.add_child(_account)
	_login_btn = UiKit.menu_button(Texts.t("menu_login"), open_login, Vector2(220, 46))
	root.add_child(_login_btn)
	_update_account()

	_back = UiKit.menu_button(Texts.t("shop_back").to_upper(), func() -> void: closed.emit(), Vector2(220, 50))
	root.add_child(_back)

	_build_waiting_overlay()
	_build_method_overlay()
	_link_focus()


## Who is buying: the account and its email, or a guest with a LOG IN button.
func _update_account() -> void:
	if SaveData.is_logged_in():
		_account.text = Texts.t("shop_account", { "name": SaveData.username, "email": SaveData.email })
	else:
		_account.text = Texts.t("shop_login_hint")
	_login_btn.visible = not SaveData.is_logged_in()
	if _back != null:   # not while the UI is still being built
		_link_focus()


## The login panel on top of the shop; after a login the cards show the account's skins.
func open_login() -> void:
	if _login_panel != null:
		return
	_login_panel = LoginPanel.new()
	_login_panel.closed.connect(func(logged_in: bool) -> void:
		_login_panel = null
		if logged_in:
			_set_status("")
			refresh()
		else:
			_link_focus(true))
	add_child(_login_panel)


func has_popup() -> bool:
	return (_login_panel != null and is_instance_valid(_login_panel)) or (_method != null and _method.visible)


func _unhandled_input(event: InputEvent) -> void:
	if _method != null and _method.visible and (event.is_action_pressed(&"pause") or event.is_action_pressed(&"ui_cancel")):
		get_viewport().set_input_as_handled()
		_close_method()


func _build_waiting_overlay() -> void:
	_waiting = UiKit.backdrop(Color(0, 0, 0, 0.6))   # also blocks clicks on the cards behind
	add_child(_waiting)
	var panel := UiKit.menu_panel(Vector2(700, 540))
	_waiting.add_child(panel)

	var box := VBoxContainer.new()
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	box.offset_left = 30
	box.offset_right = -30
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 16)
	panel.add_child(box)

	_waiting_label = UiKit.menu_label("", 22, UiKit.ACCENT)
	box.add_child(_waiting_label)
	var hint := UiKit.menu_label(Texts.t("shop_waiting_hint"), 15)
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(hint)
	_waiting_hint = hint
	# pay by link: scan the code to pay on a phone instead of the browser on this PC
	_qr = TextureRect.new()
	_qr.custom_minimum_size = Vector2(220, 220)
	_qr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_qr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_qr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST   # sharp modules, easy to scan
	_qr.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	box.add_child(_qr)
	_qr_hint = UiKit.menu_label(Texts.t("shop_qr_hint"), 15)
	box.add_child(_qr_hint)

	var buttons := HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	buttons.add_theme_constant_override("separation", 20)
	box.add_child(buttons)
	_reopen = UiKit.menu_button(Texts.t("shop_reopen").to_upper(), _open_in_browser, Vector2(260, 50))
	buttons.add_child(_reopen)
	_cancel = UiKit.menu_button(Texts.t("shop_cancel").to_upper(), ShopService.cancel, Vector2(260, 50))
	buttons.add_child(_cancel)
	_reopen.focus_neighbor_right = _reopen.get_path_to(_cancel)
	_reopen.focus_neighbor_left = _reopen.get_path_to(_cancel)
	_cancel.focus_neighbor_right = _cancel.get_path_to(_reopen)
	_cancel.focus_neighbor_left = _cancel.get_path_to(_reopen)
	for b: Button in [_reopen, _cancel]:
		b.focus_neighbor_top = b.get_path()
		b.focus_neighbor_bottom = b.get_path()

	_waiting.hide()


## Waiting for the payment. Paid by QR code: the code to scan (and a button to open the page in
## the browser after all); the standard way: the page is open in the browser.
func _show_waiting(show_it: bool) -> void:
	_waiting_label.text = Texts.t("shop_qr_title" if _by_qr else "shop_waiting")
	_reopen.text = Texts.t("shop_open_browser" if _by_qr else "shop_reopen").to_upper()
	_waiting.visible = show_it
	_qr.texture = null
	_qr.visible = false
	_qr_hint.visible = false
	if show_it:
		_cancel.grab_focus.call_deferred()
		if _by_qr:
			_load_qr()
	else:
		_link_focus()


## The waiting overlay's first button: open the payment page in this PC's browser (again).
func _open_in_browser() -> void:
	if _by_qr:
		_by_qr = false   # switched to the standard way: the code goes, the page opens
		_show_waiting(true)
	ShopService.reopen_payment_page()


## The payment page as a QR code (pay by link), once the backend has made it.
func _load_qr() -> void:
	var tex := await ShopService.fetch_payment_qr()
	if tex == null or not is_instance_valid(_qr) or not _waiting.visible:
		return
	if not _by_qr:
		return
	_qr.texture = tex
	_qr.visible = true
	_qr_hint.visible = false   # the title already says to scan it


## Keyboard: left / right between the card buttons, up / down through cards, fields and BACK.
func _link_focus(force_first := false) -> void:
	var card_buttons: Array[Button] = []
	for card in _cards_box.get_children():
		var b := _card_button(card)
		if b != null and not b.disabled and not b.is_queued_for_deletion():
			card_buttons.append(b)
	var column: Array = []
	if not card_buttons.is_empty():
		column.append(card_buttons[0])
	if _retry_btn.visible:
		column.append(_retry_btn)
	if _login_btn.visible:
		column.append(_login_btn)
	column.append(_back)
	UiKit.link_focus(card_buttons, true, false)
	UiKit.link_focus(column, true, false)
	var below: Control = column[1] if column.size() > 1 else _back
	for i in card_buttons.size():
		var b := card_buttons[i]
		b.focus_neighbor_left = b.get_path_to(card_buttons[(i - 1 + card_buttons.size()) % card_buttons.size()])
		b.focus_neighbor_right = b.get_path_to(card_buttons[(i + 1) % card_buttons.size()])
		b.focus_neighbor_top = b.get_path_to(_back)
		b.focus_neighbor_bottom = b.get_path_to(below)
	if not card_buttons.is_empty():
		_back.focus_neighbor_bottom = _back.get_path_to(card_buttons[0])
		below.focus_neighbor_top = below.get_path_to(card_buttons[0])
	var owner_focus := get_viewport().gui_get_focus_owner() if is_inside_tree() else null
	if force_first or owner_focus == null or not is_ancestor_of(owner_focus) or not owner_focus.is_visible_in_tree():
		(column[0] as Control).grab_focus.call_deferred()


func _card_button(card: Node) -> Button:
	if card.get_child_count() == 0 or card.get_child(0).get_child_count() < 4:
		return null
	return card.get_child(0).get_child(3) as Button


func _clear_cards() -> void:
	for child in _cards_box.get_children():
		_cards_box.remove_child(child)   # remove now so new cards keep their names ("Card_gold")
		child.queue_free()


func _rebuild_cards() -> void:
	_clear_cards()
	for skin_id in ShopService.catalog:
		if Skins.is_known(skin_id):
			_cards_box.add_child(_make_card(skin_id, ShopService.catalog[skin_id]))
	_link_focus()


## Stone card: preview, name, price, BUY / SELECT / SELECTED (box child 3: the smoke test reads it).
func _make_card(skin_id: String, info: Dictionary) -> Control:
	var card := PanelContainer.new()
	card.name = "Card_" + skin_id
	card.custom_minimum_size = CARD_SIZE
	card.add_theme_stylebox_override(&"panel", UiKit.menu_panel_style(18))
	var box := VBoxContainer.new()
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 8)
	card.add_child(box)

	var preview := TextureRect.new()
	var card_frames := Skins.get_frames_for(skin_id)
	var card_anim := &"idle_front" if card_frames.has_animation(&"idle_front") else &"idle"   # facing the player
	preview.texture = card_frames.get_frame_texture(card_anim, 0)
	preview.material = Skins.get_material_for(skin_id)
	preview.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	preview.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	preview.custom_minimum_size = PREVIEW_SIZE
	box.add_child(preview)

	box.add_child(UiKit.menu_label(str(info.get("name", skin_id)).to_upper(), 20))
	var price: Variant = info.get("price", 0)
	var price_text := Texts.t("shop_free") if _is_free(price) else Texts.t("shop_price", { "price": _format_price(price) })
	box.add_child(UiKit.menu_label(price_text, 16, UiKit.ACCENT))

	var text := ""
	var action := func() -> void: pass
	var selected := Skins.current_skin() == skin_id
	if selected:
		text = Texts.t("shop_selected")
	elif SaveData.has_skin(skin_id):
		text = Texts.t("shop_select")
		action = func() -> void: Skins.set_skin(skin_id)
	elif not SaveData.is_logged_in():
		text = Texts.t("shop_login_to_buy")
		action = open_login
	else:
		text = Texts.t("shop_buy")
		action = _on_buy_pressed.bind(skin_id)
	var button := UiKit.menu_button(text.to_upper(), action, Vector2(180, 46))
	button.disabled = selected
	box.add_child(button)
	return card


## BUY: first how to pay (QR code on a phone, or the browser here), then the purchase.
func _on_buy_pressed(skin_id: String) -> void:
	if not SaveData.is_logged_in():
		open_login()
		return
	_method_skin = skin_id
	_method.show()
	_method_qr.grab_focus.call_deferred()


func _build_method_overlay() -> void:
	_method = UiKit.backdrop(Color(0, 0, 0, 0.6))
	add_child(_method)
	var panel := UiKit.menu_panel(Vector2(620, 330))
	_method.add_child(panel)
	var box := VBoxContainer.new()
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 14)
	panel.add_child(box)
	box.add_child(UiKit.menu_label(Texts.t("shop_method_title"), 24, UiKit.ACCENT))
	var size := Vector2(380, 54)
	_method_qr = UiKit.menu_button(Texts.t("shop_method_qr").to_upper(), func() -> void: _choose_method(true), size)
	_method_browser = UiKit.menu_button(Texts.t("shop_method_browser").to_upper(), func() -> void: _choose_method(false), size)
	_method_back = UiKit.menu_button(Texts.t("shop_back").to_upper(), _close_method, size)
	for b: Button in [_method_qr, _method_browser, _method_back]:
		b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		box.add_child(b)
	UiKit.link_focus([_method_qr, _method_browser, _method_back], true, false)
	_method.hide()


func _close_method() -> void:
	_method.hide()
	_link_focus()


func _choose_method(by_qr: bool) -> void:
	_method.hide()
	_start_buy(_method_skin, by_qr)


func _start_buy(skin_id: String, by_qr: bool) -> void:
	_by_qr = by_qr
	_set_status("")
	_show_waiting(true)
	var r: Dictionary = await ShopService.buy(skin_id, not by_qr)
	if r.ok:
		return   # waiting overlay stays until purchase_state_changed
	_show_waiting(false)
	_show_buy_error(str(r.error))


func _show_buy_error(error: String) -> void:
	match error:
		"login_required":
			open_login()
		"already_owned":
			_set_status(Texts.t("shop_already_owned"))
			_rebuild_cards()
		"invalid_email":
			_set_status(Texts.t("shop_invalid_email"))
		"offline", "payment_unavailable":
			_set_status(Texts.t("shop_offline"))
		_:
			_set_status(Texts.t("shop_error", { "error": error }))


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

