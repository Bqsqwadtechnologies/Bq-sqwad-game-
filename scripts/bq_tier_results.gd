class_name BQTierResults
extends CanvasLayer
## TIER / MISSION RESULTS (owner 22 Dec): "anytime they finish one tier, they will show you every details about the
## tier" — place, points, kills, time, what you were paid, where the ladder put you. Then the REWARDED AD break
## (scripts/bq_ads.gd): "AD STARTS IN 5" with SKIP; watch it to the end for extra BQ Coins. Win, fail, anything.
## Also used on the live match screen (ad_break) while the server finds your team.

signal closed

var info := {}
var ad_state := "none"          # none | countdown | playing | rewarded | skipped | unavailable
var countdown := 0.0
var ad_bonus := 0
var _ad_label: Label
var _skip_btn: Button
var _cont_btn: Button
var _life := 0.0

const GOLD := Color(1.0, 0.82, 0.3)

## info: title, outcome, good (bool), rows [[label, value], ...], coins, credits, xp, placement, auto_close (s)
static func present(host: Node, p_info: Dictionary) -> BQTierResults:
	if host == null or not host.is_inside_tree():
		return null
	var old = host.get_tree().root.get_node_or_null("BQTierResults")
	if old != null:
		old.queue_free()
		old.name = "BQTierResults_old"
	var r := BQTierResults.new()
	r.name = "BQTierResults"
	r.info = p_info
	host.get_tree().root.add_child(r)
	return r

## Live match screen: just the ad card (no results), closes itself when done.
static func ad_break(host: Node, placement := "live_match") -> BQTierResults:
	var ads = host.get_node_or_null("/root/BQAds") if host != null and host.is_inside_tree() else null
	if ads == null or not ads.can_show() or not bool(ads.cfg("live_match_screen", true)):
		return null
	return present(host, {"title": "LIVE MATCH", "outcome": "FINDING YOUR TEAM…", "good": true, "rows": [],
		"placement": placement, "ad_only": true})

## The ladder result as rows (shared by Tiers 45-50).
static func ladder_rows(tier: int, ladder: Dictionary) -> Array:
	var rows := []
	var res := String(ladder.get("result", ""))
	if res != "":
		var word := {"promoted": "PROMOTED ▲ to Tier %d" % int(ladder.get("new_tier", tier - 1)),
			"relegated": "RELEGATED ▼ to Tier %d" % int(ladder.get("new_tier", tier + 1)), "stay": "STAY in Tier %d" % tier}
		rows.append(["Ladder", String(word.get(res, res.to_upper()))])
	return rows

## Every detail of a finished live tier, read off the mission node (Tiers 45-50 share these fields).
static func for_tier(m: Node, tier: int, mode: String, outcome: String, good: bool, ladder: Dictionary, extra_rows := []) -> BQTierResults:
	var rows := []
	rows.append(["Mode", "TIER %d — %s" % [tier, mode]])
	if m.has_method("my_team"):
		rows.append(["Your team", "TEAM %d" % (int(m.my_team()) + 1)])
	var place := int(m.get("finish_place")) if m.get("finish_place") != null else 0
	if place > 0:
		var of := int(m.teams_present()) if m.has_method("teams_present") else 0
		rows.append(["Place", ("%d of %d" % [place, of]) if of > 0 else str(place)])
	var tp = m.get("team_points")
	if tp is Dictionary and m.has_method("my_team"):
		rows.append(["Team points", int(tp.get(m.my_team(), 0))])
	var td = m.get("team_damage")
	if td is Dictionary and m.has_method("my_team"):
		rows.append(["Team damage", "%d%%" % int(td.get(m.my_team(), 0.0))])
	var k = m.get("my_kills")
	if k is Dictionary:
		for key in k:
			if int(k[key]) > 0:
				rows.append(["Kills — " + String(key).capitalize(), int(k[key])])
	var tl = m.get("time_left")
	if tl != null:
		var played := maxi(0, 900 - int(tl))
		rows.append(["Time", "%d:%02d" % [played / 60, played % 60]])
	rows.append_array(extra_rows)
	rows.append_array(ladder_rows(tier, ladder))
	return present(m, {"title": "TIER %d RESULTS" % tier, "outcome": outcome, "good": good, "rows": rows,
		"coins": int(ladder.get("coins", 0)), "credits": int(ladder.get("credits", 0)), "xp": int(ladder.get("xp", 0)),
		"placement": "tier_%d" % tier})

