#!/usr/bin/env python3
"""Original freestyle quads, a tree, a bush, and an excavator. Run with Blender."""
import math
import os
import sys

import bpy
import bmesh
from mathutils import Matrix, Vector

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), ".."))
OUT = os.path.join(ROOT, "game", "assets", "models")
TEX = os.path.join(ROOT, "game", "assets", "textures")
os.makedirs(OUT, exist_ok=True)


def clear():
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.object.delete()
    for block in (bpy.data.meshes, bpy.data.materials, bpy.data.images):
        for item in list(block):
            if item.users == 0:
                block.remove(item)


def color_mat(name, rgba, rough=0.5, metal=0.0):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = rgba
    bsdf.inputs["Roughness"].default_value = rough
    bsdf.inputs["Metallic"].default_value = metal
    return mat


def image_mat(name, path, rough=0.45, metal=0.12):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    nt = mat.node_tree
    bsdf = nt.nodes.get("Principled BSDF")
    tex = nt.nodes.new("ShaderNodeTexImage")
    tex.image = bpy.data.images.load(path)
    nt.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
    bsdf.inputs["Roughness"].default_value = rough
    bsdf.inputs["Metallic"].default_value = metal
    return mat


def leaf_mat(path):
    mat = bpy.data.materials.new("Leaf")
    mat.use_nodes = True
    mat.blend_method = "CLIP"
    mat.alpha_threshold = 0.45
    nt = mat.node_tree
    bsdf = nt.nodes.get("Principled BSDF")
    tex = nt.nodes.new("ShaderNodeTexImage")
    tex.image = bpy.data.images.load(path)
    nt.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
    nt.links.new(tex.outputs["Alpha"], bsdf.inputs["Alpha"])
    bsdf.inputs["Roughness"].default_value = 0.8
    return mat


def box_uv(bm, scale=8.0):
    uv = bm.loops.layers.uv.new("UVMap")
    for face in bm.faces:
        n = face.normal
        for loop in face.loops:
            co = loop.vert.co
            if abs(n.z) >= abs(n.x) and abs(n.z) >= abs(n.y):
                loop[uv].uv = (co.x * scale, co.y * scale)
            elif abs(n.x) >= abs(n.y):
                loop[uv].uv = (co.y * scale, co.z * scale)
            else:
                loop[uv].uv = (co.x * scale, co.z * scale)


def commit(bm, name, mat, loc=(0, 0, 0), rot=(0, 0, 0)):
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    obj.location = loc
    obj.rotation_euler = rot
    if mat is not None:
        mesh.materials.append(mat)
    return obj


def cube(name, loc, dims, mat, bevel=0.0, rot=(0, 0, 0), uv=8.0):
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    for v in bm.verts:
        v.co.x *= dims[0]
        v.co.y *= dims[1]
        v.co.z *= dims[2]
    if bevel > 0:
        bmesh.ops.bevel(bm, geom=list(bm.edges), offset=bevel, segments=1, affect="EDGES")
    box_uv(bm, uv)
    return commit(bm, name, mat, loc, rot)


def cyl(name, loc, radius, depth, mat, segments=16, rot=(0, 0, 0)):
    bm = bmesh.new()
    bmesh.ops.create_cone(
        bm,
        cap_ends=True,
        segments=segments,
        radius1=radius,
        radius2=radius,
        depth=depth,
    )
    box_uv(bm, 6.0)
    return commit(bm, name, mat, loc, rot)


def cone(name, loc, r1, r2, depth, mat, segments=8):
    bm = bmesh.new()
    bmesh.ops.create_cone(
        bm,
        cap_ends=True,
        segments=segments,
        radius1=r1,
        radius2=r2,
        depth=depth,
    )
    box_uv(bm, 2.0)
    return commit(bm, name, mat, loc)


def torus(name, loc, major, minor, mat, major_seg=28, minor_seg=8):
    bpy.ops.mesh.primitive_torus_add(
        major_segments=major_seg,
        minor_segments=minor_seg,
        major_radius=major,
        minor_radius=minor,
        location=loc,
    )
    obj = bpy.context.active_object
    obj.name = name
    obj.data.materials.append(mat)
    return obj


