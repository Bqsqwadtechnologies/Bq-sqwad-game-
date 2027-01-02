extends Node
class_name BQCityInteract
## Everything a hero can walk up to in Landly City (node "CityInteract" under the Player):
##  * Parked cars — walk up, the door sign shows, tap it: the hero opens the door, gets in and drives (no renting).
##    The meter only runs while the hero is inside; EXIT CAR stops it. RETURN the car to the owner.
##  * Taxis — a driver inside; pick a place, ride in the back, the meter runs per second until you
##    arrive or tap STOP & GET OUT.
##  * People — TALK to anyone; they answer in their own voice. Now and then someone walks up to the
##    hero with a question and the player picks a reply.
##  * CLUB VERDE — enter through the green arch near the spawn: dance floor, DJ, lights, music,
##    bar (BUY DRINK, the hero drinks it), stools and sofas (SIT / STAND UP).
## The ACTION button changes its text to what can be done right here (ENTER CAR, TALK, SIT ...).
## Prices live in CARS / TAXIS / DRINKS below.

## Tier 50 motorcade / president logic listens to these (scripts/t50_motorcade.gd, tier50_mission.gd).
signal car_entered(car: Node3D, seat: int)
signal car_left(car: Node3D, seat: int)

const PEOPLE_DIR := "res://assets/cast/people/"
const VEHICLE_DIR := "res://assets/cast/vehicles/"
const HUMAN_NPC := preload("res://scripts/landly_human_npc.gd")

## model, name, position, facing (rad), owner model, price per minute
const CARS := [
	["sedan", "SEDAN", Vector3(7.6, 0, -27.0), 0.0, "citizen_05", 6],
	["suv", "SUV", Vector3(-7.6, 0, -44.0), PI, "business_01", 9],
	["hatchback", "HATCHBACK", Vector3(7.6, 0, -62.0), 0.0, "citizen_02", 4],
	["pickup", "PICKUP", Vector3(26.0, 0, 7.6), PI * 0.5, "citizen_07", 7],
	# 2026 cars parked round Central Park (Landly City v2, 26 Dec 2026)
	["ev_sedan", "EV SEDAN 2026", Vector3(-20.0, 0, -60.0), 0.0, "citizen_03", 8],
	["supercar", "SUPERCAR 2026", Vector3(60.0, 0, 20.0), 0.0, "business_01", 25],
	["ev_crossover", "EV CROSSOVER 2026", Vector3(20.0, 0, 60.0), PI, "citizen_04", 10],
	["grand_coupe", "GRAND COUPE 2026", Vector3(-60.0, 0, 20.0), PI * 0.5, "citizen_08", 15],
	["luxury_suv", "LUXURY SUV 2026", Vector3(60.0, 0, -10.0), -PI * 0.5, "business_01", 18],
]
const TAXIS := [
	["taxi", "TAXI", Vector3(-7.6, 0, -18.0), 0.0, "citizen_01", 12],
	["taxi", "TAXI", Vector3(-26.0, 0, -7.6), -PI * 0.5, "citizen_06", 12],
]
const PLACES := {
	"HQ": Vector3(0, 0, 42), "MISSION": Vector3(38, 0, 38), "TRAINING": Vector3(-38, 0, 38),
	"CLUB VERDE": Vector3(3.6, 0, -47), "VILLAS": Vector3(-55, 0, 45), "SPAWN": Vector3(0, 0, -34),
}
const DRINKS := [
	["VERDE FIZZ", 5, 15], ["VOLT COLA", 4, 10], ["MANGO MOCKTAIL", 6, 20], ["WATER", 1, 5],
]

var player: CharacterBody3D
var state: Node
var club = null        # Club Verde removed with Landly City
var atrium = null
var interiors = null
var homes = null        # city homes removed with Landly City
var cars: Array = []
var enabled := false

# car / ride
var in_car: BQCityCar
var in_heli: BQFlyableHeli     # scripts/flyable_helicopter.gd
var drive_hud: BQDriveHUD
var car_gun: BQCarGun          # SHOOT from the window while in a car (driver or passenger)
var car_role := ""             # driver | passenger (taxi back seat) | rider (any other seat)
var car_seat := 0              # 0 driver, 1 front passenger, 2 back left, 3 back right (BQCityCar.SEATS)
var riding_guards: Array = []  # Ella's bodyguards who climbed into her car with her
var _life: Node                # BQCityLife (street traffic) — every car on the street can be entered
var rented_car: BQCityCar
var meter_on := false
var meter_rate := 0.0          # coins per second
var meter_owed := 0.0
var meter_paid := 0
var meter_time := 0.0
var meter_label := ""
# seats / drinks
var seated: Dictionary = {}
var drink_left := 0.0
var glass: Node3D
var pose: BQPoseModifier
var _hips_height := 0.95
var _torso_height := 0.75     # hips -> top of the head while sitting upright (measured from the rig)
var _hidden := {}
# conversation
var talking_to: Node3D
var _options: Array = []
var _approach_npc: Node3D
var _approach_timer := 35.0
var _approach_q: Dictionary = {}
var _line_timer := 0.0
var _club_lights := {}
# ui
var ui: CanvasLayer
var dialog: PanelContainer
var dialog_name: Label
var dialog_text: Label
var dialog_opts: HFlowContainer
var prompt: Label
var meter_panel: PanelContainer
var meter_text: Label
var meter_stop: Button
var stand_btn: Button
var fade: ColorRect
var _context := ""
var _target: Variant = null
var _last_said := ""

func _ready() -> void:
	player = get_parent() as CharacterBody3D
	add_to_group("bq_city_interact")
	_setup.call_deferred()

func _setup() -> void:
	var scene := get_tree().current_scene
	if scene == null or player == null or player.get_parent() != scene or scene.scene_file_path != "res://scenes/main.tscn":
		return
	state = get_node_or_null("/root/BQGameState")
	enabled = true
	_build_ui()
	board_button = BQBoardButton.new()   # TAP-TO-BOARD: door button at the top for any vehicle nearby
	board_button.name = "BoardButton"
	add_child(board_button)
	board_button.setup(self)
	# (Landly City rides, club, college, interiors and homes were removed 25 Dec 2026)
	var root := Node3D.new()
	root.name = "CityCars"
	scene.add_child(root)
	var cs := player.get_node_or_null("CharacterSystem")
	if cs != null and cs.has_signal("character_changed"):
		cs.character_changed.connect(func(_c): pose = null)
	# LOADING-SPEED FIX (2 Jan 2027): spawning every parked car + taxi + its owner/driver in ONE frame froze
	# the mission start ~215 ms on desktop (1-2 s on a phone). Now CARS_PER_FRAME per frame, nearest the hero
	# first; `cars_ready` is true (and `cars_spawned` fires) once all are in.
	var jobs: Array = []
	var i := 0
	for c in CARS:
		jobs.append([c, "rental", i]); i += 1
	for c in TAXIS:
		jobs.append([c, "taxi", i]); i += 1
	var from := player.global_position
	jobs.sort_custom(func(a, b): return (a[0][2] as Vector3).distance_squared_to(from) < (b[0][2] as Vector3).distance_squared_to(from))
	var n := 0
	for j in jobs:
		if not is_instance_valid(root):
			return
		_spawn_car(root, j[0], j[1], j[2])
		n += 1
		if n % CARS_PER_FRAME == 0:
			await get_tree().process_frame
	cars_ready = true
	cars_spawned.emit()

const CARS_PER_FRAME := 2
var cars_ready := false
signal cars_spawned

func _spawn_car(root: Node3D, c: Array, kind: String, idx: int) -> void:
	var packed := load(VEHICLE_DIR + String(c[0]) + ".glb") as PackedScene
	if packed == null:
		return
	var car := BQCityCar.new()
	car.name = "%s_%s_%d" % [kind, c[1], idx]
	root.add_child(car)
	car.setup(packed, String(c[1]), kind, int(c[5]))
	car.global_position = c[2]
	car.rotation.y = float(c[3])
	car.person_seed = 300 + idx
	var person_packed := load(PEOPLE_DIR + String(c[4]) + ".glb") as PackedScene
	if person_packed != null:
		var p := CharacterBody3D.new()
		p.name = ("Owner_" if kind == "rental" else "Driver_") + str(idx)
		p.set_script(HUMAN_NPC)
		p.set_meta("npc_model", person_packed)
		var stand := car.to_global(Vector3(-car.width * 0.5 - 1.3, 0.08, -car.length * 0.25))
		p.set_meta("npc_path", [stand])
		p.set_meta("npc_mode", "idle" if kind == "rental" else "sit")
		p.set_meta("npc_seed", car.person_seed)
		p.set_meta("npc_face", car.global_position)
		root.add_child(p)
		if kind == "taxi":
			# the driver sits inside; drop the collision so the car body is what you bump into
			for ch in p.get_children():
				if ch is CollisionShape3D:
					(ch as CollisionShape3D).disabled = true
		else:
			p.global_position = stand
		car.person = p
		car.arrived.connect(_on_car_arrived)
	cars.append(car)

