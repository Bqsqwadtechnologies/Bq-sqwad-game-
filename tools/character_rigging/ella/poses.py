import bpy, math, sys
glb=sys.argv[sys.argv.index('--glb')+1];ang=float(sys.argv[sys.argv.index('--angle')+1]);tag=sys.argv[sys.argv.index('--tag')+1]
bpy.ops.wm.read_factory_settings(use_empty=True);bpy.ops.import_scene.gltf(filepath=glb)
scn=bpy.context.scene
arm=[o for o in bpy.data.objects if o.type=="ARMATURE"][0];me=[o for o in bpy.data.objects if o.type=='MESH'][0]
print('VG',[g.name for g in me.vertex_groups])
arm.animation_data_create()
for t in arm.animation_data.nla_tracks: t.mute=True
acts={a.name.split('|')[-1]:a for a in bpy.data.actions}
cam=bpy.data.objects.new("Cam",bpy.data.cameras.new("Cam"));scn.collection.objects.link(cam);scn.camera=cam
r=4.0;a=math.radians(ang);cam.location=(r*math.sin(a),-r*math.cos(a),0.95);cam.rotation_euler=(math.radians(90),0,a)
for rot,e in (((50,0,30),3.0),((-30,0,200),1.5)):
    L=bpy.data.objects.new("L",bpy.data.lights.new("L",'SUN'));L.data.energy=e;L.rotation_euler=tuple(math.radians(x) for x in rot);scn.collection.objects.link(L)
scn.world=bpy.data.worlds.new("W");scn.world.color=(0.45,0.48,0.52)
scn.render.engine='CYCLES';scn.cycles.device='CPU';scn.cycles.samples=8
scn.render.resolution_x=260;scn.render.resolution_y=400
shots=[("idle","idle",15),("walk","walk",9),("run","run",6),("attack","attack",7),("tech_construct","tech_construct",30),("ring_teleport","ring_teleport",20),("systems_override","systems_override",18),("drone_command","drone_command",40),("tech_overdrive","tech_overdrive",30),("hack","hack",30),("climb_ladder","climb_ladder",10),("car_enter","car_enter",40),("shoot","shoot",5),("victory","victory",20)]
for label,act,f in shots:
    arm.animation_data.action=acts[act] if act else None
    if act and arm.animation_data.action.slots: arm.animation_data.action_slot=arm.animation_data.action.slots[0]
    if not act:
        for b in arm.pose.bones: b.rotation_euler=(0,0,0);b.location=(0,0,0)
    scn.frame_set(f);scn.render.filepath=f'/tmp/el/poses/{tag}{ang:.0f}_{label}.png';bpy.ops.render.render(write_still=True)
