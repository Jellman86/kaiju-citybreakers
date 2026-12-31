"""Builds the shipping container: one mesh with no texture, tinted by its part colour.

    blender -b --python container.py -- OUT_DIR JOB

8 wide, 8 high, 20 long, standing on the ground, doors at -Y (+Z in the game). Shade is baked
into vertex colours, so the grooves stay readable in flat light and one mesh does every colour.
"""

import os
import sys

import bpy

W, H, L = 4.0, 8.0, 10.0
verts, faces, shades = [], [], []


def quad(points, shade):
    n = len(verts)
    verts.extend(points)
    faces.append(tuple(range(n, n + 4)))
    shades.extend(shade if isinstance(shade, (list, tuple)) else [shade] * 4)


def box(x0, x1, y0, y1, z0, z1, shade=1.0):
    p = [(x, y, z) for z in (z0, z1) for x, y in ((x0, y0), (x1, y0), (x1, y1), (x0, y1))]
    low = shade * 0.8
    for i in range(4):
        j = (i + 1) % 4
        quad([p[i], p[j], p[j + 4], p[i + 4]], [low, low, shade, shade])
    quad([p[4], p[5], p[6], p[7]], shade)
    quad([p[3], p[2], p[1], p[0]], low * 0.7)


def ribs(a, b, count, deep):
    """Trapezoid corrugation from a to b: (position along, depth, shade)."""
    step = (b - a) / count
    out = []
    for i in range(count):
        s = a + i * step
        out += [(s, 0, 1.0), (s + step * 0.38, 0, 1.0), (s + step * 0.5, deep, 0.62), (s + step * 0.88, deep, 0.62)]
    return out + [(b, 0, 1.0)]


def sheet(profile, place, low, high, flip, dim=0.72):
    for (s0, d0, c0), (s1, d1, c1) in zip(profile, profile[1:]):
        pts = [place(s0, d0, low), place(s1, d1, low), place(s1, d1, high), place(s0, d0, high)]
        col = [c0 * dim, c1 * dim, c1, c0]
        if flip:
            pts.reverse(), col.reverse()
        quad(pts, col)


side = ribs(-L + 0.55, L - 0.55, 13, 0.42)
sheet(side, lambda s, d, z: (W - 0.14 - d, s, z), 0.75, H - 0.6, False)
sheet(side, lambda s, d, z: (-W + 0.14 + d, s, z), 0.75, H - 0.6, True)
back = ribs(-W + 0.5, W - 0.5, 5, 0.36)
sheet(back, lambda s, d, z: (s, L - 0.14 - d, z), 0.75, H - 0.6, True)
roof = ribs(-L + 0.55, L - 0.55, 13, 0.16)
sheet(roof, lambda s, d, x: (x, s, H - 0.12 - d), -W + 0.4, W - 0.4, True, 1.0)
quad([(-W, L, 0.3), (W, L, 0.3), (W, -L, 0.3), (-W, -L, 0.3)], 0.3)

for x in (-1, 1):
    a, b = sorted((x * W, x * (W - 0.5)))
    box(a, b, -L + 0.5, L - 0.5, 0.2, 0.8, 0.86)
    box(a, b, -L + 0.5, L - 0.5, H - 0.62, H, 1.06)
    for y in (-1, 1):
        c, d = sorted((y * L, y * (L - 0.55)))
        box(a, b, c, d, 0, H + 0.06, 0.94)
for y in (-1, 1):
    c, d = sorted((y * L, y * (L - 0.5)))
    box(-W + 0.5, W - 0.5, c, d, 0.2, 0.8, 0.86)
    box(-W + 0.5, W - 0.5, c, d, H - 0.62, H, 1.06)

# Doors: two flat leaves with a dark gap, hinges, and two lock bars each.
for x in (-1, 1):
    a, b = sorted((x * 0.07, x * (W - 0.52)))
    box(a, b, -L + 0.18, -L + 0.4, 0.82, H - 0.64, 0.9)
    for z in (2.2, 4.1, 6.0):
        box(a + 0.1, b - 0.1, -L + 0.06, -L + 0.18, z - 0.12, z + 0.12, 0.72)
    for at in (0.8, 2.3):
        m = x * at
        box(m - 0.09, m + 0.09, -L - 0.08, -L + 0.08, 0.7, H - 0.5, 1.3)
        box(m - 0.62 if x > 0 else m, m if x > 0 else m + 0.62, -L - 0.12, -L, 3.1, 3.32, 1.3)
quad([(-0.1, -L + 0.35, 0.8), (0.1, -L + 0.35, 0.8), (0.1, -L + 0.35, H - 0.6), (-0.1, -L + 0.35, H - 0.6)], 0.2)

out = sys.argv[sys.argv.index("--") + 1]
bpy.ops.wm.read_homefile(use_empty=True)
me = bpy.data.meshes.new("Container")
me.from_pydata(verts, [], faces)
colour = me.color_attributes.new("Color", "BYTE_COLOR", "CORNER")
for i, s in enumerate(shades):
    v = min(1.0, s * 0.77)
    colour.data[i].color_srgb = (v, v, v, 1)
me.validate()
obj = bpy.data.objects.new("Container", me)
bpy.context.scene.collection.objects.link(obj)
mat = bpy.data.materials.new("Paint")
mat.use_nodes = True
mat.use_backface_culling = True
tree = mat.node_tree
node = tree.nodes.new("ShaderNodeVertexColor")
node.layer_name = "Color"
tree.links.new(node.outputs[0], next(n for n in tree.nodes if n.type == "BSDF_PRINCIPLED").inputs["Base Color"])
me.materials.append(mat)
bpy.ops.export_scene.gltf(filepath=os.path.join(out, "Container.glb"), export_format="GLB")
xs, ys, zs = zip(*verts)
print("SIZE", max(xs) - min(xs), max(zs) - min(zs), max(ys) - min(ys), "TRIS", 2 * len(faces))

scene = bpy.context.scene
camera = bpy.data.objects.new("Camera", bpy.data.cameras.new("Camera"))
scene.collection.objects.link(camera)
scene.camera = camera
sun = bpy.data.objects.new("Sun", bpy.data.lights.new("Sun", "SUN"))
sun.data.energy = 4
sun.rotation_euler = (0.8, 0.2, -0.6)
scene.collection.objects.link(sun)
scene.world = bpy.data.worlds.new("World")
scene.world.color = (0.4, 0.5, 0.6)
bpy.context.view_layer.update()
from mathutils import Vector  # noqa: E402

camera.location = (17, -24, 13)
camera.rotation_euler = (Vector((0, 0, 3.6)) - camera.location).to_track_quat("-Z", "Y").to_euler()
scene.render.engine = "CYCLES"
scene.cycles.samples = 24
scene.render.resolution_x, scene.render.resolution_y = 900, 600
scene.render.filepath = os.path.join(out, "Container.png")
bpy.ops.render.render(write_still=True)
