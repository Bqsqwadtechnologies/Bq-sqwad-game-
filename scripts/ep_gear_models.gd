extends RefCounted
class_name BQEPGearModels
## Procedural 3D models for EP's store items: the electric throwing blade, every firearm and both drones.
## The same builders are used in the game (in EP's hand / in flight) and in the EP STORE preview.

const EP_BLUE := Color(0.2, 0.6, 1.0)
const ARC_WHITE := Color(0.82, 0.93, 1.0)

static func mat(color: Color, metallic := 0.6, roughness := 0.35) -> StandardMaterial3D:
    var m := StandardMaterial3D.new()
    m.albedo_color = color
    m.metallic = metallic
    m.roughness = roughness
    return m

static func glow(color: Color, energy := 4.0, alpha := 1.0) -> StandardMaterial3D:
    var m := StandardMaterial3D.new()
    m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    m.albedo_color = Color(color.r, color.g, color.b, alpha)
    if alpha < 1.0:
        m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
        m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
    m.emission_enabled = true
    m.emission = color
    m.emission_energy_multiplier = energy
    m.cull_mode = BaseMaterial3D.CULL_DISABLED
    return m

static func box(parent: Node3D, size: Vector3, pos: Vector3, material: Material, rot := Vector3.ZERO) -> MeshInstance3D:
    var mi := MeshInstance3D.new()
    var bm := BoxMesh.new()
    bm.size = size
    mi.mesh = bm
    mi.position = pos
    mi.rotation = rot
    mi.material_override = material
    mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    parent.add_child(mi)
    return mi

static func cyl(parent: Node3D, radius: float, length: float, pos: Vector3, material: Material, rot := Vector3(PI * 0.5, 0, 0), top := -1.0) -> MeshInstance3D:
    var mi := MeshInstance3D.new()
    var cm := CylinderMesh.new()
    cm.top_radius = radius if top < 0.0 else top
    cm.bottom_radius = radius
    cm.height = length
    cm.radial_segments = 12
    cm.rings = 1
    mi.mesh = cm
    mi.position = pos
    mi.rotation = rot
    mi.material_override = material
    mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    parent.add_child(mi)
    return mi

## EP's electric blade: a three-pronged curved throwing blade (about 34 cm across) with glowing edges
## and a charged core. It spins flat while it flies. Child "Spinner" is the part that rotates.
static func build_blade(scale_m := 1.0) -> Node3D:
    var root := Node3D.new()
    root.name = "EPBlade"
    var spin := Node3D.new()
    spin.name = "Spinner"
    root.add_child(spin)
    var steel := mat(Color(0.72, 0.8, 0.9), 0.9, 0.18)
    var edge := glow(EP_BLUE, 5.0)
    var core := glow(ARC_WHITE, 6.0)
    var hub := cyl(spin, 0.055, 0.03, Vector3.ZERO, steel, Vector3.ZERO)
    hub.name = "Hub"
    cyl(spin, 0.03, 0.035, Vector3.ZERO, core, Vector3.ZERO)
    for i in 3:
        var arm := Node3D.new()
        arm.rotation.y = TAU * float(i) / 3.0
        spin.add_child(arm)
        # each prong is three short segments that bend backwards like a crescent
        var prev := Vector3(0.05, 0, 0)
        for s in 3:
            var ang := 0.42 * float(s)
            var length := 0.06 - 0.008 * float(s)
            var dir := Vector3(cos(ang), 0, sin(ang))
            var mid := prev + dir * length * 0.5
            box(arm, Vector3(length, 0.008, 0.032 - 0.008 * float(s)), mid, steel, Vector3(0, -ang, 0))
            box(arm, Vector3(length, 0.01, 0.006), mid + Vector3(-dir.z, 0, dir.x) * -0.016, edge, Vector3(0, -ang, 0))
            prev += dir * length
    # soft electric halo so the blade reads as a glowing disc at speed
    var halo := MeshInstance3D.new()
    var tm := TorusMesh.new()
    tm.inner_radius = 0.15
    tm.outer_radius = 0.18
    tm.rings = 24
    tm.ring_segments = 6
    halo.mesh = tm
    halo.material_override = glow(EP_BLUE, 3.0, 0.45)
    halo.name = "Halo"
    spin.add_child(halo)
    root.scale = Vector3.ONE * scale_m
    return root

