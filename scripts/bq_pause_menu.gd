extends CanvasLayer
class_name BQPauseMenu
## In-mission pause menu (Phase 2). A small pause button sits at the top centre of the screen;
## pressing it (or ESC / the phone's Back button) freezes the mission and shows:
## RESUME · RESTART · RELOAD WEAPON · CHANGE WEAPON · BUY WEAPON · SETTINGS · HOW TO PLAY ·
## HOMEPAGE, and a BACKGROUND SOUND − / + row (owner, 19 Dec: the noise control lives in the pause menu /
## Settings, not on the HUD).
## CAREER: pause as long as you like. LIVE (online room): the world keeps running for the other players,
## so a pause lasts LIVE_PAUSE_SECONDS with a countdown, then the game resumes by itself.
## Leaving the app (home button, phone call) pauses automatically in both modes.

signal pause_changed(paused: bool)

const GOLD := Color(1.0, 0.8, 0.28)
const NAVY := Color(0.02, 0.05, 0.11, 0.94)
const HOME_SCENE := "res://scenes/home_page.tscn"

var is_open := false
var pause_button: Button
## Owner: "buttons to reduce in-game background noise". One tap steps the city's background noise
## (traffic, crowds, birds, club / TV / place sounds) 100% > 60% > 30% > OFF; it moves the Settings
## "AREA SOUNDS / AMBIENCE" slider too, so the choice is saved. Music and fight sounds are not touched.
const NOISE_LEVELS := [1.0, 0.6, 0.3, 0.0]
const LIVE_PAUSE_SECONDS := 20.0
var live_left := 0.0
var sound_minus: Button
var sound_plus: Button
var noise_button: Button
var backdrop: ColorRect
var panel: PanelContainer
var title_label: Label
var note_label: Label
var buttons: Dictionary = {}
var _froze_tree := false

func _ready() -> void:
	layer = 55
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group("bq_pause_menu")
	_build_ui()
	_show_menu(false)
	get_viewport().size_changed.connect(_layout)
	_layout()
	get_tree().quit_on_go_back = false

