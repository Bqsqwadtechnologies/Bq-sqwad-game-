extends Node
class_name BQSniperScope
## SNIPER SCOPE for every hero. With the BQ Sniper (or any scoped gun) in hand, SCOPE (V / phone SCOPE button)
## pulls the camera to the hero's eye and zooms in; a scope ring with a crosshair covers the screen and
## FIRE shoots exactly where the crosshair sits. Turning the camera while scoped is slower for steady aim.

signal scope_changed(on: bool)

const ZOOM_FOV := 18.0
const NORMAL_FOV := 75.0

var scoped := false
var zoom := 0.0          # 0 = normal view, 1 = fully scoped
var overlay: CanvasLayer
var _ring: Control

@onready var player: CharacterBody3D = get_parent() as CharacterBody3D

func _ready() -> void:
	BQAbilitySystem._ensure_input("aim_scope", [KEY_V])
	overlay = CanvasLayer.new()
	overlay.name = "ScopeOverlay"
	overlay.layer = 30
	overlay.visible = false
	add_child(overlay)
	_ring = Control.new()
	_ring.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ring.draw.connect(_draw_scope)
	overlay.add_child(_ring)
	var abilities := _abilities()
	if abilities != null and abilities.has_signal("weapon_changed"):
		abilities.weapon_changed.connect(func(_w): if not can_scope(): set_scoped(false))

func _abilities() -> Node:
	return player.get_node_or_null("AbilitySystem") if player != null else null

## True when the weapon in hand has a scope.
func can_scope() -> bool:
	var a := _abilities()
	if a == null:
		return false
	var stats: Dictionary = a.weapon_stats(a.current_weapon())
	return bool(stats.get("scope", false))

func toggle() -> void:
	set_scoped(not scoped)

func set_scoped(on: bool) -> void:
	if on and not can_scope():
		return
	if on == scoped:
		return
	scoped = on
	var sfx := get_node_or_null("/root/BQSfx")
	if sfx != null and sfx.has_method("play_ui"):
		sfx.play_ui("click")
	scope_changed.emit(scoped)

## Camera ray of the crosshair: [origin, direction].
func aim_ray() -> Array:
	var cam := player.get_node_or_null("CameraRig/Camera3D") as Camera3D
	if cam == null:
		var f := player.global_transform.basis.z
		return [player.global_position + Vector3.UP * 1.5, f]
	return [cam.global_position, -cam.global_transform.basis.z]

## Turning speed while scoped (steady aim).
func look_multiplier() -> float:
	return lerpf(1.0, 0.3, zoom)

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("aim_scope"):
		toggle()

func _process(delta: float) -> void:
	zoom = move_toward(zoom, 1.0 if scoped else 0.0, delta * 5.0)
	var cam := player.get_node_or_null("CameraRig/Camera3D") as Camera3D
	if cam != null:
		cam.fov = lerpf(NORMAL_FOV, ZOOM_FOV, zoom)
	overlay.visible = zoom > 0.6
	if overlay.visible:
		_ring.queue_redraw()
	# hide the hero's own body when the camera sits at their eye
	var pres := player.get_node_or_null("CharacterPresentation")
	if pres != null and pres.get("imported_model") != null and is_instance_valid(pres.imported_model):
		(pres.imported_model as Node3D).visible = zoom < 0.85

func _draw_scope() -> void:
	var s := _ring.size
	var c := s * 0.5
	var r := minf(s.x, s.y) * 0.42
	# black outside the lens
	var pts := PackedVector2Array()
	for i in 65:
		var a := TAU * i / 64.0
		pts.append(c + Vector2(cos(a), sin(a)) * r)
	_ring.draw_rect(Rect2(0, 0, c.x - r, s.y), Color.BLACK)
	_ring.draw_rect(Rect2(c.x + r, 0, s.x - c.x - r, s.y), Color.BLACK)
	for i in 64:
		var a0 := TAU * i / 64.0
		var a1 := TAU * (i + 1) / 64.0
		var p0 := c + Vector2(cos(a0), sin(a0)) * r
		var p1 := c + Vector2(cos(a1), sin(a1)) * r
		var e0 := Vector2(p0.x, 0.0 if p0.y < c.y else s.y)
		var e1 := Vector2(p1.x, 0.0 if p1.y < c.y else s.y)
		_ring.draw_colored_polygon(PackedVector2Array([p0, p1, e1, e0]), Color.BLACK)
	_ring.draw_polyline(pts, Color(0.05, 0.05, 0.05), 10.0, true)
	# crosshair with range marks
	var line := Color(0.05, 0.05, 0.05, 0.95)
	_ring.draw_line(c - Vector2(r, 0), c - Vector2(14, 0), line, 2.0)
	_ring.draw_line(c + Vector2(14, 0), c + Vector2(r, 0), line, 2.0)
	_ring.draw_line(c - Vector2(0, r), c - Vector2(0, 14), line, 2.0)
	_ring.draw_line(c + Vector2(0, 14), c + Vector2(0, r), line, 2.0)
	for i in range(1, 5):
		var y := c.y + i * r * 0.12
		_ring.draw_line(Vector2(c.x - 10 + i, y), Vector2(c.x + 10 - i, y), line, 2.0)
	_ring.draw_circle(c, 3.0, Color(1.0, 0.15, 0.15))
	var lens := Color(0.4, 0.7, 1.0, 0.06)
	_ring.draw_circle(c, r, lens)
