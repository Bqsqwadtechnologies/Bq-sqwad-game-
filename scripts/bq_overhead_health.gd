extends Node
## BQOverheadHealth — every fighter (heroes, teammates, bodyguards, enemies, bosses) shows a life bar above
## their head that drops as they are hit (with a short light "ghost" trail so you can see each hit).
## Cheap on phones: one shared shader, one quad per fighter, bars further than FAR_M are hidden.

const SHADER := preload("res://shaders/overhead_health.gdshader")
const GROUPS := {"player": Color(0.25, 0.92, 0.4), "bq_teammates": Color(0.25, 0.65, 1.0),
	"bodyguards": Color(0.25, 0.65, 1.0), "enemies": Color(0.95, 0.2, 0.2), "boss": Color(1.0, 0.45, 0.1)}
const FAR_M := 45.0
const SCAN_S := 0.5
const BAR_NAME := "BQLifeBar"

var enabled := true
var _mat: ShaderMaterial
var _mesh: QuadMesh
var _bars: Dictionary = {}   # instance id -> {node, bar, max, ghost, shown_fill}
var _scan_t := 0.0

func _ready() -> void:
	_mat = ShaderMaterial.new()
	_mat.shader = SHADER
	_mesh = QuadMesh.new()
	_mesh.size = Vector2(0.9, 0.11)
	process_mode = Node.PROCESS_MODE_PAUSABLE

func _process(delta: float) -> void:
	if not enabled:
		return
	_scan_t -= delta
	if _scan_t <= 0.0:
		_scan_t = SCAN_S
		_scan()
	var cam := get_viewport().get_camera_3d() if get_viewport() != null else null
	for id in _bars.keys():
		var e: Dictionary = _bars[id]
		var n = e["node"]
		if not is_instance_valid(n) or not (n as Node).is_inside_tree():
			_bars.erase(id)
			continue
		var bar: MeshInstance3D = e["bar"]
		if not is_instance_valid(bar):
			_bars.erase(id)
			continue
		var hp := health_of(n)
		var mx := maxf(float(e["max"]), hp)
		e["max"] = mx
		var f := clampf(hp / maxf(1.0, mx), 0.0, 1.0)
		var far := cam != null and cam.global_position.distance_to((n as Node3D).global_position) > FAR_M
		bar.visible = hp > 0.0 and not far and not _hidden(n)
		if not bar.visible:
			continue
		var g := float(e["ghost"])
		g = f if f > g else move_toward(g, f, delta * 0.6)
		e["ghost"] = g
		if absf(float(e["shown_fill"]) - f) > 0.001 or g > f:
			bar.set_instance_shader_parameter("fill", f)
			bar.set_instance_shader_parameter("ghost", g)
			e["shown_fill"] = f
			if e.get("is_player", false):
				bar.set_instance_shader_parameter("bar_color", _player_color(f))

func _scan() -> void:
	var tree := get_tree()
	for grp in GROUPS:
		for n in tree.get_nodes_in_group(grp):
			if not (n is Node3D) or _bars.has(n.get_instance_id()):
				continue
			if not ("health" in n) or n.has_meta("bq_no_life_bar"):
				continue
			_attach(n as Node3D, GROUPS[grp], grp)

func _attach(n: Node3D, color: Color, grp: String) -> void:
	var bar := MeshInstance3D.new()
	bar.name = BAR_NAME
	bar.mesh = _mesh
	bar.material_override = _mat
	bar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	bar.position = Vector3.UP * _bar_height(n, grp)
	if grp == "boss":
		bar.scale = Vector3(2.2, 1.6, 1.0)
	n.add_child(bar)
	bar.set_instance_shader_parameter("bar_color", color)
	var hp := health_of(n)
	var mx := hp
	if "max_health" in n:
		mx = maxf(hp, float(n.get("max_health")))
	_bars[n.get_instance_id()] = {"node": n, "bar": bar, "max": mx, "ghost": 1.0, "shown_fill": -1.0,
		"is_player": grp == "player"}

func _bar_height(n: Node3D, grp: String) -> float:
	if n.has_meta("life_bar_height"):
		return float(n.get_meta("life_bar_height"))
	var st := n.get_node_or_null("Status") as Node3D
	if st != null:
		return st.position.y + 0.3
	return 4.2 if grp == "boss" else 2.15

func _hidden(n: Node) -> bool:
	if "in_vehicle" in n and n.get("in_vehicle"):
		return true
	return not (n as Node3D).is_visible_in_tree()

func _player_color(f: float) -> Color:
	if f > 0.5:
		return Color(0.25, 0.92, 0.4)
	if f > 0.25:
		return Color(1.0, 0.78, 0.15)
	return Color(0.95, 0.2, 0.2)

static func health_of(n: Object) -> float:
	var v = n.get("health")
	if typeof(v) in [TYPE_INT, TYPE_FLOAT]:
		return float(v)
	return 0.0

## For tests / UI: the life bar above a fighter, or null.
func bar_for(n: Node) -> MeshInstance3D:
	if n == null or not _bars.has(n.get_instance_id()):
		return null
	return _bars[n.get_instance_id()]["bar"]

func fill_for(n: Node) -> float:
	if n == null or not _bars.has(n.get_instance_id()):
		return -1.0
	var e: Dictionary = _bars[n.get_instance_id()]
	return clampf(health_of(n) / maxf(1.0, float(e["max"])), 0.0, 1.0)

func refresh_now() -> void:
	_scan()
