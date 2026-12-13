extends Node3D
class_name BQCityFlyover
## Moving camera: a short cinematic flight over Landly City the first time the player enters the
## city in a session. Gate → along the monorail → Café Row → over the Grand Arch & waterfront →
## Landly College → villas → down behind the hero. Tap / click / any key skips it.
## The normal follow camera (scripts/player.gd CameraRig) is untouched and takes over at the end.

signal finished

const DURATION := 24.0
static var shown_this_session := false

var cam: Camera3D
var curve := Curve3D.new()
var looks: Array[Vector3] = []
var player: Node3D
var t := 0.0
var running := false
var title: Label

## Waypoints: [camera position, look-at point]
const SHOTS := [
	[Vector3(0, 14, -150), Vector3(0, 10, -94)],
	[Vector3(0, 9, -112), Vector3(0, 9, -60)],
	[Vector3(-30, 16, -20), Vector3(-40, 9, 0)],
	[Vector3(20, 12, 4), Vector3(40, 3, 13)],
	[Vector3(-40, 40, -70), Vector3(-112, 15, -112)],
	[Vector3(-95, 30, -150), Vector3(-112, 8, -112)],
	[Vector3(-60, 22, -60), Vector3(-96, 6, -40)],
	[Vector3(-70, 28, 40), Vector3(-101, 0, 80)],
]

static func should_play() -> bool:
	if shown_this_session:
		return false
	if DisplayServer.get_name() == "headless":
		return false
	var args := OS.get_cmdline_args()
	return not ("--script" in args or "-s" in args)

func start(p_player: Node3D) -> void:
	name = "CityFlyover"
	player = p_player
	shown_this_session = true
	for sh in SHOTS:
		curve.add_point(sh[0])
		looks.append(sh[1])
	# end behind the hero, where the follow camera will be
	var pc := p_player.get_node_or_null("CameraRig/Camera3D") as Camera3D
	var end_pos := pc.global_position if pc != null else p_player.global_position + Vector3(0, 3, -6)
	curve.add_point(end_pos)
	looks.append(p_player.global_position + Vector3(0, 1.5, 0))
	# smooth handles (Catmull-Rom style)
	for i in curve.point_count:
		var prev := curve.get_point_position(maxi(i - 1, 0))
		var nxt := curve.get_point_position(mini(i + 1, curve.point_count - 1))
		var tan := (nxt - prev) * 0.25
		curve.set_point_in(i, -tan)
		curve.set_point_out(i, tan)
	cam = Camera3D.new()
	cam.fov = 62.0
	cam.far = 900.0
	add_child(cam)
	cam.global_position = curve.get_point_position(0)
	cam.look_at(looks[0], Vector3.UP)
	cam.make_current()
	var layer := CanvasLayer.new()
	layer.layer = 60
	add_child(layer)
	title = Label.new()
	title.text = "WELCOME HOME TO LANDLY CITY\\n(tap to skip)"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	title.position = Vector2(-300, -120)
	title.size = Vector2(600, 80)
	title.add_theme_font_size_override("font_size", 28)
	title.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	title.add_theme_constant_override("outline_size", 8)
	layer.add_child(title)
	running = true
	set_process(true)

func _process(delta: float) -> void:
	if not running:
		return
	t += delta
	var k := clampf(t / DURATION, 0.0, 1.0)
	var e := k * k * (3.0 - 2.0 * k) * 0.35 + k * 0.65        # gentle ease in/out
	var segs := float(curve.point_count - 1)
	var f := e * segs
	var i := mini(int(f), curve.point_count - 2)
	var local := f - float(i)
	cam.global_position = curve.sample(i, local)
	var look: Vector3 = (looks[i] as Vector3).lerp(looks[i + 1], smoothstep(0.0, 1.0, local))
	if cam.global_position.distance_to(look) > 0.1:
		cam.look_at(look, Vector3.UP)
	title.modulate.a = clampf(1.0 - absf(k - 0.15) * 6.0, 0.0, 1.0) if k < 0.4 else 0.0
	if k >= 1.0:
		finish()

func _unhandled_input(event: InputEvent) -> void:
	if running and ((event is InputEventScreenTouch and event.pressed) or (event is InputEventMouseButton and event.pressed) or (event is InputEventKey and event.pressed)):
		get_viewport().set_input_as_handled()
		finish()

func finish() -> void:
	if not running:
		return
	running = false
	var pc := player.get_node_or_null("CameraRig/Camera3D") as Camera3D if is_instance_valid(player) else null
	if pc != null:
		pc.make_current()
	finished.emit()
	queue_free()
