# Render Ziking's poses to check the rig. Run:
# blender -b --python poses.py -- --glb ziking.glb --angle 30 --tag zk [--hide Ziking_Sword_Back] [--shots '[["label","clip",frame],...]'] [--samples 8 --w 260 --h 400]
import bpy, math, sys, json
A = lambda k, d: sys.argv[sys.argv.index(k)+1] if k in sys.argv else d
glb = A('--glb', 'ziking.glb'); ang = float(A('--angle', '30')); tag = A('--tag', 'zk')
bpy.ops.wm.read_factory_settings(use_empty=True); bpy.ops.import_scene.gltf(filepath=glb)
scn = bpy.context.scene
arm = [o for o in bpy.data.objects if o.type == "ARMATURE"][0]
for h in [x for x in A('--hide', '').split(',') if x]:
    for o in bpy.data.objects:
        if o.name.startswith(h): o.hide_render = True
arm.animation_data_create()
for t in arm.animation_data.nla_tracks: t.mute = True
acts = {a.name.split('|')[-1]: a for a in bpy.data.actions}
cam = bpy.data.objects.new("Cam", bpy.data.cameras.new("Cam")); scn.collection.objects.link(cam); scn.camera = cam
r = 4.2; a = math.radians(ang); cam.location = (r*math.sin(a), -r*math.cos(a), 0.95); cam.rotation_euler = (math.radians(90), 0, a)
for rot, e in (((50, 0, 30), 3.0), ((-30, 0, 200), 1.5)):
    L = bpy.data.objects.new("L", bpy.data.lights.new("L", 'SUN')); L.data.energy = e; L.rotation_euler = tuple(math.radians(x) for x in rot); scn.collection.objects.link(L)
scn.world = bpy.data.worlds.new("W"); scn.world.color = (0.30, 0.32, 0.36)
scn.render.engine = 'CYCLES'; scn.cycles.device = 'CPU'; scn.cycles.samples = int(A('--samples', '8'))
scn.render.resolution_x = int(A('--w', '260')); scn.render.resolution_y = int(A('--h', '400'))
shots = json.loads(A('--shots', 'null')) or [["rest", None, 1], ["idle", "idle", 15], ["walk", "walk", 9], ["run", "run", 6], ["sprint", "sprint", 5], ["jump", "jump", 16],
    ["attack", "attack", 14], ["kick", "kick", 12], ["block", "block", 12], ["sword_draw", "sword_draw", 8], ["sword_idle", "sword_idle", 15],
    ["cut1", "sword_attack", 10], ["cut2", "sword_attack", 22], ["cut3", "sword_attack", 34], ["heavy", "sword_heavy", 16], ["shoot", "shoot", 6],
    ["control", "control", 10], ["control2", "control", 22], ["guard", "control_guard", 10], ["guard2", "control_guard", 24], ["wave", "command_wave", 14],
    ["wave2", "command_wave", 28], ["rally", "rally", 12], ["rally2", "rally", 30], ["dodge", "dodge", 4], ["hurt", "hurt", 4], ["defeat", "defeat", 45], ["victory", "victory", 20], ["talk", "talk", 13]]
for label, act, f in shots:
    arm.animation_data.action = acts[act] if act else None
    if act and arm.animation_data.action.slots: arm.animation_data.action_slot = arm.animation_data.action.slots[0]
    if not act:
        for b in arm.pose.bones: b.rotation_euler = (0, 0, 0); b.location = (0, 0, 0)
    scn.frame_set(f); scn.render.filepath = f'/tmp/poses/{tag}{ang:.0f}_{label}.png'; bpy.ops.render.render(write_still=True)
