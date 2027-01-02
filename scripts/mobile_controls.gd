extends CanvasLayer
class_name BQMobileControls

## Responsive, safe-area-aware mobile touch overlay for BQ Sqwad / Landly City.
## Automatically adapts to varied mobile aspect ratios (16:9, 19.5:9, 21:9, 4:3 tablets),
## respects notch/display cutouts, provides tactile button press feedback,
## and offers dedicated right-half camera orbit drag control.

const JOYSTICK := preload("res://scripts/touch_joystick.gd")

var camera_touch_index := -1
var player_ref: Node3D
var root_control: Control
var joystick_instance: BQTouchJoystick
var buttons_dict: Dictionary = {}
## Which finger holds which button, so several buttons can be held at once while moving with the joystick.
var touch_buttons: Dictionary = {}
var button_actions: Dictionary = {}

func _ready() -> void:
	layer = 50
	var is_touch := OS.has_feature("mobile") or DisplayServer.is_touchscreen_available()
	if not is_touch and not OS.is_debug_build():
		visible = false
		return

	_build_controls()
	_load_button_prefs()
	get_viewport().size_changed.connect(_on_viewport_resized)
	_on_viewport_resized()

func _exit_tree() -> void:
	_release_all()

func _build_controls() -> void:
	root_control = Control.new()
	root_control.name = "MobileRoot"
	root_control.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root_control.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root_control)

	# 1. Camera look: the player turns the camera for any touch drag that isn't on the joystick or a
	#    button. (A separate look zone here used to turn it a second time, so swipes over-rotated.)

	# 2. Movement Joystick (Bottom-Left)
	joystick_instance = JOYSTICK.new()
	joystick_instance.name = "LeftJoystick"
	joystick_instance.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	root_control.add_child(joystick_instance)

	# 3. Action Buttons Cluster (Bottom-Right)
	buttons_dict["jump"] = _create_action_button("JUMP", "jump", Color(0.18, 0.65, 0.95))
	buttons_dict["dash"] = _create_action_button("DASH", "dash", Color(1.0, 0.78, 0.22))
	buttons_dict["action"] = _create_action_button("ACTION", "interact", Color(0.25, 0.95, 0.55))
	buttons_dict["attack"] = _create_action_button("ATTACK", "attack", Color(0.95, 0.35, 0.35))
	buttons_dict["pwr"] = _create_action_button("PWR", "ability_primary", Color(0.72, 0.42, 0.95))
	buttons_dict["spec"] = _create_action_button("SPEC", "ability_secondary", Color(0.85, 0.55, 0.98))
	buttons_dict["fire"] = _create_action_button("FIRE", "fire", Color(1.0, 0.55, 0.12))
	buttons_dict["ultimate"] = _create_action_button("SURGE", "ability_ultimate", Color(0.25, 0.75, 1.0))
	buttons_dict["sprint"] = _create_action_button("SPRINT", "sprint", Color(0.3, 0.95, 0.85))
	# ADVANCED POWER: each hero's unique signature move (BQHeroAdvanced), with its own cooldown
	buttons_dict["adv"] = _create_action_button("ADV", "hero_advanced", Color(1.0, 0.32, 0.6))
	buttons_dict["weapon"] = _create_action_button("WEAPON", "weapon_next", Color(0.95, 0.95, 0.95))
	buttons_dict["descend"] = _create_action_button("DOWN", "descend", Color(1.0, 0.4, 0.75))
	buttons_dict["descend"].visible = false
	# Star's LASER and the sword SKILL (Ziking's sword, Star's STAR STORE sword) show only when they can be used
	buttons_dict["laser"] = _create_action_button("LASER", "star_laser", Color(1.0, 0.3, 0.72))
	buttons_dict["laser"].visible = false
	buttons_dict["skill"] = _create_action_button("SKILL", "ziking_skill", Color(1.0, 0.8, 0.3))
	buttons_dict["skill"].visible = false
	buttons_dict["scope"] = _create_action_button("SCOPE", "aim_scope", Color(0.7, 0.9, 1.0))
	buttons_dict["scope"].visible = false
	# ROOFTOP RUNNING: CLIMB shows next to a wall; UP while hanging on a ledge, DROP while climbing
	buttons_dict["climb"] = _create_action_button("CLIMB", "climb", Color(0.55, 1.0, 0.6))
	buttons_dict["climb"].visible = false
	# FACE ZOOM: shows only while the hero is moving
	buttons_dict["face"] = _create_action_button("FACE", "face_zoom", Color(1.0, 0.82, 0.3))
	buttons_dict["face"].visible = false
	# THE 100 HERO WEAPONS: two buttons (W1, W2) showing the equipped weapons' catalogue pictures.
	for i in 2:
		var wb := _create_action_button("W%d" % (i + 1), ["arsenal_a", "arsenal_b"][i], Color(1.0, 0.85, 0.35))
		var pic := TextureRect.new()
		pic.name = "WeaponPic"
		pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		pic.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		pic.offset_left = 16; pic.offset_top = 12; pic.offset_right = -16; pic.offset_bottom = -24
		pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		wb.add_child(pic)
		var shade := ColorRect.new()
		shade.name = "Cooldown"
		shade.color = Color(0, 0, 0, 0.6)
		shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
		shade.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
		shade.offset_left = 14; shade.offset_right = -14
		wb.add_child(shade)
		var ic := wb.get_node_or_null("Icon")
		if ic != null:
			ic.visible = false
		wb.visible = false
		buttons_dict["w%d" % (i + 1)] = wb
	# CHANGE WEAPON: round button between W1 and W2, shown once the hero owns 2+ weapons
	if not InputMap.has_action("arsenal_swap"):
		InputMap.add_action("arsenal_swap")
	buttons_dict["swap"] = _create_action_button("CHANGE", "arsenal_swap", Color(1.0, 0.85, 0.35))
	buttons_dict["swap"].visible = false
	# Hero switching lives on the HUD's CHARACTER button (no duplicate button over the minimap).