func _build_ui() -> void:
	pause_button = Button.new()
	pause_button.name = "PauseButton"
	pause_button.text = "II"
	pause_button.tooltip_text = "Pause (ESC)"
	pause_button.focus_mode = Control.FOCUS_NONE
	pause_button.custom_minimum_size = Vector2(58, 46)
	pause_button.size = Vector2(58, 46)
	pause_button.add_theme_font_size_override("font_size", 22)
	pause_button.add_theme_color_override("font_color", GOLD)
	pause_button.add_theme_stylebox_override("normal", _box(Color(0.02, 0.05, 0.11, 0.72), GOLD, 2))
	pause_button.add_theme_stylebox_override("hover", _box(Color(0.06, 0.1, 0.2, 0.9), GOLD, 2))
	pause_button.add_theme_stylebox_override("pressed", _box(Color(0.2, 0.15, 0.04, 0.95), GOLD, 2))
	pause_button.pressed.connect(open_menu)
	add_child(pause_button)

	backdrop = ColorRect.new()
	backdrop.name = "PauseBackdrop"
	backdrop.color = Color(0.0, 0.01, 0.03, 0.72)
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	backdrop.add_to_group("bq_modal")
	add_child(backdrop)

	panel = PanelContainer.new()
	panel.name = "PausePanel"
	panel.add_theme_stylebox_override("panel", _box(NAVY, GOLD, 3, 18))
	panel.add_to_group("bq_modal")
	add_child(panel)
	var margin := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 26)
	panel.add_child(margin)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 12)
	margin.add_child(column)

	title_label = Label.new()
	title_label.text = "PAUSED"
	title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_label.add_theme_font_size_override("font_size", 34)
	title_label.add_theme_color_override("font_color", GOLD)
	column.add_child(title_label)
	var brand := Label.new()
	brand.text = "BQ SQWAD 27  •  LANDLY CITY"
	brand.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	brand.add_theme_font_size_override("font_size", 13)
	brand.add_theme_color_override("font_color", Color(0.8, 0.86, 0.95))
	column.add_child(brand)
	note_label = Label.new()
	note_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	note_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note_label.add_theme_font_size_override("font_size", 12)
	note_label.add_theme_color_override("font_color", Color(0.55, 0.85, 1.0))
	column.add_child(note_label)

	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 8)
	column.add_child(grid)
	_add_button(grid, "resume", "▶  RESUME", resume)
	_add_button(grid, "restart", "↻  RESTART", restart_mission)
	_add_button(grid, "reload", "⟲  RELOAD WEAPONS (5 COINS)", reload_weapon)
	_add_button(grid, "reload_life", "♥  RELOAD LIFE (COINS)", reload_life)
	_add_button(grid, "eat_food", "🍔  EAT FOOD (10 COINS)", eat_food)
	_add_button(grid, "change_weapon", "⇄  CHANGE WEAPON", change_weapon)
	_add_button(grid, "buy_weapon", "＋  BUY WEAPON", buy_weapon)
	_add_button(grid, "agents", "★  HIRE AGENTS", open_agents)
	_add_button(grid, "settings", "⚙  SETTINGS", open_settings)
	_add_button(grid, "tutorial", "?  HOW TO PLAY", open_tutorial)
	_add_button(grid, "tier_guide", "🏆  HOW TIERS WORK", open_tier_guide)
	_add_button(grid, "recap", "📊  MY RECAP", open_recap)
	_add_button(grid, "invite", "✉  INVITE TO SQUAD", invite_to_squad)
	_add_button(column, "home", "⌂  HOMEPAGE", go_home)
	# BACKGROUND SOUND  [−]  [NOISE 100%]  [+]
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	column.add_child(row)
	var cap := Label.new()
	cap.text = "BACKGROUND SOUND"
	cap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cap.add_theme_font_size_override("font_size", 14)
	cap.add_theme_color_override("font_color", Color(0.8, 0.86, 0.95))
	row.add_child(cap)
	sound_minus = _small_button("−", func(): step_noise(-0.1))
	row.add_child(sound_minus)
	noise_button = _small_button("", cycle_noise)
	noise_button.name = "NoiseButton"
	noise_button.tooltip_text = "Background noise (tap to step down)"
	noise_button.custom_minimum_size = Vector2(118, 42)
	row.add_child(noise_button)
	sound_plus = _small_button("+", func(): step_noise(0.1))
	row.add_child(sound_plus)
	_refresh_noise_label.call_deferred()

func _add_button(parent: Control, key: String, caption: String, callback: Callable) -> void:
	var b := Button.new()
	b.name = key.capitalize().replace(" ", "") + "Button"
	b.text = caption
	b.custom_minimum_size = Vector2(0, 46)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.focus_mode = Control.FOCUS_ALL
	b.add_theme_font_size_override("font_size", 16)
	b.add_theme_color_override("font_color", Color.WHITE)
	b.add_theme_color_override("font_hover_color", GOLD)
	b.add_theme_stylebox_override("normal", _box(Color(0.07, 0.12, 0.22, 0.95), Color(0.3, 0.42, 0.62), 1, 10))
	b.add_theme_stylebox_override("hover", _box(Color(0.1, 0.17, 0.3, 1.0), GOLD, 2, 10))
	b.add_theme_stylebox_override("focus", _box(Color(0.1, 0.17, 0.3, 1.0), GOLD, 2, 10))
	b.add_theme_stylebox_override("pressed", _box(Color(0.25, 0.18, 0.05, 1.0), GOLD, 2, 10))
	b.pressed.connect(callback)
	parent.add_child(b)
	buttons[key] = b

func _small_button(caption: String, callback: Callable) -> Button:
	var b := Button.new()
	b.text = caption
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(46, 42)
	b.add_theme_font_size_override("font_size", 18)
	b.add_theme_color_override("font_color", GOLD)
	b.add_theme_stylebox_override("normal", _box(Color(0.07, 0.12, 0.22, 0.95), GOLD, 2, 21))
	b.add_theme_stylebox_override("hover", _box(Color(0.1, 0.17, 0.3, 1.0), GOLD, 2, 21))
	b.add_theme_stylebox_override("pressed", _box(Color(0.25, 0.18, 0.05, 1.0), GOLD, 2, 21))
	b.pressed.connect(callback)
	return b

