extends SkeletonModifier3D
class_name BQPoseModifier
## Bends a hero's skeleton into a pose on top of whatever animation is playing:
##   "sit"   — thighs forward, shins down (bar stools, sofas, car seats)
##   "drive" — sitting, both arms forward on the steering wheel
##   "drink" — right arm lifts the glass to the face (blend with `amount`)
## Works on any rig whose bones are named like thigh/shin/upper_arm/forearm (EP) or
## UpLeg/Leg/Arm/ForeArm; the bend direction of every bone is worked out from the rest pose,
## so it does not depend on how a rig was exported.

var pose := ""
var amount := 1.0
## 0..1: right arm lifts a glass to the face, on top of any pose (standing, sitting).
var drink := 0.0
## 0..1: LEFT arm lifts to the face (second weapon kissed, both blades to the lips).
var drink_l := 0.0
## 0..1: one arm points straight along `aim_dir` (world space) — a gun held out of a car window.
var aim := 0.0
var aim_dir := Vector3.FORWARD
var aim_side := "l"
var _hand_world := Vector3.INF
var _hand_pos := Vector3.INF   # aiming hand in skeleton space, captured inside the modifier pass
var _hand_bone := -1
var _bones := {}      # role -> bone index
var _signs := {}      # role -> +1 / -1
var _ready_for := -1

static func attach(skeleton: Skeleton3D) -> BQPoseModifier:
	for c in skeleton.get_children():
		if c is BQPoseModifier:
			return c
	var m := BQPoseModifier.new()
	m.name = "BQPose"
	skeleton.add_child(m)
	return m

static func find_for(root: Node) -> BQPoseModifier:
	if root == null:
		return null
	for sk in root.find_children("*", "Skeleton3D", true, false):
		var s := sk as Skeleton3D
		if _in_preview(s, root):
			continue   # store / showroom previews live in SubViewports: never pose those
		if not s.is_visible_in_tree():
			continue
		if s.get_bone_count() > 8:
			var m := attach(s)
			if m.supports():
				return m
	return null

## True when `n` sits inside a SubViewport or a CanvasLayer below `root` (UI previews of a model).
static func _in_preview(n: Node, root: Node) -> bool:
	var cur := n.get_parent()
	while cur != null and cur != root:
		if cur is SubViewport or cur is CanvasLayer or cur is Control:
			return true
		cur = cur.get_parent()
	return false

func supports() -> bool:
	_prepare()
	return _bones.has("thigh_l") and _bones.has("shin_l") and _bones.has("thigh_r") and _bones.has("shin_r")

func _side(n: String) -> String:
	var l := n.to_lower()
	if l.ends_with(".l") or l.ends_with("_l") or l.contains("left"):
		return "l"
	if l.ends_with(".r") or l.ends_with("_r") or l.contains("right"):
		return "r"
	if l.begins_with("l_") or l.begins_with("l."):
		return "l"
	if l.begins_with("r_") or l.begins_with("r."):
		return "r"
	return ""

func _role(n: String) -> String:
	var l := n.to_lower().replace("_", "").replace(".", "").replace(" ", "")
	if l.contains("thigh") or l.contains("upleg") or l.contains("upperleg"):
		return "thigh"
	if l.contains("shin") or l.contains("calf") or l.contains("lowerleg") or (l.contains("leg") and not l.contains("up")):
		return "shin"
	if l.contains("forearm") or l.contains("lowerarm"):
		return "forearm"
	if l.contains("upperarm") or (l.contains("arm") and not l.contains("fore") and not l.contains("lower")):
		return "upper_arm"
	if l.contains("foot") or l.contains("ankle"):
		return "foot"
	if l.contains("hand") or l.contains("wrist"):
		return "hand"
	if l.contains("head"):
		return "head"
	return ""

