extends Node3D
class_name BQTv
## A real, switched-on television for homes, offices and public rooms. The picture is a small SubViewport
## drawn onto the screen of assets/world/interiors/kit/tv.glb, so every TV plays its own programme:
##   LANDLY NEWS  - live city pictures (the owner's Landly City photos) with headlines and a ticker
##   BQ SPORTS    - a football match with moving players, ball, score and stadium crowd sound
##   BQ MUSIC     - the BQ Squad song video (assets/world/interiors/tv/bq_music_video.ogv) with sound
##   CARTOONS     - bouncing cartoon friends
##   WEATHER      - the Landly weather map
## The ACTION button near a TV says CHANGE CHANNEL (scripts/landly_homes.gd).

const TV_GLB := "res://assets/world/interiors/kit/tv.glb"
const PHOTO_DIR := "res://assets/world/interiors/tv/"
const MUSIC_VIDEO := "res://assets/world/interiors/tv/bq_music_video.ogv"
const CROWD := "res://assets/audio/places/stadium_crowd.ogg"
const CHANNELS := ["LANDLY NEWS", "BQ SPORTS", "BQ MUSIC", "CARTOONS", "WEATHER"]

var channel := 0
var scale_m := 1.0
var viewport: SubViewport
var program: Control
var video: VideoStreamPlayer
var crowd: AudioStreamPlayer3D
var screen: MeshInstance3D
var _glow: OmniLight3D

static var _photos: Array = []

func setup(start_channel := -1, size_scale := 1.0) -> BQTv:
	scale_m = size_scale
	channel = start_channel if start_channel >= 0 else randi() % 4
	return self

func _ready() -> void:
	add_to_group("bq_tvs")
	var packed := load(TV_GLB) as PackedScene
	if packed == null:
		return
	var body := packed.instantiate() as Node3D
	body.scale = Vector3.ONE * scale_m
	add_child(body)
	BQHomeKit.apply_materials(body)
	screen = body.find_child("Screen", true, false) as MeshInstance3D
	viewport = SubViewport.new()
	viewport.size = Vector2i(512, 288)
	viewport.disable_3d = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(viewport)
	program = Program.new()
	program.tv = self
	program.size = Vector2(512, 288)
	viewport.add_child(program)
	if screen != null:
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_texture = viewport.get_texture()
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR
		screen.material_override = m
	_glow = OmniLight3D.new()
	_glow.position = Vector3(0, 0.42 * scale_m, 0.8)
	_glow.omni_range = 3.5 * scale_m
	_glow.light_energy = 0.35
	add_child(_glow)
	crowd = AudioStreamPlayer3D.new()
	crowd.bus = "Environment"   # background noise: follows the NOISE button / slider
	crowd.unit_size = 3.0
	crowd.volume_db = -16.0
	crowd.position = Vector3(0, 0.4, 0.2)
	add_child(crowd)
	_load_photos()
	set_channel(channel)

static func _load_photos() -> void:
	if not _photos.is_empty():
		return
	for i in 15:
		var p := PHOTO_DIR + "landly_%02d.jpg" % i
		if ResourceLoader.exists(p):
			_photos.append(load(p))

func channel_name() -> String:
	return CHANNELS[channel]

func next_channel() -> String:
	set_channel((channel + 1) % CHANNELS.size())
	return channel_name()

func set_channel(c: int) -> void:
	channel = c
	if program != null:
		program.t0 = Time.get_ticks_msec() / 1000.0
		program.banner = 2.5
	# the music video only plays on BQ MUSIC
	if channel == 2:
		if video == null and ResourceLoader.exists(MUSIC_VIDEO) and DisplayServer.get_name() != "headless":
			video = VideoStreamPlayer.new()
			video.stream = load(MUSIC_VIDEO)
			video.loop = true
			video.volume_db = -11.0
			video.expand = true
			video.visible = false        # drawn by the programme (centred, with a soft background)
			program.add_child(video)
		if video != null:
			video.play()
	elif video != null:
		video.stop()
	if crowd != null:
		if channel == 1 and ResourceLoader.exists(CROWD):
			var st = load(CROWD)
			if st is AudioStreamOggVorbis:
				(st as AudioStreamOggVorbis).loop = true
			crowd.stream = st
			crowd.play()
		else:
			crowd.stop()

