extends SceneTree
# SQWAD rules (no server needed): auto placement picks your own sqwad while it has a seat, else the fullest
# sqwad that is not full, else a new one; lobby counts; nobody can be removed; invites need a free seat.
const OS_SCRIPT := preload("res://scripts/online_session.gd")
var failures: Array[String] = []
func _check(cond: bool, msg: String) -> void:
	print(("PASS  " if cond else "FAIL  ") + msg)
	if not cond:
		failures.append(msg)

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var rooms := {"AAAAA": {"players": 2}, "BBBBB": {"players": 3}, "CCCCC": {"players": 4}}
	_check(OS_SCRIPT.pick_squad(rooms, "") == "BBBBB", "a new player joins the fullest sqwad that still has a seat")
	_check(OS_SCRIPT.pick_squad({"CCCCC": {"players": 4}}, "") == "", "when every sqwad is full a new sqwad is opened")
	_check(OS_SCRIPT.pick_squad({}, "") == "", "with no sqwads online a new sqwad is opened")
	_check(OS_SCRIPT.pick_squad(rooms, "AAAAA") == "AAAAA", "you go back to your own sqwad while it has a seat")
	_check(OS_SCRIPT.pick_squad(rooms, "ZZZZZ") == "ZZZZZ", "your own sqwad is kept even when nobody else in it is online")
	_check(OS_SCRIPT.pick_squad(rooms, "CCCCC") == "BBBBB", "if your seat was taken while your network was down you are placed in another sqwad")
	_check(OS_SCRIPT.pick_squad(rooms, "", 4, {"BBBBB": true}) == "AAAAA", "a sqwad that turned out full is skipped")
	var members := {"p1": {"code": "AAAAA", "players": 1}, "p2": {"code": "AAAAA", "players": 2}, "p3": {"code": "BBBBB", "players": 1}}
	var lr: Dictionary = OS_SCRIPT.lobby_rooms(members)
	_check(int(lr["AAAAA"]["players"]) == 2 and int(lr["BBBBB"]["players"]) == 1, "the lobby counts every member of each sqwad")
	members.erase("p1")   # the first member drops out: the sqwad stays listed by the other member
	lr = OS_SCRIPT.lobby_rooms(members)
	_check(lr.has("AAAAA"), "a sqwad stays findable when its first member drops out")

	var online := root.get_node("BQOnline")
	_check(online.remove_member("p2") == false, "nobody can remove a member from a sqwad")
	_check(online.has_method("invite_friends"), "members can invite friends")
	online.squad_code = ""
	_check(String(online.invite_friends()).begins_with("PLAY LIVE FIRST"), "no invite before you have a sqwad")
	online.squad_code = "QWERT"
	_check(online.invite_text().find("QWERT") >= 0, "the invite message carries the sqwad code")
	_check(online.get_squad_code() == "QWERT", "your sqwad is remembered while offline")
	online._remember_squad("ASDFG")
	var cfg := ConfigFile.new()
	cfg.load("user://online.cfg")
	_check(String(cfg.get_value("squad", "code", "")) == "ASDFG", "your sqwad is saved on the phone")
	print("RESULT: %d failure(s)" % failures.size())
	quit(1 if failures.size() > 0 else 0)