## Firearms. Every gun points along +Z with its grip at the origin, so it sits in a hand bone.
static func build_gun(kind: String, accent: Color) -> Node3D:
    var g := Node3D.new()
    g.name = "Gun_" + kind
    var body := mat(Color(0.09, 0.1, 0.12), 0.7, 0.35)
    var trim := mat(Color(0.35, 0.38, 0.42), 0.85, 0.25)
    var light := glow(accent, 4.0)
    match kind:
        "single", "double":
            box(g, Vector3(0.035, 0.11, 0.045), Vector3(0, -0.04, -0.01), body, Vector3(-0.25, 0, 0))   # grip
            box(g, Vector3(0.04, 0.05, 0.2), Vector3(0, 0.03, 0.06), body)                            # slide
            box(g, Vector3(0.042, 0.012, 0.18), Vector3(0, 0.058, 0.06), light)                       # energy rail
            cyl(g, 0.012, 0.05, Vector3(0, 0.03, 0.18), trim)
            if kind == "double":
                box(g, Vector3(0.03, 0.09, 0.03), Vector3(0, -0.04, 0.09), body)                      # SMG magazine
        "spread":
            box(g, Vector3(0.04, 0.1, 0.05), Vector3(0, -0.05, -0.02), body, Vector3(-0.3, 0, 0))
            box(g, Vector3(0.05, 0.06, 0.32), Vector3(0, 0.02, 0.12), body)
            cyl(g, 0.022, 0.4, Vector3(-0.012, 0.035, 0.38), trim)
            cyl(g, 0.022, 0.4, Vector3(0.012, 0.035, 0.38), trim)
            box(g, Vector3(0.055, 0.03, 0.12), Vector3(0, -0.01, 0.3), light)                        # pump
        "rail":
            box(g, Vector3(0.04, 0.1, 0.05), Vector3(0, -0.05, -0.02), body, Vector3(-0.3, 0, 0))
            box(g, Vector3(0.05, 0.07, 0.45), Vector3(0, 0.02, 0.18), body)
            for i in 4:
                var ring := cyl(g, 0.04, 0.02, Vector3(0, 0.02, 0.15 + 0.1 * i), light)
                ring.name = "Coil%d" % i
            box(g, Vector3(0.012, 0.012, 0.6), Vector3(0, 0.02, 0.5), light)
            cyl(g, 0.02, 0.12, Vector3(0, 0.08, 0.1), trim)                                           # scope
        "auto":
            box(g, Vector3(0.05, 0.12, 0.06), Vector3(0, -0.07, -0.05), body)
            box(g, Vector3(0.1, 0.1, 0.25), Vector3(0, 0.0, 0.05), body)
            var barrels := Node3D.new()
            barrels.name = "Barrels"
            barrels.position = Vector3(0, 0, 0.32)
            g.add_child(barrels)
            for i in 6:
                var a := TAU * float(i) / 6.0
                cyl(barrels, 0.012, 0.36, Vector3(cos(a) * 0.035, sin(a) * 0.035, 0.0), trim)
            cyl(barrels, 0.05, 0.02, Vector3(0, 0, 0.12), light)
            box(g, Vector3(0.12, 0.08, 0.1), Vector3(0.09, -0.04, 0.0), mat(Color(0.2, 0.18, 0.1), 0.5, 0.5))  # ammo box
        "launcher":
            box(g, Vector3(0.04, 0.1, 0.05), Vector3(0, -0.06, -0.02), body, Vector3(-0.3, 0, 0))
            cyl(g, 0.065, 0.42, Vector3(0, 0.03, 0.15), body)
            cyl(g, 0.07, 0.03, Vector3(0, 0.03, 0.36), light)
            box(g, Vector3(0.02, 0.05, 0.08), Vector3(0, 0.11, 0.05), trim)
        "chain":
            box(g, Vector3(0.04, 0.1, 0.05), Vector3(0, -0.05, -0.02), body, Vector3(-0.3, 0, 0))
            box(g, Vector3(0.05, 0.06, 0.38), Vector3(0, 0.02, 0.12), body)
            box(g, Vector3(0.04, 0.05, 0.14), Vector3(0, 0.0, -0.12), body)                          # stock
            for i in 3:
                cyl(g, 0.018, 0.018, Vector3(0, 0.06, 0.05 + i * 0.1), light, Vector3.ZERO)
            cyl(g, 0.014, 0.18, Vector3(0, 0.02, 0.38), trim)
        _:
            box(g, Vector3(0.04, 0.05, 0.2), Vector3(0, 0.03, 0.06), body)
    var muzzle := Marker3D.new()
    muzzle.name = "Muzzle"
    muzzle.position = Vector3(0, 0.03, {"single": 0.21, "double": 0.21, "spread": 0.58, "rail": 0.8, "auto": 0.52, "launcher": 0.37, "chain": 0.47}.get(kind, 0.2))
    g.add_child(muzzle)
    return g