# =================================================================== UI
func _build_ui() -> void:
	ui = CanvasLayer.new()
	ui.layer = 18
	add_child(ui)
	prompt = Label.new()
	prompt.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	prompt.position = Vector2(-220, -300)
	prompt.size = Vector2(440, 36)
	prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	prompt.add_theme_font_size_override("font_size", 22)
	prompt.add_theme_color_override("font_color", Color(0.6, 1.0, 0.75))
	prompt.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	prompt.add_theme_constant_override("outline_size", 8)
	prompt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(prompt)
	dialog = PanelContainer.new()
	dialog.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	dialog.position = Vector2(-470, -420)
	dialog.custom_minimum_size = Vector2(610, 0)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.03, 0.06, 0.1, 0.94)
	sb.border_color = Color(0.3, 0.9, 0.6)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(14)
	sb.content_margin_left = 18
	sb.content_margin_right = 18
	sb.content_margin_top = 12
	sb.content_margin_bottom = 12
	dialog.add_theme_stylebox_override("panel", sb)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	dialog.add_child(v)
	dialog_name = Label.new()
	dialog_name.add_theme_font_size_override("font_size", 17)
	dialog_name.add_theme_color_override("font_color", Color(0.45, 1.0, 0.7))
	v.add_child(dialog_name)
	dialog_text = Label.new()
	dialog_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	dialog_text.add_theme_font_size_override("font_size", 21)
	v.add_child(dialog_text)
	dialog_opts = HFlowContainer.new()
	dialog_opts.add_theme_constant_override("h_separation", 10)
	dialog_opts.add_theme_constant_override("v_separation", 8)
	v.add_child(dialog_opts)
	dialog.visible = false
	ui.add_child(dialog)
	meter_panel = PanelContainer.new()
	meter_panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
	meter_panel.position = Vector2(-250, 92)
	meter_panel.custom_minimum_size = Vector2(500, 0)
	var msb := sb.duplicate() as StyleBoxFlat
	msb.border_color = Color(1.0, 0.8, 0.2)
	meter_panel.add_theme_stylebox_override("panel", msb)
	var mh := HBoxContainer.new()
	mh.add_theme_constant_override("separation", 12)
	meter_panel.add_child(mh)
	meter_text = Label.new()
	meter_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	meter_text.add_theme_font_size_override("font_size", 18)
	meter_text.add_theme_color_override("font_color", Color(1.0, 0.88, 0.4))
	mh.add_child(meter_text)
	meter_stop = _button("EXIT", Color(1.0, 0.45, 0.35))
	meter_stop.pressed.connect(func(): do_action("EXIT CAR" if car_role == "driver" else "STOP & GET OUT"))
	mh.add_child(meter_stop)
	meter_panel.visible = false
	ui.add_child(meter_panel)
	stand_btn = _button("STAND UP", Color(0.6, 0.9, 1.0))
	stand_btn.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	stand_btn.position = Vector2(140, -300)
	stand_btn.size = Vector2(150, 50)
	stand_btn.visible = false
	stand_btn.pressed.connect(func(): stand_up())
	ui.add_child(stand_btn)
	fade = ColorRect.new()
	fade.color = Color(0, 0, 0, 0)
	fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(fade)

func _button(text: String, col: Color) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(120, 48)
	b.add_theme_font_size_override("font_size", 18)
	var n := StyleBoxFlat.new()
	n.bg_color = Color(col.r * 0.18, col.g * 0.18, col.b * 0.18, 0.95)
	n.border_color = col
	n.set_border_width_all(2)
	n.set_corner_radius_all(10)
	n.content_margin_left = 14
	n.content_margin_right = 14
	b.add_theme_stylebox_override("normal", n)
	var h := n.duplicate() as StyleBoxFlat
	h.bg_color = Color(col.r * 0.35, col.g * 0.35, col.b * 0.35, 0.95)
	b.add_theme_stylebox_override("hover", h)
	b.add_theme_stylebox_override("pressed", h)
	b.add_theme_color_override("font_color", Color(1, 1, 1))
	return b

## Shows a spoken line (subtitle + voice). With options the box takes touches until one is picked.
func say(speaker: Node3D, who: String, text: String, options: Array = [], seconds := 4.5) -> void:
	_last_said = text
	dialog_name.text = who
	dialog_text.text = text
	for c in dialog_opts.get_children():
		c.queue_free()
	_options = options
	for o in options:
		var b := _button(String(o[0]), Color(0.4, 1.0, 0.65))
		var cb: Callable = o[1]
		b.pressed.connect(func(): _pick(cb))
		dialog_opts.add_child(b)
	dialog.visible = true
	if options.is_empty():
		dialog.remove_from_group("bq_modal")
		_line_timer = seconds
	else:
		dialog.add_to_group("bq_modal")
		_line_timer = 0.0
	if speaker != null:
		BQVoices.say(text, int(speaker.get_meta("npc_seed", 0)), _kind_of(speaker))

func _pick(cb: Callable) -> void:
	dialog.remove_from_group("bq_modal")
	_options = []
	dialog.visible = false
	cb.call()

func close_dialog() -> void:
	dialog.remove_from_group("bq_modal")
	dialog.visible = false
	_options = []
	if is_instance_valid(talking_to) and talking_to.has_method("release"):
		talking_to.release()
	talking_to = null

func _kind_of(n: Node) -> String:
	var s := String(n.name).to_lower() + " " + _model_name(n)
	for k in ["police", "soldier", "business", "bodyguard", "paramedic", "pilot"]:
		if s.contains(k):
			return "bouncer" if k == "bodyguard" else k
	return "citizen"

func _model_name(n: Node) -> String:
	var packed = n.get_meta("npc_model", null)
	return (packed as PackedScene).resource_path.get_file().get_basename() if packed is PackedScene else ""

func hero_name() -> String:
	var cs := player.get_node_or_null("CharacterSystem")
	return String(cs.get_active_character().get("codename", "HERO")) if cs != null else "HERO"

func _hero_id() -> String:
	var cs := player.get_node_or_null("CharacterSystem")
	return String(cs.get_active_character().get("id", "")) if cs != null else ""

func credits() -> int:
	return int(state.get("credits")) if state != null else 0

func _spend(n: int) -> bool:
	return state != null and state.spend_credits(n)

# =================================================================== context
## Text for the ACTION button ("" = nothing here).
## Refreshes first when the hero has moved since the last check, so a slow phone never shows (or acts on)
## a stale button: walking up to a car and tapping straight away always gives ENTER CAR.
func action_label() -> String:
	_refresh_if_stale()
	return _context

var _ctx_ms := 0
var _ctx_pos := Vector3.INF

func _refresh_if_stale(max_age_ms := 120) -> void:
	if not enabled or not is_instance_valid(player):
		return
	if Time.get_ticks_msec() - _ctx_ms > max_age_ms or player.global_position.distance_to(_ctx_pos) > 0.4:
		_refresh_context()

var _ella_ops: Node
var board_button: BQBoardButton   # scripts/bq_board_button.gd

func _ella_busy() -> bool:
	if not is_instance_valid(_ella_ops) and Engine.get_process_frames() % 60 == 0 and get_tree().current_scene != null:
		_ella_ops = get_tree().current_scene.find_child("EllaOps", true, false)
	var ops := _ella_ops if is_instance_valid(_ella_ops) else null
	if ops != null and ops.get("action_button") != null:
		var b = ops.get("action_button")
		return b is Control and (b as Control).visible
	return false

