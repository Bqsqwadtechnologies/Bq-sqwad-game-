extends RefCounted
class_name BQSharedRide
## SHARED ONLINE CARS (Play Live, Squad Up, Tier 49/50): up to 4 team mates in ONE car.
##   - The driver's phone drives the real car; every other phone draws it as a BQCityCar in "remote" mode
##     (remote_player.gd), with seat 0 taken by the driver.
##   - A team mate (never a rival) walks up to a free door: the ACTION button shows RIDE WITH <name>.
##     They get in through the door like any car (city_interact.get_in_through_door) and sit there.
##   - Their state packet says veh.rid = driver id, veh.s = seat, veh.o = where they sit in the car, so every
##     phone (the driver's too) draws them in that seat of that car.
##   - Two riders who pick the same seat at the same moment: the lower player id keeps it, the other moves
##     to the next free seat (or steps out when the car is full).
##   - The driver gets out / leaves the game / the car goes away: every rider steps out where they are.
## All checks are O(players) and run only for avatars that ride, so phones don't slow down.

static func _online(n: Node) -> Node:
	return n.get_node_or_null("/root/BQOnline") if n != null and n.is_inside_tree() else null

static func _local_ci(n: Node) -> Node:
	if n == null or not n.is_inside_tree():
		return null
	var p := n.get_tree().get_first_node_in_group("player")
	return p.get_node_or_null("CityInteract") if p != null else null

## The nearest friendly remote car with a free seat whose door is within reach.
static func nearest_ride(player: Node3D, at: Vector3, reach := 3.2) -> Dictionary:
	var best := {}
	var bd := reach
	if player == null or not player.is_inside_tree():
		return best
	for c in player.get_tree().get_nodes_in_group("bq_remote_cars"):
		var car := c as BQCityCar
		if car == null or not is_instance_valid(car) or car.remote_owner == null or not is_instance_valid(car.remote_owner):
			continue
		if bool(car.remote_owner.get("hostile")):
			continue   # rivals' cars are not taxis
		var seat := car.free_seat(1)
		if seat < 1:
			continue
		var d := Vector2(at.x - car.global_position.x, at.z - car.global_position.z).length() - car.width * 0.5
		if d < bd:
			bd = d
			var nm := "TEAM MATE"
			var lbl = car.remote_owner.get("name_label")
			if lbl != null and is_instance_valid(lbl) and String(lbl.text) != "":
				nm = String(lbl.text).to_upper()
			best = {"car": car, "seat": seat, "name": nm}
	return best

## Their car went away (driver out of the car / left the game): the local hero steps out.
static func eject_local_rider(_remote: Node, car: Node) -> void:
	var ci := _local_ci(_remote)
	if ci == null or ci.get("in_car") != car:
		return
	ci.exit_car()
	if ci.has_method("say"):
		ci.say(null, "CAR", "The driver left the car — you stepped out.")

## A rider avatar no longer rides: free the seat it held.
static func leave_ride(remote: Node) -> void:
	var car = remote.get("ride_car")
	if car != null and is_instance_valid(car) and car.has_method("leave_seat"):
		car.leave_seat(remote)
	remote.set("ride_car", null)

## Draws a rider avatar in its seat of the car it rides in (the local car when it rides with us).
static func place_rider(remote: Node3D) -> void:
	var rid := BQStr.of(remote.get("ride_pid"))
	if rid == "":
		return
	var o := _online(remote)
	var car: BQCityCar = null
	if o != null and BQStr.of(o.get("player_id")) == rid:
		var ci := _local_ci(remote)
		if ci != null and ci.get("in_car") != null and is_instance_valid(ci.get("in_car")) and int(ci.get("car_seat")) == 0:
			car = ci.get("in_car")
	elif o != null and o.has_method("remote_heroes"):
		var drv = o.remote_heroes().get(rid, null)
		if drv != null and is_instance_valid(drv) and drv.get("car_vis") != null and is_instance_valid(drv.get("car_vis")):
			car = drv.get("car_vis") as BQCityCar
	var old = remote.get("ride_car")
	if old != null and is_instance_valid(old) and old != car:
		old.leave_seat(remote)
	remote.set("ride_car", car)
	if car == null:
		return
	var seat := int(remote.get("ride_seat"))
	if car.seat_of(remote) != seat:
		car.leave_seat(remote)
		car.take_seat(seat, remote)
	var off: Vector3 = remote.get("ride_offset")
	if off == Vector3.ZERO:
		off = car.seat_local(seat)
	remote.global_position = car.global_transform * off
	remote.rotation.y = car.rotation.y
	_resolve_clash(remote, car, seat, o)

## Same seat picked by us and by them: lower id keeps it.
static func _resolve_clash(remote: Node, car: BQCityCar, seat: int, o: Node) -> void:
	var ci := _local_ci(remote)
	if ci == null or ci.get("in_car") != car or int(ci.get("car_seat")) != seat or o == null:
		return
	if BQStr.of(remote.get("pid")) >= BQStr.of(o.get("player_id")):
		return   # we keep the seat; they move on their phone
	var player = ci.get("player")
	car.leave_seat(player)
	car.take_seat(seat, remote)
	var free := car.free_seat(1)
	if free < 1:
		ci.exit_car()
		return
	ci.set("car_seat", free)
	car.take_seat(free, player)
