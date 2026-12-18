# Enemy Mixamo build: blender -b --python build_enemy_mixamo.py -- <rig.fbx> <anims dir> <original enemy .glb (weapon source)> <out.glb>
# Renames Mixamo bones to the game's names, locks every clip in place, re-attaches the enemy's own weapon (and its
# Muzzle / BladeTip marker) to the right hand, and exports one GLB whose clip names match scripts/enemy_prototype.gd.
import bpy,glob,os,sys,mathutils
RIG,ANIMS,ORIG,OUT=sys.argv[-4:]
def FC(a):
    if hasattr(a,'fcurves') and len(a.fcurves): return list(a.fcurves)
    out=[]
    for l in getattr(a,'layers',[]):
        for st in l.strips:
            for cb in st.channelbags: out+=list(cb.fcurves)
    return out
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.fbx(filepath=RIG)
arm=[o for o in bpy.context.scene.objects if o.type=='ARMATURE'][0]; arm.name='Enemy'
M={'Hips':'hips','Spine':'spine','Spine1':'spine1','Spine2':'chest','Neck':'neck','Head':'head','HeadTop_End':'head_end'}
for s,S in (('Left','L'),('Right','R')):
    M.update({s+'Shoulder':'shoulder.'+S,s+'Arm':'upper_arm.'+S,s+'ForeArm':'forearm.'+S,s+'Hand':'hand.'+S,s+'UpLeg':'thigh.'+S,s+'Leg':'shin.'+S,s+'Foot':'foot.'+S,s+'ToeBase':'toe.'+S,s+'Toe_End':'toe_end.'+S})
mapname=lambda n:M.get(n.split(':')[-1],n.split(':')[-1])
for b in arm.data.bones: b.name=mapname(b.name)
for a in list(bpy.data.actions): bpy.data.actions.remove(a)
arm.animation_data_create(); acts={}
for f in sorted(glob.glob(ANIMS+'/*.fbx')):
    n=os.path.splitext(os.path.basename(f))[0]
    before=set(bpy.data.objects); bpy.ops.import_scene.fbx(filepath=f); new=set(bpy.data.objects)-before
    act=next((o.animation_data.action for o in new if o.animation_data and o.animation_data.action),None)
    for o in new: bpy.data.objects.remove(o,do_unlink=True)
    if not act: print('NOACT',n); continue
    for fc in FC(act):
        p=fc.data_path
        if p.startswith('pose.bones["'):
            bn=p.split('"')[1]; fc.data_path=p.replace('"'+bn+'"','"'+mapname(bn)+'"',1)
        if fc.data_path=='pose.bones["hips"].location' and fc.array_index in (0,2) and len(fc.keyframe_points):
            v0=fc.keyframe_points[0].co.y
            for k in fc.keyframe_points: k.co.y=v0; k.handle_left.y=v0; k.handle_right.y=v0
            fc.update()
    act.name=n; acts[n]=act
for n,a in sorted(acts.items()):
    a.use_fake_user=True
    tr=arm.animation_data.nla_tracks.new(); tr.name=n; tr.strips.new(n,int(a.frame_range[0]),a); tr.mute=True
arm.animation_data.action=None
SC=arm.scale[0]
bpy.ops.object.select_all(action='DESELECT')
for o in bpy.context.scene.objects:
    if o.type in ('ARMATURE','MESH'): o.select_set(True)
bpy.context.view_layer.objects.active=arm
bpy.ops.object.transform_apply(location=False,rotation=True,scale=True)
for a in bpy.data.actions:
    for fc in FC(a):
        if fc.data_path.endswith('.location'):
            for k in fc.keyframe_points: k.co.y*=SC; k.handle_left.y*=SC; k.handle_right.y*=SC
            fc.update()
# --- weapon from the original enemy model ---
before=set(bpy.data.objects); bpy.ops.import_scene.gltf(filepath=ORIG); new=set(bpy.data.objects)-before
oarm=next(o for o in new if o.type=='ARMATURE')
wpn=[o for o in new if o.parent==oarm and o.parent_type=='BONE' and o.type=='MESH']
marks=[o for o in new if o.type=='EMPTY' and o.name.split('.')[0] in ('Muzzle','BladeTip')]
hand=arm.data.bones['hand.R']
arm.data.pose_position='REST'; bpy.context.view_layer.update()
def side_of(o):
    pb=o.parent_bone if o.parent_type=='BONE' else ''
    return 'L' if pb.endswith('.L') else 'R'
keep=[]
for o in wpn+marks:
    sd=side_of(o)
    ob=oarm.data.bones['forearm.'+sd]; OF=oarm.matrix_world@ob.matrix_local; Lo=ob.length
    nb=arm.data.bones['forearm.'+sd]; NF=arm.matrix_world@nb.matrix_local; Ln=nb.length
    W=o.matrix_world.copy(); rel=OF.inverted()@W
    t=rel.translation.copy(); t.y=Ln+(t.y-Lo)  # keep the same offset past the wrist
    rel.translation=t
    o['_mw']=[list(r) for r in (NF@rel)]; o['_sd']=sd; keep.append(o)
for o in keep:
    mw=mathutils.Matrix(o['_mw']); sd=o['_sd']; del o['_mw']; del o['_sd']
    o.parent=arm; o.parent_type='BONE'; o.parent_bone='hand.'+sd; bpy.context.view_layer.update()
    o.matrix_world=mw; bpy.context.view_layer.update()
    hb=arm.data.bones['hand.'+sd]
    print('WPOS',o.name,sd,tuple(round(x,3) for x in o.matrix_world.translation),'hand',tuple(round(x,3) for x in (arm.matrix_world@hb.head_local)))
    o.name=o.name.split('.')[0]
arm.data.pose_position='POSE'
for o in new:
    if o not in keep: bpy.data.objects.remove(o,do_unlink=True)
body=next(o for o in bpy.context.scene.objects if o.type=='MESH' and o.parent==arm and o.parent_type!='BONE')
body.name='Body'
for m in list(bpy.data.meshes):
    if m.users==0: bpy.data.meshes.remove(m)
print('WEAPON',[o.name for o in keep])
bpy.ops.export_scene.gltf(filepath=OUT,export_format='GLB',export_animations=True,export_animation_mode='NLA_TRACKS')
print('CLIPS',len(acts),sorted(acts)); print('DONE',os.path.getsize(OUT))
