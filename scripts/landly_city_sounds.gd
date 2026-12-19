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
	# OWNER RULE (19 Dec 2026): no background noise (traffic, chatter, birds, crickets...) in the city.
	set_process(false)
	return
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
	_build_expansion_sounds(traffic, chatter, water, bird, neon)
	crickets = AudioStreamPlayer.new()
	crickets.bus = "Environment"   # background noise: follows the NOISE button / slider
	crickets.name = "NightCrickets"
	crickets.stream = _make(_crickets())
	crickets.volume_db = -80.0
	add_child(crickets)
	crickets.play()

## Batch-2 places (photos 9-18) and batch-3 places: each one sounds like itself.
func _build_expansion_sounds(traffic: AudioStream, chatter: AudioStream, water: AudioStream, bird: AudioStream, neon: AudioStream) -> void:
	var waves := _make(_waves())
	var gulls := _make(_gulls())
	var siren := _make(_siren())
	var radio := _make(_radio())
	var jet := _make(_jet())
	var horn := _make(_ship_horn())
	var shop := _make(_chatter(31))
	var beeps := _make(_monitor_beeps())
	# Transit Square: buses, traffic, Daily Mart crowd
	_spot("TransitTraffic", traffic, Vector3(8, 1, -205), -3.0, 55.0)
	_spot("DailyMartCrowd", shop, Vector3(-6, 1.2, -190), -5.0, 26.0)
	# Landly Avenue: shoppers and café terraces
	_spot("AvenueShoppers", chatter, Vector3(130, 1.2, -198), -4.0, 30.0)
	_spot("AvenueTraffic", traffic, Vector3(130, 1, -205), -7.0, 45.0)
	# Financial District: heavy traffic + plaza fountain
	_spot("FinancialTraffic", traffic, Vector3(215, 1, 8), -3.0, 60.0)
	_spot("PlazaFountain", water, Vector3(200, 1, 8), -9.0, 16.0)
	# Casino & Hotel: neon buzz, music and the crowd at the doors
	_spot("CasinoNeon", neon, Vector3(210, 3, 109), -3.0, 35.0)
	_spot("CasinoCrowd", chatter, Vector3(200, 1.2, 109), -6.0, 24.0)
	# Police Precinct 12: radio chatter and a short siren now and then
	_spot("PoliceRadio", radio, Vector3(226, 1.5, -113), -6.0, 25.0)
	_spot("PoliceSiren", siren, Vector3(226, 1.5, -100), -14.0, 60.0)
	# General Hospital: ambulance siren + monitor beeps by the emergency bays
	_spot("HospitalSiren", siren, Vector3(186, 1.5, -50), -12.0, 60.0)
	_spot("HospitalBeeps", beeps, Vector3(186, 1.5, -62), -12.0, 14.0)
	# College Library Square: fountain, students, café cups
	_spot("LibraryFountain", water, Vector3(-70, 1, 215), -6.0, 18.0)
	_spot("LibraryStudents", _make(_chatter(41)), Vector3(-60, 1.2, 210), -6.0, 26.0)
	# Airport: jet engines and the terminal crowd
	_spot("AirportJets", jet, Vector3(95, 3, 190), -2.0, 90.0)
	_spot("TerminalCrowd", chatter, Vector3(95, 1.2, 170), -6.0, 28.0)
	# Cargo Port: water slapping the quay, gulls, ship horn
	_spot("PortWater", water, Vector3(-150, 0.5, -215), -4.0, 45.0)
	_spot("PortGulls", gulls, Vector3(-150, 8, -205), -6.0, 45.0)
	_spot("PortHorn", horn, Vector3(-175, 4, -230), -6.0, 110.0)
	# Beachfront + marina: surf, gulls, boardwalk crowd
	for z in [-110.0, -60.0, -10.0]:
		birds.append(_spot("BeachGulls", gulls, Vector3(-225, 6, z), -6.0, 40.0))
		_spot("BeachWaves", waves, Vector3(-242, 0.5, z), -2.0, 50.0)
	_spot("BoardwalkCrowd", chatter, Vector3(-210, 1.2, -60), -5.0, 28.0)
	# Cliffside Estates: sea below + garden birds
	_spot("CliffSea", waves, Vector3(-240, 0.5, 190), -3.0, 55.0)
	birds.append(_spot("CliffBirds", bird, Vector3(-205, 8, 190), -6.0, 30.0))

