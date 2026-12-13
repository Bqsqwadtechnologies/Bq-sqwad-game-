extends RefCounted
class_name BQEllaRoads
## Tiny road graph of Landly City for Ella's convoy and helicopter (matches tools/city_builder/build_city.py):
## boulevard (east-west), avenue (south of the boulevard) and the ring road. Lanes are offset off the
## boulevard/avenue median. route(a, b) returns points along the roads from near a to near b.
const SEGMENTS := [
	[Vector3(-236, 0, 3.6), Vector3(426, 0, 3.6)],     # boulevard (northern lanes), beach to Financial District
	[Vector3(3.6, 0, -426), Vector3(3.6, 0, 3.6)],     # avenue: gate, Transit Square, Landly Avenue
	[Vector3(-64, 0, -64), Vector3(-64, 0, 72)],       # ring west
	[Vector3(64, 0, -64), Vector3(64, 0, 72)],         # ring east
	[Vector3(-64, 0, -64), Vector3(64, 0, -64)],       # ring south
	[Vector3(-64, 0, 72), Vector3(64, 0, 72)],         # ring north (behind HQ)
	# Dec 2026 expansion (tools/city_builder/build_expansion.py)
	[Vector3(-157, 0, -157), Vector3(-157, 0, 157)],   # Landly Ring Road west
	[Vector3(157, 0, -157), Vector3(157, 0, 157)],     # Landly Ring Road east
	[Vector3(-157, 0, -157), Vector3(157, 0, -157)],   # Landly Ring Road south
	[Vector3(-157, 0, 157), Vector3(157, 0, 157)],     # Landly Ring Road north
	[Vector3(0, 0, 157), Vector3(0, 0, 266)],          # Airport Road
	[Vector3(215, 0, -205), Vector3(215, 0, 136)],     # Financial Street
	[Vector3(-56, 0, -205), Vector3(426, 0, -205)],    # Transit Street (to the Neon Strip side since batch 3)
	# Dec 2026 batch 3 (scripts/landly_batch3.gd): east strip x 270..430, south strip z -270..-430
	[Vector3(290, 0, -426), Vector3(290, 0, 266)],     # East Parkway
	[Vector3(-160, 0, -290), Vector3(290, 0, -290)],   # Harbour Road
	[Vector3(290, 0, 130), Vector3(426, 0, 130)],      # Stadium Drive
	[Vector3(290, 0, -100), Vector3(426, 0, -100)],    # Neon Strip
]

static func _closest_on(seg: Array, p: Vector3) -> Vector3:
	var a: Vector3 = seg[0]
	var b: Vector3 = seg[1]
	var ab := b - a
	var t := clampf((p - a).dot(ab) / ab.length_squared(), 0.0, 1.0)
	return a + ab * t

## Nearest point on any road, with the segment index.
static func snap(p: Vector3) -> Dictionary:
	var best := {"point": Vector3.ZERO, "seg": -1, "dist": INF}
	var flat := Vector3(p.x, 0, p.z)
	for i in SEGMENTS.size():
		var c := _closest_on(SEGMENTS[i], flat)
		var d := c.distance_to(flat)
		if d < float(best["dist"]):
			best = {"point": c, "seg": i, "dist": d}
	return best

static func _intersections() -> Array:
	var pts: Array = []
	for i in SEGMENTS.size():
		for j in range(i + 1, SEGMENTS.size()):
			# axis-aligned segments: intersection = (x of the vertical one, z of the horizontal one)
			var si: Array = SEGMENTS[i]
			var sj: Array = SEGMENTS[j]
			var vi := absf(si[0].x - si[1].x) < 0.01
			var vj := absf(sj[0].x - sj[1].x) < 0.01
			if vi == vj:
				continue
			var v: Array = si if vi else sj
			var h: Array = sj if vi else si
			var x: float = v[0].x
			var z: float = h[0].z
			if x >= minf(h[0].x, h[1].x) - 0.01 and x <= maxf(h[0].x, h[1].x) + 0.01 and z >= minf(v[0].z, v[1].z) - 0.01 and z <= maxf(v[0].z, v[1].z) + 0.01:
				pts.append([Vector3(x, 0, z), i, j])
	return pts

static func route(from: Vector3, to: Vector3) -> Array:
	var s := snap(from)
	var e := snap(to)
	# nodes: every intersection + segment ends + entry/exit
	var nodes: Array = []          # Vector3
	var on_seg := {}               # seg index -> Array of node indices
	for i in SEGMENTS.size():
		on_seg[i] = []
	var add := func(p: Vector3, segs: Array) -> int:
		for k in nodes.size():
			if (nodes[k] as Vector3).distance_to(p) < 0.5:
				for sg in segs:
					if not k in on_seg[sg]:
						on_seg[sg].append(k)
				return k
		nodes.append(p)
		for sg in segs:
			on_seg[sg].append(nodes.size() - 1)
		return nodes.size() - 1
	for it in _intersections():
		add.call(it[0], [it[1], it[2]])
	for i in SEGMENTS.size():
		add.call(SEGMENTS[i][0], [i])
		add.call(SEGMENTS[i][1], [i])
	var si: int = add.call(s["point"], [s["seg"]])
	var ei: int = add.call(e["point"], [e["seg"]])
	# edges between neighbours along each segment
	var adj := {}
	for k in nodes.size():
		adj[k] = []
	for sg in on_seg:
		var list: Array = on_seg[sg]
		var a: Vector3 = SEGMENTS[sg][0]
		list.sort_custom(func(x, y): return (nodes[x] as Vector3).distance_to(a) < (nodes[y] as Vector3).distance_to(a))
		for k in range(list.size() - 1):
			adj[list[k]].append(list[k + 1])
			adj[list[k + 1]].append(list[k])
	# Dijkstra
	var dist := {}
	var prev := {}
	for k in nodes.size():
		dist[k] = INF
	dist[si] = 0.0
	var open: Array = [si]
	while not open.is_empty():
		var u: int = open[0]
		for k in open:
			if float(dist[k]) < float(dist[u]):
				u = k
		open.erase(u)
		if u == ei:
			break
		for v in adj[u]:
			var nd: float = float(dist[u]) + (nodes[u] as Vector3).distance_to(nodes[v])
			if nd < float(dist[v]):
				dist[v] = nd
				prev[v] = u
				if not v in open:
					open.append(v)
	var out: Array = []
	var cur := ei
	out.push_front(nodes[cur])
	while prev.has(cur):
		cur = prev[cur]
		out.push_front(nodes[cur])
	return out

## A point on the road `distance` metres from p (along its segment, whichever way has room).
static func point_along(p: Vector3, distance: float) -> Vector3:
	var s := snap(p)
	var seg: Array = SEGMENTS[s["seg"]]
	var dir: Vector3 = (seg[1] - seg[0]).normalized()
	var c: Vector3 = s["point"]
	var fwd := c + dir * distance
	var back := c - dir * distance
	var ok_f := _closest_on(seg, fwd).distance_to(fwd) < 0.1
	return fwd if ok_f else back
