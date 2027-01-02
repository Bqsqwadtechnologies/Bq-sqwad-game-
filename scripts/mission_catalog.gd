extends RefCounted
class_name BQMissionCatalog
## BQ SQWAD 27 career: every story mission in one place (the homepage list and the mission system both read it).
## Mission types:
##   "reach"  – go to the marker and press ACTION (the original missions)
##   "squad"  – a gang spawns at the marker; defeat all of them
##   "patrol" – run through the checkpoints in order; "time_limit" seconds, or 0 for no clock
##   "uplink" – plant the BQ uplink at the marker (ACTION), stay in its ring while it uploads, survive the waves;
##              at 100 % it fires an EMP that drops every attacker (BQUplinkSetPiece)

const CHAPTERS := [
	{"title": "CHAPTER 1  •  THE SIGNAL", "story": "A strange signal is pulsing across Landly City. The BQ Sqwad moves in to find out who sent it."},
	{"title": "CHAPTER 2  •  DARK HORIZON", "story": "Overlord Vortex is beaten, but his machines are still running the city's grid. Shut them down."},
	{"title": "CHAPTER 3  •  LANDLY RISING", "story": "Vortex's gangs are back on the streets and he is planning his return. Take the city back, block by block."},
	{"title": "CHAPTER 4  •  BREAK THE JAM", "story": "Vortex's last trick: a jammer that has cut every BQ channel in Landly. Plant an uplink in Central Park, hold it while it breaks through, and let it answer with an EMP."},
]

