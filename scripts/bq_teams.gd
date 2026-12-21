extends RefCounted
class_name BQTeams
## WHO IS ON WHOSE SIDE. Every bullet, blade, blast or punch hurts whoever it hits — except someone on
## the attacker's own team. Two sides:
##   "heroes"  — the player hero, Ella's bodyguards, BQ teammates / protectors, Ella's decoy
##   "enemies" — gangs, villains, bosses
## Citizens are on no side: they are never targets of the heroes' auto-aim and never shoot back.
const HERO_GROUPS := ["player", "bodyguards", "ella_guards", "bq_teammates", "bq_protectors", "bq_decoy"]
const ENEMY_GROUPS := ["enemies", "boss"]

static func team_of(n: Node) -> String:
	var cur := n
	for i in 4:   # a hit collider can be a child of the actor (hitbox / model)
		if cur == null:
			break
		for g in HERO_GROUPS:
			if cur.is_in_group(g):
				return "heroes"
		for g in ENEMY_GROUPS:
			if cur.is_in_group(g):
				return "enemies"
		cur = cur.get_parent()
	return ""

## TIER 50 LIVE: every hero, bodyguard, president and car of an arena team carries meta "t50_team".
## Between two of them only the team number counts: everyone can hurt everyone except their own team.
static func t50_team_of(n: Node) -> int:
	var cur := n
	for i in 5:
		if cur == null:
			break
		if cur.has_meta("t50_team"):
			return int(cur.get_meta("t50_team"))
		cur = cur.get_parent()
	return -1

static func same_team(a: Node, b: Node) -> bool:
	if a == null or b == null or not is_instance_valid(a) or not is_instance_valid(b):
		return false
	var a50 := t50_team_of(a)
	var b50 := t50_team_of(b)
	if a50 >= 0 and b50 >= 0:
		return a50 == b50
	var ta := team_of(a)
	return ta != "" and ta == team_of(b)

## Can `attacker` hurt `target`? (false for teammates and for the attacker itself)
static func can_hurt(attacker: Node, target: Node) -> bool:
	if target == null or not is_instance_valid(target) or target == attacker:
		return false
	return not same_team(attacker, target)

## The damageable actor that owns a hit collider (the collider itself or a parent with take_damage).
static func damageable(n: Node) -> Node:
	var cur := n
	for i in 4:
		if cur == null:
			return null
		if cur.has_method("take_damage") or cur.has_method("take_damage_typed"):
			return cur
		cur = cur.get_parent()
	return null

## A REAL BULLET: flies from `from` toward `to` and hits the FIRST body in its way.
##  - a wall / car / building stops it (returns null)
##  - a teammate of the shooter is passed by (never hurt)
##  - anyone else standing in the line of fire is hit instead of the intended target
## Bodies are tested as upright 0.45 m-radius, 1.9 m-tall cylinders, so actors without a collider
## (Ella's bodyguards) can be hit too. Returns the actor hit (or null).
const ACTOR_GROUPS := ["player", "ella_guards", "bq_teammates", "enemies"]
static func bullet(shooter: Node3D, from: Vector3, to: Vector3, max_range := 200.0) -> Node:
	if shooter == null or not shooter.is_inside_tree():
		return null
	var dir := to - from
	var dist := minf(dir.length() + 0.6, max_range)
	if dist < 0.01:
		return null
	dir = dir.normalized()
	# 1) where does a wall stop the bullet?
	var wall_t := dist
	var wall_car: Node = null
	var space := shooter.get_world_3d().direct_space_state
	var exclude: Array[RID] = []
	for i in 8:
		var q := PhysicsRayQueryParameters3D.create(from, from + dir * dist)
		q.exclude = exclude
		var hit := space.intersect_ray(q)
		if hit.is_empty():
			break
		var col := hit["collider"] as Node
		if col != null and col.is_in_group("bq_shield"):
			var owner_guard = col.get_meta("guard", null)
			if owner_guard != null and is_instance_valid(owner_guard) and not can_hurt(shooter, owner_guard):
				exclude.append((col as CollisionObject3D).get_rid())   # friendly shots pass through
				continue
			wall_t = from.distance_to(hit["position"])
			if owner_guard != null and is_instance_valid(owner_guard) and owner_guard.has_method("on_shield_hit"):
				owner_guard.on_shield_hit(hit["position"])
			break
		if damageable(col) == null and not (col is CharacterBody3D):
			var car := car_of(col)
			if car != null and col is CollisionObject3D and (same_team(shooter, car) or (shooter.has_meta("bq_car") and shooter.get_meta("bq_car") == car)):
				exclude.append((col as CollisionObject3D).get_rid())   # firing out of your own car's window
				continue
			wall_t = from.distance_to(hit["position"])
			if car != null and can_hurt(shooter, car):
				wall_car = car   # the bullet stops in the car body and dents it
			break
		if col is CollisionObject3D:
			exclude.append((col as CollisionObject3D).get_rid())
		else:
			break
	# 2) the first body (not on the shooter's team) along the line before that wall
	var best: Node = null
	var best_t := wall_t
	var seen := {}
	for g in ACTOR_GROUPS:
		for n in shooter.get_tree().get_nodes_in_group(g):
			if seen.has(n) or not (n is Node3D) or not is_instance_valid(n):
				continue
			seen[n] = true
			if not can_hurt(shooter, n) or not (n as Node3D).is_visible_in_tree():
				continue
			if n.get("defeated_state") == true or n.get("dead") == true:
				continue
			var base := (n as Node3D).global_position
			if base.distance_squared_to(from) > (best_t + 2.0) * (best_t + 2.0):
				continue
			var c := base + Vector3.UP * 0.95
			var t := clampf((c - from).dot(dir), 0.0, best_t)
			var p := from + dir * t
			var flat := Vector2(p.x - base.x, p.z - base.z).length()
			var h := p.y - base.y
			if flat < 0.45 and h > -0.1 and h < 1.95 and t < best_t:
				best_t = t
				best = n
	if best == null and wall_car != null:
		return wall_car
	return best

## The car (anything with take_body_damage: BQCityCar) a collider belongs to, or null.
static func car_of(n: Node) -> Node:
	var cur := n
	for i in 4:
		if cur == null:
			return null
		if cur.has_method("take_body_damage"):
			return cur
		cur = cur.get_parent()
	return null

## Deals bullet damage to an actor (typed if it supports it).
static func hurt(actor: Node, amount: int, kind := "kinetic") -> void:
	if actor == null or not is_instance_valid(actor):
		return
	if actor.has_method("take_body_damage"):
		actor.take_body_damage(amount, kind)
		return
	if actor.has_method("take_damage_typed"):
		actor.take_damage_typed(amount, kind)
	elif actor.has_method("take_damage"):
		actor.take_damage(amount)
