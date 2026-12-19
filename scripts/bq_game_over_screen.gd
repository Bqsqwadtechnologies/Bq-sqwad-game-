extends CanvasLayer
## GAME OVER: the hero went down with no extra life left. No refill, no revive — play again or go home.
## live = true: out of the live match (back to the homepage only).

const HOME_SCENE := "res://scenes/home_page.tscn"

var live := false
var title_label: Label

func _ready() -> void:
	layer = 95
	process_mode = Node.PROCESS_MODE_ALWAYS
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(root)
	var bg := ColorRect.new()
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.12, 0.0, 0.02, 0.0)
	root.add_child(bg)
	create_tween().tween_property(bg, "color:a", 0.86, 0.8)
	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_CENTER)
	box.custom_minimum_size = Vector2(420, 300)
	box.position = Vector2(-210, -150)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 12)
	root.add_child(box)
	title_label = Label.new()
	title_label.text = "GAME OVER"
	title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_label.add_theme_font_size_override("font_size", 54)
	title_label.add_theme_color_override("font_color", Color(1.0, 0.2, 0.25))
	box.add_child(title_label)
	var sub := Label.new()
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sub.add_theme_font_size_override("font_size", 16)
	sub.text = ("You were taken out of the live match." if live else "Your hero has fallen. No lives left.") \
		+ "\nThere is no life refill — grab the extra life next time."
	box.add_child(sub)
	var stats := Label.new()
	stats.name = "Stats"
	stats.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	stats.add_theme_font_size_override("font_size", 14)
	stats.add_theme_color_override("font_color", Color(0.8, 0.86, 0.95))
	var gs := get_node_or_null("/root/BQGameState")
	if gs != null and gs.has_method("session_summary"):
		stats.text = gs.session_summary()
	box.add_child(stats)
	if not live:
		box.add_child(_button("↻  PLAY AGAIN", play_again))
	box.add_child(_button("⌂  HOMEPAGE", go_home))
	get_tree().paused = true

func _button(text: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(260, 54)
	b.add_theme_font_size_override("font_size", 20)
	b.pressed.connect(cb)
	return b

func play_again() -> void:
	get_tree().paused = false
	get_tree().reload_current_scene()

func go_home() -> void:
	get_tree().paused = false
	var o := get_node_or_null("/root/BQOnline")
	if o != null and o.has_method("leave_room"):
		o.leave_room()
	get_tree().change_scene_to_file(HOME_SCENE)
