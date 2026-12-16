extends CanvasLayer
## BQWallet (autoload): the two BQ currencies on screen everywhere.
##   BQ COIN    — gold coin  (BQGameState.bq_coins, signal coins_changed)
##   BQ CREDITS — blue gem   (BQGameState.credits,  signal credits_changed)
## In game: two big pills at the top centre. On the home page the page's own pills are used
## (nodes named "CoinsLabel" / "CreditsLabel").
## Whenever either amount goes UP, icons splash and scatter across the whole screen, hang for a
## moment, then fly into their counter, which pops, with "+N BQ COIN / BQ CREDITS" in the middle.

const GOLD := Color(1.0, 0.8, 0.2)
const BLUE := Color(0.35, 0.75, 1.0)

var _last := {"coin": -1, "credit": -1}
var _bar: HBoxContainer
var _labels := {}
var _icons := {}
var _pills := {}
var _fx_root: Control
var bursts_played := 0            # for tests

func _ready() -> void:
	layer = 95
	process_mode = Node.PROCESS_MODE_ALWAYS
	_fx_root = Control.new()
	_fx_root.name = "WalletFX"
	_fx_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fx_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_fx_root)
	_bar = HBoxContainer.new()
	_bar.name = "WalletBar"
	_bar.add_theme_constant_override("separation", 12)
	_bar.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_bar.position = Vector2(-205, 130)   # under the route banner + weapon bar (clear of both)
	_bar.size = Vector2(410, 52)
	_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_bar)
	_make_pill("coin", "BQ COIN", GOLD, Color(0.14, 0.08, 0.0, 0.92))
	_make_pill("credit", "BQ CREDITS", BLUE, Color(0.0, 0.07, 0.18, 0.92))
	call_deferred("_hook")

func _make_pill(kind: String, unit: String, col: Color, bg: Color) -> void:
	var p := PanelContainer.new()
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = col
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(18)
	sb.content_margin_left = 8
	sb.content_margin_right = 14
	sb.content_margin_top = 4
	sb.content_margin_bottom = 4
	sb.shadow_color = Color(col, 0.45)
	sb.shadow_size = 8
	p.add_theme_stylebox_override("panel", sb)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	p.add_child(h)
	var ic := BQWalletIcon.make(kind, 38)
	h.add_child(ic)
	var l := Label.new()
	l.name = "Coins" if kind == "coin" else "Credits"
	l.text = "0 " + unit
	l.add_theme_font_size_override("font_size", 21)
	l.add_theme_color_override("font_color", col.lightened(0.25))
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	l.add_theme_constant_override("outline_size", 5)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	h.add_child(l)
	_bar.add_child(p)
	_labels[kind] = l
	_icons[kind] = ic
	_pills[kind] = p

func _hook() -> void:
	var gs := get_node_or_null("/root/BQGameState")
	if gs == null:
		return
	if gs.has_signal("credits_changed") and not gs.credits_changed.is_connected(_on_credits):
		gs.credits_changed.connect(_on_credits)
	if gs.has_signal("coins_changed") and not gs.coins_changed.is_connected(_on_coins):
		gs.coins_changed.connect(_on_coins)
	_last["credit"] = int(gs.credits)
	_last["coin"] = int(gs.get("bq_coins")) if gs.get("bq_coins") != null else 0
	_refresh()

func _process(_d: float) -> void:
	var scene := get_tree().current_scene
	# Owner's rule: BQ COIN / BQ CREDITS live on the HOME PAGE only (it draws its own big pills).
	# They never show during a game (3D mission/city scenes); 2D menus outside home still show the bar.
	_bar.visible = scene != null and not (scene is BQHomePage) and not (scene is Node3D) and not _is_capture_or_test()
	var t := Time.get_ticks_msec() * 0.001
	(_icons["coin"] as BQWalletIcon).spin = fmod(t * 0.35, 1.0) if fmod(t, 6.0) < 1.0 else 0.0

func _is_capture_or_test() -> bool:
	return false

func _refresh() -> void:
	(_labels["coin"] as Label).text = "%s BQ COIN" % _fmt(max(0, int(_last["coin"])))
	(_labels["credit"] as Label).text = "%s BQ CREDITS" % _fmt(max(0, int(_last["credit"])))

func _on_credits(v: int) -> void:
	_changed("credit", v)

func _on_coins(v: int) -> void:
	_changed("coin", v)