func _process(_d: float) -> void:
	if _glow != null:
		var tint: Color = [Color(0.4, 0.6, 1.0), Color(0.4, 1.0, 0.5), Color(1.0, 0.5, 0.9), Color(1.0, 0.9, 0.4), Color(0.5, 0.8, 1.0)][channel]
		_glow.light_color = tint
		_glow.light_energy = 0.3 + 0.08 * sin(Time.get_ticks_msec() / 300.0)

# ======================================================================= the picture
class Program extends Control:
	var tv: BQTv
	var t0 := 0.0
	var banner := 0.0
	var font: Font = ThemeDB.fallback_font
	const HEAD := ["BQ SQUAD SAVES HARBOUR DISTRICT", "NEW SKY TRAIN LINE OPENS IN LANDLY", "ELLA UNVEILS DRONE NETWORK FOR CITY SAFETY",
		"LANDLY FC TOP OF THE LEAGUE", "CLIFFSIDE ESTATES: HOMES SELL OUT IN A DAY", "POLICE THANK HEROES AFTER DOWNTOWN RESCUE",
		"AIRPORT WELCOMES ONE MILLIONTH VISITOR", "BEACHFRONT FESTIVAL THIS WEEKEND"]

	func _process(delta: float) -> void:
		banner = maxf(0.0, banner - delta)
		queue_redraw()

	func _draw() -> void:
		var t := Time.get_ticks_msec() / 1000.0 - t0
		var W := size.x
		var H := size.y
		match tv.channel:
			0: _news(t, W, H)
			1: _sports(t, W, H)
			2: _music(t, W, H)
			3: _cartoon(t, W, H)
			_: _weather(t, W, H)
		# channel banner after switching
		if banner > 0.0:
			var a := clampf(banner, 0.0, 1.0)
			draw_rect(Rect2(W - 190, 14, 176, 40), Color(0, 0, 0, 0.6 * a))
			draw_string(font, Vector2(W - 180, 42), "%d  %s" % [tv.channel + 1, tv.channel_name()], HORIZONTAL_ALIGNMENT_LEFT, 170, 20, Color(1, 1, 1, a))

	func _photo(t: float, W: float, H: float, period := 7.0) -> void:
		if BQTv._photos.is_empty():
			draw_rect(Rect2(0, 0, W, H), Color(0.1, 0.2, 0.35))
			return
		var i := int(t / period) % BQTv._photos.size()
		var tex: Texture2D = BQTv._photos[i]
		var f := fmod(t, period) / period
		var z := 1.0 + 0.12 * f            # slow Ken Burns push-in
		var ts := tex.get_size()
		var src := Rect2(ts * (1.0 - 1.0 / z) * Vector2(0.5 + 0.3 * sin(i * 1.7), 0.5), ts / z)
		draw_texture_rect_region(tex, Rect2(0, 0, W, H), src)
		if f > 0.92:     # cross-fade to black between shots
			draw_rect(Rect2(0, 0, W, H), Color(0, 0, 0, (f - 0.92) / 0.08 * 0.7))

	func _news(t: float, W: float, H: float) -> void:
		_photo(t, W, H)
		draw_rect(Rect2(14, 14, 132, 30), Color(0.8, 0.05, 0.08))
		draw_string(font, Vector2(22, 36), "LANDLY NEWS", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color.WHITE)
		draw_rect(Rect2(150, 14, 54, 30), Color(1, 1, 1, 0.9))
		draw_string(font, Vector2(158, 36), "LIVE", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(0.8, 0.05, 0.08))
		draw_rect(Rect2(0, H - 74, W, 44), Color(0.05, 0.1, 0.25, 0.92))
		draw_rect(Rect2(0, H - 74, 8, 44), Color(0.8, 0.05, 0.08))
		draw_string(font, Vector2(18, H - 44), HEAD[int(t / 7.0) % HEAD.size()], HORIZONTAL_ALIGNMENT_LEFT, W - 30, 20, Color.WHITE)
		draw_rect(Rect2(0, H - 30, W, 30), Color(0.95, 0.95, 0.95))
		var tick := "   •   ".join(HEAD)
		var x := W - fmod(t * 70.0, 2400.0)
		draw_string(font, Vector2(x, H - 9), tick, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(0.1, 0.1, 0.15))
		var tm := Time.get_time_dict_from_system()
		draw_string(font, Vector2(W - 70, 36), "%02d:%02d" % [tm.hour, tm.minute], HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color.WHITE)

	func _sports(t: float, W: float, H: float) -> void:
		# broadcast camera view of the pitch: stripes in perspective
		draw_rect(Rect2(0, 0, W, H * 0.22), Color(0.12, 0.13, 0.18))
		for i in 40:   # crowd
			draw_circle(Vector2(fmod(i * 37.0, W), H * 0.05 + (i % 4) * 14.0), 6, Color.from_hsv(fmod(i * 0.13, 1.0), 0.6, 0.6 + 0.3 * sin(t * 3.0 + i)))
		var top := H * 0.22
		for s in 10:
			var y0 := top + (H - top) * pow(s / 10.0, 1.4)
			var y1 := top + (H - top) * pow((s + 1) / 10.0, 1.4)
			draw_rect(Rect2(0, y0, W, y1 - y0 + 1), Color(0.18, 0.52, 0.2) if s % 2 == 0 else Color(0.15, 0.45, 0.17))
		draw_line(Vector2(W * 0.5, top), Vector2(W * 0.5, H), Color(1, 1, 1, 0.8), 2)
		draw_arc(Vector2(W * 0.5, top + (H - top) * 0.45), 46, 0, TAU, 40, Color(1, 1, 1, 0.8), 2)
		var ball := Vector2(W * 0.5 + sin(t * 0.7) * W * 0.32, top + (H - top) * (0.45 + 0.3 * sin(t * 1.1)))
		for i in 18:
			var home := i < 9
			var base := Vector2(W * (0.1 + 0.8 * fmod(i * 0.37, 1.0)), top + (H - top) * (0.15 + 0.75 * fmod(i * 0.61, 1.0)))
			var p := base.lerp(ball, 0.25 + 0.1 * sin(t + i)) + Vector2(sin(t * 1.3 + i), cos(t * 1.1 + i * 2.0)) * 12.0
			var sc := 0.6 + 0.6 * (p.y - top) / (H - top)
			draw_rect(Rect2(p - Vector2(4, 14) * sc, Vector2(8, 14) * sc), Color(0.85, 0.1, 0.1) if home else Color.WHITE)
			draw_circle(p - Vector2(0, 17) * sc, 3.6 * sc, Color(0.35, 0.22, 0.14))
		draw_circle(ball, 4, Color.WHITE)
		draw_rect(Rect2(14, 14, 250, 30), Color(0.05, 0.05, 0.1, 0.85))
		var mins := 23 + int(t / 2.0) % 67
		var gh := 2 + int(t / 40.0) % 2
		draw_string(font, Vector2(22, 36), "LANDLY FC  %d - 1  HARBOUR UTD   %d'" % [gh, mins], HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color.WHITE)
		draw_string(font, Vector2(W - 120, H - 14), "BQ SPORTS", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(1, 1, 1, 0.8))

	func _music(t: float, W: float, H: float) -> void:
		var v := tv.video
		var tex: Texture2D = v.get_video_texture() if v != null else null
		if tex != null and tex.get_width() > 0:
			draw_texture_rect(tex, Rect2(-W * 0.1, -H * 0.6, W * 1.2, H * 2.2), false, Color(0.35, 0.35, 0.4))   # soft background
			var ts := tex.get_size()
			var w := H * ts.x / ts.y
			draw_texture_rect(tex, Rect2((W - w) * 0.5, 0, w, H), false)
		else:
			draw_rect(Rect2(0, 0, W, H), Color(0.08, 0.03, 0.12))
			for i in 32:
				var h := (0.3 + 0.7 * absf(sin(t * (2.0 + i * 0.13) + i))) * H * 0.6
				draw_rect(Rect2(10 + i * (W - 20) / 32.0, H - 40 - h, (W - 20) / 32.0 - 3, h), Color.from_hsv(fmod(i / 32.0 + t * 0.05, 1.0), 0.8, 1.0))
		draw_string(font, Vector2(16, H - 16), "BQ MUSIC  •  BQ Squad Theme", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(1, 1, 1, 0.85))

	func _cartoon(t: float, W: float, H: float) -> void:
		draw_rect(Rect2(0, 0, W, H * 0.7), Color(0.45, 0.75, 1.0))
		draw_rect(Rect2(0, H * 0.7, W, H * 0.3), Color(0.4, 0.8, 0.3))
		draw_circle(Vector2(W * 0.85, H * 0.18), 30, Color(1.0, 0.9, 0.2))
		for c in 3:
			var cx := fmod(t * 40.0 + c * 90.0, W + 240.0) - 120.0
			draw_circle(Vector2(cx, 50 + c * 22), 20, Color.WHITE)
			draw_circle(Vector2(cx + 22, 46 + c * 22), 26, Color.WHITE)
		var cols := [Color(1, 0.4, 0.3), Color(0.6, 0.4, 1), Color(1, 0.7, 0.2)]
		for i in 3:
			var x := W * (0.25 + i * 0.25)
			var y := H * 0.7 - absf(sin(t * 3.0 + i * 1.3)) * 80.0 - 30.0
			var sq := 1.0 + 0.15 * cos(t * 6.0 + i * 2.6)
			draw_set_transform(Vector2(x, y), 0.0, Vector2(1.0 / sq, sq))
			draw_circle(Vector2.ZERO, 30, cols[i])
			draw_circle(Vector2(-10, -8), 8, Color.WHITE); draw_circle(Vector2(10, -8), 8, Color.WHITE)
			draw_circle(Vector2(-9, -7), 4, Color.BLACK); draw_circle(Vector2(11, -7), 4, Color.BLACK)
			draw_arc(Vector2(0, 6), 12, 0.3, PI - 0.3, 12, Color.BLACK, 3)
			draw_set_transform(Vector2.ZERO)
		draw_string(font, Vector2(16, 32), "CARTOON TIME", HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color(1, 1, 1))

	func _weather(t: float, W: float, H: float) -> void:
		draw_rect(Rect2(0, 0, W, H), Color(0.08, 0.2, 0.42))
		var land := PackedVector2Array([Vector2(W * 0.25, H * 0.15), Vector2(W * 0.7, H * 0.12), Vector2(W * 0.78, H * 0.5), Vector2(W * 0.62, H * 0.85), Vector2(W * 0.3, H * 0.8), Vector2(W * 0.2, H * 0.45)])
		draw_colored_polygon(land, Color(0.25, 0.55, 0.3))
		var spots := [["HARBOUR", 0.3, 0.7, 31], ["DOWNTOWN", 0.5, 0.45, 33], ["CLIFFSIDE", 0.28, 0.35, 29], ["AIRPORT", 0.6, 0.2, 32]]
		for s in spots:
			var p := Vector2(W * float(s[1]), H * float(s[2]))
			draw_circle(p + Vector2(0, -24), 12, Color(1, 0.85, 0.2))
			draw_string(font, p, "%s %d°" % [s[0], s[3]], HORIZONTAL_ALIGNMENT_CENTER, 120, 15, Color.WHITE)
		var cx := fmod(t * 25.0, W + 200) - 100
		draw_circle(Vector2(cx, H * 0.3), 22, Color(1, 1, 1, 0.75))
		draw_circle(Vector2(cx + 24, H * 0.28), 28, Color(1, 1, 1, 0.75))
		draw_rect(Rect2(0, H - 36, W, 36), Color(0, 0, 0, 0.5))
		draw_string(font, Vector2(16, H - 12), "LANDLY WEATHER  •  Sunny, light sea breeze", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color.WHITE)
