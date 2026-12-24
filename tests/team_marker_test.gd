extends SceneTree
## Ally / enemy-sniper tags (scripts/bq_team_marker.gd).
func _initialize() -> void:
	var fails := 0
	var a := Node3D.new(); root.add_child(a)
	var e := Node3D.new(); root.add_child(e)
	var la := BQTeamMarker.attach(a, true, "sniper")
	var le := BQTeamMarker.attach(e, false, "sniper")
	if not (la.text == "▼ ALLY SNIPER" and BQTeamMarker.is_ally(a) and a.has_node("AllyRing")): fails += 1; print("FAIL ally tag")
	if not (le.text == "◆ SNIPER" and not BQTeamMarker.is_ally(e) and not e.has_node("AllyRing")): fails += 1; print("FAIL foe tag")
	if la.modulate == le.modulate: fails += 1; print("FAIL same colour")
	BQTeamMarker.attach(a, true, "sniper")
	if a.get_children().filter(func(c): return c.name == "TeamMarker").size() != 1: fails += 1; print("FAIL attached twice")
	print("TEAM MARKER: %d failure(s)" % fails)
	quit(1 if fails > 0 else 0)
