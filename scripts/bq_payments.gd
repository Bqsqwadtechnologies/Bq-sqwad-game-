extends Node
## Real-money coin packs through Google Play Billing (Phase 3), or the Amazon Appstore IAP plugin in the Amazon build.
## The Play Billing plugin (addons/GodotGooglePlayBilling) is added by the Play Store release build only.
## When it isn't there (test APKs, desktop, tests) the game keeps its TEST MODE behaviour: packs are free.
##
## Purchase flow: buy(pack) -> Google Play sheet -> purchase updated -> consume -> coins added once per
## purchase token (tokens are remembered so a pack is never paid out twice). Purchases left unfinished
## (app closed mid-way) are picked up and paid out on the next start.
## Product ids in Play Console must match the price-list ids: coins_500, coins_1200, coins_3000, coins_10000.

signal purchase_finished(pack_id: String, ok: bool, message: String)
signal prices_updated

const ADDON_CLIENT := "res://addons/GodotGooglePlayBilling/BillingClient.gd"
const LEDGER := "user://bq_purchases.cfg"
const PURCHASED := 1
const PENDING := 2
const RC_OK := 0
const RC_USER_CANCELED := 1
const RC_ALREADY_OWNED := 7

var client: Object = null
var connected := false
var play_prices: Dictionary = {}       # pack id -> "₦1,500" etc. from Google Play
var _paid_tokens: Dictionary = {}      # purchase token -> pack id
var _consuming: Dictionary = {}        # purchase token -> pack id
## AMAZON APPSTORE IAP (Amazon build only): Engine singleton "AmazonIAP" from android_plugins/amazon_iap.
## Receipt ids are used as purchase tokens in the same ledger, so a receipt is never paid out twice.
var amazon: Object = null
var amazon_ready := false

func _ready() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(LEDGER) == OK:
		for t in cfg.get_section_keys("paid") if cfg.has_section("paid") else []:
			_paid_tokens[t] = cfg.get_value("paid", t, "")
	if OS.get_name() == "Android" and store_target() != "amazon" and ResourceLoader.exists(ADDON_CLIENT):
		var script: Script = load(ADDON_CLIENT)
		client = script.new()
		client.connected.connect(_on_connected)
		client.disconnected.connect(func(): connected = false)
		client.connect_error.connect(func(_c, _m): connected = false)
		client.query_product_details_response.connect(_on_product_details)
		client.query_purchases_response.connect(_on_purchases)
		client.on_purchase_updated.connect(_on_purchases)
		client.consume_purchase_response.connect(_on_consumed)
		client.start_connection()
	elif OS.get_name() == "Android" and store_target() == "amazon" and Engine.has_singleton("AmazonIAP"):
		amazon = Engine.get_singleton("AmazonIAP")
		attach_amazon(amazon)

## Hooks up the Amazon plugin (or a test double with the same signals/methods).
func attach_amazon(a: Object) -> void:
	amazon = a
	a.connect("user_data", _on_amazon_user)
	a.connect("product_data", _on_amazon_products)
	a.connect("purchase_response", _on_amazon_purchase)
	a.connect("purchase_updates", _on_amazon_updates)
	a.call("init")

## Which store this build is for: "amazon" in the Amazon Appstore build (.github/workflows/amazon-release.yml
## writes res://data/store_target.json), otherwise "play". Amazon builds never load Google Play Billing.
static func store_target() -> String:
	var f := FileAccess.open("res://data/store_target.json", FileAccess.READ)
	if f == null:
		return "play"
	var d = JSON.parse_string(f.get_as_text())
	return String(d.get("store", "play")) if d is Dictionary else "play"

## True when real Google Play payments are live on this device.
func play_available() -> bool:
	return (client != null and connected) or (amazon != null and amazon_ready)

static func pack_ids() -> PackedStringArray:
	var out := PackedStringArray()
	for c in BQEPCatalog.COIN_PACKS:
		out.append(String(c["id"]))
	return out