func _box(bg: Color, border: Color, width := 1, radius := 12) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(width)
	s.set_corner_radius_all(radius)
	s.content_margin_left = 10
	s.content_margin_right = 10
	return s

func _layout() -> void:
	var vp := get_viewport().get_visible_rect().size
	# beside (not on top of) the centred route banner "TURN LEFT IN 6 m"
	pause_button.position = Vector2(vp.x * 0.5 + 172.0, 10)
	var w: float = min(560.0, vp.x - 32.0)
	var h: float = min(520.0, vp.y - 24.0)
	panel.size = Vector2(w, h)
	panel.position = (vp - panel.size) * 0.5
	if agents_panel != null:
		agents_panel.size = panel.size
		agents_panel.position = panel.position

func _show_menu(show: bool) -> void:
	backdrop.visible = show
	panel.visible = show
	pause_button.visible = not show

## True while an online room is active: the world must keep running for the other players.
func _online() -> bool:
	var online := get_node_or_null("/root/BQOnline")
	return online != null and bool(online.get("in_room"))

func open_menu() -> void:
	if is_open:
		return
	is_open = true
	_release_held_input()
	_froze_tree = not _online()
	live_left = 0.0 if _froze_tree else LIVE_PAUSE_SECONDS
	_refresh_live_note()
	note_label.visible = not _froze_tree
	if buttons.has("invite"):
		(buttons["invite"] as Button).visible = _online()   # only in a live sqwad
	if _froze_tree:
		get_tree().paused = true
	_show_menu(true)
	_layout()
	(buttons["resume"] as Button).grab_focus()
	pause_changed.emit(true)

func resume() -> void:
	if not is_open:
		return
	is_open = false
	var settings := _settings()
	if settings != null and settings.settings_open:
		settings.close_settings()
	_show_menu(false)
	if _froze_tree:
		get_tree().paused = false
	_froze_tree = false
	live_left = 0.0
	pause_changed.emit(false)

func restart_mission() -> void:
	resume()
	get_tree().paused = false
	get_tree().reload_current_scene()

func open_settings() -> void:
	var settings := _settings()
	if settings == null:
		return
	settings.process_mode = Node.PROCESS_MODE_ALWAYS
	panel.visible = false
	if not settings.settings_open:
		settings.toggle_settings()

## HOW TIERS WORK guide (scripts/bq_tier_guide.gd) over the pause menu.
func open_tier_guide() -> void:
	get_tree().root.add_child(BQTierGuide.new())

## MY RECAP: this month's stats so far (scripts/bq_stats.gd); in December, the whole year.
func open_recap() -> void:
	var st := get_node_or_null("/root/BQStats")
	if st != null:
		var d := Time.get_date_dict_from_system()
		var r: Node = st.open_recap("year" if int(d["month"]) == 12 else "month")
		if r is CanvasLayer:
			(r as CanvasLayer).layer = 120
			r.process_mode = Node.PROCESS_MODE_ALWAYS

func open_tutorial() -> void:
	var tutorial := get_tree().get_first_node_in_group("bq_tutorial")
	if tutorial != null and tutorial.has_method("start"):
		resume()  # the guide is hands-on: the hero has to move, jump and fight
		tutorial.start(true)

## Called by the settings / tutorial overlays when they close while the game is paused.
func child_overlay_closed() -> void:
	if is_open:
		panel.visible = true
		(buttons["resume"] as Button).grab_focus()

func go_home() -> void:
	is_open = false
	get_tree().paused = false
	get_tree().change_scene_to_file(HOME_SCENE)

func noise_level() -> float:
	var audio := get_node_or_null("/root/BQGameAudio")
	return float(audio.area_sound_volume) if audio != null else 1.0

