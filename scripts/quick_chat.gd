class_name BQQuickChat
extends Control
## QUICK CHAT for online squads: tap CHAT, pick one of 8 short calls, every teammate sees it for 5 s.
## Light instead of voice (no microphone, no audio data, works on any phone/network). Spam-safe: one call
## every 1.5 s; in Tier 49/50 only your own team sees your calls.

const PHRASES := ["FOLLOW ME!", "NEED HELP!", "ENEMY HERE!", "ON MY WAY", "PROTECT THE TARGET!", "GOOD JOB!", "WAIT FOR ME", "LET'S GO!"]
const SHOW_SECONDS := 5.0
const MAX_LINES := 4
const SEND_GAP := 1.5

var session: Node
var button: Button
var panel: GridContainer
var feed: VBoxContainer
var _last_send := -10.0

static func phrase(i: int) -> String:
	return PHRASES[i] if i >= 0 and i < PHRASES.size() else ""

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	button = Button.new()
	button.name = "QuickChatButton"
	button.text = "CHAT"
	button.anchor_left = 0.5; button.anchor_right = 0.5
	button.offset_left = 180; button.offset_right = 250; button.offset_top = 4; button.offset_bottom = 34
	button.add_theme_font_size_override("font_size", 14)
	button.pressed.connect(func(): panel.visible = not panel.visible)
	add_child(button)
	panel = GridContainer.new()
	panel.name = "QuickChatPanel"
	panel.columns = 2
	panel.anchor_left = 0.5; panel.anchor_right = 0.5
	panel.offset_left = -200; panel.offset_right = 200; panel.offset_top = 40
	panel.visible = false
	for i in PHRASES.size():
		var b := Button.new()
		b.name = "Phrase%d" % i
		b.text = PHRASES[i]
		b.custom_minimum_size = Vector2(190, 38)
		b.add_theme_font_size_override("font_size", 14)
		b.pressed.connect(pick.bind(i))
		panel.add_child(b)
	add_child(panel)
	feed = VBoxContainer.new()
	feed.name = "QuickChatFeed"
	feed.anchor_left = 0.0; feed.anchor_right = 0.0
	feed.offset_left = 12; feed.offset_right = 400; feed.offset_top = 120
	feed.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(feed)
	if session != null and session.has_signal("quick_chat"):
		session.quick_chat.connect(show_line)
	refresh()

func refresh() -> void:
	var on := session != null and bool(session.get("in_room"))
	button.visible = on
	if not on:
		panel.visible = false

func _process(_d: float) -> void:
	if session != null and button.visible != bool(session.get("in_room")):
		refresh()

## Send call i (returns false when too soon after the last one or not in a room).
func pick(i: int) -> bool:
	panel.visible = false
	var now := Time.get_ticks_msec() / 1000.0
	if now - _last_send < SEND_GAP or session == null or not session.has_method("send_quick_chat"):
		return false
	_last_send = now
	return session.send_quick_chat(i)

func show_line(who: String, text: String, mine: bool) -> void:
	var l := Label.new()
	l.text = "%s: %s" % [who, text]
	l.add_theme_font_size_override("font_size", 16)
	l.add_theme_color_override("font_color", Color(0.45, 1.0, 0.6) if mine else Color(1.0, 0.92, 0.5))
	l.add_theme_color_override("font_outline_color", Color(0.02, 0.05, 0.12))
	l.add_theme_constant_override("outline_size", 6)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	feed.add_child(l)
	while feed.get_child_count() > MAX_LINES:
		var old := feed.get_child(0)
		feed.remove_child(old)
		old.queue_free()
	var tw := l.create_tween()
	tw.tween_interval(SHOW_SECONDS - 0.6)
	tw.tween_property(l, "modulate:a", 0.0, 0.6)
	tw.tween_callback(l.queue_free)
