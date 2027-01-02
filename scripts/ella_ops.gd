extends Node
class_name BQEllaOps
## Ella's operations: convoy, helicopter, private jet / yacht trips, teammates and spoken-style commands.
##
## Lives under BQEllaEntourage (player/EllaEntourage/EllaOps) and is enabled while Ella is in the city.
## UI it adds (all touch-friendly):
##   * a big contextual button whose label changes with what Ella is next to: ENTER SUV / ENTER HELICOPTER /
##     BOARD JET / BOARD YACHT / EXIT CAR … (keyboard: E or the mobile ACTION button)
##   * COMMS: one-tap orders (call convoy, call helicopter, take me to HQ, evacuate, call/let in/block
##     teammates, trips) plus a text box that understands phrases like "call the helicopter",
##     "take me to the HQ", "let EP enter", "don't let Ziking into my car".
## What can be called depends on what is hired in Ella's STORE (BQGameState rentals, BQEllaCatalog).
signal command_handled(text: String, reply: String)

const CAR_SCRIPT := preload("res://scripts/ella_vehicle.gd")
const STORE_SCRIPT := preload("res://scripts/ella_store.gd")
const FLEET := "res://assets/cast/ella_fleet/"
const HELI_PATH := "res://assets/cast/vehicles/bq_helicopter.glb"
const ACCENT := Color(0.24, 1.0, 0.45)
const DESTINATIONS := {
	"hq": Vector3(0, 0, 42), "headquarters": Vector3(0, 0, 42), "base": Vector3(0, 0, 42),
	"spawn": Vector3(0, 0, -34), "gate": Vector3(0, 0, -34),
	"mission": Vector3(38, 0, 38), "training": Vector3(-38, 0, 38), "college": Vector3(-58, 0, -42),
	"defence": Vector3(55, 0, -48), "defense": Vector3(55, 0, -48), "villas": Vector3(-55, 0, 45), "villa": Vector3(-55, 0, 45),
}
const TEAMMATES := {"ep": "EP", "ziking": "ZIKING", "star": "STAR", "goodshina": "GOODSHINA"}
const ISLAND := Vector3(3000, 0, 0)
const AIRSTRIP := Vector3(-3000, 0, 0)
const CAR_NAMES := {"convoy_suv": "SUV", "armored_suv": "INTERCEPTOR", "executive_sedan": "SEDAN", "escort_van": "VAN",
	"tactical_pickup": "PICKUP", "emerald_coupe": "COUPE"}

var enabled := false
var player: CharacterBody3D
var entourage: Node
var ui: CanvasLayer
var store: CanvasLayer
var action_button: Button
var comms_button: Button
var comms_panel: Control
var command_box: LineEdit
var log_label: Label
var request_panel: Control
var request_label: Label

# convoy
var cars: Array = []
var ella_car: BQEllaVehicle
var convoy_state := "none"        # none | arriving | parked | riding
var pending_destination := ""
# helicopter
var heli: Node3D
var heli_item := {}
var heli_state := "none"          # none | inbound | landed | flying | leaving
var _heli_t := 0.0
var _heli_gun_cd := 0.0
# trips
var trip_area := ""               # "" | airstrip | island
var return_point := Vector3.ZERO
var jet: Node3D
var yacht: Node3D
var jet_stair: BQSwingDoor      # airstair door: folds down to board, up for take-off
var yacht_gangway: BQSwingDoor  # gangway: lowers onto the pier to board / go ashore
var _boarding := false          # a door is swinging -> ignore repeat taps
var _areas := {}
# teammates
var teammates := {}               # id -> Node3D
var allowed := {}                 # id -> true / false
var waiting_request := ""

func _ready() -> void:
	entourage = get_parent()
	player = entourage.get_parent() as CharacterBody3D
	ui = CanvasLayer.new()
	ui.name = "EllaOpsUI"
	ui.layer = 58
	add_child(ui)
	_build_ui()
	set_enabled(false)
	var state := _state()
	if state != null and state.has_signal("store_changed"):
		state.store_changed.connect(_on_store_changed)

func _state() -> Node:
	return get_node_or_null("/root/BQGameState")

func set_enabled(on: bool) -> void:
	enabled = on
	if ui != null:
		ui.visible = on
	if on and store == null:
		store = STORE_SCRIPT.new()
		store.name = "EllaStore"
		add_child(store)
	if store != null:
		store.visible = on
		if not on and store.has_method("close"):
			store.close()
	if not on:
		_clear_all()

func _clear_all() -> void:
	for c in cars:
		if is_instance_valid(c):
			c.queue_free()
	cars.clear()
	ella_car = null
	convoy_state = "none"
	if is_instance_valid(heli):
		heli.queue_free()
	heli_state = "none"
	for t in teammates.values():
		if is_instance_valid(t):
			t.queue_free()
	teammates.clear()
	if is_instance_valid(player) and player.get("in_vehicle") == true:
		_set_riding(false)

func say(who: String, line: String) -> void:
	var state := _state()
	if state != null:
		state.notification_requested.emit(who.to_upper(), line)
	if log_label != null:
		var lines := log_label.text.split("\n", false)
		lines.append("%s: %s" % [who, line])
		while lines.size() > 6:
			lines.remove_at(0)
		log_label.text = "\n".join(lines)

# ================================================================== UI
func _style(bg: Color, border: Color, radius := 10, width := 2) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(width)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = 10; sb.content_margin_right = 10
	sb.content_margin_top = 6; sb.content_margin_bottom = 6
	return sb

func _button(text: String, color := ACCENT) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_stylebox_override("normal", _style(Color(0.03, 0.09, 0.07, 0.92), color, 8))
	b.add_theme_stylebox_override("hover", _style(Color(0.05, 0.16, 0.1, 0.95), color, 8))
	b.add_theme_stylebox_override("pressed", _style(Color(0.08, 0.28, 0.15, 0.95), color, 8))
	b.add_theme_color_override("font_color", color)
	return b

