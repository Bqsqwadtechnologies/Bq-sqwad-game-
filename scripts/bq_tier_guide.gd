extends CanvasLayer
class_name BQTierGuide
## HOW TIERS WORK (owner brief 24 Dec 2026: "teach the user how to use this thing, everything").
## A page-by-page guide to the live ladder. Opens by itself the FIRST time a player starts a live tier match
## (BQTierParts.setup), and any time from the pause menu (🏆 HOW TIERS WORK). NEXT / BACK / CLOSE.

const SAVE_PATH := "user://bq_tier_guide.cfg"
const SKY := Color(0.36, 0.72, 1.0)
const GOLD := Color(1.0, 0.8, 0.28)

static func pages() -> Array:
	return [
		["THE LADDER", "Live play is a ladder from TIER 50 (the start) up to TIER 35 (the finale, Crown of Landly). Every arena has up to 60 players: 15 teams of 4."],
		["PROMOTE · STAY · DROP", "When the match ends, teams are ranked by points. In Tier 50 the top 3 teams go UP. From Tier 49 up: top 4 go UP, places 5–12 STAY, the last 3 DROP a tier. Your first match after a promotion is safe: you can't drop."],
		["PARTS", "Most tiers come in PARTS — 2 to 6 of them. A banner shows PART 2 OF 4 and so on. Every new part makes the enemies stronger (more life, more damage, they see you from further away), and your team gets bonus points for surviving into it."],
		["POINTS", "Kills, bosses and the tier's own objectives (keys, gold, clinics, airships...) give your team points. The objective line at the top left tells you what to do right now. Bosses come in phases: when one roars and glows, his IRON SKIN is on — wait for it to wear off, then hit him."],
		["TWO CURRENCIES", "GOLD BQ COINS rent vehicles inside a match: the helicopter and each tier's special car. BLUE BQ CREDITS buy weapons, agents, bodyguards and heroes. Rewards grow with every tier."],
		["STAY ALIVE", "Pause (II) to reload weapons, reload life, eat, change or buy weapons, and hire agents. In live matches the pause lasts only 20 seconds — the war doesn't wait. Stand still to plant, repair or crack a safe; any hit restarts it."],
		["YOUR RECAP", "Everything you do is counted: kills, best gun, longest kill, biggest purchase, tier results. Your MONTHLY RECAP opens on the 14th of each month and your YEARLY RECAP from 14 December. Open it any time from the pause menu."],
	]

static func seen() -> bool:
	var c := ConfigFile.new()
	return c.load(SAVE_PATH) == OK and bool(c.get_value("guide", "seen", false))

static func set_seen() -> void:
	var c := ConfigFile.new()
	c.set_value("guide", "seen", true)
	c.save(SAVE_PATH)

var page := 0
var title_label: Label
var body_label: Label
var count_label: Label

func _ready() -> void:
	layer = 55
	process_mode = Node.PROCESS_MODE_ALWAYS
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.6)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var panel := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.04, 0.08, 0.16, 0.97)
	sb.border_color = GOLD
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(22)
	sb.set_content_margin_all(26)
	panel.add_theme_stylebox_override("panel", sb)
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.custom_minimum_size = Vector2(620, 300)
	panel.position = Vector2(-310, -170)
	add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	panel.add_child(box)
	count_label = Label.new()
	count_label.add_theme_color_override("font_color", SKY)
	box.add_child(count_label)
	title_label = Label.new()
	title_label.add_theme_font_size_override("font_size", 30)
	title_label.add_theme_color_override("font_color", GOLD)
	box.add_child(title_label)
	body_label = Label.new()
	body_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body_label.custom_minimum_size = Vector2(560, 120)
	body_label.add_theme_font_size_override("font_size", 19)
	box.add_child(body_label)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	box.add_child(row)
	for spec in [["BACK", back], ["NEXT", next], ["CLOSE", close]]:
		var b := Button.new()
		b.name = String(spec[0]).capitalize() + "Button"
		b.text = spec[0]
		b.custom_minimum_size = Vector2(0, 54)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(spec[1])
		row.add_child(b)
	_show()

func _show() -> void:
	var p: Array = pages()[page]
	count_label.text = "HOW TIERS WORK · %d / %d" % [page + 1, pages().size()]
	title_label.text = p[0]
	body_label.text = p[1]

func next() -> void:
	if page >= pages().size() - 1:
		close()
		return
	page += 1
	_show()

func back() -> void:
	page = maxi(0, page - 1)
	_show()

func close() -> void:
	set_seen()
	queue_free()
