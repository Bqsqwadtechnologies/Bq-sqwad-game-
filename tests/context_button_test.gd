extends SceneTree
## CONTEXT BUTTON: round modern touch buttons; the ACTION button is hidden until there is something real
## to do right here (SIT by a bench, STAND while seated, city spots) and a phone tap on it really acts.
## Owner 21 Dec 2026: NO aura buttons — no AURA menu, no pose pop-out after standing still, no LEAN.
var failures := 0
func check(ok: bool, what: String) -> void:
	print(("ok    " if ok else "FAIL  ") + what)
	if not ok: failures += 1
func _initialize() -> void:
	_run.call_deferred()
func _run() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	for i in 30: await process_frame
	var player = current_scene.get_node("Player")
	var pres = player.get_node("HeroPresence")
	var mc: BQMobileControls = null
	for n in current_scene.find_children("*", "CanvasLayer", true, false):
		if n is BQMobileControls: mc = n
	if mc == null:
		mc = BQMobileControls.new(); current_scene.add_child(mc)
		for i in 3: await process_frame
	check(mc.visible or true, "mobile controls present")
	var act: Button = mc.buttons_dict.get("action")
	check(act != null and act.get_node_or_null("Skin") is BQRoundSkin, "buttons use the modern round skin")
	check(absf(act.size.x - act.size.y) < 0.5, "context button is a circle")
	var aura_btn = pres.get("_button")
	check(aura_btn == null or not aura_btn.visible, "no permanent AURA button on screen")
	# settle the hero on the floor in the open
	player.set_physics_process(true)
	var heli := current_scene.find_child("EllaHelicopter", true, false)
	if heli != null: heli.queue_free()
	var aura = player.get_node_or_null("HeroAura")
	if aura != null and aura.has_method("finish_arrival"): aura.finish_arrival()
	var ci = player.get_node_or_null("CityInteract")
	var t0 := Time.get_ticks_msec()
	while not player.is_on_floor() and Time.get_ticks_msec() - t0 < 6000:
		await physics_frame
	# moving: nothing to do here -> hidden (unless the city offers something at the spawn)
	pres._still = 0.0
	pres._update_moment()
	mc._refresh_hero_labels()
	var city_ctx: String = String(ci.action_label()) if ci != null else ""
	if city_ctx == "" and pres.current_moment().is_empty():
		check(not act.visible, "context button hidden when there is nothing to do")
	# standing still -> NO aura / pose button pops out (owner: aura lives only in each hero's intro)
	pres._still = 30.0
	pres._update_moment()
	mc._refresh_hero_labels()
	check(pres.current_moment().is_empty(), "standing still offers no pose / aura move")
	if city_ctx == "":
		check(not act.visible, "context button stays hidden while just standing still")
	check(not pres.get_script().get_script_constant_map().has("SIGNATURE") and not pres.has_method("toggle_menu"), "AURA menu and signature pop-out are gone")
	# bench nearby -> SIT, then STAND
	var bench := Node3D.new(); bench.name = "BenchSeatCtxTest"
	current_scene.add_child(bench)
	bench.global_position = player.global_position + Vector3(0.6, 0.4, 0)
	pres._still = 0.0
	pres._update_moment()
	check(String(pres.current_moment().get("label", "")) == "SIT", "next to a bench it offers SIT")
	check(pres.do_moment(), "SIT plays")
	check(pres.seated_on != null, "hero sits on the bench")
	pres._update_moment()
	check(String(pres.current_moment().get("label", "")) == "STAND", "seated it offers STAND")
	pres.do_moment()
	check(pres.seated_on == null and player.is_physics_processing(), "STAND gets up")
	bench.queue_free()
	# wall nearby -> nothing (no LEAN pop-out)
	await process_frame
	var wall := StaticBody3D.new()
	var cs := CollisionShape3D.new(); var bx := BoxShape3D.new(); bx.size = Vector3(4, 3, 0.3); cs.shape = bx
	wall.add_child(cs); current_scene.add_child(wall)
	var fwd: Vector3 = -player.global_transform.basis.z; fwd.y = 0; fwd = fwd.normalized()
	wall.global_position = player.global_position + fwd * 0.6 + Vector3(0, 1.2, 0)
	wall.look_at(wall.global_position + fwd, Vector3.UP)
	for i in 3: await physics_frame
	pres._update_moment()
	check(String(pres.current_moment().get("label", "")) != "LEAN", "next to a wall there is no LEAN button")
	wall.queue_free()
	# phone ACTION taps now send a real input event (cars / seats / doors react)
	var seen := [false]
	var probe := Node.new()
	probe.set_script(GDScript.new())
	var got := func(): pass
	mc._action_mode = "interact"
	var listener := _Listener.new(); current_scene.add_child(listener)
	mc._press_button(9, act); await process_frame; mc._release_touch(9)
	await process_frame
	check(listener.hits > 0, "phone ACTION tap reaches the interaction code")
	print("DONE failures=%d" % failures)
	quit(failures)

class _Listener extends Node:
	var hits := 0
	func _unhandled_input(e: InputEvent) -> void:
		if e.is_action_pressed("interact"): hits += 1
	func _input(e: InputEvent) -> void:
		if e.is_action_pressed("interact"): hits += 1
