import bpy, math, sys
TAG = sys.argv[sys.argv.index('--tag')+1] if '--tag' in sys.argv else ''
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=(sys.argv[sys.argv.index('--glb')+1] if '--glb' in sys.argv else 'ep.glb'))
scn = bpy.context.scene
arm = [o for o in bpy.data.objects if o.type=="ARMATURE"][0]
arm.animation_data_create()
print("ACTIONS",[a.name for a in bpy.data.actions])
for t in arm.animation_data.nla_tracks: t.mute = True
acts={a.name.split('_EP')[0].split('|')[-1]:a for a in bpy.data.actions}
print(acts.keys())
cam = bpy.data.objects.new("Cam", bpy.data.cameras.new("Cam")); scn.collection.objects.link(cam); scn.camera = cam
ang = float(sys.argv[sys.argv.index("--angle")+1]) if "--angle" in sys.argv else 35
r = 3.6; a = math.radians(ang)
cam.location = (r*math.sin(a), -r*math.cos(a), 1.0); cam.rotation_euler = (math.radians(90), 0, a)
for rot, e in (((50, 0, 30), 3.0), ((-30, 0, 200), 1.5)):
    L = bpy.data.objects.new("L", bpy.data.lights.new("L", 'SUN')); L.data.energy = e; L.rotation_euler = tuple(math.radians(x) for x in rot); scn.collection.objects.link(L)
scn.world = bpy.data.worlds.new("W"); scn.world.color = (0.35, 0.38, 0.42)
scn.render.engine = 'CYCLES'; scn.cycles.device = 'CPU'; scn.cycles.samples = 8
scn.render.resolution_x = 300; scn.render.resolution_y = 420
shots = [("rest", None, 1), ("idle", "idle", 15), ("walk", "walk", 9), ("run", "run", 6), ("speed_run", "speed_run", 4), ("jump", "jump", 16), ("attack", "attack", 7),
         ("blade_shot", "blade_shot", 15), ("speed_burst", "speed_burst", 9), ("electric_surge", "electric_surge", 24), ("dodge", "dodge", 4), ("hurt", "hurt", 4), ("defeat", "defeat", 45), ("victory", "victory", 20), ("talk", "talk", 13)]
for label, act, f in shots:
    arm.animation_data.action = acts[act] if act else None
    if not act:
        for b in arm.pose.bones: b.rotation_euler = (0,0,0); b.location = (0,0,0)
    if act and arm.animation_data.action_suggested_slot if False else False: pass
    if act and hasattr(arm.animation_data,'action_slot') and arm.animation_data.action.slots: arm.animation_data.action_slot = arm.animation_data.action.slots[0]
    scn.frame_set(f)
    scn.render.filepath = f'/tmp/poses/{TAG}{ang:.0f}_{label}.png'
    bpy.ops.render.render(write_still=True)
