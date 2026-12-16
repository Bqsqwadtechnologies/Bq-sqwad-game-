extends Node3D
## Ella's Holo Decoy: a glowing hologram that enemies target for a few seconds (STORE tech "holo_decoy").
var life := 6.0
func _ready() -> void:
	add_to_group("player")   # enemies accept it as a target; the real hero stays first in the group
	# A hologram of Ella herself (her real model in see-through green light), not a capsule.
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(0.2, 1.0, 0.55, 0.45)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var path := String(BQCharacterPresentation.MODEL_PATHS.get("ella", ""))
	var packed := load(path) as PackedScene if ResourceLoader.exists(path) else null
	if packed != null:
		var body := packed.instantiate() as Node3D
		add_child(body)
		for mi in body.find_children("*", "MeshInstance3D", true, false):
			(mi as MeshInstance3D).material_override = mat
			(mi as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var aps := body.find_children("*", "AnimationPlayer", true, false)
		if not aps.is_empty():
			var ap := aps[0] as AnimationPlayer
			for n in ["idle", "Idle"]:
				if ap.has_animation(n):
					ap.get_animation(n).loop_mode = Animation.LOOP_LINEAR
					ap.play(n)
					break
func take_damage(_amount: int) -> void:
	pass
func _process(delta: float) -> void:
	life -= delta
	if life <= 0.0:
		queue_free()
