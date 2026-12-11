extends CanvasLayer
class_name BQCreditsScreen

## Professionally designed BQ Credits Screen.
## Celebrates the creators, Umogane family character roster, Landly City lore, and tech stack.

signal credits_closed

func _ready() -> void:
	layer = 100
	_build_ui()

func _build_ui() -> void:
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(root)

	# Dark frosted backdrop
	var backdrop := ColorRect.new()
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	backdrop.color = Color(0.02, 0.05, 0.09, 0.96)
	root.add_child(backdrop)

	# Scrollable credits container
	var scroll := ScrollContainer.new()
	scroll.set_anchors_preset(Control.PRESET_FULL_RECT)
	scroll.set_offset(SIDE_LEFT, 40)
	scroll.set_offset(SIDE_RIGHT, -40)
	scroll.set_offset(SIDE_TOP, 30)
	scroll.set_offset(SIDE_BOTTOM, -90)
	root.add_child(scroll)

	var vbox := VBoxContainer.new()
	vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vbox.add_theme_constant_override("separation", 18)
	scroll.add_child(vbox)

	# Title
	_add_header(vbox, "BQ SQWAD: LANDLY CITY", Color(0.25, 0.88, 1.0), 32)
	_add_label(vbox, "ORIGINAL SUPERHERO ACTION SAGA • OFFICIAL CREDITS", Color(1.0, 0.82, 0.25), 14, true)
	_add_divider(vbox)

	# Executive Creator
	_add_section(vbox, "CREATOR, DIRECTOR & LEAD ARCHITECT", "Isaac Umogane (Isaac Oshiomole)")
	_add_section(vbox, "UNIVERSE & INTELLECTUAL PROPERTY", "The Umogane Family / BQ Sqwad Universe")
	_add_divider(vbox)

	# Character Cast & Roles
	_add_header(vbox, "THE BQ SQWAD HEROES", Color(0.35, 0.95, 0.65), 20)
	_add_roster_entry(vbox, "ZIKING (Isaac Umogane)", "Squad Leader / Tactical Mind & Telekinetic Controller", "Superpower: Absolute Command Field & Kinetic Guard")
	_add_roster_entry(vbox, "GOODSHINA (Goodness Umogane)", "Stealth Operative / Reconnaissance & Infiltration", "Superpower: Disappearance, Quantum Blink & Yellow Electricity")
	_add_roster_entry(vbox, "STAR (Esther Umogane)", "Aerial Combat Specialist / High-Altitude Interceptor", "Superpower: Flight, Radiant Hand Energy & Twin Blades")
	_add_roster_entry(vbox, "ELLA (Emmanuella Umogane)", "Technology Architect / Gadgeteer & Portal Master", "Superpower: Ring Teleportation & Autonomous Tech Constructs")
	_add_roster_entry(vbox, "EP (Ephraim Umogane)", "Vanguard Speedster & High-Velocity Striker", "Superpower: Hyper-Velocity Dash & Energy Blade Projection")
	_add_divider(vbox)

	# World & District Design
	_add_header(vbox, "LANDLY CITY ENVIRONMENT", Color(1.0, 0.85, 0.35), 20)
	_add_section(vbox, "DISTRICT LAYOUT", "10-Meter Modular Urban Grid, Monolithic BQ Sqwad HQ Bastion")
	_add_section(vbox, "ZONES & INFRASTRUCTURE", "Commercial Neon Boulevard, Tactical Training Arena, Wet Asphalt Highways")
	_add_divider(vbox)

	# Technology & Engineering
	_add_header(vbox, "TECHNOLOGY & ENGINE", Color(0.45, 0.75, 1.0), 20)
	_add_section(vbox, "GAME ENGINE", "Godot Engine 4.7.2 • GL Compatibility Mobile Pipeline")
	_add_section(vbox, "VISUAL PIPELINE", "PBR Shading, ACES Tonemapping, Screen-Space Reflections, Bloom")
	_add_section(vbox, "CONTROLS & PLATFORMS", "Dual Touch Virtual Stick & Orbit Drag, Native Android & Desktop")
	_add_divider(vbox)

	# Closing
	_add_header(vbox, "THANK YOU FOR DEFENDING LANDLY CITY", Color(0.95, 0.98, 1.0), 18)
	_add_label(vbox, "BQ SQWAD WILL RETURN IN SECTOR 2.", Color(0.65, 0.80, 0.95), 13, true)

	# Close Button (Fixed at bottom)
	var close_btn := Button.new()
	close_btn.text = "RETURN TO GAME"
	close_btn.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	close_btn.position = Vector2(-120, -65)
	close_btn.size = Vector2(240, 48)
	close_btn.add_theme_font_size_override("font_size", 16)
	close_btn.add_theme_color_override("font_color", Color(0.9, 0.98, 1.0))
	
	var btn_style := StyleBoxFlat.new()
	btn_style.bg_color = Color(0.08, 0.22, 0.36, 0.95)
	btn_style.border_width_bottom = 2
	btn_style.border_width_top = 2
	btn_style.border_width_left = 2
	btn_style.border_width_right = 2
	btn_style.border_color = Color(0.25, 0.85, 1.0)
	btn_style.corner_radius_top_left = 6
	btn_style.corner_radius_top_right = 6
	btn_style.corner_radius_bottom_left = 6
	btn_style.corner_radius_bottom_right = 6
	close_btn.add_theme_stylebox_override("normal", btn_style)
	root.add_child(close_btn)

	close_btn.pressed.connect(func():
		credits_closed.emit()
		queue_free()
	)

