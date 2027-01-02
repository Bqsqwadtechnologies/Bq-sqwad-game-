extends RefCounted
class_name BQCatwalk
## Builds a "catwalk" clip for the female heroes (Ella, Goodshina, Star) from their own "walk" clip:
## hips sway and swing with each step, the chest counter-rotates, the feet cross toward one line and the
## arms swing a little closer to the body. Generated at load time, so the hero GLBs stay untouched.

## Star walks with Mixamo motion capture (female walk), so she needs no generated sway.
const FEMALE_HEROES := ["ella", "goodshina"]
const FPS := 30.0
## Tunables (degrees / metres)
const HIP_YAW := 9.0
const HIP_ROLL := 5.0
const CHEST_YAW := -6.0
const LEG_CROSS := -7.0
const ARM_IN := 5.0
const HIP_SHIFT := 0.03

static func wants_catwalk(hero_id: String) -> bool:
	return hero_id in FEMALE_HEROES

static func _track(anim: Animation, bone: String, type: int) -> int:
	for i in anim.get_track_count():
		if anim.track_get_type(i) == type and String(anim.track_get_path(i)).ends_with(":" + bone):
			return i
	return -1

## Returns true when the clip exists (built now or earlier).
static func build(player: AnimationPlayer) -> bool:
	if player == null or not player.has_animation("walk"):
		return false
	if player.has_animation("catwalk"):
		return true
	var walk := player.get_animation("walk")
	# walk clips may be imported COMPRESSED (phone pass, Jan 2027): compressed tracks can be read but not edited,
	# so the catwalk is built on an uncompressed, resampled copy.
	var anim := _editable_copy(walk)
	anim.loop_mode = Animation.LOOP_LINEAR
	var clip_len := anim.length
	if clip_len <= 0.05:
		return false
	var thigh_l := _track(walk, "thigh.L", Animation.TYPE_ROTATION_3D)
	if thigh_l < 0:
		return false
	# Step phase s(t) in [-1, 1] from how far the left thigh swings
	var frames := int(ceil(clip_len * FPS)) + 1
	var swings: Array[float] = []
	var lo := INF
	var hi := -INF
	for f in frames:
		var t := minf(clip_len, f / FPS)
		var q: Quaternion = walk.rotation_track_interpolate(thigh_l, t)
		var x := Basis(q).get_euler().x
		swings.append(x)
		lo = minf(lo, x)
		hi = maxf(hi, x)
	var mid := (lo + hi) * 0.5
	var amp := maxf(0.001, (hi - lo) * 0.5)
	var phase: Array[float] = []
	for x in swings:
		phase.append(clampf((x - mid) / amp, -1.0, 1.0))
	_bake_rot(anim, walk, "hips", frames, func(i: int) -> Quaternion:
		var s: float = phase[i]
		return Quaternion(Vector3.UP, deg_to_rad(HIP_YAW * s)) * Quaternion(Vector3.FORWARD, deg_to_rad(HIP_ROLL * s)))
	_bake_rot(anim, walk, "chest", frames, func(i: int) -> Quaternion:
		return Quaternion(Vector3.UP, deg_to_rad(CHEST_YAW * phase[i])))
	_bake_rot(anim, walk, "thigh.L", frames, func(_i: int) -> Quaternion:
		return Quaternion(Vector3.FORWARD, deg_to_rad(-LEG_CROSS)))
	_bake_rot(anim, walk, "thigh.R", frames, func(_i: int) -> Quaternion:
		return Quaternion(Vector3.FORWARD, deg_to_rad(LEG_CROSS)))
	_bake_rot(anim, walk, "upper_arm.L", frames, func(_i: int) -> Quaternion:
		return Quaternion(Vector3.FORWARD, deg_to_rad(ARM_IN)))
	_bake_rot(anim, walk, "upper_arm.R", frames, func(_i: int) -> Quaternion:
		return Quaternion(Vector3.FORWARD, deg_to_rad(-ARM_IN)))
	var hp := _track(anim, "hips", Animation.TYPE_POSITION_3D)
	if hp >= 0:
		var src := _track(walk, "hips", Animation.TYPE_POSITION_3D)
		var keys: Array[Vector3] = []
		for f in frames:
			keys.append(walk.position_track_interpolate(src, minf(clip_len, f / FPS)) + Vector3(HIP_SHIFT * phase[f], 0.0, 0.0))
		while anim.track_get_key_count(hp) > 0:
			anim.track_remove_key(hp, 0)
		for f in frames:
			anim.position_track_insert_key(hp, minf(clip_len, f / FPS), keys[f])
	var lib := player.get_animation_library("")
	if lib == null:
		lib = AnimationLibrary.new()
		player.add_animation_library("", lib)
	lib.add_animation("catwalk", anim)
	return true

static func _bake_rot(anim: Animation, walk: Animation, bone: String, frames: int, extra: Callable) -> void:
	var dst := _track(anim, bone, Animation.TYPE_ROTATION_3D)
	var src := _track(walk, bone, Animation.TYPE_ROTATION_3D)
	if dst < 0 or src < 0:
		return
	var clip_len := walk.length
	var keys: Array[Quaternion] = []
	for f in frames:
		var q: Quaternion = walk.rotation_track_interpolate(src, minf(clip_len, f / FPS))
		keys.append((q * (extra.call(f) as Quaternion)).normalized())
	while anim.track_get_key_count(dst) > 0:
		anim.track_remove_key(dst, 0)
	for f in frames:
		anim.rotation_track_insert_key(dst, minf(clip_len, f / FPS), keys[f])

## An editable (uncompressed) copy of `src`: compressed tracks are resampled at FPS, the rest duplicated.
static func _editable_copy(src: Animation) -> Animation:
	var compressed := false
	for i in src.get_track_count():
		if src.track_is_compressed(i):
			compressed = true
			break
	if not compressed:
		return src.duplicate(true) as Animation
	var out := Animation.new()
	out.length = src.length
	out.loop_mode = src.loop_mode
	var frames := int(ceil(src.length * FPS)) + 1
	for i in src.get_track_count():
		var ty := src.track_get_type(i)
		if ty not in [Animation.TYPE_ROTATION_3D, Animation.TYPE_POSITION_3D, Animation.TYPE_SCALE_3D]:
			continue
		var j := out.add_track(ty)
		out.track_set_path(j, src.track_get_path(i))
		out.track_set_interpolation_type(j, Animation.INTERPOLATION_LINEAR)
		for f in frames:
			var tt := minf(src.length, f / FPS)
			match ty:
				Animation.TYPE_ROTATION_3D:
					out.rotation_track_insert_key(j, tt, src.rotation_track_interpolate(i, tt))
				Animation.TYPE_POSITION_3D:
					out.position_track_insert_key(j, tt, src.position_track_interpolate(i, tt))
				Animation.TYPE_SCALE_3D:
					out.scale_track_insert_key(j, tt, src.scale_track_interpolate(i, tt))
	return out