static func pack_coins(pack_id: String) -> int:
	for c in BQEPCatalog.COIN_PACKS:
		if String(c["id"]) == pack_id:
			return int(c["coins"])
	return 0

## The price to show for a pack: Google Play's local price when known, otherwise the price list.
func price_text(pack_id: String) -> String:
	if play_prices.has(pack_id):
		return String(play_prices[pack_id])
	for c in BQEPCatalog.COIN_PACKS:
		if String(c["id"]) == pack_id:
			return String(BQPriceList.apply(c).get("price", c["price"]))
	return ""

## Starts buying a pack. Returns {"ok", "reason"}: "payment_started" when Google Play opened.
func buy(pack_id: String) -> Dictionary:
	if pack_coins(pack_id) <= 0:
		return {"ok": false, "reason": "unknown_item", "missing": 0}
	if not play_available():
		return {"ok": false, "reason": "payments_not_ready", "missing": 0}
	if amazon != null:
		amazon.call("purchase", pack_id)
		return {"ok": false, "reason": "payment_started", "missing": 0}
	var cloud := get_node_or_null("/root/BQCloud")
	if cloud != null and BQStr.of(cloud.get("player_id")) != "":
		client.set_obfuscated_account_id(BQStr.of(cloud.get("player_id")).sha256_text().left(64))
	var r: Dictionary = client.purchase(pack_id)
	var code := int(r.get("response_code", RC_OK)) if r is Dictionary else RC_OK
	if code != RC_OK:
		if code == RC_ALREADY_OWNED:
			client.query_purchases(0)   # finish the earlier purchase first
		return {"ok": false, "reason": "play_error", "missing": 0, "message": _code_message(code)}
	return {"ok": false, "reason": "payment_started", "missing": 0}

func _on_connected() -> void:
	connected = true
	client.query_product_details(pack_ids(), 0)
	client.query_purchases(0)   # pay out anything finished while the app was closed

func _on_product_details(resp: Dictionary) -> void:
	if int(resp.get("response_code", -99)) != RC_OK:
		return
	for d in Array(resp.get("product_details", [])):
		var offers = d.get("one_time_purchase_offer_details_list")
		if offers is Array and not offers.is_empty():
			play_prices[String(d.get("product_id", ""))] = String(offers[0].get("formatted_price", ""))
	prices_updated.emit()

## Handles both "purchase updated" and "query purchases" results.
func _on_purchases(resp: Dictionary) -> void:
	var code := int(resp.get("response_code", -99))
	if code == RC_USER_CANCELED:
		purchase_finished.emit("", false, "Purchase cancelled.")
		return
	if code != RC_OK:
		if resp.has("purchases") or code != -99:
			purchase_finished.emit("", false, _code_message(code))
		return
	for p in Array(resp.get("purchases", [])):
		handle_purchase(p)

## One purchase from Google Play. Public so tests can feed it.
func handle_purchase(p: Dictionary) -> void:
	var token := String(p.get("purchase_token", ""))
	var ids: Array = Array(p.get("product_ids", []))
	var pack_id := String(ids[0]) if not ids.is_empty() else ""
	if token.is_empty() or pack_coins(pack_id) <= 0:
		return
	match int(p.get("purchase_state", 0)):
		PENDING:
			purchase_finished.emit(pack_id, false, "Payment pending. Your coins arrive as soon as Google Play confirms it.")
		PURCHASED:
			if _paid_tokens.has(token):
				if client != null:
					client.consume_purchase(token)   # already paid out; make sure Play knows it's used
				return
			_consuming[token] = pack_id
			if client != null:
				client.consume_purchase(token)
			else:
				_on_consumed({"response_code": RC_OK, "purchase_token": token})

func _on_consumed(resp: Dictionary) -> void:
	var token := String(resp.get("purchase_token", ""))
	if int(resp.get("response_code", -99)) != RC_OK or not _consuming.has(token):
		return
	var pack_id := String(_consuming[token])
	_consuming.erase(token)
	_pay_out(token, pack_id)

