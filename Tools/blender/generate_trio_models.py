"""Generate the three VAT hero 3D models (Shinkai, Thomas, Mikhail) and katanas in Blender 3.0+.

Genshin Impact / Demon Slayer anime aesthetic:
  - Sculpted anime anatomy & expressive faces (V-jaw, crisp nose, recessed curved eyes)
  - Multi-layered 3D ribbon/diamond-section hair blades faithful to each character sheet
  - Layered clothing with real thickness, sculpted folds, pleated hakama, 3D buckles & emblems
  - Unity Humanoid compatible 24-bone rig (Hips..Head, Shoulders..Toes, Weapon mounts)
  - Cel-shaded + inverted-hull ink outline Eevee preview renders (front, 3/4, face close-up)

Usage:
  blender -b --python-exit-code 1 --python Tools/blender/generate_trio_models.py -- [--output DIR] [--preview DIR]
"""
import argparse
from math import atan2, cos, exp, pi, sin
from pathlib import Path
import sys

import bmesh
import bpy
from mathutils import Vector


PALETTE = {
    "skin": "f2ccb2",
    "skin-shadow": "c07d67",
    "lip": "a4625a",
    "eye-white": "fff9f2",
    "ink": "18131a",
    "eye-light": "ffffff",
    "gold": "e6ab3c",
    "violet": "a663eb",
    "shirt": "eaecf0",
    "shirt-shadow": "bcc4d0",
    "coal": "1f242e",
    "coal-edge": "363f50",
    "dark-blue": "1d283d",
    "navy": "2e4160",
    "navy-edge": "475c7d",
    "silver": "cfd8e6",
    "steel": "d4dfe8",
    "steel-edge": "f2fbff",
    "brass": "b89a56",
    "leather": "242024",
    "sole": "15151a",
    "rubber": "2e2e34",
    "red": "b82935",
    "wrap": "e0ddd2",
    "wrap-shadow": "b0aea3",
    "green": "233b33",
    "green-edge": "3d5c52",
    "green-steel": "538f6b",
    "ivory": "ece8dc",
    "ivory-shadow": "ada89c",
    "hair-blue": "172033",
    "hair-blue-light": "2e3f5c",
    "hair-dark": "211f22",
    "hair-dark-light": "3e393d",
    "hair-white": "d9e3f2",
    "hair-white-light": "f2f7ff",
    "face": "ffffff",
    "iris": "ffffff",
}

PROFILES = {
    "Shinkai": {"width": 0.172, "depth": 0.118, "hair": "hair-blue", "hair_hi": "hair-blue-light", "brow": "hair-blue"},
    "Thomas": {"width": 0.184, "depth": 0.128, "hair": "hair-white", "hair_hi": "hair-white-light", "brow": "navy-edge"},
    "Mikhail": {"width": 0.204, "depth": 0.144, "hair": "hair-dark", "hair_hi": "hair-dark-light", "brow": "hair-dark"},
}

SEGMENTS = 24
MATERIALS = {}
CLOTH = {
    "coal", "coal-edge", "shirt", "shirt-shadow", "navy", "navy-edge", "dark-blue",
    "ivory", "ivory-shadow", "green", "green-edge", "wrap", "wrap-shadow", "leather",
}
METALS = {"steel", "silver", "brass", "green-steel", "steel-edge"}
TEXTURES = Path(__file__).resolve().parents[2] / "Assets/_Project/Art/Textures/Characters"
CHARACTER = None


def srgb_to_linear(hex_str):
    values = bytes.fromhex(hex_str)
    return tuple(
        (v / 255.0 / 12.92 if v < 11 else ((v / 255.0 + 0.055) / 1.055) ** 2.4)
        for v in values
    )


def reset(character=None):
    global CHARACTER
    CHARACTER = character
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.context.scene.unit_settings.system = "METRIC"
    MATERIALS.clear()


def material(name):
    if name not in MATERIALS:
        rgb = srgb_to_linear(PALETTE[name])
        mat = bpy.data.materials.new(("VAT_" if CHARACTER else "VAT/") + name)
        mat.diffuse_color = (*rgb, 1.0)
        mat.use_nodes = True
        nodes, links = mat.node_tree.nodes, mat.node_tree.links
        shader = nodes.get("Principled BSDF")
        shader.inputs["Base Color"].default_value = mat.diffuse_color
        shader.inputs["Roughness"].default_value = 0.28 if name in METALS else 0.62
        if name in METALS:
            shader.inputs["Metallic"].default_value = 0.72
        if CHARACTER:
            texture = {"face": "Face", "iris": "Iris", "skin": "Skin"}.get(name)
            if name.startswith("hair-"):
                texture = "Hair"
            elif name in CLOTH:
                texture = "Cloth"
            if texture:
                tex_path = TEXTURES / CHARACTER / (texture + ".png")
                if tex_path.is_file():
                    albedo = nodes.new("ShaderNodeTexImage")
                    albedo.image = bpy.data.images.load(str(tex_path), check_existing=True)
                    if texture in {"Face", "Iris", "Skin"}:
                        links.new(albedo.outputs["Color"], shader.inputs["Base Color"])
                    else:
                        mix = nodes.new("ShaderNodeMixRGB")
                        mix.blend_type = "MULTIPLY"
                        mix.inputs[0].default_value = 1.0
                        mix.inputs[2].default_value = mat.diffuse_color
                        links.new(albedo.outputs["Color"], mix.inputs[1])
                        links.new(mix.outputs[0], shader.inputs["Base Color"])
                    if texture == "Cloth":
                        norm_path = TEXTURES / CHARACTER / "ClothNormal.png"
                        if norm_path.is_file():
                            n_img = nodes.new("ShaderNodeTexImage")
                            n_img.image = bpy.data.images.load(str(norm_path), check_existing=True)
                            try:
                                n_img.image.colorspace_settings.name = "Non-Color"
                            except TypeError:
                                n_img.image.colorspace_settings.name = "Linear"
                            bump = nodes.new("ShaderNodeNormalMap")
                            bump.inputs["Strength"].default_value = 0.42
                            links.new(n_img.outputs["Color"], bump.inputs["Color"])
                            links.new(bump.outputs["Normal"], shader.inputs["Normal"])
        MATERIALS[name] = mat
    return MATERIALS[name]


def mesh(name, vertices, faces, color, rig=None, weights=None, smooth=True, uv_faces=None, outline=1.0):
    data = bpy.data.meshes.new(name)
    data.from_pydata(vertices, [], faces)
    bm = bmesh.new()
    bm.from_mesh(data)
    bmesh.ops.recalc_face_normals(bm, faces=list(bm.faces))
    bm.to_mesh(data)
    bm.free()
    data.update()
    obj = bpy.data.objects.new(name, data)
    bpy.context.collection.objects.link(obj)
    data.materials.append(material(color))
    for poly in data.polygons:
        poly.use_smooth = smooth
    if uv_faces:
        uv = data.uv_layers.new(name="UVMap")
        for poly, coords in zip(data.polygons, uv_faces):
            by_vert = dict(zip(faces[poly.index], coords))
            for loop in poly.loop_indices:
                uv.data[loop].uv = by_vert[data.loops[loop].vertex_index]
    else:
        bpy.context.view_layer.objects.active = obj
        obj.select_set(True)
        bpy.ops.object.mode_set(mode="EDIT")
        bpy.ops.mesh.select_all(action="SELECT")
        bpy.ops.uv.smart_project(island_margin=0.03)
        bpy.ops.object.mode_set(mode="OBJECT")
        obj.select_set(False)
    w_out = float(outline) if not isinstance(outline, bool) else (1.0 if outline else 0.0)
    if w_out > 0.0:
        vg = obj.vertex_groups.new(name="VAT_Outline")
        vg.add(list(range(len(vertices))), w_out, "REPLACE")
    # Bake vertex color (G = per-vertex outline thickness weight for Unity VAT/AnimeCelLit)
    vcol = data.vertex_colors.new(name="Col")
    col_rgba = (1.0, max(0.0, min(1.0, w_out)), 1.0, 1.0)
    for loop_col in vcol.data:
        loop_col.color = col_rgba
    if rig is not None:
        if isinstance(weights, str):
            weights = [{weights: 1.0}] * len(vertices)
        groups = {}
        for idx, inf in enumerate(weights):
            for bone, val in inf.items():
                if bone not in groups:
                    groups[bone] = obj.vertex_groups.new(name=bone)
                groups[bone].add([idx], val, "REPLACE")
        obj.parent = rig
        mod = obj.modifiers.new("Deformação VAT", "ARMATURE")
        mod.object = rig
    return obj


def cubic(a, b, c, d, t):
    return b + 0.5 * t * (c - a + t * (2 * a - 5 * b + 4 * c - d + t * (3 * b - a - 3 * c + d)))


def refine(rows, weights, cuts):
    if cuts <= 1:
        return rows, weights
    rows = [tuple(Vector(v) if i < 3 else v for i, v in enumerate(row)) for row in rows]
    dense, skin = [], []
    for i in range(len(rows) - 1):
        a, b = rows[max(0, i - 1)], rows[i]
        c, d = rows[i + 1], rows[min(len(rows) - 1, i + 2)]
        for j in range(cuts):
            t = j / cuts
            row = [cubic(*vals, t) for vals in zip(a, b, c, d)]
            dense.append((*row[:3], max(0.00012, row[3]), max(0.00012, row[4])))
            if isinstance(weights, list):
                lo, hi = weights[i], weights[i + 1]
                skin.append({
                    bone: val
                    for bone in lo.keys() | hi.keys()
                    if (val := lo.get(bone, 0.0) * (1.0 - t) + hi.get(bone, 0.0) * t) > 1e-5
                })
    return dense + [rows[-1]], (skin + [weights[-1]] if isinstance(weights, list) else weights)


