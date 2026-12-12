extends Node

signal profile_changed
signal credits_changed(credits: int)
signal notification_requested(title: String, message: String)
signal bodyguards_changed(count: int, seconds_left: float)

## Ella's security detail, hired with credits. Each contract runs for a number of minutes of
## time with the guards deployed; buying again adds time and keeps the bigger squad.
const BODYGUARD_TIERS := [
    {"id": "escort", "name": "ESCORT", "guards": 1, "cost": 150, "minutes": 10, "blurb": "One close-protection officer."},
    {"id": "close_protection", "name": "CLOSE PROTECTION", "guards": 2, "cost": 260, "minutes": 15, "blurb": "Two armed guards flank Ella."},
    {"id": "elite_detail", "name": "ELITE DETAIL", "guards": 4, "cost": 600, "minutes": 20, "blurb": "Four-guard diamond formation."},
    {"id": "tactical_team", "name": "TACTICAL TEAM", "guards": 6, "cost": 950, "minutes": 25, "blurb": "Six guards, rear guards suppress attackers."},
]
signal store_changed(item_id: String)

const SAVE_PATH := "user://bq_sqwad_profile.json"
const SAVE_VERSION := 2

var credits := 0
var enemies_defeated := 0
var missions_completed := 0
var damage_dealt := 0
var play_time_seconds := 0.0
var active_character_id := "ziking"
var selected_mission_index := 0
var energy := 120
var max_energy := 120
var unlocked_features: Array[String] = []
var progression_level := 1
var progression_xp := 0
var progression_total_xp := 0
var progression_rewards: Array[String] = []
var _save_timer := 0.0
var _dirty := false
var _hud_label: Label
var _notice_label: Label
var _notice_timer := 0.0
var _scene_id := 0
var bodyguard_count := 0
var bodyguard_seconds_left := 0.0
## Ella's STORE (BQEllaCatalog): rentals = item id -> seconds left, owned = items bought for good.
var rentals := {}
var owned_items: Array[String] = []

func _ready() -> void:
    load_profile()
    call_deferred("_connect_runtime_systems")
    call_deferred("_create_profile_hud")

func _process(delta: float) -> void:
    _watch_scene_change()
    play_time_seconds += delta
    _save_timer += delta
    if _notice_timer > 0.0:
        _notice_timer = max(0.0, _notice_timer - delta)
        if _notice_timer <= 0.0 and is_instance_valid(_notice_label): _notice_label.visible = false
    _tick_rentals(delta)
    if _dirty and _save_timer >= 5.0: save_profile()

func _connect_runtime_systems() -> void:
    if has_node("/root/BQEnemySystem") and not BQEnemySystem.enemy_defeated.is_connected(_on_enemy_defeated):
        BQEnemySystem.enemy_defeated.connect(_on_enemy_defeated)
    var scene := get_tree().current_scene
    if scene == null: return
    var mission_system := scene.get_node_or_null("MissionSystem")
    if mission_system != null and mission_system.has_signal("mission_completed") and not mission_system.mission_completed.is_connected(_on_mission_completed):
        mission_system.mission_completed.connect(_on_mission_completed)
    var progression := scene.get_node_or_null("ProgressionSystem") as BQProgressionSystem
    if progression != null:
        progression.level = progression_level
        progression.xp = progression_xp
        progression.total_xp = progression_total_xp
        progression.unlocked_rewards = progression_rewards.duplicate()
        if not progression.progression_changed.is_connected(_on_progression_changed): progression.progression_changed.connect(_on_progression_changed)
        if not progression.reward_unlocked.is_connected(_on_reward_unlocked): progression.reward_unlocked.connect(_on_reward_unlocked)
        progression.progression_changed.emit(progression.level, progression.xp, progression.get_xp_to_next_level())

## Re-links mission/XP systems and the in-game HUD every time a new scene loads
## (before, this only ran once at start-up, on the homepage).
func _watch_scene_change() -> void:
    var scene := get_tree().current_scene
    if scene == null: return
    var id := scene.get_instance_id()
    if id == _scene_id: return
    _scene_id = id
    call_deferred("_connect_runtime_systems")
    call_deferred("_create_profile_hud")

