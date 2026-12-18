# Bodyguard Mixamo build: blender -b --python build_guard_mixamo.py -- <rig.fbx> <anims dir> <prep folder> <out.glb>
# Same as build_enemy_mixamo.py, but the gun comes from prep_guard.py (rigid-part guards have no skeleton to copy from).
# Renames Mixamo bones to the game's names, locks every clip in place, re-attaches the enemy's own weapon (and its
# Muzzle / BladeTip marker) to the right hand, and exports one GLB whose clip names match scripts/enemy_prototype.gd.
import bpy,glob,os,sys,mathutils
RIG,ANIMS,WDIR,OUT=sys.argv[-4:]  # WDIR: prep_guard.py output folder (weapon .glb + info .json)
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
# aliases the guard code asks for that have no clip of their own
import json
for new,src in (('punch','cross'),('sit_ride','sit')):
    if src in acts and new not in acts:
        a=acts[src].copy(); a.name=new; a.use_fake_user=True; acts[new]=a
        tr=arm.animation_data.nla_tracks.new(); tr.name=new; tr.strips.new(new,int(a.frame_range[0]),a); tr.mute=True
# --- gun from the prep folder, mapped from the upload frame to the rig frame by the body's bounding box ---
n=os.path.basename(OUT)[:-4]
info=json.load(open(f'{WDIR}/{n}_info.json'))
body=next(o for o in bpy.context.scene.objects if o.type=='MESH' and o.parent==arm)
arm.data.pose_position='REST'; bpy.context.view_layer.update()
ws=[body.matrix_world@v.co for v in body.data.vertices]
rmin=mathutils.Vector([min(p[i] for p in ws) for i in range(3)]); rmax=mathutils.Vector([max(p[i] for p in ws) for i in range(3)])
umin=mathutils.Vector(info['bbox'][0]); umax=mathutils.Vector(info['bbox'][1])
k=(rmax.z-rmin.z)/(umax.z-umin.z)
cu=mathutils.Vector(((umin.x+umax.x)/2,(umin.y+umax.y)/2,umin.z)); cr=mathutils.Vector(((rmin.x+rmax.x)/2,(rmin.y+rmax.y)/2,rmin.z))
print('MAP k',round(k,4),'cu',tuple(round(x,3) for x in cu),'cr',tuple(round(x,3) for x in cr))
before=set(bpy.data.objects); bpy.ops.import_scene.gltf(filepath=f'{WDIR}/{n}_weapon.glb'); new=set(bpy.data.objects)-before
keep=[]
for o in new:
    base=o.name.split('.')[0]
    if base not in info['weapon']: bpy.data.objects.remove(o,do_unlink=True); continue
    W=mathutils.Matrix(info['weapon'][base]); loc,rot,sca=W.decompose()
    mw=mathutils.Matrix.LocRotScale((loc-cu)*k+cr,rot,sca*k)
    sd=info['side'][base]
    o.parent=None; o.matrix_world=mw; bpy.context.view_layer.update()
    o.parent=arm; o.parent_type='BONE'; o.parent_bone='hand.'+sd; bpy.context.view_layer.update()
    o.matrix_world=mw; bpy.context.view_layer.update(); o.name=base; keep.append(o)
    hb=arm.data.bones['hand.'+sd]
    print('WPOS',o.name,sd,tuple(round(x,3) for x in o.matrix_world.translation),'hand',tuple(round(x,3) for x in (arm.matrix_world@hb.head_local)))
arm.data.pose_position='POSE'
# re-seat the gun so it is gripped in the hand and points forward in the 'aim' clip (the source gun lay along the forearm)
gun=[o for o in keep if o.type=='MESH']; mz=next((o for o in keep if o.name=='Muzzle'),None)
if gun and mz and 'aim' in acts:
    g=gun[0]; sd=info['side'][g.name]
    hb=arm.data.bones['hand.'+sd]
    for tr in arm.animation_data.nla_tracks: tr.mute=True
    arm.animation_data.action=acts['aim']; s0,e0=acts['aim'].frame_range; bpy.context.scene.frame_set(int(s0+(e0-s0)*0.5)); bpy.context.view_layer.update()
    pb=arm.pose.bones['hand.'+sd]
    hp=arm.matrix_world@pb.head; ht=arm.matrix_world@pb.tail
    ws=[g.matrix_world@v.co for v in g.data.vertices]
    grip=min(ws,key=lambda p:(p-hp).length); m=mz.matrix_world.translation.copy()
    d=(m-grip).normalized()
    fwd=mathutils.Vector((0,-1,0))
    q=d.rotation_difference(fwd)
    up=q@mathutils.Vector((0,0,1)); up2=up-fwd*up.dot(fwd)
    if up2.length>1e-4: q=up2.normalized().rotation_difference(mathutils.Vector((0,0,1)))@q
    tgt=hp+(ht-hp)*0.6
    R=q.to_matrix().to_4x4()
    for o in gun+[mz]:
        W=o.matrix_world.copy(); o.matrix_world=mathutils.Matrix.Translation(tgt)@R@mathutils.Matrix.Translation(-grip)@W; bpy.context.view_layer.update()
    print('RESEAT grip',tuple(round(x,2) for x in grip),'muzzle now',tuple(round(x,2) for x in mz.matrix_world.translation),'hand',tuple(round(x,2) for x in hp))
    arm.animation_data.action=None; bpy.context.scene.frame_set(0)
body.name='Body'
for m in list(bpy.data.meshes):
    if m.users==0: bpy.data.meshes.remove(m)
print('WEAPON',[o.name for o in keep])
bpy.ops.export_scene.gltf(filepath=OUT,export_format='GLB',export_animations=True,export_animation_mode='NLA_TRACKS')
print('CLIPS',len(acts),sorted(acts)); print('DONE',os.path.getsize(OUT))
