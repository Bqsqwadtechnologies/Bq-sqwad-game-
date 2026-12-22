extends Node

signal profile_changed
signal credits_changed(credits: int)
## BQ COIN (gold) — second currency, separate from BQ CREDITS (blue). What each buys is wired later.
signal coins_changed(coins: int)
signal notification_requested(title: String, message: String)
signal bodyguards_changed(count: int, seconds_left: float)
## EP STORE: fired whenever EP's blades, guns, powers, drones or boosts change.
signal ep_inventory_changed
## ZIKING STORE: fired whenever Ziking gets or equips a sword, power, gun, clothes or glasses.
signal zk_inventory_changed
## STAR STORE: fired whenever Star gets or equips a sword, aura or laser.
signal st_inventory_changed
signal gs_inventory_changed
signal ar_inventory_changed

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
var bq_coins := 0
var enemies_defeated := 0
var missions_completed := 0
## Career mode: which missions (0-based) are finished. Saved, so the career carries on next session.
var completed_missions: Array[int] = []
var damage_dealt := 0
var play_time_seconds := 0.0
var active_character_id := "ziking"
var selected_mission_index := 0
var energy := 120
var max_energy := 120
var unlocked_features: Array[String] = []
## Heroes unlocked on this profile (Ziking is free starter, Goodshina 5000 CR, EP 7500 CR, Star $10 IAP, Ella $25 IAP)
var unlocked_heroes: Array[String] = ["ziking"]
## Agents hired for countdown games: {"bomber": games_left, "sniper": games_left, "convoy": games_left, "guards": games_left}
var hired_agents := {"bomber": 0, "sniper": 0, "convoy": 0, "guards": 0}
var permanent_guards := 0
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
## EP's kit (see scripts/ep_catalog.gd). blade_pass_until is a Unix time; drones hold seconds of play left.
var ep_blades := 0
var ep_blade_pass_until := 0.0
var ep_owned: Array[String] = ["power_speed"]
var ep_ammo := {}
var ep_drones := {}
var ep_health_boosts := 0
## Ziking's kit (see scripts/ziking_catalog.gd): owned item ids and what is equipped in each slot.
var zk_owned: Array[String] = []
var zk_equipped := {}
## Star's kit (see scripts/star_catalog.gd).
var st_owned: Array[String] = []
var st_equipped := {}
## Goodshina's power upgrades (scripts/goodshina_catalog.gd): upgrade id -> level 0..5.
var gs_levels := {}
## THE 100 HERO WEAPONS (scripts/hero_arsenal_catalog.gd): owned ids, and per hero the two weapons on the buttons.
var ar_owned: Array[String] = []
var ar_equipped := {}

## COMMANDO RANK + STATS (BQLiveConfig ranks: level 50 lowest → level 1 highest, from total XP)
signal rank_changed(level: int, rank_name: String)
const STAT_KEYS := ["games", "wins", "missions", "kills", "boss_kills", "shots", "deaths", "damage", "extra_lives"]
var stats := {"career": {}, "live": {}}
var session := {}
## mission index (String) → highest tier cleared. A mission is next played at that tier + 1.
var mission_tiers := {}
var _last_rank_level := 0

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
    var _es := get_node_or_null("/root/BQEnemySystem")
    if _es != null and not _es.enemy_defeated.is_connected(_on_enemy_defeated):
        _es.enemy_defeated.connect(_on_enemy_defeated)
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
    _hud_label.set_anchors_preset(Control.PRESET_TOP_RIGHT)
    _hud_label.position = Vector2(-320, 256)   # under the clock, below the city map
    _hud_label.size = Vector2(300, 24)
    _hud_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
    _hud_label.add_theme_font_size_override("font_size", 13)
    _hud_label.add_theme_color_override("font_color", Color(0.65,0.9,1.0))
    _hud_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.75))
    _hud_label.add_theme_constant_override("outline_size", 4)
    _hud_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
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
    # BQ COIN + BQ CREDITS have their own big pills (BQWallet); this line keeps level + time.
    _hud_label.text = "LEVEL  %d  •  XP %d/%d  •  TIME  %02d:%02d" % [progression_level, progression_xp, 500, hours, minutes]

func _show_notification(title: String, message: String) -> void:
    if not is_instance_valid(_notice_label): return
    _notice_label.text = "%s\n%s" % [title, message]
    _notice_label.visible = true
    _notice_timer = 3.0

func _on_enemy_defeated(enemy: Node) -> void:
    if enemy == null: return
    var _es2 := get_node_or_null("/root/BQEnemySystem")
    var definition: Dictionary = _es2.get_enemy_definition(BQStr.of(enemy.get("enemy_type"))) if _es2 != null else {}
    add_enemy_defeat(int(definition.get("credits",0)), BQStr.of(enemy.get("enemy_type")))

func _on_mission_completed(xp_reward: int) -> void: register_mission_completion(xp_reward)

func _on_progression_changed(level: int, current_xp: int, _xp_to_next: int) -> void:
    progression_level = level
    progression_xp = current_xp
    var scene := get_tree().current_scene
    var prog := scene.get_node_or_null("ProgressionSystem") if scene != null else null
    if prog != null and "total_xp" in prog:
        progression_total_xp = int(prog.total_xp)
    _check_rank_up()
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

## BQ COIN (gold). Earned from enemies and missions; the wallet splashes on every gain.
func add_coins(amount: int) -> void:
    if amount <= 0: return
    bq_coins += amount
    _dirty = true
    coins_changed.emit(bq_coins)
    profile_changed.emit()

func spend_coins(amount: int) -> bool:
    if amount < 0 or bq_coins < amount: return false
    bq_coins -= amount
    _dirty = true
    coins_changed.emit(bq_coins)
    profile_changed.emit()
    return true

func spend_credits(amount: int) -> bool:
    if amount < 0 or credits < amount: return false
    credits -= amount
    _dirty = true
    credits_changed.emit(credits)
    profile_changed.emit()
    return true

func get_bodyguard_tier(tier_id: String) -> Dictionary:
    for t in BODYGUARD_TIERS:
        if String(t["id"]) == tier_id: return BQPriceList.apply(t)
    return {}

