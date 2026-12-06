extends Node
## Client for our payment backend (backend/). Owner: Developer B.
## The game never decides that something is paid: it asks the backend, which confirms with Payten.
## Purchase states go out through EventBus.purchase_state_changed(order_id, "waiting"|"paid"|"failed"|"cancelled").

const DEFAULT_BACKEND_URL := "http://localhost:3000"
const CONFIG_PATH := "user://backend.cfg"   # optional: [backend] url="https://..." (e.g. a tunnel)
const POLL_INTERVAL := 2.0
const POLL_TIMEOUT_MS := 5 * 60 * 1000
const REQUEST_TIMEOUT := 10.0

var backend_url: String = DEFAULT_BACKEND_URL
var catalog: Dictionary = {}          # skin_id -> { name, price } from /api/catalog
var current_order_id: String = ""
var current_skin_id: String = ""
var last_payment_url: String = ""
var last_message: String = ""         # failure reason for the UI

var _poll_timer: Timer
var _poll_started_ms: int = 0
var _poll_busy: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS   # keep polling while the game is paused (shop in pause menu)
	backend_url = _read_backend_url()
	_poll_timer = Timer.new()
	_poll_timer.wait_time = POLL_INTERVAL
	_poll_timer.timeout.connect(_poll)
	add_child(_poll_timer)
	SaveData.account_changed.connect(_on_account_changed)
	refresh_entitlements.call_deferred()


## Another account (or the guest): its own skins from the backend.
func _on_account_changed() -> void:
	cancel()
	await refresh_entitlements()
	EventBus.skin_changed.emit(Skins.current_skin())   # the shop and the hero redraw


func is_buying() -> bool:
	return not current_order_id.is_empty()


func is_online() -> bool:
	var r := await _call(HTTPClient.METHOD_GET, "/api/health")
	return r.ok


## Loads skins and prices from the backend. Returns true on success.
func fetch_catalog() -> bool:
	var r := await _call(HTTPClient.METHOD_GET, "/api/catalog")
	if r.ok and r.data is Dictionary and r.data.get("skins") is Dictionary:
		catalog = r.data["skins"]
		return true
	return false


## Server is the source of truth for owned skins; the result is cached in SaveData.
func refresh_entitlements() -> bool:
	var asked_for := SaveData.player_id
	var r := await _call(HTTPClient.METHOD_GET, "/api/entitlements/%s" % asked_for)
	if asked_for != SaveData.player_id:
		return false   # logged in or out meanwhile: that answer belongs to the other player
	if r.ok and r.data is Dictionary and r.data.get("skins") is Array:
		SaveData.set_owned_skins(r.data["skins"])
		return true
	return false


## Starts a purchase: creates the order, opens the Payten page in the browser, starts polling.
## Returns { ok: true, order_id } or { ok: false, error } (error: offline|busy|already_owned|...).
## `open_browser`: open the payment page on this PC (the standard way); false = pay by link, the
## player scans the QR code (fetch_payment_qr) and pays on a phone.
func buy(skin_id: String, open_browser: bool = true) -> Dictionary:
	if is_buying():
		return { "ok": false, "error": "busy" }
	if not SaveData.is_logged_in():
		return { "ok": false, "error": "login_required" }   # guests play, accounts buy
	last_message = ""
	var r := await _call(HTTPClient.METHOD_POST, "/api/purchase", {
		"playerId": SaveData.player_id,
		"skinId": skin_id,
		"email": SaveData.email,
		"name": SaveData.player_name,
	})
	if not r.ok:
		var err: String = r.data.get("error", r.error) if r.data is Dictionary else r.error
		if err == "already_owned":
			await refresh_entitlements()
		return { "ok": false, "error": err }
	current_order_id = str(r.data["orderId"])
	current_skin_id = skin_id
	last_payment_url = str(r.data["paymentUrl"])
	if open_browser:
		OS.shell_open(last_payment_url)
	_poll_started_ms = Time.get_ticks_msec()
	_poll_timer.start()
	EventBus.purchase_state_changed.emit(current_order_id, "waiting")
	return { "ok": true, "order_id": current_order_id }