func _build_ui() -> void:
	action_button = _button("ENTER CAR")
	action_button.name = "ContextAction"
	action_button.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	action_button.position = Vector2(-110, -235)
	action_button.size = Vector2(220, 58)
	action_button.add_theme_font_size_override("font_size", 20)
	action_button.visible = false
	action_button.pressed.connect(do_context_action)
	ui.add_child(action_button)

	comms_button = _button("COMMS")
	comms_button.name = "CommsButton"
	comms_button.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	comms_button.position = Vector2(-105, 338)
	comms_button.size = Vector2(88, 40)
	comms_button.pressed.connect(toggle_comms)
	ui.add_child(comms_button)

	comms_panel = PanelContainer.new()
	comms_panel.name = "CommsPanel"
	comms_panel.set_anchors_preset(Control.PRESET_CENTER_RIGHT)
	comms_panel.position = Vector2(-470, -250)
	comms_panel.custom_minimum_size = Vector2(450, 0)
	comms_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	comms_panel.add_theme_stylebox_override("panel", _style(Color(0.02, 0.05, 0.08, 0.95), ACCENT, 14))
	comms_panel.visible = false
	ui.add_child(comms_panel)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 6)
	comms_panel.add_child(col)
	var title := Label.new()
	title.text = "ELLA  //  COMMS"
	title.add_theme_font_size_override("font_size", 20)
	title.add_theme_color_override("font_color", ACCENT)
	col.add_child(title)
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 6)
	col.add_child(grid)
	var orders := [
		["CALL CONVOY", "call convoy"], ["CALL HELICOPTER", "call helicopter"], ["CALL GUARDS", "call bodyguards"],
		["TAKE ME TO HQ", "take me to the hq"], ["EVACUATE", "evacuate"], ["STAND DOWN", "stand down"],
		["CALL EP", "call ep"], ["LET EP IN", "let ep enter"], ["BLOCK EP", "stop ep from entering"],
		["CALL ZIKING", "call ziking"], ["LET ZIKING IN", "let ziking enter"], ["BLOCK ZIKING", "don't let ziking into my car"],
		["JET TRIP", "fly the jet to my island"], ["YACHT", "take me to my yacht"], ["RETURN TO CITY", "return to the city"],
	]
	for o in orders:
		var b := _button(o[0])
		b.custom_minimum_size = Vector2(140, 40)
		b.add_theme_font_size_override("font_size", 13)
		b.pressed.connect(execute_command.bind(String(o[1])))
		grid.add_child(b)
	var row := HBoxContainer.new()
	col.add_child(row)
	command_box = LineEdit.new()
	command_box.placeholder_text = "Type an order… e.g. Take me to the HQ"
	command_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	command_box.text_submitted.connect(func(t): _submit())
	row.add_child(command_box)
	var send := _button("SEND")
	send.pressed.connect(_submit)
	row.add_child(send)
	log_label = Label.new()
	log_label.add_theme_font_size_override("font_size", 13)
	log_label.add_theme_color_override("font_color", Color(0.75, 0.88, 0.9))
	log_label.autowrap_mode = TextServer.AUTOWRAP_WORD
	log_label.custom_minimum_size = Vector2(420, 90)
	col.add_child(log_label)
	var close := _button("CLOSE", Color(0.7, 0.8, 0.85))
	close.pressed.connect(toggle_comms)
	col.add_child(close)

	request_panel = PanelContainer.new()
	request_panel.name = "RideRequest"
	request_panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
	request_panel.position = Vector2(-210, 110)
	request_panel.custom_minimum_size = Vector2(420, 0)
	request_panel.add_theme_stylebox_override("panel", _style(Color(0.02, 0.05, 0.08, 0.95), Color(1.0, 0.85, 0.3), 12))
	request_panel.visible = false
	ui.add_child(request_panel)
	var rv := VBoxContainer.new()
	request_panel.add_child(rv)
	request_label = Label.new()
	request_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	request_label.add_theme_font_size_override("font_size", 16)
	rv.add_child(request_label)
	var rh := HBoxContainer.new()
	rh.alignment = BoxContainer.ALIGNMENT_CENTER
	rh.add_theme_constant_override("separation", 12)
	rv.add_child(rh)
	var let_in := _button("LET IN")
	let_in.name = "LetIn"
	let_in.custom_minimum_size = Vector2(150, 44)
	let_in.pressed.connect(func(): allow_teammate(waiting_request, true))
	rh.add_child(let_in)
	var block := _button("BLOCK", Color(1.0, 0.4, 0.35))
	block.name = "Block"
	block.custom_minimum_size = Vector2(150, 44)
	block.pressed.connect(func(): allow_teammate(waiting_request, false))
	rh.add_child(block)

func toggle_comms() -> void:
	comms_panel.visible = not comms_panel.visible

func _submit() -> void:
	var t := command_box.text.strip_edges()
	if t.is_empty():
		return
	command_box.text = ""
	execute_command(t)

func _unhandled_input(event: InputEvent) -> void:
	if not enabled:
		return
	if event.is_action_pressed("interact") or (event is InputEventKey and event.pressed and not event.echo and (event as InputEventKey).keycode == KEY_E):
		if action_button.visible:
			do_context_action()
			get_viewport().set_input_as_handled()

# ================================================================== commands
## Understands short spoken-style orders. Returns Ella's/the team's reply (also shown on screen).
func execute_command(text: String) -> String:
	var t := " " + text.to_lower().replace("'", "").replace(",", " ").replace(".", " ").replace("!", " ") + " "
	var reply := ""
	var who := _named_teammate(t)
	if _has(t, ["dont let", "do not let", "stop ", "block", "keep ", "deny"]) and who != "":
		reply = allow_teammate(who, false)
	elif _has(t, ["let ", "allow", "open the door for", "can enter", "can ride"]) and who != "":
		reply = allow_teammate(who, true)
	elif _has(t, ["call ", "bring ", "get "]) and who != "":
		reply = call_teammate(who)
	elif _has(t, ["helicopter", "heli", "chopper", "copter"]) and _has(t, ["call", "send", "get", "need", "bring"]):
		reply = call_helicopter()
	elif _has(t, ["fly me", "fly to"]) and heli_state == "landed":
		reply = board_helicopter(_destination(t))
	elif _has(t, ["jet", "plane", "island", "airstrip"]):
		reply = start_jet_trip()
	elif _has(t, ["yacht", "boat", "marina", "sea"]):
		reply = start_yacht_trip()
	elif _has(t, ["return", "go back", "back to the city", "back to city"]):
		reply = return_to_city()
	elif _has(t, ["take me", "drive me", "escort me", "go to", "head to", "drive to"]):
		reply = take_me_to(_destination(t))
	elif _has(t, ["convoy", "car", "van", "suv", "sedan", "ride", "driver", "motorcade", "coupe"]) and _has(t, ["call", "send", "get", "need", "bring"]):
		reply = call_convoy()
	elif _has(t, ["evacuate", "get me out", "protect me", "cover me", "move me"]):
		reply = order_evacuate()
	elif _has(t, ["stand down", "relax", "all clear"]):
		reply = order_stand_down()
	elif _has(t, ["bodyguard", "guards", "security", "detail"]):
		reply = call_guards()
	elif _has(t, ["get in", "enter", "board"]):
		reply = do_context_action() if action_button.visible else "Nothing to get into here."
	elif _has(t, ["get out", "exit", "leave the car"]):
		reply = exit_vehicle()
	elif _has(t, ["attack", "fight"]) and _has(t, ["rival", "other ella", "their guard", "bodyguard"]):
		reply = "Rival guards can only be fought in online matches, which don't have player-vs-player combat yet."
	else:
		reply = "Orders I understand: call convoy, call helicopter, take me to HQ, let EP enter, block Ziking, evacuate, jet trip, yacht."
	say("ELLA", "\"%s\"" % text)
	if not reply.is_empty():
		say("TEAM", reply)
	command_handled.emit(text, reply)
	return reply