## Returns {"ok": bool, "reason": String}. Reasons: "unknown_tier", "not_enough_credits".
func hire_bodyguards(tier_id: String, currency := "credits") -> Dictionary:
    var tier := get_bodyguard_tier(tier_id)
    if tier.is_empty(): return {"ok": false, "reason": "unknown_tier"}
    var cost := int(tier["cost"])
    if currency == "coins":   # owner rule 22 Dec: guards / agents are BQ Credits only
        notification_requested.emit("BQ CREDITS ONLY", "%s can only be hired with BQ Credits" % tier["name"])
        return {"ok": false, "reason": "credits_only"}
    if not spend_credits(cost):
        notification_requested.emit("NOT ENOUGH CREDITS", "%s costs %d credits — you have %d" % [tier["name"], cost, credits])
        return {"ok": false, "reason": "not_enough_credits", "missing": cost - credits}
    # Owner (21 Dec): Ella hires as many guards as she can pay for — every contract ADDS its guards.
    bodyguard_count = (bodyguard_count if has_hired_bodyguards() else 0) + int(tier["guards"])
    bodyguard_seconds_left += float(tier["minutes"]) * 60.0
    _dirty = true
    save_profile()
    notification_requested.emit("SECURITY HIRED", "%s  •  %d guard%s  •  -%s" % [tier["name"], bodyguard_count, "" if bodyguard_count == 1 else "s", "%d credits" % cost])
    bodyguards_changed.emit(bodyguard_count, bodyguard_seconds_left)
    return {"ok": true, "reason": ""}

func has_hired_bodyguards() -> bool:
    return bodyguard_count > 0 and bodyguard_seconds_left > 0.0

## Every guard Ella has: timed contracts + permanent guards + a 2-game guard. No upper limit (the entourage
## decides how many are on screen; the rest wait as reserves).
func get_bodyguard_count() -> int:
    var n := bodyguard_count if has_hired_bodyguards() else 0
    n += permanent_guards
    if int(hired_agents.get("guards", 0)) > 0:
        n += 1
    return n

## Called by the entourage while guards are deployed with Ella.
func consume_bodyguard_time(seconds: float) -> void:
    if not has_hired_bodyguards() or seconds <= 0.0: return
    bodyguard_seconds_left = maxf(0.0, bodyguard_seconds_left - seconds)
    _dirty = true
    if bodyguard_seconds_left <= 0.0:
        bodyguard_count = 0
        notification_requested.emit("CONTRACT ENDED", "Ella's security detail has stood down. Rehire from GUARDS.")
        save_profile()
        bodyguards_changed.emit(get_bodyguard_count(), 0.0)

# ------------------------------------------------------------------ Ella's store
## Buys / hires a BQEllaCatalog item. Returns {"ok", "reason", "item"}. Rentals add time when bought
## again; owned items can't be bought twice. Guard contracts go through hire_bodyguards().
## currency "coins": vehicles / helicopters / jet / yacht / guard contracts with a price_coins can be paid in
## BQ Coins instead (owner 22 Dec). Everything else is credits only.
func buy_store_item(item_id: String, currency := "credits") -> Dictionary:
    var item := BQEllaCatalog.get_item(item_id)
    if item.is_empty(): return {"ok": false, "reason": "unknown_item"}
    var kind := String(item["kind"])
    if kind == "guards":
        var r := hire_bodyguards(String(item["tier"]), currency)
        r["item"] = item
        if r["ok"]: store_changed.emit(item_id)
        return r
    if int(item["minutes"]) == 0 and item_id in owned_items:
        return {"ok": false, "reason": "already_owned", "item": item}
    var price := int(item["price"])
    var coin_price := BQPriceList.coins(item_id)
    var paid := "%d credits" % price
    if currency == "coins" and coin_price <= 0:
        notification_requested.emit("BQ CREDITS ONLY", "%s can only be bought with BQ Credits" % item["name"])
        return {"ok": false, "reason": "credits_only", "item": item}
    if currency == "coins" and coin_price > 0:
        if not spend_coins(coin_price):
            notification_requested.emit("NOT ENOUGH BQ COINS", "%s costs %d BQ Coins — you have %d" % [item["name"], coin_price, bq_coins])
            return {"ok": false, "reason": "not_enough_coins", "missing": coin_price - bq_coins, "item": item}
        paid = "%d BQ Coins" % coin_price
    elif not spend_credits(price):
        notification_requested.emit("NOT ENOUGH CREDITS", "%s costs %d credits — you have %d" % [item["name"], price, credits])
        return {"ok": false, "reason": "not_enough_credits", "missing": price - credits, "item": item}
    if int(item["minutes"]) > 0:
        rentals[item_id] = float(rentals.get(item_id, 0.0)) + float(item["minutes"]) * 60.0
        notification_requested.emit("HIRED", "%s  •  %d min  •  -%s" % [item["name"], item["minutes"], paid])
    else:
        owned_items.append(item_id)
        notification_requested.emit("PURCHASED", "%s  •  -%s" % [item["name"], paid])
    _dirty = true
    save_profile()
    store_changed.emit(item_id)
    return {"ok": true, "reason": "", "item": item}

func is_item_active(item_id: String) -> bool:
    var item := BQEllaCatalog.get_item(item_id)
    if item.is_empty(): return false
    if String(item["kind"]) == "guards":
        return false   # contracts stack, so a guard contract can always be bought again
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
    add_coins(max(1, reward / 2))
    var scene := get_tree().current_scene
    var progression := scene.get_node_or_null("ProgressionSystem") if scene else null
    var boss := enemy_type == "boss"
    if progression != null and progression.has_method("add_xp"): progression.add_xp(_cfg_xp("boss_kill" if boss else "enemy_kill", max(25,reward*2)))
    add_stat("boss_kills" if boss else "kills", 1)
    if boss: add_stat("kills", 1)
    notification_requested.emit("ENEMY DEFEATED", "+%d credits  •  %s" % [reward,enemy_type.to_upper()])
    _dirty = true
    profile_changed.emit()

func register_damage(amount: int) -> void:
    if amount <= 0: return
    damage_dealt += amount
    add_stat("damage", amount)
    _dirty = true