func _create_profile_hud() -> void:
    var scene := get_tree().current_scene
    if scene == null: return
    _scene_id = scene.get_instance_id()
    # The homepage has its own credits/level bar, so the in-game HUD stays off there.
    if scene is BQHomePage or scene.get_node_or_null("ProfileHUD") != null: return
    var layer := CanvasLayer.new()
    layer.name = "ProfileHUD"
    scene.add_child(layer)
    _hud_label = Label.new()
    # Top-centre so it never covers the minimap (top-right) or hero panel (top-left).
    _hud_label.set_anchors_preset(Control.PRESET_CENTER_TOP)
    _hud_label.position = Vector2(-150, 12)
    _hud_label.size = Vector2(300, 70)
    _hud_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    _hud_label.add_theme_font_size_override("font_size", 15)
    _hud_label.add_theme_color_override("font_color", Color(0.65,0.9,1.0))
    layer.add_child(_hud_label)
    _notice_label = Label.new()
    _notice_label.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
    _notice_label.position = Vector2(-260,-150)
    _notice_label.size = Vector2(520,70)
    _notice_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    _notice_label.add_theme_font_size_override("font_size",17)
    _notice_label.visible = false
    layer.add_child(_notice_label)
    if not credits_changed.is_connected(_refresh_hud): credits_changed.connect(_refresh_hud)
    if not profile_changed.is_connected(_refresh_hud): profile_changed.connect(_refresh_hud)
    if not notification_requested.is_connected(_show_notification): notification_requested.connect(_show_notification)
    _refresh_hud()

func _refresh_hud(_unused = null) -> void:
    if not is_instance_valid(_hud_label): return
    var hours := int(play_time_seconds) / 3600
    var minutes := (int(play_time_seconds) % 3600) / 60
    _hud_label.text = "CREDITS  %d\nLEVEL  %d  •  XP %d/%d\nTIME  %02d:%02d" % [credits, progression_level, progression_xp, 500, hours, minutes]

func _show_notification(title: String, message: String) -> void:
    if not is_instance_valid(_notice_label): return
    _notice_label.text = "%s\n%s" % [title, message]
    _notice_label.visible = true
    _notice_timer = 3.0

func _on_enemy_defeated(enemy: Node) -> void:
    if enemy == null: return
    var definition := BQEnemySystem.get_enemy_definition(String(enemy.get("enemy_type")))
    add_enemy_defeat(int(definition.get("credits",0)), String(enemy.get("enemy_type")))

func _on_mission_completed(xp_reward: int) -> void: register_mission_completion(xp_reward)

func _on_progression_changed(level: int, current_xp: int, _xp_to_next: int) -> void:
    progression_level = level
    progression_xp = current_xp
    _dirty = true
    profile_changed.emit()

func _on_reward_unlocked(reward_id: String, reward_name: String) -> void:
    if reward_id not in progression_rewards: progression_rewards.append(reward_id)
    notification_requested.emit("UNLOCKED", reward_name)
    _dirty = true

func add_credits(amount: int) -> void:
    if amount <= 0: return
    credits += amount
    _dirty = true
    credits_changed.emit(credits)
    profile_changed.emit()

func spend_credits(amount: int) -> bool:
    if amount < 0 or credits < amount: return false
    credits -= amount
    _dirty = true
    credits_changed.emit(credits)
    profile_changed.emit()
    return true

func get_bodyguard_tier(tier_id: String) -> Dictionary:
    for t in BODYGUARD_TIERS:
        if String(t["id"]) == tier_id: return t
    return {}

## Returns {"ok": bool, "reason": String}. Reasons: "unknown_tier", "not_enough_credits".
func hire_bodyguards(tier_id: String) -> Dictionary:
    var tier := get_bodyguard_tier(tier_id)
    if tier.is_empty(): return {"ok": false, "reason": "unknown_tier"}
    var cost := int(tier["cost"])
    if not spend_credits(cost):
        notification_requested.emit("NOT ENOUGH CREDITS", "%s costs %d credits — you have %d" % [tier["name"], cost, credits])
        return {"ok": false, "reason": "not_enough_credits", "missing": cost - credits}
    bodyguard_count = maxi(bodyguard_count, int(tier["guards"]))
    bodyguard_seconds_left += float(tier["minutes"]) * 60.0
    _dirty = true
    save_profile()
    notification_requested.emit("SECURITY HIRED", "%s  •  %d guard%s  •  -%d credits" % [tier["name"], bodyguard_count, "" if bodyguard_count == 1 else "s", cost])
    bodyguards_changed.emit(bodyguard_count, bodyguard_seconds_left)
    return {"ok": true, "reason": ""}

