extends RefCounted
class_name BQNavigator
## Live turn-by-turn guidance to the ONE current target (the mission objective marker).
## Used by the minimap, the full map, the on-screen direction arrow and the 3D ground arrow.
## Route = player -> along Landly City roads (BQEllaRoads) -> target. Short trips go straight there.

const STRAIGHT_IF_CLOSER := 28.0   # metres: closer than this, skip the roads and point straight at it
const REACHED := 6.0

## The single active target, or {} when there is none.
static func current_target(tree: SceneTree) -> Dictionary:
	if tree == null or tree.current_scene == null:
		return {}
	var marker := tree.current_scene.get_node_or_null("LandlyObjectiveMarker") as Node3D
	if marker == null or not marker.visible:
		return {}
	var pos := marker.global_position
	var title := ""
	var ms := tree.current_scene.get_node_or_null("MissionSystem")
	if ms != null and "mission_title" in ms:
		title = BQStr.of(ms.get("mission_title"))
	var place := BQLandlyPlaces.nearest(pos, 30.0)
	return {"pos": pos, "title": title, "place": String(place.get("name", "Target"))}

## Road route from `from` to `to`, including both ends.
static func route(from: Vector3, to: Vector3) -> Array:
	var a := Vector3(from.x, 0, from.z)
	var b := Vector3(to.x, 0, to.z)
	if a.distance_to(b) < STRAIGHT_IF_CLOSER:
		return [a, b]
	var mid: Array = BQEllaRoads.route(a, b)
	var pts: Array = [a]
	for p in mid:
		var q := Vector3((p as Vector3).x, 0, (p as Vector3).z)
		if (pts[-1] as Vector3).distance_to(q) > 1.0:
			pts.append(q)
	# drop a first road point that sends the hero backwards when the second one is closer
	if pts.size() > 2 and a.distance_to(pts[2]) < (pts[1] as Vector3).distance_to(pts[2]):
		pts.remove_at(1)
	if (pts[-1] as Vector3).distance_to(b) > 1.0:
		pts.append(b)
	return pts

static func route_length(pts: Array) -> float:
	var d := 0.0
	for i in range(pts.size() - 1):
		d += (pts[i] as Vector3).distance_to(pts[i + 1])
	return d

## The point the hero should head for right now (first route point more than 4 m away).
static func next_point(pts: Array) -> Vector3:
	if pts.size() < 2:
		return pts[0] if not pts.is_empty() else Vector3.ZERO
	var from: Vector3 = pts[0]
	for i in range(1, pts.size()):
		if from.distance_to(pts[i]) > 4.0:
			return pts[i]
	return pts[-1]

## Signed angle (radians) from a facing yaw to a world direction; + = target is to the RIGHT.
static func relative_angle(forward: Vector3, to: Vector3) -> float:
	var f := Vector2(forward.x, forward.z).normalized()
	var d := Vector2(to.x, to.z).normalized()
	if f.length() < 0.01 or d.length() < 0.01:
		return 0.0
	# camera right for forward (x,z) is (-z, x): yaw 0 looks at -z, right is +x
	var right := Vector2(-f.y, f.x)
	return atan2(d.dot(right), d.dot(f))

## Short instruction text for the next turn: "GO STRAIGHT", "TURN LEFT IN 40 m", "ARRIVED".
static func instruction(pts: Array, heading: Vector3) -> String:
	if pts.size() < 2:
		return "ARRIVED"
	var total := route_length(pts)
	if total < REACHED:
		return "ARRIVED"
	var a: Vector3 = pts[0]
	var n := next_point(pts)
	var ang := relative_angle(heading, n - a)
	if absf(ang) > 2.4:
		return "TURN AROUND"
	if pts.size() >= 3:
		# upcoming corner: angle between the leg we are on and the next leg
		var idx := pts.find(n)
		if idx >= 1 and idx < pts.size() - 1:
			var leg_in: Vector3 = n - a
			var leg_out: Vector3 = (pts[idx + 1] as Vector3) - n
			var turn := relative_angle(leg_in, leg_out)
			var to_corner := a.distance_to(n)
			if absf(turn) > 0.5 and to_corner < 60.0:
				return "TURN %s IN %s" % ["RIGHT" if turn > 0.0 else "LEFT", BQLandlyPlaces.distance_text(to_corner)]
	if absf(ang) > 0.45:
		return "BEAR %s" % ("RIGHT" if ang > 0.0 else "LEFT")
	return "GO STRAIGHT"
