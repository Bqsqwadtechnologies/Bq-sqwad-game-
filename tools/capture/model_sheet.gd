extends SceneTree
## Renders a GLB in Godot, posed at several animation clips, to PNG files (visual QA for models and clips).
## godot --path . -s res://tools/capture/model_sheet.gd -- <res://model.glb> <out_prefix> <clip:time,clip:time,...> [yaw_deg] [distance] [height]
func _init() -> void:
    var a := OS.get_cmdline_user_args()
    var path: String = a[0]
    var out: String = a[1]
    var clips: PackedStringArray = a[2].split(",")
    var yaw := deg_to_rad(float(a[3])) if a.size() > 3 else deg_to_rad(25.0)
    var dist := float(a[4]) if a.size() > 4 else 4.0
    var hgt := float(a[5]) if a.size() > 5 else 1.0
    var root := Node3D.new()
    get_root().add_child(root)
    var env := WorldEnvironment.new()
    env.environment = Environment.new()
    env.environment.background_mode = Environment.BG_COLOR
    env.environment.background_color = Color(0.62, 0.67, 0.72)
    env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
    env.environment.ambient_light_color = Color(0.7, 0.72, 0.75)
    env.environment.ambient_light_energy = 0.6
    root.add_child(env)
    var sun := DirectionalLight3D.new()
    sun.rotation_degrees = Vector3(-45, 35, 0)
    sun.light_energy = 1.6
    root.add_child(sun)
    var floor_m := MeshInstance3D.new()
    var pm := PlaneMesh.new(); pm.size = Vector2(40, 40)
    floor_m.mesh = pm
    root.add_child(floor_m)
    var model := (load(path) as PackedScene).instantiate() as Node3D
    root.add_child(model)
    var cam := Camera3D.new()
    root.add_child(cam)
    cam.position = Vector3(sin(yaw) * dist, hgt + dist * 0.12, cos(yaw) * dist)
    cam.look_at(Vector3(0, hgt, 0))
    cam.current = true
    var players := model.find_children("*", "AnimationPlayer", true, false)
    var ap: AnimationPlayer = players[0] if not players.is_empty() else null
    if ap != null:
        print("CLIPS ", ap.get_animation_list())
    for c in clips:
        var parts := c.split(":")
        var clip := parts[0]
        var t := float(parts[1]) if parts.size() > 1 else 0.0
        if ap != null and ap.has_animation(clip):
            ap.play(clip)
            ap.seek(t, true)
            ap.pause()
        elif clip != "static":
            print("MISSING ", clip)
        for i in 3:
            await process_frame
        await RenderingServer.frame_post_draw
        var img := get_root().get_texture().get_image()
        img.save_png("%s_%s.png" % [out, clip])
    print("SHEET DONE")
    quit()