func has_hired_bodyguards() -> bool:
    return bodyguard_count > 0 and bodyguard_seconds_left > 0.0

func get_bodyguard_count() -> int:
    return bodyguard_count if has_hired_bodyguards() else 0

## Called by the entourage while guards are deployed with Ella.
func consume_bodyguard_time(seconds: float) -> void:
    if not has_hired_bodyguards() or seconds <= 0.0: return
    bodyguard_seconds_left = maxf(0.0, bodyguard_seconds_left - seconds)
    _dirty = true
    if bodyguard_seconds_left <= 0.0:
        bodyguard_count = 0
        notification_requested.emit("CONTRACT ENDED", "Ella's security detail has stood down. Rehire from GUARDS.")
        save_profile()
        bodyguards_changed.emit(0, 0.0)

# ------------------------------------------------------------------ Ella's store
## Buys / hires a BQEllaCatalog item. Returns {"ok", "reason", "item"}. Rentals add time when bought
## again; owned items can't be bought twice. Guard contracts go through hire_bodyguards().
func buy_store_item(item_id: String) -> Dictionary:
    var item := BQEllaCatalog.get_item(item_id)
    if item.is_empty(): return {"ok": false, "reason": "unknown_item"}
    var kind := String(item["kind"])
    if kind == "guards":
        var r := hire_bodyguards(String(item["tier"]))
        r["item"] = item
        if r["ok"]: store_changed.emit(item_id)
        return r
    if int(item["minutes"]) == 0 and item_id in owned_items:
        return {"ok": false, "reason": "already_owned", "item": item}
    var price := int(item["price"])
    if not spend_credits(price):
        notification_requested.emit("NOT ENOUGH CREDITS", "%s costs %d credits — you have %d" % [item["name"], price, credits])
        return {"ok": false, "reason": "not_enough_credits", "missing": price - credits, "item": item}
    if int(item["minutes"]) > 0:
        rentals[item_id] = float(rentals.get(item_id, 0.0)) + float(item["minutes"]) * 60.0
        notification_requested.emit("HIRED", "%s  •  %d min  •  -%d credits" % [item["name"], item["minutes"], price])
    else:
        owned_items.append(item_id)
        notification_requested.emit("PURCHASED", "%s  •  -%d credits" % [item["name"], price])
    _dirty = true
    save_profile()
    store_changed.emit(item_id)
    return {"ok": true, "reason": "", "item": item}

func is_item_active(item_id: String) -> bool:
    var item := BQEllaCatalog.get_item(item_id)
    if item.is_empty(): return false
    if String(item["kind"]) == "guards":
        return has_hired_bodyguards() and bodyguard_count >= int(get_bodyguard_tier(String(item["tier"])).get("guards", 99))
    if int(item["minutes"]) == 0: return item_id in owned_items
    return float(rentals.get(item_id, 0.0)) > 0.0

func item_seconds_left(item_id: String) -> float:
    var item := BQEllaCatalog.get_item(item_id)
    if not item.is_empty() and String(item["kind"]) == "guards": return bodyguard_seconds_left
    return float(rentals.get(item_id, 0.0))

## Active rentals of one kind ("car", "heli", "jet", "yacht"), most recently useful first.
func active_rentals(kind: String) -> Array:
    var out: Array = []
    for it in BQEllaCatalog.ITEMS:
        if String(it["kind"]) == kind and float(rentals.get(String(it["id"]), 0.0)) > 0.0:
            out.append(it)
    return out

func has_tech(effect: String) -> bool:
    for id in owned_items:
        var it := BQEllaCatalog.get_item(id)
        if String(it.get("effect", "")) == effect: return true
    return false

func owned_weapons() -> Array:
    var out: Array = []
    for it in BQEllaCatalog.weapon_items():
        if String(it["id"]) in owned_items: out.append(String(it["weapon"]))
    return out

## Rental clocks run during play (not on the homepage).
func _tick_rentals(delta: float) -> void:
    if rentals.is_empty(): return
    var scene := get_tree().current_scene
    if scene == null or scene is BQHomePage: return
    for id in rentals.keys():
        var left := float(rentals[id]) - delta
        if left <= 0.0:
            rentals.erase(id)
            var it := BQEllaCatalog.get_item(String(id))
            notification_requested.emit("RENTAL ENDED", "%s has been returned. Hire again in the STORE." % it.get("name", id))
            store_changed.emit(String(id))
            save_profile()
        else:
            rentals[id] = left
    _dirty = true