func cycle_noise() -> void:
	var cur := noise_level()
	var next := 0.0
	for i in NOISE_LEVELS.size():
		if cur > float(NOISE_LEVELS[i]) + 0.01:
			next = float(NOISE_LEVELS[i]); break
	if cur <= 0.01:
		next = 1.0
	var st := _settings()
	if st != null and st.area_sound_slider != null:
		st.area_sound_slider.value = next   # runs the Settings handler: applies + saves
	var audio := get_node_or_null("/root/BQGameAudio")
	if audio != null and audio.has_method("set_area_sound_volume"):
		audio.set_area_sound_volume(next)
	_refresh_noise_label()

func _refresh_noise_label() -> void:
	if noise_button == null:
		return
	var v := noise_level()
	noise_button.text = "NOISE OFF" if v <= 0.01 else "NOISE %d%%" % int(round(v * 100.0))

func _settings() -> BQGameSettings:
	return get_parent().get_node_or_null("Settings") as BQGameSettings if get_parent() != null else null

func _release_held_input() -> void:
	for action in InputMap.get_actions():
		if not String(action).begins_with("ui_") and Input.is_action_pressed(action):
			Input.action_release(action)
	var mobile := get_parent().get_node_or_null("MobileControls") if get_parent() != null else null
	if mobile != null and mobile.has_method("_release_all"):
		mobile._release_all()

func _unhandled_input(event: InputEvent) -> void:
	var back: bool = event.is_action_pressed("ui_cancel") or (event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE)
	if not back:
		return
	get_viewport().set_input_as_handled()
	var settings := _settings()
	if settings != null and settings.settings_open:
		settings.close_settings()
		child_overlay_closed()
	elif is_open:
		resume()
	else:
		open_menu()

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		if is_open:
			resume()
		else:
			open_menu()
	elif what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		if not is_open and is_inside_tree() and not OS.has_feature("editor") and DisplayServer.get_name() != "headless":
			open_menu()

## LIVE rule: a pause in an online room lasts LIVE_PAUSE_SECONDS, then the game comes back by itself.
func _process(delta: float) -> void:
	if not is_open or _froze_tree or live_left <= 0.0:
		return
	live_left = maxf(0.0, live_left - delta)
	_refresh_live_note()
	if live_left <= 0.0:
		var settings := _settings()
		if settings != null and settings.settings_open:
			settings.close_settings()
		resume()

func _refresh_live_note() -> void:
	if note_label == null:
		return
	note_label.text = "" if _froze_tree else "LIVE — the match keeps going. Back in %d s" % int(ceil(live_left))

func is_live_pause() -> bool:
	return is_open and not _froze_tree

func _player() -> Node:
	var scene := get_tree().current_scene
	if scene != null and scene.has_node("Player"):
		return scene.get_node("Player")
	return get_node_or_null("/root/Player")

func _game_state() -> Node:
	return get_node_or_null("/root/BQGameState")

func _toast(title: String, msg: String) -> void:
	var gs := _game_state()
	if gs != null and gs.has_signal("notification_requested"):
		gs.notification_requested.emit(title, msg)
	note_label.text = msg
	note_label.visible = true

## INVITE TO SQWAD (live only): copies the sqwad code so any member can invite friends into a free seat.
func invite_to_squad() -> void:
	var online := get_node_or_null("/root/BQOnline")
	if online != null and online.has_method("invite_friends"):
		_toast("SQUAD", String(online.invite_friends()))

## RELOAD WEAPON: both weapon buttons (W1/W2) are ready to use again straight away (costs 5 BQ coins).
func reload_weapon() -> void:
	var gs := _game_state()
	if gs != null and gs.has_method("spend_coins"):
		if not gs.spend_coins(5):
			_toast("COINS NEEDED", "Reloading weapons costs 5 BQ coins. You have %d coins." % int(gs.bq_coins))
			return
	var p := _player()
	var ar := p.get_node_or_null("HeroArsenal") if p != null else null
	if ar != null:
		ar.set("_ready_at", [0, 0])
		if ar.has_signal("slots_changed"):
			ar.slots_changed.emit()
	_toast("RELOADED", "Weapons reloaded and ready (-5 BQ coins).")

