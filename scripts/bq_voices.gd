extends RefCounted
class_name BQVoices
## Voices for the people of Landly City. Uses the phone's / computer's built-in text-to-speech
## (project setting audio/general/text_to_speech), each person with their own voice, pitch and pace.
## Lines are always shown as subtitles too, so nothing is lost when a device has no voices installed.
## EP has no voice yet (by request); heroes answer with on-screen reply buttons.

static var _voices: Array = []
static var _loaded := false
static var muted := false

static func available() -> bool:
	if not _loaded:
		_loaded = true
		if DisplayServer.get_name() != "headless" and bool(ProjectSettings.get_setting("audio/general/text_to_speech", false)):
			var all: Array = DisplayServer.tts_get_voices()
			for v in all:
				if String(v.get("language", "")).begins_with("en"):
					_voices.append(v)
			if _voices.is_empty():
				_voices = all
	return not _voices.is_empty()

## Voice settings for one speaker: the same person always sounds the same.
static func profile(speaker_seed: int, kind := "") -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = speaker_seed * 1103 + 71
	var pitch := rng.randf_range(0.82, 1.28)
	var rate := rng.randf_range(0.92, 1.12)
	match kind:
		"police", "soldier", "bouncer":
			pitch = rng.randf_range(0.72, 0.92)
			rate = rng.randf_range(0.9, 1.0)
		"business":
			rate = rng.randf_range(1.0, 1.1)
		"dj":
			pitch = 0.9
			rate = 1.15
	return {"pitch": pitch, "rate": rate, "voice": rng.randi()}

static func say(text: String, speaker_seed: int, kind := "") -> void:
	if muted or not available():
		return
	var p := profile(speaker_seed, kind)
	var v: Dictionary = _voices[int(p["voice"]) % _voices.size()]
	DisplayServer.tts_stop()
	DisplayServer.tts_speak(text, String(v.get("id", "")), 80, float(p["pitch"]), float(p["rate"]))

static func stop() -> void:
	if _loaded and not _voices.is_empty():
		DisplayServer.tts_stop()