## Settings > CONTROLS: BUTTON SIZE (70%-130%) and BUTTON OPACITY (35%-100%), saved in the settings file.
var ui_size := 1.0
var ui_alpha := 1.0
var left_handed := false   # Settings > CONTROLS: LEFT-HANDED LAYOUT (joystick right, action buttons left)
func apply_button_prefs(size_k: float, alpha: float, lefty: bool = left_handed) -> void:
	ui_size = clampf(size_k, 0.7, 1.3)
	ui_alpha = clampf(alpha, 0.35, 1.0)
	left_handed = lefty
	_on_viewport_resized()

func _load_button_prefs() -> void:
	var cfg := ConfigFile.new()
	if cfg.load("user://bq_sqwad_settings.cfg") == OK:
		ui_size = clampf(float(cfg.get_value("controls", "button_size", 1.0)), 0.7, 1.3)
		ui_alpha = clampf(float(cfg.get_value("controls", "button_opacity", 1.0)), 0.35, 1.0)
		left_handed = bool(cfg.get_value("controls", "left_handed", false))

func _on_viewport_resized() -> void:
	if root_control == null:
		return

	var vp := get_viewport().get_visible_rect().size
	var scale_factor := clampf(minf(vp.x / 1280.0, vp.y / 720.0), 0.75, 1.45) * ui_size
	root_control.modulate.a = ui_alpha

	# Safe area offset (for phone notches / cutouts)
	var safe := DisplayServer.get_display_safe_area()
	# Some devices / headless runs report an empty or off-screen safe area: fall back to the full screen.
	if safe.size.x < vp.x * 0.5 or safe.size.y < vp.y * 0.5 or safe.position.x < 0 or safe.position.y < 0:
		safe = Rect2i(Vector2i.ZERO, Vector2i(vp))
	var safe_left := maxf(20.0, float(safe.position.x))
	var safe_right := maxf(20.0, float(vp.x - (safe.position.x + safe.size.x)))
	var safe_bottom := maxf(18.0, float(vp.y - (safe.position.y + safe.size.y)))

	# Position Joystick
	if joystick_instance != null:
		joystick_instance.position = Vector2(safe_left + 15.0 * scale_factor, vp.y - safe_bottom - 210.0 * scale_factor)

	# Action buttons: round buttons in arcs around a big ATTACK button in the bottom-right corner
	# (the layout of modern mobile shooters). Ring 1 = moves you use every second, ring 2 = powers and
	# weapons, ring 3 = buttons that only appear when they can be used.
	var sf := scale_factor
	var c := Vector2(vp.x - safe_right - 78.0 * sf, vp.y - safe_bottom - 78.0 * sf)
	_place_round(buttons_dict.get("attack"), c, 0.0, 0.0, 112.0 * sf)
	var r1 := 134.0 * sf
	_place_round(buttons_dict.get("jump"), c, r1, 192.0, 76.0 * sf)
	_place_round(buttons_dict.get("dash"), c, r1, 156.0, 72.0 * sf)
	_place_round(buttons_dict.get("pwr"), c, r1, 121.0, 76.0 * sf)
	var r2 := 236.0 * sf
	_place_round(buttons_dict.get("spec"), c, r2, 184.0, 70.0 * sf)
	_place_round(buttons_dict.get("ultimate"), c, r2, 160.0, 80.0 * sf)
	_place_round(buttons_dict.get("fire"), c, r2, 136.0, 78.0 * sf)
	_place_round(buttons_dict.get("weapon"), c, r2, 113.0, 68.0 * sf)
	_place_round(buttons_dict.get("adv"), c, r2, 90.0, 72.0 * sf)
	var r3 := 330.0 * sf
	_place_round(buttons_dict.get("laser"), c, r3, 165.0, 66.0 * sf)
	_place_round(buttons_dict.get("skill"), c, r3, 143.0, 66.0 * sf)
	_place_round(buttons_dict.get("scope"), c, r3, 121.0, 66.0 * sf)
	_place_round(buttons_dict.get("climb"), c, r3, 101.0, 72.0 * sf)
	_place_round(buttons_dict.get("descend"), c, r3, 187.0, 70.0 * sf)
	# left thumb: SPRINT and FACE side by side above the joystick, weapons W1 / W2 beside it
	_place_round(buttons_dict.get("sprint"), Vector2(safe_left + 60.0 * sf, vp.y - safe_bottom - 262.0 * sf), 0.0, 0.0, 72.0 * sf)
	_place_round(buttons_dict.get("face"), Vector2(safe_left + 150.0 * sf, vp.y - safe_bottom - 262.0 * sf), 0.0, 0.0, 64.0 * sf)
	_place_round(buttons_dict.get("w1"), Vector2(safe_left + 298.0 * sf, vp.y - safe_bottom - 58.0 * sf), 0.0, 0.0, 88.0 * sf)
	_place_round(buttons_dict.get("w2"), Vector2(safe_left + 398.0 * sf, vp.y - safe_bottom - 58.0 * sf), 0.0, 0.0, 88.0 * sf)
	_place_round(buttons_dict.get("swap"), Vector2(safe_left + 348.0 * sf, vp.y - safe_bottom - 138.0 * sf), 0.0, 0.0, 58.0 * sf)
	# CONTEXT button: pops out bottom-centre only when something can be done right here (SIT, DRINK,
	# TALK, DRIVE, ENTER, LEAN ...). In a car / helicopter it goes back into the button arc as EXIT / LAND.
	if _driving or _flying_heli:
		_place_round(buttons_dict.get("action"), c, r1, 86.0, 76.0 * sf)
	else:
		_place_round(buttons_dict.get("action"), Vector2(vp.x * 0.5, vp.y - safe_bottom - 150.0 * sf), 0.0, 0.0, 92.0 * sf)
	if left_handed:
		_mirror_layout(vp.x)
	_refresh_ultimate_label()