func register_mission_completion(xp_reward: int) -> void:
    missions_completed += 1
    add_stat("missions", 1)
    add_stat("wins", 1)
    add_credits(max(10,xp_reward/5))
    add_coins(max(25,xp_reward/4))
    # (the mission system already gives the XP; adding it here too paid it out twice)
    notification_requested.emit("MISSION COMPLETE", "+%d XP" % xp_reward)
    consume_agent_game()   # hired agents are paid per game
    _dirty = true
    profile_changed.emit()

func set_active_character(character_id: String) -> void:
    if character_id.is_empty(): return
    active_character_id = character_id
    _dirty = true
    save_profile()
    profile_changed.emit()

## Records a finished career mission, unlocks the next one and saves straight away.
func mark_mission_complete(index: int, mission_count: int = BQMissionCatalog.count()) -> void:
    if index < 0: return
    if not completed_missions.has(index):
        completed_missions.append(index)
        completed_missions.sort()
    unlock_feature("mission_%d" % (index + 1))
    if index + 1 < mission_count:
        unlock_feature("mission_%d" % (index + 2))
        selected_mission_index = index + 1
    else:
        unlock_feature("career_complete")
    _dirty = true
    save_profile()
    profile_changed.emit()

func is_mission_complete(index: int) -> bool:
    return completed_missions.has(index)

func _notification(what: int) -> void:
    # Never lose progress when the game is closed or sent to the background.
    if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_APPLICATION_FOCUS_OUT:
        if _dirty: save_profile()

func unlock_feature(feature_id: String) -> void:
    if feature_id.is_empty() or feature_id in unlocked_features: return
    unlocked_features.append(feature_id)
    _dirty = true
    profile_changed.emit()

func save_profile() -> void:
    var data := {"save_version":SAVE_VERSION,"credits":credits,"bq_coins":bq_coins,"enemies_defeated":enemies_defeated,"missions_completed":missions_completed,"completed_missions":completed_missions,"damage_dealt":damage_dealt,"play_time_seconds":play_time_seconds,"active_character_id":active_character_id,"selected_mission_index":selected_mission_index,"unlocked_features":unlocked_features,"unlocked_heroes":unlocked_heroes,"hired_agents":hired_agents,"permanent_guards":permanent_guards,"progression_level":progression_level,"progression_xp":progression_xp,"progression_total_xp":progression_total_xp,"progression_rewards":progression_rewards,"bodyguard_count":bodyguard_count,"bodyguard_seconds_left":bodyguard_seconds_left,"rentals":rentals,"owned_items":owned_items,"ep":{"blades":ep_blades,"blade_pass_until":ep_blade_pass_until,"owned":ep_owned,"ammo":ep_ammo,"drones":ep_drones,"health_boosts":ep_health_boosts},"zk":{"owned":zk_owned,"equipped":zk_equipped},"st":{"owned":st_owned,"equipped":st_equipped},"ar":{"owned":ar_owned,"equipped":ar_equipped},"gs":{"levels":gs_levels},"stats":stats,"mission_tiers":mission_tiers}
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
    credits=int(parsed.get("credits",0)); bq_coins=int(parsed.get("bq_coins",0)); enemies_defeated=int(parsed.get("enemies_defeated",0)); missions_completed=int(parsed.get("missions_completed",0)); completed_missions.assign(Array(parsed.get("completed_missions",[])).map(func(x): return int(x))); damage_dealt=int(parsed.get("damage_dealt",0)); play_time_seconds=float(parsed.get("play_time_seconds",0.0)); active_character_id=String(parsed.get("active_character_id","ziking")); selected_mission_index=int(parsed.get("selected_mission_index",0)); unlocked_features.assign(Array(parsed.get("unlocked_features",[]))); if parsed.has("unlocked_heroes"):
        unlocked_heroes.assign(Array(parsed.get("unlocked_heroes",["ziking"])))
    else:
        unlocked_heroes = ["ziking"]
    hired_agents = parsed.get("hired_agents", {"bomber":0,"sniper":0,"convoy":0,"guards":0}); permanent_guards = int(parsed.get("permanent_guards",0)); progression_level=int(parsed.get("progression_level",1)); progression_xp=int(parsed.get("progression_xp",0)); progression_total_xp=int(parsed.get("progression_total_xp",0)); progression_rewards.assign(Array(parsed.get("progression_rewards",[])))
    # Chapter 3 arrived: a career that had finished all 6 old missions moves on to mission 7
    if completed_missions.has(selected_mission_index) and selected_mission_index + 1 < BQMissionCatalog.count() and not completed_missions.has(selected_mission_index + 1):
        selected_mission_index += 1
    bodyguard_count=int(parsed.get("bodyguard_count",0)); bodyguard_seconds_left=float(parsed.get("bodyguard_seconds_left",0.0))
    rentals = {}
    var saved_rentals = parsed.get("rentals", {})
    if saved_rentals is Dictionary:
        for k in saved_rentals: rentals[String(k)] = float(saved_rentals[k])
    owned_items.assign(Array(parsed.get("owned_items", [])))
    var ep = parsed.get("ep", {})
    if ep is Dictionary:
        ep_blades = int(ep.get("blades", 0)); ep_blade_pass_until = float(ep.get("blade_pass_until", 0.0))
        ep_owned.assign(Array(ep.get("owned", ["power_speed"])))
        if not ep_owned.has("power_speed"): ep_owned.append("power_speed")
        ep_ammo = {}
        var ammo = ep.get("ammo", {})
        if ammo is Dictionary:
            for k in ammo: ep_ammo[String(k)] = int(ammo[k])
        ep_drones = {}
        var dr = ep.get("drones", {})
        if dr is Dictionary:
            for k in dr: ep_drones[String(k)] = float(dr[k])
        ep_health_boosts = int(ep.get("health_boosts", 0))
    var zk = parsed.get("zk", {})
    if zk is Dictionary:
        zk_owned.assign(Array(zk.get("owned", [])))
        var eq = zk.get("equipped", {})
        zk_equipped = {}
        if eq is Dictionary:
            for k in eq: zk_equipped[String(k)] = String(eq[k])
    _zk_ensure_starter()
    var st = parsed.get("st", {})
    if st is Dictionary:
        st_owned.assign(Array(st.get("owned", [])))
        var seq = st.get("equipped", {})
        st_equipped = {}
        if seq is Dictionary:
            for k in seq: st_equipped[String(k)] = String(seq[k])
    _st_ensure_starter()
    var gsd = parsed.get("gs", {})
    gs_levels = {}
    var lv = gsd.get("levels", {}) if gsd is Dictionary else {}
    if lv is Dictionary:
        for k in lv: gs_levels[String(k)] = clampi(int(lv[k]), 0, BQGoodshinaCatalog.MAX_LEVEL)
    var ar = parsed.get("ar", {})
    if ar is Dictionary:
        ar_owned.assign(Array(ar.get("owned", [])))
        ar_equipped = {}
        var aeq = ar.get("equipped", {})
        if aeq is Dictionary:
            for k in aeq: ar_equipped[String(k)] = Array(aeq[k]).map(func(x): return String(x))
    _ar_ensure_starter()
    stats = {"career": {}, "live": {}}
    var st_saved = parsed.get("stats", {})
    if st_saved is Dictionary:
        for mode in ["career", "live"]:
            var m = st_saved.get(mode, {})
            if m is Dictionary:
                for k in m: stats[mode][String(k)] = int(m[k])
    mission_tiers = {}
    var mt = parsed.get("mission_tiers", {})
    if mt is Dictionary:
        for k in mt: mission_tiers[String(k)] = int(mt[k])
    _last_rank_level = int(rank().get("level", 50))
    credits_changed.emit(credits); coins_changed.emit(bq_coins); profile_changed.emit()

