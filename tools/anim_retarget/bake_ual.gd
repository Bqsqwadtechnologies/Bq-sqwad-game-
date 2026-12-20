extends SceneTree
## Bakes Quaternius' Universal Animation Library (CC0, assets/animations/ual/ual_standard.glb) onto every
## BQ character skeleton. Pose transfer is done in world directions (each bone points where the library bone
## points), so the A-pose / T-pose rest differences that made every hero and NPC clasp their hands are gone.
## Run:  godot --headless --path . -s res://tools/anim_retarget/bake_ual.gd
## Output: assets/animations/retarget/<model>.res (AnimationLibrary, our clip names) — BQAnimFix loads them.
const SRC := "res://assets/animations/ual/ual_standard.glb"
const OUT := "res://assets/animations/retarget/"
## our clip name -> library clip
const CLIPS := {
	"idle": "Idle", "walk": "Walk", "run": "Jog_Fwd", "sprint": "Sprint", "talk": "Idle_Talking",
	"idle_armed": "Pistol_Idle", "aim": "Pistol_Aim_Neutral", "shoot": "Pistol_Shoot", "fire": "Pistol_Shoot",
	"jab": "Punch_Jab", "cross": "Punch_Cross", "fight_idle": "Punch_Enter", "sit": "Sitting_Idle",
	"drive": "Driving", "hurt": "Hit_Chest", "interact": "Interact", "push": "Push", "swim": "Swim_Fwd",
	"tread_water": "Swim_Idle", "sword_idle": "Sword_Idle", "crouch_aim": "Crouch_Idle",
}
const LOOP := ["idle", "walk", "run", "sprint", "talk", "idle_armed", "aim", "fight_idle", "sit", "drive", "swim", "tread_water", "sword_idle", "crouch_aim"]
const MAP := {"hips": "DEF-hips", "spine": "DEF-spine.001", "spine1": "DEF-spine.002", "spine.001": "DEF-spine.002",
	"chest": "DEF-spine.003", "neck": "DEF-neck", "head": "DEF-head"}
const AIM := {"hips": "", "head": "", "toe": "", "hand": "f_index.01"}   # bones aimed at a finger / not aimed
const FPS := 30.0

static func _std(n: String) -> String:
	return n.trim_prefix("DEF-")

static func map_for(sk: Skeleton3D, src: Skeleton3D) -> Dictionary:
	var m := {}
	for i in sk.get_bone_count():
		var n := sk.get_bone_name(i)
		var s := String(MAP.get(n, ""))
		if s == "":
			for side in [".L", ".R"]:
				for b in ["shoulder", "upper_arm", "forearm", "hand", "thigh", "shin", "foot", "toe"]:
					if n == b + side: s = "DEF-" + b + side
		if s != "" and src.find_bone(s) >= 0: m[i] = src.find_bone(s)
	return m

static func frame(sk: Skeleton3D, g: Array) -> Basis:
	var hips := sk.find_bone("hips") if sk.find_bone("hips") >= 0 else sk.find_bone("DEF-hips")
	var head := sk.find_bone("head") if sk.find_bone("head") >= 0 else sk.find_bone("DEF-head")
	var tl := sk.find_bone("thigh.L") if sk.find_bone("thigh.L") >= 0 else sk.find_bone("DEF-thigh.L")
	var tr := sk.find_bone("thigh.R") if sk.find_bone("thigh.R") >= 0 else sk.find_bone("DEF-thigh.R")
	var up: Vector3 = ((g[head] as Transform3D).origin - (g[hips] as Transform3D).origin).normalized()
	var left: Vector3 = ((g[tl] as Transform3D).origin - (g[tr] as Transform3D).origin)
	left = (left - up * left.dot(up)).normalized()
	var fwd := left.cross(up).normalized()   # columns: left(x), up(y), fwd(z)
	return Basis(left, up, fwd)

