extends Node
class_name BQLifeRules
## LIFE RULES (owner brief 19 Dec 2026): there is no "refill life" anywhere.
## - Each game the hero has ONE life (full health bar).
## - ONE extra life is hidden in the city, shown in THREE places around the start. Take it from any of the
##   three and the other two vanish. It only counts once per game.
## - Defeated with the extra life in hand: it is used up and the hero gets back up on the spot.
## - Defeated without it: GAME OVER. The game ends (career: mission failed; live: out of the match).
## Lives on the Player as "LifeRules" (added by scripts/player.gd). Server values come from BQLiveConfig.

signal extra_life_taken
signal extra_life_used
signal game_over

const SPOT_COUNT := 3
const SPOT_MIN := 22.0
const SPOT_MAX := 42.0
const GAME_OVER_SCREEN := preload("res://scripts/bq_game_over_screen.gd")

var player: Node3D
var extra_lives := 0
var extra_life_spawned := false
var is_game_over := false
var pickups: Array[Node3D] = []
var spot_count := SPOT_COUNT
var extra_life_amount := 1

func _hook_shots() -> void:
	if not is_instance_valid(player):
		return
	var ab := player.get_node_or_null("AbilitySystem")
	if ab != null and ab.has_signal("ability_used"):
		ab.ability_used.connect(func(_n) -> void: _record("shots", 1))
	var ar := player.get_node_or_null("HeroArsenal")
	if ar != null and ar.has_signal("weapon_used"):
		ar.weapon_used.connect(func(_id, _hits) -> void: _record("shots", 1))

func _ready() -> void:
	player = get_parent() as Node3D
	if player == null:
		return
	if player.has_signal("defeated"):
		player.defeated.connect(_on_defeated)
	var gs := get_node_or_null("/root/BQGameState")
	if gs != null and gs.has_method("start_session"):
		gs.start_session()
	var cfg := get_node_or_null("/root/BQLiveConfig")
	if cfg != null:
		spot_count = cfg.lives_value("extra_life_spots", SPOT_COUNT)
		extra_life_amount = cfg.lives_value("extra_lives", 1)
	# shots / attacks fired count for the player's stats
	_hook_shots.call_deferred()
	# wait for the city to load its floors before placing the life
	get_tree().create_timer(1.2).timeout.connect(spawn_extra_life)

## Places the single extra life at three spots around the hero's start.
func spawn_extra_life() -> void:
	if extra_life_spawned or not is_instance_valid(player) or not player.is_inside_tree():
		return
	extra_life_spawned = true
	var origin: Vector3 = player.global_position
	var base_angle := randf() * TAU
	for i in spot_count:
		var a := base_angle + TAU * float(i) / maxi(1, spot_count) + randf_range(-0.4, 0.4)
		var r := randf_range(SPOT_MIN, SPOT_MAX)
		var p := origin + Vector3(cos(a) * r, 0.0, sin(a) * r)
		p.y = _floor_y(p, origin.y)
		var pick := _make_pickup()
		pick.name = "ExtraLife%d" % (i + 1)
		var scene := player.get_parent() if player.get_parent() != null else player
		scene.add_child(pick)
		pick.global_position = p + Vector3(0, 1.1, 0)
		pickups.append(pick)
	_notify("EXTRA LIFE", "One extra life is hidden in 3 places nearby. Grab it — there is no refill.")

func _floor_y(p: Vector3, fallback: float) -> float:
	var world := player.get_world_3d()
	if world == null:
		return fallback
	var q := PhysicsRayQueryParameters3D.create(p + Vector3(0, 40, 0), p + Vector3(0, -20, 0))
	q.exclude = [player.get_rid()] if player is CollisionObject3D else []
	var hit := world.direct_space_state.intersect_ray(q)
	return float(hit.position.y) if not hit.is_empty() else fallback

func _make_pickup() -> Area3D:
	var area := Area3D.new()
	area.monitoring = true
	var col := CollisionShape3D.new()
	var sph := SphereShape3D.new()
	sph.radius = 1.3
	col.shape = sph
	area.add_child(col)
	var heart := MeshInstance3D.new()
	heart.name = "Heart"
	var m := SphereMesh.new()
	m.radius = 0.32
	m.height = 0.64
	heart.mesh = m
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(1.0, 0.12, 0.25)
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.1, 0.3)
	mat.emission_energy_multiplier = 3.0
	heart.material_override = mat
	area.add_child(heart)
	var glow := OmniLight3D.new()
	glow.light_color = Color(1.0, 0.25, 0.35)
	glow.omni_range = 4.0
	glow.light_energy = 1.6
	area.add_child(glow)
	var tag := Label3D.new()
	tag.text = "♥ EXTRA LIFE"
	tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	tag.font_size = 48
	tag.outline_size = 10
	tag.modulate = Color(1.0, 0.55, 0.6)
	tag.position = Vector3(0, 0.75, 0)
	tag.no_depth_test = true
	area.add_child(tag)
	area.body_entered.connect(func(b: Node) -> void:
		if b == player:
			take_extra_life())
	var tw := area.create_tween().set_loops()
	tw.tween_property(heart, "position:y", 0.25, 0.8).set_trans(Tween.TRANS_SINE)
	tw.tween_property(heart, "position:y", 0.0, 0.8).set_trans(Tween.TRANS_SINE)
	return area

## Taking the life from any of the three spots removes all three.
func take_extra_life() -> bool:
	if is_game_over or pickups.is_empty():
		return false
	for p in pickups:
		if is_instance_valid(p):
			p.queue_free()
	pickups.clear()
	extra_lives = extra_life_amount
	_record("extra_lives", 1)
	extra_life_taken.emit()
	_notify("EXTRA LIFE TAKEN", "If you go down once, you get back up. After that it's game over.")
	return true

func has_extra_life() -> bool:
	return extra_lives > 0

## Called by BQPlayer when health hits 0. Returns true when the hero gets back up (extra life used).
func _on_defeated() -> void:
	if is_game_over:
		return
	_record("deaths", 1)
	if extra_lives > 0:
		return   # BQPlayer._respawn_after_delay calls use_extra_life()
	is_game_over = true
	game_over.emit()
	get_tree().create_timer(1.6).timeout.connect(_show_game_over)

func use_extra_life() -> bool:
	if extra_lives <= 0:
		return false
	extra_lives -= 1
	extra_life_used.emit()
	_notify("EXTRA LIFE USED", "Back up! This was your last life.")
	return true

func _show_game_over() -> void:
	if not is_inside_tree() or get_tree().current_scene == null:
		return
	if get_tree().current_scene.get_node_or_null("GameOverScreen") != null:
		return
	var s: CanvasLayer = GAME_OVER_SCREEN.new()
	s.name = "GameOverScreen"
	s.live = _is_live()
	get_tree().current_scene.add_child(s)

func _is_live() -> bool:
	var o := get_node_or_null("/root/BQOnline")
	return o != null and bool(o.get("in_room"))

func _record(stat: String, amount: int) -> void:
	var gs := get_node_or_null("/root/BQGameState")
	if gs != null and gs.has_method("add_stat"):
		gs.add_stat(stat, amount, _is_live())

func _notify(t: String, m: String) -> void:
	var gs := get_node_or_null("/root/BQGameState")
	if gs != null:
		gs.notification_requested.emit(t, m)