func get_profile() -> Dictionary:
    return {"credits":credits,"enemies_defeated":enemies_defeated,"missions_completed":missions_completed,"completed_missions":completed_missions.duplicate(),"damage_dealt":damage_dealt,"play_time_seconds":play_time_seconds,"active_character_id":active_character_id,"selected_mission_index":selected_mission_index,"unlocked_features":unlocked_features.duplicate(),"progression_level":progression_level,"progression_xp":progression_xp,"progression_total_xp":progression_total_xp,"progression_rewards":progression_rewards.duplicate()}


# ------------------------------------------------------------------ EP STORE
## Every purchase returns {"ok": bool, "reason": String, "missing": int}. Reasons: unknown_item,
## not_enough_credits, already_owned, limit_reached. A purchase takes effect at once.

func _ep_pay(cost: int, label: String) -> Dictionary:
    if cost > 0 and not spend_credits(cost):
        notification_requested.emit("NOT ENOUGH BQ CREDITS", "%s costs %d BQ Credits — you have %d" % [label, cost, credits])
        return {"ok": false, "reason": "not_enough_credits", "missing": cost - credits}
    return {"ok": true, "reason": "", "missing": 0}

func _ep_done(title: String, msg: String) -> Dictionary:
    _dirty = true
    save_profile()
    notification_requested.emit(title, msg)
    ep_inventory_changed.emit()
    return {"ok": true, "reason": "", "missing": 0}

func ep_owns(item_id: String) -> bool:
    return ep_owned.has(item_id)

func ep_has_blade_pass() -> bool:
    return ep_blade_pass_until > Time.get_unix_time_from_system()

func ep_blade_pass_seconds_left() -> int:
    return maxi(0, int(ep_blade_pass_until - Time.get_unix_time_from_system()))

func ep_can_throw_blade() -> bool:
    return ep_has_blade_pass() or ep_blades > 0

## Uses one blade. Returns false when EP has none left (the HUD then offers a refill).
func ep_use_blade() -> bool:
    if ep_has_blade_pass():
        return true
    if ep_blades <= 0:
        return false
    ep_blades -= 1
    _dirty = true
    ep_inventory_changed.emit()
    return true

func ep_buy_blade_pack(pack_id: String) -> Dictionary:
    var pack := BQEPCatalog.blade_pack(pack_id)
    if pack.is_empty(): return {"ok": false, "reason": "unknown_item", "missing": 0}
    var paid := _ep_pay(int(pack["cost"]), "%s blades" % BQEPCatalog.format_count(int(pack["count"])))
    if not paid["ok"]: return paid
    ep_blades += int(pack["count"])
    return _ep_done("BLADES ADDED", "+%s electric blades  •  %s in stock" % [BQEPCatalog.format_count(int(pack["count"])), BQEPCatalog.format_count(ep_blades)])

func ep_buy_blade_pass(sub_id: String) -> Dictionary:
    var sub := BQEPCatalog.find(BQEPCatalog.BLADE_SUBSCRIPTIONS, sub_id)
    if sub.is_empty(): return {"ok": false, "reason": "unknown_item", "missing": 0}
    var paid := _ep_pay(int(sub["cost"]), String(sub["name"]))
    if not paid["ok"]: return paid
    ep_blade_pass_until = maxf(ep_blade_pass_until, Time.get_unix_time_from_system()) + float(sub["minutes"]) * 60.0
    return _ep_done("BLADE PASS ACTIVE", "Unlimited blades  •  %d min left" % (ep_blade_pass_seconds_left() / 60))

func ep_buy_power(power_id: String) -> Dictionary:
    var p := BQEPCatalog.power(power_id)
    if p.is_empty(): return {"ok": false, "reason": "unknown_item", "missing": 0}
    if ep_owns(power_id): return {"ok": false, "reason": "already_owned", "missing": 0}
    var paid := _ep_pay(int(p["cost"]), String(p["name"]))
    if not paid["ok"]: return paid
    ep_owned.append(power_id)
    return _ep_done("POWER UNLOCKED", "%s is ready  •  button: %s" % [p["name"], p["button"]])

func ep_buy_gun(gun_id: String, currency := "credits") -> Dictionary:
    var g := BQEPCatalog.gun(gun_id)
    if g.is_empty(): return {"ok": false, "reason": "unknown_item", "missing": 0}
    if ep_owns(gun_id): return {"ok": false, "reason": "already_owned", "missing": 0}
    if currency == "coins":   # only EP's 2 starter guns have a coin price (owner rule 22 Dec)
        var cc := BQPriceList.coins(gun_id)
        if cc <= 0:
            notification_requested.emit("BQ CREDITS ONLY", "%s can only be bought with BQ Credits" % g["name"])
            return {"ok": false, "reason": "credits_only", "missing": 0}
        if not spend_coins(cc):
            notification_requested.emit("NOT ENOUGH BQ COINS", "%s costs %d BQ Coins — you have %d" % [g["name"], cc, bq_coins])
            return {"ok": false, "reason": "not_enough_coins", "missing": cc - bq_coins}
    else:
        var paid := _ep_pay(int(g["cost"]), String(g["name"]))
        if not paid["ok"]: return paid
    ep_owned.append(gun_id)
    ep_ammo[gun_id] = int(ep_ammo.get(gun_id, 0)) + int(g["ammo"])
    return _ep_done("WEAPON UNLOCKED", "%s equipped  •  %d rounds" % [g["name"], ep_ammo[gun_id]])