func _has(t: String, words: Array) -> bool:
	for w in words:
		if t.contains(String(w)):
			return true
	return false

func _named_teammate(t: String) -> String:
	for id in TEAMMATES:
		if t.contains(" " + id + " ") or t.contains(" " + id + "s ") or (id == "ziking" and (t.contains(" z king ") or t.contains(" ziking "))):
			return id
	return ""

func _destination(t: String) -> String:
	for k in DESTINATIONS:
		if t.contains(" " + k):
			return k
	return "hq"

# ================================================================== store hooks
## Bought something: it's active straight away.
func _on_store_changed(item_id: String) -> void:
	if not enabled:
		return
	var item := BQEllaCatalog.get_item(item_id)
	var state := _state()
	if item.is_empty() or state == null or not state.is_item_active(item_id):
		return
	match String(item["kind"]):
		"car":
			call_convoy()
		"heli":
			call_helicopter(item_id)
		"weapon":
			var ab := player.get_node_or_null("AbilitySystem")
			if ab != null:
				var list: Array = ab.get_weapons()
				var idx := list.find(String(item["weapon"]))
				if idx >= 0:
					ab.select_weapon(idx)
			say("ELLA", "%s equipped." % item["name"])
		"jet":
			say("PILOT", "Jet fuelled at the airstrip. Say \"jet trip\" when ready.")
		"yacht":
			say("CAPTAIN", "The yacht is ready at your island marina.")

# ================================================================== convoy
func _convoy_lineup() -> Array:
	var state := _state()
	var out: Array = []
	if state == null:
		return out
	for it in state.active_rentals("car"):
		for c in it.get("cars", []):
			if out.size() < 6:
				out.append({"id": String(c), "item": it})
	return out

func call_convoy() -> String:
	if trip_area != "":
		return "Your cars are in the city."
	var line := _convoy_lineup()
	if line.is_empty():
		_open_store("convoy")
		return "No cars hired. Hire a convoy in the STORE."
	if convoy_state in ["arriving", "parked"] and cars.size() == line.size():
		_bring_convoy_to_ella()
		return "Convoy is repositioning to you."
	if convoy_state == "riding":
		return "You're already in the convoy."
	for c in cars:
		if is_instance_valid(c):
			c.queue_free()
	cars.clear()
	# Ella rides in the first "principal" car (sedan / SUV / coupe), escorts around it
	var ella_idx := 0
	for i in line.size():
		if String(line[i]["id"]) in ["executive_sedan", "convoy_suv", "emerald_coupe"]:
			ella_idx = i
			break
	var scene := get_tree().current_scene
	for i in line.size():
		var id := String(line[i]["id"])
		var packed := load(FLEET + id + ".glb") as PackedScene
		if packed == null:
			continue
		var v: BQEllaVehicle = CAR_SCRIPT.new()
		v.name = "EllaCar_%d" % i
		v.setup(id, packed, String(CAR_NAMES.get(id, "CAR")), float(line[i]["item"].get("speed", 1.0)) * _arrival_mult())
		v.item_id = String(line[i]["item"]["id"])
		v.ella_car = i == ella_idx
		scene.add_child(v)
		cars.append(v)
	ella_car = cars[clampi(ella_idx, 0, cars.size() - 1)]
	_bring_convoy_to_ella(true)
	return "Convoy of %d inbound. Driver: \"Two minutes out, ma'am.\"" % cars.size() if cars.size() > 1 else "Your %s is on its way." % ella_car.display_name.to_lower()

func _arrival_mult() -> float:
	var state := _state()
	return 1.5 if state != null and state.has_method("has_tech") and state.has_tech("satlink") else 1.0

func _bring_convoy_to_ella(spawn := false) -> void:
	var park := BQEllaRoads.snap(player.global_position)["point"] as Vector3
	var start := BQEllaRoads.point_along(park, 55.0)
	var dir := (park - start).normalized()
	convoy_state = "arriving"
	# Ella's car parks beside her; the others queue behind/in front along the road
	var order: Array = [ella_car]
	for c in cars:
		if c != ella_car:
			order.append(c)
	for i in order.size():
		var v: BQEllaVehicle = order[i]
		var slot := park - dir * (float(i) * 7.5)
		if spawn:
			v.global_position = start - dir * (float(i) * 8.0) + Vector3(0, player.global_position.y if player.global_position.y < 0.5 else 0.0, 0)
			v.look_at(v.global_position + dir, Vector3.UP, true)
		v.drive_path([slot])
		if v == ella_car and not v.arrived.is_connected(_on_ella_car_arrived):
			v.arrived.connect(_on_ella_car_arrived)

func _on_ella_car_arrived(_v: Node3D) -> void:
	if convoy_state != "arriving":
		return
	convoy_state = "parked"
	say("DRIVER", "Car's here, ma'am.")
	_door_duty(ella_car)

func _guards() -> Array:
	return entourage.active_guards() if entourage != null and entourage.has_method("active_guards") else []

