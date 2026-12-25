extends SceneTree
## Amazon Appstore IAP game side (scripts/bq_payments.gd + a stand-in for the AmazonIAP Android plugin).
class FakeAmazon:
	extends Object
	signal user_data(json: String)
	signal product_data(json: String)
	signal purchase_response(json: String)
	signal purchase_updates(json: String)
	var calls := []
	func init() -> void: calls.append("init")
	func getProductData(skus) -> void: calls.append("products:%d" % skus.size())
	func getPurchaseUpdates(_r: bool) -> void: calls.append("updates")
	func purchase(sku: String) -> String: calls.append("buy:" + sku); return "req1"
	func notifyFulfillment(rid: String) -> void: calls.append("fulfil:" + rid)

var fails := 0
func _check(ok: bool, what: String) -> void:
	print(("PASS  " if ok else "FAIL  ") + what)
	if not ok: fails += 1
func _initialize(): _run.call_deferred()
func _run():
	await process_frame
	var pay = root.get_node("BQPayments")
	var gs = root.get_node("BQGameState")
	var fa := FakeAmazon.new()
	pay.attach_amazon(fa)
	_check(fa.calls == ["init"], "plugin started")
	_check(not pay.play_available(), "not ready before Amazon answers")
	fa.user_data.emit('{"status":"SUCCESSFUL","user_id":"u1","marketplace":"US"}')
	_check(pay.play_available() and "products:4" in fa.calls and "updates" in fa.calls, "user ok -> prices + old purchases asked")
	fa.product_data.emit('{"status":"SUCCESSFUL","prices":{"coins_500":"$0.99"},"unavailable":[]}')
	_check(pay.price_text("coins_500") == "$0.99", "Amazon local price shown")
	var r: Dictionary = pay.buy("coins_1200")
	_check(r["reason"] == "payment_started" and "buy:coins_1200" in fa.calls, "BUY opens the Amazon sheet")
	var before: int = gs.credits
	var rid := "R" + str(Time.get_ticks_usec())
	fa.purchase_response.emit(JSON.stringify({"status": "SUCCESSFUL", "receipt": {"receipt_id": rid, "sku": "coins_1200", "canceled": false}}))
	_check(gs.credits == before + 1200 and ("fulfil:" + rid) in fa.calls, "paid once + fulfilled")
	fa.purchase_updates.emit(JSON.stringify({"status": "SUCCESSFUL", "receipts": [{"receipt_id": rid, "sku": "coins_1200", "canceled": false}], "has_more": false}))
	_check(gs.credits == before + 1200, "the same receipt never pays twice")
	fa.purchase_updates.emit(JSON.stringify({"status": "SUCCESSFUL", "receipts": [{"receipt_id": rid + "c", "sku": "coins_500", "canceled": true}]}))
	_check(gs.credits == before + 1200, "cancelled receipts are ignored")
	var got := []
	pay.purchase_finished.connect(func(id, ok, msg): got.append(msg))
	fa.purchase_response.emit('{"status":"FAILED"}')
	_check(not got.is_empty() and "cancel" in String(got[-1]).to_lower(), "failure reported plainly")
	pay.amazon = null
	pay.amazon_ready = false
	fa.free()
	print("amazon_iap_test: %d failures" % fails)
	quit(1 if fails > 0 else 0)
