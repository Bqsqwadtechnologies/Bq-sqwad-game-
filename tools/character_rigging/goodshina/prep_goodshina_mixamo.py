# Goodshina (Goodness Umogane) prep for Mixamo: bind pose, arms raised to an A-pose, hands cut free of the hips.
# blender -b --python prep_goodshina_mixamo.py -- <XT> goodshina.glb out.fbx <arm angle>
import bpy,sys,math,mathutils
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=sys.argv[-3]); ang=math.radians(float(sys.argv[-1]))
XT=float(sys.argv[-4]); SX=0.16; SZ=1.34  # Goodshina's shoulders (measured from her rig)
arm=[o for o in bpy.data.objects if o.type=='ARMATURE'][0]
if arm.animation_data:
    arm.animation_data.action=None
    for t in arm.animation_data.nla_tracks: t.mute=True
for pb in arm.pose.bones: pb.rotation_mode='QUATERNION'; pb.rotation_quaternion=(1,0,0,0); pb.location=(0,0,0)
bpy.context.view_layer.update()
for o in list(bpy.data.objects):
    if o.type=='MESH' and o.name!='Goodshina_Mesh': bpy.data.objects.remove(o,do_unlink=True)
o=bpy.data.objects['Goodshina_Mesh']; bpy.context.view_layer.objects.active=o
for m in list(o.modifiers):
    if m.type=='ARMATURE': bpy.ops.object.modifier_apply(modifier=m.name)
mw=o.matrix_world.copy(); o.parent=None; o.matrix_world=mw
bpy.context.view_layer.objects.active=o; o.select_set(True); bpy.ops.object.transform_apply(location=True,rotation=True,scale=True)
gi={g.index:g.name for g in o.vertex_groups}
HB=[]
for sd in 'LR':
    b=arm.data.bones['hand.'+sd]; h=arm.matrix_world@b.head_local; t=arm.matrix_world@b.tail_local
    HB.append((h,t+(t-h).normalized()*0.13)); print('HAND',sd,tuple(round(c,2) for c in h),tuple(round(c,2) for c in t))
from mathutils.geometry import intersect_point_line
AW={}
for v in o.data.vertices:
    a=sum(g.weight for g in v.groups if gi[g.group].split('.')[0] in ('upper_arm','forearm','hand'))
    t=sum(g.weight for g in v.groups) or 1
    AW[v.index]=a/t
    p=o.matrix_world@v.co
    for h,tt in HB:
        q,f=intersect_point_line(p,h,tt); f=min(1,max(0,f)); q=h+(tt-h)*f
        if (p-q).length<0.075 and abs(p.x)>XT: AW[v.index]=1.0
o.vertex_groups.clear(); bpy.data.objects.remove(arm,do_unlink=True)
me=o.data
for v in me.vertices:
    x,y,z=v.co
    aw=AW[v.index]
    if aw<0.05 or abs(x)<XT: continue
    s=1 if x>0 else -1
    piv=mathutils.Vector((SX*s,0,SZ))
    w=min(1,max(0,(SZ-z)/0.12)) if z<SZ else 0
    w=w*w*(3-2*w)*min(1,aw*1.4)
    if w<=0: continue
    R=mathutils.Matrix.Rotation(-ang*w*s,3,"Y")
    v.co=piv+R@(v.co-piv)
me.update()
import bmesh
bm=bmesh.new(); bm.from_mesh(me)
bad=[f for f in bm.faces if max(e.calc_length() for e in f.edges)>0.07]
print('CUT',len(bad)); bmesh.ops.delete(bm,geom=bad,context='FACES')
bmesh.ops.remove_doubles(bm,verts=bm.verts,dist=0.0008)
loose=[v for v in bm.verts if not v.link_faces]; bmesh.ops.delete(bm,geom=loose,context='VERTS')
# drop tiny floating islands
import collections
seen=set(); isl=[]
for f in bm.faces:
    if f in seen: continue
    st=[f]; comp=[]; seen.add(f)
    while st:
        x=st.pop(); comp.append(x)
        for e in x.edges:
            for g in e.link_faces:
                if g not in seen: seen.add(g); st.append(g)
    isl.append(comp)
isl.sort(key=len,reverse=True); print('ISLANDS',[len(c) for c in isl[:8]],len(isl))
small=[f for c in isl if len(c)<200 for f in c]; bmesh.ops.delete(bm,geom=small,context='FACES')
loose=[v for v in bm.verts if not v.link_faces]; bmesh.ops.delete(bm,geom=loose,context='VERTS')
r=bmesh.ops.holes_fill(bm,edges=bm.edges,sides=60); print('FILLED',len(r['faces']))
bmesh.ops.recalc_face_normals(bm,faces=bm.faces)
bm.to_mesh(me); bm.free(); me.update()
print('DIM',tuple(round(v,3) for v in o.dimensions))
cam=bpy.data.cameras.new('c'); co=bpy.data.objects.new('c',cam); bpy.context.scene.collection.objects.link(co)
co.location=(0,-5,0.85); co.rotation_euler=(math.radians(90),0,0); cam.type='ORTHO'; cam.ortho_scale=2.0
bpy.context.scene.camera=co; l=bpy.data.lights.new('l','SUN'); lo=bpy.data.objects.new('l',l); bpy.context.scene.collection.objects.link(lo); lo.rotation_euler=(0.6,0,0)
sc=bpy.context.scene; sc.render.engine='BLENDER_WORKBENCH'; sc.render.resolution_x=600; sc.render.resolution_y=600; sc.render.filepath='/tmp/gs/front3.png'; bpy.ops.render.render(write_still=True)
bpy.data.objects.remove(co); bpy.data.objects.remove(lo)
for im in bpy.data.images:
    if im.size[0]>0:
        im.filepath_raw='/tmp/gs/'+im.name.replace('.','_')+'.png'; im.file_format='PNG'; im.save(); print('IMG',im.name,im.size[:])
bpy.ops.export_scene.fbx(filepath=sys.argv[-2],path_mode='STRIP',embed_textures=False,object_types={'MESH'})