## First guard walks to the car, opens Ella's door and waits beside it.
func _door_duty(car: BQEllaVehicle) -> void:
	var gs := _guards()
	if gs.is_empty():
		car.set_door(true)
		return
	var g: BQEllaGuard = gs[0]
	g.role = "door"
	g.order_point = car.door_point() + car.global_transform.basis.z * 1.1
	await get_tree().create_timer(0.1).timeout
	var t := 0.0
	while is_instance_valid(g) and g.global_position.distance_to(g.order_point) > 0.6 and t < 8.0:
		t += get_process_delta_time()
		await get_tree().process_frame
	if not is_instance_valid(g) or not is_instance_valid(car):
		return
	var look := car.door_point() - g.global_position
	g.rotation.y = atan2(look.x, look.z)
	g.act("open_door")
	await get_tree().create_timer(0.5).timeout
	if is_instance_valid(car):
		car.set_door(true)

func enter_car() -> String:
	if ella_car == null or not is_instance_valid(ella_car):
		return "No car here."
	ella_car.set_door(true)
	_set_riding(true, ella_car)
	convoy_state = "riding"
	ella_car.passengers.append("ella")
	# guards board the other cars (or squeeze into hers)
	var gs: Array = entourage.guards if entourage != null else []
	for g in gs:
		if is_instance_valid(g):
			(g as BQEllaGuard).role = "ride"
			(g as Node3D).visible = false
	# allowed teammates waiting nearby board the second car
	for id in teammates:
		if allowed.get(id, false) == true and is_instance_valid(teammates[id]):
			_teammate_board(id)
	var car_ref := ella_car
	get_tree().create_timer(0.6).timeout.connect(func(): if is_instance_valid(car_ref): car_ref.set_door(false))
	_formation_drive()
	if pending_destination != "":
		var d := pending_destination
		pending_destination = ""
		take_me_to(d)
		return "On our way to %s." % d.to_upper()
	return "Ella is in the %s. Drive, or say \"take me to the HQ\"." % ella_car.display_name.to_lower()

## Ella drives; everyone else follows in a chain.
func _formation_drive() -> void:
	ella_car.mode = "drive"
	var prev: Node3D = ella_car
	for c in cars:
		if c != ella_car and is_instance_valid(c):
			c.follow(prev, 8.5)
			prev = c

func take_me_to(dest: String) -> String:
	if not DESTINATIONS.has(dest):
		dest = "hq"
	if convoy_state != "riding":
		pending_destination = dest
		if convoy_state == "none":
			var r := call_convoy()
			return r + " Then on to %s." % dest.to_upper()
		return "Get in the car and we'll head to %s." % dest.to_upper()
	var route := BQEllaRoads.route(ella_car.global_position, DESTINATIONS[dest])
	# lead with the first car so the convoy rolls out in order
	var lead: BQEllaVehicle = cars[0]
	lead.drive_path(route)
	if not lead.arrived.is_connected(_on_convoy_arrived):
		lead.arrived.connect(_on_convoy_arrived)
	var prev: Node3D = lead
	for i in range(1, cars.size()):
		cars[i].follow(prev, 8.5)
		prev = cars[i]
	if lead != ella_car:
		ella_car.follow(_car_ahead_of(ella_car), 8.5)
	return "Driver: \"Copy. Heading to %s.\"" % dest.to_upper()

func _car_ahead_of(car: BQEllaVehicle) -> Node3D:
	var i := cars.find(car)
	return cars[i - 1] if i > 0 else null

func _on_convoy_arrived(_v: Node3D) -> void:
	if convoy_state != "riding":
		return
	for c in cars:
		c.park()
	say("DRIVER", "We've arrived, ma'am.")
	exit_vehicle()

func exit_vehicle() -> String:
	if convoy_state == "riding" and is_instance_valid(ella_car):
		for c in cars:
			if is_instance_valid(c):
				c.park()
		ella_car.set_door(true)
		var at := ella_car.door_point()
		_set_riding(false)
		player.global_position = at + Vector3.UP * 0.2
		convoy_state = "parked"
		ella_car.passengers.erase("ella")
		_guards_disembark(at)
		_teammates_disembark()
		var car_ref := ella_car
		get_tree().create_timer(0.8).timeout.connect(func(): if is_instance_valid(car_ref): car_ref.set_door(false))
		return "Ella steps out."
	return "You're not in a car."

func _guards_disembark(at: Vector3) -> void:
	var gs: Array = entourage.guards if entourage != null else []
	for i in gs.size():
		var g: BQEllaGuard = gs[i]
		if not is_instance_valid(g):
			continue
		g.role = "follow"
		g.visible = true
		var src: Node3D = cars[(i + 1) % cars.size()] if cars.size() > 1 else ella_car
		if is_instance_valid(src) and src is BQEllaVehicle:
			g.global_position = (src as BQEllaVehicle).door_point() + Vector3(randf_range(-0.5, 0.5), 0, randf_range(-0.5, 0.5))
		else:
			g.global_position = at

func _set_riding(on: bool, vehicle: Node3D = null) -> void:
	player.set("in_vehicle", on)
	player.velocity = Vector3.ZERO
	player.set_physics_process(not on)
	# hide Ella's visuals while aboard, then restore exactly what was visible (keeps the placeholder capsule hidden)
	if on and _hidden_visuals.is_empty():
		for c in player.get_children():
			if c is VisualInstance3D or (c is Node3D and c.name == "CharacterVisual"):
				_hidden_visuals[c] = (c as Node3D).visible
				(c as Node3D).visible = false
	elif not on:
		for c in _hidden_visuals:
			if is_instance_valid(c):
				(c as Node3D).visible = _hidden_visuals[c]
		_hidden_visuals.clear()
	_ride_target = vehicle if on else null

var _ride_target: Node3D
var _hidden_visuals := {}

func _process(delta: float) -> void:
	if not enabled or player == null:
		return
	if is_instance_valid(_ride_target):
		player.global_position = _ride_target.global_position + Vector3.UP * 0.6
		player.rotation.y = _ride_target.rotation.y
	_update_heli(delta)
	_update_teammates(delta)
	_update_context_button()

