import bpy,sys,math,mathutils
GLB=sys.argv[-2]; OUT=sys.argv[-1]
CL=['idle','walk','fight_idle','jab','kick','slash','heavy_slash','spin','aim','fire','hurt','down']
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=GLB)
arm=next(o for o in bpy.data.objects if o.type=='ARMATURE')
sc=bpy.context.scene; sc.render.engine='BLENDER_WORKBENCH'; sc.display.shading.light='STUDIO'; sc.display.shading.color_type='TEXTURE'
sc.render.resolution_x=360; sc.render.resolution_y=480; sc.render.film_transparent=False
cam=bpy.data.objects.new('C',bpy.data.cameras.new('C')); sc.collection.objects.link(cam); sc.camera=cam
cam.data.type='ORTHO'; cam.data.ortho_scale=2.6
import os
tmp='/tmp/w/build/sh'; os.makedirs(tmp,exist_ok=True); files=[]
for n in CL:
    a=bpy.data.actions.get(n)
    if not a: continue
    arm.animation_data.action=a
    for tr in arm.animation_data.nla_tracks: tr.mute=True
    s,e=a.frame_range; sc.frame_set(int(s+(e-s)*0.45))
    for ang,tag in ((25,'f'),(100,'s')):
        r=math.radians(ang); cam.location=(4*math.sin(r),-4*math.cos(r),1.0); cam.rotation_euler=(math.radians(90),0,r)
        p=f'{tmp}/{n}_{tag}.png'; sc.render.filepath=p; bpy.ops.render.render(write_still=True); files.append((n,p))
print('FILES',len(files))