def rings(
    name,
    rows,
    color,
    rig=None,
    weights=None,
    segments=SEGMENTS,
    angular=(0.0, 2.0 * pi),
    cap=True,
    wave=0.0,
    smooth=True,
    cuts=1,
    relief=None,
    uv_func=None,
    outline=1.0,
):
    rows, weights = refine(rows, weights, cuts)
    full = angular == (0.0, 2.0 * pi)
    vertices, faces, uvs = [], [], []
    n_rows = len(rows)
    for r_idx, (center, a, b, rx, ry) in enumerate(rows):
        t = r_idx / max(1, n_rows - 1)
        for i in range(segments):
            angle = angular[0] + (angular[1] - angular[0]) * i / (segments if full else segments - 1)
            rad = 1.0 + wave * (cos(5 * angle + 2.1 * t) + 0.42 * cos(9 * angle - 3.3 * t))
            pt = Vector(center) + Vector(a) * (rad * rx * cos(angle)) + Vector(b) * (rad * ry * sin(angle))
            vertices.append(pt if relief is None else relief(pt, angle, t))
    for r_idx in range(n_rows - 1):
        for i in range(segments if full else segments - 1):
            j = (i + 1) % segments
            v00 = r_idx * segments + i
            v01 = r_idx * segments + j
            v11 = (r_idx + 1) * segments + j
            v10 = (r_idx + 1) * segments + i
            faces.append((v00, v01, v11, v10))
            if uv_func is not None:
                uvs.append(tuple(uv_func(vertices[idx], idx % segments, idx // segments) for idx in (v00, v01, v11, v10)))
            else:
                u0 = i / (segments if full else segments - 1)
                u1 = (i + 1) / (segments if full else segments - 1)
                vv0 = r_idx / max(1, n_rows - 1)
                vv1 = (r_idx + 1) / max(1, n_rows - 1)
                if cap and full:
                    vv0, vv1 = vv0 * 0.70, vv1 * 0.70
                uvs.append(((u0, vv0), (u1, vv0), (u1, vv1), (u0, vv1)))
    if full and cap:
        for r_idx, cx in ((0, 0.25), (n_rows - 1, 0.75)):
            ring_ids = tuple(range(r_idx * segments, (r_idx + 1) * segments))
            faces.append(ring_ids)
            if uv_func is not None:
                uvs.append(tuple(uv_func(vertices[idx], idx % segments, r_idx) for idx in ring_ids))
            else:
                uvs.append(
                    tuple(
                        (cx + 0.13 * cos(2 * pi * i / segments), 0.85 + 0.13 * sin(2 * pi * i / segments))
                        for i in range(segments)
                    )
                )
    if isinstance(weights, list):
        weights = [w for w in weights for _ in range(segments)]
    return mesh(name, vertices, faces, color, rig, weights, smooth, uvs, outline=outline)


def horizontal(name, profile, color, rig, weights, **options):
    rows = [((x, y, z), (1, 0, 0), (0, 1, 0), rx, ry) for z, x, y, rx, ry in profile]
    return rings(name, rows, color, rig, weights, **options)


def hem(obj, thickness, offset=-1.0):
    mod = obj.modifiers.new("Espessura do tecido", "SOLIDIFY")
    mod.thickness = thickness
    mod.offset = offset
    bpy.context.view_layer.objects.active = obj
    bpy.ops.object.modifier_move_up(modifier=mod.name)
    surface_faces = len(obj.data.polygons)
    bpy.ops.object.modifier_apply(modifier=mod.name)
    uv = obj.data.uv_layers.active.data
    for poly in list(obj.data.polygons)[2 * surface_faces:]:
        loops = poly.loop_indices
        length = max(0.008, min(0.45, poly.area / max(1e-5, thickness)))
        for loop, coord in zip(loops, ((0, 0.95), (length, 0.95), (length, 0.968), (0, 0.968))):
            uv[loop].uv = coord
    return obj


def tube(name, path, color, rig=None, weights=None, segments=14, wave=0.0, cuts=1, relief=None, cap=True, uv_func=None, outline=1.0):
    points = [Vector(row[0]) for row in path]
    rows = []
    for i, (_, rx, ry) in enumerate(path):
        axis = (points[min(i + 1, len(path) - 1)] - points[max(i - 1, 0)]).normalized()
        cross = Vector((0, 1, 0)).cross(axis)
        if cross.length < 0.01:
            cross = Vector((1, 0, 0)).cross(axis)
        cross.normalize()
        rows.append((points[i], cross, axis.cross(cross), rx, ry))
    return rings(name, rows, color, rig, weights, segments=segments, wave=wave, cuts=cuts, relief=relief, cap=cap, uv_func=uv_func, outline=outline)


def line(name, pts, width, color, rig=None, bone=None, segments=8, outline=0.0):
    return tube(name, [(p, width, width) for p in pts], color, rig, bone, segments=segments, outline=outline)


def clean_skin_uv(_pt, seg, row):
    """Map non-torso skin (neck, forearms, hands, ears) to clean scar-free corner of Skin.png."""
    return (0.12 + 0.16 * ((seg % 16) / 16.0), 0.15 + 0.50 * min(1.0, row / 12.0))


def ellipsoid(name, center, size, color, rig=None, bone=None, sides=20, steps=10, uv_func=None, outline=0.5):
    x, y, z = center
    rx, ry, rz = size
    profile = [
        (z + rz * sin(a), x, y, max(0.00012, rx * cos(a)), max(0.00012, ry * cos(a)))
        for a in (-pi / 2 + pi * i / steps for i in range(steps + 1))
    ]
    return horizontal(name, profile, color, rig, bone, segments=sides, uv_func=uv_func, outline=outline)


def plate(name, points, color, rig, bone, thickness=0.003, smooth=False, offset_dir=(0, 1, 0), outline=0.6):
    n = len(points)
    ox, oy, oz = (Vector(offset_dir).normalized() * thickness)
    faces = [tuple(range(n)), tuple(reversed(range(n, 2 * n)))]
    faces += [(i, (i + 1) % n, (i + 1) % n + n, i + n) for i in range(n)]
    verts = list(points) + [(x + ox, y + oy, z + oz) for x, y, z in points]
    return mesh(name, verts, faces, color, rig, bone, smooth, outline=outline)


def ribbon(name, left_pts, right_pts, color, rig, bone, thickness=0.0035, smooth=True, outline=0.8):
    """Build a curved 3D ribbon strip (ideal for collars, lapels, straps, eyelashes, brows)."""
    n = len(left_pts)
    verts = []
    for p in left_pts:
        verts.append(Vector(p))
    for p in right_pts:
        verts.append(Vector(p))
    faces = [(i, i + 1, n + i + 1, n + i) for i in range(n - 1)]
    obj = mesh(name, verts, faces, color, rig, bone, smooth=smooth, outline=outline)
    if thickness > 0:
        hem(obj, thickness, offset=0.0)
    return obj


def blend(a, b, t):
    return {a: 1.0 - t, b: t}


# ==============================================================================
# UNITY HUMANOID RIG (24 BONES)
# ==============================================================================
def rig_for(name, width):
    arm = bpy.data.armatures.new(name + " Skeleton")
    rig = bpy.data.objects.new(name + "_Rig", arm)
    bpy.context.collection.objects.link(rig)
    bpy.context.view_layer.objects.active = rig
    rig.select_set(True)
    bpy.ops.object.mode_set(mode="EDIT")

    def bone(bid, a, b, parent=None, deform=True):
        eb = arm.edit_bones.new(bid)
        eb.head, eb.tail, eb.use_deform = a, b, deform
        if parent:
            eb.parent = arm.edit_bones[parent]
            eb.use_connect = (eb.parent.tail - eb.head).length < 0.0001

    bone("Hips", (0, 0, 0.90), (0, 0, 1.03))
    bone("Spine", (0, 0, 1.03), (0, 0, 1.20), "Hips")
    bone("Chest", (0, 0, 1.20), (0, 0, 1.44), "Spine")
    bone("Neck", (0, 0, 1.44), (0, 0, 1.54), "Chest")
    bone("Head", (0, 0, 1.54), (0, 0, 1.78), "Neck")
    bone("WeaponSheath", (width * 0.78, 0.025, 0.97), (width * 0.92, 0.025, 0.87), "Hips", False)

    landmarks = {}
    for side, sign in (("L", 1), ("R", -1)):
        upper = Vector((sign * width, 0.002, 1.41))
        elbow = Vector((sign * (width + 0.172), 0.010, 1.255))
        wrist = Vector((sign * (width + 0.318), -0.020, 1.115))
        knuckles = wrist + Vector((sign * 0.048, -0.004, -0.048))
        hip = Vector((sign * width * 0.50, 0.0, 0.93))
        knee = Vector((sign * (width * 0.54 + 0.014), -0.016, 0.53))
        ankle = Vector((sign * (width * 0.60 + 0.016), 0.006, 0.124))
        toe = Vector((ankle.x, -0.115, 0.052))
        for bid, a, b, p in [
            ("Shoulder", (0, 0, 1.41), upper, "Chest"),
            ("UpperArm", upper, elbow, "Shoulder." + side),
            ("LowerArm", elbow, wrist, "UpperArm." + side),
            ("Hand", wrist, knuckles, "LowerArm." + side),
            ("UpperLeg", hip, knee, "Hips"),
            ("LowerLeg", knee, ankle, "UpperLeg." + side),
            ("Foot", ankle, toe, "LowerLeg." + side),
            ("Toe", toe, (toe.x, -0.168, 0.052), "Foot." + side),
            ("WeaponMount", knuckles, knuckles + Vector((0, -0.075, 0)), "Hand." + side),
        ]:
            bone(bid + "." + side, a, b, p, bid != "WeaponMount")
        landmarks[side] = (sign, upper, elbow, wrist, knuckles, hip, knee, ankle)

    bpy.ops.object.mode_set(mode="OBJECT")
    rig.select_set(False)
    return rig, landmarks


def body_weights(z):
    if z < 1.03:
        return {"Hips": 1.0}
    if z < 1.20:
        t = (z - 1.03) / 0.17
        return {"Hips": 1.0 - t, "Spine": t}
    t = min((z - 1.20) / 0.19, 1.0)
    return {"Spine": 1.0 - t, "Chest": t}


# ==============================================================================
# SCULPTED ANIME HEAD & GENSHIN-STYLE EXPRESSIVE FACE
# ==============================================================================
def head_uv(pt, _seg, _row):
    # u=0.50 is exact center front (-Y), v maps z in [1.49, 1.77] -> [0, 1]
    u = (0.5 + atan2(pt.x, -pt.y) / (2.0 * pi)) % 1.0
    v = max(0.0, min(1.0, (pt.z - 1.49) / 0.28))
    return (u, v)


def face_surface_y(name, x, z):
    """Approximate front face Y coordinate for flushing eyes, brows, and mouth cleanly."""
    # Interpolated from head profile + facial relief
    ax = abs(x)
    base_y = -0.088 + 0.004 * ((z - 1.615) / 0.06) ** 2 + 0.038 * (ax / 0.085) ** 2
    socket = 0.0075 * exp(-((ax - 0.037) / 0.025) ** 2 - ((z - 1.615) / 0.017) ** 2)
    return base_y + socket


def face(name, rig):
    cfg = PROFILES[name]
    is_mikhail = name == "Mikhail"
    is_thomas = name == "Thomas"

    # Sculpted anime neck with sternocleidomastoid & clavicle hint
    neck_profile = [
        (1.415, 0, 0.008, 0.072, 0.062),
        (1.445, 0, 0.004, 0.056, 0.054),
        (1.490, 0, 0.002, 0.047, 0.046),
        (1.540, 0, 0.005, 0.049, 0.046),
    ]

    def neck_relief(p, angle, t):
        if sin(angle) < 0:
            # Subtle sternocleidomastoid V tendons + hollow at suprasternal notch
            ax = abs(p.x)
            scm = 0.0032 * exp(-((ax - (0.016 + 0.018 * t)) / 0.009) ** 2) * (1.0 - 0.5 * t)
            notch = 0.0055 * exp(-(ax / 0.014) ** 2 - ((p.z - 1.438) / 0.014) ** 2)
            p.y += notch - scm
        return p

    horizontal(
        "Pescoço esculpido",
        neck_profile,
        "skin",
        rig,
        [{"Chest": 1.0}, {"Chest": 0.45, "Neck": 0.55}, {"Neck": 1.0}, {"Head": 1.0}],
        segments=32,
        cuts=2,
        relief=neck_relief,
        uv_func=clean_skin_uv,
        outline=0.45,
    )

    # Genshin Impact anime head profile (sleek V-chin, defined jaw, clean cranium)
    head_profile = [
        (1.509, 0, -0.040, 0.015, 0.019),  # pointed anime chin tip
        (1.522, 0, -0.028, 0.038, 0.033),  # lower chin
        (1.546, 0, -0.008, 0.062, 0.050),  # jaw corner
        (1.572, 0, 0.002, 0.079, 0.068),   # lower cheek
        (1.598, 0, 0.006, 0.088, 0.081),   # cheekbone
        (1.624, 0, 0.009, 0.091, 0.088),   # eye level
        (1.656, 0, 0.014, 0.092, 0.093),   # brow / forehead
        (1.692, 0, 0.022, 0.089, 0.093),   # upper forehead
        (1.726, 0, 0.028, 0.076, 0.080),   # crown
        (1.752, 0, 0.026, 0.046, 0.052),   # top
        (1.764, 0, 0.024, 0.012, 0.015),   # apex
    ]

    def sculpt_head(p, angle, _t):
        if sin(angle) >= 0.10:
            return p
        ax, z = abs(p.x), p.z
        front = max(0.0, -sin(angle))

        # Tapered anime V-chin & crisp jaw plane
        chin_taper = exp(-((z - 1.522) / 0.030) ** 2)
        p.x *= 1.0 - 0.13 * chin_taper * front
        # Subtle chin forward projection
        p.y -= 0.005 * exp(-(ax / 0.020) ** 2 - ((z - 1.522) / 0.016) ** 2)

        # Recessed eye sockets (so curved eyes sit naturally inside the face!)
        socket = 0.0085 * exp(-((ax - 0.037) / 0.024) ** 2 - ((z - 1.615) / 0.017) ** 2)
        # Clean brow ridge
        brow = 0.0055 * exp(-((ax - 0.039) / 0.028) ** 2 - ((z - 1.644) / 0.011) ** 2)
        # Soft anime cheek fullness
        cheek = 0.0048 * exp(-((ax - 0.052) / 0.025) ** 2 - ((z - 1.584) / 0.020) ** 2)
        # Crisp, delicate Genshin anime nose (narrow ridge + clean pointed tip)
        bridge = 0.0125 * exp(-(ax / 0.0072) ** 2 - ((z - 1.602) / 0.022) ** 2)
        nose_tip = 0.0155 * exp(-(ax / 0.0088) ** 2 - ((z - 1.580) / 0.0085) ** 2)
        # Subtle philtrum & upper/lower lip plane
        lip_bump = 0.0030 * exp(-(ax / 0.016) ** 2 - ((z - 1.550) / 0.007) ** 2)

        p.y += socket - brow - cheek - bridge - nose_tip - lip_bump

        # Character-specific facial structure
        if is_thomas:
            p.x *= 1.015  # refined balanced oval
        elif is_mikhail:
            p.x *= 1.0 + 0.055 * exp(-((z - 1.555) / 0.036) ** 2)  # stronger angular jaw
        return p

    horizontal(
        "Cabeça anime esculpida",
        head_profile,
        "face",
        rig,
        "Head",
        segments=84,
        cuts=3,
        relief=sculpt_head,
        uv_func=head_uv,
        outline=0.42,
    )

    # Sculpted anime ears (helix rim + recessed concha + lobe)
    for s in (-1, 1):
        ellipsoid("Orelha", (s * 0.087, 0.006, 1.596), (0.012, 0.015, 0.028), "skin", rig, "Head", 18, 10, uv_func=clean_skin_uv, outline=0.4)
        ellipsoid("Concha da orelha", (s * 0.091, -0.003, 1.596), (0.006, 0.006, 0.016), "skin-shadow", rig, "Head", 14, 8, outline=0.0)
        helix = [
            (s * 0.088, -0.002, 1.616),
            (s * 0.096, 0.006, 1.614),
            (s * 0.097, 0.014, 1.598),
            (s * 0.092, 0.008, 1.576),
            (s * 0.084, 0.001, 1.574),
        ]
        tube("Hélice da orelha", [(p, 0.0036, 0.0036) for p in helix], "skin", rig, "Head", segments=8, uv_func=clean_skin_uv, outline=0.0)

    # GENSHIN IMPACT CURVED RECESSED ANIME EYES (zero outline inflation!)
    eye_h = 0.0122 if is_mikhail else 0.0108
    eye_w = 0.0235
    for s in (-1, 1):
        cx = s * 0.0390
        cz = 1.615

        # Curved sclera patch conforming to the recessed socket
        sc_verts, sc_faces = [], []
        nx, nz = 10, 6
        for iz in range(nz + 1):
            vz = -1.0 + 2.0 * iz / nz
            for ix in range(nx + 1):
                vx = -1.0 + 2.0 * ix / nx
                almond = max(0.0, 1.0 - vx * vx) ** 0.58
                slant = 0.0028 * vx * s
                ex = cx + vx * eye_w
                ez = cz + vz * eye_h * almond + slant
                ey = face_surface_y(name, ex, ez) - 0.0008
                sc_verts.append((ex, ey, ez))
        for iz in range(nz):
            for ix in range(nx):
                a = iz * (nx + 1) + ix
                sc_faces.append((a, a + 1, a + nx + 2, a + nx + 1))
        mesh("Esclera curva", sc_verts, sc_faces, "eye-white", rig, "Head", smooth=True, outline=0.0)

        # Curved painted iris sitting flush on the sclera (NO bug-eye bulge!)
        ir_r_x = 0.0106 if is_mikhail else 0.0102
        ir_r_z = 0.0110 if is_mikhail else 0.0102
        ir_cx = cx - s * 0.0010
        ir_cz = cz + 0.0006
        ir_verts, ir_faces, ir_uvs = [], [], []
        rn, tn = 5, 24
        ir_verts.append((ir_cx, face_surface_y(name, ir_cx, ir_cz) - 0.0024, ir_cz))
        for ir in range(1, rn + 1):
            frac = ir / rn
            for it in range(tn):
                ang = 2.0 * pi * it / tn
                ex = ir_cx + ir_r_x * frac * cos(ang)
                ez = ir_cz + ir_r_z * frac * sin(ang)
                ey = face_surface_y(name, ex, ez) - 0.0022 + 0.0006 * (frac ** 2)
                ir_verts.append((ex, ey, ez))
        for it in range(tn):
            j = (it + 1) % tn
            a, b, c = 0, 1 + it, 1 + j
            ir_faces.append((a, b, c))
            ir_uvs.append((
                (0.5, 0.5),
                (0.5 + 0.5 * (1 / rn) * cos(2 * pi * it / tn), 0.5 + 0.5 * (1 / rn) * sin(2 * pi * it / tn)),
                (0.5 + 0.5 * (1 / rn) * cos(2 * pi * j / tn), 0.5 + 0.5 * (1 / rn) * sin(2 * pi * j / tn)),
            ))
        for ir in range(1, rn):
            f0, f1 = ir / rn, (ir + 1) / rn
            for it in range(tn):
                j = (it + 1) % tn
                v00 = 1 + (ir - 1) * tn + it
                v01 = 1 + (ir - 1) * tn + j
                v11 = 1 + ir * tn + j
                v10 = 1 + ir * tn + it
                ir_faces.append((v00, v01, v11, v10))
                a0, a1 = 2 * pi * it / tn, 2 * pi * j / tn
                ir_uvs.append((
                    (0.5 + 0.5 * f0 * cos(a0), 0.5 + 0.5 * f0 * sin(a0)),
                    (0.5 + 0.5 * f0 * cos(a1), 0.5 + 0.5 * f0 * sin(a1)),
                    (0.5 + 0.5 * f1 * cos(a1), 0.5 + 0.5 * f1 * sin(a1)),
                    (0.5 + 0.5 * f1 * cos(a0), 0.5 + 0.5 * f1 * sin(a0)),
                ))
        mesh("Íris Genshin", ir_verts, ir_faces, "iris", rig, "Head", smooth=True, uv_faces=ir_uvs, outline=0.0)

        # Crisp sculpted upper eyelash arch with winged outer flick (no outline inflation)
        lash_lo, lash_hi = [], []
        for k in range(9):
            vx = -1.00 + 2.08 * k / 8.0
            almond = max(0.0, 1.0 - min(0.96, vx * vx)) ** 0.55
            slant = 0.0028 * vx * s
            ex = cx + vx * eye_w
            ez = cz + eye_h * almond + slant
            thick = 0.0036 * (0.45 + 0.55 * sin(pi * k / 8.0)) + (0.0016 if vx * s > 0.5 else 0.0)
            ey = face_surface_y(name, ex, ez) - 0.0032
            lash_lo.append((ex, ey, ez - 0.0005))
            lash_hi.append((ex, ey - 0.0006, ez + thick))
        ribbon("Cílio superior", lash_lo, lash_hi, "ink", rig, "Head", thickness=0.0014, smooth=True, outline=0.0)

        # Expressive sharp anime eyebrows (no outline inflation)
        brow_tilt = 0.0062 if is_mikhail else 0.0038
        brow_lo, brow_hi = [], []
        for k in range(7):
            t = k / 6.0
            ex = s * (0.016 + 0.050 * t)
            ez = 1.636 + brow_tilt * t + 0.0022 * sin(pi * t)
            ey = face_surface_y(name, ex, ez) - 0.0030
            bw = 0.0040 * (1.0 - 0.55 * t) * (0.6 + 0.4 * sin(pi * t))
            brow_lo.append((ex, ey, ez))
            brow_hi.append((ex, ey - 0.0004, ez + bw))
        ribbon("Sobrancelha anime", brow_lo, brow_hi, cfg["brow"], rig, "Head", thickness=0.0014, smooth=True, outline=0.0)


# ==============================================================================
# GENSHIN IMPACT MULTI-LAYERED 3D HAIR BLADES
# ==============================================================================
def hair_blade(label, root, mid1, mid2, tip, width, thickness, color, rig, ridge=0.55, steps=11):
    """Sculpted anime hair lock with crisp diamond/kite cross-section and razor-sharp tip."""
    p0, p1, p2, p3 = map(Vector, (root, mid1, mid2, tip))
    pts = []
    for i in range(steps):
        t = i / (steps - 1)
        u = 1.0 - t
        pt = (u ** 3) * p0 + 3 * (u ** 2) * t * p1 + 3 * u * (t ** 2) * p2 + (t ** 3) * p3
        pts.append(pt)

    # 8-vertex kite/diamond profile: flat inner back, crisp central front ridge, sharp side edges
    profile_shape = [
        (0.0, 1.0 + ridge),    # 0: front center sharp ridge
        (0.55, 0.48),          # 1: front-right bevel
        (1.0, -0.05),          # 2: right edge
        (0.55, -0.45),         # 3: back-right
        (0.0, -0.52),          # 4: back center
        (-0.55, -0.45),        # 5: back-left
        (-1.0, -0.05),         # 6: left edge
        (-0.55, 0.48),         # 7: front-left bevel
    ]
    n_prof = len(profile_shape)
    head_center = Vector((0.0, 0.015, 1.655))

    verts, faces, uvs = [], [], []
    for i, pt in enumerate(pts):
        t = i / (steps - 1)
        tangent = (pts[min(i + 1, steps - 1)] - pts[max(i - 1, 0)]).normalized()
        out_dir = (pt - head_center)
        out_dir = out_dir - tangent * out_dir.dot(tangent)
        if out_dir.length < 1e-4:
            out_dir = Vector((0, -1, 0))
        out_dir.normalize()
        side_dir = tangent.cross(out_dir).normalized()

        # Swell slightly near base then taper to razor-sharp anime tip
        w_scale = max(0.025, ((1.0 - t) ** 0.72) * (0.72 + 0.50 * sin(pi * min(1.0, t * 1.15))))
        t_scale = max(0.025, ((1.0 - t) ** 0.80) * (0.75 + 0.42 * sin(pi * t)))
        for px, py in profile_shape:
            verts.append(pt + side_dir * (px * width * w_scale) + out_dir * (py * thickness * t_scale))

    for i in range(steps - 1):
        v0, v1 = i / (steps - 1), (i + 1) / (steps - 1)
        for j in range(n_prof):
            k = (j + 1) % n_prof
            faces.append((i * n_prof + j, i * n_prof + k, (i + 1) * n_prof + k, (i + 1) * n_prof + j))
            # Map u across blade width so center ridge (j=0) is at u=0.5
            u0 = (0.5 + 0.5 * profile_shape[j][0])
            u1 = (0.5 + 0.5 * profile_shape[k][0])
            uvs.append(((u0, v0), (u1, v0), (u1, v1), (u0, v1)))

    # Cap root and sharp tip
    faces.append(tuple(range(n_prof)))
    uvs.append(tuple((0.5 + 0.5 * px, 0.0) for px, _ in profile_shape))
    last = (steps - 1) * n_prof
    faces.append(tuple(range(last, last + n_prof)))
    uvs.append(tuple((0.5 + 0.5 * px, 1.0) for px, _ in profile_shape))

    return mesh(label, verts, faces, color, rig, "Head", smooth=True, uv_faces=uvs)


def hair(name, rig):
    from random import Random

    cfg = PROFILES[name]
    base, hi = cfg["hair"], cfg["hair_hi"]
    is_thomas = name == "Thomas"
    is_mikhail = name == "Mikhail"
    rng = Random(910 + list(PROFILES).index(name) * 37)

    # Layer 1: Full sculpted inner hair volume cap hugging temples & nape (ZERO bald gaps!)
    cap_profile = [
        (1.578, 0, 0.048, 0.078, 0.052),
        (1.622, 0, 0.032, 0.098, 0.080),
        (1.668, 0, 0.018, 0.104, 0.098),
        (1.714, 0, 0.016, 0.102, 0.098),
        (1.748, 0, 0.019, 0.082, 0.082),
        (1.774, 0, 0.022, 0.050, 0.050),
        (1.790, 0, 0.024, 0.014, 0.014),
    ]
    horizontal("Base interna do cabelo", cap_profile, base, rig, "Head", segments=44, cuts=2, wave=0.020, outline=0.75)

    # Layer 2: Cohesive Genshin-style sculpted volume locks hugging skull & flicking cleanly at tips!
    tiers = [
        # (count, z_base, radius, reach, lift, width, thick, swirl)
        (16, 1.640, 0.092, 0.036, -0.068, 0.032, 0.015, 0.012),  # nape / lower back locks
        (20, 1.682, 0.098, 0.050, -0.036, 0.036, 0.017, 0.020),  # cohesive side & back volume
        (18, 1.724, 0.084, 0.056, 0.014, 0.034, 0.016, 0.024),   # upper layered silhouette locks
        (12, 1.758, 0.052, 0.050, 0.044, 0.030, 0.015, 0.020),   # crown top layered locks
    ]
    for t_idx, (count, z_base, radius, reach, lift, width, thick, swirl) in enumerate(tiers):
        for i in range(count):
            ang = 2.0 * pi * (i + 0.35 * t_idx) / count
            if t_idx < 2 and sin(ang) < -0.45:
                continue
            out = Vector((cos(ang), sin(ang), 0.0))
            side = Vector((-sin(ang), cos(ang), 0.0))

            if is_thomas:
                s_dir = 1.55 * swirl  # graceful windswept silver flow
                r_mult = 0.96
                l_mult = 0.88
            elif is_mikhail:
                s_dir = -0.55 * swirl  # fierce sharp jagged silhouette
                r_mult = 1.12
                l_mult = 1.15 if t_idx >= 2 else 0.92
            else:
                s_dir = 0.65 * swirl  # Shinkai dynamic cohesive spikes
                r_mult = 1.04
                l_mult = 1.04 if t_idx >= 2 else 0.95

            v_reach = reach * r_mult * rng.uniform(0.86, 1.14)
            v_lift = lift * l_mult * rng.uniform(0.80, 1.20)
            v_swirl = s_dir * rng.uniform(0.70, 1.20)
            z = z_base + rng.uniform(-0.007, 0.007)

            root = out * (radius * 0.86) + Vector((0, 0.016, z))
            mid1 = root + out * (v_reach * 0.50) + side * (v_swirl * 0.40) + Vector((0, 0, 0.016 + 0.004 * t_idx))
            mid2 = root + out * (v_reach * 0.86) + side * (v_swirl * 0.88) + Vector((0, 0, v_lift * 0.65 + 0.008))
            tip = root + out * v_reach + side * (v_swirl * 1.10) + Vector((0, 0, v_lift))

            col = hi if (i % 4 == 1 and t_idx >= 1) else base
            hair_blade(
                "Mecha de volume",
                root, mid1, mid2, tip,
                width * rng.uniform(0.88, 1.12),
                thick * rng.uniform(0.88, 1.12),
                col, rig, ridge=0.45,
            )

    # Layer 3: Cohesive overlapping front bangs, temple coverage & iconic hero locks!
    if name == "Shinkai":
        bangs = [
            ((-0.086, -0.012, 1.714), (-0.112, -0.044, 1.674), (-0.106, -0.042, 1.616), (-0.090, -0.026, 1.564), 0.028, 0.014, base),
            ((-0.072, -0.036, 1.734), (-0.096, -0.078, 1.696), (-0.088, -0.082, 1.644), (-0.072, -0.068, 1.594), 0.028, 0.014, base),
            ((-0.052, -0.054, 1.748), (-0.070, -0.100, 1.710), (-0.062, -0.102, 1.660), (-0.046, -0.088, 1.618), 0.028, 0.014, hi),
            ((-0.028, -0.064, 1.758), (-0.038, -0.112, 1.722), (-0.030, -0.110, 1.670), (-0.018, -0.096, 1.622), 0.028, 0.014, base),
            ((-0.004, -0.068, 1.760), (-0.002, -0.116, 1.724), (0.002, -0.112, 1.668), (0.004, -0.098, 1.612), 0.028, 0.014, hi),
            ((0.022, -0.064, 1.758), (0.036, -0.112, 1.722), (0.034, -0.110, 1.668), (0.024, -0.096, 1.624), 0.028, 0.014, base),
            ((0.048, -0.054, 1.748), (0.068, -0.100, 1.710), (0.064, -0.102, 1.658), (0.050, -0.088, 1.616), 0.028, 0.014, hi),
            ((0.070, -0.036, 1.734), (0.096, -0.078, 1.696), (0.090, -0.080, 1.642), (0.076, -0.064, 1.592), 0.028, 0.014, base),
            ((0.086, -0.012, 1.714), (0.112, -0.044, 1.674), (0.106, -0.040, 1.614), (0.090, -0.024, 1.564), 0.028, 0.014, base),
            # Compact dynamic crown spikes (matching shinkai_sheet.png silhouette!)
            ((-0.032, -0.012, 1.766), (-0.066, -0.020, 1.798), (-0.092, -0.016, 1.816), (-0.112, -0.010, 1.824), 0.026, 0.014, hi),
            ((0.030, -0.012, 1.766), (0.064, -0.020, 1.798), (0.090, -0.016, 1.816), (0.110, -0.010, 1.826), 0.026, 0.014, hi),
            ((0.002, 0.006, 1.772), (0.006, -0.004, 1.806), (0.012, -0.010, 1.826), (0.018, -0.012, 1.838), 0.026, 0.014, base),
        ]
    elif name == "Thomas":
        bangs = [
            ((-0.086, -0.012, 1.714), (-0.114, -0.046, 1.676), (-0.106, -0.044, 1.622), (-0.090, -0.028, 1.572), 0.028, 0.014, base),
            ((-0.070, -0.038, 1.734), (-0.096, -0.082, 1.698), (-0.086, -0.084, 1.648), (-0.068, -0.070, 1.602), 0.028, 0.014, hi),
            ((-0.048, -0.056, 1.750), (-0.072, -0.102, 1.712), (-0.058, -0.104, 1.664), (-0.040, -0.090, 1.622), 0.028, 0.014, base),
            ((-0.018, -0.064, 1.760), (-0.032, -0.112, 1.724), (-0.022, -0.110, 1.674), (-0.010, -0.096, 1.626), 0.026, 0.013, hi),
            ((0.024, -0.064, 1.760), (0.042, -0.112, 1.724), (0.036, -0.108, 1.670), (0.020, -0.096, 1.624), 0.028, 0.014, base),
            ((0.052, -0.052, 1.748), (0.078, -0.098, 1.710), (0.072, -0.098, 1.658), (0.054, -0.084, 1.614), 0.028, 0.014, hi),
            ((0.076, -0.028, 1.728), (0.106, -0.066, 1.690), (0.100, -0.058, 1.634), (0.086, -0.040, 1.580), 0.028, 0.014, base),
            # SIGNATURE CURVED JET-BLACK LOCK (sweeping crescent across upper-left forehead!)
            ((0.018, -0.018, 1.780), (-0.030, -0.094, 1.760), (-0.036, -0.120, 1.710), (0.008, -0.104, 1.638), 0.022, 0.014, "hair-dark"),
            # Graceful windswept silver top locks
            ((-0.020, -0.008, 1.770), (-0.062, -0.020, 1.800), (-0.094, -0.008, 1.816), (-0.114, 0.008, 1.818), 0.028, 0.014, hi),
            ((0.022, -0.008, 1.770), (0.064, -0.018, 1.802), (0.096, -0.004, 1.818), (0.116, 0.012, 1.820), 0.028, 0.014, hi),
        ]
    else:
        bangs = [
            ((-0.088, -0.012, 1.714), (-0.114, -0.046, 1.676), (-0.108, -0.042, 1.618), (-0.092, -0.026, 1.564), 0.028, 0.014, base),
            ((-0.072, -0.036, 1.734), (-0.098, -0.080, 1.698), (-0.088, -0.082, 1.644), (-0.072, -0.068, 1.594), 0.028, 0.014, base),
            ((-0.050, -0.054, 1.750), (-0.076, -0.100, 1.712), (-0.064, -0.102, 1.660), (-0.048, -0.088, 1.618), 0.028, 0.014, hi),
            # Parted center spikes framing forehead scar cleanly
            ((-0.016, -0.062, 1.766), (-0.032, -0.112, 1.736), (-0.024, -0.110, 1.682), (-0.014, -0.098, 1.632), 0.024, 0.014, base),
            ((0.022, -0.062, 1.766), (0.046, -0.112, 1.732), (0.042, -0.110, 1.674), (0.026, -0.096, 1.624), 0.026, 0.014, hi),
            ((0.052, -0.052, 1.748), (0.080, -0.098, 1.710), (0.072, -0.098, 1.656), (0.056, -0.084, 1.612), 0.028, 0.014, base),
            ((0.074, -0.034, 1.732), (0.102, -0.076, 1.696), (0.094, -0.076, 1.640), (0.078, -0.060, 1.590), 0.028, 0.014, hi),
            ((0.088, -0.012, 1.714), (0.114, -0.044, 1.674), (0.108, -0.040, 1.616), (0.092, -0.024, 1.564), 0.028, 0.014, base),
            # Compact fierce crown spikes (matching mikhail_sheet.png!)
            ((-0.034, -0.008, 1.766), (-0.070, -0.014, 1.804), (-0.100, -0.008, 1.828), (-0.122, 0.002, 1.838), 0.028, 0.015, hi),
            ((0.034, -0.008, 1.766), (0.070, -0.014, 1.804), (0.100, -0.008, 1.828), (0.122, 0.002, 1.838), 0.028, 0.015, hi),
            ((0.000, 0.006, 1.772), (0.004, 0.000, 1.812), (0.008, -0.006, 1.836), (0.012, -0.010, 1.850), 0.028, 0.015, base),
        ]

    for root, mid1, mid2, tip, w, th, col in bangs:
        hair_blade("Franja esculpida", root, mid1, mid2, tip, w, th, col, rig, ridge=0.52)

    # Layer 4: Full temple / sideburn framing locks covering upper ear/temple seamlessly
    for s in (-1, 1):
        for i in range(3):
            z = 1.676 + i * 0.022
            hair_blade(
                "Mecha lateral",
                (s * 0.088, 0.002, z),
                (s * (0.114 + 0.004 * i), -0.016, z + 0.006),
                (s * (0.108 + 0.004 * i), -0.014, z - 0.034),
                (s * (0.094 + 0.002 * i), -0.006, z - 0.072),
                0.024, 0.013, hi if i == 1 else base, rig, ridge=0.45,
            )


# ==============================================================================
# SCULPTED TORSO, LAYERED CLOTHING, FOLDS & ACCESSORIES
# ==============================================================================
def torso(name, width, depth, rig):
    is_mikhail = name == "Mikhail"
    is_thomas = name == "Thomas"

    # Sleek Genshin anime torso silhouette (strong V-taper, defined waist, anatomical chest/back)
    outline = [
        (0.87, 0.90, 0.78),
        (0.94, 0.98, 0.90),
        (1.01, 0.80, 0.86),  # crisp tailored waist
        (1.09, 0.81, 0.88),
        (1.18, 0.91, 0.96),
        (1.28, 1.00, 1.03),  # full ribcage/pectoral plane
        (1.37, 1.08, 1.02),  # broad shoulders
        (1.415, 1.04, 0.84),
        (1.452, 0.58, 0.62),
        (1.468, 0.34, 0.45),
    ]
    profile = [(z, 0.0, 0.008, width * w, depth * d) for z, w, d in outline]

    def layer(label, pr, color, **opts):
        return horizontal(
            label, pr, color, rig, [body_weights(row[0]) for row in pr], cuts=2, segments=36, **opts
        )

    if is_thomas:
        # Tailored Academy Military Jacket with sculpted seams & folds
        def jacket_relief(p, angle, t):
            # Subtle tailored waist creases + crisp chest plane
            if sin(angle) < 0:
                ax = abs(p.x)
                chest = 0.006 * exp(-((ax - 0.055) / 0.045) ** 2 - ((p.z - 1.29) / 0.08) ** 2)
                p.y -= chest
            return p

        layer("Casaca da Academia", profile[1:], "navy", wave=0.014, relief=jacket_relief)
        # Flared lower jacket skirt panels (basques) with real 3D thickness & front center split!
        basque_pr = [
            (0.79, 0, 0.006, width * 1.05, depth * 0.95),
            (0.84, 0, 0.005, width * 1.02, depth * 0.94),
            (0.92, 0, 0.004, width * 0.90, depth * 0.91),
            (0.99, 0, 0.004, width * 0.82, depth * 0.88),
        ]
        hem(
            layer("Bascos da casaca", basque_pr, "navy", angular=(-1.44, pi + 1.44), cap=False, wave=0.028),
            0.0045,
        )
        # Crisp silver/white bottom hem trim on the jacket skirt
        hem_pts = [
            (width * 1.06 * cos(a), 0.006 + depth * 0.96 * sin(a), 0.792)
            for a in [-1.42 + (pi + 2.84) * i / 30 for i in range(31)]
        ]
        line("Friso inferior da casaca", hem_pts, 0.0038, "silver", rig, "Hips", segments=8)

        # Structural silver piping seams (front princess seams, back chevron yoke)
        for s in (-1, 1):
            for back in (-1, 1):
                line(
                    "Vivo inferior da casaca",
                    [(s * 0.122, back * 0.095, 0.796), (s * 0.104, back * 0.108, 0.91), (s * 0.092, back * 0.114, 1.015)],
                    0.0034, "silver", rig, "Hips",
                )
                line(
                    "Vivo estrutural do peito",
                    [
                        (s * 0.092, back * 0.114, 1.025),
                        (s * 0.110, back * 0.120, 1.19),
                        (s * 0.124, back * 0.116, 1.34),
                        (s * 0.164, back * 0.086, 1.402),
                    ],
                    0.0034, "silver", rig, "Chest",
                )
            # Back chevron yoke piping (exact match to thomas_sheet.png back view!)
            line(
                "Vivo em V das costas",
                [(0, 0.138, 1.335), (s * 0.114, 0.120, 1.305), (s * 0.172, 0.062, 1.395)],
                0.0032, "silver", rig, "Chest",
            )
        # Front vertical silver closure line
        line("Fecho frontal prata", [(0, -0.126, 0.805), (0, -0.136, 1.10), (0, -0.140, 1.32), (0, -0.108, 1.43)], 0.0042, "silver", rig, "Chest")

        # Iconic Academy Geometric Diamond Emblem on Center Chest (see thomas_sheet.png zoom!)
        y_emb = -0.142
        diamond_outer = [
            (0.0, y_emb, 1.385),
            (0.056, y_emb + 0.014, 1.272),
            (0.0, y_emb - 0.002, 1.158),
            (-0.056, y_emb + 0.014, 1.272),
            (0.0, y_emb, 1.385),
        ]
        line("Emblema geométrico externo", diamond_outer, 0.0052, "silver", rig, "Chest")
        diamond_inner = [
            (0.0, y_emb - 0.002, 1.345),
            (0.032, y_emb + 0.007, 1.272),
            (0.0, y_emb - 0.003, 1.198),
            (-0.032, y_emb + 0.007, 1.272),
            (0.0, y_emb - 0.002, 1.345),
        ]
        line("Emblema geométrico interno", diamond_inner, 0.0036, "silver", rig, "Chest")
        line("Travessa superior", [(-0.050, y_emb + 0.012, 1.280), (0.0, y_emb - 0.004, 1.280), (0.050, y_emb + 0.012, 1.280)], 0.0038, "silver", rig, "Chest")
        line("Travessa inferior", [(-0.044, y_emb + 0.010, 1.258), (0.0, y_emb - 0.004, 1.258), (0.044, y_emb + 0.010, 1.258)], 0.0034, "silver", rig, "Chest")

        # Left-chest beveled Shield Crest Badge
        shield = [
            (0.082, -0.122, 1.312), (0.118, -0.108, 1.310),
            (0.115, -0.114, 1.278), (0.098, -0.125, 1.262),
            (0.081, -0.128, 1.280),
        ]
        plate("Brasão da Academia", shield, "silver", rig, "Chest", thickness=0.0055, offset_dir=(0.2, -1, 0))
        # Black neck cord + iconic red cylindrical talisman pendant!
        line("Cordão do pingente", [(0.025, -0.072, 1.488), (0.058, -0.115, 1.415), (0.082, -0.128, 1.358)], 0.0024, "ink", rig, "Chest")
        tube("Pingente vermelho", [((0.082, -0.130, 1.362), 0.0062, 0.0062), ((0.087, -0.132, 1.334), 0.0062, 0.0062)], "red", rig, "Chest", segments=14)
        ellipsoid("Aro do pingente", (0.082, -0.130, 1.362), (0.007, 0.007, 0.003), "silver", rig, "Chest", 12, 6)

    elif is_mikhail:
        # SCULPTED MUSCULAR SCARRED TORSO (real 3D pectorals, sternum groove, 6-pack abs!)
        def muscle_relief(p, angle, _t):
            if sin(angle) < 0:
                ax, z = abs(p.x), p.z
                # Defined pectoral shelves
                pec = 0.0155 * exp(-((ax - 0.064) / 0.048) ** 2 - ((z - 1.285) / 0.046) ** 2)
                # Central sternum & linea alba valley
                sternum = 0.0075 * exp(-(ax / 0.014) ** 2 - ((z - 1.24) / 0.14) ** 2)
                # 6-pack abdominal blocks
                ab1 = 0.0085 * exp(-((ax - 0.028) / 0.022) ** 2 - ((z - 1.195) / 0.022) ** 2)
                ab2 = 0.0080 * exp(-((ax - 0.027) / 0.021) ** 2 - ((z - 1.138) / 0.022) ** 2)
                ab3 = 0.0068 * exp(-((ax - 0.024) / 0.020) ** 2 - ((z - 1.080) / 0.022) ** 2)
                p.y += sternum - pec - ab1 - ab2 - ab3
            return p

        layer(
            "Tronco musculoso esculpido",
            [(z, x, y, rx * 0.94, ry * 0.96) for z, x, y, rx, ry in profile[1:]],
            "skin",
            wave=0.006,
            relief=muscle_relief,
        )

        # Open Deep Forest-Green Demon-Slayer Uniform Vest with real thickness
        hem(
            layer(
                "Uniforme verde aberto",
                [(z, x, y, rx * 1.035, ry * 1.05) for z, x, y, rx, ry in profile[1:]],
                "green",
                angular=(-1.04, pi + 1.04),
                cap=False,
                wave=0.026,
            ),
            0.0065,
        )
        # Small white rectangular left-chest pocket bar + gold waist button (matching mikhail_sheet.png!)
        plate(
            "Bolso branco no peito",
            [(0.115, -0.120, 1.326), (0.148, -0.106, 1.326), (0.148, -0.106, 1.314), (0.115, -0.120, 1.314)],
            "ivory", rig, "Chest", thickness=0.004, offset_dir=(0.2, -1, 0), outline=0.0,
        )
        ellipsoid("Botão dourado da cintura", (0.0, -depth * 0.99, 1.028), (0.010, 0.006, 0.010), "brass", rig, "Spine", 14, 8, outline=0.25)

        # Short Crisp Off-White / Ivory Haori draping cleanly over shoulders & back!
        haori_pr = [(z, x, y + 0.004, rx * 1.095, ry * 1.115) for z, x, y, rx, ry in profile[2:]]
        hem(
            layer("Haori marfim", haori_pr, "ivory", angular=(-0.72, pi + 0.72), cap=False, wave=0.020),
            0.0070,
        )
        # Signature soft grey/taupe mountain-diamond emblem on upper back of Haori!
        plate(
            "Emblema dorsal do haori",
            [
                (-0.095, 0.160, 1.215), (0.0, 0.178, 1.298), (0.095, 0.160, 1.215),
                (0.056, 0.172, 1.178), (0.0, 0.178, 1.168), (-0.056, 0.172, 1.178),
            ],
            "ivory-shadow", rig, "Chest", thickness=0.0035, offset_dir=(0, 1, 0), outline=0.0,
        )

    else:
        # SHINKAI: Crisp unbuttoned white dress shirt + long structured black coat with high collar & lapels
        layer(
            "Camisa branca social",
            [(z, x, y, rx * 0.935, ry * 0.95) for z, x, y, rx, ry in profile[1:]],
            "shirt",
            wave=0.022,
        )
        # Sculpted shirt buttons (clean, no bulky metal rod!)
        for bz in (1.075, 1.145, 1.215, 1.285, 1.345):
            ellipsoid("Botão da camisa", (0.0, -depth * 0.985, bz), (0.0042, 0.0022, 0.0042), "shirt-shadow", rig, "Chest", 12, 6, outline=0.0)
        # Crisp folded white shirt collar wings framing the open V-neck
        for s in (-1, 1):
            plate(
                "Colarinho da camisa",
                [
                    (s * 0.030, -0.056, 1.480), (s * 0.062, -0.076, 1.452),
                    (s * 0.042, -0.104, 1.404), (s * 0.010, -0.112, 1.428),
                ],
                "shirt", rig, "Chest", thickness=0.0032, offset_dir=(0, -1, 0), outline=0.35,
            )

        # Long Open Black-Charcoal Coat (upper torso + dramatic flared lower tails reaching mid-thigh!)
        coat_pr = [
            (0.66, 0, 0.034, width * 1.18, depth * 1.04),
            (0.74, 0, 0.028, width * 1.14, depth * 1.03),
            (0.84, 0, 0.020, width * 1.08, depth * 1.02),
            (0.94, 0, 0.012, width * 1.02, depth * 0.98),
        ] + [(z, x, y, rx * 1.04, ry * 1.055) for z, x, y, rx, ry in profile[2:]]
        hem(
            layer("Casaco longo aberto", coat_pr, "coal", angular=(-1.08, pi + 1.08), cap=False, wave=0.038),
            0.0060,
        )
        # Flush 3D folded coat lapels hugging the coat front smoothly
        for s in (-1, 1):
            lapel_in = [
                (s * 0.048, -0.066, 1.485),
                (s * 0.058, -0.102, 1.410),
                (s * 0.066, -0.122, 1.310),
                (s * 0.070, -0.120, 1.180),
            ]
            lapel_out = [
                (s * 0.088, -0.056, 1.492),
                (s * 0.106, -0.094, 1.405),
                (s * 0.088, -0.118, 1.305),
                (s * 0.074, -0.120, 1.180),
            ]
            ribbon("Lapela do casaco", lapel_in, lapel_out, "coal-edge", rig, "Chest", thickness=0.0040, smooth=True, outline=0.45)

    # HIGH STRUCTURED STANDING COLLAR (signature anime framing on all 3 heroes!)
    collar_col = "dark-blue" if is_thomas else ("green" if is_mikhail else "coal")
    if is_thomas:
        collar_pr = [(1.428, 0, 0.004, 0.068, 0.062), (1.464, 0, 0.005, 0.064, 0.058), (1.498, 0, 0.007, 0.061, 0.056)]
        hem(horizontal("Gola mandarim", collar_pr, collar_col, rig, "Chest", segments=32, cap=False), 0.0038)
        line(
            "Friso da gola",
            [(0.062 * cos(a), 0.007 + 0.057 * sin(a), 1.499) for a in [2 * pi * i / 28 for i in range(29)]],
            0.0028, "silver", rig, "Chest",
        )
    elif is_mikhail:
        collar_pr = [(1.430, 0, 0.004, 0.074, 0.066), (1.468, 0, 0.006, 0.070, 0.062), (1.504, 0, 0.008, 0.067, 0.060)]
        hem(horizontal("Gola do uniforme", collar_pr, collar_col, rig, "Chest", segments=32, angular=(-1.05, pi + 1.05), cap=False), 0.0042)
        line(
            "Friso branco da gola",
            [(0.068 * cos(a), 0.008 + 0.061 * sin(a), 1.505) for a in [-1.05 + (pi + 2.10) * i / 24 for i in range(25)]],
            0.0030, "ivory", rig, "Chest",
        )
    else:
        # Shinkai's dramatic flared upturned coat collar!
        collar_pr = [(1.425, 0, 0.006, 0.076, 0.068), (1.472, 0, 0.009, 0.088, 0.076), (1.524, 0, 0.014, 0.102, 0.086)]
        hem(horizontal("Gola alta estruturada", collar_pr, collar_col, rig, "Chest", segments=36, angular=(-1.05, pi + 1.05), cap=False), 0.0048)

    # STRUCTURED 3D BELT, LOOPS & BUCKLE
    belt_col = "wrap" if is_mikhail else "leather"
    belt_pr = [
        (0.954, 0, 0.004, width * 0.90, depth * 0.92),
        (0.964, 0, 0.004, width * 0.92, depth * 0.95),
        (1.000, 0, 0.004, width * 0.89, depth * 0.94),
        (1.008, 0, 0.004, width * 0.87, depth * 0.91),
    ]
    horizontal("Cinto estruturado", belt_pr, belt_col, rig, "Hips", segments=36, wave=0.010)
    # 3D Belt loops around waist
    for a in (-1.15, -0.45, 0.45, 1.15, 2.35, -2.35):
        lx, ly = width * 0.92 * cos(a), 0.004 + depth * 0.95 * sin(a)
        line("Passante do cinto", [(lx, ly, 0.950), (lx, ly, 1.012)], 0.0045, belt_col, rig, "Hips", segments=6)

    if is_thomas:
        ellipsoid("Fivela oval prata", (0.0, -depth * 0.985, 0.982), (0.042, 0.013, 0.026), "silver", rig, "Hips", 24, 12)
        ellipsoid("Miolo da fivela", (0.0, -depth * 1.045, 0.982), (0.031, 0.007, 0.017), "navy-edge", rig, "Hips", 20, 10)
    else:
        by = -depth * 0.995
        for z in (0.960, 1.002):
            line("Moldura horizontal fivela", [(-0.030, by, z), (0.030, by, z)], 0.0046, "silver", rig, "Hips")
        for x in (-0.030, 0.030):
            line("Moldura vertical fivela", [(x, by, 0.960), (x, by, 1.002)], 0.0046, "silver", rig, "Hips")
        line("Pino da fivela", [(-0.026, by - 0.004, 0.981), (0.016, by - 0.004, 0.981)], 0.0028, "silver", rig, "Hips")
        for i in range(5):
            ellipsoid("Ilhó do cinto", (0.042 + i * 0.011, -depth * 0.95, 0.981), (0.0028, 0.0020, 0.0028), "silver", rig, "Hips", 10, 5)


# ==============================================================================
# SCULPTED ARMS, SLEEVES, CUFFS & HANDS
# ==============================================================================
def arm_and_hand(name, rig, side, points):
    s, shoulder, elbow, wrist, knuckle, _, _, _ = points
    upper, lower, hand = "UpperArm." + side, "LowerArm." + side, "Hand." + side
    is_mikhail = name == "Mikhail"
    is_thomas = name == "Thomas"

    cuff = wrist.lerp(elbow, 0.36 if is_mikhail else 0.09)
    # Smooth natural anime shoulder slope (blends cleanly into torso, ZERO football shoulder pads!)
    sh_in = shoulder + Vector((-s * 0.036, 0.002, -0.024))
    sh_mid = shoulder + Vector((-s * 0.006, 0.002, -0.018))
    shape = [
        (sh_in, 0.048, 0.056),
        (sh_mid, 0.054, 0.060),
        (shoulder.lerp(elbow, 0.34), 0.051, 0.055),
        (shoulder.lerp(elbow, 0.72), 0.044, 0.049),
        (elbow, 0.043, 0.048),
        (elbow.lerp(cuff, 0.35), 0.040, 0.045),
        (elbow.lerp(cuff, 0.75), 0.037, 0.042),
        (cuff, 0.035, 0.039),
    ]
    if is_mikhail:
        # Dramatic wide flared Haori kimono sleeves draping smoothly from shoulder!
        shape = [
            (p, r * (1.0 + 1.10 * (i / 7.0) ** 1.35), t * (1.0 + 1.25 * (i / 7.0) ** 1.35))
            for i, (p, r, t) in enumerate(shape)
        ]

    sleeve_col = "ivory" if is_mikhail else ("navy" if is_thomas else "coal")
    sleeve_obj = tube(
        "Manga " + side,
        shape,
        sleeve_col,
        rig,
        [
            blend("Chest", upper, 0.32), blend("Chest", upper, 0.82),
            {upper: 1.0}, {upper: 1.0}, blend(upper, lower, 0.5),
            {lower: 1.0}, {lower: 1.0}, {lower: 1.0},
        ],
        segments=30,
        wave=0.052 if is_mikhail else 0.038,
        cuts=2,
        cap=not is_mikhail,
    )
    if is_mikhail:
        hem(sleeve_obj, 0.0045)

    # Structured cuffs + trim
    edge = shape[-1][1:]
    cuff_col = "ivory-shadow" if is_mikhail else ("navy-edge" if is_thomas else "coal-edge")
    cuff_edge = cuff.lerp(wrist, 0.09)
    if not is_mikhail:
        tube(
            "Punho " + side,
            [
                (cuff.lerp(elbow, 0.14), edge[0] * 1.12, edge[1] * 1.12),
                (cuff, edge[0] * 1.13, edge[1] * 1.13),
                (cuff_edge, edge[0] * 1.02, edge[1] * 1.02),
            ],
            cuff_col, rig, lower, segments=28,
        )
        # Silver cuff trim (Thomas) or white dress shirt cuff peeking out (Shinkai)!
        trim_end = cuff.lerp(wrist, 0.32)
        tube(
            "Friso do punho " + side,
            [(cuff_edge, edge[0] * 0.88, edge[1] * 0.88), (trim_end, 0.032, 0.030)],
            "silver" if is_thomas else "shirt", rig, lower, segments=24,
        )

    # Forearm & wrist (clean_skin_uv so chest scars never repeat on arms/hands!)
    fa_scale = 1.16 if is_mikhail else 1.0
    tube(
        "Antebraço " + side,
        [
            (cuff.lerp(elbow, 0.25), 0.034 * fa_scale, 0.032 * fa_scale),
            (cuff.lerp(wrist, 0.45), 0.029 * fa_scale, 0.025 * fa_scale),
            (wrist, 0.023 * fa_scale, 0.018 * fa_scale),
        ],
        "skin", rig, [{lower: 1.0}, {lower: 1.0}, blend(lower, hand, 0.50)], segments=18, uv_func=clean_skin_uv, outline=0.65,
    )

    # Sculpted anime hand with tapered relaxed fingers
    forward = (knuckle - wrist).normalized()
    across = Vector((s, 0.0, 1.0)).normalized()
    palm = wrist.lerp(knuckle, 0.58)
    tube(
        "Palma " + side,
        [
            (wrist, 0.022, 0.016),
            (palm, 0.034, 0.018),
            (knuckle, 0.033, 0.014),
            (knuckle + forward * 0.008, 0.028, 0.011),
        ],
        "skin", rig, [blend(lower, hand, 0.45), {hand: 1.0}, {hand: 1.0}, {hand: 1.0}], segments=16, uv_func=clean_skin_uv, outline=0.55,
    )
    for i, flen in enumerate((0.042, 0.050, 0.046, 0.035)):
        start = knuckle + across * ((i - 1.5) * 0.0155)
        tube(
            "Dedo " + side,
            [
                (start, 0.0074, 0.0072),
                (start + forward * flen * 0.45, 0.0068, 0.0060),
                (start + forward * flen * 0.80 + Vector((0, 0.007, 0)), 0.0056, 0.0048),
                (start + forward * flen + Vector((0, 0.013, 0)), 0.0032, 0.0030),
            ],
            "skin", rig, hand, segments=10, uv_func=clean_skin_uv, outline=0.35,
        )
    thumb = palm - across * 0.025
    tube(
        "Polegar " + side,
        [
            (thumb, 0.0092, 0.0085),
            (thumb - across * 0.017 + forward * 0.020, 0.0082, 0.0068),
            (thumb - across * 0.015 + forward * 0.040, 0.0046, 0.0040),
        ],
        "skin", rig, hand, segments=10, uv_func=clean_skin_uv, outline=0.35,
    )


# ==============================================================================
# SCULPTED LEGS, PLEATED HAKAMA, KYAHAN WRAPS & DETAILED BOOTS
# ==============================================================================
def legs_and_boots(name, rig, side, points):
    s, _, _, _, _, hip, knee, ankle = points
    upper, lower, foot, toe = "UpperLeg." + side, "LowerLeg." + side, "Foot." + side, "Toe." + side
    is_mikhail = name == "Mikhail"
    is_thomas = name == "Thomas"
    cloth = "green" if is_mikhail else ("dark-blue" if is_thomas else "leather")
    cuff = 0.295 if is_mikhail else (0.285 if is_thomas else 0.215)

    shape = [
        (0.94, hip.x * 0.88, 0.002, 0.102, 0.102),
        (0.88, hip.x * 0.98, 0.005, 0.098, 0.102),
        (0.80, hip.x * 1.04, 0.004, 0.086, 0.090),
        (0.69, hip.x * 1.07, -0.003, 0.072, 0.076),
        (0.58, knee.x, -0.015, 0.064, 0.068),
        (0.53, knee.x, -0.015, 0.062, 0.063),
        (0.47, knee.x * 1.02, -0.004, 0.061, 0.062),
        (0.35, ankle.x, 0.007, 0.056, 0.058),
        (cuff, ankle.x, 0.005, 0.047, 0.049),
    ]
    if is_mikhail:
        # Voluminous ballooning Hakama silhouette gathering sharply into shin wraps!
        hakama_mult = (1.02, 1.18, 1.32, 1.56, 1.76, 1.84, 1.94, 1.78, 1.04)
        shape = [(z, x + s * 0.010, y, r * m, q * m) for (z, x, y, r, q), m in zip(shape, hakama_mult)]
    shape.reverse()

    def leg_relief(p, angle, t):
        if is_mikhail:
            # REAL SCULPTED VERTICAL BOX PLEATS on Mikhail's Hakama (10 crisp ridges & valleys!)
            pleat_env = sin(pi * t) ** 0.65
            pleat = 0.014 * pleat_env * (cos(6.0 * angle) + 0.35 * cos(12.0 * angle))
            cx = ankle.x + (hip.x - ankle.x) * t
            dx, dy = p.x - cx, p.y
            rad = (dx * dx + dy * dy) ** 0.5 + 1e-5
            p.x += (dx / rad) * pleat
            p.y += (dy / rad) * pleat
        else:
            # Tailored trouser knee tension folds
            knee_fold = 0.0042 * exp(-((p.z - 0.53) / 0.055) ** 2) * cos(4.0 * angle + 1.2)
            p.y += knee_fold
        return p

    leg_weights = [
        {lower: 1.0} if z < 0.50
        else blend(lower, upper, max(0.0, min(1.0, (z - 0.50) / 0.13))) if z < 0.63
        else blend(upper, "Hips", 0.40 if z > 0.90 else (0.12 if z > 0.81 else 0.0))
        for z, *_ in shape
    ]
    horizontal(
        "Calças esculpidas " + side,
        shape, cloth, rig, leg_weights,
        segments=48 if is_mikhail else 36,
        wave=0.025 if is_mikhail else 0.032,
        cuts=2,
        relief=leg_relief,
    )

    x = ankle.x
    if is_mikhail:
        # Traditional Zori sandals + dark-green Tabi socks + layered white Kyahan shin wraps!
        horizontal(
            "Sola da sandália " + side,
            [
                (0.008, x, -0.058, 0.058, 0.122),
                (0.022, x, -0.060, 0.061, 0.124),
                (0.032, x, -0.058, 0.058, 0.120),
            ],
            "rubber", rig, [{foot: 0.80, toe: 0.20}] * 3, segments=26,
        )
        horizontal(
            "Meia tabi " + side,
            [
                (0.030, x, -0.056, 0.055, 0.114),
                (0.058, x, -0.050, 0.054, 0.108),
                (0.080, x, -0.038, 0.049, 0.088),
                (0.106, x, -0.015, 0.046, 0.056),
                (0.128, x, 0.004, 0.045, 0.044),
            ],
            "green", rig, [{foot: 0.80, toe: 0.20}, {foot: 0.90, toe: 0.10}, {foot: 1.0}, {foot: 1.0}, blend(foot, lower, 0.35)],
            segments=26,
        )
        # Raised V-straps of Zori sandal
        for sign in (-1, 1):
            line(
                "Tira da sandália " + side,
                [(x + sign * 0.045, -0.038, 0.072), (x + sign * 0.028, -0.088, 0.080), (x + s * 0.014, -0.148, 0.064)],
                0.0075, "green-edge", rig, foot, segments=10,
            )
        # Layered white Kyahan cloth shin wraps with sculpted overlapping diagonal bandages!
        horizontal(
            "Perneira kyahan " + side,
            [
                (0.095, x, 0.003, 0.047, 0.045),
                (0.150, x, 0.005, 0.050, 0.049),
                (0.208, x, 0.006, 0.055, 0.054),
                (0.262, x, 0.006, 0.062, 0.059),
                (0.305, x, 0.004, 0.063, 0.060),
            ],
            "wrap", rig,
            [blend(foot, lower, 0.45), blend(foot, lower, 0.82), {lower: 1.0}, {lower: 1.0}, {lower: 1.0}],
            segments=32, wave=0.015,
        )
        for i in range(6):
            z = 0.118 + 0.032 * i
            rad = 0.049 + i * 0.0028
            for d_sign in (-1, 1):
                pts = [
                    (x + rad * cos(a), 0.005 + rad * sin(a), z + d_sign * 0.013 * cos(a))
                    for a in [-pi / 2 + 2 * pi * j / 24 for j in range(25)]
                ]
                line("Faixa cruzada " + side, pts, 0.0038, "wrap-shadow" if d_sign < 0 else "wrap", rig, lower, segments=8)
    else:
        # DETAILED STRUCTURED BOOTS (chunky treaded sole + heel block + toe cap + shaft + laces/trim!)
        boot_top = 0.308 if is_thomas else 0.224
        # Sculpted rubber outsole with defined heel & arch
        horizontal(
            "Sola tratorada " + side,
            [
                (0.006, x, -0.056, 0.057, 0.122),
                (0.018, x, -0.060, 0.062, 0.125),
                (0.032, x, -0.060, 0.061, 0.121),
                (0.042, x, -0.057, 0.056, 0.114),
            ],
            "rubber", rig, [{foot: 0.80, toe: 0.20}] * 4, segments=28, wave=0.016,
        )
        # Separate raised heel block
        horizontal(
            "Salto da bota " + side,
            [(0.004, x, 0.022, 0.046, 0.042), (0.034, x, 0.022, 0.047, 0.043)],
            "sole", rig, foot, segments=20,
        )
        # Structured vamp & reinforced toe cap
        boot_col = "leather" if is_thomas else "sole"
        horizontal(
            "Cabedal da bota " + side,
            [
                (0.036, x, -0.058, 0.058, 0.115),
                (0.064, x, -0.052, 0.058, 0.112),
                (0.084, x, -0.042, 0.052, 0.095),
                (0.105, x, -0.022, 0.048, 0.068),
                (0.130, x, 0.004, 0.047, 0.046),
            ],
            boot_col, rig,
            [{foot: 0.80, toe: 0.20}, {foot: 0.90, toe: 0.10}, {foot: 1.0}, {foot: 1.0}, blend(foot, lower, 0.35)],
            segments=28,
        )
        # Boot shaft with ankle crease
        horizontal(
            "Cano da bota " + side,
            [
                (0.095, x, 0.002, 0.048, 0.047),
                (0.140, x, 0.003, 0.046, 0.048),
                (boot_top - 0.068, x, 0.004, 0.052, 0.053),
                (boot_top - 0.014, x, 0.006, 0.056, 0.055),
                (boot_top, x, 0.007, 0.057, 0.056),
            ],
            boot_col, rig,
            [{foot: 1.0}, blend(foot, lower, 0.72), {lower: 1.0}, {lower: 1.0}, {lower: 1.0}],
            segments=28, wave=0.026,
        )
        # Top collar rim (silver trim for Thomas matching thomas_sheet.png, rubber collar for Shinkai!)
        rim_col = "silver" if is_thomas else "coal-edge"
        line(
            "Borda da bota " + side,
            [(x + 0.058 * cos(a), 0.007 + 0.057 * sin(a), boot_top - 0.003) for a in [2 * pi * j / 24 for j in range(25)]],
            0.0038, rim_col, rig, lower,
        )
        if is_thomas:
            # Sleek Academy boot vertical shin trim
            for off in (-1, 1):
                line(
                    "Friso vertical da bota " + side,
                    [(x + off * 0.024, -0.047, 0.115), (x + off * 0.026, -0.049, boot_top - 0.008)],
                    0.0028, "navy-edge", rig, lower,
                )
        else:
            # Shinkai combat boot metal eyelets & crisscrossed laces!
            for i in range(5):
                z = 0.112 + i * 0.020
                line("Cadarço A " + side, [(x - 0.022, -0.050, z), (x + 0.022, -0.051, z + 0.014)], 0.0025, "coal-edge", rig, lower)
                line("Cadarço B " + side, [(x + 0.022, -0.050, z), (x - 0.022, -0.051, z + 0.014)], 0.0025, "coal-edge", rig, lower)
                for off in (-1, 1):
                    ellipsoid("Ilhó da bota " + side, (x + off * 0.024, -0.050, z), (0.0042, 0.0024, 0.0042), "silver", rig, lower, 10, 5)


# ==============================================================================
# DETAILED KATANAS & SCABBARDS (SHINKAI & MIKHAIL)
# ==============================================================================
def sword(is_mikhail):
    steel = "green-steel" if is_mikhail else "steel"
    wrap = "wrap" if is_mikhail else "leather"
    accent = "green" if is_mikhail else "brass"

    # Oval-section Tsuka (handle) with diamond ito-maki wrapping
    tube(
        "Empunhadura",
        [((0, 0, -0.225), 0.015, 0.011), ((0, 0, -0.214), 0.019, 0.014), ((0, 0, -0.014), 0.019, 0.014), ((0, 0, 0.0), 0.016, 0.011)],
        wrap, segments=20,
    )
    for i in range(11):
        z = -0.206 + i * 0.019
        for s in (-1, 1):
            plate(
                "Trançado ito-maki",
                [(0, s * 0.015, z - 0.007), (0.009, s * 0.015, z), (0, s * 0.015, z + 0.007), (-0.009, s * 0.015, z)],
                accent, None, None, thickness=0.0014, offset_dir=(0, s, 0),
            )
    for z in (-0.225, -0.212, -0.010, 0.003):
        horizontal("Fuchi-Kashira", [(z, 0, 0, 0.020, 0.015), (z + 0.006, 0, 0, 0.020, 0.015)], "brass", None, None, segments=20)

    # Detailed Tsuba (handguard)
    if is_mikhail:
        # Ornate 8-pointed floral/starburst green-and-gold tsuba (mikhail_sheet.png!)
        horizontal("Miolo da tsuba", [(0.0, 0, 0, 0.022, 0.020), (0.011, 0, 0, 0.022, 0.020)], "brass", None, None, segments=24)
        for i in range(8):
            a = 2 * pi * i / 8
            ellipsoid("Pétala da tsuba", (0.030 * cos(a), 0.027 * sin(a), 0.0055), (0.013, 0.011, 0.0048), "green-edge", sides=14, steps=7)
            ellipsoid("Detalhe dourado", (0.038 * cos(a), 0.034 * sin(a), 0.0055), (0.004, 0.004, 0.0052), "brass", sides=10, steps=5)
    else:
        # Shinkai ornate circular brass tsuba with engraved border
        horizontal(
            "Tsuba circular",
            [(0, 0, 0, 0.034, 0.033), (0.002, 0, 0, 0.043, 0.041), (0.010, 0, 0, 0.043, 0.041), (0.013, 0, 0, 0.034, 0.033)],
            "brass", None, None, segments=44,
        )
        for i in range(12):
            a = 2 * pi * i / 12
            ellipsoid("Gravação da tsuba", (0.035 * cos(a), 0.033 * sin(a), 0.0115), (0.0026, 0.0026, 0.0012), "leather", sides=10, steps=5)

    # Habaki (blade collar) + Curved Katana Blade with crisp Shinogi ridge & bright edge
    horizontal("Habaki", [(0.012, 0, 0, 0.019, 0.009), (0.034, 0, 0, 0.017, 0.008)], "brass", None, None, segments=18)
    verts = []
    blade_pts = [
        (0.030, 0.0, 0.017), (0.22, 0.001, 0.017), (0.45, 0.011, 0.016),
        (0.67, 0.024, 0.014), (0.81, 0.041, 0.011), (0.875, 0.062, 0.0015),
    ]
    for z, off, w in blade_pts:
        verts.extend([
            (off - w, 0.0, z),
            (off - w * 0.52, -0.0036, z),
            (off + w, -0.0042, z),
            (off + w, 0.0042, z),
            (off - w * 0.52, 0.0036, z),
        ])
    faces = [(0, 1, 2, 3, 4)]
    edge_idx = []
    for r in range(len(blade_pts) - 1):
        for i in range(5):
            j = (i + 1) % 5
            if i in (0, 4):
                edge_idx.append(len(faces))
            faces.append((r * 5 + i, r * 5 + j, (r + 1) * 5 + j, (r + 1) * 5 + i))
    last = (len(blade_pts) - 1) * 5
    faces.append((last, last + 1, last + 2, last + 3, last + 4))
    blade = mesh("Lâmina da katana", verts, faces, steel, smooth=False)
    blade.data.materials.append(material("steel-edge" if not is_mikhail else "steel"))
    for idx in edge_idx:
        blade.data.polygons[idx].material_index = 1


def scabbard(is_mikhail):
    wrap = "green" if is_mikhail else "leather"
    shape = [
        (0.023, 0, 0, 0.022, 0.013), (0.08, 0, 0, 0.022, 0.014), (0.30, 0.004, 0, 0.021, 0.013),
        (0.57, 0.017, 0, 0.019, 0.013), (0.78, 0.037, 0, 0.016, 0.012), (0.86, 0.059, 0, 0.012, 0.010),
        (0.892, 0.066, 0, 0.004, 0.004),
    ]
    horizontal("Bainha laqueada", shape, wrap, None, None, segments=28)
    for z, x, rx, ry in ((0.022, 0, 0.023, 0.014), (0.050, 0, 0.023, 0.014), (0.855, 0.056, 0.013, 0.011)):
        horizontal("Guarnição da bainha", [(z, x, 0, rx, ry), (z + 0.012, x + 0.0006, 0, rx, ry)], "brass", None, None, segments=24)
    for i in range(6):
        z = 0.076 + i * 0.011
        line(
            "Sageo da bainha",
            [(0.023 * cos(a), 0.015 * sin(a), z + 0.004 * sin(a)) for a in [2 * pi * j / 18 for j in range(19)]],
            0.0030, "coal-edge",
        )


# ==============================================================================
# ASSEMBLY, EXPORT & GENSHIN CEL-SHADED + INK OUTLINE PREVIEW RENDERER
# ==============================================================================
def combine(name, objects):
    bpy.ops.object.select_all(action="DESELECT")
    for obj in objects:
        obj.select_set(True)
    root = objects[0]
    bpy.context.view_layer.objects.active = root
    if len(objects) > 1:
        bpy.ops.object.join()
    root.name = root.data.name = name
    root.select_set(False)
    return root


def accessory(name, gen_fn, is_mikhail, rig=None):
    before = set(bpy.context.scene.objects)
    gen_fn(is_mikhail)
    item = combine(name, [o for o in bpy.context.scene.objects if o not in before])
    if rig:
        item.rotation_euler = (0.17, 2.84, -0.52)
        item.location = (0.168, 0.068, 0.968)
        bpy.context.view_layer.update()
        world = item.matrix_world.copy()
        item.parent = rig
        item.parent_type = "BONE"
        item.parent_bone = "WeaponSheath"
        item.matrix_world = world
    return item


def make_character(name):
    reset(name)
    cfg = PROFILES[name]
    width, depth = cfg["width"], cfg["depth"]
    rig, landmarks = rig_for(name, width)
    torso(name, width, depth, rig)
    for side, pts in landmarks.items():
        arm_and_hand(name, rig, side, pts)
        legs_and_boots(name, rig, side, pts)
    face(name, rig)
    hair(name, rig)
    combine(name + "_Body", [o for o in bpy.context.scene.objects if o.type == "MESH"])
    if name != "Thomas":
        accessory(name + "_Katana", sword, name == "Mikhail", rig)
        accessory(name + "_Scabbard", scabbard, name == "Mikhail", rig)


def export(path):
    res = bpy.ops.export_scene.fbx(
        filepath=str(path),
        object_types={"ARMATURE", "MESH"},
        axis_forward="-Z",
        axis_up="Y",
        apply_unit_scale=True,
        apply_scale_options="FBX_SCALE_UNITS",
        armature_nodetype="NULL",
        use_armature_deform_only=False,
        add_leaf_bones=False,
        bake_anim=False,
    )
    if "FINISHED" not in res or not path.is_file() or path.stat().st_size == 0:
        raise RuntimeError(f"Falha ao exportar {path}")
    print(f"Exportado: {path.name} ({path.stat().st_size // 1024} KB)", flush=True)


def setup_cel_preview_materials():
    """Convert scene materials to Genshin Impact / Demon Slayer 3-band Cel-Shaded + Rim Eevee shader
    and add inverted-hull ink outlines for preview rendering (run AFTER FBX export!)."""
    ink_mat = bpy.data.materials.new("VAT_Preview_InkOutline")
    ink_mat.use_nodes = True
    ink_mat.use_backface_culling = True
    n_ink = ink_mat.node_tree.nodes
    n_ink.clear()
    out_ink = n_ink.new("ShaderNodeOutputMaterial")
    emit_ink = n_ink.new("ShaderNodeEmission")
    emit_ink.inputs["Color"].default_value = (0.018, 0.012, 0.022, 1.0)
    emit_ink.inputs["Strength"].default_value = 1.0
    ink_mat.node_tree.links.new(emit_ink.outputs["Emission"], out_ink.inputs["Surface"])

    for mat in list(bpy.data.materials):
        if mat == ink_mat or not mat.use_nodes:
            continue
        nodes, links = mat.node_tree.nodes, mat.node_tree.links
        bsdf = nodes.get("Principled BSDF")
        out = nodes.get("Material Output")
        if bsdf is None or out is None:
            continue

        # Capture existing base color socket/value and normal socket
        base_links = list(bsdf.inputs["Base Color"].links)
        base_socket = base_links[0].from_socket if base_links else None
        base_val = tuple(bsdf.inputs["Base Color"].default_value)
        norm_links = list(bsdf.inputs["Normal"].links)
        norm_socket = norm_links[0].from_socket if norm_links else None

        is_eye_or_ink = any(k in mat.name for k in ("iris", "eye-white", "eye-light", "ink"))
        is_skin = any(k in mat.name for k in ("face", "skin"))

        if is_eye_or_ink:
            # Luminous crisp anime eyes & dark ink lines stay vivid and unmuddied
            emit = nodes.new("ShaderNodeEmission")
            emit.inputs["Strength"].default_value = 1.0
            if base_socket:
                links.new(base_socket, emit.inputs["Color"])
            else:
                emit.inputs["Color"].default_value = base_val
            links.new(emit.outputs["Emission"], out.inputs["Surface"])
            continue

        # 3-band Genshin cel-shading: Diffuse -> ShaderToRGB -> Crisp Ramp -> Multiply Albedo + Rim
        diff = nodes.new("ShaderNodeBsdfDiffuse")
        diff.inputs["Color"].default_value = (1.0, 1.0, 1.0, 1.0)
        if norm_socket:
            links.new(norm_socket, diff.inputs["Normal"])

        s2rgb = nodes.new("ShaderNodeShaderToRGB")
        links.new(diff.outputs["BSDF"], s2rgb.inputs["Shader"])

        ramp = nodes.new("ShaderNodeValToRGB")
        ramp.color_ramp.interpolation = "LINEAR"
        elts = ramp.color_ramp.elements
        if "face" in mat.name:
            # Clean Genshin Face-SDF-style lighting: luminous front face, soft warm shadow only at jaw/side!
            elts[0].position = 0.13
            elts[0].color = (0.82, 0.64, 0.60, 1.0)
            elts[1].position = 0.20
            elts[1].color = (1.0, 0.99, 0.98, 1.0)
        elif is_skin:
            # Warm peach-coral Genshin body skin shadow band
            elts[0].position = 0.22
            elts[0].color = (0.76, 0.56, 0.52, 1.0)
            elts[1].position = 0.29
            elts[1].color = (1.0, 0.99, 0.98, 1.0)
        else:
            # 3-band anime shading for hair & clothes
            elts[0].position = 0.20
            elts[0].color = (0.48, 0.44, 0.54, 1.0)
            e_mid = ramp.color_ramp.elements.new(0.25)
            e_mid.color = (0.78, 0.76, 0.82, 1.0)
            elts[1].position = 0.52
            elts[1].color = (0.80, 0.78, 0.84, 1.0)
            e_hi = ramp.color_ramp.elements.new(0.57)
            e_hi.color = (1.04, 1.02, 1.00, 1.0)
        links.new(s2rgb.outputs["Color"], ramp.inputs["Fac"])

        # Multiply albedo by cel-shade bands
        mul = nodes.new("ShaderNodeMixRGB")
        mul.blend_type = "MULTIPLY"
        mul.inputs[0].default_value = 1.0
        if base_socket:
            links.new(base_socket, mul.inputs[1])
        else:
            mul.inputs[1].default_value = base_val
        links.new(ramp.outputs["Color"], mul.inputs[2])

        # Subtle Fresnel anime rim light
        lw = nodes.new("ShaderNodeLayerWeight")
        lw.inputs["Blend"].default_value = 0.22
        rim_ramp = nodes.new("ShaderNodeValToRGB")
        rim_ramp.color_ramp.elements[0].position = 0.68
        rim_ramp.color_ramp.elements[0].color = (0, 0, 0, 1)
        rim_ramp.color_ramp.elements[1].position = 0.76
        rim_ramp.color_ramp.elements[1].color = (0.20, 0.22, 0.28, 1)
        links.new(lw.outputs["Facing"], rim_ramp.inputs["Fac"])

        add_rim = nodes.new("ShaderNodeMixRGB")
        add_rim.blend_type = "ADD"
        add_rim.inputs[0].default_value = 0.85 if not is_skin else 0.35
        links.new(mul.outputs[0], add_rim.inputs[1])
        links.new(rim_ramp.outputs["Color"], add_rim.inputs[2])

        emit = nodes.new("ShaderNodeEmission")
        emit.inputs["Strength"].default_value = 1.0
        links.new(add_rim.outputs[0], emit.inputs["Color"])
        links.new(emit.outputs["Emission"], out.inputs["Surface"])

    # Add crisp smoothed-normal vertex-weighted inverted-hull ink outline ONLY on faces with VAT_Outline > 0
    # (prevents zero-thickness flipped shells from covering eyes/irises/lashes!)
    for obj in list(bpy.context.scene.objects):
        if obj.type != "MESH":
            continue
        vg_idx = obj.vertex_groups["VAT_Outline"].index if "VAT_Outline" in obj.vertex_groups else -1
        bm = bmesh.new()
        bm.from_mesh(obj.data)
        bm.verts.ensure_lookup_table()
        bm.faces.ensure_lookup_table()
        deform = bm.verts.layers.deform.active
        # Compute per-vertex outline weight from VAT_Outline vertex group
        weights = {}
        for v in bm.verts:
            if deform is not None and vg_idx >= 0:
                weights[v.index] = v[deform].get(vg_idx, 0.0)
            else:
                weights[v.index] = 1.0
        # Remove faces where any vertex has zero outline weight (eyes, irises, lashes, brows, decals)
        drop_faces = [f for f in bm.faces if any(weights.get(v.index, 0.0) <= 0.01 for v in f.verts)]
        if drop_faces:
            bmesh.ops.delete(bm, geom=drop_faces, context="FACES")
        if len(bm.faces) == 0:
            bm.free()
            continue
        # Extrude along smoothed vertex normals scaled by vertex weight, then flip normals for backface cull
        bm.normal_update()
        for v in bm.verts:
            w = weights.get(v.index, 1.0)
            v.co += v.normal * (0.0022 * w)
        bmesh.ops.reverse_faces(bm, faces=list(bm.faces))
        out_data = bpy.data.meshes.new(obj.name + "_Outline")
        bm.to_mesh(out_data)
        bm.free()
        out_data.materials.append(ink_mat)
        for poly in out_data.polygons:
            poly.use_smooth = True
        out_obj = bpy.data.objects.new(obj.name + "_Outline", out_data)
        out_obj.matrix_world = obj.matrix_world.copy()
        bpy.context.collection.objects.link(out_obj)


def preview(path, detail=False, three_quarter=False):
    scene = bpy.context.scene
    scene.render.engine = "BLENDER_EEVEE"
    scene.eevee.taa_render_samples = 24
    scene.world = bpy.data.worlds.new("VAT Preview")
    scene.world.use_nodes = True
    scene.world.node_tree.nodes["Background"].inputs["Color"].default_value = (0.14, 0.16, 0.21, 1.0)
    scene.world.node_tree.nodes["Background"].inputs["Strength"].default_value = 0.45
    scene.view_settings.view_transform = "Standard"

    # Crisp directional anime key light + cool fill light
    lights = []
    for rot_deg, power, color in [
        ((42, 18, -32), 3.2, (1.0, 0.96, 0.92)),   # strong key sun for crisp cel-shadow bands
        ((25, -20, 145), 0.75, (0.72, 0.84, 1.0)),  # cool anime back-fill
    ]:
        lamp = bpy.data.lights.new("VAT Anime Sun", "SUN")
        lamp.energy, lamp.color = power, color
        obj = bpy.data.objects.new(lamp.name, lamp)
        scene.collection.objects.link(obj)
        obj.rotation_euler = tuple(d * pi / 180.0 for d in rot_deg)
        lights.append(obj)

    cam = bpy.data.objects.new("VAT Preview", bpy.data.cameras.new("VAT Preview"))
    scene.collection.objects.link(cam)
    scene.camera = cam
    cam.location = ((1.95 if three_quarter else 0.0), -3.8, 1.66 if detail else 1.05)
    focus = Vector((0.0, 0.0, 1.625 if detail else 0.94))
    cam.rotation_euler = (focus - cam.location).to_track_quat("-Z", "Y").to_euler()
    cam.data.type = "ORTHO"
    cam.data.ortho_scale = 0.44 if detail else 2.08
    scene.render.resolution_x = 768 if detail else 840
    scene.render.resolution_y = 768 if detail else 1160
    scene.render.resolution_percentage = 100
    scene.render.filepath = str(path)
    bpy.ops.render.render(write_still=True)

    for light in lights:
        bpy.data.objects.remove(light, do_unlink=True)
    bpy.data.objects.remove(cam, do_unlink=True)


def main():
    repo = Path(__file__).resolve().parents[2]
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--output", type=Path, default=repo / "Assets/_Project/Art/Models")
    parser.add_argument("--preview", type=Path)
    parser.add_argument("--characters-only", action="store_true")
    parser.add_argument("--only", nargs="*", choices=list(PROFILES.keys()))
    args = parser.parse_args(sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else [])
    args.output.mkdir(exist_ok=True, parents=True)
    if args.preview:
        args.preview.mkdir(exist_ok=True, parents=True)

    targets = args.only if args.only else list(PROFILES.keys())
    for name in targets:
        make_character(name)
        export(args.output / (name + ".fbx"))
        if args.preview:
            setup_cel_preview_materials()
            preview(args.preview / (name + "_Front.png"))
            preview(args.preview / (name + "_ThreeQuarter.png"), three_quarter=True)
            preview(args.preview / (name + "_Face.png"), detail=True, three_quarter=True)

    if args.characters_only or args.only:
        return
    for name in ("Shinkai", "Mikhail"):
        reset()
        accessory(name + "_Katana", sword, name == "Mikhail")
        scabbard_obj = accessory(name + "_Scabbard", scabbard, name == "Mikhail")
        scabbard_obj.location.x = 0.16
        export(args.output / ("Weapon_" + name + "Katana.fbx"))


if __name__ == "__main__":
    main()