## RELOAD LIFE: heals hero based on percentage lost (1 BQ coin per 2% health restored).
func reload_life() -> void:
	var p := _player()
	if p == null:
		return
	var cur := float(p.get("health")) if p.get("health") != null else 100.0
	var mx := float(p.get("max_health")) if p.get("max_health") != null else 100.0
	var missing_pct := clampf((mx - cur) / mx * 100.0, 0.0, 100.0)
	if missing_pct <= 0.5:
		_toast("FULL HEALTH", "Your health is already at 100%.")
		return
	var coins_needed := maxi(1, int(ceil(missing_pct / 2.0)))
	var gs := _game_state()
	if gs != null and gs.has_method("spend_coins"):
		if not gs.spend_coins(coins_needed):
			_toast("COINS NEEDED", "Reloading full life needs %d BQ coins (1 coin / 2%% health). You have %d coins." % [coins_needed, int(gs.bq_coins)])
			return
	p.set("health", int(mx))
	_toast("LIFE RELOADED", "Health fully restored to 100%% (-%d BQ coins)." % coins_needed)

## EAT FOOD: restores 35% health and gives temporary energy (costs 10 BQ coins).
func eat_food() -> void:
	var gs := _game_state()
	if gs != null and gs.has_method("spend_coins"):
		if not gs.spend_coins(10):
			_toast("COINS NEEDED", "Food costs 10 BQ coins. You have %d coins." % int(gs.bq_coins))
			return
	var p := _player()
	if p != null:
		var cur := float(p.get("health")) if p.get("health") != null else 100.0
		var mx := float(p.get("max_health")) if p.get("max_health") != null else 100.0
		p.set("health", int(minf(mx, cur + mx * 0.35)))
	_toast("DELICIOUS MEAL", "Ate food at Landly café! +35%% health restored (-10 BQ coins).")

## CHANGE WEAPON: puts the hero's next owned weapon on the W1 button (same as the HUD CHANGE button).
func change_weapon() -> void:
	var p := _player()
	var ar := p.get_node_or_null("HeroArsenal") if p != null else null
	if ar == null or not ar.has_method("swap_weapon"):
		return
	var was := String(ar.slot_item(0).get("id", ""))
	var id := String(ar.swap_weapon(true))
	var item := BQArsenalCatalog.find(id)
	_toast("WEAPON", ("Now holding " + String(item.get("name", ""))) if id != was and not item.is_empty() else "Buy another weapon to switch.")

## BUY WEAPON: closes the pause and opens the current hero's weapon store.
func buy_weapon() -> void:
	var p := _player()
	var ar := p.get_node_or_null("HeroArsenal") if p != null else null
	if ar == null:
		return
	resume()
	ar.open_store()

## − / + on the BACKGROUND SOUND row: 10% steps (saved through the Settings slider).
func step_noise(amount: float) -> void:
	_set_noise(clampf(snappedf(noise_level() + amount, 0.1), 0.0, 1.0))

func _set_noise(v: float) -> void:
	var st := _settings()
	if st != null and st.area_sound_slider != null:
		st.area_sound_slider.value = v
	var audio := get_node_or_null("/root/BQGameAudio")
	if audio != null and audio.has_method("set_area_sound_volume"):
		audio.set_area_sound_volume(v)
	_refresh_noise_label()


# ================================================================== HIRE AGENTS (owner, 21 Dec)
## Agents for every hero, bought with BQ Credits (prices from the live price list): sniper, bomber, convoy and
## extra bodyguards. They join at once (BQAgentSquad / BQEllaEntourage) and each contract lasts N games.
const AGENT_IDS := ["hire_agent_sniper", "hire_agent_bomber", "hire_convoy_5games", "hire_guard_2games", "hire_guard_perm"]
const AGENT_KEYS := {"hire_agent_sniper": "sniper", "hire_agent_bomber": "bomber", "hire_convoy_5games": "convoy", "hire_guard_2games": "guards"}
var agents_panel: PanelContainer
var agent_rows := {}
var agents_status: Label

func open_agents() -> void:
	if agents_panel == null:
		_build_agents()
	panel.visible = false
	agents_panel.visible = true
	_layout()
	refresh_agents()