## Dec 2026 photo batch 3 (scripts/landly_batch3.gd): stadium roar, Neon Strip music hum,
## harbour water/gulls/ship horn, rail yard rumble, park birds and kids, airport jets.
func build_batch3(airliner: Node3D = null, fire_engine: Node3D = null) -> void:
	return   # OWNER RULE (19 Dec 2026): no background noise in the city
	var traffic := _make(_traffic())
	var crowd := _make(_chatter(53))
	var water := _make(_water())
	var bird := _make(_birds())
	var neon := _make(_neon())
	var gulls := _make(_gulls())
	var horn := _make(_ship_horn())
	var jet := _make(_jet())
	var siren := _make(_siren())
	var rumble := _make(_monorail())
	_spot("StadiumCrowd", crowd, Vector3(362, 8, 205), 2.0, 110.0)
	_spot("StadiumGateCrowd", _make(_chatter(57)), Vector3(362, 1.2, 145), -4.0, 35.0)
	_spot("ParkwayTraffic", traffic, Vector3(290, 1, 0), -4.0, 55.0)
	_spot("ParkwayTrafficSouth", traffic, Vector3(290, 1, -250), -5.0, 55.0)
	_spot("HarbourRoadTraffic", traffic, Vector3(80, 1, -290), -5.0, 55.0)
	_spot("CityHallFountain", water, Vector3(345, 1, 72), -7.0, 18.0)
	_spot("CityHallPlaza", _make(_chatter(61)), Vector3(345, 1.2, 72), -7.0, 26.0)
	_spot("NeonStripMusic", neon, Vector3(362, 3, -100), 0.0, 60.0)
	_spot("NeonStripCrowd", _make(_chatter(67)), Vector3(362, 1.2, -100), -3.0, 40.0)
	_spot("HarbourWater", water, Vector3(-168, 0.5, -340), -3.0, 50.0)
	birds.append(_spot("HarbourGulls", gulls, Vector3(-160, 10, -330), -5.0, 55.0))
	_spot("HarbourHorn", horn, Vector3(-175, 5, -318), -4.0, 140.0)
	_spot("WaterfrontDiners", _make(_chatter(71)), Vector3(-130, 1.2, -396), -5.0, 28.0)
	_spot("RailYardRumble", rumble, Vector3(80, 1, -323), -2.0, 70.0)
	birds.append(_spot("ParkBirds", bird, Vector3(218, 8, -362), -4.0, 55.0))
	_spot("ParkLake", water, Vector3(210, 0.5, -360), -9.0, 25.0)
	_spot("Playground", _make(_chatter(73)), Vector3(248, 1.2, -388), -5.0, 28.0)
	_spot("TerminalKerb", _make(_chatter(79)), Vector3(316, 1.2, -330), -5.0, 35.0)
	_spot("ApronJets", jet, Vector3(364, 3, -330), -6.0, 80.0)
	if airliner != null:
		var ap := _spot("AirlinerEngines", jet, Vector3.ZERO, 2.0, 160.0)
		ap.reparent(airliner, false)
		ap.position = Vector3.ZERO
	if fire_engine != null:
		var fp := _spot("FireEngineSiren", siren, Vector3.ZERO, -6.0, 70.0)
		fp.reparent(fire_engine, false)
		fp.position = Vector3(0, 2, 0)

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
	p.bus = "Environment"   # background noise: follows the NOISE button / slider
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

