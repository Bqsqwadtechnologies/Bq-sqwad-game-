# Ziking from his Mixamo rig + Mixamo motion-capture clips, with the Ash Steel Sword moved over from the old model.
# Run: blender -b --python build_ziking_mixamo.py -- <ziking_mixamo_rig.fbx> <anims dir> <old ziking.glb (sword source)> <out.glb>
import bpy, glob, os, sys, mathutils
def FC(a):
    if hasattr(a, 'fcurves'): return list(a.fcurves)
    out = []
    for l in a.layers:
        for st in l.strips:
            for cb in st.channelbags: out += list(cb.fcurves)
    return out
SRC, ANIMS, SWORD_SRC, OUT = sys.argv[-4:]
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.fbx(filepath=SRC)
arm = [o for o in bpy.context.scene.objects if o.type == 'ARMATURE'][0]
arm.name = 'Ziking_Rig'
M = {'Hips': 'hips', 'Spine': 'spine', 'Spine1': 'spine.001', 'Spine2': 'chest', 'Neck': 'neck', 'Head': 'head', 'HeadTop_End': 'head_end'}
for s, S in (('Left', 'L'), ('Right', 'R')):
    M.update({s+'Shoulder': 'shoulder.'+S, s+'Arm': 'upper_arm.'+S, s+'ForeArm': 'forearm.'+S, s+'Hand': 'hand.'+S,
              s+'HandIndex1': 'fingers.'+S, s+'HandIndex2': 'fingers.001.'+S, s+'HandIndex3': 'fingers.002.'+S, s+'HandIndex4': 'fingers_end.'+S,
              s+'UpLeg': 'thigh.'+S, s+'Leg': 'shin.'+S, s+'Foot': 'foot.'+S, s+'ToeBase': 'toe.'+S, s+'Toe_End': 'toe_end.'+S})
def mapname(n):
    b = n.split(':')[-1]; return M.get(b, b)
for b in arm.data.bones: b.name = mapname(b.name)
for o in bpy.context.scene.objects:
    if o.type == 'MESH':
        for vg in o.vertex_groups: vg.name = mapname(vg.name)
print('BONES', [b.name for b in arm.data.bones])
print('IMAGES', [(i.name, i.size[:]) for i in bpy.data.images])
for a in list(bpy.data.actions): bpy.data.actions.remove(a)
arm.animation_data_create()
RN = {'attack_jab': 'attack', 'attack_cross': 'attack_combo', 'climb_wall': 'climb', 'rifle_idle': 'gun_check',
      'sword_slash2': 'sword_down'}
INPLACE_KEEP = set()  # every clip is locked in place; the game moves the body
acts = {}
for f in sorted(glob.glob(ANIMS + '/*.fbx')):
    n = os.path.splitext(os.path.basename(f))[0]; n = RN.get(n, n)
    before = set(bpy.data.objects); bpy.ops.import_scene.fbx(filepath=f); new = set(bpy.data.objects) - before
    act = None
    for o in new:
        if o.animation_data and o.animation_data.action: act = o.animation_data.action
    for o in new: bpy.data.objects.remove(o, do_unlink=True)
    if not act: print('NOACT', n); continue
    for fc in FC(act):
        p = fc.data_path
        if p.startswith('pose.bones["'):
            bn = p.split('"')[1]; fc.data_path = p.replace('"'+bn+'"', '"'+mapname(bn)+'"', 1)
    for fc in FC(act):
        if fc.data_path == 'pose.bones["hips"].location' and fc.array_index in (0, 2) and len(fc.keyframe_points):
            v0 = fc.keyframe_points[0].co.y
            for k in fc.keyframe_points: k.co.y = v0; k.handle_left.y = v0; k.handle_right.y = v0
            fc.update()
    act.name = n; acts[n] = act
def dup(src, name):
    if src in acts:
        a = acts[src].copy(); a.name = name; acts[name] = a
