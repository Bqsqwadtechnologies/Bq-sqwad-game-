extends RefCounted
class_name BQGrip
## Where a hero's hand really closes around a weapon (owner, 20 Dec: "everybody should hold their weapon
## well, straight in their hand"). The hand bone starts at the WRIST, so weapons placed on its origin
## floated beside the fist. This puts the grip in the PALM (a few cm past the wrist along the hand) and
## keeps the blade/barrel at right angles to the forearm, pointing forward and a little up.
## All transforms are in skeleton space (same space as get_bone_global_rest).

const PALM := 0.075        # wrist -> centre of the fist
const PALM_DROP := 0.018   # fist centre sits slightly on the palm side
const TILT := 0.25         # blade leans this much (rad) up from straight forward

static func hand_grip(sk: Skeleton3D, idx: int) -> Transform3D:
	var rest := sk.get_bone_global_rest(idx)
	var arm := _arm_dir(sk, idx, rest)
	var palm := rest.origin + arm * PALM + Vector3.DOWN * PALM_DROP
	# forward in skeleton space, made perpendicular to the forearm so the weapon crosses the fist
	var fwd := Vector3.FORWARD * -1.0   # +Z
	fwd = (fwd - arm * fwd.dot(arm))
	fwd = fwd.normalized() if fwd.length() > 0.05 else Vector3(0, 0, 1)
	var up_blade := (fwd * cos(TILT) + Vector3.UP * sin(TILT)).normalized()   # weapon's +Y (blade/barrel)
	var side := up_blade.cross(fwd).normalized()
	if side.length() < 0.01:
		side = Vector3.RIGHT
	var back := side.cross(up_blade).normalized()
	return Transform3D(Basis(side, up_blade, back), palm)

## Grip transform expressed in the hand bone's own space (what a BoneAttachment3D child needs).
static func local_grip(sk: Skeleton3D, idx: int) -> Transform3D:
	return sk.get_bone_global_rest(idx).affine_inverse() * hand_grip(sk, idx)

## Centre of the fist right now (for tests).
static func palm_now(sk: Skeleton3D, idx: int) -> Vector3:
	var pose := sk.get_bone_global_pose(idx)
	var rest := sk.get_bone_global_rest(idx)
	var g := hand_grip(sk, idx)
	return sk.global_transform * (pose * (rest.affine_inverse() * g.origin))

static func _arm_dir(sk: Skeleton3D, idx: int, rest: Transform3D) -> Vector3:
	var parent := sk.get_bone_parent(idx)
	if parent >= 0:
		var d := rest.origin - sk.get_bone_global_rest(parent).origin
		if d.length() > 0.02:
			return d.normalized()
	var y := rest.basis.y
	return y.normalized() if y.length() > 0.01 else Vector3.DOWN
