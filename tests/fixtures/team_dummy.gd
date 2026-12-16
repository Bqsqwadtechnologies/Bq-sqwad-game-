extends Node3D
var hp := 100
func take_damage(a: int) -> void:
	hp -= a