func ep_buy_ammo(gun_id: String) -> Dictionary:
    var g := BQEPCatalog.gun(gun_id)
    if g.is_empty(): return {"ok": false, "reason": "unknown_item", "missing": 0}
    if not ep_owns(gun_id): return {"ok": false, "reason": "not_owned", "missing": 0}
    var paid := _ep_pay(int(g["ammo_cost"]), "%s ammo" % g["name"])
    if not paid["ok"]: return paid
    ep_ammo[gun_id] = int(ep_ammo.get(gun_id, 0)) + int(g["ammo_pack"])
    return _ep_done("AMMO ADDED", "%s  •  %d rounds" % [g["name"], ep_ammo[gun_id]])

func ep_gun_ammo(gun_id: String) -> int:
    return int(ep_ammo.get(gun_id, 0))

func ep_use_ammo(gun_id: String, amount := 1) -> bool:
    var have := ep_gun_ammo(gun_id)
    if have < amount: return false
    ep_ammo[gun_id] = have - amount
    _dirty = true
    ep_inventory_changed.emit()
    return true

func ep_rent_drone(drone_id: String, plan_index: int) -> Dictionary:
    var d := BQEPCatalog.find(BQEPCatalog.DRONES, drone_id)
    if d.is_empty() or plan_index < 0 or plan_index >= (d["plans"] as Array).size(): return {"ok": false, "reason": "unknown_item", "missing": 0}
    var plan: Dictionary = d["plans"][plan_index]
    var paid := _ep_pay(int(plan["cost"]), "%s %d min" % [d["name"], plan["minutes"]])
    if not paid["ok"]: return paid
    ep_drones[drone_id] = float(ep_drones.get(drone_id, 0.0)) + float(plan["minutes"]) * 60.0
    return _ep_done("DRONE DEPLOYED", "%s  •  %d:%02d of flight time" % [d["name"], int(ep_drones[drone_id]) / 60, int(ep_drones[drone_id]) % 60])

func ep_drone_seconds(drone_id: String) -> float:
    return float(ep_drones.get(drone_id, 0.0))

## Called each frame by EP's kit while a drone is flying with him.
func ep_consume_drone_time(drone_id: String, seconds: float) -> void:
    var left := ep_drone_seconds(drone_id)
    if left <= 0.0: return
    left = maxf(0.0, left - seconds)
    ep_drones[drone_id] = left
    _dirty = true
    if left <= 0.0:
        var d := BQEPCatalog.find(BQEPCatalog.DRONES, drone_id)
        notification_requested.emit("DRONE RETURNED", "%s flight time is over. Rent more in EP STORE." % d.get("name", "Drone"))
        ep_inventory_changed.emit()

func ep_buy_health_boost() -> Dictionary:
    if ep_health_boosts >= BQEPCatalog.MAX_HEALTH_BOOST_LIMIT: return {"ok": false, "reason": "limit_reached", "missing": 0}
    var item := BQEPCatalog.find(BQEPCatalog.LIFE, "life_max_boost")
    var paid := _ep_pay(int(item["cost"]), String(item["name"]))
    if not paid["ok"]: return paid
    ep_health_boosts += 1
    return _ep_done("TOUGHER", "EP max health +%d (%d/%d boosts)" % [BQEPCatalog.MAX_HEALTH_BOOST, ep_health_boosts, BQEPCatalog.MAX_HEALTH_BOOST_LIMIT])

## Pays for a heal or revive. The caller restores the health.
func ep_pay_life(item_id: String) -> Dictionary:
    var item := BQEPCatalog.find(BQEPCatalog.LIFE, item_id)
    if item.is_empty(): return {"ok": false, "reason": "unknown_item", "missing": 0}
    var paid := _ep_pay(int(item["cost"]), String(item["name"]))
    if not paid["ok"]: return paid
    _dirty = true
    ep_inventory_changed.emit()
    return paid

## Coin pack: a real Google Play purchase when Play Billing is live; free in TEST MODE otherwise.
func ep_claim_coin_pack(pack_id: String) -> Dictionary:
    var pack := BQEPCatalog.find(BQEPCatalog.COIN_PACKS, pack_id)
    if pack.is_empty(): return {"ok": false, "reason": "unknown_item", "missing": 0}
    var pay := get_node_or_null("/root/BQPayments")
    if pay != null and pay.play_available():
        return pay.buy(pack_id)   # real Google Play purchase; coins arrive when Play confirms
    if not BQEPCatalog.TEST_MODE: return {"ok": false, "reason": "payments_not_ready", "missing": 0}
    add_credits(int(pack["coins"]))
    return _ep_done("COINS ADDED", "+%d coins (test mode)  •  balance %d" % [pack["coins"], credits])


# ------------------------------------------------------------------ ZIKING STORE
## Purchases return {"ok": bool, "reason": String, "missing": int} like EP STORE.
## Items with cost -1 have no price yet: free while BQZikingCatalog.TEST_MODE is on.

func _zk_ensure_starter() -> void:
    for id in BQZikingCatalog.STARTER_OWNED:
        if not zk_owned.has(id):
            zk_owned.append(id)
    for slot in BQZikingCatalog.STARTER_EQUIPPED:
        var cur := String(zk_equipped.get(slot, ""))
        if not zk_equipped.has(slot) or (cur != "" and not zk_owned.has(cur)):
            zk_equipped[slot] = BQZikingCatalog.STARTER_EQUIPPED[slot]

func zk_owns(item_id: String) -> bool:
    _zk_ensure_starter()
    return zk_owned.has(item_id)

func zk_equipped_id(slot: String) -> String:
    _zk_ensure_starter()
    return String(zk_equipped.get(slot, ""))

