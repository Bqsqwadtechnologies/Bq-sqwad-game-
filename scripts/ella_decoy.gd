extends Node3D
## Ella's Holo Decoy: a glowing hologram that enemies target for a few seconds (STORE tech "holo_decoy").
var life := 6.0
func _ready() -> void:
	add_to_group("player")   # enemies accept it as a target; the real hero stays first in the group
	var m := MeshInstance3D.new()
	var cap := CapsuleMesh.new(); cap.radius = 0.32; cap.height = 1.65
	m.mesh = cap
	m.position.y = 0.85
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(0.2, 1.0, 0.55, 0.45)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.material_override = mat
	add_child(m)
func take_damage(_amount: int) -> void:
	pass
func _process(delta: float) -> void:
	life -= delta
	rotate_y(delta * 2.0)
	if life <= 0.0:
		queue_free()
