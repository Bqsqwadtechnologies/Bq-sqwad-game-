extends RefCounted
class_name BQSafeZone
## BQ SQWAD HQ is a safe place (owner's rule): no enemy may fight, chase or stay on the HQ plaza.
## Enemies that wander in walk straight back out; enemies never engage a hero standing inside.
## Story fights that used to happen at HQ were moved to the Tactical Arena.

const CENTER := Vector3(0.0, 0.0, 38.0)
const RADIUS := 20.0

static func contains(p: Vector3, margin := 0.0) -> bool:
	return Vector2(p.x - CENTER.x, p.z - CENTER.z).length() < RADIUS + margin

## Direction (flat, normalised) that leads out of the zone from p.
static func exit_dir(p: Vector3) -> Vector3:
	var d := Vector3(p.x - CENTER.x, 0.0, p.z - CENTER.z)
	if d.length_squared() < 0.01:
		d = Vector3(0, 0, -1)
	return d.normalized()
