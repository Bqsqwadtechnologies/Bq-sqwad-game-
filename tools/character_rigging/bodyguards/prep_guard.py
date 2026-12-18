# Rigid-part bodyguard -> Mixamo upload: arms lifted into an A-pose, gun split off (kept in its posed place).
import bpy,sys,math,os,mathutils,json
bpy.ops.wm.read_factory_settings(use_empty=True)
SRC,OUTDIR=sys.argv[-2],sys.argv[-1]; ANG=math.radians(float(os.environ.get('ARMANG','34')))
n=os.path.splitext(os.path.basename(SRC))[0]; os.makedirs(OUTDIR,exist_ok=True)
bpy.ops.import_scene.gltf(filepath=SRC)
for o in bpy.data.objects:
    if o.animation_data: o.animation_data.action=None; [setattr(t,'mute',True) for t in o.animation_data.nla_tracks]; o.animation_data_clear()
for a in list(bpy.data.actions): bpy.data.actions.remove(a)
bpy.context.view_layer.update()
O=bpy.data.objects
import math as _m
for part in ('thigh','shin','upper_arm','forearm'):
    L,R=O.get(part+'.L'),O.get(part+'.R')
    if not L or not R: continue
    for e in (L,R): e.rotation_mode='QUATERNION'
    aL=2*_m.acos(min(1,abs(L.rotation_quaternion.w))); aR=2*_m.acos(min(1,abs(R.rotation_quaternion.w)))
    if aL>aR+0.15: q=R.rotation_quaternion; L.rotation_quaternion=(q.w,q.x,-q.y,-q.z); print('FIXED',part+'.L')
    elif aR>aL+0.15: q=L.rotation_quaternion; R.rotation_quaternion=(q.w,q.x,-q.y,-q.z); print('FIXED',part+'.R')
bpy.context.view_layer.update()
for sd,s in (('L',1),('R',-1)):
    e=O['upper_arm.'+sd]; piv=e.matrix_world.translation.copy()
    R=mathutils.Matrix.Rotation(-ANG*s,4,'Y')
    e.matrix_world=mathutils.Matrix.Translation(piv)@R@mathutils.Matrix.Translation(-piv)@e.matrix_world
    bpy.context.view_layer.update()
gun=[o for o in O if o.type=='MESH' and '_gear_forearm' in o.name]
marks=[o for o in O if o.type=='EMPTY' and o.name.split('.')[0] in ('Muzzle','BladeTip')]
info={'weapon':{o.name:[list(r) for r in o.matrix_world] for o in gun+marks},'side':{o.name:('L' if o.parent.name.endswith('.L') else 'R') for o in gun+marks}}
for o in gun+marks:
    mw=o.matrix_world.copy(); o.parent=None; o.matrix_world=mw
body=[o for o in O if o.type=='MESH' and o not in gun]
for o in body:
    mw=o.matrix_world.copy(); o.parent=None; o.matrix_world=mw
bpy.context.view_layer.update()
# weapon file
bpy.ops.object.select_all(action='DESELECT')
for o in gun+marks: o.select_set(True)
bpy.ops.export_scene.gltf(filepath=f'{OUTDIR}/{n}_weapon.glb',export_format='GLB',use_selection=True,export_animations=False)
# body: join + export
bpy.ops.object.select_all(action='DESELECT')
for o in body: o.select_set(True)
bpy.context.view_layer.objects.active=body[0]
bpy.ops.object.transform_apply(location=True,rotation=True,scale=True)
bpy.ops.object.join(); B=bpy.context.view_layer.objects.active; B.name=n+'_body'
for o in list(O):
    if o!=B: O.remove(o,do_unlink=True)
xs=[(B.matrix_world@v.co) for v in B.data.vertices]
info['bbox']=[[min(p[i] for p in xs) for i in range(3)],[max(p[i] for p in xs) for i in range(3)]]
json.dump(info,open(f'{OUTDIR}/{n}_info.json','w'))
print('BBOX',info['bbox'])
sc=bpy.context.scene
cam=bpy.data.objects.new('c',bpy.data.cameras.new('c')); sc.collection.objects.link(cam); cam.location=(0,-5,0.95); cam.rotation_euler=(math.radians(90),0,0); cam.data.type='ORTHO'; cam.data.ortho_scale=2.1; sc.camera=cam
sc.render.engine='BLENDER_WORKBENCH'; sc.display.shading.color_type='TEXTURE'; sc.render.resolution_x=400; sc.render.resolution_y=400; sc.render.filepath=f'{OUTDIR}/front.png'; bpy.ops.render.render(write_still=True)
O.remove(cam)
bpy.ops.object.select_all(action='DESELECT'); B.select_set(True)
bpy.ops.export_scene.fbx(filepath=f'{OUTDIR}/{n}.fbx',path_mode='COPY',embed_textures=True,object_types={'MESH'},use_selection=True)
print('OK',n)