def ico(name, loc, radius, mat, subdiv=1):
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=subdiv, radius=radius)
    box_uv(bm, 1.5)
    return commit(bm, name, mat, loc)


def plane(name, loc, size, mat, rot=(0, 0, 0)):
    bm = bmesh.new()
    bmesh.ops.create_grid(bm, x_segments=1, y_segments=1, size=0.5)
    for v in bm.verts:
        v.co.x *= size[0]
        v.co.y *= size[1]
    uv = bm.loops.layers.uv.new("UVMap")
    for face in bm.faces:
        for loop in face.loops:
            co = loop.vert.co
            loop[uv].uv = (co.x / size[0] + 0.5, co.y / size[1] + 0.5)
    return commit(bm, name, mat, loc, rot)


def prop(name, loc, radius, mat):
    parts = []
    for axis in (0, 1):
        bm = bmesh.new()
        bmesh.ops.create_cube(bm, size=1.0)
        for v in bm.verts:
            if axis == 0:
                v.co.x *= radius * 2.0
                v.co.y *= radius * 0.16
            else:
                v.co.x *= radius * 0.16
                v.co.y *= radius * 2.0
            v.co.z *= 0.0016
            # A little blade pitch so the prop is not a flat plus.
            if abs(v.co.x) + abs(v.co.y) > radius * 0.2:
                v.co.z += 0.004 * (1.0 if v.co.y > 0 else -1.0)
        box_uv(bm, 3.0)
        mesh = bpy.data.meshes.new(name + "_b")
        bm.to_mesh(mesh)
        bm.free()
        obj = bpy.data.objects.new(name + "_b", mesh)
        bpy.context.collection.objects.link(obj)
        obj.location = loc
        mesh.materials.append(mat)
        parts.append(obj)
    bpy.ops.object.select_all(action="DESELECT")
    for obj in parts:
        obj.select_set(True)
    bpy.context.view_layer.objects.active = parts[0]
    bpy.ops.object.join()
    obj = bpy.context.view_layer.objects.active
    obj.name = name
    bpy.context.scene.cursor.location = loc
    bpy.ops.object.origin_set(type="ORIGIN_CURSOR")
    obj.location = loc
    return obj


def arm(name, a, b, width, thick, mat, bevel):
    mid = ((a[0] + b[0]) * 0.5, (a[1] + b[1]) * 0.5, (a[2] + b[2]) * 0.5)
    dx, dy = b[0] - a[0], b[1] - a[1]
    length = math.hypot(dx, dy)
    yaw = math.atan2(dx, dy)
    return cube(name, mid, (width, length, thick), mat, bevel, (0, 0, yaw), uv=14.0)


def motor(prefix, xy, z, radius, height, bell, dark, metal):
    cyl(prefix + "_can", (xy[0], xy[1], z), radius, height, dark, 14)
    cyl(prefix + "_bell", (xy[0], xy[1], z + height * 0.35), radius * 1.35, height * 0.28, metal, 14)


def export(path):
    bpy.ops.export_scene.gltf(
        filepath=path,
        export_format="GLB",
        export_apply=True,
        export_yup=True,
        export_materials="EXPORT",
        export_image_format="AUTO",
    )
    tris = 0
    for obj in bpy.context.scene.objects:
        if obj.type == "MESH":
            tris += sum(len(p.vertices) - 2 for p in obj.data.polygons)
    print(f"EXPORT {os.path.basename(path)} tris~{tris}")