static func rest_globals(sk: Skeleton3D) -> Array:
	var g := []
	for i in sk.get_bone_count():
		var p := sk.get_bone_parent(i)
		g.append(sk.get_bone_rest(i) if p < 0 else (g[p] as Transform3D) * sk.get_bone_rest(i))
	return g

static func aim_child(sk: Skeleton3D, i: int) -> int:
	var n := sk.get_bone_name(i)
	var base := _std(n).split(".")[0]
	if base in ["hips", "head", "toe"]: return -1
	var kids := sk.get_bone_children(i)
	if base == "hand":
		for k in kids:
			var kn := sk.get_bone_name(k).to_lower()
			if kn.contains("index"): return k
		return -1
	if base == "foot":
		for k in kids:
			if _std(sk.get_bone_name(k)).begins_with("toe"): return k
	for k in kids:   # the chain child (spine->spine1, upper_arm->forearm ...), not shoulder/weapon branches
		var kn := _std(sk.get_bone_name(k))
		if not (kn.begins_with("shoulder") or kn.begins_with("thigh") or kn.contains("weapon") or kn.contains("muzzle") or kn.contains("sword")):
			return k
	return -1

func src_pose(src: Skeleton3D, anim: Animation, t: float, tracks: Dictionary) -> Array:
	var g := []
	for i in src.get_bone_count():
		var r := src.get_bone_rest(i)
		var q := r.basis.get_rotation_quaternion(); var pos := r.origin; var sc := r.basis.get_scale()
		var tr: Dictionary = tracks.get(i, {})
		if tr.has("r"): q = anim.rotation_track_interpolate(tr["r"], t)
		if tr.has("p"): pos = anim.position_track_interpolate(tr["p"], t)
		if tr.has("s"): sc = anim.scale_track_interpolate(tr["s"], t)
		var local := Transform3D(Basis(q).scaled(sc), pos)
		var p := src.get_bone_parent(i)
		g.append(local if p < 0 else (g[p] as Transform3D) * local)
	return g