func zk_get_item(item_id: String) -> Dictionary:
    var item := BQZikingCatalog.find(item_id)
    if item.is_empty():
        return {"ok": false, "reason": "unknown_item", "missing": 0}
    if zk_owns(item_id):
        return {"ok": false, "reason": "already_owned", "missing": 0}
    var cost := int(item.get("cost", -1))
    if cost < 0 and not BQZikingCatalog.TEST_MODE:
        notification_requested.emit("COMING SOON", "%s is not on sale yet." % item["name"])
        return {"ok": false, "reason": "not_on_sale", "missing": 0}
    if cost > 0 and not spend_credits(cost):
        notification_requested.emit("NOT ENOUGH BQ CREDITS", "%s costs %d BQ Credits — you have %d" % [item["name"], cost, credits])
        return {"ok": false, "reason": "not_enough_credits", "missing": cost - credits}
    zk_owned.append(item_id)
    var slot := BQZikingCatalog.slot_of(item_id)
    if slot != "":
        zk_equipped[slot] = item_id   # a new item is put on straight away
    _dirty = true
    save_profile()
    notification_requested.emit("ZIKING STORE", "%s is yours%s" % [item["name"], " — equipped" if slot != "" else ""])
    zk_inventory_changed.emit()
    return {"ok": true, "reason": "", "missing": 0}

func zk_equip(item_id: String) -> bool:
    var slot := BQZikingCatalog.slot_of(item_id)
    if slot == "" or not zk_owns(item_id):
        return false
    zk_equipped[slot] = item_id
    _dirty = true
    save_profile()
    zk_inventory_changed.emit()
    return true

func zk_unequip_power() -> void:
    zk_equipped["power"] = ""
    _dirty = true
    save_profile()
    zk_inventory_changed.emit()

func zk_owned_guns() -> Array:
    var out: Array = []
    for g in BQZikingCatalog.GUNS:
        if zk_owns(String(g["id"])):
            out.append(String(g["name"]))
    return out

# ------------------------------------------------------------------ STAR STORE
func _st_ensure_starter() -> void:
    for id in BQStarCatalog.STARTER_OWNED:
        if not st_owned.has(id):
            st_owned.append(id)
    for slot in BQStarCatalog.STARTER_EQUIPPED:
        var cur := String(st_equipped.get(slot, ""))
        if not st_equipped.has(slot) or (cur != "" and not st_owned.has(cur)):
            st_equipped[slot] = BQStarCatalog.STARTER_EQUIPPED[slot]

func st_owns(item_id: String) -> bool:
    _st_ensure_starter()
    return st_owned.has(item_id)

func st_equipped_id(slot: String) -> String:
    _st_ensure_starter()
    return String(st_equipped.get(slot, ""))

func st_get_item(item_id: String) -> Dictionary:
    var item := BQStarCatalog.find(item_id)
    if item.is_empty():
        return {"ok": false, "reason": "unknown_item", "missing": 0}
    if st_owns(item_id):
        return {"ok": false, "reason": "already_owned", "missing": 0}
    if not bool(item.get("enabled", true)):
        notification_requested.emit("NOT ON SALE", "%s is not on sale right now." % item["name"])
        return {"ok": false, "reason": "not_on_sale", "missing": 0}
    var cost := int(item.get("cost", -1))
    if cost < 0 and not BQStarCatalog.TEST_MODE:
        notification_requested.emit("COMING SOON", "%s is not on sale yet." % item["name"])
        return {"ok": false, "reason": "not_on_sale", "missing": 0}
    if cost > 0 and not spend_credits(cost):
        notification_requested.emit("NOT ENOUGH BQ CREDITS", "%s costs %d BQ Credits — you have %d" % [item["name"], cost, credits])
        return {"ok": false, "reason": "not_enough_credits", "missing": cost - credits}
    st_owned.append(item_id)
    var slot := BQStarCatalog.slot_of(item_id)
    if slot != "":
        st_equipped[slot] = item_id
    _dirty = true
    save_profile()
    notification_requested.emit("STAR STORE", "%s is yours — equipped" % item["name"])
    st_inventory_changed.emit()
    return {"ok": true, "reason": "", "missing": 0}

func st_equip(item_id: String) -> bool:
    var slot := BQStarCatalog.slot_of(item_id)
    if slot == "" or not st_owns(item_id):
        return false
    st_equipped[slot] = item_id
    _dirty = true
    save_profile()
    st_inventory_changed.emit()
    return true

func st_unequip_sword() -> void:
    st_equipped["sword"] = ""
    _dirty = true
    save_profile()
    st_inventory_changed.emit()

## Star's swords she owns (names, for the weapon wheel). The equipped one comes first.
func st_owned_sword_names() -> Array:
    var out: Array = []
    var eq := BQStarCatalog.find(st_equipped_id("sword"))
    if not eq.is_empty():
        out.append(String(eq["name"]))
    return out


# ------------------------------------------------------------------ GOODSHINA STORE (power upgrades)
func gs_level(upgrade_id: String) -> int:
    return int(gs_levels.get(upgrade_id, 0))

## Buys the next level of one of Goodshina's upgrades.
func gs_upgrade(upgrade_id: String) -> Dictionary:
    var u := BQGoodshinaCatalog.find(upgrade_id)
    if u.is_empty():
        return {"ok": false, "reason": "unknown_item", "missing": 0}
    var next := gs_level(upgrade_id) + 1
    if next > BQGoodshinaCatalog.MAX_LEVEL:
        return {"ok": false, "reason": "max_level", "missing": 0}
    if not BQGoodshinaCatalog.level_enabled(upgrade_id, next):
        notification_requested.emit("NOT ON SALE", "%s level %d is not on sale right now." % [u["name"], next])
        return {"ok": false, "reason": "not_on_sale", "missing": 0}
    var cost := BQGoodshinaCatalog.level_cost(upgrade_id, next)
    if cost < 0 and not BQGoodshinaCatalog.TEST_MODE:
        notification_requested.emit("COMING SOON", "%s level %d is not on sale yet." % [u["name"], next])
        return {"ok": false, "reason": "not_on_sale", "missing": 0}
    if cost > 0 and not spend_credits(cost):
        notification_requested.emit("NOT ENOUGH BQ CREDITS", "%s level %d costs %d BQ Credits — you have %d" % [u["name"], next, cost, credits])
        return {"ok": false, "reason": "not_enough_credits", "missing": cost - credits}
    gs_levels[upgrade_id] = next
    _dirty = true
    save_profile()
    notification_requested.emit("GOODSHINA STORE", "%s is now level %d" % [u["name"], next])
    gs_inventory_changed.emit()
    return {"ok": true, "reason": "", "missing": 0, "level": next}


