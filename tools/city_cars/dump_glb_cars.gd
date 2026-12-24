extends SceneTree
## Finds every car inside the baked ParkedCars mesh of landly_city.glb (world space) and writes
## data/city_glb_parked_cars.json: [{p:[x,y,z], yaw, len, wid, h, kind}]. Godot only (no Blender).
##   godot --headless --path . -s tools/city_cars/dump_glb_cars.gd
func _initialize() -> void:
	var packed := load("res://assets/world/landly_city/models/landly_city.glb") as PackedScene
	var root := packed.instantiate() as Node3D
	get_root().add_child(root)
	var pc := root.find_child("ParkedCars", true, false) as MeshInstance3D
	print("ParkedCars surfaces ", pc.mesh.get_surface_count())
	var pts: Array = []
	var cell := 0.5
	var grid := {}
	var xf := Transform3D.IDENTITY
	var nd: Node = pc
	while nd != null and nd is Node3D:
		xf = (nd as Node3D).transform * xf
		nd = nd.get_parent()
	for s in pc.mesh.get_surface_count():
		var arr := pc.mesh.surface_get_arrays(s)
		var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		for i in range(0, v.size(), 3):
			var w := xf * v[i]
			var k := Vector2i(floori(w.x / cell), floori(w.z / cell))
			if not grid.has(k): grid[k] = [w.y, w.y, w.x, w.z, 1]
			else:
				var g = grid[k]; g[0] = minf(g[0], w.y); g[1] = maxf(g[1], w.y); g[4] += 1
	# connected components of occupied cells (8-neighbour)
	var seen := {}
	var cars: Array = []
	for k in grid.keys():
		if seen.has(k): continue
		var stack := [k]; seen[k] = true
		var cells: Array = []
		while not stack.is_empty():
			var c: Vector2i = stack.pop_back()
			cells.append(c)
			for dx in [-1, 0, 1]:
				for dz in [-1, 0, 1]:
					var n := Vector2i(c.x + dx, c.y + dz)
					if grid.has(n) and not seen.has(n):
						seen[n] = true; stack.append(n)
		var mn := Vector2(1e9, 1e9); var mx := Vector2(-1e9, -1e9); var top := -1e9; var bot := 1e9
		var sx := 0.0; var sz := 0.0; var sxx := 0.0; var szz := 0.0; var sxz := 0.0
		for c in cells:
			var p := Vector2((c.x + 0.5) * cell, (c.y + 0.5) * cell)
			mn = mn.min(p); mx = mx.max(p)
			top = maxf(top, grid[c][1]); bot = minf(bot, grid[c][0])
			sx += p.x; sz += p.y
		var cx := sx / cells.size(); var cz := sz / cells.size()
		for c in cells:
			var p := Vector2((c.x + 0.5) * cell - cx, (c.y + 0.5) * cell - cz)
			sxx += p.x * p.x; szz += p.y * p.y; sxz += p.x * p.y
		var ang := 0.5 * atan2(2.0 * sxz, sxx - szz)   # long axis direction in xz
		var size := mx - mn
		cars.append({"p": [snappedf(cx, 0.01), snappedf(bot, 0.01), snappedf(cz, 0.01)], "axis": snappedf(ang, 0.001),
			"bx": snappedf(size.x + cell, 0.1), "bz": snappedf(size.y + cell, 0.1), "h": snappedf(top - bot, 0.01), "cells": cells.size()})
	print("components ", cars.size())
	var f := FileAccess.open("res://data/city_glb_parked_cars_raw.json", FileAccess.WRITE)
	f.store_string(JSON.stringify(cars))
	quit()