func _prepare() -> void:
	var sk := get_skeleton()
	if sk == null or _ready_for == sk.get_instance_id():
		return
	_ready_for = sk.get_instance_id()
	_bones.clear()
	_signs.clear()
	for i in sk.get_bone_count():
		var n := sk.get_bone_name(i)
		var role := _role(n)
		if role == "head" and not _bones.has("head"):
			_bones["head"] = i
			continue
		var side := _side(n)
		if role.is_empty() or side.is_empty():
			continue
		var key := role + "_" + side
		if not _bones.has(key):
			_bones[key] = i
	if not (_bones.has("thigh_l") and _bones.has("shin_l")):
		return
	# forward = the way the toes point in the rest pose (foot bone direction), else +Z
	var fwd := Vector3(0, 0, 1)
	if _bones.has("foot_l"):
		var fb := sk.get_bone_global_rest(_bones["foot_l"]).basis.y
		fb.y = 0.0
		if fb.length() > 0.2:
			fwd = fb.normalized()
	for side in ["l", "r"]:
		# thigh: the sign that swings the knee forward
		_signs["thigh_" + side] = _best_sign(sk, "thigh_" + side, "shin_" + side, func(p: Vector3, o: Vector3) -> float: return (p - o).dot(fwd))
		# shin: the sign that brings the ankle down (with the thigh already forward)
		_signs["shin_" + side] = _best_sign(sk, "shin_" + side, "foot_" + side, func(p: Vector3, o: Vector3) -> float: return -(p.y))
		# arms: swing the hand forward / bend the forearm up toward the face
		_signs["upper_arm_" + side] = _best_sign(sk, "upper_arm_" + side, "forearm_" + side, func(p: Vector3, o: Vector3) -> float: return (p - o).dot(fwd))
		_signs["forearm_" + side] = _best_sign(sk, "forearm_" + side, "hand_" + side, func(p: Vector3, o: Vector3) -> float: return p.y + (p - o).dot(fwd) * 0.5)

## Tries +90 and -90 degrees about the bone's own X axis and keeps the one that scores higher
## for the child bone's position (in rest space, with the bones before it already posed).
func _best_sign(sk: Skeleton3D, role: String, child_role: String, score: Callable) -> int:
	if not _bones.has(role) or not _bones.has(child_role):
		return 1
	var best := 1
	var best_s := -INF
	for s in [1, -1]:
		_signs[role] = s
		var g := _posed_global(sk, _bones[role], role)
		var child_local := sk.get_bone_rest(_bones[child_role]).origin
		var p := g * child_local
		var v: float = score.call(p, g.origin)
		if v > best_s:
			best_s = v
			best = s
	return best

func _angle(role: String) -> float:
	var base := role.get_slice("_", 0) if not role.begins_with("upper_arm") else "upper_arm"
	match pose:
		"sit":
			return {"thigh": 88.0, "shin": 92.0}.get(base, 0.0)
		"drive":
			return {"thigh": 80.0, "shin": 85.0, "upper_arm": 55.0, "forearm": 35.0}.get(base, 0.0)
		"knee_up":
			# hero flight / landing: right knee up, left leg straight down (Star's arrival)
			return {"thigh_r": 85.0, "shin_r": 100.0}.get(role, 0.0)
	return 0.0

const _DRINK := {"upper_arm_r": 45.0, "forearm_r": 115.0}
const _DRINK_L := {"upper_arm_l": 45.0, "forearm_l": 115.0}

const _TEST_ANGLE := {"thigh": 90.0, "shin": 90.0, "upper_arm": 55.0, "forearm": 100.0}

## Global rest transform of a bone with the bones decided so far (in _signs) bent by their test angle.
func _posed_global(sk: Skeleton3D, bone: int, _role_hint := "") -> Transform3D:
	var chain: Array = []
	var b := bone
	while b >= 0:
		chain.push_front(b)
		b = sk.get_bone_parent(b)
	var t := Transform3D.IDENTITY
	for i in chain:
		var rest := sk.get_bone_rest(i)
		var role := _role_of(i)
		if not role.is_empty() and _signs.has(role):
			var base := "upper_arm" if role.begins_with("upper_arm") else role.get_slice("_", 0)
			rest.basis = rest.basis * Basis(Vector3.RIGHT, deg_to_rad(float(_TEST_ANGLE.get(base, 0.0))) * _signs[role])
		t = t * rest
	return t

func _role_of(i: int) -> String:
	for k in _bones:
		if _bones[k] == i:
			return k
	return ""

