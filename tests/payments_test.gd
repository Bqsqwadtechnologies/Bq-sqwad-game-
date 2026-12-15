extends SceneTree
## Google Play coin packs: test-mode fallback, payout once per purchase, pending payments, and the store wiring.
var fails := 0
func _check(ok: bool, what: String) -> void:
	print(("PASS  " if ok else "FAIL  ") + what)
	if not ok: fails += 1
func _initialize(): _run.call_deferred()
func _run():
	await process_frame
	var pay = root.get_node_or_null("BQPayments")
	var gs = root.get_node("BQGameState")
	_check(pay != null, "payments service runs")
	_check(not pay.play_available(), "no Google Play off-phone: test mode stays on")
	_check(pay.pack_ids().size() == 4 and pay.pack_coins("coins_3000") == 3000, "four coin packs match the price list")
	_check(pay.price_text("coins_500") != "", "packs have a price to show")
	var before: int = gs.credits
	var r: Dictionary = gs.ep_claim_coin_pack("coins_500")
	_check(r["ok"] and gs.credits == before + 500, "test mode still adds the pack for free")
	# a confirmed Google Play purchase pays out exactly once
	var token := "test-token-" + str(Time.get_ticks_usec())
	var got := []
	pay.purchase_finished.connect(func(id, ok, msg): got.append([id, ok, msg]))
	before = gs.credits
	pay.handle_purchase({"purchase_token": token, "product_ids": ["coins_1200"], "purchase_state": 1})
	_check(gs.credits == before + 1200, "a confirmed purchase adds its coins")
	pay.handle_purchase({"purchase_token": token, "product_ids": ["coins_1200"], "purchase_state": 1})
	_check(gs.credits == before + 1200, "the same purchase never pays twice")
	_check(ConfigFile.new().load(pay.LEDGER) == OK, "paid purchases are remembered")
	before = gs.credits
	pay.handle_purchase({"purchase_token": token + "p", "product_ids": ["coins_500"], "purchase_state": 2})
	_check(gs.credits == before and not got.is_empty() and "pending" in String(got[-1][2]).to_lower(), "a pending payment waits for Google Play")
	pay.handle_purchase({"purchase_token": token + "x", "product_ids": ["sword_x"], "purchase_state": 1})
	_check(gs.credits == before, "unknown products are ignored")
	pay._on_purchases({"response_code": 1})
	_check(String(got[-1][2]) == "Purchase cancelled.", "cancelling is reported plainly")
	print("payments_test: %d failures" % fails)
	quit(1 if fails > 0 else 0)