# ------------------------------------------------------------------ THE 100 HERO WEAPONS
## Every hero owns weapon #1 and has it on button 1. Buying a weapon puts it straight on a free button
## (or on button 2 when both are full), so its button appears in the city at once.

func _ar_ensure_starter() -> void:
    for h in BQArsenalCatalog.HEROES:
        var sid := BQArsenalCatalog.starter_id(h)
        if not ar_owned.has(sid):
            ar_owned.append(sid)
        var slots: Array = ar_equipped.get(h, [])
        slots = slots.filter(func(x): return String(x) == "" or ar_owned.has(String(x)))
        while slots.size() < BQArsenalCatalog.SLOTS:
            slots.append("")
        if String(slots[0]) == "" and String(slots[1]) != sid:
            slots[0] = sid
        ar_equipped[h] = slots

func ar_owns(item_id: String) -> bool:
    _ar_ensure_starter()
    return ar_owned.has(item_id)

## The two weapon ids on hero `hero_id`'s buttons ("" = empty button).
func ar_slots(hero_id: String) -> Array:
    _ar_ensure_starter()
    return (ar_equipped.get(hero_id, ["", ""]) as Array).duplicate()

func ar_slot_of(item_id: String) -> int:
    var it := BQArsenalCatalog.find(item_id)
    if it.is_empty():
        return -1
    return ar_slots(String(it["hero"])).find(item_id)

func ar_get_item(item_id: String) -> Dictionary:
    var item := BQArsenalCatalog.find(item_id)
    if item.is_empty():
        return {"ok": false, "reason": "unknown_item", "missing": 0}
    if ar_owns(item_id):
        return {"ok": false, "reason": "already_owned", "missing": 0}
    if not BQArsenalCatalog.on_sale(item):
        notification_requested.emit("NOT ON SALE", "%s is not on sale right now." % item["name"])
        return {"ok": false, "reason": "not_on_sale", "missing": 0}
    var cost := BQArsenalCatalog.cost(item)
    if cost < 0 and not BQArsenalCatalog.TEST_MODE:
        notification_requested.emit("COMING SOON", "%s is not on sale yet." % item["name"])
        return {"ok": false, "reason": "not_on_sale", "missing": 0}
    if cost > 0 and not spend_credits(cost):
        notification_requested.emit("NOT ENOUGH BQ CREDITS", "%s costs %d BQ Credits — you have %d" % [item["name"], cost, credits])
        return {"ok": false, "reason": "not_enough_credits", "missing": cost - credits}
    ar_owned.append(item_id)
    var hero := String(item["hero"])
    var slots := ar_slots(hero)
    var free := slots.find("")
    slots[free if free >= 0 else 1] = item_id
    ar_equipped[hero] = slots
    _dirty = true
    save_profile()
    notification_requested.emit("%s STORE" % String(BQArsenalCatalog.HERO_NAMES.get(hero, hero)).to_upper(), "%s is yours — its button is on screen" % item["name"])
    ar_inventory_changed.emit()
    return {"ok": true, "reason": "", "missing": 0}

## Puts an owned weapon on button `slot` (0 or 1). If it was on the other button they swap.
func ar_equip(item_id: String, slot: int) -> bool:
    var item := BQArsenalCatalog.find(item_id)
    if item.is_empty() or not ar_owns(item_id) or slot < 0 or slot >= BQArsenalCatalog.SLOTS:
        return false
    var hero := String(item["hero"])
    var slots := ar_slots(hero)
    var other := slots.find(item_id)
    if other >= 0 and other != slot:
        slots[other] = slots[slot]
    slots[slot] = item_id
    ar_equipped[hero] = slots
    _dirty = true
    save_profile()
    ar_inventory_changed.emit()
    return true

## CHANGE WEAPON: puts the next weapon this hero owns on button W1 (the one that was on W1 moves to
## W2 when W2 was empty or held the new one). Returns the id now on W1.
func ar_cycle(hero_id: String) -> String:
    var mine: Array = []
    for id in ar_owned:
        var it := BQArsenalCatalog.find(id)
        if not it.is_empty() and String(it["hero"]) == hero_id:
            mine.append(id)
    var slots := ar_slots(hero_id)
    var cur := String(slots[0]) if not slots.is_empty() else ""
    if mine.size() < 2:
        return cur
    var nxt := String(mine[(mine.find(cur) + 1) % mine.size()])
    if nxt == String(slots[1]) and mine.size() > 2:
        nxt = String(mine[(mine.find(nxt) + 1) % mine.size()])
    if String(slots[1]) == "" or nxt == String(slots[1]):
        slots[1] = cur
    slots[0] = nxt
    ar_equipped[hero_id] = slots
    _dirty = true
    save_profile()
    ar_inventory_changed.emit()
    return nxt

func ar_unequip(hero_id: String, slot: int) -> void:
    var slots := ar_slots(hero_id)
    if slot >= 0 and slot < slots.size():
        slots[slot] = ""
    ar_equipped[hero_id] = slots
    _dirty = true
    save_profile()
    ar_inventory_changed.emit()


# ------------------------------------------------------------------ COMMANDO RANK, STATS, MISSION TIERS
func _cfg() -> Node:
    return get_node_or_null("/root/BQLiveConfig")

func _cfg_xp(action: String, fallback: int) -> int:
    var c := _cfg()
    return c.xp_for(action, fallback) if c != null else fallback

func _is_live() -> bool:
    var o := get_node_or_null("/root/BQOnline")
    return o != null and bool(o.get("in_room"))

## Adds to a lifetime stat (career or live) and to this game's session count.
func add_stat(stat_key: String, amount: int = 1, live = null) -> void:
    if amount == 0: return
    var is_live: bool = bool(live) if live != null else _is_live()
    var mode := "live" if is_live else "career"
    stats[mode][stat_key] = int(stats[mode].get(stat_key, 0)) + amount
    session[stat_key] = int(session.get(stat_key, 0)) + amount
    _dirty = true