## Left-handed layout: every on-foot control is mirrored across the screen (joystick on the right).
func _mirror_layout(width: float) -> void:
	var nodes: Array = buttons_dict.values()
	if joystick_instance != null:
		nodes.append(joystick_instance)
	for n in nodes:
		if n is Control and is_instance_valid(n):
			var c := n as Control
			var w := c.size.x * c.scale.x
			c.position.x = width - c.position.x - w

var _flying_heli := false
var _driving := false
## "interact" = the CONTEXT button presses ACTION; "pose" = it plays the hero's move for this spot
var _action_mode := "interact"

## Pop-out: the CONTEXT button springs up when it appears.
func _pop(b: Control) -> void:
	b.pivot_offset = b.size * 0.5
	b.scale = Vector2(0.35, 0.35)
	var tw := b.create_tween()
	tw.tween_property(b, "scale", Vector2.ONE, 0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

## W1 / W2 show the picture of the weapon on that button, a cooldown shade, and hide when empty.
func _refresh_arsenal() -> void:
	var scene := get_tree().current_scene
	var ar := scene.get_node_or_null("Player/HeroArsenal") if scene != null else null
	for i in 2:
		var b: Button = buttons_dict.get("w%d" % (i + 1))
		if b == null:
			continue
		var item: Dictionary = ar.slot_item(i) if ar != null else {}
		var show := not item.is_empty() and not _driving
		if b.visible != show:
			b.visible = show
		if not show:
			continue
		var pic := b.get_node_or_null("WeaponPic") as TextureRect
		if pic != null and String(pic.get_meta("item", "")) != String(item["id"]):
			pic.texture = BQArsenalCatalog.icon(item)
			pic.set_meta("item", String(item["id"]))
			var short := String(item["name"]).to_upper()
			_set_label("w%d" % (i + 1), short)
		var shade := b.get_node_or_null("Cooldown") as ColorRect
		if shade != null:
			var f: float = ar.cooldown_fraction(i)
			shade.offset_top = -b.size.y * f
			shade.offset_bottom = 0
	var sw: Button = buttons_dict.get("swap")
	if sw != null:
		var want: bool = ar != null and not _driving and not _flying_heli and ar.has_method("owned_count") and ar.owned_count() >= 2
		if sw.visible != want:
			sw.visible = want

func _key_for_action_extra(action: String) -> String:
	return {"arsenal_a": "w1", "arsenal_b": "w2"}.get(action, "")

func _process(_delta: float) -> void:
	_aim_assist_tick(_delta)
	_refresh_ultimate_label()
	_refresh_hero_labels()
	_refresh_driving()
	_refresh_arsenal()

## While the hero sits in a car (driving OR riding as a passenger) the drive HUD / car SHOOT,
## TARGET and POWER buttons replace the joystick and the on-foot combat buttons, so nothing
## overlaps SHOOT; only ACTION (EXIT / STOP) stays.
func _refresh_driving() -> void:
	var scene := get_tree().current_scene
	var interact := scene.get_node_or_null("Player/CityInteract") if scene != null else null
	var driving: bool = interact != null and interact.get("in_car") != null
	var heli: bool = interact != null and interact.get("in_heli") != null
	if driving == _driving and heli == _flying_heli:
		return
	_driving = driving
	_flying_heli = heli
	if joystick_instance != null:
		joystick_instance.visible = not driving
	for key in buttons_dict.keys():
		var b: Button = buttons_dict[key]
		if key == "action":
			continue
		if heli:
			# flying a helicopter: stick + UP / DOWN / full speed + ACTION (LAND / EXIT)
			b.visible = key in ["jump", "descend", "sprint"]
			continue
		b.visible = not driving and not (key in ["face", "descend", "laser", "skill", "scope", "climb", "w1", "w2", "swap"])
	if heli:
		_set_label("jump", "UP")
		_set_label("descend", "DOWN")
	else:
		_set_label("jump", "JUMP")
	if not driving and not heli:
		_release_all()
	_on_viewport_resized()

## Buttons show what they do for the current hero (power name, flight, weapon).
func _refresh_hero_labels() -> void:
	var scene := get_tree().current_scene
	if scene == null:
		return
	var system := scene.get_node_or_null("Player/CharacterSystem")
	var abilities := scene.get_node_or_null("Player/AbilitySystem")
	if system == null or abilities == null:
		return
	var id := String(system.get_active_character().get("id", ""))
	var flying: bool = abilities.get("flying") == true
	var pwr: String = {"ep": "STORM", "ziking": "CONTROL", "goodshina": "STRIKE", "star": "ENERGY", "ella": "DRONE"}.get(id, "PWR")
	if id == "ella" and abilities.has_method("drone_count") and abilities.drone_count() >= 2:
		pwr = "HACK"
	var spec: String = {"ep": "SPEED", "ziking": "GUARD", "goodshina": "VANISH", "star": ("LAND" if flying else "FLY"), "ella": "RING"}.get(id, "SPEC")
	var sprint := "SPEED" if id == "star" else "SPRINT"
	_set_label("dash", "BLINK" if id == "goodshina" else "DASH")
	_set_label("pwr", pwr)
	_set_label("spec", spec)
	_set_label("sprint", sprint)
	var adv := scene.get_node_or_null("Player/HeroAdvanced")
	if adv != null and adv.has_method("button_text"):
		_set_label("adv", adv.button_text())
	if abilities.has_method("current_weapon"):
		var w := String(abilities.current_weapon()).replace("Established ", "").replace("Advanced ", "").replace(" Equipment", "").replace("Ash Steel ", "").to_upper()
		if id != "ep":
			_set_label("weapon", "⟳ " + w)
		# FIRE swings the blade when Ziking has his sword out
		var fire_text := "SLASH" if abilities.has_method("is_sword_drawn") and abilities.is_sword_drawn() else "FIRE"
		if id == "ep":
			var cw := String(abilities.current_weapon())
			fire_text = "THROW" if cw == "Electric Blades" else ("PUNCH" if cw == "Fists" else "SHOOT")
			_set_label("weapon", "⟳ " + ("BLADES" if cw == "Electric Blades" else cw.to_upper()))
		_set_label("fire", fire_text)
	# CONTEXT BUTTON: shows only when something can be done right here — ENTER CAR, TAXI, TALK, SIT,
	# DRINK, ENTER ... (CityInteract), a mission spot, or one of the hero's own moves for this spot
	# (SIT on a bench, LEAN on a wall, their signature move when they stand still: BQHeroPresence).
	var interact := scene.get_node_or_null("Player/CityInteract")
	var ctx := ""
	if interact != null and interact.has_method("action_label"):
		ctx = String(interact.action_label())
	_action_mode = "interact"
	var short_ctx := ""
	if not ctx.is_empty():
		const SHORT := {"STOP & GET OUT": "STOP", "HIRE TAXI": "TAXI", "ENTER CLUB": "ENTER", "LEAVE CLUB": "LEAVE",
			"BUY DRINK": "DRINK", "RENT CAR": "RENT", "ENTER CAR": "GET IN", "RIDE CAR": "RIDE", "EXIT CAR": "EXIT", "FLY HELICOPTER": "FLY", "GET OUT": "EXIT", "RETURN CAR": "RETURN", "STAND UP": "STAND"}
		short_ctx = String(SHORT.get(ctx, ctx))
		if not SHORT.has(ctx) and (ctx.begins_with("ENTER ") or ctx.begins_with("LEAVE ")):
			short_ctx = ctx.substr(0, 5)
	elif BQHeroPresence.zone_active(get_tree()):
		short_ctx = "ACTION"
	else:
		var pres := scene.get_node_or_null("Player/HeroPresence")
		var m: Dictionary = pres.current_moment() if pres != null and pres.has_method("current_moment") else {}
		if not m.is_empty():
			short_ctx = String(m["label"])
			_action_mode = "pose"
	var act: Button = buttons_dict.get("action")
	if act != null:
		var want := not short_ctx.is_empty()
		if want:
			_set_label("action", short_ctx)
		if act.visible != want:
			act.visible = want
			if want:
				_pop(act)
		var sk := act.get_node_or_null("Skin") as BQRoundSkin
		if sk != null and sk.pulse != (want and not _driving and not _flying_heli):
			sk.pulse = want and not _driving and not _flying_heli
	var face: Button = buttons_dict.get("face")
	var player := scene.get_node_or_null("Player")
	if face != null and player != null and player.has_method("is_face_zoom_allowed"):
		var show: bool = player.is_face_zoom_allowed() or float(player.get("face_zoom_target")) > 0.0
		if face.visible != show:
			face.visible = show
		_set_label("face", "BACK" if float(player.get("face_zoom_target")) > 0.5 else "FACE")
	var down: Button = buttons_dict.get("descend")
	if down != null and down.visible != (flying or _flying_heli):
		down.visible = flying or _flying_heli
	var laser: Button = buttons_dict.get("laser")
	var show_laser: bool = id == "star" and not _driving and not _flying_heli
	if laser != null and laser.visible != show_laser:
		laser.visible = show_laser
	var skill: Button = buttons_dict.get("skill")
	var star_kit := scene.get_node_or_null("Player/StarKit")
	var show_skill: bool = not _driving and not _flying_heli and (id == "ziking" or (id == "star" and star_kit != null and star_kit.has_method("has_sword") and star_kit.has_sword()))
	if skill != null and skill.visible != show_skill:
		skill.visible = show_skill
	var scope_btn: Button = buttons_dict.get("scope")
	var sniper := scene.get_node_or_null("Player/SniperScope")
	var show_scope: bool = not _driving and not _flying_heli and sniper != null and sniper.can_scope()
	if scope_btn != null and scope_btn.visible != show_scope:
		scope_btn.visible = show_scope
	var climb_btn: Button = buttons_dict.get("climb")
	var parkour := scene.get_node_or_null("Player/Parkour")
	var climb_text: String = "" if (_driving or _flying_heli or parkour == null) else String(parkour.button_label())
	if climb_btn != null:
		if climb_btn.visible != (climb_text != ""):
			climb_btn.visible = climb_text != ""
		if climb_text != "":
			_set_label("climb", climb_text)

## Default picture for each button; the picture changes with what the button does right now.
const ICONS := {"jump": "jump", "dash": "dash", "action": "action", "attack": "attack", "pwr": "power", "spec": "shield",
	"fire": "fire", "ultimate": "surge", "adv": "surge", "sprint": "sprint", "weapon": "weapon", "descend": "down", "face": "face", "laser": "fire", "skill": "attack", "scope": "fire", "climb": "jump"}

func _set_label(key: String, text: String) -> void:
	var b: Button = buttons_dict.get(key)
	if b == null:
		return
	var cap := b.get_node_or_null("Caption") as Label
	var clean := text.replace("⟳ ", "")
	if cap != null and cap.text != clean:
		cap.text = clean
		_fit_caption(cap, b)
		var ic := b.get_node_or_null("Icon") as BQControlIcon
		if ic != null:
			var fallback: String = ICONS.get(key, "action")
			ic.kind = BQControlIcon.kind_for(clean, fallback) if key in ["action", "fire", "dash", "spec", "pwr", "face"] else fallback

## Shrinks a caption's font until the whole word fits the button (long weapon names were cut off,
## e.g. "INDER GREATSW"); anything still too long ends in "…" instead of being chopped mid-word.
func _fit_caption(cap: Label, b: Control) -> void:
	cap.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	var font := cap.get_theme_font("font")
	var avail: float = maxf(b.size.x, b.custom_minimum_size.x) * 0.82 - 4.0   # round buttons: caption sits in the lower chord
	if font == null or avail <= 0.0:
		return
	var fs := 11
	while fs > 7 and font.get_string_size(cap.text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > avail:
		fs -= 1
	cap.add_theme_font_size_override("font_size", fs)

## Current caption of a button (the picture sits above it).
func button_caption(key: String) -> String:
	var b: Button = buttons_dict.get(key)
	var cap := b.get_node_or_null("Caption") as Label if b != null else null
	return cap.text if cap != null else ""

## The SURGE button shows the active hero's signature move name.
func _refresh_ultimate_label() -> void:
	var btn: Button = buttons_dict.get("ultimate")
	if btn == null:
		return
	var scene := get_tree().current_scene
	var system := scene.get_node_or_null("Player/CharacterSystem") if scene != null else null
	var label := "SURGE"
	if system != null and system.has_method("get_active_character"):
		var id := String(system.get_active_character().get("id", ""))
		label = {"ep": "SURGE", "ziking": "SHOCK", "goodshina": "STORM", "star": "NOVA", "ella": "OVERDRIVE"}.get(id, "ULT")
	_set_label("ultimate", label)

## Round button of diameter d whose centre sits r pixels from c at angle deg (0 = right, 90 = up).
func _place_round(btn: Button, c: Vector2, r: float, deg: float, d: float) -> void:
	if btn == null:
		return
	var a := deg_to_rad(deg)
	var centre := c + Vector2(cos(a), -sin(a)) * r
	_position_btn(btn, centre - Vector2(d, d) * 0.5, Vector2(d, d))
	btn.pivot_offset = Vector2(d, d) * 0.5
	for st in ["normal", "pressed"]:
		var sb := btn.get_theme_stylebox(st) as StyleBoxFlat
		if sb != null:
			sb.set_corner_radius_all(int(d * 0.5))
			sb.anti_aliasing = true
	var cap := btn.get_node_or_null("Caption") as Label
	if cap != null:
		cap.offset_top = -d * 0.36
		cap.offset_bottom = -d * 0.14
	var ic := btn.get_node_or_null("Icon") as Control
	if ic != null:
		ic.offset_top = d * 0.16
		ic.offset_bottom = -d * 0.34
		ic.offset_left = d * 0.2
		ic.offset_right = -d * 0.2

func _position_btn(btn: Button, pos: Vector2, b_size: Vector2) -> void:
	if btn == null:
		return
	btn.position = pos
	btn.size = b_size

func _create_action_button(caption: String, action: String, accent_color: Color, _bottom_right := true) -> Button:
	var btn := Button.new()
	btn.text = caption
	btn.mouse_filter = Control.MOUSE_FILTER_STOP
	btn.add_theme_font_size_override("font_size", 16)
	btn.add_theme_color_override("font_color", Color(0.95, 0.98, 1.0))
	btn.add_theme_color_override("font_hover_color", accent_color)
	btn.add_theme_color_override("font_pressed_color", accent_color.lightened(0.3))

	# modern round look (BQRoundSkin draws it); the button's own boxes are empty
	for st in ["normal", "pressed", "hover", "hover_pressed", "focus", "disabled"]:
		btn.add_theme_stylebox_override(st, StyleBoxEmpty.new())
	var skin := BQRoundSkin.new()
	skin.name = "Skin"
	skin.accent = accent_color
	skin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	btn.add_child(skin)

	# picture icon + small caption underneath (the button itself has no text)
	btn.text = ""
	var ic := BQControlIcon.new()
	ic.name = "Icon"
	ic.kind = String(ICONS.get(_key_for_action(action), "action"))
	ic.accent = accent_color
	ic.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ic.offset_top = 6
	ic.offset_bottom = -17
	btn.add_child(ic)
	var cap := Label.new()
	cap.name = "Caption"
	cap.text = caption
	cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cap.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	cap.offset_top = -18
	cap.offset_bottom = -2
	cap.add_theme_font_size_override("font_size", 11)
	cap.add_theme_color_override("font_color", Color(0.97, 0.99, 1.0))
	cap.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	cap.add_theme_constant_override("outline_size", 3)
	cap.clip_text = true
	cap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	btn.add_child(cap)
	btn.clip_text = true
	btn.focus_mode = Control.FOCUS_NONE
	# Touches are routed in _input (multi-touch); the button itself only draws.
	btn.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root_control.add_child(btn)
	button_actions[btn] = action
	return btn

func _key_for_action(action: String) -> String:
	const A := {"jump": "jump", "dash": "dash", "interact": "action", "attack": "attack", "ability_primary": "pwr",
		"ability_secondary": "spec", "fire": "fire", "ability_ultimate": "ultimate", "sprint": "sprint",
		"weapon_next": "weapon", "descend": "descend", "face_zoom": "face", "hero_advanced": "adv", "arsenal_swap": "weapon"}
	return String(A.get(action, "action"))

func _button_at(pos: Vector2) -> Button:
	for btn in button_actions.keys():
		var b := btn as Button
		if b != null and b.is_visible_in_tree() and b.get_global_rect().grow(6.0).has_point(pos):
			return b
	return null

func _press_button(id: int, b: Button) -> void:
	touch_buttons[id] = b
	var action := String(button_actions[b])
	if b == buttons_dict.get("action") and _action_mode == "pose":
		var pres := get_tree().current_scene.get_node_or_null("Player/HeroPresence") if get_tree().current_scene != null else null
		if pres != null and pres.has_method("do_moment"):
			pres.do_moment()
	elif action == "interact":
		# CityInteract / EllaOps react to input EVENTS (Input.action_press alone sends none, so phone
		# taps on ACTION did nothing for cars, seats, doors): send a real press event too.
		var ev := InputEventAction.new()
		ev.action = action
		ev.pressed = true
		Input.parse_input_event(ev)
	else:
		Input.action_press(action)
	b.button_pressed = true
	b.scale = Vector2(0.94, 0.94)

func _release_touch(id: int) -> void:
	var b: Button = touch_buttons.get(id)
	touch_buttons.erase(id)
	if b == null or not is_instance_valid(b):
		return
	if not touch_buttons.values().has(b):
		if String(button_actions[b]) == "interact" and Input.is_action_pressed("interact"):
			var ev := InputEventAction.new()
			ev.action = "interact"
			ev.pressed = false
			Input.parse_input_event(ev)
		Input.action_release(String(button_actions[b]))
		b.button_pressed = false
		b.scale = Vector2.ONE

func _modal_open() -> bool:
	# Shops and the revive screen take touches; gameplay buttons underneath must not fire.
	for n in get_tree().get_nodes_in_group("bq_modal"):
		if n is CanvasItem and (n as CanvasItem).is_visible_in_tree():
			return true
	return false

func _input(event: InputEvent) -> void:
	if not visible or root_control == null:
		return
	if event is InputEventScreenTouch and event.pressed and _modal_open():
		return
	if event is InputEventMouseButton and event.pressed and _modal_open():
		return
	if event is InputEventScreenTouch:
		if event.pressed:
			var b := _button_at(event.position)
			if b != null:
				_press_button(event.index, b)
				get_viewport().set_input_as_handled()
		elif touch_buttons.has(event.index):
			_release_touch(event.index)
			get_viewport().set_input_as_handled()
	elif event is InputEventScreenDrag and touch_buttons.has(event.index):
		# HOLD FIRE + DRAG = AIM: sliding the thumb on a held fire / weapon button turns the camera (and
		# the hero's aim with it) while it keeps shooting.
		var held: Button = touch_buttons[event.index]
		if is_instance_valid(held) and String(button_actions.get(held, "")) in ["fire", "arsenal_a", "arsenal_b"]:
			_apply_camera_drag(event.relative, true)
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not DisplayServer.is_touchscreen_available():
		# Desktop testing with a mouse.
		if event.pressed:
			var b := _button_at(event.position)
			if b != null:
				_press_button(-100, b)
				get_viewport().set_input_as_handled()
		elif touch_buttons.has(-100):
			_release_touch(-100)

func _on_touch_look_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed:
			camera_touch_index = event.index
		elif event.index == camera_touch_index:
			camera_touch_index = -1
	elif event is InputEventScreenDrag and event.index == camera_touch_index:
		_apply_camera_drag(event.relative)

## Touch look. `aiming` = the thumb is on a held FIRE / weapon button (or the scope is up): the separate
## Aim sensitivity applies; quick swipes get Responsive-look acceleration (BQAim).
func _apply_camera_drag(relative: Vector2, aiming := false) -> void:
	if player_ref == null or not is_instance_valid(player_ref):
		player_ref = get_tree().current_scene.get_node_or_null("Player")
	if player_ref != null and player_ref.has_method("_rotate_camera"):
		var scope := player_ref.get_node_or_null("SniperScope")
		var scoped := scope != null and bool(scope.get("scoped"))
		player_ref._rotate_camera(relative * 1.3 * BQAim.drag_mult(relative, aiming or scoped))

## AIM ASSIST pull: while a FIRE / weapon button is held on foot, the camera eases onto the target the
## auto-aim would pick (Light / Strong; Off does nothing). Never while scoped: the scope is pure skill.
func _aim_assist_tick(delta: float) -> void:
	if BQAim.assist == 0 and BQAim._loaded:
		return
	var firing := false
	for idx in touch_buttons:
		var b: Button = touch_buttons[idx]
		if is_instance_valid(b) and String(button_actions.get(b, "")) in ["fire", "arsenal_a", "arsenal_b"]:
			firing = true
			break
	if not firing:
		return
	if player_ref == null or not is_instance_valid(player_ref):
		return
	var scope := player_ref.get_node_or_null("SniperScope")
	if scope != null and bool(scope.get("scoped")):
		return
	var ab := player_ref.get_node_or_null("AbilitySystem")
	if ab == null or not ab.has_method("_auto_aim_target"):
		return
	var fwd: Vector3 = player_ref.global_transform.basis.z
	fwd.y = 0.0
	var tgt: Node3D = ab._auto_aim_target(player_ref, fwd.normalized())
	if tgt != null:
		BQAim.pull(player_ref, tgt, delta)

func _release_all() -> void:
	for action in ["move_left", "move_right", "move_forward", "move_back", "jump", "dash", "sprint", "attack", "interact", "ability_primary", "ability_secondary", "ability_ultimate", "fire", "character_select", "weapon_next", "descend", "face_zoom", "arsenal_a", "arsenal_b", "hero_advanced"]:
		if InputMap.has_action(action):
			Input.action_release(action)
