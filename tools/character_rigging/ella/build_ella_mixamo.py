# Ella (Emmanuella Umogane) Mixamo build: shared builder with her clip names. Run:
# blender -b --python build_goodshina_mixamo.py -- assets/characters/ella/mixamo/ella_mixamo_rig.fbx assets/characters/ella/mixamo/anims out.glb
import bpy,glob,os,sys
def FC(a):
    if hasattr(a,'fcurves'): return list(a.fcurves)
    out=[]
    for l in a.layers:
        for st in l.strips:
            for cb in st.channelbags: out+=list(cb.fcurves)
    return out
SRC=sys.argv[-3]; ANIMS=sys.argv[-2]; OUT=sys.argv[-1]
def RAW(a):
    return {f.array_index:(round(min(k.co.y for k in f.keyframe_points),1),round(max(k.co.y for k in f.keyframe_points),1)) for f in FC(a) if f.data_path=='pose.bones["hips"].location' and len(f.keyframe_points)}
def lock(a):
    fcs=[fc for fc in FC(a) if fc.data_path=='pose.bones["hips"].location']
    for fc in fcs:
        if fc.array_index==1: continue  # Blender-side Y here is up in bone space? handled below
    # Mixamo hips bone space: index 1 = up (Y-up armature). Lock X/Z to first-frame value.
    for fc in fcs:
        if fc.array_index in (0,2):
            v0=fc.keyframe_points[0].co.y if len(fc.keyframe_points) else 0
            for k in fc.keyframe_points:
                k.co.y=v0; k.handle_left.y=v0; k.handle_right.y=v0
            fc.update()
    rng={i:(min(k.co.y for k in fc.keyframe_points),max(k.co.y for k in fc.keyframe_points)) for i,fc in [(f.array_index,f) for f in fcs] if len(fc.keyframe_points)}
    return rng
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.fbx(filepath=SRC)
arm=[o for o in bpy.context.scene.objects if o.type=='ARMATURE'][0]
M={'Hips':'hips','Spine':'spine','Spine1':'spine1','Spine2':'chest','Neck':'neck','Head':'head','HeadTop_End':'head_end'}
for s,S in (('Left','L'),('Right','R')):
    M.update({s+'Shoulder':'shoulder.'+S,s+'Arm':'upper_arm.'+S,s+'ForeArm':'forearm.'+S,s+'Hand':'hand.'+S,s+'UpLeg':'thigh.'+S,s+'Leg':'shin.'+S,s+'Foot':'foot.'+S,s+'ToeBase':'toe.'+S,s+'Toe_End':'toe_end.'+S})
def mapname(n):
    b=n.split(':')[-1]; return M.get(b,b)
for b in arm.data.bones: b.name=mapname(b.name)
print('BONES',[b.name for b in arm.data.bones])
for a in list(bpy.data.actions): bpy.data.actions.remove(a)
arm.animation_data_create()
RN={'sprint_dash':'sprint','fight_idle':'war_ready','attack_jab':'attack','attack_cross':'attack_combo','fly_idle':'fly','speed_run':'speed_burst','sword_draw':'sword_sheathe','sword_combo':'sword_attack','sword_power':'sword_heavy','climb_wall':'climb','rifle_fire':'shoot','rifle_idle':'gun_check','laser':'star_laser','hand_energy':'power','jump':'takeoff'}
acts={}
for f in sorted(glob.glob(ANIMS+'/*.fbx')):
    n=os.path.splitext(os.path.basename(f))[0]; n=RN.get(n,n)
    before=set(bpy.data.objects); bpy.ops.import_scene.fbx(filepath=f); new=set(bpy.data.objects)-before
    act=None
    for o in new:
        if o.animation_data and o.animation_data.action: act=o.animation_data.action
    for o in new: bpy.data.objects.remove(o,do_unlink=True)
    if not act: print('NOACT',n); continue
    for fc in FC(act):
        p=fc.data_path
        if p.startswith('pose.bones["'):
            bn=p.split('"')[1]; fc.data_path=p.replace('"'+bn+'"','"'+mapname(bn)+'"',1)
    act.name=n; acts[n]=act; print('HIPS',n,RAW(act)) if os.environ.get('RAWONLY') else print('HIPS',n,lock(act))
def dup(src,name,reverse=False):
    if name in acts: return  # keep the real motion-capture clip when one was exported
    a=acts[src].copy(); a.name=name
    if reverse:
        s,e=a.frame_range
        for fc in FC(a):
            for k in fc.keyframe_points:
                for attr in ('co','handle_left','handle_right'):
                    v=getattr(k,attr); v.x=s+e-v.x
            fc.update()
    acts[name]=a
if 'sword_sheathe' in acts: dup('sword_sheathe','sword_draw',True)
if 'takeoff' in acts: dup('takeoff','jump')
if 'fly' in acts: dup('fly','fly_forward')
if 'speed_burst' in acts: dup('speed_burst','sprint')
if 'gun_check' in acts: dup('gun_check','war_ready'); dup('gun_check','idle_armed')
if 'speed_burst' in acts: dup('speed_burst','speed_run')
if 'pistol_run' in acts: dup('pistol_run','run_armed')
if 'look_around' in acts: dup('look_around','idle_variant2')
# Ella's own aliases (Godot turns hack_loop into a looping 'hack' itself): a hover for rope/air moments, and a generic power cast.
if 'tread_water' in acts: dup('tread_water','fly'); dup('tread_water','fly_forward')
if 'systems_override' in acts: dup('systems_override','power')
if 'car_enter' in acts: dup('car_enter','car_door')
def trim(a,last):
    for fc in FC(a):
        for k in [k for k in fc.keyframe_points if k.co.x>last][::-1]: fc.keyframe_points.remove(k)
        fc.update()
    a.frame_range=(1,last) if hasattr(a,'frame_range') else None
if 'takeoff' in acts: trim(acts['takeoff'],24)
for n,a in sorted(acts.items()):
    a.use_fake_user=True
    tr=arm.animation_data.nla_tracks.new(); tr.name=n; tr.strips.new(n,int(a.frame_range[0]),a); tr.mute=True
arm.animation_data.action=None
SC=arm.scale[0]
print('ARMSCALE',tuple(arm.scale),tuple(arm.rotation_euler))
bpy.ops.object.select_all(action='DESELECT')
for o in bpy.context.scene.objects:
    if o.type in ('ARMATURE','MESH'): o.select_set(True)
bpy.context.view_layer.objects.active=arm
bpy.ops.object.transform_apply(location=False,rotation=True,scale=True)
for a in bpy.data.actions:
    for fc in FC(a):
        if fc.data_path.endswith('.location'):
            for k in fc.keyframe_points:
                k.co.y*=SC; k.handle_left.y*=SC; k.handle_right.y*=SC
            fc.update()
for m in list(bpy.data.meshes):
    if m.users==0: bpy.data.meshes.remove(m)
bpy.ops.export_scene.gltf(filepath=OUT,export_format='GLB',export_animations=True,export_animation_mode='NLA_TRACKS')
print('CLIPS',len(acts),sorted(acts)); print('DONE',os.path.getsize(OUT))