def build_whoop():
    clear()
    carbon = image_mat("Carbon", os.path.join(TEX, "carbon.png"), 0.42, 0.18)
    duct = color_mat("Duct", (0.58, 0.6, 0.62, 1), 0.62, 0.0)
    dark = color_mat("Dark", (0.06, 0.06, 0.07, 1), 0.45, 0.25)
    metal = color_mat("Metal", (0.55, 0.56, 0.58, 1), 0.28, 0.7)
    orange = color_mat("Orange", (0.86, 0.32, 0.1, 1), 0.4, 0.0)
    blade = color_mat("Blade", (0.92, 0.93, 0.95, 1), 0.35, 0.0)
    span = 0.0265
    z = 0.008
    cube("Canopy", (0, 0, z), (0.028, 0.034, 0.01), carbon, 0.0012, uv=18)
    cube("Cam", (0, 0.02, z + 0.004), (0.012, 0.01, 0.008), orange, 0.0006)
    cyl("Lens", (0, 0.026, z + 0.004), 0.0035, 0.006, dark, 10, (math.pi / 2, 0, 0))
    mounts = [(-span, span), (span, span), (span, -span), (-span, -span)]
    for i, xy in enumerate(mounts):
        arm(f"Arm{i}", (0, 0, z), (xy[0], xy[1], z), 0.0045, 0.003, duct, 0.0004)
        motor(f"M{i}", xy, z, 0.0042, 0.007, 0.002, dark, metal)
        torus(f"Duct{i}", (xy[0], xy[1], z + 0.006), 0.0215, 0.0036, duct)
        prop(f"Prop{i}", (xy[0], xy[1], z + 0.009), 0.0185, blade)
    export(os.path.join(OUT, "whoop.glb"))


def build_open(name, span, prop_r, body, accent, pack, bevel, out_name):
    clear()
    carbon = image_mat("Carbon", os.path.join(TEX, "carbon.png"), 0.4, 0.2)
    accent_m = color_mat("Accent", accent, 0.42, 0.05)
    dark = color_mat("Dark", (0.05, 0.05, 0.06, 1), 0.4, 0.3)
    metal = color_mat("Metal", (0.62, 0.63, 0.66, 1), 0.25, 0.75)
    pack_m = color_mat("Pack", pack, 0.55, 0.0)
    blade = color_mat("Blade", (0.9, 0.91, 0.93, 1), 0.32, 0.0)
    blade_b = color_mat("BladeB", (0.15, 0.42, 0.78, 1), 0.32, 0.0)
    z = 0.012
    cube("PlateBottom", (0, 0, z - 0.004), (body, body * 1.15, 0.0035), carbon, bevel, uv=16)
    cube("PlateTop", (0, 0, z + 0.004), (body * 0.86, body, 0.0035), carbon, bevel, uv=16)
    cube("Pack", (0, -span * 0.15, z + 0.014), (body * 0.55, body * 0.9, 0.016), pack_m, bevel * 0.6)
    cube("Strap", (0, -span * 0.15, z + 0.02), (body * 0.62, 0.008, 0.004), accent_m, 0.0004)
    cube("Cam", (0, span + body * 0.15, z + 0.006), (0.018, 0.016, 0.014), accent_m, bevel * 0.5)
    cyl("Lens", (0, span + body * 0.15 + 0.012, z + 0.006), 0.006, 0.01, dark, 12, (math.pi / 2, 0, 0))
    # Camera cage bars.
    cube("CageL", (-0.016, span + body * 0.12, z + 0.012), (0.003, 0.02, 0.003), accent_m, 0.0003)
    cube("CageR", (0.016, span + body * 0.12, z + 0.012), (0.003, 0.02, 0.003), accent_m, 0.0003)
    cyl("Antenna", (0.01, -span * 0.8, z + 0.03), 0.0016, 0.045, dark, 6)
    mounts = [(-span, span), (span, span), (span, -span), (-span, -span)]
    for i, xy in enumerate(mounts):
        arm(f"Arm{i}", (0, 0, z), (xy[0], xy[1], z), body * 0.16, 0.004, carbon, bevel * 0.4)
        motor(f"M{i}", xy, z, prop_r * 0.18, prop_r * 0.22, 0.004, dark, metal)
        blade_mat = blade if i % 2 == 0 else blade_b
        prop(f"Prop{i}", (xy[0], xy[1], z + prop_r * 0.16), prop_r, blade_mat)
    export(os.path.join(OUT, out_name))