func _pay_out(token: String, pack_id: String) -> void:
	if _paid_tokens.has(token):
		return
	_paid_tokens[token] = pack_id
	var cfg := ConfigFile.new()
	cfg.load(LEDGER)
	cfg.set_value("paid", token, pack_id)
	cfg.save(LEDGER)
	var coins := pack_coins(pack_id)
	var gs := get_node_or_null("/root/BQGameState")
	if gs != null:
		gs.add_credits(coins)
		gs.save_profile()
		gs.notification_requested.emit("COINS ADDED", "+%d coins  •  thank you for supporting BQ SQWAD 27" % coins)
	var cloud := get_node_or_null("/root/BQCloud")
	if cloud != null and cloud.has_method("sync_now"):
		cloud.sync_now()
	purchase_finished.emit(pack_id, true, "+%d coins added." % coins)

func _code_message(code: int) -> String:
	match code:
		RC_USER_CANCELED: return "Purchase cancelled."
		2, 12, -1, -3: return "Google Play isn't reachable right now. Check your internet and try again."
		3: return "Google Play payments aren't available on this phone or account."
		4: return "This coin pack isn't on sale yet."
		RC_ALREADY_OWNED: return "Finishing your earlier purchase first. Try again in a moment."
	return "Google Play couldn't complete the purchase (code %d)." % code

# ------------------------------------------------------------------ Amazon Appstore
func _on_amazon_user(json: String) -> void:
	var d = JSON.parse_string(json)
	amazon_ready = d is Dictionary and String(d.get("status", "")) == "SUCCESSFUL"
	if amazon_ready:
		amazon.call("getProductData", pack_ids())
		amazon.call("getPurchaseUpdates", false)   # pay out anything finished while the app was closed

func _on_amazon_products(json: String) -> void:
	var d = JSON.parse_string(json)
	if not (d is Dictionary) or String(d.get("status", "")) != "SUCCESSFUL":
		return
	var prices = d.get("prices", {})
	if prices is Dictionary:
		for k in prices:
			play_prices[String(k)] = String(prices[k])
	prices_updated.emit()

func _on_amazon_purchase(json: String) -> void:
	var d = JSON.parse_string(json)
	if not (d is Dictionary):
		return
	match String(d.get("status", "")):
		"SUCCESSFUL":
			var r = d.get("receipt", {})
			if r is Dictionary:
				handle_amazon_receipt(r)
		"ALREADY_PURCHASED":
			amazon.call("getPurchaseUpdates", false)
			purchase_finished.emit("", false, "Finishing your earlier purchase first. Try again in a moment.")
		"INVALID_SKU":
			purchase_finished.emit("", false, "This coin pack isn't on sale yet.")
		"NOT_SUPPORTED":
			purchase_finished.emit("", false, "Amazon payments aren't available on this device.")
		_:
			purchase_finished.emit("", false, "Purchase cancelled or Amazon couldn't complete it.")

func _on_amazon_updates(json: String) -> void:
	var d = JSON.parse_string(json)
	if not (d is Dictionary) or String(d.get("status", "")) != "SUCCESSFUL":
		return
	for r in Array(d.get("receipts", [])):
		if r is Dictionary:
			handle_amazon_receipt(r)

## One Amazon receipt (consumable coin pack): pay out once, then tell Amazon it is fulfilled. Public for tests.
func handle_amazon_receipt(r: Dictionary) -> void:
	var rid := String(r.get("receipt_id", ""))
	var pack_id := String(r.get("sku", ""))
	if rid.is_empty() or pack_coins(pack_id) <= 0 or bool(r.get("canceled", false)):
		return
	var token := "amz:" + rid
	if not _paid_tokens.has(token):
		_pay_out(token, pack_id)
	if amazon != null:
		amazon.call("notifyFulfillment", rid)   # also re-sent for already-paid receipts Amazon still lists
