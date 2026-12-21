extends "res://scripts/online_session.gd"
## One Tier 50 load-test client: the REAL online session code (socket, lobby presence, seating, arena room,
## state broadcasts), with a stand-in hero that walks around and no HUD / 3D avatars, so 60+ fit in one process.
var fake: Node3D
var got_state := 0
var got_t50 := 0
var errors: Array = []
var closes := 0
var seen := {}         # remote id -> state messages from them
var t_join := 0.0
var t_seated := -1.0

class Stub extends Node3D:
	var team := -1
	func apply_state(_s: Dictionary) -> void: pass
	func set_team(t: int, _m: int) -> void: team = t

func _build_hud() -> void:
	pass
func _update_hud() -> void:
	pass
func _sync_remote_root() -> void:
	pass
func _local_player() -> Node3D:
	return fake
func _hero_id() -> String:
	return ["ziking", "star", "ella", "ep", "goodshina"][abs(hash(player_id)) % 5]
func _remote_for(pid: String, _state: Dictionary) -> Node3D:
	got_state += 1
	seen[pid] = int(seen.get(pid, 0)) + 1
	if not _remotes.has(pid):
		var s := Stub.new()
		add_child(s)
		_remotes[pid] = s
	return _remotes[pid]
func _on_message(text: String) -> void:
	var d = JSON.parse_string(text)
	if typeof(d) == TYPE_DICTIONARY:
		var ev := String(d.get("event", ""))
		var pl = d.get("payload", {})
		if ev == "phx_reply" and typeof(pl) == TYPE_DICTIONARY and String(pl.get("status", "")) != "ok":
			errors.append("%s %s" % [d.get("topic", ""), JSON.stringify(pl.get("response", {})).left(160)])
		elif ev == "phx_close":
			closes += 1   # the server's answer to our own phx_leave when we switch arena (counted, not an error)
		elif ev == "phx_error" or ev == "phx_close" or ev == "system" and typeof(pl) == TYPE_DICTIONARY and String(pl.get("status", "")) == "error":
			errors.append("%s %s %s" % [ev, d.get("topic", ""), JSON.stringify(pl).left(160)])
		elif ev == "broadcast" and typeof(pl) == TYPE_DICTIONARY and String(pl.get("event", "")).begins_with("t50_"):
			got_t50 += 1
	super._on_message(text)