# ================================================================== contextual button
func _update_context_button() -> void:
	var label := ""
	if player.get("in_vehicle") == true:
		if convoy_state == "riding":
			label = "EXIT " + ella_car.display_name if is_instance_valid(ella_car) else ""
	elif heli_state == "landed" and is_instance_valid(heli) and _flat_dist(player.global_position, heli.global_position) < 7.5:
		label = "ENTER HELICOPTER"
	elif convoy_state == "parked" and is_instance_valid(ella_car) and _flat_dist(player.global_position, ella_car.door_point()) < 3.5:
		label = "ENTER " + ella_car.display_name
	elif trip_area == "airstrip" and is_instance_valid(jet) and _flat_dist(player.global_position, jet.global_position + Vector3(-1.6, 0, 5.6)) < 6.0:
		label = "BOARD JET"
	elif trip_area == "island" and is_instance_valid(yacht) and _flat_dist(player.global_position, _areas["pier_end"]) < 5.0:
		label = "BOARD YACHT"
	elif trip_area == "island" and is_instance_valid(yacht) and player.global_position.y > 1.5 and _flat_dist(player.global_position, yacht.global_position) < 16.0:
		label = "GO ASHORE"
	action_button.visible = label != ""
	if label != "":
		action_button.text = label

func do_context_action() -> String:
	var label := action_button.text
	if label.begins_with("EXIT"):
		return exit_vehicle()
	if label == "ENTER HELICOPTER":
		return board_helicopter("hq")
	if label.begins_with("ENTER"):
		return enter_car()
	if label == "BOARD JET" or label == "BOARD YACHT" or label == "GO ASHORE":
		return _board_with_door(label)
	return ""

## Doors first: the jet's airstair folds down / the yacht's gangway lowers, THEN the hero steps through and the
## door closes behind them (jet) or stays down while moored (yacht). Repeat taps during the swing are ignored.
func _board_with_door(label: String) -> String:
	if _boarding:
		return ""
	var door: BQSwingDoor = jet_stair if label == "BOARD JET" else yacht_gangway
	if door == null or not is_instance_valid(door) or door.is_open:
		return _board_now(label)
	_boarding = true
	door.swing(true).tween_callback(_board_now.bind(label))
	match label:
		"BOARD JET": return "Pilot: \"Stairs down, ma'am.\""
		"BOARD YACHT": return "Captain: \"Gangway down, ma'am.\""
	return "Gangway down."

func _board_now(label: String) -> String:
	_boarding = false
	match label:
		"BOARD JET":
			if is_instance_valid(jet_stair):
				jet_stair.swing(false, 0.8)   # airstair folds up while the jet starts to roll
			var r := _jet_takeoff()
			say("PILOT", r)
			return r
		"BOARD YACHT":
			player.global_position = _yacht_deck()
			return "Welcome aboard, ma'am."
		_:
			player.global_position = _areas["pier_end"] + Vector3(0, 0.3, -3.0)
			return "Back on the pier."

func _flat_dist(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x, a.z).distance_to(Vector2(b.x, b.z))

# ================================================================== helicopter
func call_helicopter(item_id := "") -> String:
	if trip_area != "":
		return "The helicopter flies in the city only."
	var state := _state()
	var list: Array = state.active_rentals("heli") if state != null else []
	if list.is_empty():
		_open_store("air")
		return "No helicopter hired. Hire one in the STORE."
	if heli_state in ["inbound", "landed"]:
		return "Helicopter already on station."
	heli_item = list[0]
	for it in list:
		if String(it["id"]) == item_id:
			heli_item = it
	var packed := load(HELI_PATH) as PackedScene
	if packed == null:
		return "Helicopter unavailable."
	if is_instance_valid(heli):
		heli.queue_free()
	heli = packed.instantiate() as Node3D
	heli.name = "EllaCalledHelicopter"
	get_tree().current_scene.add_child(heli)
	_tint_heli(heli, heli_item.get("tint", Color(0.03, 0.035, 0.04)))
	var sc := float(heli_item.get("scale", 1.0))
	heli.scale = Vector3.ONE * sc
	var pad := BQEllaRoads.snap(player.global_position)["point"] as Vector3
	if _flat_dist(pad, player.global_position) > 30.0:
		pad = player.global_position + player.global_transform.basis.x * 9.0
	pad.y = player.global_position.y
	var from := pad + Vector3(-90, 45, -60)
	heli.global_position = from
	heli.look_at(Vector3(pad.x, from.y, pad.z), Vector3.UP, true)
	heli_state = "inbound"
	var t := (from.distance_to(pad) / (28.0 * float(heli_item.get("speed", 1.0)) * _arrival_mult()))
	var tw := create_tween()
	tw.tween_property(heli, "global_position", pad + Vector3.UP * 12.0, t).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.tween_property(heli, "global_position", pad, 2.5).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_callback(func():
		heli_state = "landed"
		say("PILOT", "Down and waiting. Get in, ma'am!"))
	return "%s inbound. Pilot: \"ETA %d seconds.\"" % [heli_item["name"], int(t + 2.5)]

func _tint_heli(h: Node3D, tint: Color) -> void:
	for m in h.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		if mi.mesh == null:
			continue
		for s in mi.mesh.get_surface_count():
			var mat := mi.mesh.surface_get_material(s)
			if mat is StandardMaterial3D and String(mat.resource_name).begins_with("heli_body"):
				var dup := (mat as StandardMaterial3D).duplicate() as StandardMaterial3D
				dup.albedo_color = tint
				mi.set_surface_override_material(s, dup)

func board_helicopter(dest: String) -> String:
	if heli_state != "landed" or not is_instance_valid(heli):
		return "No helicopter on the ground."
	if convoy_state == "riding":
		exit_vehicle()
	_set_riding(true, heli)
	for g in (entourage.guards if entourage != null else []):
		if is_instance_valid(g):
			(g as BQEllaGuard).role = "ride"
			(g as Node3D).visible = false
	heli_state = "flying"
	var to: Vector3 = DESTINATIONS.get(dest, DESTINATIONS["hq"])
	var land := BQEllaRoads.snap(to)["point"] as Vector3
	var up := heli.global_position + Vector3.UP * 30.0
	var dir := land - heli.global_position
	dir.y = 0
	var tw := create_tween()
	tw.tween_property(heli, "global_position", up, 3.0).set_trans(Tween.TRANS_SINE)
	tw.tween_callback(func(): if dir.length() > 1.0: heli.look_at(heli.global_position + dir, Vector3.UP, true))
	tw.tween_property(heli, "global_position", land + Vector3.UP * 30.0, maxf(2.0, dir.length() / 32.0)).set_trans(Tween.TRANS_SINE)
	tw.tween_property(heli, "global_position", land, 3.0).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_callback(_heli_landed_at_destination)
	return "Lifting off. Pilot: \"Next stop %s.\"" % dest.to_upper()