## Drones that follow EP. "drone_gun" carries a twin cannon; "drone_blade" has a blade launcher ring.
static func build_drone(drone_id: String) -> Node3D:
    var d := Node3D.new()
    d.name = "EPDrone_" + drone_id
    var shell := mat(Color(0.08, 0.1, 0.14), 0.8, 0.25)
    var trim := mat(Color(0.75, 0.8, 0.88), 0.9, 0.2)
    var light := glow(EP_BLUE if drone_id == "drone_blade" else Color(1.0, 0.6, 0.2), 4.5)
    var body := MeshInstance3D.new()
    var sm := SphereMesh.new()
    sm.radius = 0.2
    sm.height = 0.22
    body.mesh = sm
    body.material_override = shell
    d.add_child(body)
    box(d, Vector3(0.18, 0.03, 0.26), Vector3(0, 0.08, 0), trim)
    var eye := MeshInstance3D.new()
    var em := SphereMesh.new()
    em.radius = 0.05
    em.height = 0.1
    eye.mesh = em
    eye.material_override = light
    eye.position = Vector3(0, 0, 0.18)
    d.add_child(eye)
    for i in 4:
        var a := PI * 0.25 + i * PI * 0.5
        var arm_dir := Vector3(cos(a), 0, sin(a))
        box(d, Vector3(0.34, 0.025, 0.04), arm_dir * 0.2, shell, Vector3(0, -a, 0))
        cyl(d, 0.03, 0.06, arm_dir * 0.36 + Vector3(0, 0.02, 0), trim, Vector3.ZERO)
        var rotor := cyl(d, 0.13, 0.008, arm_dir * 0.36 + Vector3(0, 0.06, 0), glow(Color(0.7, 0.85, 1.0), 1.5, 0.35), Vector3.ZERO)
        rotor.name = "Rotor%d" % i
    if drone_id == "drone_gun":
        cyl(d, 0.022, 0.26, Vector3(-0.06, -0.1, 0.14), trim)
        cyl(d, 0.022, 0.26, Vector3(0.06, -0.1, 0.14), trim)
        box(d, Vector3(0.2, 0.06, 0.14), Vector3(0, -0.1, 0.02), shell)
    else:
        var launcher := cyl(d, 0.12, 0.04, Vector3(0, -0.12, 0.05), light, Vector3.ZERO)
        launcher.name = "Launcher"
        var b := build_blade(0.7)
        b.position = Vector3(0, -0.15, 0.05)
        b.name = "LoadedBlade"
        d.add_child(b)
    var lamp := OmniLight3D.new()
    lamp.light_color = (light as StandardMaterial3D).emission
    lamp.light_energy = 0.8
    lamp.omni_range = 2.0
    d.add_child(lamp)
    return d
