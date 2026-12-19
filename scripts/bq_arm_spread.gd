extends SkeletonModifier3D
## OWNER FIX (19 Dec 2026): "all the characters are folding their hands together as if their hands are tied".
## The heroes' Mixamo idle / walk / run clips were retargeted onto rigs with narrower shoulders, so the hands
## meet in front of the body (EP/Ella/Goodshina idle: hands 3-5 cm apart). This modifier runs after the
## animation every frame and swings each upper arm outwards just enough that the hand stays at least
## `min_side` of the shoulder width away from the body's centre line. Only for locomotion clips (idle, walk,
## run, sprint...); attacks, guns, driving, sitting and drinking are left exactly as animated.

const LOCOMOTION := ["idle", "walk", "catwalk", "run", "sprint", "speed_run", "stand", "breath", "idle_confident",
		"idle_scan", "look_around", "jog", "running", "walking", "move"]

var animation_player: AnimationPlayer
## hand must be at least this far out from the centre line, as a share of half the shoulder width
var min_side := 1.05
var _ready_for := -1
var _ua := {}     # side -> upper arm bone
var _hand := {}   # side -> hand bone
var _hips := -1
var _neck := -1

static func attach(skeleton: Skeleton3D, ap: AnimationPlayer) -> SkeletonModifier3D:
	var me: Script = load("res://scripts/bq_arm_spread.gd")
	for c in skeleton.get_children():
		if c.get_script() == me:
			c.set("animation_player", ap)
			return c
	var m: SkeletonModifier3D = me.new()
	m.name = "BQArmSpread"
	m.set("animation_player", ap)
	skeleton.add_child(m)
	skeleton.move_child(m, 0)   # before BQPoseModifier, so sit/drive/drink poses still win
	return m

static func _side(n: String) -> String:
	var l := n.to_lower()
	if l.ends_with(".l") or l.ends_with("_l") or l.contains("left") or l.begins_with("l_"):
		return "l"
	if l.ends_with(".r") or l.ends_with("_r") or l.contains("right") or l.begins_with("r_"):
		return "r"
	return ""

func _prepare(sk: Skeleton3D) -> void:
	if _ready_for == sk.get_instance_id():
		return
	_ready_for = sk.get_instance_id()
	_ua.clear(); _hand.clear(); _hips = -1; _neck = -1
	for i in sk.get_bone_count():
		var raw := sk.get_bone_name(i)
		var l := raw.to_lower().replace("_", "").replace(".", "").replace(" ", "")
		var s := _side(raw)
		if l.contains("finger") or l.contains("thumb") or l.contains("index") or l.contains("weapon"):
			continue
		if s != "" and (l.contains("upperarm") or (l.contains("arm") and not l.contains("fore") and not l.contains("lower") and not l.contains("twist"))):
			if not _ua.has(s):
				_ua[s] = i
		elif s != "" and l.contains("hand") and not _hand.has(s):
			_hand[s] = i
		elif _hips < 0 and (l.contains("hips") or l.contains("pelvis")):
			_hips = i
		elif _neck < 0 and l.contains("neck"):
			_neck = i

func _clip_is_locomotion() -> bool:
	if animation_player == null or not is_instance_valid(animation_player):
		return false
	var c := String(animation_player.current_animation)
	return c in LOCOMOTION

func _process_modification() -> void:
	var sk := get_skeleton()
	if sk == null:
		return
	_prepare(sk)
	if not (_ua.has("l") and _ua.has("r") and _hand.has("l") and _hand.has("r")) or not _clip_is_locomotion():
		return
	var sl := sk.get_bone_global_pose(_ua["l"]).origin
	var sr := sk.get_bone_global_pose(_ua["r"]).origin
	var mid := (sl + sr) * 0.5
	var across := sr - sl
	var half := across.length() * 0.5
	if half < 0.01:
		return
	across = across / (half * 2.0)
	for side in ["l", "r"]:
		var dir: Vector3 = -across if side == "l" else across
		var ua: int = _ua[side]
		var sp := sk.get_bone_global_pose(ua)
		var hp := sk.get_bone_global_pose(_hand[side]).origin
		var out := (hp - mid).dot(dir)
		var want := half * min_side
		if out >= want:
			continue
		var from := hp - sp.origin
		var to := from + dir * (want - out)
		if from.length() < 0.001 or to.length() < 0.001:
			continue
		var q := Quaternion(from.normalized(), to.normalized())
		sp.basis = Basis(q) * sp.basis
		sk.set_bone_global_pose(ua, sp)