func _add_header(parent: Control, text: String, color: Color, size: int) -> void:
	var lbl := Label.new()
	lbl.text = text
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.add_theme_font_size_override("font_size", size)
	lbl.add_theme_color_override("font_color", color)
	parent.add_child(lbl)

func _add_label(parent: Control, text: String, color: Color, size: int, center := false) -> void:
	var lbl := Label.new()
	lbl.text = text
	if center:
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.add_theme_font_size_override("font_size", size)
	lbl.add_theme_color_override("font_color", color)
	parent.add_child(lbl)

func _add_section(parent: Control, title: String, content: String) -> void:
	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 2)
	var t_lbl := Label.new()
	t_lbl.text = title
	t_lbl.add_theme_font_size_override("font_size", 13)
	t_lbl.add_theme_color_override("font_color", Color(1.0, 0.82, 0.22))
	vbox.add_child(t_lbl)

	var c_lbl := Label.new()
	c_lbl.text = content
	c_lbl.add_theme_font_size_override("font_size", 15)
	c_lbl.add_theme_color_override("font_color", Color(0.88, 0.95, 1.0))
	vbox.add_child(c_lbl)
	parent.add_child(vbox)

func _add_roster_entry(parent: Control, hero_name: String, role: String, powers: String) -> void:
	var panel := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.04, 0.10, 0.16, 0.75)
	style.border_width_left = 3
	style.border_color = Color(0.25, 0.85, 1.0)
	style.content_margin_left = 12
	style.content_margin_top = 8
	style.content_margin_right = 12
	style.content_margin_bottom = 8
	panel.add_theme_stylebox_override("panel", style)

	var vbox := VBoxContainer.new()
	var h_lbl := Label.new()
	h_lbl.text = hero_name
	h_lbl.add_theme_font_size_override("font_size", 16)
	h_lbl.add_theme_color_override("font_color", Color(0.35, 0.95, 1.0))
	vbox.add_child(h_lbl)

	var r_lbl := Label.new()
	r_lbl.text = role
	r_lbl.add_theme_font_size_override("font_size", 13)
	r_lbl.add_theme_color_override("font_color", Color(0.85, 0.92, 1.0))
	vbox.add_child(r_lbl)

	var p_lbl := Label.new()
	p_lbl.text = powers
	p_lbl.add_theme_font_size_override("font_size", 12)
	p_lbl.add_theme_color_override("font_color", Color(1.0, 0.85, 0.35))
	vbox.add_child(p_lbl)

	panel.add_child(vbox)
	parent.add_child(panel)

func _add_divider(parent: Control) -> void:
	var div := ColorRect.new()
	div.custom_minimum_size = Vector2(0, 1)
	div.color = Color(0.2, 0.45, 0.65, 0.45)
	parent.add_child(div)
