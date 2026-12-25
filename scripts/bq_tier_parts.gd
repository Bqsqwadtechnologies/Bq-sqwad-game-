extends Node
class_name BQTierParts
## TIER PARTS + HARDER TIERS (owner brief 24 Dec 2026): "make all the tiers harder ... some tiers should have
## part one, part two ... some two parts, some three, some four, up to six. As it's growing up, it's getting harder."
## - Every live tier match (50 -> 35) is split into PARTS. How many depends on the tier (table below, or the
##   "parts" key in that tier's block of data/live_config.json / the Live Server dashboard).
## - Each new part: a big "PART 2 OF 4" banner, and EVERY enemy (alive now and spawned later) gets tougher
##   (more life, more damage, sees further). Part bonus points go to your team when you survive into it.
## - HARD FLOOR: tier_health / tier_damage (and Tier 50/49's enemy_health / enemy_damage) can never be lower than
##   hard_health(t) / hard_damage(t), even if an old cached or remote config sends softer values.
## Runs on every phone from the match clock, so all phones in one arena switch parts at the same moment.

const DEFAULT_PARTS := {50: 2, 49: 2, 48: 3, 47: 2, 46: 3, 45: 4, 44: 3, 43: 2, 42: 4, 41: 3, 40: 4, 39: 5,
	38: 3, 37: 4, 36: 6, 35: 6}
const PART_NAMES := ["ARRIVAL", "ESCALATION", "NO RETREAT", "LAST STAND", "DEAD HOUR", "FINAL WAR"]
const HEALTH_STEP := 0.12     # +12 % enemy life per part
const DAMAGE_STEP := 0.10     # +10 % enemy damage per part
const SIGHT_STEP := 0.05
const TOUGH_KEYS := ["tier_health", "enemy_health", "tier_damage", "enemy_damage", "foe_sight"]

static var current := {}      # tier -> part index (0-based) of the match running now

static func hard_health(t: int) -> float:
	return 3.2 + 0.55 * float(clampi(50 - t, 0, 30))     # T50 3.2 ... T35 11.45

static func hard_damage(t: int) -> float:
	return 2.2 + 0.33 * float(clampi(50 - t, 0, 30))     # T50 2.2 ... T35 7.15

static func hard_sight(t: int) -> float:
	return 1.25 + 0.035 * float(clampi(50 - t, 0, 30))

static func part_count(t: int) -> int:
	var c: Node = null
	var ml := Engine.get_main_loop() as SceneTree
	if ml != null:
		c = ml.root.get_node_or_null("BQLiveConfig")
	var n := int(DEFAULT_PARTS.get(t, 1))
	if c != null and "data" in c:
		var b = c.data.get("tier%d" % t, {})
		if b is Dictionary and b.has("parts"):
			n = int(b["parts"])
	return clampi(n, 1, 6)

static func part_mult(t: int, key: String) -> float:
	var p := int(current.get(t, 0))
	if key.ends_with("health"):
		return 1.0 + HEALTH_STEP * p
	if key.ends_with("damage"):
		return 1.0 + DAMAGE_STEP * p
	if key == "foe_sight":
		return 1.0 + SIGHT_STEP * p
	return 1.0

## Used by BQLiveConfig.tier_value / tier49_value / tier50_value for the toughness keys.
static func harden(t: int, key: String, v):
	if not (key in TOUGH_KEYS) or not (v is float or v is int):
		return v
	var floor_v := hard_sight(t) if key == "foe_sight" else (hard_health(t) if key.ends_with("health") else hard_damage(t))
	return maxf(float(v), floor_v) * part_mult(t, key)

static func part_name(index: int, count: int) -> String:
	if index >= count - 1 and count > 1:
		return PART_NAMES[PART_NAMES.size() - 1]
	return PART_NAMES[clampi(index, 0, PART_NAMES.size() - 2)]

var tier := 50
var mission: Node
var count := 1
var part := 0
var match_seconds := 900.0
var _own_clock := 0.0
var banner: Label

func setup(t: int, m: Node) -> void:
	tier = t
	mission = m
	count = part_count(t)
	current[tier] = 0
	part = 0
	if m != null and "match_seconds" in m:
		match_seconds = float(m.get("match_seconds"))
	else:
		var c := get_node_or_null("/root/BQLiveConfig")
		match_seconds = float(c.tier_value(t, "match_minutes", 15)) * 60.0 if c != null else 900.0
	if count > 1:
		_say("TIER %d HAS %d PARTS — EVERY PART THE ENEMY GETS STRONGER." % [tier, count])
		_banner("PART 1 OF %d — %s" % [count, part_name(0, count)])