func _heli_landed_at_destination() -> void:
	if not is_instance_valid(heli):
		return
	_set_riding(false)
	var at := heli.global_position + heli.global_transform.basis.x * 3.5
	player.global_position = at + Vector3.UP * 0.2
	_guards_disembark(at)
	say("PILOT", "Touchdown. Stay safe, ma'am.")
	heli_state = "leaving"
	var tw := create_tween()
	tw.tween_interval(3.0)
	tw.tween_property(heli, "global_position", heli.global_position + Vector3(60, 50, 80), 5.0).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	tw.tween_callback(func():
		if is_instance_valid(heli): heli.queue_free()
		heli_state = "none")

func _update_heli(delta: float) -> void:
	if not is_instance_valid(heli):
		return
	for n in [["MainRotor", 28.0], ["TailRotor", 40.0]]:
		var r := heli.get_node_or_null(String(n[0])) as Node3D
		if r != null:
			r.rotate_object_local(Vector3.UP, delta * float(n[1]))
	# Stealth Gunship covers Ella while it's around
	if heli_item.get("armed", false) and heli_state in ["inbound", "landed"] and entourage != null:
		_heli_gun_cd -= delta
		if _heli_gun_cd <= 0.0:
			var threats: Array = entourage.current_threats()
			if not threats.is_empty():
				_heli_gun_cd = 0.35
				var tgt: Node3D = threats[0]
				var ab := player.get_node_or_null("AbilitySystem")
				var from := heli.global_position + Vector3.DOWN * 0.6 + heli.global_transform.basis.z * 2.0
				if ab != null and ab.has_method("_spawn_tracer"):
					ab._spawn_tracer(from, tgt.global_position + Vector3.UP, Color(1.0, 0.6, 0.2))
				if tgt.has_method("take_damage"):
					tgt.take_damage(12)
				if is_instance_valid(tgt) and tgt.has_method("apply_suppression"):
					tgt.apply_suppression(3.0)

# ================================================================== guards orders
func call_guards() -> String:
	var state := _state()
	if state == null or int(state.get_bodyguard_count()) <= 0:
		_open_store("security")
		return "No guards on contract. Hire them in the STORE."
	for g in (entourage.guards if entourage != null else []):
		if is_instance_valid(g) and (g as BQEllaGuard).role != "ride":
			(g as BQEllaGuard).role = "follow"
	return "Guards: \"On you, ma'am.\""

func order_evacuate() -> String:
	if entourage == null or entourage.guards.is_empty():
		return "No guards to move you."
	entourage.evacuate(true)
	if convoy_state == "parked":
		return "Guards: \"Moving! To the car!\""
	return "Guards: \"Covering you — move, move!\""

func order_stand_down() -> String:
	if entourage != null:
		entourage.evacuate(false)
	return "Guards: \"Standing easy.\""

# ================================================================== teammates
func call_teammate(id: String) -> String:
	if trip_area != "":
		return "Teammates meet you in the city."
	if teammates.has(id) and is_instance_valid(teammates[id]):
		return "%s is already here." % TEAMMATES[id]
	# same model as the playable hero (the old *_coloured.glb copies were removed in the Jan 2027 phone pass:
	# they doubled the download and had no UAL clips, so teammates stood with folded arms)
	var path := "res://assets/characters/%s/%s.glb" % [id, id]
	var packed := load(path) as PackedScene if ResourceLoader.exists(path) else null
	var mate := Node3D.new()
	mate.name = "Teammate_" + id
	mate.add_to_group("bq_teammates")
	if packed != null:
		var model := packed.instantiate() as Node3D
		mate.add_child(model)
		var aps := model.find_children("*", "AnimationPlayer", true, false)
		if not aps.is_empty():
			mate.set_meta("anim", aps[0])
			for a in (aps[0] as AnimationPlayer).get_animation_list():
				if a.contains("idle") or a.contains("walk") or a.contains("run"):
					(aps[0] as AnimationPlayer).get_animation(a).loop_mode = Animation.LOOP_LINEAR
	mate.set_meta("state", "approach")
	mate.set_meta("id", id)
	get_tree().current_scene.add_child(mate)
	mate.global_position = player.global_position - player.global_transform.basis.z * 16.0 + player.global_transform.basis.x * 4.0
	teammates[id] = mate
	return "%s is coming to meet you." % TEAMMATES[id]

func allow_teammate(id: String, yes: bool) -> String:
	if id == "":
		return ""
	allowed[id] = yes
	if waiting_request == id:
		waiting_request = ""
		request_panel.visible = false
	var mate: Node3D = teammates.get(id)
	if not yes:
		if is_instance_valid(mate):
			_block_with_guard(mate)
			return "Ella: \"Don't get into my car, %s.\" Guards move to stop him." % TEAMMATES[id]
		return "Guards will keep %s out of Ella's car." % TEAMMATES[id]
	if is_instance_valid(mate):
		mate.set_meta("state", "to_car" if convoy_state in ["parked", "riding", "arriving"] else "follow")
		if convoy_state == "riding":
			_teammate_board(id)
	return "Ella: \"Let %s in.\" %s can ride with the convoy." % [TEAMMATES[id], TEAMMATES[id]]

func _block_with_guard(mate: Node3D) -> void:
	mate.set_meta("state", "blocked")
	var gs := _guards()
	if gs.is_empty():
		return
	# nearest free guard rushes in between the teammate and Ella's car / Ella
	var best: BQEllaGuard = null
	for g in gs:
		if (g as BQEllaGuard).role == "door":
			continue
		if best == null or (g as Node3D).global_position.distance_to(mate.global_position) < best.global_position.distance_to(mate.global_position):
			best = g
	if best == null:
		best = gs[0]
	var protect: Vector3 = ella_car.door_point() if is_instance_valid(ella_car) else player.global_position
	best.role = "block"
	best.order_node = mate
	best.order_point = protect
	_run_block(best, mate)

func _run_block(g: BQEllaGuard, mate: Node3D) -> void:
	var t := 0.0
	while is_instance_valid(g) and is_instance_valid(mate) and _flat_dist(g.global_position, mate.global_position) > 1.6 and t < 6.0:
		t += get_process_delta_time()
		await get_tree().process_frame
	if not is_instance_valid(g) or not is_instance_valid(mate):
		return
	g.act("stop")
	await get_tree().create_timer(0.9).timeout
	if not is_instance_valid(g) or not is_instance_valid(mate):
		return
	g.act("push")
	var back := (mate.global_position - g.global_position)
	back.y = 0
	var tw := mate.create_tween()
	tw.tween_property(mate, "global_position", mate.global_position + back.normalized() * 2.5, 0.5).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	await get_tree().create_timer(1.4).timeout
	if is_instance_valid(g):
		g.role = "follow"
		g.order_node = null

