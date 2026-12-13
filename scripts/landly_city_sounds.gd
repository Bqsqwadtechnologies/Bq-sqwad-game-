extends Node3D
class_name BQCitySounds
## Location sounds for the live Landly City (no audio files needed: every loop is generated
## once at start as a short AudioStreamWAV and played by 3D players placed at the real spots).
##  * traffic hum along the boulevard and avenue      * monorail hum riding on the train
##  * water + fountain at the waterfront and the arch * café chatter + cups on Café Row
##  * birds in the villas (day)  / crickets everywhere at night (follows BQDayNight)
##  * neon buzz + showroom music at Landly Auto        * students' murmur at the college
## Volumes fade with distance (AudioStreamPlayer3D attenuation), so each place sounds like itself.

const RATE := 22050
const LOOP_S := 4.0

var day_night: Node = null
var players := {}          # name -> AudioStreamPlayer3D
var crickets: AudioStreamPlayer
var birds: Array[AudioStreamPlayer3D] = []

func build(p_day_night: Node, train: Node3D, flyers: Array = []) -> void:
	name = "LandlyCitySounds"
	day_night = p_day_night
	var traffic := _make(_traffic())
	var chatter := _make(_chatter(11))
	var water := _make(_water())
	var bird := _make(_birds())
	var neon := _make(_neon())
	var hum := _make(_monorail())
	for p in [Vector3(-60, 1, 0), Vector3(0, 1, 0), Vector3(60, 1, 0), Vector3(0, 1, -60), Vector3(0, 1, 60)]:
		_spot("Traffic", traffic, p, -6.0, 45.0)
	_spot("CafeChatter", chatter, Vector3(40, 1.2, 12.5), -4.0, 22.0)
	_spot("CollegeMurmur", _make(_chatter(23)), Vector3(-76, 1.2, -40), -8.0, 20.0)
	_spot("Waterfront", water, Vector3(-112, 0.5, -142), -3.0, 40.0)
	_spot("ArchFountain", water, Vector3(-112, 1.0, -99), -9.0, 14.0)
	_spot("GateCrowd", chatter, Vector3(0, 1.2, -94), -10.0, 18.0)
	_spot("LandlyAutoNeon", neon, Vector3(110, 3.0, -126), -6.0, 25.0)
	for z in [40.0, 90.0, 125.0]:
		birds.append(_spot("VillaBirds", bird, Vector3(-101, 6, z), -6.0, 30.0))
	if train != null:
		var tp := _spot("MonorailHum", hum, Vector3.ZERO, -2.0, 40.0)
		tp.reparent(train, false)
		tp.position = Vector3.ZERO
	var rotor := _make(_rotor())
	for f in flyers:
		if f is Node3D:
			var fp := _spot("Engine_" + (f as Node3D).name, rotor, Vector3.ZERO, 0.0, 70.0)
			fp.reparent(f, false)
			fp.position = Vector3.ZERO
	crickets = AudioStreamPlayer.new()
	crickets.name = "NightCrickets"
	crickets.stream = _make(_crickets())
	crickets.volume_db = -80.0
	add_child(crickets)
	crickets.play()

func _process(_delta: float) -> void:
	var night := 0.0
	if day_night != null and "night" in day_night:
		night = float(day_night.night)
	if crickets != null:
		crickets.volume_db = lerpf(-60.0, -16.0, night)
	for b in birds:
		b.volume_db = lerpf(-6.0, -60.0, night)

func _spot(n: String, stream: AudioStream, pos: Vector3, vol: float, dist: float) -> AudioStreamPlayer3D:
	var p := AudioStreamPlayer3D.new()
	p.name = n
	p.stream = stream
	p.position = pos
	p.volume_db = vol
	p.max_distance = dist
	p.unit_size = dist * 0.25
	p.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
	add_child(p)
	if is_inside_tree():
		p.play()
	else:
		p.autoplay = true
	players[n] = p
	return p

