extends Node3D
class_name BQLift
## A lift (or stair core shortcut) between floors and the roof of a landmark. Stops are world points; standing
## at one shows "LIFT TO <next floor>" on the ACTION button; the doors chime, the screen fades and the hero steps
## out at the next stop (roof stops say so: snipers can take aim from up there). Any building can add one:
##   var lift := BQLift.new(); lift.stops = [[pos, "ARRIVALS"], [pos, "DEPARTURES"], [pos, "ROOF"]]; root.add_child(lift)
## city_interact.gd asks every node in group "bq_lifts" for lift_context(p).
var stops: Array = []          # [[Vector3 world point, "NAME"], ...] bottom -> top
var radius := 1.6
var _busy := false

func _ready() -> void:
	add_to_group("bq_lifts")

func lift_context(p: Vector3) -> Dictionary:
	if _busy:
		return {}
	for i in stops.size():
		var s: Vector3 = stops[i][0]
		if Vector2(p.x - s.x, p.z - s.z).length() < radius and absf(p.y - s.y) < 1.8:
			var nxt := (i + 1) % stops.size()
			return {"label": "LIFT TO " + String(stops[nxt][1]), "lift": self, "to": nxt}
	return {}

func ride(target: Dictionary, interact: Node) -> void:
	if _busy:
		return
	_busy = true
	var player: Node3D = interact.get("player")
	var sfx := get_node_or_null("/root/BQSfx")
	if sfx != null:
		sfx.play("door_open", null, -6.0)
	if interact.has_method("_fade"):
		await interact._fade(true)
	var to: int = target["to"]
	var dest: Vector3 = stops[to][0]
	var feet: float = interact._player_feet_offset() if interact.has_method("_player_feet_offset") else 0.0
	player.global_position = dest + Vector3(0, 0.25 + feet, 0)
	player.set("velocity", Vector3.ZERO)
	await get_tree().physics_frame
	if interact.has_method("_fade"):
		await interact._fade(false)
	_busy = false
	var nm := String(stops[to][1])
	if interact.has_method("say"):
		var msg := "You're on the roof. Take aim from up here - snipers zoom with SCOPE." if nm == "ROOF" else "Welcome to " + nm.to_lower() + "."
		interact.say(null, nm, msg, [], 2.5)