func _teammate_board(id: String) -> void:
	var mate: Node3D = teammates.get(id)
	if not is_instance_valid(mate):
		return
	var car: BQEllaVehicle = null
	for c in cars:
		if c != ella_car and is_instance_valid(c):
			car = c
			break
	if car == null:
		car = ella_car
	if car == null:
		return
	mate.set_meta("state", "riding")
	mate.set_meta("car", car)
	mate.visible = false
	car.passengers.append(id)
	say(TEAMMATES[id], "Thanks, Ella. I'm in the %s." % car.display_name.to_lower())

func _teammates_disembark() -> void:
	for id in teammates:
		var mate: Node3D = teammates[id]
		if is_instance_valid(mate) and String(mate.get_meta("state", "")) == "riding":
			var car = mate.get_meta("car") if mate.has_meta("car") else null
			mate.visible = true
			if car != null and is_instance_valid(car):
				mate.global_position = (car as BQEllaVehicle).door_point()
				(car as BQEllaVehicle).passengers.erase(id)
			mate.set_meta("state", "follow")

func _update_teammates(delta: float) -> void:
	for id in teammates.keys():
		var mate: Node3D = teammates[id]
		if not is_instance_valid(mate):
			teammates.erase(id)
			continue
		var st := String(mate.get_meta("state", "approach"))
		var goal := mate.global_position
		var run := false
		match st:
			"approach":
				# walks up to Ella (or her car) and asks to ride unless already allowed/blocked
				var target: Vector3 = ella_car.door_point() if is_instance_valid(ella_car) and convoy_state != "none" else player.global_position
				goal = target
				if _flat_dist(mate.global_position, target) < 4.5:
					if allowed.has(id):
						allow_teammate(id, allowed[id])
					elif waiting_request == "":
						waiting_request = id
						request_label.text = "%s wants to ride in Ella's convoy" % TEAMMATES[id]
						request_panel.visible = true
						mate.set_meta("state", "waiting")
			"to_car":
				if is_instance_valid(ella_car):
					var car: BQEllaVehicle = ella_car
					for c in cars:
						if c != ella_car:
							car = c
							break
					goal = car.door_point()
					run = true
					if _flat_dist(mate.global_position, goal) < 1.0 and convoy_state != "arriving":
						_teammate_board(id)
						continue
			"follow":
				goal = player.global_position - player.global_transform.basis.z * 3.0 + player.global_transform.basis.x * 2.5
			"blocked":
				goal = mate.global_position
			"waiting", "riding":
				goal = mate.global_position
		if st == "riding":
			continue
		var to := goal - mate.global_position
		to.y = 0
		var d := to.length()
		var ap: AnimationPlayer = mate.get_meta("anim") if mate.has_meta("anim") else null
		if d > 0.4:
			var sp := 5.5 if run or d > 8.0 else 2.2
			mate.global_position += to.normalized() * minf(sp * delta, d)
			mate.rotation.y = lerp_angle(mate.rotation.y, atan2(to.x, to.z), minf(1.0, delta * 8.0))
			_mate_clip(ap, "run" if sp > 3.0 else "walk")
		else:
			var face := player.global_position - mate.global_position
			if face.length() > 0.5:
				mate.rotation.y = lerp_angle(mate.rotation.y, atan2(face.x, face.z), minf(1.0, delta * 5.0))
			_mate_clip(ap, "idle")
		mate.global_position.y = player.global_position.y if player.get("in_vehicle") != true else mate.global_position.y

func _mate_clip(ap: AnimationPlayer, want: String) -> void:
	if ap == null:
		return
	for a in ap.get_animation_list():
		if String(a).to_lower().contains(want):
			if ap.current_animation != a:
				ap.play(a, 0.2)
			return

# ================================================================== trips (private jet / yacht)
func start_jet_trip() -> String:
	var state := _state()
	if state == null or not state.is_item_active("private_jet"):
		_open_store("air")
		return "No jet hired. Hire the Private Jet in the STORE."
	if trip_area != "":
		return "Already away from the city."
	_leave_city()
	_build_airstrip()
	_teleport(AIRSTRIP + Vector3(-12, 0.2, 12))
	trip_area = "airstrip"
	return "Pilot: \"Welcome to the airstrip, ma'am. Board when ready.\""

func _jet_takeoff() -> String:
	if not is_instance_valid(jet):
		return ""
	_set_riding(true, jet)
	_hide_guards(true)
	var tw := create_tween()
	tw.tween_property(jet, "global_position", jet.global_position + Vector3(0, 0, 120), 4.0).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(jet, "rotation:x", deg_to_rad(-12.0), 4.0)
	tw.tween_property(jet, "global_position", jet.global_position + Vector3(0, 90, 420), 5.0)
	tw.tween_callback(_jet_arrive_island)
	return "Wheels up. Next stop: your island."

func _jet_arrive_island() -> void:
	_set_riding(false)
	_build_island()
	var state := _state()
	trip_area = "island"
	_teleport(_areas["strip_end"])
	_hide_guards(false)
	say("PILOT", "Welcome to the island, ma'am." + (" Your yacht is at the pier." if state != null and state.is_item_active("superyacht") else ""))

func start_yacht_trip() -> String:
	var state := _state()
	if state == null or not state.is_item_active("superyacht"):
		_open_store("sea")
		return "No yacht hired. Hire the Superyacht in the STORE."
	if trip_area == "island":
		player.global_position = _yacht_deck()
		return "Captain: \"Welcome aboard.\""
	if trip_area == "":
		_leave_city()
	_build_island()
	trip_area = "island"
	_teleport(_yacht_deck())
	return "Captain: \"Welcome aboard, ma'am. The lagoon is warm today.\""

func return_to_city() -> String:
	if trip_area == "":
		return "You're already in the city."
	if player.get("in_vehicle") == true:
		_set_riding(false)
	trip_area = ""
	_teleport(return_point)
	_hide_guards(false)
	return "Back in Landly City."

func _leave_city() -> void:
	return_point = player.global_position
	if convoy_state == "riding":
		_set_riding(false)
		convoy_state = "parked"