static func _make(samples: PackedFloat32Array) -> AudioStreamWAV:
	var data := PackedByteArray()
	data.resize(samples.size() * 2)
	for i in samples.size():
		data.encode_s16(i * 2, int(clampf(samples[i], -1.0, 1.0) * 32000.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.stereo = false
	w.data = data
	w.loop_mode = AudioStreamWAV.LOOP_FORWARD
	w.loop_begin = 0
	w.loop_end = samples.size()
	return w

static func _n() -> int:
	return int(RATE * LOOP_S)

## low rumble + tyre hiss + passing-car swells (loop-safe: whole-cycle sines)
static func _traffic() -> PackedFloat32Array:
	var out := PackedFloat32Array(); out.resize(_n())
	var rng := RandomNumberGenerator.new(); rng.seed = 7
	var lp := 0.0
	for i in out.size():
		var t := float(i) / RATE
		lp += (rng.randf_range(-1, 1) - lp) * 0.04
		var swell := 0.5 + 0.5 * sin(TAU * t / LOOP_S) * sin(TAU * 2.0 * t / LOOP_S)
		out[i] = lp * (0.6 + 0.6 * swell) + 0.12 * sin(TAU * 45.0 * t) * swell
	return out

static func _water() -> PackedFloat32Array:
	var out := PackedFloat32Array(); out.resize(_n())
	var rng := RandomNumberGenerator.new(); rng.seed = 3
	var lp := 0.0
	var hp := 0.0
	for i in out.size():
		var t := float(i) / RATE
		var w := rng.randf_range(-1, 1)
		lp += (w - lp) * 0.15
		hp = w - lp
		var wave := 0.55 + 0.45 * sin(TAU * t / LOOP_S * 2.0)
		out[i] = (lp * 0.5 + hp * 0.15) * wave
	return out

## murmur: band-limited noise with syllable-rate envelopes + occasional cup clinks
static func _chatter(seed_i: int) -> PackedFloat32Array:
	var out := PackedFloat32Array(); out.resize(_n())
	var rng := RandomNumberGenerator.new(); rng.seed = seed_i
	var a := 0.0
	var b := 0.0
	for i in out.size():
		var t := float(i) / RATE
		var w := rng.randf_range(-1, 1)
		a += (w - a) * 0.25
		b += (a - b) * 0.25
		var env := 0.0
		for v in 4:
			env += maxf(0.0, sin(TAU * t * (3.0 + v * 0.75) / 1.0 + v * 1.7))
		var voice := (a - b) * env * 0.5 + 0.08 * sin(TAU * (180.0 + 40.0 * sin(TAU * t * 0.5)) * t) * env * 0.3
		out[i] = voice
	for k in 5:
		var at := rng.randi_range(0, out.size() - 3000)
		for j in 2500:
			out[at + j] += 0.25 * sin(TAU * 2800.0 * j / RATE) * exp(-float(j) / 300.0)
	return out

static func _birds() -> PackedFloat32Array:
	var out := PackedFloat32Array(); out.resize(_n())
	var rng := RandomNumberGenerator.new(); rng.seed = 5
	for k in 9:
		var at := rng.randi_range(0, out.size() - 6000)
		var f0 := rng.randf_range(2600.0, 4200.0)
		var notes := rng.randi_range(2, 4)
		for nn in notes:
			var st := at + nn * 1600
			var ph := 0.0
			for j in 1300:
				var x := float(j) / 1300.0
				var f := f0 + 900.0 * sin(PI * x) + nn * 120.0
				ph += TAU * f / RATE
				out[st + j] += 0.3 * sin(ph) * sin(PI * x)
	return out

static func _crickets() -> PackedFloat32Array:
	var out := PackedFloat32Array(); out.resize(_n())
	for i in out.size():
		var t := float(i) / RATE
		var chirp := maxf(0.0, sin(TAU * 30.0 * t)) * (1.0 if fmod(t, 1.0) < 0.45 else 0.0)
		var chirp2 := maxf(0.0, sin(TAU * 28.0 * t + 1.0)) * (1.0 if fmod(t + 0.5, 1.25) < 0.4 else 0.0)
		out[i] = 0.18 * sin(TAU * 4400.0 * t) * chirp + 0.12 * sin(TAU * 4900.0 * t) * chirp2
	return out

static func _neon() -> PackedFloat32Array:
	var out := PackedFloat32Array(); out.resize(_n())
	for i in out.size():
		var t := float(i) / RATE
		var hum := 0.15 * sin(TAU * 100.0 * t) + 0.06 * sin(TAU * 200.0 * t)
		var beat := fmod(t * 2.0, 1.0)
		var kick := 0.5 * sin(TAU * (50.0 + 70.0 * exp(-beat * 30.0)) * beat) * exp(-beat * 9.0)
		var chord := 0.06 * (sin(TAU * 220.0 * t) + sin(TAU * 277.18 * t) + sin(TAU * 329.63 * t)) * (0.6 + 0.4 * sin(TAU * t / LOOP_S))
		out[i] = hum + kick + chord
	return out

## helicopter blade thump / jet whine (rotor pulses + filtered noise)
static func _rotor() -> PackedFloat32Array:
	var out := PackedFloat32Array(); out.resize(_n())
	var rng := RandomNumberGenerator.new(); rng.seed = 13
	var lp := 0.0
	for i in out.size():
		var t := float(i) / RATE
		lp += (rng.randf_range(-1, 1) - lp) * 0.1
		var thump := pow(maxf(0.0, sin(TAU * 6.0 * t)), 8.0)
		out[i] = lp * (0.25 + 0.6 * thump) + 0.05 * sin(TAU * 1200.0 * t)
	return out

static func _monorail() -> PackedFloat32Array:
	var out := PackedFloat32Array(); out.resize(_n())
	var rng := RandomNumberGenerator.new(); rng.seed = 9
	var lp := 0.0
	for i in out.size():
		var t := float(i) / RATE
		lp += (rng.randf_range(-1, 1) - lp) * 0.08
		out[i] = 0.18 * sin(TAU * 220.0 * t) + 0.1 * sin(TAU * 330.0 * t) + lp * 0.5
	return out