func _process_modification() -> void:
	var sk := get_skeleton()
	if sk == null or ((pose.is_empty() or amount <= 0.001) and drink <= 0.001 and drink_l <= 0.001 and aim <= 0.001):
		_hand_world = Vector3.INF
		return
	_prepare()
	for role in _DRINK:
		if drink > 0.001 and _bones.has(role) and _signs.has(role):
			var bi: int = _bones[role]
			var rq := sk.get_bone_rest(bi).basis.get_rotation_quaternion()
			var base_q := sk.get_bone_pose_rotation(bi)
			if not pose.is_empty() and _angle(role) != 0.0:
				base_q = base_q.slerp(rq * Quaternion(Vector3.RIGHT, deg_to_rad(_angle(role)) * _signs[role]), amount)
			sk.set_bone_pose_rotation(bi, base_q.slerp(rq * Quaternion(Vector3.RIGHT, deg_to_rad(_DRINK[role]) * _signs[role]), drink))
	for role in _DRINK_L:
		if drink_l > 0.001 and _bones.has(role) and _signs.has(role):
			var bl: int = _bones[role]
			var rql := sk.get_bone_rest(bl).basis.get_rotation_quaternion()
			sk.set_bone_pose_rotation(bl, sk.get_bone_pose_rotation(bl).slerp(rql * Quaternion(Vector3.RIGHT, deg_to_rad(_DRINK_L[role]) * _signs[role]), drink_l))
	if not pose.is_empty() and amount > 0.001:
		_apply_pose_bones(sk)
	_apply_aim(sk)

## Right / left arm straight out along aim_dir: the upper arm is turned so its bone points at the
## aim, forearm and hand go straight (rest) so the gun in the hand lines up with the shot.
func _apply_aim(sk: Skeleton3D) -> void:
	var ua := "upper_arm_" + aim_side
	var fa := "forearm_" + aim_side
	var hd := "hand_" + aim_side
	if aim <= 0.001 or not _bones.has(ua) or not _bones.has(fa):
		_hand_world = Vector3.INF
		return
	var iu: int = _bones[ua]
	var ifa: int = _bones[fa]
	for r in [fa, hd]:
		if _bones.has(r):
			var bi: int = _bones[r]
			sk.set_bone_pose_rotation(bi, sk.get_bone_pose_rotation(bi).slerp(sk.get_bone_rest(bi).basis.get_rotation_quaternion(), aim))
	var g := sk.get_bone_global_pose(iu)
	var child := sk.get_bone_global_pose(ifa).origin
	var cur := (child - g.origin)
	var target := (sk.global_transform.basis.inverse() * aim_dir)
	if cur.length() < 1e-5 or target.length() < 1e-5:
		return
	cur = cur.normalized()
	target = target.normalized()
	var rot := Quaternion(cur, target) if cur.dot(target) > -0.999 else Quaternion(Vector3.UP, PI)
	var new_basis := Basis(rot) * g.basis
	var parent := sk.get_bone_parent(iu)
	var pg := sk.get_bone_global_pose(parent).basis if parent >= 0 else Basis.IDENTITY
	var local_q := (pg.inverse() * new_basis).get_rotation_quaternion()
	sk.set_bone_pose_rotation(iu, sk.get_bone_pose_rotation(iu).slerp(local_q, aim))
	var hb: int = _bones[hd] if _bones.has(hd) else ifa
	# The hand position is read HERE, right after the arm is turned, because outside the modifier
	# pass the skeleton reports the un-modified pose (the hand hanging inside the car).
	_hand_bone = hb
	_hand_pos = sk.get_bone_global_pose(hb).origin   # skeleton space, so a moving car never lags
	_hand_world = _hand_pos

## World position of the aiming hand (Vector3.INF when no arm is aiming).
func hand_global() -> Vector3:
	var sk := get_skeleton()
	if _hand_world == Vector3.INF or sk == null or aim <= 0.001:
		return Vector3.INF
	return sk.global_transform * _hand_pos

func _apply_pose_bones(sk: Skeleton3D) -> void:
	for role in _bones:
		if drink > 0.001 and _DRINK.has(role):
			continue
		if drink_l > 0.001 and _DRINK_L.has(role):
			continue
		var ang := _angle(role)
		if ang == 0.0 or not _signs.has(role):
			continue
		var i: int = _bones[role]
		var rest_q := sk.get_bone_rest(i).basis.get_rotation_quaternion()
		var target := rest_q * Quaternion(Vector3.RIGHT, deg_to_rad(ang) * _signs[role])
		var cur := sk.get_bone_pose_rotation(i)
		sk.set_bone_pose_rotation(i, cur.slerp(target, clampf(amount, 0.0, 1.0)))