func _teleport(to: Vector3) -> void:
	player.global_position = to
	player.velocity = Vector3.ZERO
	var gs: Array = entourage.guards if entourage != null else []
	for i in gs.size():
		var g: Node3D = gs[i]
		if is_instance_valid(g):
			g.global_position = to + Vector3((i % 2) * 2.0 - 1.0, 0, -1.5 - 0.8 * float(i / 2))

func _hide_guards(hide: bool) -> void:
	for g in (entourage.guards if entourage != null else []):
		if is_instance_valid(g):
			(g as BQEllaGuard).role = "ride" if hide else "follow"
			(g as Node3D).visible = not hide

func _static_box(parent: Node3D, pos: Vector3, size: Vector3, color: Color, visible := true) -> void:
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	body.add_child(cs)
	if visible:
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = size
		mi.mesh = bm
		var m := StandardMaterial3D.new()
		m.albedo_color = color
		m.roughness = 0.85
		mi.material_override = m
		body.add_child(mi)
	parent.add_child(body)
	body.position = pos

func _build_airstrip() -> void:
	if _areas.has("airstrip"):
		return
	var root := Node3D.new()
	root.name = "EllaAirstrip"
	get_tree().current_scene.add_child(root)
	root.global_position = AIRSTRIP
	_static_box(root, Vector3(0, -0.5, 100), Vector3(400, 1, 500), Color(0.32, 0.45, 0.25))       # grass
	_static_box(root, Vector3(0, -0.48, 120), Vector3(30, 1, 400), Color(0.12, 0.12, 0.13))      # runway
	for k in range(20):
		_static_box(root, Vector3(0, 0.03, -40 + k * 20.0), Vector3(0.8, 0.02, 8), Color(0.95, 0.95, 0.9), false)
		var dash := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = Vector3(0.8, 0.03, 8); dash.mesh = bm
		var dm := StandardMaterial3D.new(); dm.albedo_color = Color(0.95, 0.95, 0.9); dash.material_override = dm
		root.add_child(dash); dash.position = Vector3(0, 0.02, -40 + k * 20.0)
	_static_box(root, Vector3(26, 4, 0), Vector3(16, 8, 22), Color(0.85, 0.86, 0.88))            # hangar
	var packed := load(FLEET + "private_jet.glb") as PackedScene
	if packed != null:
		jet = packed.instantiate() as Node3D
		root.add_child(jet)
		jet.position = Vector3(0, 0, 0)
		jet_stair = BQSwingDoor.jet_airstair(Vector3(-1.15, 1.25, 5.6), 1.25)
		jet.add_child(jet_stair)
	_areas["airstrip"] = root

func _build_island() -> void:
	if _areas.has("island"):
		return
	var root := Node3D.new()
	root.name = "EllaIsland"
	get_tree().current_scene.add_child(root)
	root.global_position = ISLAND
	# lagoon floor (shallow: Ella can wade), sea surface, sand island, airstrip, pier
	_static_box(root, Vector3(0, -1.6, 0), Vector3(600, 1, 600), Color(0.75, 0.68, 0.48))          # sea bed (wading depth)
	var sea := MeshInstance3D.new()
	var pm := PlaneMesh.new(); pm.size = Vector2(1200, 1200)
	sea.mesh = pm
	var sm := StandardMaterial3D.new()
	sm.albedo_color = Color(0.05, 0.45, 0.6, 0.72)
	sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sm.roughness = 0.05
	sm.metallic = 0.3
	sea.material_override = sm
	root.add_child(sea)
	sea.position = Vector3(0, -0.15, 0)
	_static_box(root, Vector3(-40, -0.4, 0), Vector3(70, 1, 120), Color(0.93, 0.85, 0.62))         # sand island
	_static_box(root, Vector3(-40, 0.12, 0), Vector3(14, 0.06, 110), Color(0.15, 0.15, 0.16))      # island strip
	_static_box(root, Vector3(4, 0.4, 0), Vector3(24, 0.3, 3), Color(0.5, 0.33, 0.18))             # pier
	for k in range(6):
		var palm := MeshInstance3D.new(); var cm := CylinderMesh.new(); cm.top_radius = 0.15; cm.bottom_radius = 0.25; cm.height = 6
		palm.mesh = cm; var m := StandardMaterial3D.new(); m.albedo_color = Color(0.45, 0.32, 0.2); palm.material_override = m
		root.add_child(palm); palm.position = Vector3(-55 + k * 4.0, 3, 20 - k * 7.0)
		var crown := MeshInstance3D.new(); var sp := SphereMesh.new(); sp.radius = 1.8; sp.height = 1.2; crown.mesh = sp
		var cmat := StandardMaterial3D.new(); cmat.albedo_color = Color(0.15, 0.5, 0.2); crown.material_override = cmat
		root.add_child(crown); crown.position = palm.position + Vector3(0, 3.2, 0)
	_areas["pier_end"] = ISLAND + Vector3(15, 0.6, 0)
	_areas["strip_end"] = ISLAND + Vector3(-40, 0.3, -48)
	var packed := load(FLEET + "superyacht.glb") as PackedScene
	if packed != null:
		yacht = packed.instantiate() as Node3D
		root.add_child(yacht)
		yacht.position = Vector3(10, -0.4, 5.2)   # moored alongside the pier
		yacht.rotation.y = deg_to_rad(90)
		# walkable decks
		_static_box(yacht, Vector3(0, 2.25, -1.0), Vector3(5.2, 0.2, 22.0), Color.WHITE, false)
		_static_box(yacht, Vector3(0, 2.95, -1.5), Vector3(4.6, 1.2, 12.6), Color.WHITE, false)
		# yacht +X side faces the pier (rotated 90 deg): gangway from the deck edge down onto the planks
		yacht_gangway = BQSwingDoor.yacht_gangway(Vector3(2.9, 2.35, 5.0), 1.7, 1.75)
		yacht.add_child(yacht_gangway)
	_areas["island"] = root

## Standing spot on the yacht's bow deck (the "Deck" marker in superyacht.glb).
func _yacht_deck() -> Vector3:
	var m := yacht.find_child("Deck", true, false) as Node3D if is_instance_valid(yacht) else null
	if m != null:
		return m.global_position + Vector3.UP * 0.3
	return yacht.global_position + Vector3.UP * 2.8

func _open_store(cat: String) -> void:
	if store != null and store.has_method("open"):
		store.open(cat)