def build_tree():
    clear()
    bark = color_mat("Bark", (0.28, 0.2, 0.12, 1), 0.85, 0.0)
    leaf = leaf_mat(os.path.join(TEX, "leaves.png"))
    cone("Trunk", (0, 0, 1.3), 0.16, 0.07, 2.6, bark, 7)
    branches = [(0.4, 0.1, 2.3, 0.5), (-0.35, 0.25, 2.6, 0.4), (0.1, -0.45, 2.15, 0.45), (-0.15, -0.2, 3.0, 0.35)]
    for i, (x, y, z, length) in enumerate(branches):
        yaw = math.atan2(x, y if abs(y) > 0.05 else 0.05)
        cyl(f"Branch{i}", (x * 0.5, y * 0.5, z), 0.035, length, bark, 6, (0.9, 0, yaw))
    canopy = leaf
    ico("ClumpA", (0.1, 0.05, 3.15), 0.85, canopy, 1)
    ico("ClumpB", (-0.45, 0.2, 2.7), 0.55, canopy, 1)
    ico("ClumpC", (0.35, -0.3, 2.55), 0.5, canopy, 1)
    for i in range(8):
        ang = i * math.pi / 4
        loc = (math.cos(ang) * 0.7, math.sin(ang) * 0.7, 2.6 + (i % 3) * 0.25)
        plane(f"Card{i}", loc, (0.9, 0.7), leaf, (0.4, ang, 0.2))
    export(os.path.join(OUT, "tree.glb"))


def build_bush():
    clear()
    leaf = leaf_mat(os.path.join(TEX, "leaves.png"))
    bark = color_mat("Bark", (0.26, 0.18, 0.1, 1), 0.8, 0.0)
    cyl("Stem", (0, 0, 0.15), 0.03, 0.3, bark, 6)
    ico("A", (0, 0, 0.38), 0.32, leaf, 1)
    ico("B", (0.18, 0.05, 0.3), 0.22, leaf, 1)
    ico("C", (-0.12, -0.08, 0.28), 0.2, leaf, 1)
    export(os.path.join(OUT, "bush.glb"))


def build_excavator():
    clear()
    yellow = color_mat("Paint", (0.72, 0.55, 0.12, 1), 0.55, 0.05)
    dark = color_mat("Dark", (0.1, 0.1, 0.11, 1), 0.6, 0.2)
    glass = color_mat("Glass", (0.45, 0.55, 0.58, 1), 0.08, 0.0)
    rust = color_mat("Rust", (0.4, 0.22, 0.1, 1), 0.7, 0.2)
    # Tracks and body. Dimensions in meters, nose toward +Y.
    cube("TrackL", (-0.85, 0, 0.28), (0.45, 3.2, 0.55), dark, 0.02)
    cube("TrackR", (0.85, 0, 0.28), (0.45, 3.2, 0.55), dark, 0.02)
    cube("Body", (0, -0.15, 0.85), (1.5, 2.2, 0.7), yellow, 0.03)
    cube("Cab", (0, 0.15, 1.55), (1.35, 1.3, 0.85), yellow, 0.02)
    cube("WinF", (0, 0.78, 1.55), (1.2, 0.04, 0.6), glass, 0.005)
    cube("WinS", (0.68, 0.15, 1.55), (0.04, 1.0, 0.55), glass, 0.005)
    cube("Boom", (0.15, 1.5, 1.35), (0.22, 1.8, 0.22), yellow, 0.015, (0, 0.5, 0))
    cube("Stick", (0.15, 2.7, 0.85), (0.16, 1.3, 0.16), yellow, 0.01, (0, -0.4, 0))
    cube("Bucket", (0.15, 3.35, 0.45), (0.7, 0.45, 0.4), rust, 0.02)
    cube("Counter", (0, -1.15, 0.9), (1.3, 0.45, 0.4), dark, 0.02)
    export(os.path.join(OUT, "excavator.glb"))


if __name__ == "__main__":
    build_whoop()
    build_open("inch3", 0.055, 0.038, 0.05, (0.9, 0.48, 0.12, 1), (0.12, 0.16, 0.28, 1), 0.0012, "inch3.glb")
    build_open("inch5", 0.078, 0.0635, 0.07, (0.72, 0.12, 0.1, 1), (0.08, 0.08, 0.09, 1), 0.0016, "inch5.glb")
    build_tree()
    build_bush()
    build_excavator()
    print("MODELS DONE")