dup('gun_check', 'war_ready'); dup('gun_check', 'idle_armed'); dup('pistol_run', 'run_armed'); dup('sprint', 'speed_run')
dup('idle', 'idle_variant'); dup('look_around', 'idle_variant2')
dup('power_pose', 'power'); dup('car_enter', 'interact')  # keep the real names, add the old ones
for n, a in sorted(acts.items()):
    a.use_fake_user = True
    tr = arm.animation_data.nla_tracks.new(); tr.name = n; tr.strips.new(n, int(a.frame_range[0]), a); tr.mute = True
arm.animation_data.action = None
SC = arm.scale[0]
bpy.ops.object.select_all(action='DESELECT')
for o in bpy.context.scene.objects:
    if o.type in ('ARMATURE', 'MESH'): o.select_set(True)
bpy.context.view_layer.objects.active = arm
bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)
for a in bpy.data.actions:
    for fc in FC(a):
        if fc.data_path.endswith('.location'):
            for k in fc.keyframe_points:
                k.co.y *= SC; k.handle_left.y *= SC; k.handle_right.y *= SC
            fc.update()
# Sword source: the old model's sword meshes, frozen at rest and kept at the same place on his body
before = set(bpy.data.objects)
bpy.ops.import_scene.gltf(filepath=SWORD_SRC)
new = set(bpy.data.objects) - before
old_arm = [o for o in new if o.type == 'ARMATURE'][0]
old_bones = {b.name: (old_arm.matrix_world @ b.matrix_local) for b in old_arm.data.bones}
keep = {}
for o in new:
    if o.type == 'MESH' and o.name.split('.')[0] in ('Ziking_Sword_Hand', 'Ziking_Sword_Back', 'Ziking_Scabbard', 'Ziking_Strap'):
        mw = o.matrix_world.copy()
        for m in list(o.modifiers): o.modifiers.remove(m)
        o.vertex_groups.clear(); o.parent = None; o.matrix_world = mw
        keep[o.name.split('.')[0]] = o
for o in new:
    if o not in keep.values(): bpy.data.objects.remove(o, do_unlink=True)
for k, o in keep.items(): o.name = k
# Extra bones: thumbs, sockets
bpy.context.view_layer.objects.active = arm
bpy.ops.object.mode_set(mode='EDIT')
eb = arm.data.edit_bones
inv = arm.matrix_world.inverted()
for S, x in (('L', 1), ('R', -1)):
    h = eb['hand.'+S]; f = eb['fingers.'+S]
    t = eb.new('thumb.'+S); t.parent = h
    t.head = h.head + (f.head - h.head) * 0.35 + mathutils.Vector((0, -0.03, -0.01))
    t.tail = t.head + (f.head - h.head).normalized() * 0.05 + mathutils.Vector((0, -0.02, 0))
def sock(name, parent, src):
    b = eb.new(name); b.parent = eb[parent]
    m = inv @ old_bones[src] if src in old_bones else None
    if m is not None:
        b.head = m.translation; b.tail = m.translation + (m.to_3x3() @ mathutils.Vector((0, 0.1, 0)))
    else:
        p = eb[parent]; b.head = p.tail; b.tail = p.tail + (p.tail - p.head).normalized() * 0.1
    return b
sock('weapon.R', 'hand.R', 'weapon.R'); sock('muzzle.R', 'hand.R', 'muzzle.R'); sock('sword_back', 'chest', 'sword_back')
bpy.ops.object.mode_set(mode='OBJECT')
for k, o in keep.items():
    mw = o.matrix_world.copy()
    o.parent = arm; o.parent_type = 'BONE'; o.parent_bone = 'weapon.R' if k == 'Ziking_Sword_Hand' else 'sword_back'
    o.matrix_world = mw
for m in list(bpy.data.meshes):
    if m.users == 0: bpy.data.meshes.remove(m)
bpy.ops.export_scene.gltf(filepath=OUT, export_format='GLB', export_animations=True, export_animation_mode='NLA_TRACKS')
print('SWORD', sorted(keep)); print('CLIPS', len(acts), sorted(acts)); print('DONE', os.path.getsize(OUT))
