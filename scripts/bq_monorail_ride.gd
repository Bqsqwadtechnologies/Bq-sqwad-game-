extends Node
class_name BQMonorailRide
## RIDE THE SKY-TRAIN (owner brief 23 Dec): the monorail stations LANDLY CENTRAL and DOWNTOWN show the
## tap-to-board button (train picture, TAKE THE TRAIN) from the street. Tap -> the hero walks to the station
## lift tower, rides up to the platform and waits; when the train stops he steps in and rides along.
## When the train stops at a station the top pill says GET OFF — tap to step out and take the lift down to the
## street. LEAVE STATION while waiting goes back down. Train timing is BQPhotoDistricts' shared clock.

var interact: Node
var player: CharacterBody3D
var districts: Node
var state := ""            # "" | waiting | riding
var station_x := 0.0
var side := 1.0
var offset := Vector3.ZERO # hero position inside the train
var pill: Control

func setup(p_interact: Node) -> void:
	interact = p_interact
	player = interact.get("player")
	add_to_group("bq_boardables")
	add_to_group("bq_boat_rides")      # the board button hides while we ride (is_riding)
	var layer := CanvasLayer.new()
	layer.layer = 42
	add_child(layer)
	pill = BQBoardButton.BoardPill.new()
	pill.name = "TrainButton"
	pill.visible = false
	pill.tapped.connect(_pill_tap)
	layer.add_child(pill)

func _districts() -> Node:
	if districts == null or not is_instance_valid(districts):
		var sc := get_tree().current_scene
		districts = sc.find_child("LandlyPhotoDistricts", true, false) if sc != null else null
	return districts

func is_riding() -> bool:
	return state != ""

static func base_point(sx: float, sd: float) -> Vector3:
	return Vector3(sx + 14.0, 0.1, sd * 11.9)

func board_candidates(p: Vector3, rng: float) -> Array:
	var out: Array = []
	var d := _districts()
	if d == null or d.get("train") == null or is_riding():
		return out
	for sx in BQPhotoDistricts.STATIONS:
		for sd in [-1.0, 1.0]:
			var bp := base_point(float(sx), sd)
			if Vector2(bp.x - p.x, bp.z - p.z).length() < rng and p.y < 4.0:
				out.append({"kind": "train", "label": "TAKE THE TRAIN", "node": self, "pos": bp, "act": "custom", "provider": self, "sx": float(sx), "side": sd})
	return out

func board_point(c: Dictionary) -> Vector3:
	return c["pos"]

func board(c: Dictionary, _player: Node, _interact: Node) -> void:
	station_x = float(c.get("sx", BQPhotoDistricts.STATIONS[0]))
	side = float(c.get("side", 1.0))
	player.velocity = Vector3.ZERO
	player.global_position = Vector3(station_x + 8.0, BQPhotoDistricts.RAIL_Y + 0.8, side * 2.6)   # lift up to the platform
	state = "waiting"

func _train_x() -> float:
	return BQPhotoDistricts.train_x_at(BQPhotoDistricts.shared_time())

## The train is standing at this station x (dwell).
static func stopped_at(train_x: float, sx: float) -> bool:
	return absf(train_x - sx) < 0.3

func _process(_delta: float) -> void:
	if state == "":
		pill.visible = false
		return
	var d := _districts()
	if d == null or d.get("train") == null or bool(player.get("defeated_state")):
		leave()
		return
	var train := d.get("train") as Node3D
	var tx := _train_x()
	if state == "waiting":
		pill.visible = true
		pill.set_info("train", "LEAVE STATION", absf(tx - station_x))
		if stopped_at(tx, station_x):
			state = "riding"
			offset = Vector3(-12.4, 0.75, 0.0)   # middle car
			player.set("in_vehicle", true)
			player.set_physics_process(false)
	elif state == "riding":
		player.global_position = train.global_position + offset
		var at := ""
		for sx in BQPhotoDistricts.STATIONS:
			if stopped_at(tx, float(sx)):
				at = str(sx)
		pill.visible = true
		if at != "":
			station_x = float(at)
			pill.set_info("train", "GET OFF HERE", 0.0)
		else:
			pill.set_info("train", "RIDING THE SKY-TRAIN", 0.0)

func _pill_tap() -> void:
	if state == "waiting":
		leave()
	elif state == "riding":
		var tx := _train_x()
		for sx in BQPhotoDistricts.STATIONS:
			if stopped_at(tx, float(sx)):
				station_x = float(sx)
				leave()
				return

## Off the train / out of the station: down the lift to the street.
func leave() -> void:
	state = ""
	player.set("in_vehicle", false)
	player.set_physics_process(true)
	player.velocity = Vector3.ZERO
	player.global_position = base_point(station_x, side) + Vector3(0, 0.6, side * 1.2)
	pill.visible = false
