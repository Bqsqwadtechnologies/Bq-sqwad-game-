extends RefCounted
class_name BQEllaRoads

## Road graph of LANDLY CITY v2 (scripts/bq_city.gd): a square grid of 8 m roads at x/z = BQCity.ROADS.
## Same API as before so ella_ops / city_interact / taxis keep working. Cars drive on the RIGHT lane
## (LANE m right of the centre line). Points inside Central Park are reached from the nearest park road.

const LANE := 2.0

## nearest point on a road centre line + the road direction there
static func snap(p: Vector3) -> Dictionary:
	var best := {"point": Vector3(p.x, 0.0, p.z), "dir": Vector3.FORWARD, "dist": INF, "axis": "x", "line": 0.0}
	var lim := BQCity.EDGE
	for r in BQCity.ROADS:
		var dx := absf(p.x - r)       # north-south road at x = r
		if dx < best["dist"]:
			best = {"point": Vector3(r, 0.0, clampf(p.z, -lim, lim)), "dir": Vector3.FORWARD, "dist": dx, "axis": "x", "line": r}
		var dz := absf(p.z - r)       # east-west road at z = r
		if dz < best["dist"]:
			best = {"point": Vector3(clampf(p.x, -lim, lim), 0.0, r), "dir": Vector3.RIGHT, "dist": dz, "axis": "z", "line": r}
	return best

static func _nearest_line(v: float) -> float:
	var best := BQCity.ROADS[0]
	for r in BQCity.ROADS:
		if absf(v - r) < absf(v - best):
			best = r
	return best

## grid route from -> to along road centre lines, shifted onto the right-hand lane
static func route(from: Vector3, to: Vector3) -> Array:
	var a := snap(from)
	var b := snap(to)
	var pa: Vector3 = a["point"]
	var pb: Vector3 = b["point"]
	var pts: Array = [pa]
	if a["axis"] == "x" and b["axis"] == "x":
		if not is_equal_approx(float(a["line"]), float(b["line"])):
			var h := _nearest_line((pa.z + pb.z) * 0.5)
			pts.append(Vector3(pa.x, 0, h))
			pts.append(Vector3(pb.x, 0, h))
	elif a["axis"] == "z" and b["axis"] == "z":
		if not is_equal_approx(float(a["line"]), float(b["line"])):
			var v := _nearest_line((pa.x + pb.x) * 0.5)
			pts.append(Vector3(v, 0, pa.z))
			pts.append(Vector3(v, 0, pb.z))
	elif a["axis"] == "x":
		pts.append(Vector3(pa.x, 0, pb.z))
	else:
		pts.append(Vector3(pb.x, 0, pa.z))
	pts.append(pb)
	var out: Array = [Vector3(from.x, 0.0, from.z)]
	for i in pts.size():
		var p: Vector3 = pts[i]
		var d := Vector3.ZERO
		if i < pts.size() - 1:
			d = (pts[i + 1] as Vector3) - p
		elif i > 0:
			d = p - (pts[i - 1] as Vector3)
		if d.length() < 0.1:
			continue
		var right := Vector3(-d.normalized().z, 0, d.normalized().x)
		out.append(p + right * LANE)
	out.append(Vector3(to.x, 0.0, to.z))
	return out

## a point `distance` m further along the road through p
static func point_along(p: Vector3, distance: float) -> Vector3:
	var s := snap(p)
	var q: Vector3 = s["point"]
	var d: Vector3 = s["dir"]
	var lim := BQCity.EDGE
	var r := q + d * distance
	if absf(r.x) > lim or absf(r.z) > lim:
		r = q - d * distance
	return r