func _refresh_context() -> void:
	_ctx_ms = Time.get_ticks_msec()
	if is_instance_valid(player):
		_ctx_pos = player.global_position
	_context = ""
	_target = null
	for c in cars:
		if is_instance_valid(c):
			(c as BQCityCar).show_door(false)
	if not enabled or player == null or bool(player.get("defeated_state")):
		return
	if in_car != null:
		_context = "STOP & GET OUT" if car_role == "passenger" else "EXIT CAR"
		return
	if in_heli != null:
		_context = in_heli.action_text()
		return
	if not seated.is_empty():
		_context = "BUY DRINK" if bool(seated.get("bar", false)) else "STAND UP"
		return
	if player.get("in_vehicle") == true or _ella_busy():
		return
	var p := player.global_position
	# LANDLY CITY walk-in buildings: lifts to the roof, store counters, kitchens, beds (scripts/bq_city.gd)
	var city := get_tree().get_first_node_in_group("bq_city")
	if city != null:
		var cctx: Dictionary = city.context_at(p)
		if not cctx.is_empty():
			_set_ctx(String(cctx["label"]), cctx)
			return
	# lifts in walk-in landmarks (BQLift: terminal, towers ...)
	for lf in get_tree().get_nodes_in_group("bq_lifts"):
		var lctx: Dictionary = lf.lift_context(p)
		if not lctx.is_empty():
			_set_ctx(String(lctx["label"]), lctx)
			return
	if homes != null:
		var hctx = homes.context_at(p)
		if not hctx.is_empty():
			_set_ctx(String(hctx["label"]), hctx)
			return
		if homes.is_inside(p):
			if pose_supported():
				var hs: Dictionary = homes.free_seat_near(p, 1.3)
				if not hs.is_empty():
					_set_ctx("SIT", hs)
					return
			var resident := _nearest_person(p, 2.3, homes)
			if resident != null:
				_set_ctx("TALK", resident)
			return
	if interiors != null:
		var ictx = interiors.context_at(p)
		if not ictx.is_empty():
			_set_ctx(String(ictx["label"]), String(ictx["id"]))
			return
		if interiors.room_at(p) != "":
			# sit on any free chair in the room (and wait for someone)
			if pose_supported() and interiors.has_method("free_seat_near"):
				var chair: Dictionary = interiors.free_seat_near(p, 1.3)
				if not chair.is_empty():
					_set_ctx("SIT", chair)
					return
			var guest := _nearest_person(p, 2.3, interiors)
			if guest != null:
				_set_ctx("TALK", guest)
			return
	if club != null and club.is_inside(p):
		if _flat(p, club.exit_point()) < 2.6:
			_set_ctx("LEAVE CLUB", "exit")
			return
		# bar stools sit inside the bar zone: whichever is nearer wins (seat or counter)
		var near_seat = null
		var seat_d := 1.3
		if pose_supported():
			for s in club.seats:
				var d := _flat(p, s["pos"])
				if not bool(s["taken"]) and d < seat_d:
					seat_d = d
					near_seat = s
		var bar_d = _flat(p, club.bar_point())
		if near_seat != null and seat_d < bar_d:
			_set_ctx("SIT", near_seat)
			return
		if bar_d < 2.4:
			_set_ctx("BUY DRINK", "bar")
			return
		if near_seat != null:
			_set_ctx("SIT", near_seat)
			return
		var npc := _nearest_person(p, 2.3, club)
		if npc != null:
			_set_ctx("TALK", npc)
		return
	if club != null and _flat(p, club.entrance_point()) < 2.8:
		_set_ctx("ENTER CLUB", "club")
		return
	if atrium != null:
		if atrium.is_inside(p):
			if _flat(p, atrium.exit_point()) < 2.6:
				_set_ctx("LEAVE COLLEGE", "atrium_exit")
				return
			var student := _nearest_person(p, 2.3, atrium)
			if student != null:
				_set_ctx("TALK", student)
			return
		if _flat(p, atrium.entrance_point()) < 3.0:
			_set_ctx("ENTER COLLEGE", "atrium")
			return
	# a hero standing right at a parked car's door gets that car, even with a helicopter parked
	# nearby (military base: the army pickups stand beside the helipad)
	var at_prop := nearest_parked_prop(p)
	for h in get_tree().get_nodes_in_group("flyable_helis"):
		var heli := h as BQFlyableHeli
		if heli != null and heli.is_parked() and _flat(p, heli.door_point()) < 3.6:
			if at_prop != null and _flat(p, heli.door_point()) > 1.5:
				continue
			_set_ctx("FLY HELICOPTER", heli)
			return
	# SHARED ONLINE CARS: a team mate's car with a free seat (BQSharedRide)
	var ride := BQSharedRide.nearest_ride(player, p)
	if not ride.is_empty():
		(ride["car"] as BQCityCar).show_door(true, "🚪 RIDE")
		_set_ctx("RIDE WITH " + String(ride["name"]), ride["car"])
		return
	var best: BQCityCar
	var bd := 3.0
	for c in cars:
		var car := c as BQCityCar
		if not is_instance_valid(car) or car.mode != "parked" or car.is_wrecked:
			continue
		var d := _flat(p, car.door_point())
		if d < 6.0:
			car.show_door(true, "TAXI • %d/min" % car.price_per_min if car.kind == "taxi" else "🚪 ENTER")
		if d < bd:
			bd = d
			best = car
	if best != null:
		if best.kind == "taxi":
			_set_ctx("HIRE TAXI", best)
		else:
			_set_ctx("ENTER CAR", best)   # no renting: walk up, tap the door, get in
		return
	# ANY car on the street: traffic stops for a hero standing beside it; the door button pops out
	var street := nearest_street_car(p)
	if not street.is_empty():
		_set_ctx("ENTER CAR", {"street": street})
		return
	# ANY parked car (Neon Strip kerb, stadium + airport car parks, fire station, park): same door button
	var prop := nearest_parked_prop(p)
	if prop != null:
		_set_ctx("ENTER CAR", {"prop": prop})
		return
	for c in cars:
		var car := c as BQCityCar
		if is_instance_valid(car) and car.kind == "rental" and is_instance_valid(car.person) and _flat(p, car.person.global_position) < 2.3:
			pass
	var npc2 := _nearest_person(p, 2.3, get_tree().current_scene)
	if npc2 != null:
		_set_ctx("TALK", npc2)

func _set_ctx(label: String, target: Variant) -> void:
	_context = label
	_target = target

func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length() if absf(a.y - b.y) < 6.0 else INF

func _nearest_person(p: Vector3, r: float, _scope: Node) -> Node3D:
	var best: Node3D
	var bd := r
	for n in get_tree().get_nodes_in_group("citizens"):
		var c := n as Node3D
		if c == null or not c.is_visible_in_tree():
			continue
		var d := _flat(p, c.global_position)
		if d < bd:
			bd = d
			best = c
	return best

# =================================================================== actions
func _unhandled_input(event: InputEvent) -> void:
	if not enabled or _context.is_empty():
		return
	if event.is_action_pressed("interact") or (event is InputEventKey and event.pressed and not event.echo and (event as InputEventKey).keycode == KEY_E):
		if not _options.is_empty():
			return
		do_action(_context)
		get_viewport().set_input_as_handled()

func do_action(label: String) -> void:
	# acting during the hero's opening entrance ends the entrance first (it would otherwise pull the hero
	# back to the landing spot while they get into a car, sit down, etc.)
	var aura := player.get_node_or_null("HeroAura") if is_instance_valid(player) else null
	if aura != null and bool(aura.get("arriving")) and aura.has_method("finish_arrival"):
		aura.finish_arrival()
	_refresh_if_stale()
	if _target is Dictionary and bool((_target as Dictionary).get("city", false)) and label == _context:
		var city := get_tree().get_first_node_in_group("bq_city")
		if city != null:
			city.do_action(_target, self)
		return
	if _target is Dictionary and (_target as Dictionary).has("lift") and label == _context:
		var lf = (_target as Dictionary)["lift"]
		if is_instance_valid(lf):
			lf.ride(_target, self)
		return
	if homes != null and _target is Dictionary and bool((_target as Dictionary).get("homes", false)) and label == _context:
		homes.do_action(_target)
		return
	if interiors != null and (label.begins_with("ENTER ") or label.begins_with("LEAVE ")):
		var iid = String(interiors.call("id_for_label", label))
		if iid != "":
			if label.begins_with("ENTER "):
				enter_interior(iid)
			else:
				leave_interior()
			return
	if label.begins_with("RIDE WITH ") and _target is BQCityCar and is_instance_valid(_target):
		get_in_through_door(_target, maxi(1, (_target as BQCityCar).free_seat(1)))
		return
	match label:
		"EXIT CAR":
			exit_car()
		"STOP & GET OUT":
			stop_ride()
		"STAND UP":
			stand_up()
		"LEAVE CLUB":
			leave_club()
		"ENTER CLUB":
			enter_club()
		"ENTER COLLEGE":
			enter_atrium()
		"LEAVE COLLEGE":
			leave_atrium()
		"BUY DRINK":
			offer_drinks()
		"SIT":
			if _target is Dictionary:
				sit(_target)
		"TALK":
			if _target is Node3D:
				talk_to(_target)
		"HIRE TAXI":
			if _target is BQCityCar:
				offer_taxi(_target)
		"RENT CAR":
			if _target is BQCityCar:
				offer_rental(_target)
		"ENTER CAR":
			if _target is BQCityCar:
				get_in_through_door(_target)
			elif _target is Dictionary and (_target as Dictionary).has("street"):
				var sc := borrow_street_car((_target as Dictionary)["street"])
				if sc != null:
					get_in_through_door(sc)
			elif _target is Dictionary and (_target as Dictionary).has("prop"):
				var pc := borrow_parked_prop((_target as Dictionary)["prop"])
				if pc != null:
					get_in_through_door(pc)
		"RETURN CAR":
			return_car()
		"FLY HELICOPTER":
			if _target is BQFlyableHeli:
				board_heli(_target)
		"LAND":
			if in_heli != null:
				in_heli.land()
		"GET OUT":
			exit_heli()

# ------------------------------------------------------------------- helicopter
func board_heli(heli: BQFlyableHeli) -> void:
	if in_heli != null or in_car != null:
		return
	close_dialog()
	var sfx := get_node_or_null("/root/BQSfx")
	if sfx != null:
		sfx.play("door_close", null, -4.0)
	in_heli = heli
	player.set("in_vehicle", true)
	player.velocity = Vector3.ZERO
	player.set_physics_process(false)
	_show_hero(false)
	heli.board(player, self)
	_refresh_context()

func exit_heli() -> void:
	if in_heli == null:
		return
	var heli := in_heli
	in_heli = null
	var at := heli.leave()
	_show_hero(true)
	player.set("in_vehicle", false)
	player.set_physics_process(true)
	player.global_position = at + Vector3(0, 0.6, 0)
	player.velocity = Vector3.ZERO
	var sfx := get_node_or_null("/root/BQSfx")
	if sfx != null:
		sfx.play("door_open", null, -4.0)
	_refresh_context()

# ------------------------------------------------------------------- rentals
func offer_rental(car: BQCityCar) -> void:
	var owner := car.person
	if is_instance_valid(owner) and owner.has_method("hold"):
		owner.hold("talk", player, "talk")
		talking_to = owner
	say(owner, "CAR OWNER", "Hi %s! This %s is mine. Rent it for %d coins a minute. You only pay while you're inside it." % [hero_name(), car.display_name.to_lower(), car.price_per_min], [
		["RENT IT", func(): _rent(car)],
		["NO THANKS", func():
			say(owner, "CAR OWNER", "No problem. I'll be right here.")
			_release_later(owner)],
	])

