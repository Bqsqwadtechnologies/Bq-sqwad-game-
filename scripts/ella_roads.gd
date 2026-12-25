extends RefCounted
class_name BQEllaRoads

## Landly City was removed (25 Dec 2026, owner request) - there is no road network any more.
## Ella's convoy drives straight lines on the open ground until the new city brings its own roads.
## Same API as the old road graph so ella_ops / city_interact keep working.

static func snap(p: Vector3) -> Dictionary:
	return {"point": Vector3(p.x, 0.0, p.z), "dir": Vector3.FORWARD}

static func route(from: Vector3, to: Vector3) -> Array:
	return [Vector3(from.x, 0.0, from.z), Vector3(to.x, 0.0, to.z)]

static func point_along(p: Vector3, distance: float) -> Vector3:
	return Vector3(p.x, 0.0, p.z + distance)
