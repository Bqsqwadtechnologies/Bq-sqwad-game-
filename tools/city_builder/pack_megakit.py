# Packs the chosen Quaternius Downtown City MegaKit (CC0) pieces into one GLB with 1K textures.
import bpy, os, sys
SRC = sys.argv[sys.argv.index("--")+1]; OUT = sys.argv[sys.argv.index("--")+2]
PIECES = """Brick_Plain_3 Brick_Window_Trim Brick_Window_Trim_Single Brick_Window_Square_Single Brick_RedWhite_DoubleWindow
Brick_Window_CurvedDouble Brick_Inset_Window Brick_BottomTrim Brick_TopTrim Brick_CornerColumn_Bottom Brick_CornerColumn_Center
Brick_CornerColumn_Top Brick_CornerColumn_Cap Cornice_Brick_Center Cornice_Metal_Center Cornice_Trim_Center
Metal_FirstFloor_Window Metal_FirstFloor_Wall Metal_FullWindow Metal_Window_Half Metal_Plain_3 Metal_Column_Center Metal_Column_Bottom
Metal_Column_Top Trim_FirstFloor_Window_001 Trim_FirstFloor_Wall Trim_Window Trim_Plain_3 Trim_Column_Center Trim_Column_Bottom
Trim_Column_Top DoorFrame_Trim DoorFrame_Metal_Single Door_1 Door_2 Prop_ACUnit Prop_Planter_Single Prop_Bollard
Entrance_Concrete_2x1""".split()
bpy.ops.wm.read_factory_settings(use_empty=True)
for n in PIECES:
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=os.path.join(SRC, n + ".gltf"))
    new = [o for o in bpy.data.objects if o not in before and o.type == 'MESH']
    for o in [o for o in bpy.data.objects if o not in before and o.type != 'MESH']:
        for c in o.children: 
            mw = c.matrix_world.copy(); c.parent = None; c.matrix_world = mw
        bpy.data.objects.remove(o)
    if len(new) > 1:
        bpy.ops.object.select_all(action='DESELECT')
        for o in new: o.select_set(True)
        bpy.context.view_layer.objects.active = new[0]; bpy.ops.object.join()
    o = bpy.context.view_layer.objects.active if len(new) > 1 else new[0]
    o.name = n; o.data.name = n; o.location = (0, 0, 0)
    o.data.calc_loop_triangles(); print("PIECE", n, len(o.data.loop_triangles))
for img in bpy.data.images:
    if img.size[0] > 1024:
        img.scale(1024, int(1024 * img.size[1] / img.size[0]))
    img.pack()
bpy.ops.export_scene.gltf(filepath=OUT, export_format='GLB', export_image_format='JPEG', export_jpeg_quality=88, export_apply=True)
print("OUT", os.path.getsize(OUT))