func _rent(car: BQCityCar) -> void:
	if credits() < car.price_per_min:
		say(car.person, "CAR OWNER", "You need at least %d coins for the first minute." % car.price_per_min)
		_offer_coins()
		_release_later(car.person)
		return
	rented_car = car
	say(car.person, "CAR OWNER", "Here are the keys. The meter starts when you get in. Drive safe!")
	_release_later(car.person)

func return_car() -> void:
	if rented_car == null:
		return
	var owner := rented_car.person
	rented_car = null
	say(owner, "CAR OWNER", "Thanks for bringing it back! Come again.")

# ------------------------------------------------------------------- taxis
func offer_taxi(car: BQCityCar) -> void:
	var opts: Array = []
	for place in ["HQ", "MISSION", "TRAINING", "CLUB VERDE", "VILLAS"]:
		var dest: Vector3 = PLACES[place]
		if _flat(car.global_position, dest) < 18.0:
			continue
		opts.append([place, func(): _start_taxi(car, place)])
	opts.append(["NO THANKS", func(): say(car.person, "TAXI DRIVER", "Okay, have a good day!")])
	say(car.person, "TAXI DRIVER", "Taxi! %d coins a minute, you pay by the second. Where to?" % car.price_per_min, opts)

func _start_taxi(car: BQCityCar, place: String) -> void:
	if credits() < 2:
		say(car.person, "TAXI DRIVER", "Sorry, you don't have enough coins for a ride.")
		_offer_coins()
		return
	enter_car(car, "passenger")
	var pts: Array = BQEllaRoads.route(car.global_position, PLACES[place])
	if pts.is_empty():
		pts = [PLACES[place]]
	car.drive_route(pts)
	_start_meter(float(car.price_per_min) / 60.0, "TAXI • %s" % place)
	say(car.person, "TAXI DRIVER", "%s, here we go! Tap STOP whenever you want to get out." % place.capitalize())

func _on_car_arrived(car: BQCityCar) -> void:
	if car == in_car and car_role == "passenger":
		var paid := meter_paid
		_finish_ride()
		say(car.person, "TAXI DRIVER", "Here we are! That's %d coins. Thank you!" % paid)

func stop_ride() -> void:
	if in_car == null:
		return
	if car_role == "driver":
		exit_car()
		return
	var car := in_car
	var paid := meter_paid
	car.park()
	_finish_ride()
	say(car.person, "TAXI DRIVER", "Okay, stopping here. That's %d coins." % paid)

func _finish_ride() -> void:
	_stop_meter()
	if in_car != null:
		in_car.park()
	exit_car()

# ------------------------------------------------------------------- in / out
## GETTING IN LIKE A PERSON: the hero walks to the driver's door, turns to it, reaches for the handle, the
## door swings open, the hero climbs in and the door shuts behind them.
var entering := false
func get_in_through_door(car: BQCityCar, seat := 0) -> void:
	if entering or in_car != null or not is_instance_valid(car):
		return
	seat = car.free_seat(seat)
	if seat < 0:
		say(null, "CAR", "This car is full.")
		return
	entering = true
	close_dialog()
	player.set_physics_process(false)
	player.velocity = Vector3.ZERO
	var door := car.door_point_i(seat)
	door.y = player.global_position.y
	var face := atan2(car.global_position.x - door.x, car.global_position.z - door.z)
	var walk_time := clampf(player.global_position.distance_to(door) / 2.2, 0.15, 1.2)
	var pres := player.get_node_or_null("CharacterPresentation")
	var t := player.create_tween()
	t.tween_property(player, "global_position", door, walk_time)
	t.parallel().tween_property(player, "rotation:y", face, minf(0.3, walk_time))
	await t.finished
	if pres != null and pres.has_method("play_action_animation"):
		pres.play_action_animation("car_enter")   # motion-capture reach for the door (falls back to interact)
	await get_tree().create_timer(0.25).timeout
	if not is_instance_valid(car):
		entering = false
		player.set_physics_process(true)
		return
	var dt: Tween = car.swing_door(true) if seat == 0 else null
	if dt != null:
		await dt.finished
	var sp := car.seat_point_i(seat)
	var t2 := player.create_tween()
	t2.tween_property(player, "global_position", Vector3(sp.x, player.global_position.y + 0.2, sp.z), 0.45).set_trans(Tween.TRANS_SINE)
	t2.parallel().tween_property(player, "rotation:y", car.rotation.y, 0.45)
	await t2.finished
	entering = false
	enter_car(car, "driver" if seat == 0 else "rider", seat)
	if seat == 0:
		car.swing_door(false)

func enter_car(car: BQCityCar, role: String, seat := -1) -> void:
	var _bq_sfx := get_node_or_null("/root/BQSfx")
	if _bq_sfx != null:
		_bq_sfx.play("door_close", null, -4.0)
	if in_car != null:
		return
	close_dialog()
	in_car = car
	car_role = role
	car_seat = seat if seat >= 0 else (0 if role == "driver" else 3)
	car.take_seat(car_seat, player)
	player.set("in_vehicle", true)
	player.set_meta("bq_car", car)   # shots at a hero in a car hit the car body (player.take_damage)
	if not car.wrecked.is_connected(_on_car_wrecked):
		car.wrecked.connect(_on_car_wrecked)
	player.velocity = Vector3.ZERO
	player.set_physics_process(false)
	_apply_pose("drive" if role == "driver" else "sit", true)
	if role == "driver":
		car.mode = "drive"
		car._update_night_lights()
		drive_hud = BQDriveHUD.new()
		drive_hud.car = car
		if not drive_hud.view_changed.is_connected(_on_drive_view_changed):
			drive_hud.view_changed.connect(_on_drive_view_changed)
		car.hud = drive_hud
		get_tree().current_scene.add_child(drive_hud)
	var rig := player.get("camera_rig") as SpringArm3D
	if rig != null and car.body != null:
		rig.add_excluded_object(car.body.get_rid())
	car_gun = BQCarGun.new()
	car_gun.setup(player, car, self)
	get_tree().current_scene.add_child(car_gun)
	_place_in_car()
	if _hero_id() == "ella":
		_board_guards(car)
	car_entered.emit(car, car_seat)

## The car was shot to pieces: everybody out, and the blast hurts (BQDamage "car_wreck_blast_pct").
func _on_car_wrecked(car: Node3D) -> void:
	if in_car != car:
		return
	exit_car()
	BQDamage.apply_percent(player, float(BQDamage.table()["car_wreck_blast_pct"]))
	say(null, "CAR", "Your car is wrecked — get clear!")

func exit_car() -> void:
	if in_car == null:
		return
	var car := in_car
	if car_role == "driver":
		car.park()
		_stop_meter()
	car.hud = null
	if is_instance_valid(drive_hud):
		drive_hud.queue_free()
	drive_hud = null
	if is_instance_valid(car_gun):
		car_gun.queue_free()
	car_gun = null
	_show_hero(true)
	var rig := player.get("camera_rig") as SpringArm3D
	if rig != null and car.body != null:
		rig.remove_excluded_object(car.body.get_rid())
	_unboard_guards(car)
	car.leave_seat(player)
	if player.has_meta("bq_car"):
		player.remove_meta("bq_car")
	if car.wrecked.is_connected(_on_car_wrecked):
		car.wrecked.disconnect(_on_car_wrecked)
	var out_seat := car_seat
	in_car = null
	car_role = ""
	car_seat = 0
	_apply_pose("", false)
	player.set("in_vehicle", false)
	player.set_physics_process(true)
	player.global_position = car.door_point_i(out_seat) + Vector3(0, 1.0, 0)
	player.velocity = Vector3.ZERO
	var pres := player.get_node_or_null("CharacterPresentation")
	if pres != null and pres.has_method("play_action_animation"):
		pres.play_action_animation("car_exit")   # motion-capture step out of the car (heroes that have the clip)
	var dt := car.swing_door(true, 0.25)
	if dt != null:
		dt.tween_interval(0.35)
		dt.tween_callback(func(): car.swing_door(false))
	car_left.emit(car, out_seat)

## The car we sat in is gone (a team mate's car on another phone that vanished): stand up where we are.
func _lost_car() -> void:
	in_car = null
	car_role = ""
	car_seat = 0
	if is_instance_valid(drive_hud):
		drive_hud.queue_free()
	drive_hud = null
	if is_instance_valid(car_gun):
		car_gun.queue_free()
	car_gun = null
	_show_hero(true)
	if player.has_meta("bq_car"):
		player.remove_meta("bq_car")
	_apply_pose("", false)
	player.set("in_vehicle", false)
	player.set_physics_process(true)
	player.global_position += Vector3(1.6, 0.8, 0)

func _place_in_car() -> void:
	if in_car == null:
		return
	var seat := in_car.seat_point_i(car_seat)
	# tall heroes (Star in the low supercar) sink into the seat so the head and shoulders stay under the roof
	player.global_position = seat + Vector3(0, 0.62 - _hips_height + _player_feet_offset() - seat_sink(in_car), 0)
	player.rotation.y = in_car.rotation.y
	var visual := player.get_node_or_null("CharacterVisual") as Node3D
	if visual != null:
		visual.global_rotation.y = in_car.rotation.y
	# camera swings behind the car while it moves
	if absf(in_car.speed) > 1.0:
		var want := in_car.rotation.y + PI
		player.set("camera_yaw", lerp_angle(float(player.get("camera_yaw")), want, 0.06 if car_role != "driver" else 0.1))

