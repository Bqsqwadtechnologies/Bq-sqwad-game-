extends SceneTree
## Bakes assets/world/landly_city/models/parked_cars_kept.res = ParkedCars mesh minus the 18 cars (Godot only).
##   godot --headless --path . -s tools/city_cars/bake_trimmed.gd   (delete the .res first to re-bake)
func _initialize() -> void:
	var model := (load("res://assets/world/landly_city/models/landly_city.glb") as PackedScene).instantiate()
	var holder := Node3D.new()
	get_root().add_child(holder)
	holder.add_child(model)
	var r := BQCityGlbCars.apply(model, holder)
	var pc := model.find_child("ParkedCars", true, false) as MeshInstance3D
	print("cut ", r, " -> ", ResourceSaver.save(pc.mesh, BQCityGlbCars.TRIMMED))
	quit()
