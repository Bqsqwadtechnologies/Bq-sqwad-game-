extends SceneTree
## Tier results screen + rewarded ad break (scripts/bq_tier_results.gd, scripts/bq_ads.gd).
var failures := 0
func check(ok: bool, what: String) -> void:
	print(("ok    " if ok else "FAIL  ") + what)
	if not ok: failures += 1

func _initialize() -> void:
	_run.call_deferred()

func _card() -> BQTierResults:
	return root.get_node_or_null("BQTierResults")

func _run() -> void:
	var ads = root.get_node_or_null("BQAds")
	var gs = root.get_node_or_null("BQGameState")
	check(ads != null, "BQAds autoload is there")
	check(not ads.real_ads(), "no phone here: no real AdMob calls")
	check(ads.unit_id() == ads.TEST_REWARDED_INTERSTITIAL, "no ad unit set yet -> Google TEST ad unit")
	check(not ads.can_show(), "no ad loaded -> nothing to show")
	# no ad available: card still shows every detail, CONTINUE right away
	var host := Node.new(); root.add_child(host)
	var c := BQTierResults.present(host, {"title": "TIER 49 RESULTS", "outcome": "PLACE 2", "rows": [["Place", "2 of 15"], ["Team damage", "31%"]], "coins": 300, "credits": 10, "xp": 400, "placement": "tier_49"})
	await process_frame
	check(c != null and c.ad_state == "unavailable" and c._cont_btn.visible, "no ad: results + CONTINUE straight away")
	var texts := []
	for n in c.find_children("*", "Label", true, false): texts.append((n as Label).text)
	var all := " | ".join(texts)
	check(all.contains("2 of 15") and all.contains("31%") and all.contains("300 BQ COIN") and all.contains("10 BQ CREDITS") and all.contains("+400 XP"), "every detail on the card: " + all.left(160))
	c.close(); await process_frame
	# mock ad: countdown -> plays -> reward coins
	ads.mock = true
	ads.mock_watch = true
	var coins0 := int(gs.bq_coins)
	c = BQTierResults.present(host, {"title": "T", "outcome": "WON", "coins": 300, "placement": "tier_50"})
	await process_frame
	check(c.ad_state == "countdown" and c._skip_btn.visible and not c._cont_btn.visible, "ad break: 'AD STARTS IN 5' with SKIP")
	check(c._ad_label.text.contains("AD STARTS IN 5"), c._ad_label.text)
	for i in 6: c._process(1.0)
	await process_frame
	await process_frame
	check(c.ad_state == "rewarded" and int(gs.bq_coins) == coins0 + 300, "watched to the end: +300 BQ Coin (%d -> %d)" % [coins0, int(gs.bq_coins)])
	check(int(gs.credits) >= 0 and c._cont_btn.visible, "CONTINUE after the ad")
	c.close(); await process_frame
	# cooldown: no second ad within 60 s
	c = BQTierResults.present(host, {"title": "T", "outcome": "FAILED", "good": false, "placement": "tier_50"})
	await process_frame
	check(c.ad_state == "unavailable", "only one ad a minute")
	c.close(); await process_frame
	ads._last_show_ms = -1000000
	# skip
	c = BQTierResults.present(host, {"title": "T", "outcome": "FAILED", "good": false, "placement": "tier_49"})
	await process_frame
	var cz := int(gs.bq_coins)
	c.skip_ad()
	check(c.ad_state == "skipped" and int(gs.bq_coins) == cz and ads.shown == 1, "SKIP: no ad, no reward")
	c.close(); await process_frame
	# failing still pays a small ad reward (min 50)
	check(ads.reward_coins(0) == 50, "fail with 0 coins: ad still gives 50")
	# not watched to the end -> no reward
	ads.mock_watch = false
	c = BQTierResults.present(host, {"title": "T", "outcome": "WON", "coins": 100, "placement": "career"})
	await process_frame
	var cw := int(gs.bq_coins)
	c.play_ad(); await process_frame; await process_frame
	check(c.ad_state == "skipped" and int(gs.bq_coins) == cw, "closed early: no reward")
	c.close(); await process_frame
	# live match ad break closes itself
	ads._last_show_ms = -1000000
	ads.mock_watch = true
	var b := BQTierResults.ad_break(host)
	await process_frame
	check(b != null and b.ad_state == "countdown", "live match screen: ad break")
	b.play_ad(); await process_frame; await process_frame; await process_frame
	check(not is_instance_valid(b) or b.is_queued_for_deletion(), "ad break closes itself after the ad")
	check(BQTierResults.ad_break(host) == null, "no ad break inside the cooldown")
	# switch off
	ads._last_show_ms = -1000000
	var lc = root.get_node("BQLiveConfig")
	lc.data["ads"]["enabled"] = false
	check(not ads.can_show(), "ads switched off in live_config -> none")
	lc.data["ads"]["enabled"] = true
	# ladder rows
	var lr := BQTierResults.ladder_rows(49, {"result": "promoted", "new_tier": 48})
	check(lr.size() == 1 and String(lr[0][1]).contains("PROMOTED") and String(lr[0][1]).contains("48"), "ladder row: " + str(lr))
	print("ADS RESULTS: %d failure(s)" % failures)
	quit(failures)