## Camera views while driving: CHASE (close behind), FAR (high behind), HOOD (on the bonnet), COCKPIT (driver's eyes).
func _drive_camera() -> void:
	var rig := player.get("camera_rig") as SpringArm3D
	if rig == null or in_car == null:
		return
	var cam := player.get("camera_3d") as Camera3D
	var view := drive_hud.view if is_instance_valid(drive_hud) else 0
	var yaw := in_car.rotation.y + PI
	match view:
		0, 1:
			_show_hero(true)
			if _gun_camera(rig):
				return
			var far := view == 1
			player.set("camera_pitch", lerpf(float(player.get("camera_pitch")), -0.36 if far else -0.2, 0.08))
			rig.rotation = Vector3(float(player.get("camera_pitch")), float(player.get("camera_yaw")), 0.0)
			rig.global_position = in_car.global_position + Vector3(0, in_car.height + (2.2 if far else 1.0), 0)
			rig.spring_length = 15.0 if far else 8.5
		2, 3:
			_show_hero(view == 2)
			player.set("camera_yaw", yaw)
			player.set("camera_pitch", -0.06)
			var eye := Vector3(0, in_car.height * 0.92, in_car.length * 0.42) if view == 2 else Vector3(-0.36, in_car.height * 0.8, 0.05)
			rig.global_position = in_car.to_global(eye)
			rig.rotation = Vector3(-0.06 if view == 2 else -0.08, yaw, 0.0)
			rig.spring_length = 0.0
			if cam != null:
				cam.h_offset = 0.0
				cam.rotation.x = 0.0

## COMBAT CAMERA: while the hero shoots from the window, the camera swings round behind the gun arm and
## comes closer, so the arm, the gun and the target are all in view; when shooting stops it goes back
## behind the car (the normal chase view takes over and eases the yaw back).
var gun_cam_blend := 0.0
func _gun_camera(rig: SpringArm3D) -> bool:
	var active := is_instance_valid(car_gun) and car_gun.arm_t > 0.0
	gun_cam_blend = move_toward(gun_cam_blend, 1.0 if active else 0.0, get_process_delta_time() * 3.0)
	if gun_cam_blend <= 0.001:
		return false
	var aim: Vector3 = car_gun.aim_dir if is_instance_valid(car_gun) else in_car.forward()
	var flat := Vector3(aim.x, 0, aim.z)
	if flat.length() < 0.05:
		flat = in_car.forward()
	flat = flat.normalized()
	var want_yaw := atan2(-flat.x, -flat.z)
	var cam_yaw := lerp_angle(float(player.get("camera_yaw")), want_yaw, 0.14 * gun_cam_blend + 0.02)
	player.set("camera_yaw", cam_yaw)
	player.set("camera_pitch", lerpf(float(player.get("camera_pitch")), -0.16, 0.1))
	rig.rotation = Vector3(float(player.get("camera_pitch")), cam_yaw, 0.0)
	# pivot at the hero's shoulder, nudged out to the window side, a little higher than the roof
	var pivot := player.global_position + Vector3.UP * 1.15 + flat * 0.4
	var chase := in_car.global_position + Vector3(0, in_car.height + 1.0, 0)
	rig.global_position = chase.lerp(pivot + Vector3.UP * 0.35, gun_cam_blend)
	rig.spring_length = lerpf(8.5, 4.6, gun_cam_blend)
	return true

func _on_drive_view_changed(_v: int) -> void:
	_drive_camera()

var _cockpit_hidden: Array = []

## Hide the hero's own body for the COCKPIT view (the camera sits where the eyes are).
func _show_hero(on: bool) -> void:
	if on:
		for n in _cockpit_hidden:
			if is_instance_valid(n):
				(n as Node3D).visible = true
		_cockpit_hidden.clear()
		return
	if not _cockpit_hidden.is_empty():
		return
	for ch in player.get_children():
		if ch is Node3D and not (ch is CollisionShape3D) and not (ch is Light3D) and not (ch is SpringArm3D) and not (ch is Camera3D) and (ch as Node3D).visible:
			if ch.find_children("*", "VisualInstance3D", true, false).size() > 0 or ch is VisualInstance3D:
				(ch as Node3D).visible = false
				_cockpit_hidden.append(ch)

func hero_hidden_for_cockpit() -> bool:
	return not _cockpit_hidden.is_empty()

func _player_feet_offset() -> float:
	# distance from the player's origin down to the soles
	var cs := player.get_node_or_null("CollisionShape3D") as CollisionShape3D
	if cs != null and cs.shape is CapsuleShape3D:
		return (cs.shape as CapsuleShape3D).height * 0.5 - cs.position.y
	return 1.0

# ------------------------------------------------------------------- meter
func _start_meter(rate: float, label: String) -> void:
	meter_on = true
	meter_rate = rate
	meter_owed = 0.0
	meter_paid = 0
	meter_time = 0.0
	meter_label = label
	meter_panel.visible = true

func _stop_meter() -> void:
	meter_on = false
	meter_panel.visible = false

func _tick_meter(delta: float) -> void:
	if not meter_on:
		return
	# rental meters only run while the hero sits in the car
	if in_car == null:
		_stop_meter()
		return
	meter_time += delta
	meter_owed += meter_rate * delta
	while meter_owed >= 1.0:
		if not _spend(1):
			var car := in_car
			if car_role == "passenger":
				_finish_ride()
			else:
				exit_car()
			say(car.person, "DRIVER" if car.kind == "taxi" else "CAR OWNER", "You're out of coins, so the meter stopped. Get more coins and come back!")
			_offer_coins()
			return
		meter_owed -= 1.0
		meter_paid += 1
	meter_text.text = "%s   %d coins/min   %d:%02d   paid %d   (coins %d)" % [meter_label, int(round(meter_rate * 60.0)), int(meter_time) / 60, int(meter_time) % 60, meter_paid, credits()]
	meter_stop.text = "EXIT CAR" if car_role == "driver" else "STOP"

func _offer_coins() -> void:
	var kit := player.get_node_or_null("EPKit")
	if kit != null and kit.has_method("is_active") and kit.is_active():
		kit.open_store("CREDITS")

# ------------------------------------------------------------------- talking
const LINES := {
	"citizen": ["Hey! Lovely day in Landly City, isn't it?", "You're a hero, right? Thanks for keeping us safe!",
		"Have you been to Club Verde? The DJ is amazing tonight.", "Careful, I saw drones near the boulevard.",
		"Need a ride? The taxis on the avenue are fair.", "I love this city. Everyone looks out for each other."],
	"police": ["Officer on duty. The avenue is clear for now.", "Stay sharp, hero. We had reports of drones near the mission beacon."],
	"soldier": ["HQ is secure. Report anything strange.", "Good to see you, hero. We've got your back."],
	"business": ["Busy day at the office. Deals everywhere!", "If you need a car, my sedan's for rent down the street."],
	"paramedic": ["If you get hurt, come see us. Stay safe out there!"],
	"pilot": ["The helicopter is fuelled and ready when the team needs it."],
	"bouncer": ["Welcome to Club Verde. Enjoy the music, keep it friendly."],
	"dj": ["This beat is for you! Make some noise!", "Neon Strip never sleeps!"],
	"bartender": ["What can I get you? The Neon Splash is our best.", "Water is free for heroes."],
	"dealer": ["Place your bets, please.", "The table is hot tonight!", "Chips at the cashier, good luck!"],
	"casino": ["I just hit the jackpot... almost!", "Red or black? I always go red.", "This place is amazing at night."],
	"receptionist": ["Your key card, please enjoy your stay.", "Breakfast is served from seven on the first floor."],
	"hotel": ["We just checked in, the view is amazing!", "Have you seen the pool on the roof?"],
	"bellboy": ["Let me take your bags!", "The elevators are on the left."],
	"operator": ["All squads green, commander.", "Drones spotted near the boulevard, tracking now.", "HQ systems running at full power."],
	"cashier": ["Next please!", "Do you want a bag with that?", "We have a promo on drinks today."],
	"shopper": ["Have you seen the price of rice?", "The bakery aisle smells so good.", "I always forget something!"],
	"diner": ["The grilled fish here is the best in Landly!", "Try the jollof, trust me.", "This view of the harbour is perfect."],
	"chef": ["Fresh from the harbour this morning!", "Two minutes, your order is almost ready!"],
	"waiter": ["Right away!", "Can I bring you the menu?"],
	"host": ["Table for one? Follow me.", "Enjoy your meal!"],
	"visitor": ["I'm here to report a lost phone.", "Is the line always this long?"],
	"nurse": ["Please take a seat, the doctor will see you soon.", "Stay hydrated, hero!"],
	"patient": ["I've been waiting an hour...", "Just a sprained ankle, nothing bad."],
	"agent": ["Passport and ticket, please.", "Your gate is B12, boarding in forty minutes."],
	"traveller": ["My flight is delayed again!", "I'm off to Dubai for the weekend.", "Where is gate B12?"],
	"security": ["Keep your bags with you at all times.", "All clear, move along please."],
	"vendor": ["Hot suya! Get it while it's hot!", "Two for one on drinks before kick-off!"],
	"fan": ["LANDLY FC! LANDLY FC!", "What a goal that was!", "Best seats in the house today!"],
	"club": ["This song is amazing!", "The DJ is on fire tonight!", "Have you tried the Verde Fizz at the bar?", "Come dance with us!"],
}