func _exit_tree() -> void:
	current.erase(tier)

func elapsed() -> float:
	if mission != null and is_instance_valid(mission) and mission.has_method("elapsed"):
		return float(mission.elapsed())
	return _own_clock

func part_at(seconds: float) -> int:
	if count <= 1:
		return 0
	return clampi(int(floor(seconds / (match_seconds / float(count)))), 0, count - 1)

func _process(delta: float) -> void:
	_own_clock += delta
	step()

func step() -> void:
	if mission != null and is_instance_valid(mission) and String(mission.get("state")) == "done":
		return
	var p := part_at(elapsed())
	if p > part:
		_advance(p)

func _advance(p: int) -> void:
	var old_h := 1.0 + HEALTH_STEP * part
	var old_d := 1.0 + DAMAGE_STEP * part
	part = p
	current[tier] = p
	var kh := (1.0 + HEALTH_STEP * p) / old_h
	var kd := (1.0 + DAMAGE_STEP * p) / old_d
	for e in get_tree().get_nodes_in_group("enemies"):
		if not is_instance_valid(e) or e.get("defeated_state") == true:
			continue
		if e.has_meta("tier_health"):
			e.set_meta("tier_health", float(e.get_meta("tier_health")) * kh)
			if not BQDamage.table()["life"].has(String(e.get("enemy_type"))) and "max_health" in e:
				e.set("max_health", int(round(int(e.get("max_health")) * kh)))
				e.set("health", int(round(int(e.get("health")) * kh)))
		if e.has_meta("tier_damage") and "damage" in e:
			e.set("damage", int(round(int(e.get("damage")) * kd)))
	if mission != null and is_instance_valid(mission) and mission.has_method("_add_points"):
		mission.call("_add_points", 50 * p)
	_banner("PART %d OF %d — %s" % [p + 1, count, part_name(p, count)])
	_say("PART %d OF %d! ENEMIES +%d%% LIFE, +%d%% DAMAGE. +%d POINTS FOR SURVIVING." % [p + 1, count,
		int(round(HEALTH_STEP * p * 100)), int(round(DAMAGE_STEP * p * 100)), 50 * p])

func _say(text: String) -> void:
	if mission != null and is_instance_valid(mission) and mission.has_method("_say"):
		mission.call("_say", text)

func _banner(text: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	if banner == null:
		var layer := CanvasLayer.new()
		layer.layer = 40
		add_child(layer)
		banner = Label.new()
		banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		banner.set_anchors_preset(Control.PRESET_CENTER_TOP)
		banner.position = Vector2(-360, 110)
		banner.custom_minimum_size = Vector2(720, 60)
		banner.add_theme_font_size_override("font_size", 40)
		banner.add_theme_color_override("font_color", Color(1.0, 0.82, 0.25))
		banner.add_theme_color_override("font_outline_color", Color(0, 0, 0))
		banner.add_theme_constant_override("outline_size", 10)
		layer.add_child(banner)
	banner.text = text
	banner.modulate.a = 1.0
	var tw := create_tween()
	tw.tween_interval(3.5)
	tw.tween_property(banner, "modulate:a", 0.0, 1.0)


## Shared safety for team start spots (real-city audit 24 Dec: Tier 47 team 1 and Tier 46 team 15 started past the
## city wall and fell off the map). Walks `at` towards `centre` until a ray finds flat ground (not a wall top),
## then 10 m further in.
static func on_land(space: PhysicsDirectSpaceState3D, at: Vector3, centre: Vector3, exclude: Array[RID] = []) -> Vector3:
	var goal := Vector3(centre.x, at.y, centre.z)
	var p := at
	for i in 40:
		var q := PhysicsRayQueryParameters3D.create(p + Vector3.UP * 40.0, p + Vector3.DOWN * 10.0)
		q.exclude = exclude
		var hit := space.intersect_ray(q)
		if not hit.is_empty() and absf(float(hit["position"].y)) < 2.0:
			if i == 0:
				return p
			# step 10 m further in, away from the edge, but only if that is ground level too (not a roof)
			var p2 := p.move_toward(goal, 10.0)
			var q2 := PhysicsRayQueryParameters3D.create(p2 + Vector3.UP * 40.0, p2 + Vector3.DOWN * 10.0)
			q2.exclude = exclude
			var hit2 := space.intersect_ray(q2)
			return p2 if not hit2.is_empty() and absf(float(hit2["position"].y)) < 2.0 else p
		p = p.move_toward(goal, 8.0)
	return goal