func _changed(kind: String, v: int) -> void:
	var old := int(_last[kind])
	_last[kind] = v
	_refresh()
	if old >= 0 and v > old:
		splash(kind, v - old)

## Target point on screen for a currency (home page pill if present, else our pill).
func _target(kind: String) -> Vector2:
	var scene := get_tree().current_scene
	if scene != null:
		var n := scene.find_child("CoinsLabel" if kind == "coin" else "CreditsLabel", true, false)
		if n is Control and (n as Control).is_visible_in_tree():
			return (n as Control).get_global_rect().get_center()
	var p: Control = _pills[kind]
	if p.is_visible_in_tree():
		return p.get_global_rect().get_center()
	var vs := _fx_root.get_viewport_rect().size
	return Vector2(vs.x * 0.5, 30)

## The splash: icons burst from the middle, scatter over the WHOLE screen, then fly home.
func splash(kind: String, amount: int) -> void:
	bursts_played += 1
	var sc := get_tree().current_scene
	if sc is Node3D:
		return   # in a game: no wallet on screen, the reward shows on the home page / end-of-mission screen
	var vs := _fx_root.get_viewport_rect().size
	if vs.x < 10:
		return
	var center := vs * 0.5
	var target := _target(kind)
	var count := clampi(14 + int(sqrt(float(amount)) * 3.0), 18, 48)
	var col := GOLD if kind == "coin" else BLUE
	for i in count:
		var px := randf_range(34.0, 58.0)
		var ic := BQWalletIcon.make(kind, px)
		ic.position = center - Vector2(px, px) * 0.5
		ic.scale = Vector2(0.2, 0.2)
		ic.spin = randf()
		_fx_root.add_child(ic)
		var spot := Vector2(randf_range(0.04, 0.96) * vs.x, randf_range(0.08, 0.92) * vs.y) - Vector2(px, px) * 0.5
		var tw := ic.create_tween()
		tw.set_parallel(true)
		tw.tween_property(ic, "position", spot, randf_range(0.35, 0.55)).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tw.tween_property(ic, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_property(ic, "rotation", randf_range(-1.2, 1.2), 0.5)
		tw.tween_property(ic, "spin", ic.spin + randf_range(1.0, 3.0), 1.4)
		tw.chain().tween_interval(randf_range(0.15, 0.45))
		tw.chain().tween_property(ic, "position", target - Vector2(px, px) * 0.5, randf_range(0.45, 0.7)).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.parallel().tween_property(ic, "scale", Vector2(0.45, 0.45), 0.6)
		tw.chain().tween_callback(_arrive.bind(kind))
		tw.chain().tween_callback(ic.queue_free)
	# flash ring + big amount text in the middle
	var big := Label.new()
	big.text = "+%s %s" % [_fmt(amount), "BQ COIN" if kind == "coin" else "BQ CREDITS"]
	big.add_theme_font_size_override("font_size", 46)
	big.add_theme_color_override("font_color", col.lightened(0.3))
	big.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	big.add_theme_constant_override("outline_size", 10)
	big.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	big.size = Vector2(vs.x, 70)
	big.position = Vector2(0, center.y - 35)
	big.pivot_offset = big.size * 0.5
	big.scale = Vector2(0.4, 0.4)
	big.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fx_root.add_child(big)
	var bt := big.create_tween()
	bt.tween_property(big, "scale", Vector2(1.1, 1.1), 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	bt.tween_property(big, "scale", Vector2.ONE, 0.12)
	bt.tween_interval(0.7)
	bt.tween_property(big, "position:y", big.position.y - 60.0, 0.45)
	bt.parallel().tween_property(big, "modulate:a", 0.0, 0.45)
	bt.tween_callback(big.queue_free)
	var sfx := get_node_or_null("/root/BQSfx")
	if sfx != null and sfx.has_method("play"):
		if sfx.call("play", "coin") == null:
			sfx.call("play", "casino_chips")

func _arrive(kind: String) -> void:
	var p: Control = _pills[kind]
	if p.is_visible_in_tree():
		p.pivot_offset = p.size * 0.5
		var t := p.create_tween()
		t.tween_property(p, "scale", Vector2(1.12, 1.12), 0.06)
		t.tween_property(p, "scale", Vector2.ONE, 0.12)

static func _fmt(n: int) -> String:
	var s := str(n)
	var out := ""
	while s.length() > 3:
		out = "," + s.substr(s.length() - 3) + out
		s = s.substr(0, s.length() - 3)
	return s + out