func talk_to(npc: Node3D) -> void:
	if npc.has_method("hold"):
		npc.hold("talk", player, "talk")
	talking_to = npc
	var kind := _kind_of(npc)
	var sk := String(npc.get_meta("speaker_kind", ""))
	if interiors != null and interiors.room_at(npc.global_position) != "" and LINES.has(sk):
		kind = sk
	if club != null and club.is_inside(npc.global_position):
		kind = "club"
		if npc == club.bartender:
			offer_drinks()
			return
		if npc == club.dj:
			say(npc, "DJ", "Welcome to Club Verde, %s! This one's for you!" % hero_name(), [["WAVE", func(): close_dialog()]])
			return
	var bank: Array = LINES.get(kind, LINES["citizen"])
	var line := String(bank[randi() % bank.size()])
	if line == _last_said and bank.size() > 1:
		line = String(bank[(bank.find(line) + 1) % bank.size()])
	say(npc, kind.to_upper() if kind != "citizen" else "CITIZEN", line, [
		["THANKS!", func(): _reply(npc, "Any time! Stay safe.", "wave")],
		["WHERE'S THE CLUB?", func(): _reply(npc, "Club Verde is on the avenue near the gate. Look for the green lights!", "point")],
		["ANY TROUBLE?", func(): _reply(npc, "Enemies were seen near the mission beacon. Be careful!", "point")],
		["BYE", func(): _reply(npc, "See you around!", "wave")],
	])

func _reply(npc: Node3D, text: String, clip: String) -> void:
	if is_instance_valid(npc) and npc.has_method("hold"):
		npc.hold("talk", player, clip)
	say(npc, "", text)
	_release_later(npc)

func _release_later(npc: Node3D, after := 3.5) -> void:
	await get_tree().create_timer(after).timeout
	if is_instance_valid(npc) and npc.has_method("release") and npc != _approach_npc:
		npc.release()
	if talking_to == npc:
		talking_to = null

## Now and then a passer-by walks up to the hero with a question.
func _update_approach(delta: float) -> void:
	if in_car != null or not seated.is_empty() or dialog.visible or (club != null and club.is_inside(player.global_position)):
		return
	if is_instance_valid(_approach_npc):
		if bool(_approach_npc.get("reached_target")) and _approach_q.is_empty():
			_ask_question(_approach_npc)
		elif _flat(_approach_npc.global_position, player.global_position) > 30.0:
			_approach_npc.release()
			_approach_npc = null
		return
	_approach_timer -= delta
	if _approach_timer > 0.0:
		return
	_approach_timer = randf_range(45.0, 80.0)
	var best: Node3D
	var bd := 16.0
	for n in get_tree().get_nodes_in_group("citizens"):
		var c := n as Node3D
		if c == null or BQStr.of(c.get("mode")) != "walk" or BQStr.of(c.get("hold_mode")) != "":
			continue
		var k := _kind_of(c)
		if k != "citizen" and k != "business":
			continue
		var d := _flat(c.global_position, player.global_position)
		if d > 4.0 and d < bd:
			bd = d
			best = c
	if best != null:
		_approach_npc = best
		_approach_q = {}
		best.hold("approach", player, "wave")

func _ask_question(npc: Node3D) -> void:
	var hero := hero_name()
	var qs := [
		{"q": "Excuse me! Are you %s? Can I take a photo with you?" % hero, "a": [["SURE!", "Wow, thank you! My friends won't believe this!", "clap"], ["NOT NOW", "Oh, okay. Maybe next time!", "idle"]]},
		{"q": "Hi! I'm a bit lost. Which way to the HQ?", "a": [["UP THE AVENUE", "North up the avenue? Thank you so much!", "salute"], ["TAKE A TAXI", "Good idea, I'll grab one on the avenue.", "wave"]]},
		{"q": "Hey %s, could you spare 5 coins for the bus?" % hero, "a": [["GIVE 5 COINS", "", "clap"], ["SORRY, NO", "No problem, have a good one!", "idle"]]},
		{"q": "Are you coming to the party at Club Verde tonight?", "a": [["YES!", "Great! It's right by the gate. See you there!", "clap"], ["MAYBE LATER", "Okay, don't miss the DJ!", "wave"]]},
		{"q": "Is it safe to walk to the boulevard? I heard about drones.", "a": [["I'LL HANDLE IT", "Thank you, hero! I feel safer already.", "salute"], ["STAY INSIDE", "Okay, I'll be careful.", "look_around"]]},
	]
	_approach_q = qs[randi() % qs.size()]
	talking_to = npc
	var opts: Array = []
	for a in _approach_q["a"]:
		var label: String = a[0]
		var answer: String = a[1]
		var clip: String = a[2]
		opts.append([label, func():
			var said := answer
			if label == "GIVE 5 COINS":
				said = "Thank you so much! You're the best!" if _spend(5) else "Oh, you're short too? Don't worry about it!"
			var who := npc
			_approach_npc = null
			_approach_q = {}
			_reply(who, said, clip)])
	say(npc, "CITIZEN", String(_approach_q["q"]), opts)

# ------------------------------------------------------------------- big interiors (Step 5)
const INTERIOR_HELLO := {
	"neon_club": ["dj", "DJ", "Neon Strip in the house! %s, hit the dance floor!"],
	"casino": ["dealer", "DEALER", "Welcome to the Landly Casino, %s. Feeling lucky tonight?"],
	"hotel": ["receptionist", "RECEPTION", "Welcome to the Grand Hotel, %s. Your suite is ready."],
	"bq_hq": ["operator", "BQ OPS", "Commander %s on deck! All squads reporting in."],
	"daily_mart": ["cashier", "CASHIER", "Welcome to Daily Mart, %s! Fresh bread just came out."],
	"restaurant": ["host", "HOST", "Good evening, %s. A table by the sea window?"],
	"police": ["police", "OFFICER", "Precinct 12. Good to see you, %s. The city is calm for now."],
	"hospital": ["nurse", "NURSE", "General Hospital. Are you hurt, %s? We can patch you up fast."],
	"airport": ["agent", "CHECK-IN", "Welcome to Landly International, %s. Where are we flying today?"],
	"stadium": ["vendor", "VENDOR", "Match day! Grab some suya before kick-off, %s!"],
}

func enter_interior(id: String) -> void:
	var _bq_sfx := get_node_or_null("/root/BQSfx")
	if _bq_sfx != null:
		_bq_sfx.play("door_open", null, -4.0)
	await _fade(true)
	var spawn = interiors.open_room(id)
	player.global_position = spawn + Vector3(0, _player_feet_offset(), 0)
	player.velocity = Vector3.ZERO
	player.set("camera_yaw", 0.0)
	_set_city_lights(false)
	await _fade(false)
	var hello: Array = INTERIOR_HELLO.get(id, [])
	if hello.size() == 3:
		for n in interiors.people:
			if is_instance_valid(n) and String(n.get_meta("speaker_kind", "")) == hello[0]:
				say(n, hello[1], String(hello[2]) % hero_name())
				break

func leave_interior() -> void:
	if not seated.is_empty():
		stand_up()
	var id = interiors.current_id
	await _fade(true)
	interiors.close_room()
	_set_city_lights(true)
	if id != "":
		player.global_position = interiors.street_exit_point(id) + Vector3(0, _player_feet_offset(), 0)
	player.velocity = Vector3.ZERO
	await _fade(false)

# ------------------------------------------------------------------- club
func enter_club() -> void:
	var _bq_sfx := get_node_or_null("/root/BQSfx")
	if _bq_sfx != null:
		_bq_sfx.play("door_open", null, -4.0)
	await _fade(true)
	player.global_position = club.inside_spawn() + Vector3(0, _player_feet_offset(), 0)
	player.velocity = Vector3.ZERO
	player.set("camera_yaw", 0.0)
	_set_city_lights(false)
	club.set_music(true)
	await _fade(false)
	if is_instance_valid(club.dj):
		say(club.dj, "DJ", "Welcome to Club Verde, %s! Make some noise!" % hero_name())

func enter_atrium() -> void:
	var _bq_sfx := get_node_or_null("/root/BQSfx")
	if _bq_sfx != null:
		_bq_sfx.play("door_open", null, -4.0)
	await _fade(true)
	player.global_position = atrium.inside_spawn() + Vector3(0, _player_feet_offset(), 0)
	player.velocity = Vector3.ZERO
	player.set("camera_yaw", -PI * 0.5)
	_set_city_lights(false)
	var env_node := get_tree().current_scene.get_node_or_null("Environment") as WorldEnvironment
	if env_node != null and env_node.environment != null:
		env_node.environment.ambient_light_color = Color(0.85, 0.9, 0.95)
		env_node.environment.ambient_light_energy = 0.9
	await _fade(false)
	if atrium.people.size() > 8 and is_instance_valid(atrium.people[8]):
		say(atrium.people[8], "RECEPTION", "Welcome to Landly College, %s! Classes are upstairs, the library is on the second floor." % hero_name())

func leave_atrium() -> void:
	await _fade(true)
	_set_city_lights(true)
	player.global_position = atrium.street_exit_point() + Vector3(0, _player_feet_offset(), 0)
	player.velocity = Vector3.ZERO
	await _fade(false)