## surf: slow swells of filtered noise
static func _waves() -> PackedFloat32Array:
	var out := PackedFloat32Array(); out.resize(_n())
	var rng := RandomNumberGenerator.new(); rng.seed = 17
	var lp := 0.0
	for i in out.size():
		var t := float(i) / RATE
		lp += (rng.randf_range(-1, 1) - lp) * 0.06
		var sw := pow(0.5 + 0.5 * sin(TAU * t / LOOP_S - PI * 0.5), 2.0)
		out[i] = lp * (0.25 + 1.1 * sw)
	return out

static func _gulls() -> PackedFloat32Array:
	var out := PackedFloat32Array(); out.resize(_n())
	var rng := RandomNumberGenerator.new(); rng.seed = 19
	for k in 4:
		var at := rng.randi_range(0, out.size() - 12000)
		for nn in 3:
			var st := at + nn * 3500
			var ph := 0.0
			for j in 3000:
				var x := float(j) / 3000.0
				var f := 1500.0 - 700.0 * x + 120.0 * sin(TAU * 18.0 * x)
				ph += TAU * f / RATE
				out[st + j] += 0.22 * (sin(ph) + 0.3 * sin(ph * 2.0)) * sin(PI * x)
	return out

## a short two-tone siren burst in the middle of the loop, quiet otherwise
static func _siren() -> PackedFloat32Array:
	var out := PackedFloat32Array(); out.resize(_n())
	var ph := 0.0
	for i in out.size():
		var t := float(i) / RATE
		var on := 1.0 if t > 1.0 and t < 3.2 else 0.0
		var f := 760.0 if fmod(t, 0.6) < 0.3 else 980.0
		ph += TAU * f / RATE
		out[i] = 0.3 * on * (sin(ph) + 0.25 * sin(ph * 3.0))
	return out

## police radio: crackle + clipped voice bursts
static func _radio() -> PackedFloat32Array:
	var out := PackedFloat32Array(); out.resize(_n())
	var rng := RandomNumberGenerator.new(); rng.seed = 23
	var a := 0.0
	for i in out.size():
		var t := float(i) / RATE
		var w := rng.randf_range(-1, 1)
		a += (w - a) * 0.5
		var talk := 1.0 if fmod(t, 2.0) < 1.1 else 0.0
		var syl := maxf(0.0, sin(TAU * 5.5 * t))
		out[i] = clampf((w - a) * talk * syl * 0.9, -0.35, 0.35) + 0.02 * w
	return out

static func _jet() -> PackedFloat32Array:
	var out := PackedFloat32Array(); out.resize(_n())
	var rng := RandomNumberGenerator.new(); rng.seed = 29
	var lp := 0.0
	for i in out.size():
		var t := float(i) / RATE
		var w := rng.randf_range(-1, 1)
		lp += (w - lp) * 0.2
		var sw := 0.6 + 0.4 * sin(TAU * t / LOOP_S)
		out[i] = (lp * 0.5 + 0.06 * sin(TAU * 3100.0 * t)) * sw
	return out

static func _ship_horn() -> PackedFloat32Array:
	var out := PackedFloat32Array(); out.resize(_n())
	for i in out.size():
		var t := float(i) / RATE
		var env := clampf(t * 4.0, 0.0, 1.0) * clampf((2.6 - t) * 4.0, 0.0, 1.0)
		out[i] = 0.35 * env * (sin(TAU * 98.0 * t) + 0.5 * sin(TAU * 196.0 * t) + 0.25 * sin(TAU * 147.0 * t))
	return out

static func _monitor_beeps() -> PackedFloat32Array:
	var out := PackedFloat32Array(); out.resize(_n())
	for i in out.size():
		var t := float(i) / RATE
		var on := 1.0 if fmod(t, 1.0) < 0.12 else 0.0
		out[i] = 0.2 * on * sin(TAU * 1000.0 * t)
	return out