func _initialize() -> void:
	var src_root := (load(SRC) as PackedScene).instantiate()
	var src: Skeleton3D = src_root.find_children("*", "Skeleton3D", true, false)[0]
	var sap: AnimationPlayer = src_root.find_children("*", "AnimationPlayer", true, false)[0]
	var s_rest := rest_globals(src)
	var Cs := frame(src, s_rest)
	var s_hip_h: float = (s_rest[src.find_bone("DEF-hips")] as Transform3D).origin.y
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	var files: Array = []
	for d in ["res://assets/characters/ziking/", "res://assets/characters/ep/", "res://assets/characters/star/", "res://assets/characters/ella/", "res://assets/characters/goodshina/", "res://assets/world/landly_city/models/people/", "res://assets/world/landly_city/models/enemies/"]:
		for f in DirAccess.get_files_at(d):
			if f.ends_with(".glb"): files.append(d + f)
	var only := OS.get_environment("BAKE_ONLY")
	for f in files:
		if only != "" and not String(f).contains(only): continue
		var root := (load(f) as PackedScene).instantiate()
		var sks := root.find_children("*", "Skeleton3D", true, false)
		var aps := root.find_children("*", "AnimationPlayer", true, false)
		if sks.is_empty() or aps.is_empty():
			root.free(); continue
		var sk: Skeleton3D = sks[0]; var ap: AnimationPlayer = aps[0]
		if sk.find_bone("hips") < 0 or sk.find_bone("hand.L") < 0:
			root.free(); continue
		var skel_path := String(ap.get_node(ap.root_node).get_path_to(sk))
		var m := map_for(sk, src)
		var t_rest := rest_globals(sk)
		var Ct := frame(sk, t_rest)
		var M := Ct * Cs.inverse()                     # source skeleton space -> target skeleton space
		var hips: int = sk.find_bone("hips")
		var ratio: float = (t_rest[hips] as Transform3D).origin.y / s_hip_h
		var fix := {}
		for i in m:
			var c := aim_child(sk, i)
			var s: int = m[i]
			if c < 0: fix[i] = Quaternion(); continue
			var sc := -1
			var cn := _std(sk.get_bone_name(c))
			if cn.to_lower().contains("index"): sc = src.find_bone("DEF-f_index.01" + sk.get_bone_name(i).right(2))
			elif m.has(c): sc = m[c]
			if sc < 0: fix[i] = Quaternion(); continue
			var dt: Vector3 = ((t_rest[c] as Transform3D).origin - (t_rest[i] as Transform3D).origin).normalized()
			var ds: Vector3 = (M * ((s_rest[sc] as Transform3D).origin - (s_rest[s] as Transform3D).origin)).normalized()
			fix[i] = Quaternion(dt, ds)
		var lib := AnimationLibrary.new()
		for ours in CLIPS:
			var sa: Animation = sap.get_animation(CLIPS[ours])
			if sa == null: continue
			var tracks := {}
			for ti in sa.get_track_count():
				var bn := String(sa.track_get_path(ti).get_subname(0))
				var bi := src.find_bone(bn)
				if bi < 0: continue
				var d: Dictionary = tracks.get(bi, {})
				match sa.track_get_type(ti):
					Animation.TYPE_ROTATION_3D: d["r"] = ti
					Animation.TYPE_POSITION_3D: d["p"] = ti
					Animation.TYPE_SCALE_3D: d["s"] = ti
				tracks[bi] = d
			var out := Animation.new()
			out.length = sa.length
			out.loop_mode = Animation.LOOP_LINEAR if ours in LOOP else Animation.LOOP_NONE
			var rt := {}
			var order: Array = m.keys(); order.sort()
			for i in order:
				rt[i] = out.add_track(Animation.TYPE_ROTATION_3D)
				out.track_set_path(rt[i], NodePath(skel_path + ":" + sk.get_bone_name(i)))
			var pt := out.add_track(Animation.TYPE_POSITION_3D)
			out.track_set_path(pt, NodePath(skel_path + ":hips"))
			var n := int(ceil(sa.length * FPS))
			var s_hips := src.find_bone("DEF-hips")
			var s_hips0: Vector3 = src_pose(src, sa, 0.0, tracks)[s_hips].origin
			for k in n + 1:
				var t: float = min(k / FPS, sa.length)
				var g := src_pose(src, sa, t, tracks)
				var tg := {}
				for i in sk.get_bone_count():
					var p := sk.get_bone_parent(i)
					var pg: Quaternion = Quaternion() if p < 0 else tg[p]
					if m.has(i):
						var s: int = m[i]
						var D: Quaternion = (g[s] as Transform3D).basis.get_rotation_quaternion() * (s_rest[s] as Transform3D).basis.get_rotation_quaternion().inverse()
						var Dt := Quaternion(M * Basis(D) * M.inverse())
						var G: Quaternion = (Dt * (fix[i] as Quaternion) * (t_rest[i] as Transform3D).basis.get_rotation_quaternion()).normalized()
						tg[i] = G
						out.rotation_track_insert_key(rt[i], t, (pg.inverse() * G).normalized())
					else:
						tg[i] = pg * sk.get_bone_rest(i).basis.get_rotation_quaternion()
				var dp: Vector3 = M * ((g[s_hips] as Transform3D).origin - (s_rest[s_hips] as Transform3D).origin) * ratio
				var drift: Vector3 = M * ((g[s_hips] as Transform3D).origin - s_hips0) * ratio
				dp -= Ct.z * drift.dot(Ct.z)   # in place: no forward drift, keep the bob and sway
				out.position_track_insert_key(pt, t, sk.get_bone_rest(hips).origin + dp)
			lib.add_animation(ours, out)
		var dst: String = OUT + String(f).get_file().get_basename() + ".res"
		print("BAKED ", dst, " ", lib.get_animation_list().size(), " clips, ", m.size(), " bones")
		ResourceSaver.save(lib, dst, ResourceSaver.FLAG_COMPRESS)
		root.free()
	src_root.free()
	quit()
