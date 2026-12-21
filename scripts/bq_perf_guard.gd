extends Node
## BQPerfGuard (autoload): ANTI-HANG / SMOOTH-FRAME GUARD for phones.
## Watches the real frame rate once a second. When a phone can't keep up (a busy fight, many cars, a cheap
## GPU) it lowers the 3D render resolution a step at a time (FSR keeps it sharp), and at the bottom step turns
## off sun shadows; when frames are smooth again for a while it climbs back up to the player's own setting
## (Settings > Graphics sets the ceiling — this guard never goes above it).
## On by default on phones and the web; PC only when `force` is set (tests).
const CHECK_EVERY := 1.0
const SLOW_SECONDS := 3        # this many slow seconds in a row -> one step down
const FAST_SECONDS := 12       # this many smooth seconds in a row -> one step up
const STEP_DOWN := 0.08
const STEP_UP := 0.05
const MIN_SCALE := 0.5
const SHADOW_OFF_AT := 0.55

var enabled := true
var force := false
var ceiling := 1.0
var scale := 1.0
var shadows_cut := false
var _last_set := -1.0
var _slow := 0
var _fast := 0
var _t := 0.0
var _hitches := 0              # frames longer than 250 ms (counted for the FPS overlay / crash report)

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS

func active() -> bool:
	return enabled and (force or OS.has_feature("mobile") or OS.has_feature("web"))

## Frames per second the phone should hold: 85 % of the cap (30 / 60), or 50 when uncapped.
static func target_fps() -> float:
	var cap := Engine.max_fps
	return 0.85 * float(cap) if cap > 0 else 50.0

func _process(delta: float) -> void:
	if delta > 0.25:
		_hitches += 1
	if not active():
		return
	_t += delta
	if _t < CHECK_EVERY:
		return
	_t = 0.0
	feed(Engine.get_frames_per_second())

## One reading (frames per second). Public so tests can drive it.
func feed(fps: float) -> void:
	var vp := get_viewport()
	if vp == null:
		return
	# the player (Settings) changed the resolution: that is the new ceiling
	if not is_equal_approx(vp.scaling_3d_scale, _last_set):
		ceiling = vp.scaling_3d_scale
		scale = ceiling
		_last_set = ceiling
		_slow = 0
		_fast = 0
		if shadows_cut:
			_set_shadows(true)
	var goal := target_fps()
	if fps < goal * 0.8:
		_slow += 1
		_fast = 0
	elif fps >= goal * 0.97:
		_fast += 1
		_slow = 0
	else:
		_slow = 0
		_fast = 0
	if _slow >= SLOW_SECONDS and scale > MIN_SCALE + 0.001:
		_slow = 0
		_apply(maxf(MIN_SCALE, scale - STEP_DOWN))
	elif _fast >= FAST_SECONDS and scale < ceiling - 0.001:
		_fast = 0
		_apply(minf(ceiling, scale + STEP_UP))

func _apply(s: float) -> void:
	scale = s
	var vp := get_viewport()
	vp.scaling_3d_scale = s
	_last_set = vp.scaling_3d_scale
	var want_cut := s <= SHADOW_OFF_AT + 0.001
	if want_cut != shadows_cut:
		_set_shadows(not want_cut)

func _set_shadows(on: bool) -> void:
	shadows_cut = not on
	if not is_inside_tree():
		return
	for n in get_tree().root.find_children("*", "DirectionalLight3D", true, false):
		var sun := n as DirectionalLight3D
		if on:
			if sun.has_meta("bq_guard_shadow"):
				sun.shadow_enabled = bool(sun.get_meta("bq_guard_shadow"))
				sun.remove_meta("bq_guard_shadow")
		elif not sun.has_meta("bq_guard_shadow"):
			sun.set_meta("bq_guard_shadow", sun.shadow_enabled)
			sun.shadow_enabled = false

func hitches() -> int:
	return _hitches