func close_agents() -> void:
	if agents_panel != null:
		agents_panel.visible = false
	if is_open:
		panel.visible = true

func _build_agents() -> void:
	agents_panel = PanelContainer.new()
	agents_panel.name = "AgentsPanel"
	agents_panel.add_theme_stylebox_override("panel", _box(Color(0.03, 0.06, 0.12, 0.97), GOLD, 2, 16))
	add_child(agents_panel)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 8)
	agents_panel.add_child(col)
	var t := Label.new()
	t.text = "HIRE AGENTS"
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t.add_theme_font_size_override("font_size", 24)
	t.add_theme_color_override("font_color", GOLD)
	col.add_child(t)
	agents_status = Label.new()
	agents_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	agents_status.add_theme_font_size_override("font_size", 13)
	agents_status.add_theme_color_override("font_color", Color(0.55, 0.85, 1.0))
	col.add_child(agents_status)
	for id in AGENT_IDS:
		var e: Dictionary = BQPriceList.entry(id)
		if e.is_empty() or not bool(e.get("enabled", true)):
			continue
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		var info := Label.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		info.add_theme_font_size_override("font_size", 13)
		info.add_theme_color_override("font_color", Color.WHITE)
		row.add_child(info)
		var b := Button.new()
		b.name = "Hire_" + id
		b.custom_minimum_size = Vector2(130, 44)
		b.add_theme_font_size_override("font_size", 15)
		b.add_theme_color_override("font_color", Color.WHITE)
		b.add_theme_stylebox_override("normal", _box(Color(0.05, 0.25, 0.5, 0.95), Color(0.35, 0.7, 1.0), 2, 22))
		b.add_theme_stylebox_override("hover", _box(Color(0.08, 0.32, 0.6, 1.0), GOLD, 2, 22))
		b.add_theme_stylebox_override("pressed", _box(Color(0.25, 0.18, 0.05, 1.0), GOLD, 2, 22))
		b.pressed.connect(hire_agent.bind(id))
		row.add_child(b)
		col.add_child(row)
		agent_rows[id] = {"info": info, "button": b, "entry": e}
	var back := Button.new()
	back.text = "◀  BACK"
	back.custom_minimum_size = Vector2(0, 44)
	back.add_theme_stylebox_override("normal", _box(Color(0.07, 0.12, 0.22, 0.95), Color(0.3, 0.42, 0.62), 1, 10))
	back.pressed.connect(close_agents)
	col.add_child(back)
	agents_panel.visible = false

func refresh_agents() -> void:
	var st := _game_state()
	if st == null or agents_status == null:
		return
	agents_status.text = "BQ CREDITS  %d   •   agents join you now, a contract lasts for the games shown" % int(st.credits)
	for id in agent_rows:
		var r: Dictionary = agent_rows[id]
		var e: Dictionary = r["entry"]
		var left := ""
		if AGENT_KEYS.has(id):
			var n := int(st.hired_agents.get(AGENT_KEYS[id], 0))
			left = "   —   %d game%s left" % [n, "" if n == 1 else "s"] if n > 0 else ""
		elif id == "hire_guard_perm":
			left = "   —   %d permanent" % int(st.permanent_guards) if int(st.permanent_guards) > 0 else ""
		(r["info"] as Label).text = "%s%s\n%s" % [e.get("name", id), left, e.get("desc", "")]
		var price := int(e.get("price_credits", 0))
		(r["button"] as Button).text = ("HIRE  %d" % price) if price > 0 else ("$%.2f" % float(e.get("price_usd", 0.0)))
		(r["button"] as Button).modulate = Color(1, 1, 1) if price <= 0 or int(st.credits) >= price else Color(0.6, 0.6, 0.6)

func hire_agent(id: String) -> Dictionary:
	var st := _game_state()
	if st == null:
		return {"ok": false}
	var r: Dictionary = st.hire_agent(id)
	if not r.get("ok", false) and r.get("reason", "") == "not_enough_credits":
		_toast("NOT ENOUGH CREDITS", "You need %d more BQ Credits" % int(r.get("missing", 0)))
	refresh_agents()
	return r