## Opens the payment page again (if the player closed the browser tab).
func reopen_payment_page() -> void:
	if is_buying() and not last_payment_url.is_empty():
		OS.shell_open(last_payment_url)


## Pay by link: the payment page of the order being bought as a QR code (the backend makes the PNG),
## so the player can scan it and pay on a phone. null if there is none (no order, offline).
func fetch_payment_qr() -> Texture2D:
	if not is_buying():
		return null
	var order_id := current_order_id
	var http := HTTPRequest.new()
	http.timeout = REQUEST_TIMEOUT
	add_child(http)
	if http.request(backend_url + "/api/purchase/%s/qr.png" % order_id) != OK:
		http.queue_free()
		return null
	var res: Array = await http.request_completed   # [result, code, headers, body]
	http.queue_free()
	if res[0] != HTTPRequest.RESULT_SUCCESS or int(res[1]) != 200 or order_id != current_order_id:
		return null
	var image := Image.new()
	if image.load_png_from_buffer(res[3]) != OK:
		return null
	return ImageTexture.create_from_image(image)


## Stops waiting. The order stays PENDING on the server (that is fine).
func cancel() -> void:
	if is_buying():
		_finish("cancelled")


func _poll() -> void:
	if _poll_busy or not is_buying():
		return
	if Time.get_ticks_msec() - _poll_started_ms > POLL_TIMEOUT_MS:
		last_message = "timeout"
		_finish("failed")
		return
	_poll_busy = true
	var order_id := current_order_id
	var r := await _call(HTTPClient.METHOD_GET, "/api/purchase/%s" % order_id)
	_poll_busy = false
	if order_id != current_order_id or not r.ok or not (r.data is Dictionary):
		return   # cancelled meanwhile, or a network hiccup: try again next tick
	match str(r.data.get("status", "")):
		"PAID":
			SaveData.add_skins([current_skin_id])
			await refresh_entitlements()
			_finish("paid")
		"FAILED":
			last_message = str(r.data.get("message", ""))
			_finish("failed")


func _finish(state: String) -> void:
	_poll_timer.stop()
	var order_id := current_order_id
	current_order_id = ""
	last_payment_url = ""
	EventBus.purchase_state_changed.emit(order_id, state)


## One HTTP call. Returns { ok, code, data, error }. data is the parsed JSON (also for 4xx errors).
func _call(method: int, path: String, body: Dictionary = {}) -> Dictionary:
	var http := HTTPRequest.new()
	http.timeout = REQUEST_TIMEOUT
	add_child(http)
	var payload := "" if method == HTTPClient.METHOD_GET else JSON.stringify(body)
	var err := http.request(backend_url + path, ["Content-Type: application/json"], method, payload)
	if err != OK:
		http.queue_free()
		return { "ok": false, "code": 0, "data": null, "error": "offline" }
	var res: Array = await http.request_completed   # [result, code, headers, body]
	http.queue_free()
	if res[0] != HTTPRequest.RESULT_SUCCESS:
		return { "ok": false, "code": 0, "data": null, "error": "offline" }
	var code: int = res[1]
	var data: Variant = JSON.parse_string((res[3] as PackedByteArray).get_string_from_utf8())
	return { "ok": code < 400, "code": code, "data": data, "error": "" if code < 400 else "http_%d" % code }


func _read_backend_url() -> String:
	var env := OS.get_environment("DR_BACKEND_URL")
	if not env.is_empty():
		return env.trim_suffix("/")
	var cfg := ConfigFile.new()
	if cfg.load(CONFIG_PATH) == OK:
		return str(cfg.get_value("backend", "url", DEFAULT_BACKEND_URL)).trim_suffix("/")
	return DEFAULT_BACKEND_URL