func stat(stat_name: String, mode := "all") -> int:
    if mode == "all":
        return int(stats["career"].get(stat_name, 0)) + int(stats["live"].get(stat_name, 0))
    return int(stats.get(mode, {}).get(stat_name, 0))

func start_session() -> void:
    session = {}
    add_stat("games", 1)

func session_summary() -> String:
    var r := rank()
    return "This game:  %d kills  •  %d shots  •  %d damage\nRank: LEVEL %d — %s  (%d XP)" % [
        int(session.get("kills", 0)), int(session.get("shots", 0)), int(session.get("damage", 0)),
        int(r.get("level", 50)), String(r.get("name", "")), progression_total_xp]

## Commando rank from total XP (level 50 = lowest, level 1 = highest).
func rank() -> Dictionary:
    var c := _cfg()
    if c == null:
        return {"level": 50, "name": "Amateur Commando I", "xp": 0, "next_xp": 0, "progress": 0.0}
    return c.rank_for_xp(progression_total_xp)

func _check_rank_up() -> void:
    var r := rank()
    var lvl := int(r.get("level", 50))
    if _last_rank_level == 0:
        _last_rank_level = lvl
    elif lvl < _last_rank_level:
        _last_rank_level = lvl
        rank_changed.emit(lvl, String(r.get("name", "")))
        notification_requested.emit("RANK UP!", "LEVEL %d — %s" % [lvl, String(r.get("name", ""))])

## The tier a mission is played at next (1 = Street … 5 = Nightmare). Each player has their own.
func mission_tier(index: int) -> int:
    var c := _cfg()
    var top: int = c.max_tier() if c != null else 1
    return clampi(int(mission_tiers.get(str(index), 0)) + 1, 1, top)

func clear_mission_tier(index: int, tier: int) -> void:
    if tier > int(mission_tiers.get(str(index), 0)):
        mission_tiers[str(index)] = tier
        _dirty = true

## Returns true if a hero is unlocked and playable on this profile.
func is_hero_unlocked(hero_id: String) -> bool:
    if hero_id == "ziking" or hero_id.is_empty():
        return true
    return hero_id in unlocked_heroes

## Buys a hero with credits (Goodshina 5000, EP 7500) or marks as unlocked after IAP (Star $10, Ella $25).
func unlock_hero(hero_id: String) -> Dictionary:
    if is_hero_unlocked(hero_id):
        return {"ok": true, "reason": "already_unlocked"}
    var cost := BQPriceList.credits("hero_" + hero_id, 0)
    var usd := BQPriceList.usd("hero_" + hero_id)
    if cost > 0:
        if not spend_credits(cost):
            notification_requested.emit("NOT ENOUGH CREDITS", "%s costs %d credits — you have %d" % [hero_id.capitalize(), cost, credits])
            return {"ok": false, "reason": "not_enough_credits", "missing": cost - credits}
    elif usd > 0.0:
        # Real-money IAP flow (Google Play Billing / test mode)
        var pay := get_node_or_null("/root/BQPayments")
        if pay != null and pay.has_method("play_available") and pay.play_available():
            return pay.buy("hero_" + hero_id)
    if hero_id not in unlocked_heroes:
        unlocked_heroes.append(hero_id)
    _dirty = true
    save_profile()
    notification_requested.emit("HERO UNLOCKED", "%s is now playable!" % hero_id.capitalize())
    profile_changed.emit()
    return {"ok": true, "reason": ""}

## Hires an agent for games play (or permanent guard): "hire_guard_perm", "hire_guard_2games", "hire_convoy_5games", "hire_agent_bomber", "hire_agent_sniper".
func hire_agent(agent_id: String, currency := "credits") -> Dictionary:
    var e := BQPriceList.entry(agent_id)
    if e.is_empty():
        return {"ok": false, "reason": "unknown_agent"}
    var cost := int(e.get("price_credits", 0))
    var usd := float(e.get("price_usd", 0.0))
    if currency == "coins":   # owner rule 22 Dec: agents are BQ Credits only
        notification_requested.emit("BQ CREDITS ONLY", "%s can only be hired with BQ Credits" % e.get("name", agent_id))
        return {"ok": false, "reason": "credits_only"}
    if cost > 0:
        if not spend_credits(cost):
            notification_requested.emit("NOT ENOUGH CREDITS", "%s costs %d credits" % [e.get("name", agent_id), cost])
            return {"ok": false, "reason": "not_enough_credits", "missing": cost - credits}
    elif usd > 0.0:
        var pay := get_node_or_null("/root/BQPayments")
        if pay != null and pay.has_method("play_available") and pay.play_available():
            return pay.buy(agent_id)
    var games := int(e.get("games", 0))
    match agent_id:
        "hire_guard_perm":
            permanent_guards += 1   # no cap (owner, 21 Dec)
        "hire_guard_2games":
            hired_agents["guards"] = int(hired_agents.get("guards", 0)) + games
        "hire_convoy_5games":
            hired_agents["convoy"] = int(hired_agents.get("convoy", 0)) + games
        "hire_agent_bomber":
            hired_agents["bomber"] = int(hired_agents.get("bomber", 0)) + games
        "hire_agent_sniper":
            hired_agents["sniper"] = int(hired_agents.get("sniper", 0)) + games
    _dirty = true
    save_profile()
    notification_requested.emit("AGENT HIRED", "%s hired!" % e.get("name", agent_id))
    if agent_id in ["hire_guard_perm", "hire_guard_2games"]:
        bodyguards_changed.emit(get_bodyguard_count(), bodyguard_seconds_left)
    profile_changed.emit()
    return {"ok": true, "reason": ""}

## Consumes 1 game from active hired agents countdown (called on game finish).
func consume_agent_game() -> void:
    for k in hired_agents:
        if int(hired_agents[k]) > 0:
            hired_agents[k] = int(hired_agents[k]) - 1
            if int(hired_agents[k]) == 0:
                notification_requested.emit("CONTRACT ENDED", "%s contract has expired." % k.capitalize())
    _dirty = true
    save_profile()