func add_enemy_defeat(reward: int, enemy_type: String) -> void:
    enemies_defeated += 1
    add_credits(reward)
    var scene := get_tree().current_scene
    var progression := scene.get_node_or_null("ProgressionSystem") if scene else null
    if progression != null and progression.has_method("add_xp"): progression.add_xp(max(25,reward*2))
    notification_requested.emit("ENEMY DEFEATED", "+%d credits  •  %s" % [reward,enemy_type.to_upper()])
    _dirty = true
    profile_changed.emit()

func register_damage(amount: int) -> void:
    if amount <= 0: return
    damage_dealt += amount
    _dirty = true

func register_mission_completion(xp_reward: int) -> void:
    missions_completed += 1
    add_credits(max(10,xp_reward/5))
    var progression := get_tree().current_scene.get_node_or_null("ProgressionSystem")
    if progression != null and progression.has_method("add_xp"): progression.add_xp(xp_reward)
    notification_requested.emit("MISSION COMPLETE", "+%d XP" % xp_reward)
    _dirty = true
    profile_changed.emit()

func set_active_character(character_id: String) -> void:
    if character_id.is_empty(): return
    active_character_id = character_id
    _dirty = true
    profile_changed.emit()

func unlock_feature(feature_id: String) -> void:
    if feature_id.is_empty() or feature_id in unlocked_features: return
    unlocked_features.append(feature_id)
    _dirty = true
    profile_changed.emit()

func save_profile() -> void:
    var data := {"save_version":SAVE_VERSION,"credits":credits,"enemies_defeated":enemies_defeated,"missions_completed":missions_completed,"damage_dealt":damage_dealt,"play_time_seconds":play_time_seconds,"active_character_id":active_character_id,"selected_mission_index":selected_mission_index,"unlocked_features":unlocked_features,"progression_level":progression_level,"progression_xp":progression_xp,"progression_total_xp":progression_total_xp,"progression_rewards":progression_rewards,"bodyguard_count":bodyguard_count,"bodyguard_seconds_left":bodyguard_seconds_left,"rentals":rentals,"owned_items":owned_items}
    var file := FileAccess.open(SAVE_PATH,FileAccess.WRITE)
    if file == null: return
    file.store_string(JSON.stringify(data)); file.close()
    _dirty = false; _save_timer = 0.0

func load_profile() -> void:
    if not FileAccess.file_exists(SAVE_PATH): return
    var file := FileAccess.open(SAVE_PATH,FileAccess.READ)
    if file == null: return
    var parsed = JSON.parse_string(file.get_as_text()); file.close()
    if not parsed is Dictionary: return
    credits=int(parsed.get("credits",0)); enemies_defeated=int(parsed.get("enemies_defeated",0)); missions_completed=int(parsed.get("missions_completed",0)); damage_dealt=int(parsed.get("damage_dealt",0)); play_time_seconds=float(parsed.get("play_time_seconds",0.0)); active_character_id=String(parsed.get("active_character_id","ziking")); selected_mission_index=int(parsed.get("selected_mission_index",0)); unlocked_features.assign(Array(parsed.get("unlocked_features",[]))); progression_level=int(parsed.get("progression_level",1)); progression_xp=int(parsed.get("progression_xp",0)); progression_total_xp=int(parsed.get("progression_total_xp",0)); progression_rewards.assign(Array(parsed.get("progression_rewards",[])))
    bodyguard_count=int(parsed.get("bodyguard_count",0)); bodyguard_seconds_left=float(parsed.get("bodyguard_seconds_left",0.0))
    rentals = {}
    var saved_rentals = parsed.get("rentals", {})
    if saved_rentals is Dictionary:
        for k in saved_rentals: rentals[String(k)] = float(saved_rentals[k])
    owned_items.assign(Array(parsed.get("owned_items", [])))
    credits_changed.emit(credits); profile_changed.emit()

func get_profile() -> Dictionary:
    return {"credits":credits,"enemies_defeated":enemies_defeated,"missions_completed":missions_completed,"damage_dealt":damage_dealt,"play_time_seconds":play_time_seconds,"active_character_id":active_character_id,"selected_mission_index":selected_mission_index,"unlocked_features":unlocked_features.duplicate(),"progression_level":progression_level,"progression_xp":progression_xp,"progression_total_xp":progression_total_xp,"progression_rewards":progression_rewards.duplicate()}
