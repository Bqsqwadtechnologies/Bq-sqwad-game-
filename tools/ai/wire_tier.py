#!/usr/bin/env python3
"""Wire a new live tier N (built on BQTierMission) into the game, the same way Tiers 50-45 are wired.
usage: wire_tier.py N "TITLE" GLYPH "r,g,b" "HUD TAG" "notice tail" '{"tier block json"}' '{"ladder json"}'
Edits: online_session.gd (lobby, preload, join_tierN, is_tierN, seat lock, settle chain, HUD side),
main.gd (mission), home_page.gd (button + handler + joined notice), bq_ladder.gd (DEFAULT + TOP_TIER),
data/live_config.json (tierN block + ladder N). Idempotent: skips a file that already has tier N."""
import sys, json, re, os
ROOT = os.environ.get("REPO", "/tmp/game")
N = int(sys.argv[1]); P = N + 1
title, glyph, rgb, hudtag, tail = sys.argv[2:7]
block = json.loads(sys.argv[7]); ladder = json.loads(sys.argv[8])
def rd(p): return open(os.path.join(ROOT, p)).read()
def wr(p, s): open(os.path.join(ROOT, p), "w").write(s)
def rep(s, a, b, p):
    if a not in s: sys.exit("anchor not found in %s: %s" % (p, a[:80]))
    return s.replace(a, b, 1)

p = "scripts/online_session.gd"; s = rd(p)
if "join_tier%d" % N not in s:
    s = rep(s, 'const T%d := preload("res://scripts/live_tier%d.gd")' % (P, P),
        'const T%d := preload("res://scripts/live_tier%d.gd")\nconst T%d_LOBBY := "realtime:bq-t%d-lobby"\nconst T%d := preload("res://scripts/live_tier%d.gd")' % (P, P, N, N, N, N), p)
    s = rep(s, "    if live_tier == %d:\n        return T%d_LOBBY" % (P, P),
        "    if live_tier == %d:\n        return T%d_LOBBY\n    if live_tier == %d:\n        return T%d_LOBBY" % (N, N, P, P), p)
    s = rep(s, "func join_tier50() -> void:", """## TIER %d — %s: only players promoted from Tier %d. Same seating (15 teams of 4 per arena).
func join_tier%d() -> bool:
    if not T%d.can_enter(get_node_or_null("/root/BQGameState")):
        status_changed.emit("TIER %d is locked — finish in the top places of Tier %d to be promoted.")
        return false
    if live_tier != %d and (in_room or not tier50_seat.is_empty()):
        leave_room()
    if live_tier != %d:
        _t50_joined = false
    live_tier = %d
    _join_tier_seat()
    return true

func join_tier50() -> void:""" % (N, title, P, N, N, N, P, N, N, N), p)
    s = rep(s, "or live_tier == %d) and seat_lock" % P, "or live_tier == %d or live_tier == %d) and seat_lock" % (P, N), p)
    s = rep(s, "func is_tier%d() -> bool:\n    return not tier50_seat.is_empty() and live_tier == %d" % (P, P),
        "func is_tier%d() -> bool:\n    return not tier50_seat.is_empty() and live_tier == %d\n\nfunc is_tier%d() -> bool:\n    return not tier50_seat.is_empty() and live_tier == %d" % (P, P, N, N), p)
    s = rep(s, "(T%d.settle(_t50_list()) if live_tier == %d else" % (P, P), "(T%d.settle(_t50_list()) if live_tier == %d else T%d.settle(_t50_list()) if live_tier == %d else" % (N, N, P, P), p)
    s = re.sub(r'\("([^"]*)" if live_tier == %d else' % P, lambda m: '("%s" if live_tier == %d else "%s" if live_tier == %d else' % (hudtag, N, m.group(1), P), s, count=1)
    wr(p, s)

p = "scripts/main.gd"; s = rd(p)
if "is_tier%d()" % N not in s:
    a = "\t\tt%d.setup(player, online)\n" % P
    s = rep(s, a, a + """\t# TIER %d LIVE — %s (scripts/tier%d_mission.gd); only for players promoted from Tier %d
\tif online != null and online.has_method("is_tier%d") and online.is_tier%d():
\t\tvar t%d := BQTier%dMission.new()
\t\tt%d.name = "Tier%dMission"
\t\tadd_child(t%d)
\t\tt%d.setup(player, online)
""" % (N, title, N, P, N, N, N, N, N, N, N, N), p)
    wr(p, s)

p = "scripts/home_page.gd"; s = rd(p)
if "_on_tier%d_pressed" % N not in s:
    a = "Color(0.35, 0.38, 0.45), _on_tier%d_pressed)\n" % P
    s = rep(s, a, a + """\tvar t%d_open := BQTier%d.can_enter(gs49)
\t_modal_button(vb, "%s  TIER %d — %s" if t%d_open else "🔒  TIER %d — TOP 4 IN TIER %d TO UNLOCK", Color(%s) if t%d_open else Color(0.35, 0.38, 0.45), _on_tier%d_pressed)
""" % (N, N, glyph, N, title, N, N, P, rgb, N, N), p)
    s = rep(s, "func _on_host_pressed() -> void:", """## TIER %d LIVE (promoted from Tier %d): %s.
func _on_tier%d_pressed() -> void:
\tvar online := _online()
\tif online == null or not online.has_method("join_tier%d"):
\t\treturn
\tif not BQTier%d.can_enter(get_node_or_null("/root/BQGameState")):
\t\t_show_notice("TIER %d IS LOCKED — FINISH TOP 4 IN TIER %d TO BE PROMOTED")
\t\treturn
\t_show_notice("TIER %d — THE SERVER IS PICKING YOUR TEAM...")
\tonline.join_tier%d()

func _on_host_pressed() -> void:""" % (N, P, title, N, N, N, N, P, N, N), p)
    s = rep(s, '\tif online != null and online.has_method("is_tier%d") and online.is_tier%d():' % (P, P),
        '\tif online != null and online.has_method("is_tier%d") and online.is_tier%d():\n\t\t_show_notice("TIER %d • %s • ARENA %%s • TEAM %%d — %s" %% [code, int(online.tier50_seat["team"]) + 1])\n\telif online != null and online.has_method("is_tier%d") and online.is_tier%d():' % (N, N, N, title, tail, P, P), p)
    wr(p, s)

p = "scripts/bq_ladder.gd"; s = rd(p)
if '"%d": {' % N not in s:
    l = ladder
    line = '\t"%d": {"promote": %d, "stay": %d, "relegate": %d,\n\t\t"promoted": %s, "stay_reward": %s, "relegated": %s},\n}' % (
        N, l["promote"], l["stay"], l["relegate"],
        *[json.dumps(l[k], separators=(", ", ": ")) for k in ("promoted", "stay_reward", "relegated")])
    i = s.index("\n}\nconst TOP_TIER")
    s = s[:i] + "\n" + line + s[i + 2:]
    s = re.sub(r"const TOP_TIER := \d+[^\n]*", "const TOP_TIER := %d   # highest tier built so far; promotion out of it is kept for when Tier %d ships" % (N, N - 1), s)
    wr(p, s)

p = "data/live_config.json"; d = json.loads(rd(p))
d["tier%d" % N] = block
d.setdefault("ladder", {})[str(N)] = {"promote": ladder["promote"], "stay": ladder["stay"], "relegate": ladder["relegate"],
    "promoted": ladder["promoted"], "stay_reward": ladder["stay_reward"], "relegated": ladder["relegated"]}
wr(p, json.dumps(d, indent=2, ensure_ascii=False) + "\n")
print("wired tier", N)