func leave_club() -> void:
	if not seated.is_empty():
		stand_up()
	await _fade(true)
	club.set_music(false)
	_set_city_lights(true)
	player.global_position = club.street_exit_point() + Vector3(0, _player_feet_offset(), 0)
	player.velocity = Vector3.ZERO
	await _fade(false)

func _set_city_lights(on: bool) -> void:
	var scene := get_tree().current_scene
	var dn := scene.find_child("DayNight", false, false) if scene != null else null
	if dn == null and scene != null and scene.get("day_night") != null:
		dn = scene.get("day_night")
	if dn != null and "indoors" in dn:
		dn.indoors = not on
	for n in ["Sun", "FillLight"]:
		var l := scene.get_node_or_null(n) as Light3D
		if l != null:
			l.visible = on
	var env_node := scene.get_node_or_null("Environment") as WorldEnvironment
	if env_node != null and env_node.environment != null:
		var env := env_node.environment
		if not on:
			_club_lights = {"ambient": env.ambient_light_energy, "fog": env.fog_enabled, "color": env.ambient_light_color, "source": env.ambient_light_source}
			env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
			env.ambient_light_color = Color(0.35, 0.55, 0.45)
			env.ambient_light_energy = 0.45
			env.fog_enabled = false
		elif not _club_lights.is_empty():
			env.ambient_light_energy = float(_club_lights["ambient"])
			env.fog_enabled = bool(_club_lights["fog"])
			env.ambient_light_color = _club_lights["color"]
			env.ambient_light_source = _club_lights["source"]

func _fade(to_black: bool) -> void:
	var tw := create_tween()
	tw.tween_property(fade, "color:a", 1.0 if to_black else 0.0, 0.35)
	await tw.finished

func offer_drinks() -> void:
	var bt = club.bartender
	if is_instance_valid(bt) and bt.has_method("hold"):
		bt.hold("talk", player, "talk")
	var opts: Array = []
	for d in DRINKS:
		var dname: String = d[0]
		var price: int = d[1]
		var heal: int = d[2]
		opts.append(["%s • %d" % [dname, price], func(): _buy_drink(dname, price, heal)])
	opts.append(["NO THANKS", func():
		say(bt, "BARTENDER", "Just shout if you change your mind.")
		_release_later(bt)])
	say(bt, "BARTENDER", "Hey %s! What can I get you? All our drinks are alcohol-free." % hero_name(), opts)

func _buy_drink(dname: String, price: int, heal: int) -> void:
	var bt = club.bartender
	if not _spend(price):
		say(bt, "BARTENDER", "That's %d coins and you're a little short. Come back with more coins!" % price)
		_offer_coins()
		_release_later(bt)
		return
	say(bt, "BARTENDER", "One %s, coming right up! Enjoy." % dname.to_lower())
	_release_later(bt)
	_start_drinking(heal)

## Eat or drink at home / from a fridge or vending machine: the hero lifts a real plate or glass
## (assets/world/interiors/kit/plate_food.glb, juice_glass.glb) to the mouth twice and heals.
func consume(heal: int, prop := "juice_glass", _food := false) -> void:
	if glass != null and is_instance_valid(glass):
		glass.queue_free()
	glass = Node3D.new()
	get_tree().current_scene.add_child(glass)
	var piece := MeshInstance3D.new()   # simple cup (the city furniture kit was removed)
	var cup := CylinderMesh.new()
	cup.top_radius = 0.04
	cup.bottom_radius = 0.035
	cup.height = 0.11
	piece.mesh = cup
	glass.add_child(piece)
	drink_left = 4.5
	if player.has_method("heal"):
		player.heal(heal)

func _start_drinking(heal: int) -> void:
	if glass != null and is_instance_valid(glass):
		glass.queue_free()
	glass = Node3D.new()
	get_tree().current_scene.add_child(glass)
	var cup := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.045
	cm.bottom_radius = 0.035
	cm.height = 0.14
	cup.mesh = cm
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.3, 1.0, 0.55, 0.75)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.emission_enabled = true
	m.emission = Color(0.2, 0.9, 0.45)
	m.emission_energy_multiplier = 0.8
	cup.material_override = m
	glass.add_child(cup)
	drink_left = 4.5
	if player.has_method("heal"):
		player.heal(heal)

# ------------------------------------------------------------------- seats & poses
func pose_supported() -> bool:
	if pose == null or not is_instance_valid(pose):
		var visual := player.get_node_or_null("CharacterVisual")
		pose = BQPoseModifier.find_for(visual if visual != null else player)
		if pose != null:
			_hips_height = _measure_hips()
			_torso_height = _measure_torso()
	return pose != null

func _measure_hips() -> float:
	var sk := pose.get_skeleton()
	if sk == null:
		return 0.95
	var hips := -1
	for i in sk.get_bone_count():
		var n := sk.get_bone_name(i).to_lower()
		if n.contains("hips") or n.contains("pelvis"):
			hips = i
			break
	if hips < 0:
		hips = sk.get_bone_parent(int(pose._bones.get("thigh_l", 0)))
	var feet := INF
	for k in ["foot_l", "foot_r"]:
		if pose._bones.has(k):
			feet = minf(feet, (sk.global_transform * sk.get_bone_global_rest(pose._bones[k])).origin.y)
	var hy := (sk.global_transform * sk.get_bone_global_rest(maxi(hips, 0))).origin.y
	if feet == INF:
		feet = player.global_position.y - _player_feet_offset()
	return clampf(hy - feet + 0.06, 0.5, 1.4)

## Hips -> top of the head on the rest pose (the torso stays upright when the hero sits).
func _measure_torso() -> float:
	var sk := pose.get_skeleton()
	if sk == null:
		return 0.75
	var hips := -1
	var head := -1
	for i in sk.get_bone_count():
		var n := sk.get_bone_name(i).to_lower()
		if hips < 0 and (n.contains("hips") or n.contains("pelvis")):
			hips = i
		if head < 0 and n.contains("head") and not n.contains("end") and not n.contains("top"):
			head = i
	if hips < 0 or head < 0:
		return 0.75
	var hy := (sk.global_transform * sk.get_bone_global_rest(hips)).origin.y
	var top := (sk.global_transform * sk.get_bone_global_rest(head)).origin.y
	return clampf(top - hy + 0.2, 0.4, 1.3)

## How far a tall hero sinks into the seat so the head stays under the car roof.
func seat_sink(car: BQCityCar) -> float:
	if car == null:
		return 0.0
	var roof := car.global_position.y + car.height - 0.1
	var head := car.seat_point(car_role == "passenger").y + 0.62 + _torso_height
	return clampf(head - roof, 0.0, 0.55)

func _apply_pose(name: String, hide_if_unsupported: bool) -> void:
	if name.is_empty():
		if pose != null and is_instance_valid(pose):
			pose.pose = ""
		for c in _hidden:
			if is_instance_valid(c):
				(c as Node3D).visible = _hidden[c]
		_hidden.clear()
		return
	if pose_supported():
		pose.pose = name
		pose.amount = 1.0
	elif hide_if_unsupported and _hidden.is_empty():
		for c in player.get_children():
			if c is VisualInstance3D or (c is Node3D and c.name == "CharacterVisual"):
				_hidden[c] = (c as Node3D).visible
				(c as Node3D).visible = false

func sit(seat: Dictionary) -> void:
	if not pose_supported():
		return
	seated = seat
	seat["taken"] = true
	player.velocity = Vector3.ZERO
	player.set_physics_process(false)
	_apply_pose("sit", false)
	stand_btn.visible = bool(seat.get("bar", false))
	_place_on_seat()

func _place_on_seat() -> void:
	var p: Vector3 = seated["pos"]
	player.global_position = p + Vector3(0, _player_feet_offset() - _hips_height + 0.08, 0)
	player.rotation.y = float(seated["yaw"])
	var visual := player.get_node_or_null("CharacterVisual") as Node3D
	if visual != null:
		visual.global_rotation.y = float(seated["yaw"])

func stand_up() -> void:
	if seated.is_empty():
		return
	var p: Vector3 = seated["pos"]
	var yaw: float = seated["yaw"]
	var seat_h := float(seated.get("h", 0.78))   # bar stool 0.78, chair 0.47
	seated["taken"] = false
	seated = {}
	stand_btn.visible = false
	_apply_pose("", false)
	player.set_physics_process(true)
	player.global_position = Vector3(p.x, p.y - seat_h, p.z) + Vector3(sin(yaw), 0, cos(yaw)) * 0.9 + Vector3(0, _player_feet_offset() + 0.05, 0)

# =================================================================== frame
func _process(delta: float) -> void:
	if not enabled:
		return
	if in_car != null and not is_instance_valid(in_car):
		_lost_car()
	# who/what is near is checked about 20 times a second (it scans every car and person), by time not by
	# frame count, so slow phones refresh just as often as fast ones
	if in_car != null or Time.get_ticks_msec() - _ctx_ms >= 50:
		_refresh_context()
	prompt.text = ("E  •  " + _context) if not _context.is_empty() and not dialog.visible else ""
	if _line_timer > 0.0:
		_line_timer -= delta
		if _line_timer <= 0.0 and _options.is_empty():
			dialog.visible = false
	if in_car != null:
		_place_in_car()
		_place_guards()
		_drive_camera()
	elif in_heli != null:
		in_heli.update_camera()
	elif not seated.is_empty():
		_place_on_seat()
	_tick_meter(delta)
	_update_approach(delta)
	_update_drink(delta)
	# walked off far from a rented car: the owner takes it back
	if rented_car != null and in_car == null and _flat(player.global_position, rented_car.global_position) > 90.0:
		rented_car = null

