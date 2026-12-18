# Gang thug -> Mixamo upload: bind pose body, arms raised geometrically into an A-pose, hands cut free.
import bpy,sys,math,os,mathutils,bmesh
bpy.ops.wm.read_factory_settings(use_empty=True)
SRC,OUT=sys.argv[-2],sys.argv[-1]; ANG=math.radians(float(os.environ.get('ARMANG','45')))
bpy.ops.import_scene.gltf(filepath=SRC)
arm=[o for o in bpy.data.objects if o.type=='ARMATURE'][0]
if arm.animation_data:
    arm.animation_data.action=None
    for t in arm.animation_data.nla_tracks: t.mute=True
for pb in arm.pose.bones: pb.rotation_mode='QUATERNION'; pb.rotation_quaternion=(1,0,0,0); pb.location=(0,0,0)
bpy.context.view_layer.update()
body=[o for o in bpy.data.objects if o.type=='MESH' and o.name.endswith('_body')][0]
for o in list(bpy.data.objects):
    if o.type=='MESH' and o!=body: bpy.data.objects.remove(o,do_unlink=True)
bpy.context.view_layer.objects.active=body
for m in list(body.modifiers): bpy.ops.object.modifier_apply(modifier=m.name)
mw=body.matrix_world.copy(); body.parent=None; body.matrix_world=mw
body.select_set(True); bpy.ops.object.transform_apply(location=True,rotation=True,scale=True)
SH={}
for sd in 'LR':
    b=arm.data.bones['upper_arm.'+sd]; SH[sd]=arm.matrix_world@b.head_local
print('SHOULDERS',{k:tuple(round(c,3) for c in v) for k,v in SH.items()})
gi={g.index:g.name for g in body.vertex_groups}
AW={}
for v in body.data.vertices:
    a=sum(g.weight for g in v.groups if gi[g.group].split('.')[0] in ('upper_arm','forearm'))
    t=sum(g.weight for g in v.groups) or 1
    AW[v.index]=a/t
body.vertex_groups.clear(); bpy.data.objects.remove(arm,do_unlink=True)
XT=float(os.environ.get('XT','0.17'))
me=body.data
MOV=0
print('AWSTAT',sum(1 for a in AW.values() if a>=0.3), 'XS',round(min(v.co.x for v in me.vertices),3),round(max(v.co.x for v in me.vertices),3))
for v in me.vertices:
    x,y,z=v.co; aw=AW[v.index]
    if aw<0.3 or abs(x)<XT: continue
    s=1 if x>0 else -1
    sh=SH['L'] if (sh_l:=SH['L']).x*s>0 else SH['R']
    piv=mathutils.Vector((sh.x,0,sh.z))
    w=min(1,max(0,(sh.z-z)/0.12)) if z<sh.z else 0
    w=w*w*(3-2*w)*min(1,aw*1.3)
    if w<=0: continue
    R=mathutils.Matrix.Rotation(-ANG*w*s,3,'Y')
    v.co=piv+R@(v.co-piv); MOV+=1
me.update(); print('MOVED',MOV)
bm=bmesh.new(); bm.from_mesh(me)
bmesh.ops.remove_doubles(bm,verts=bm.verts,dist=0.0005)
bad=[f for f in bm.faces if max(e.calc_length() for e in f.edges)>0.07]
print('CUT',len(bad)); bmesh.ops.delete(bm,geom=bad,context='FACES')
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
isl.sort(key=len,reverse=True); print('ISLANDS',[len(c) for c in isl[:6]],len(isl))
small=[f for c in isl if len(c)<200 for f in c]; bmesh.ops.delete(bm,geom=small,context='FACES')
loose=[v for v in bm.verts if not v.link_faces]; bmesh.ops.delete(bm,geom=loose,context='VERTS')
r=bmesh.ops.holes_fill(bm,edges=bm.edges,sides=14); print('FILLED',len(r['faces']))
bmesh.ops.recalc_face_normals(bm,faces=bm.faces)
bm.to_mesh(me); bm.free(); me.update()
for o in list(bpy.data.objects):
    if o.type!='MESH': bpy.data.objects.remove(o,do_unlink=True)
print('DIM',tuple(round(v,3) for v in body.dimensions))
d=os.path.dirname(OUT)
cam=bpy.data.cameras.new('c'); co=bpy.data.objects.new('c',cam); bpy.context.scene.collection.objects.link(co)
co.location=(0,-5,0.95); co.rotation_euler=(math.radians(90),0,0); cam.type='ORTHO'; cam.ortho_scale=2.1
bpy.context.scene.camera=co; l=bpy.data.lights.new('l','SUN'); lo=bpy.data.objects.new('l',l); bpy.context.scene.collection.objects.link(lo); lo.rotation_euler=(0.6,0,0)
sc=bpy.context.scene; sc.render.engine='BLENDER_WORKBENCH'; sc.display.shading.color_type='TEXTURE'; sc.render.resolution_x=500; sc.render.resolution_y=500; sc.render.filepath=d+'/front.png'; bpy.ops.render.render(write_still=True)
bpy.data.objects.remove(co); bpy.data.objects.remove(lo)
bpy.ops.export_scene.fbx(filepath=OUT,path_mode='COPY',embed_textures=True,object_types={'MESH'})
