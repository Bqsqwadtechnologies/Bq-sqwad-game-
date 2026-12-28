extends SceneTree
## Times each part of the Landly City build: godot --headless --path . -s tools/ai/profile_city.gd
func _init():
	var c = BQCity.new()
	root.add_child(c)
	var t = Time.get_ticks_usec()
	c.rng.seed = 26122026
	c._preload_textures()
	c._build_roads()
	for i in range(c.ROADS.size() - 1):
		for j in range(c.ROADS.size() - 1):
			c._build_cell(c.ROADS[i] + c.HALF_ROAD, c.ROADS[i + 1] - c.HALF_ROAD, c.ROADS[j] + c.HALF_ROAD, c.ROADS[j + 1] - c.HALF_ROAD)
	c._build_outskirts()
	print("geometry ", (Time.get_ticks_usec()-t)/1000); t = Time.get_ticks_usec()
	for k in c.MATS: c._m(k)
	print("materials ", (Time.get_ticks_usec()-t)/1000); t = Time.get_ticks_usec()
	var bx = c._boxes; c._boxes = {}
	var lb = c._labels; c._labels = []
	c._flush(); print("meshes ", (Time.get_ticks_usec()-t)/1000); t = Time.get_ticks_usec()
	c._boxes = bx; c._batches = {}; c._flush(); print("collision ", (Time.get_ticks_usec()-t)/1000); t = Time.get_ticks_usec()
	c._boxes = {}; c._labels = lb; c._flush(); print("labels ", (Time.get_ticks_usec()-t)/1000)
	quit()