const MISSIONS := [
	{"chapter": 0, "type": "reach", "title": "Signal in Landly City", "sector": "Commercial Boulevard",
		"objective": "Investigate the anomalous telemetry beacon on Commercial Boulevard.",
		"xp": 150, "credits": 30, "center": Vector3(26.0, 0.1, -26.0), "prompt": "INVESTIGATE TELEMETRY",
		"image": "res://assets/ui/missions/mission_1.jpg"},
	{"chapter": 0, "type": "reach", "title": "Secure Tactical Arena", "sector": "Tactical Arena (Boss Encounter)",
		"objective": "Defeat Overlord Vortex or secure the relay in the Tactical Arena.",
		"xp": 200, "credits": 50, "center": Vector3(-36.0, 0.1, -36.0), "prompt": "SECURE RELAY",
		"image": "res://assets/ui/missions/mission_2.jpg"},
	{"chapter": 0, "type": "reach", "title": "Report to BQ Sqwad HQ", "sector": "HQ Bastion Canopy",
		"objective": "Return to the BQ Sqwad HQ entrance canopy to deliver intelligence.",
		"xp": 350, "credits": 75, "center": Vector3(0.0, 0.1, 38.0), "prompt": "UPLOAD INTEL",
		"image": "res://assets/ui/missions/mission_hq.jpg"},
	{"chapter": 1, "type": "reach", "title": "Dark Horizon: Power Substation", "sector": "Auxiliary Grid Node",
		"objective": "Overlord Vortex left an auxiliary grid node active. Neutralize and reboot the relay.",
		"xp": 300, "credits": 60, "center": Vector3(45.0, 0.1, -45.0), "prompt": "REBOOT GRID",
		"image": "res://assets/ui/missions/mission_4.jpg"},
	{"chapter": 1, "type": "reach", "title": "Dark Horizon: Cipher Bastion", "sector": "Commercial Alley",
		"objective": "Decrypt the scrambled communications terminal in Commercial Alley.",
		"xp": 400, "credits": 90, "center": Vector3(-20.0, 0.1, 20.0), "prompt": "DECRYPT DATA",
		"image": "res://assets/ui/missions/mission_5.jpg"},
	{"chapter": 1, "type": "reach", "title": "Dark Horizon: Skyward Extraction", "sector": "HQ Skydeck",
		"objective": "Assemble the squad at the BQ Sqwad HQ Skydeck for tactical debrief.",
		"xp": 500, "credits": 110, "center": Vector3(0.0, 0.1, 44.0), "prompt": "SECURE SKYDECK",
		"image": "res://assets/ui/missions/mission_6.jpg"},
	# ---------------- Chapter 3: Landly Rising ----------------
	{"chapter": 2, "type": "squad", "title": "Street Sweep", "sector": "Commercial Alley",
		"objective": "A Vortex gang has taken Commercial Alley. Defeat all of them.",
		"xp": 450, "credits": 100, "center": Vector3(-20.0, 0.1, 20.0), "prompt": "DEFEAT THE GANG",
		"squad": ["city_guard", "city_guard", "city_guard"],
		"image": "res://assets/ui/home/tile_training.jpg"},
	{"chapter": 2, "type": "patrol", "title": "Relay Run", "sector": "Boulevard → Substation → Arena",
		"objective": "Re-arm the three city relays before Vortex's hackers lock them. Reach every checkpoint in time.",
		"xp": 500, "credits": 110, "time_limit": 150,
		"points": [Vector3(26.0, 0.1, -26.0), Vector3(45.0, 0.1, -45.0), Vector3(-36.0, 0.1, -36.0)],
		"center": Vector3(-36.0, 0.1, -36.0), "prompt": "ARM RELAY",
		"image": "res://assets/ui/missions/mission_4.jpg"},
	{"chapter": 2, "type": "squad", "title": "Drone Swarm", "sector": "Auxiliary Grid Node",
		"objective": "Gunners are guarding a drone nest at the substation. Take them all down.",
		"xp": 550, "credits": 120, "center": Vector3(45.0, 0.1, -45.0), "prompt": "CLEAR THE NEST",
		"squad": ["street_drone", "street_drone", "city_guard"],
		"image": "res://assets/ui/home/tile_live.jpg"},
	{"chapter": 2, "type": "patrol", "title": "Courier Chase", "sector": "HQ → Alley → Boulevard",
		"objective": "Carry the stolen access codes across the city before they expire.",
		"xp": 600, "credits": 130, "time_limit": 120,
		"points": [Vector3(0.0, 0.1, 38.0), Vector3(-20.0, 0.1, 20.0), Vector3(26.0, 0.1, -26.0)],
		"center": Vector3(26.0, 0.1, -26.0), "prompt": "DELIVER CODES",
		"image": "res://assets/ui/missions/mission_1.jpg"},
	{"chapter": 2, "type": "squad", "title": "Elite Lockdown", "sector": "Tactical Arena",
		"objective": "Vortex's elite riflemen have locked down the arena. Break the lockdown.",
		"xp": 700, "credits": 150, "center": Vector3(-36.0, 0.1, -36.0), "prompt": "BREAK THE LOCKDOWN",
		"squad": ["elite_guard", "elite_guard", "city_guard", "city_guard"],
		"image": "res://assets/ui/missions/mission_2.jpg"},
	{"chapter": 2, "type": "squad", "title": "Vortex Returns", "sector": "Tactical Arena",
		"objective": "Overlord Vortex is back with his elite guard at the Tactical Arena. End this for good.",
		"xp": 1000, "credits": 250, "center": Vector3(-40.0, 0.1, -42.0), "prompt": "DEFEAT VORTEX",
		"squad": ["boss", "elite_guard", "elite_guard"],
		"image": "res://assets/ui/home/tile_boss.jpg"},
	# ---------------- Chapter 4: Break the Jam ----------------
	{"chapter": 3, "type": "uplink", "title": "Break the Jam", "sector": "Central Park",
		"objective": "Plant the BQ uplink in Central Park and keep it uploading. Vortex's squads will try to take it.",
		"xp": 1100, "credits": 260, "center": Vector3(36.0, 0.1, 40.0), "prompt": "PLANT UPLINK",
		"image": "res://assets/ui/missions/mission_3.jpg"},
]

static func count() -> int:
	return MISSIONS.size()

static func get_mission(i: int) -> Dictionary:
	return MISSIONS[clampi(i, 0, MISSIONS.size() - 1)]

static func chapter_of(i: int) -> Dictionary:
	return CHAPTERS[int(get_mission(i).get("chapter", 0))]

static func image(i: int) -> String:
	return String(get_mission(i).get("image", "res://assets/ui/missions/mission_1.jpg"))

## True for the first mission of a chapter (the game shows the chapter's story then).
static func opens_chapter(i: int) -> bool:
	return i == 0 or int(get_mission(i).get("chapter", 0)) != int(get_mission(i - 1).get("chapter", 0))