func _ready() -> void:
	layer = 90
	add_to_group("bq_modal")
	process_mode = Node.PROCESS_MODE_ALWAYS
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.72)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(dim)
	var panel := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.06, 0.07, 0.1, 0.96)
	sb.border_color = GOLD if bool(info.get("good", true)) else Color(0.9, 0.2, 0.18)
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(14)
	sb.set_content_margin_all(22)
	panel.add_theme_stylebox_override("panel", sb)
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.custom_minimum_size = Vector2(520, 0)
	panel.position = Vector2(-260, -230)
	add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	panel.add_child(box)
	box.add_child(_lab(String(info.get("title", "MISSION")), 15, Color(0.75, 0.78, 0.85)))
	box.add_child(_lab(String(info.get("outcome", "")), 28, sb.border_color))
	if not bool(info.get("ad_only", false)):
		var grid := GridContainer.new()
		grid.columns = 2
		grid.add_theme_constant_override("h_separation", 28)
		box.add_child(grid)
		for r in info.get("rows", []):
			grid.add_child(_lab(String(r[0]), 16, Color(0.7, 0.72, 0.78), HORIZONTAL_ALIGNMENT_LEFT))
			grid.add_child(_lab(str(r[1]), 16, Color.WHITE, HORIZONTAL_ALIGNMENT_RIGHT))
		var pay := []
		if int(info.get("coins", 0)) > 0: pay.append("◎ %d BQ COIN" % int(info["coins"]))
		if int(info.get("credits", 0)) > 0: pay.append("✦ %d BQ CREDITS" % int(info["credits"]))
		if int(info.get("xp", 0)) > 0: pay.append("+%d XP" % int(info["xp"]))
		if not pay.is_empty():
			box.add_child(_lab("EARNED  " + "   ".join(pay), 18, GOLD))
	_ad_label = _lab("", 17, Color(0.55, 0.85, 1.0))
	box.add_child(_ad_label)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 16)
	box.add_child(row)
	_skip_btn = _btn("SKIP AD", Color(0.25, 0.27, 0.32))
	_skip_btn.pressed.connect(skip_ad)
	row.add_child(_skip_btn)
	_cont_btn = _btn("CONTINUE ▶", Color(0.85, 0.62, 0.12))
	_cont_btn.pressed.connect(close)
	row.add_child(_cont_btn)
	var ads := get_node_or_null("/root/BQAds")
	var want := bool(info.get("ad_only", false)) or (ads != null and bool(ads.cfg("after_tier" if String(info.get("placement", "")).begins_with("tier") else "after_mission", true)))
	if ads != null and want and ads.can_show():
		ad_state = "countdown"
		countdown = float(ads.cfg("countdown_seconds", 5))
		ad_bonus = ads.reward_coins(int(info.get("coins", 0)))
		_cont_btn.visible = false
	else:
		ad_state = "unavailable"
		_skip_btn.visible = false
		if bool(info.get("ad_only", false)):
			close.call_deferred()
	_refresh()

func _process(delta: float) -> void:
	_life += delta
	if ad_state == "countdown":
		countdown -= delta
		if countdown <= 0.0:
			play_ad()
		_refresh()
	var auto := float(info.get("auto_close", 25.0))
	if auto > 0.0 and _life > auto and ad_state != "playing" and ad_state != "countdown":
		close()

func play_ad() -> void:
	if ad_state != "countdown":
		return
	ad_state = "playing"
	_skip_btn.visible = false
	_refresh()
	var ads := get_node_or_null("/root/BQAds")
	if ads == null:
		_ad_done(false)
		return
	ads.show_rewarded(String(info.get("placement", "mission")), _ad_done)

func _ad_done(rewarded: bool) -> void:
	if not is_inside_tree():
		return
	ad_state = "rewarded" if rewarded else "skipped"
	if rewarded and ad_bonus > 0:
		var gs := get_node_or_null("/root/BQGameState")
		if gs != null and gs.has_method("add_coins"):
			gs.add_coins(ad_bonus)
		# (BQWallet splashes every coin gain by itself)
	_cont_btn.visible = true
	_refresh()
	if bool(info.get("ad_only", false)):
		close()

func skip_ad() -> void:
	if ad_state == "countdown":
		ad_state = "skipped"
		_skip_btn.visible = false
		_cont_btn.visible = true
		_refresh()
		if bool(info.get("ad_only", false)):
			close()

func close() -> void:
	if is_queued_for_deletion():
		return
	closed.emit()
	queue_free()

func _refresh() -> void:
	if _ad_label == null:
		return
	match ad_state:
		"countdown":
			_ad_label.text = "▶ AD STARTS IN %d — WATCH IT ALL FOR +%d BQ COIN" % [ceili(maxf(countdown, 0.0)), ad_bonus]
		"playing":
			_ad_label.text = "AD PLAYING…"
		"rewarded":
			_ad_label.text = "THANKS FOR WATCHING  +%d BQ COIN" % ad_bonus
		_:
			_ad_label.text = ""

func _lab(t: String, size: int, col: Color, align := HORIZONTAL_ALIGNMENT_CENTER) -> Label:
	var l := Label.new()
	l.text = t
	l.horizontal_alignment = align
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	l.add_theme_constant_override("outline_size", 3)
	return l

func _btn(t: String, col: Color) -> Button:
	var b := Button.new()
	b.text = t
	b.custom_minimum_size = Vector2(180, 54)
	b.add_theme_font_size_override("font_size", 18)
	var s := StyleBoxFlat.new()
	s.bg_color = col
	s.set_corner_radius_all(10)
	b.add_theme_stylebox_override("normal", s)
	b.add_theme_stylebox_override("hover", s)
	b.add_theme_stylebox_override("pressed", s)
	return b
