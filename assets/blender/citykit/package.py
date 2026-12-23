"""Wraps each sheet's maps in a one-quad GLB, so Roblox imports them as one material.

    blender -b --python package.py -- OUT_DIR sheets
"""
import glob, os, sys
import bpy

out = sys.argv[sys.argv.index("--") + 1]
for path in sorted(glob.glob(os.path.join(out, "*_C.png"))):
    sheet = os.path.basename(path)[:-6]
    bpy.ops.wm.read_homefile(use_empty=True)
    me = bpy.data.meshes.new("Sheet_" + sheet)
    me.from_pydata([(0, 0, 0), (4, 0, 0), (4, 0, 4), (0, 0, 4)], [], [(0, 1, 2, 3)])
    uv = me.uv_layers.new(name="UVMap")
    for i, c in enumerate(((0, 0), (1, 0), (1, 1), (0, 1))):
        uv.data[i].uv = c
    m = bpy.data.materials.new(sheet)
    m.use_nodes = True
    t = m.node_tree
    bsdf = next(n for n in t.nodes if n.type == "BSDF_PRINCIPLED")

    def image(kind, data=True):
        p = os.path.join(out, f"{sheet}_{kind}.png")
        if not os.path.exists(p):
            return None
        n = t.nodes.new("ShaderNodeTexImage")
        n.image = bpy.data.images.load(p)
        n.image.alpha_mode = "CHANNEL_PACKED"
        if data:
            n.image.colorspace_settings.name = "Non-Color"
        return n

    t.links.new(image("C", False).outputs[0], bsdf.inputs["Base Color"])
    plain = sheet in ("Roof", "Tiles", "Trim", "Swatch")
    normal = image("N")
    if normal:
        nm = t.nodes.new("ShaderNodeNormalMap")
        t.links.new(normal.outputs[0], nm.inputs["Color"])
        t.links.new(nm.outputs[0], bsdf.inputs["Normal"])
    if not plain:
        sep = t.nodes.new("ShaderNodeSeparateColor")
        t.links.new(image("R").outputs[0], sep.inputs[0])
        t.links.new(sep.outputs[1], bsdf.inputs["Roughness"])
        t.links.new(image("E", False).outputs[0], bsdf.inputs["Emission Color"])
        bsdf.inputs["Emission Strength"].default_value = 1.0
    me.materials.append(m)
    bpy.context.scene.collection.objects.link(bpy.data.objects.new("Sheet_" + sheet, me))
    bpy.ops.export_scene.gltf(filepath=os.path.join(out, f"sheet_{sheet}.glb"), export_format="GLB")