func _update_drink(delta: float) -> void:
	if drink_left <= 0.0 or glass == null or not is_instance_valid(glass):
		return
	drink_left -= delta
	# two sips: the arm lifts the glass to the face and back down
	var t := 4.5 - drink_left
	var sip := clampf(sin(clampf((t - 0.3) / 1.8, 0.0, 1.0) * PI) * 1.2, 0.0, 1.0) if t < 2.2 else clampf(sin(clampf((t - 2.3) / 1.8, 0.0, 1.0) * PI) * 1.2, 0.0, 1.0)
	if pose_supported():
		pose.drink = sip
	var kit := player.get_node_or_null("EPKit")
	var hand := player.global_position + Vector3(0.25, 0.4, 0.3)
	if pose != null and is_instance_valid(pose) and pose._bones.has("hand_r"):
		var sk := pose.get_skeleton()
		hand = sk.global_transform * sk.get_bone_global_pose(pose._bones["hand_r"]).origin
	elif kit != null and kit.has_method("bone_position"):
		hand = kit.bone_position("hand.R")
	glass.global_position = hand + Vector3(0, 0.05, 0)
	if drink_left <= 0.0:
		glass.queue_free()
		glass = null
		if pose != null and is_instance_valid(pose):
			pose.drink = 0.0


# =================================================================== any street car + 4 seats + Ella's guards
func _city_life() -> Node:
	if not is_instance_valid(_life) and get_tree().current_scene != null:
		_life = get_tree().current_scene.find_child("CityLifeManager", true, false)
		if _life == null:   # Landly City v3 traffic (scripts/bq_city_traffic.gd)
			_life = get_tree().current_scene.find_child("CityTraffic", true, false)
	return _life

## Kind of a street-traffic car from its node name ("Car_07_ev_sedan" -> "ev_sedan"); "" = not enterable.
static func street_kind(n: Node) -> String:
	var nm := String(n.name)
	if not nm.begins_with("Car_") or nm.length() < 8:
		return ""
	var k := nm.substr(7)
	return "" if k in ["bus"] else k

## The street-traffic car right beside the hero (slow or stopped — traffic brakes for a hero next to it).
func nearest_street_car(p: Vector3) -> Dictionary:
	var life := _city_life()
	if life == null or not ("vehicle_pool" in life):
		return {}
	var best := {}
	var bd := INF
	for v in life.vehicle_pool:
		var n := v.get("node") as Node3D
		if not is_instance_valid(n) or not n.visible or float(v.get("speed", 0.0)) > 4.0 or street_kind(n) == "":
			continue
		if absf(n.global_position.y - p.y) > 3.0 or n.global_position.distance_squared_to(p) > 64.0:
			continue
		var lp := n.to_local(p)
		var half_l := float(v.get("length", 4.6)) * 0.5
		if absf(lp.z) > half_l + 0.4 or absf(lp.x) > 2.9:
			continue
		if absf(lp.x) < bd:
			bd = absf(lp.x)
			best = v
	return best

## A parked scenery car (group "bq_parked_props", meta car_kind - landly_batch3.parked) right beside the hero.
func nearest_parked_prop(p: Vector3) -> Node3D:
	var best: Node3D
	var bd := 3.0
	for n in get_tree().get_nodes_in_group("bq_parked_props"):
		var car := n as Node3D
		if car == null or not car.is_inside_tree() or not car.visible:
			continue
		if absf(car.global_position.y - p.y) > 3.0 or car.global_position.distance_squared_to(p) > 64.0:
			continue
		var lp := car.to_local(p)
		if absf(lp.z) > 2.7 or absf(lp.x) > 2.9:
			continue
		if absf(lp.x) < bd:
			bd = absf(lp.x)
			best = car
	return best

## Swaps a parked scenery car for a drivable BQCityCar on the same spot (same model); it stays where the hero leaves it.
func borrow_parked_prop(n: Node3D) -> BQCityCar:
	if not is_instance_valid(n):
		return null
	var kind := String(n.get_meta("car_kind", ""))
	var root := get_tree().current_scene.get_node_or_null("CityCars")
	var path := VEHICLE_DIR + kind + ".glb"
	if kind == "" or root == null or not ResourceLoader.exists(path):
		return null
	var packed := load(path) as PackedScene
	if packed == null:
		return null
	var car := BQCityCar.new()
	car.name = "parked_%s_%d" % [kind, cars.size()]
	root.add_child(car)
	car.setup(packed, kind.replace("_", " ").to_upper(), "street", 0)
	car.global_transform = Transform3D(Basis(Vector3.UP, n.global_rotation.y), n.global_position)
	if n.has_meta("army"):   # military-base army pickup keeps its olive paint (BQCityGlbCars._paint_army)
		car.name = "army_pickup_%d" % cars.size()
		car.display_name = "ARMY PICKUP"
	n.remove_from_group("bq_parked_props")
	n.queue_free()
	cars.append(car)
	return car

## Turns the street car into a drivable BQCityCar in the same spot (same model + paint) and takes it out of
## the traffic loop. The car stays parked where the hero leaves it.
func borrow_street_car(v: Dictionary) -> BQCityCar:
	var life := _city_life()
	var n := v.get("node") as Node3D
	if life == null or not is_instance_valid(n):
		return null
	var kind := street_kind(n)
	var path := VEHICLE_DIR + kind + ".glb"
	var packed: PackedScene = life.call("_scene", path) if life.has_method("_scene") else load(path)
	if packed == null:
		return null
	var paint: Material = null
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		for i in m.get_surface_override_material_count():
			if m.get_surface_override_material(i) != null:
				paint = m.get_surface_override_material(i)
				break
		if paint != null:
			break
	var root := get_tree().current_scene.get_node_or_null("CityCars")
	if root == null:
		return null
	var car := BQCityCar.new()
	car.name = "street_%s_%d" % [kind, cars.size()]
	root.add_child(car)
	car.setup(packed, kind.replace("_", " ").to_upper(), "street", 0)
	var yaw := n.global_rotation.y + (PI if n.has_meta("nose_minus_z") else 0.0)
	car.global_transform = Transform3D(Basis(Vector3.UP, yaw), Vector3(n.global_position.x, n.global_position.y, n.global_position.z))
	if paint != null:
		for mi in car.model.find_children("*", "MeshInstance3D", true, false):
			var m := mi as MeshInstance3D
			for i in m.mesh.get_surface_count():
				var sm := m.mesh.surface_get_material(i)
				if sm != null and sm.resource_name == "car_paint":
					m.set_surface_override_material(i, paint)
	(life.vehicle_pool as Array).erase(v)
	n.queue_free()
	cars.append(car)
	return car

## ELLA: she takes the front (driver's) seat; up to three bodyguards climb into the other seats, the rest
## ride in the escort convoy and step back out with her.
func _board_guards(car: BQCityCar) -> void:
	riding_guards.clear()
	var ent := player.get_node_or_null("EllaEntourage")
	if ent == null or not ent.has_method("active_guards"):
		return
	var seat_order := [1, 2, 3] if car_seat == 0 else [0, 2, 3]
	for g in ent.active_guards():
		var guard := g as Node3D
		if guard == null:
			continue
		guard.set("role", "ride")
		var free := -1
		for si in seat_order:
			if not car.seat_taken(si):
				free = si
				break
		if free < 0:
			guard.visible = false    # car is full: this guard rides in the escort car
			continue
		car.take_seat(free, guard)
		riding_guards.append(guard)
		guard.set_physics_process(false)
		for ch in guard.get_children():
			if ch is CollisionShape3D:
				(ch as CollisionShape3D).set_deferred("disabled", true)
		if guard.has_method("play"):
			guard.call("play", "sit")

func _place_guards() -> void:
	if riding_guards.is_empty() or in_car == null:
		return
	for g in riding_guards:
		if not is_instance_valid(g):
			continue   # a guard freed while riding (shot, mission reset): check before the cast
		var guard := g as Node3D
		var si := in_car.seat_of(guard)
		if si < 0:
			continue
		guard.global_transform = Transform3D(Basis(Vector3.UP, in_car.rotation.y), in_car.seat_point_i(si) + Vector3(0, 0.02, 0))

func _unboard_guards(car: BQCityCar) -> void:
	var ent := player.get_node_or_null("EllaEntourage")
	var all: Array = ent.get("guards") if ent != null and ent.get("guards") != null else riding_guards
	var k := 0
	for g in all:
		var guard := g as Node3D
		if not is_instance_valid(guard) or BQStr.of(guard.get("role")) != "ride":
			continue
		var si := car.seat_of(guard)
		car.leave_seat(guard)
		guard.global_position = car.door_point_i(si if si >= 0 else 1 + (k % 3)) + Vector3(0, 0.1, 0) + car.global_transform.basis.z * (-1.2 * float(k / 3))
		guard.visible = true
		guard.set("role", "follow")
		guard.set_physics_process(true)
		for ch in guard.get_children():
			if ch is CollisionShape3D:
				(ch as CollisionShape3D).set_deferred("disabled", false)
		k += 1
	riding_guards.clear()
