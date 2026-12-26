"""Build Mikhail, Shinkai, and Thomas on top of the CC0 VRoid Studio Base_Male.vrm in Blender 4.2+.

Features:
- Official CC0 VRoid Male base (54 standard Unity Humanoid bones + clean anime face topology)
- Socket_Weapon_R bone parented to J_Bip_R_Hand
- 2K UV-aligned cel-shaded textures (Face, Body, Iris, Brow, Hair, Cloth + ClothNormal)
- Curved tapered anime hair strands (6-point crescent ribbon cross-sections, zero cones/hedgehogs)
- Layered clean outfits matching each hero's 2D concept sheet with real skinning transferred from VRoid Body
- Exports Mikhail.fbx, Shinkai.fbx, Thomas.fbx (+ Mikhail.glb with embedded textures) to Assets/_Project/Art/Models/Trio/
- Optional studio multi-angle preview renders (Front, 3/4, Profile, Face Close-up) for visual QC and comparison board.

Usage:
  blender -b --python-exit-code 1 --python Tools/blender/build_trio_vroid_pro.py -- \
      --vroid /home/ubuntu/work_vroid/vroid/Base_Male.vrm \
      --textures Assets/_Project/Art/Textures/Characters \
      --out Assets/_Project/Art/Models/Trio \
      --renders /home/ubuntu/work_vroid/renders
"""
import argparse
import math
from pathlib import Path
import sys

import bmesh
import bpy
from mathutils import Euler, Matrix, Vector


def hex_rgba(code: str, alpha: float = 1.0):
    h = code.lstrip("#")
    vals = [int(h[i:i + 2], 16) / 255.0 for i in (0, 2, 4)]
    # sRGB to linear for Blender Principled BSDF
    lin = [v / 12.92 if v <= 0.04045 else ((v + 0.055) / 1.055) ** 2.4 for v in vals]
    return (*lin, alpha)


def catmull_rom(pts, segs_per_span=5):
    """Evaluate a smooth Catmull-Rom spline through 3D control points."""
    if len(pts) < 2:
        return list(pts)
    ext = [pts[0] + (pts[0] - pts[1])] + list(pts) + [pts[-1] + (pts[-1] - pts[-2])]
    out = []
    for i in range(1, len(ext) - 2):
        p0, p1, p2, p3 = ext[i - 1], ext[i], ext[i + 1], ext[i + 2]
        steps = segs_per_span if i < len(ext) - 3 else segs_per_span + 1
        for s in range(steps):
            t = s / segs_per_span
            t2 = t * t
            t3 = t2 * t
            v = 0.5 * (
                (2.0 * p1)
                + (-p0 + p2) * t
                + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t2
                + (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * t3
            )
            out.append(v)
    return out


def add_curved_hair_strand(bm, uv_layer, ctrl_pts, width, thickness, head_center, segs_per_span=5):
    """Add a curved, tapered 6-sided anime crescent/diamond hair lock to bmesh with clean lengthwise UVs."""
    curve = catmull_rom([Vector(p) for p in ctrl_pts], segs_per_span=segs_per_span)
    n = len(curve)
    if n < 3:
        return

    # 6-point anime diamond/crescent cross-section (u_pos, x_side, y_out)
    profile = [
        (0.00, -1.00, 0.00),
        (0.20, -0.45, 0.72),
        (0.50,  0.00, 1.00),
        (0.80,  0.45, 0.72),
        (1.00,  1.00, 0.00),
        (0.50,  0.00, -0.35),
    ]
    k = len(profile)

    rings = []
    prev_side = None
    for i, p in enumerate(curve):
        t = i / (n - 1)
        if i == 0:
            tang = (curve[1] - curve[0]).normalized()
        elif i == n - 1:
            tang = (curve[-1] - curve[-2]).normalized()
        else:
            tang = (curve[i + 1] - curve[i - 1]).normalized()

        out_dir = (p - head_center)
        out_dir = out_dir - tang * out_dir.dot(tang)
        if out_dir.length < 1e-5:
            out_dir = Vector((0.0, 1.0, 0.0))
            out_dir = out_dir - tang * out_dir.dot(tang)
        out_dir.normalize()

        side_dir = tang.cross(out_dir)
        if side_dir.length < 1e-5:
            side_dir = Vector((1.0, 0.0, 0.0))
        else:
            side_dir.normalize()

        if prev_side is not None and side_dir.dot(prev_side) < 0:
            side_dir = -side_dir
            out_dir = side_dir.cross(tang).normalized()
        prev_side = side_dir

        # Smooth anime taper: full near root/belly, razor-sharp point at tip
        if t < 0.22:
            w_scale = 0.78 + 0.22 * (t / 0.22)
        else:
            u_rem = (1.0 - t) / 0.78
            w_scale = max(0.02, u_rem ** 0.85)
        th_scale = max(0.02, (1.0 - t) ** 0.88)

        if i == n - 1:
            # Sharp single tip vertex
            v_tip = bm.verts.new(p)
            rings.append([v_tip])
        else:
            w = width * w_scale
            th = thickness * th_scale
            ring = []
            for _, px, py in profile:
                co = p + side_dir * (px * w) + out_dir * (py * th)
                ring.append(bm.verts.new(co))
            rings.append(ring)

    # Create quad strips along the strand
    for i in range(n - 2):
        v0 = i / (n - 1)
        v1 = (i + 1) / (n - 1)
        r0 = rings[i]
        r1 = rings[i + 1]
        for j in range(k):
            jn = (j + 1) % k
            try:
                f = bm.faces.new((r0[j], r0[jn], r1[jn], r1[j]))
                f.smooth = True
                u0 = profile[j][0]
                u1 = profile[jn][0]
                uvs = [(u0, v0), (u1, v0), (u1, v1), (u0, v1)]
                for loop, uv in zip(f.loops, uvs):
                    loop[uv_layer].uv = uv
            except ValueError:
                pass

    # Cap tip with clean triangles converging on v_tip
    r_last = rings[-2]
    v_tip = rings[-1][0]
    v_prev = (n - 2) / (n - 1)
    for j in range(k):
        jn = (j + 1) % k
        try:
            f = bm.faces.new((r_last[j], r_last[jn], v_tip))
            f.smooth = True
            u0 = profile[j][0]
            u1 = profile[jn][0]
            for loop, uv in zip(f.loops, [(u0, v_prev), (u1, v_prev), (0.5, 1.0)]):
                loop[uv_layer].uv = uv
        except ValueError:
            pass

    # Cap root cleanly
    try:
        f_root = bm.faces.new(list(reversed(rings[0])))
        f_root.smooth = True
    except ValueError:
        pass


def skull_pt(head_center, az_deg, el_deg, rx=0.094, ry=0.106, rz=0.114, scale=1.0):
    """Point on the VRoid head ellipsoid. az=0 is +Y (front), +90 is +X (right), 180 is -Y (back)."""
    az = math.radians(az_deg)
    el = math.radians(el_deg)
    ce = math.cos(el)
    return Vector((
        head_center.x + rx * scale * ce * math.sin(az),
        head_center.y + ry * scale * ce * math.cos(az),
        head_center.z + rz * scale * math.sin(el),
    ))


def make_shell_strand(head_center, az0, el0, az1, el1, lift_mid, lift_tip, drop_z=0.0, sway_x=0.0, r_scale=1.0):
    """Generate a 4-point smoothly arching anime hair strand from scalp root (az0,el0) toward (az1,el1)."""
    p0 = skull_pt(head_center, az0, el0, scale=0.92 * r_scale)
    p1 = skull_pt(head_center, az0 * 0.65 + az1 * 0.35, el0 * 0.65 + el1 * 0.35, scale=(1.08 + lift_mid * 0.6) * r_scale)
    p2 = skull_pt(head_center, az0 * 0.25 + az1 * 0.75, el0 * 0.25 + el1 * 0.75, scale=(1.12 + lift_mid) * r_scale)
    p2.z -= drop_z * 0.45
    p2.x += sway_x * 0.45
    p3 = skull_pt(head_center, az1, el1, scale=(1.14 + lift_tip) * r_scale)
    p3.z -= drop_z
    p3.x += sway_x
    return [p0, p1, p2, p3]


def build_hair_mesh(name, strands_spec, mat, head_center, armature_obj):
    """Build a complete anime hair mesh from a list of (ctrl_pts, width, thickness) tuples, weighted to J_Bip_C_Head."""
    bm = bmesh.new()
    uv_layer = bm.loops.layers.uv.new("UVMap")
    for pts, w, th in strands_spec:
        add_curved_hair_strand(bm, uv_layer, pts, w, th, head_center, segs_per_span=5)
    bmesh.ops.recalc_face_normals(bm, faces=list(bm.faces))

    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    me.materials.append(mat)
    me.update()

    obj = bpy.data.objects.new(name, me)
    bpy.context.collection.objects.link(obj)
    obj.parent = armature_obj
    vg = obj.vertex_groups.new(name="J_Bip_C_Head")
    vg.add(range(len(me.vertices)), 1.0, "REPLACE")
    mod = obj.modifiers.new("Armature", "ARMATURE")
    mod.object = armature_obj
    return obj


def build_mikhail_hair(head_c, mat_main, mat_deep, armature_obj):
    """Mikhail: charcoal wild spiky curved anime hair with heavy central forelock, full volume & short nape."""
    main_strands = []
    deep_strands = []

    # 0. Full-volume inner bang/crown layer covering hairline seamlessly
    for az in (-72, -56, -40, -24, -8, 8, 24, 40, 56, 72):
        p0 = skull_pt(head_c, az * 0.8, 74, scale=0.98)
        p1 = skull_pt(head_c, az * 0.92, 50, scale=1.18)
        p2 = skull_pt(head_c, az, 28, scale=1.19)
        p3 = skull_pt(head_c, az, 12, scale=1.13)
        main_strands.append(([p0, p1, p2, p3], 0.032, 0.013))

    # 1. Heavy signature central forelock falling between his wide violet eyes
    main_strands.append(([
        skull_pt(head_c, -4, 68, scale=0.98),
        Vector((head_c.x - 0.008, head_c.y + 0.126, head_c.z + 0.092)),
        Vector((head_c.x - 0.004, head_c.y + 0.136, head_c.z + 0.025)),
        Vector((head_c.x + 0.003, head_c.y + 0.122, head_c.z - 0.032)),
    ], 0.030, 0.013))
    main_strands.append(([
        skull_pt(head_c, -18, 64, scale=0.98),
        Vector((head_c.x - 0.028, head_c.y + 0.122, head_c.z + 0.080)),
        Vector((head_c.x - 0.024, head_c.y + 0.128, head_c.z + 0.024)),
        Vector((head_c.x - 0.018, head_c.y + 0.118, head_c.z - 0.012)),
    ], 0.024, 0.011))

    # 2. Framing forehead curtains + pre-ear locks
    for s in (-1, 1):
        main_strands.append(([
            skull_pt(head_c, s * 26, 62, scale=0.98),
            Vector((head_c.x + s * 0.056, head_c.y + 0.114, head_c.z + 0.078)),
            Vector((head_c.x + s * 0.078, head_c.y + 0.105, head_c.z + 0.028)),
            Vector((head_c.x + s * 0.074, head_c.y + 0.095, head_c.z - 0.018)),
        ], 0.028, 0.011))
        main_strands.append(([
            skull_pt(head_c, s * 48, 52, scale=0.98),
            Vector((head_c.x + s * 0.094, head_c.y + 0.084, head_c.z + 0.052)),
            Vector((head_c.x + s * 0.110, head_c.y + 0.068, head_c.z - 0.002)),
            Vector((head_c.x + s * 0.102, head_c.y + 0.052, head_c.z - 0.054)),
        ], 0.026, 0.011))
        main_strands.append(([
            skull_pt(head_c, s * 70, 32, scale=0.98),
            Vector((head_c.x + s * 0.108, head_c.y + 0.042, head_c.z + 0.018)),
            Vector((head_c.x + s * 0.110, head_c.y + 0.036, head_c.z - 0.034)),
            Vector((head_c.x + s * 0.096, head_c.y + 0.026, head_c.z - 0.076)),
        ], 0.020, 0.009))

    # 3. Iconic spiky silhouette ring around sides & crown (wider fuller anime silhouette like mikhail_sheet.png)
    silhouette_specs = [
        (-96, 16, -2, 0.18, 0.36, 0.018, 0.034),
        (-92, 34, 18, 0.22, 0.44, 0.004, 0.038),
        (-84, 50, 38, 0.22, 0.44, -0.008, 0.040),
        (-68, 62, 52, 0.20, 0.38, -0.014, 0.040),
        (-44, 70, 62, 0.18, 0.34, -0.016, 0.040),
        (-16, 74, 68, 0.16, 0.32, -0.018, 0.040),
        (16,  74, 68, 0.16, 0.32, -0.018, 0.040),
        (44,  70, 62, 0.18, 0.34, -0.016, 0.040),
        (68,  62, 52, 0.20, 0.38, -0.014, 0.040),
        (84,  50, 38, 0.22, 0.44, -0.008, 0.040),
        (92,  34, 18, 0.22, 0.44, 0.004, 0.038),
        (96,  16, -2, 0.18, 0.36, 0.018, 0.034),
    ]
    for az, el0, el1, lm, lt, dz, w in silhouette_specs:
        pts = make_shell_strand(head_c, az * 0.85, el0, az, el1, lm, lt, drop_z=dz)
        main_strands.append((pts, w, 0.014))

    # 4. Mid-crown & back layered spikes (dense cohesive 360 volume)
    for ring_el0, ring_el1, count, lift, w, dz in [
        (78, 48, 12, 0.24, 0.038, 0.00),
        (58, 22, 16, 0.28, 0.038, 0.02),
        (34, -4, 16, 0.28, 0.036, 0.04),
        (12, -24, 12, 0.22, 0.032, 0.05),
    ]:
        for i in range(count):
            az = -180.0 + (360.0 * i / count) + (ring_el0 * 0.37)
            if abs(((az + 180) % 360) - 180) < 42 and ring_el1 < 42:
                continue
            az_tip = az + (6.0 if i % 2 == 0 else -6.0)
            pts = make_shell_strand(head_c, az, ring_el0, az_tip, ring_el1, lift * 0.60, lift, drop_z=dz)
            main_strands.append((pts, w, 0.013))

    # 5. Short spiky dark nape locks
    for az in (-145, -160, -172, 180, 170, 158, 144):
        pts = make_shell_strand(head_c, az, -16, az, -42, 0.10, 0.20, drop_z=0.045)
        deep_strands.append((pts, 0.024, 0.010))

    return [
        build_hair_mesh("Hair_Mikhail_Main", main_strands, mat_main, head_c, armature_obj),
        build_hair_mesh("Hair_Mikhail_Nape", deep_strands, mat_deep, head_c, armature_obj),
    ]


def build_shinkai_hair(head_c, mat_main, mat_deep, armature_obj):
    """Shinkai: sharp blue-black spiky anime mop with dense jagged bangs over brows & cohesive spiky crown."""
    main_strands = []
    deep_strands = []

    # 0. Hairline-covering upper fringe volume
    for az in (-64, -46, -28, -10, 10, 28, 46, 64):
        p0 = skull_pt(head_c, az * 0.8, 74, scale=0.98)
        p1 = skull_pt(head_c, az * 0.92, 48, scale=1.19)
        p2 = skull_pt(head_c, az, 26, scale=1.20)
        p3 = skull_pt(head_c, az, 10, scale=1.14)
        main_strands.append(([p0, p1, p2, p3], 0.032, 0.013))

    # 1. Jagged sharp fringe across the forehead + central blade between golden eyes
    fringe = [
        (-54, 1.628, 0.026, -0.010),
        (-38, 1.644, 0.028, -0.006),
        (-22, 1.652, 0.028, -0.004),
        (-4,  1.610, 0.028,  0.004),
        (14,  1.644, 0.026,  0.004),
        (30,  1.650, 0.028,  0.006),
        (46,  1.634, 0.026,  0.008),
        (60,  1.626, 0.024,  0.010),
    ]
    for az, tip_z, w, sx in fringe:
        p0 = skull_pt(head_c, az * 0.72, 68, scale=0.98)
        p1 = skull_pt(head_c, az * 0.9, 42, scale=1.20)
        p2 = skull_pt(head_c, az, 18, scale=1.22)
        p2.x += sx * 0.5
        p3 = skull_pt(head_c, az, -2, scale=1.15)
        p3.z = tip_z
        p3.x += sx
        main_strands.append(([p0, p1, p2, p3], w, 0.011))

    # Side locks in front of ears
    for s in (-1, 1):
        main_strands.append(([
            skull_pt(head_c, s * 68, 32, scale=0.98),
            Vector((head_c.x + s * 0.108, head_c.y + 0.045, head_c.z + 0.018)),
            Vector((head_c.x + s * 0.110, head_c.y + 0.038, head_c.z - 0.032)),
            Vector((head_c.x + s * 0.096, head_c.y + 0.028, head_c.z - 0.074)),
        ], 0.020, 0.009))

    # 2. Cohesive spiky outer silhouette (shinkai_sheet.png)
    silhouette = [
        (-96, 18, -4, 0.18, 0.36, 0.016, 0.034),
        (-90, 36, 18, 0.22, 0.44, 0.004, 0.038),
        (-78, 54, 42, 0.22, 0.44, -0.010, 0.040),
        (-54, 66, 56, 0.20, 0.38, -0.018, 0.040),
        (-24, 74, 66, 0.18, 0.36, -0.022, 0.040),
        (12,  76, 68, 0.18, 0.36, -0.022, 0.040),
        (44,  68, 58, 0.20, 0.38, -0.018, 0.040),
        (72,  56, 44, 0.22, 0.42, -0.010, 0.038),
        (88,  38, 22, 0.22, 0.42, 0.002, 0.036),
        (95,  20,  0, 0.18, 0.36, 0.014, 0.034),
    ]
    for az, el0, el1, lm, lt, dz, w in silhouette:
        pts = make_shell_strand(head_c, az * 0.85, el0, az, el1, lm, lt, drop_z=dz)
        main_strands.append((pts, w, 0.014))

    # 3. Layered spiky 360 coverage
    for ring_el0, ring_el1, count, lift, w, dz in [
        (78, 50, 12, 0.24, 0.038, -0.01),
        (58, 24, 16, 0.30, 0.038, 0.01),
        (34, -2, 16, 0.30, 0.036, 0.03),
        (12, -22, 12, 0.24, 0.032, 0.045),
    ]:
        for i in range(count):
            az = -180.0 + (360.0 * i / count) + (ring_el0 * 0.41)
            if abs(((az + 180) % 360) - 180) < 48 and ring_el1 < 44:
                continue
            az_tip = az + (7.0 if i % 2 == 0 else -7.0)
            pts = make_shell_strand(head_c, az, ring_el0, az_tip, ring_el1, lift * 0.60, lift, drop_z=dz)
            main_strands.append((pts, w, 0.013))

    # 4. Short nape points in deep blue-black
    for az in (-142, -158, -172, 180, 168, 154, 140):
        pts = make_shell_strand(head_c, az, -14, az, -40, 0.12, 0.22, drop_z=0.042)
        deep_strands.append((pts, 0.024, 0.010))

    return [
        build_hair_mesh("Hair_Shinkai_Main", main_strands, mat_main, head_c, armature_obj),
        build_hair_mesh("Hair_Shinkai_Nape", deep_strands, mat_deep, head_c, armature_obj),
    ]


def build_thomas_hair(head_c, mat_main, mat_deep, mat_streak, armature_obj):
    """Thomas: fluffy wavy silver-white anime hair with curling crown tufts & signature black crescent streak."""
    main_strands = []
    deep_strands = []
    streak_strands = []

    # 0. Hairline-covering dense white upper fringe volume
    for az in (-66, -48, -30, -12, 12, 30, 48, 66):
        p0 = skull_pt(head_c, az * 0.8, 74, scale=0.98)
        p1 = skull_pt(head_c, az * 0.92, 48, scale=1.19)
        p2 = skull_pt(head_c, az, 26, scale=1.20)
        p3 = skull_pt(head_c, az, 10, scale=1.14)
        main_strands.append(([p0, p1, p2, p3], 0.034, 0.013))

    # 1. Layered wavy bangs across forehead
    bangs = [
        (-54, 1.636, 0.026, -0.012),
        (-38, 1.646, 0.028, -0.010),
        (-22, 1.650, 0.028, -0.006),
        (-8,  1.622, 0.026, -0.008),
        (10,  1.626, 0.026,  0.008),
        (26,  1.648, 0.028,  0.008),
        (42,  1.640, 0.028,  0.010),
        (56,  1.632, 0.026,  0.012),
    ]
    for az, tip_z, w, sx in bangs:
        p0 = skull_pt(head_c, az * 0.72, 68, scale=0.98)
        p1 = skull_pt(head_c, az * 0.9, 42, scale=1.20)
        p2 = skull_pt(head_c, az, 18, scale=1.22)
        p2.x += sx * 0.6
        p3 = skull_pt(head_c, az, -2, scale=1.15)
        p3.z = tip_z
        p3.x += sx
        main_strands.append(([p0, p1, p2, p3], w, 0.011))

    # Side framing locks
    for s in (-1, 1):
        main_strands.append(([
            skull_pt(head_c, s * 68, 32, scale=0.98),
            Vector((head_c.x + s * 0.108, head_c.y + 0.044, head_c.z + 0.018)),
            Vector((head_c.x + s * 0.110, head_c.y + 0.036, head_c.z - 0.030)),
            Vector((head_c.x + s * 0.096, head_c.y + 0.024, head_c.z - 0.072)),
        ], 0.020, 0.009))

    # 2. Fluffy wavy outward-curling silhouette locks (thomas_sheet.png)
    silhouette = [
        (-95, 16, -2, 0.18, 0.36, 0.014, 0.034, -0.012),
        (-90, 34, 20, 0.22, 0.44, -0.006, 0.038, -0.014),
        (-78, 52, 40, 0.22, 0.44, -0.014, 0.040, -0.012),
        (-54, 66, 56, 0.20, 0.38, -0.018, 0.040, -0.010),
        (-22, 74, 66, 0.18, 0.34, -0.020, 0.040, -0.008),
        (16,  74, 66, 0.18, 0.36, -0.022, 0.040,  0.008),
        (48,  66, 56, 0.20, 0.38, -0.018, 0.040,  0.010),
        (74,  52, 40, 0.22, 0.42, -0.012, 0.038,  0.012),
        (88,  34, 20, 0.22, 0.42, -0.004, 0.036,  0.014),
        (95,  18, -2, 0.18, 0.36, 0.014, 0.034,  0.012),
    ]
    for az, el0, el1, lm, lt, dz, w, sw in silhouette:
        pts = make_shell_strand(head_c, az * 0.85, el0, az, el1, lm, lt, drop_z=dz, sway_x=sw)
        main_strands.append((pts, w, 0.014))

    # 3. Signature curling crown tufts (kept clean & proportional inside frame)
    main_strands.append(([
        Vector((head_c.x - 0.004, head_c.y + 0.022, head_c.z + 0.102)),
        Vector((head_c.x - 0.018, head_c.y + 0.036, head_c.z + 0.148)),
        Vector((head_c.x - 0.052, head_c.y + 0.046, head_c.z + 0.158)),
        Vector((head_c.x - 0.068, head_c.y + 0.054, head_c.z + 0.132)),
    ], 0.024, 0.010))
    main_strands.append(([
        Vector((head_c.x + 0.008, head_c.y + 0.012, head_c.z + 0.104)),
        Vector((head_c.x - 0.004, head_c.y + 0.012, head_c.z + 0.156)),
        Vector((head_c.x + 0.026, head_c.y + 0.018, head_c.z + 0.170)),
        Vector((head_c.x + 0.058, head_c.y + 0.024, head_c.z + 0.144)),
    ], 0.026, 0.011))

    # 4. Full fluffy 360 coverage
    for ring_el0, ring_el1, count, lift, w, dz in [
        (78, 48, 12, 0.24, 0.038, -0.01),
        (56, 22, 16, 0.30, 0.038, 0.01),
        (32, -4, 16, 0.28, 0.036, 0.03),
        (10, -24, 12, 0.22, 0.032, 0.04),
    ]:
        for i in range(count):
            az = -180.0 + (360.0 * i / count) + (ring_el0 * 0.39)
            if abs(((az + 180) % 360) - 180) < 46 and ring_el1 < 44:
                continue
            az_tip = az + (10.0 if i % 2 == 0 else -10.0)
            pts = make_shell_strand(head_c, az, ring_el0, az_tip, ring_el1, lift * 0.60, lift, drop_z=dz)
            main_strands.append((pts, w, 0.013))

    # 5. Shaded lower nape
    for az in (-142, -158, -172, 180, 168, 154, 140):
        pts = make_shell_strand(head_c, az, -16, az, -42, 0.10, 0.20, drop_z=0.045)
        deep_strands.append((pts, 0.024, 0.010))

    # 6. SIGNATURE JET-BLACK CRESCENT STREAK (front-right forehead + top/back swirl from thomas_sheet.png!)
    streak_strands.append(([
        Vector((head_c.x - 0.004, head_c.y + 0.068, head_c.z + 0.128)),
        Vector((head_c.x - 0.034, head_c.y + 0.108, head_c.z + 0.108)),
        Vector((head_c.x - 0.036, head_c.y + 0.130, head_c.z + 0.068)),
        Vector((head_c.x - 0.002, head_c.y + 0.135, head_c.z + 0.042)),
    ], 0.016, 0.010))
    streak_strands.append(([
        Vector((head_c.x + 0.012, head_c.y - 0.045, head_c.z + 0.128)),
        Vector((head_c.x + 0.038, head_c.y - 0.100, head_c.z + 0.104)),
        Vector((head_c.x + 0.034, head_c.y - 0.128, head_c.z + 0.060)),
        Vector((head_c.x + 0.010, head_c.y - 0.134, head_c.z + 0.024)),
    ], 0.015, 0.010))

    return [
        build_hair_mesh("Hair_Thomas_Main", main_strands, mat_main, head_c, armature_obj),
        build_hair_mesh("Hair_Thomas_Nape", deep_strands, mat_deep, head_c, armature_obj),
        build_hair_mesh("Hair_Thomas_BlackStreak", streak_strands, mat_streak, head_c, armature_obj),
    ]


# ---------------------------------------------------------------------------
# Clean Layered Garment Builders
# ---------------------------------------------------------------------------

def make_loft_mesh(name, rings, mat, closed_u=True, solidify=0.006, uv_scale=(1.0, 1.0)):
    """Create a clean quad-lofted garment object from a list of rings (each ring = list of Vector)."""
    bm = bmesh.new()
    uv_layer = bm.loops.layers.uv.new("UVMap")
    v_rings = [[bm.verts.new(p) for p in ring] for ring in rings]
    nr = len(v_rings)
    np_ = len(v_rings[0])

    for i in range(nr - 1):
        v0 = (i / max(1, nr - 1)) * uv_scale[1]
        v1 = ((i + 1) / max(1, nr - 1)) * uv_scale[1]
        r0 = v_rings[i]
        r1 = v_rings[i + 1]
        seg_count = np_ if closed_u else (np_ - 1)
        for j in range(seg_count):
            jn = (j + 1) % np_
            u0 = (j / max(1, seg_count)) * uv_scale[0]
            u1 = ((j + 1) / max(1, seg_count)) * uv_scale[0]
            try:
                f = bm.faces.new((r0[j], r0[jn], r1[jn], r1[j]))
                f.smooth = True
                for loop, uv in zip(f.loops, [(u0, v0), (u1, v0), (u1, v1), (u0, v1)]):
                    loop[uv_layer].uv = uv
            except ValueError:
                pass

    bmesh.ops.recalc_face_normals(bm, faces=list(bm.faces))
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    me.materials.append(mat)
    me.update()

    obj = bpy.data.objects.new(name, me)
    bpy.context.collection.objects.link(obj)

    if solidify and solidify > 0:
        mod = obj.modifiers.new("Solidify", "SOLIDIFY")
        mod.thickness = solidify
        mod.offset = 0.0
        mod.use_rim = True
        bpy.context.view_layer.objects.active = obj
        bpy.ops.object.modifier_apply(modifier=mod.name)

    return obj


def ellipse_ring(cx, cy, z, rx, ry, segs=32, open_front_rad=0.0, back_slit_rad=0.0, sag_fn=None):
    """Generate a ring of points around (cx, cy, z). Angle 0 = +Y (front), pi = -Y (back)."""
    pts = []
    if open_front_rad > 0.0:
        # Start from front-right (+open_front_rad) around back to front-left (2*pi - open_front_rad)
        a0 = open_front_rad
        a1 = 2.0 * math.pi - open_front_rad
        for i in range(segs):
            t = i / (segs - 1)
            a = a0 + (a1 - a0) * t
            x = cx + rx * math.sin(a)
            y = cy + ry * math.cos(a)
            dz = sag_fn(a) if sag_fn else 0.0
            pts.append(Vector((x, y, z + dz)))
    else:
        for i in range(segs):
            a = 2.0 * math.pi * i / segs
            x = cx + rx * math.sin(a)
            y = cy + ry * math.cos(a)
            dz = sag_fn(a) if sag_fn else 0.0
            pts.append(Vector((x, y, z + dz)))
    return pts


def arm_sleeve_rings(side, x_specs, segs=22):
    """Generate rings along the T-pose arm (+X or -X).
    x_specs: list of (abs_x, cy, cz, ry, rz_up, rz_down).
    """
    rings = []
    for ax, cy, cz, ry, rzu, rzd in x_specs:
        ring = []
        for i in range(segs):
            a = 2.0 * math.pi * i / segs
            ca, sa = math.cos(a), math.sin(a)
            y = cy + ry * ca
            rz = rzu if sa >= 0 else rzd
            z = cz + rz * sa
            ring.append(Vector((side * ax, y, z)))
        if side < 0:
            ring.reverse()
        rings.append(ring)
    return rings


def bind_garment_to_rig(obj, body_source, armature_obj, fixed_bone=None):
    """Transfer real 54-bone skinning weights from VRoid Body to garment and attach Armature modifier."""
    obj.parent = armature_obj
    if fixed_bone:
        vg = obj.vertex_groups.new(name=fixed_bone)
        vg.add(range(len(obj.data.vertices)), 1.0, "REPLACE")
    else:
        # Transfer vertex groups from original VRoid Body mesh
        dt = obj.modifiers.new("TransferWeights", "DATA_TRANSFER")
        dt.object = body_source
        dt.use_vert_data = True
        dt.data_types_verts = {"VGROUP_WEIGHTS"}
        dt.vert_mapping = "POLYINTERP_NEAREST"
        bpy.context.view_layer.objects.active = obj
        bpy.ops.object.datalayout_transfer(modifier=dt.name)
        bpy.ops.object.modifier_apply(modifier=dt.name)

    arm_mod = obj.modifiers.new("Armature", "ARMATURE")
    arm_mod.object = armature_obj


def make_box_mesh(name, center, size, mat, rot_euler=(0, 0, 0)):
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    mat_t = Matrix.Translation(Vector(center)) @ Euler(rot_euler, "XYZ").to_matrix().to_4x4() @ Matrix.Diagonal((*size, 1.0))
    bmesh.ops.transform(bm, matrix=mat_t, verts=bm.verts)
    bmesh.ops.recalc_face_normals(bm, faces=list(bm.faces))
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    me.materials.append(mat)
    me.update()
    obj = bpy.data.objects.new(name, me)
    bpy.context.collection.objects.link(obj)
    return obj


def build_boot_pair(name_prefix, mat_boot, mat_sole, mat_cuff, top_z, body_source, armature_obj, has_white_cuff=False):
    """Build clean anime boots over both VRoid feet & lower legs."""
    objs = []
    for side, tag in ((-1, "L"), (1, "R")):
        # Boot shaft from ankle (z=0.09) to top_z
        shaft_specs = [
            (0.085, 0.052, -0.012, 0.052, 0.068),
            (0.145, 0.054, -0.026, 0.048, 0.058),
            (0.220, 0.058, -0.034, 0.050, 0.058),
            (top_z, 0.064, -0.038, 0.056, 0.064),
        ]
        rings = [ellipse_ring(side * cx, cy, z, rx, ry, segs=24) for z, cx, cy, rx, ry in shaft_specs]
        shaft = make_loft_mesh(f"{name_prefix}_Shaft_{tag}", rings, mat_boot, closed_u=True, solidify=0.005)
        bind_garment_to_rig(shaft, body_source, armature_obj)
        objs.append(shaft)

        # Boot foot shell (covers VRoid foot X=[0.008..0.098], Y=[-0.085..0.178], Z=[0.018..0.105])
        foot_specs = [
            (0.018, 0.054,  0.042, 0.052, 0.138),
            (0.045, 0.054,  0.045, 0.054, 0.140),
            (0.075, 0.053,  0.030, 0.050, 0.122),
            (0.100, 0.052, -0.004, 0.048, 0.080),
        ]
        f_rings = [ellipse_ring(side * cx, cy, z, rx, ry, segs=24) for z, cx, cy, rx, ry in foot_specs]
        foot = make_loft_mesh(f"{name_prefix}_Foot_{tag}", f_rings, mat_boot, closed_u=True, solidify=0.004)
        bind_garment_to_rig(foot, body_source, armature_obj)
        objs.append(foot)

        # Thick rubber sole (z=0.000..0.024)
        sole_specs = [
            (0.000, 0.054, 0.044, 0.055, 0.144),
            (0.024, 0.054, 0.044, 0.055, 0.144),
        ]
        s_rings = [ellipse_ring(side * cx, cy, z, rx, ry, segs=24) for z, cx, cy, rx, ry in sole_specs]
        sole = make_loft_mesh(f"{name_prefix}_Sole_{tag}", s_rings, mat_sole, closed_u=True, solidify=0.003)
        bind_garment_to_rig(sole, body_source, armature_obj)
        objs.append(sole)

        if has_white_cuff and mat_cuff is not None:
            c_rings = [
                ellipse_ring(side * 0.064, -0.038, top_z - 0.016, 0.059, 0.067, segs=24),
                ellipse_ring(side * 0.064, -0.038, top_z + 0.003, 0.060, 0.068, segs=24),
            ]
            cuff = make_loft_mesh(f"{name_prefix}_Cuff_{tag}", c_rings, mat_cuff, closed_u=True, solidify=0.004)
            bind_garment_to_rig(cuff, body_source, armature_obj)
            objs.append(cuff)

    return objs


def build_mikhail_outfit(mats, body_source, armature_obj):
    """Mikhail: white open haori + dark green open-chest vest + white belt + baggy dark green hakama + white shin wraps + sandals."""
    objs = []

    # 1. Inner dark forest-green uniform vest (open down front to show scarred chest & abs!)
    vest_specs = [
        # (z, cy, rx, ry, open_front_rad)
        (0.955, 0.018, 0.154, 0.112, 0.18),
        (1.060, 0.022, 0.142, 0.116, 0.34),
        (1.180, 0.026, 0.132, 0.122, 0.44),
        (1.300, 0.020, 0.150, 0.120, 0.42),
        (1.410, 0.012, 0.172, 0.100, 0.34),
        (1.455, 0.008, 0.088, 0.072, 0.28),
    ]
    v_rings = [ellipse_ring(0.0, cy, z, rx, ry, segs=30, open_front_rad=op) for z, cy, rx, ry, op in vest_specs]
    vest = make_loft_mesh("Outfit_Mikhail_Vest", v_rings, mats["green"], closed_u=False, solidify=0.007)
    bind_garment_to_rig(vest, body_source, armature_obj)
    objs.append(vest)

    # High standing collar (dark green + white top trim)
    c_rings = [
        ellipse_ring(0.0, 0.006, 1.448, 0.068, 0.064, segs=26, open_front_rad=0.22),
        ellipse_ring(0.0, 0.006, 1.515, 0.066, 0.062, segs=26, open_front_rad=0.24),
    ]
    collar = make_loft_mesh("Outfit_Mikhail_Collar", c_rings, mats["green"], closed_u=False, solidify=0.006)
    bind_garment_to_rig(collar, body_source, armature_obj)
    objs.append(collar)

    ctrim_rings = [
        ellipse_ring(0.0, 0.006, 1.508, 0.069, 0.065, segs=26, open_front_rad=0.24),
        ellipse_ring(0.0, 0.006, 1.522, 0.069, 0.065, segs=26, open_front_rad=0.24),
    ]
    ctrim = make_loft_mesh("Outfit_Mikhail_CollarTrim", ctrim_rings, mats["ivory"], closed_u=False, solidify=0.004)
    bind_garment_to_rig(ctrim, body_source, armature_obj)
    objs.append(ctrim)

    # Small white pocket bar on left chest + gold waist button
    pocket = make_box_mesh("Outfit_Mikhail_Pocket", (-0.088, 0.122, 1.320), (0.032, 0.008, 0.011), mats["ivory"])
    bind_garment_to_rig(pocket, body_source, armature_obj)
    objs.append(pocket)

    btn = make_box_mesh("Outfit_Mikhail_Button", (0.0, 0.130, 1.035), (0.014, 0.008, 0.014), mats["brass"])
    bind_garment_to_rig(btn, body_source, armature_obj)
    objs.append(btn)

    # 2. Open White/Cream Haori layered over the vest!
    haori_specs = [
        (0.985, 0.014, 0.180, 0.134, 0.62),
        (1.120, 0.018, 0.168, 0.138, 0.60),
        (1.260, 0.016, 0.176, 0.138, 0.56),
        (1.385, 0.010, 0.194, 0.122, 0.50),
        (1.458, 0.006, 0.105, 0.086, 0.42),
    ]
    h_rings = [ellipse_ring(0.0, cy, z, rx, ry, segs=32, open_front_rad=op) for z, cy, rx, ry, op in haori_specs]
    haori = make_loft_mesh("Outfit_Mikhail_Haori", h_rings, mats["ivory"], closed_u=False, solidify=0.008)
    bind_garment_to_rig(haori, body_source, armature_obj)
    objs.append(haori)

    # Wide flared 3/4 Haori sleeves (starting cleanly inside shoulders at |X|=0.115 to eliminate any seam gap)
    for side, tag in ((-1, "L"), (1, "R")):
        sl_rings = arm_sleeve_rings(side, [
            (0.115, 0.010, 1.398, 0.088, 0.078, 0.095),
            (0.180, 0.010, 1.395, 0.086, 0.074, 0.112),
            (0.280, 0.012, 1.390, 0.090, 0.070, 0.134),
            (0.375, 0.014, 1.386, 0.096, 0.068, 0.150),
            (0.458, 0.016, 1.384, 0.102, 0.070, 0.162),
        ], segs=24)
        sl = make_loft_mesh(f"Outfit_Mikhail_HaoriSleeve_{tag}", sl_rings, mats["ivory"], closed_u=True, solidify=0.007)
        bind_garment_to_rig(sl, body_source, armature_obj)
        objs.append(sl)

    # Subtle pale-grey mountain emblem on back of Haori (matching mikhail_sheet.png back view)
    bm_em = bmesh.new()
    v1 = bm_em.verts.new(Vector((0.0, -0.130, 1.295)))
    v2 = bm_em.verts.new(Vector((-0.092, -0.128, 1.135)))
    v3 = bm_em.verts.new(Vector((0.0, -0.132, 1.095)))
    v4 = bm_em.verts.new(Vector((0.092, -0.128, 1.135)))
    bm_em.faces.new((v1, v4, v3, v2))
    bmesh.ops.recalc_face_normals(bm_em, faces=list(bm_em.faces))
    me_em = bpy.data.meshes.new("Outfit_Mikhail_BackEmblem")
    bm_em.to_mesh(me_em)
    bm_em.free()
    me_em.materials.append(mats["ivory_shadow"])
    em_obj = bpy.data.objects.new("Outfit_Mikhail_BackEmblem", me_em)
    bpy.context.collection.objects.link(em_obj)
    bind_garment_to_rig(em_obj, body_source, armature_obj)
    objs.append(em_obj)

    # 3. White Waist Belt + Silver Buckle
    b_rings = [
        ellipse_ring(0.0, 0.015, 0.945, 0.162, 0.118, segs=32),
        ellipse_ring(0.0, 0.015, 1.005, 0.162, 0.118, segs=32),
    ]
    belt = make_loft_mesh("Outfit_Mikhail_Belt", b_rings, mats["wrap"], closed_u=True, solidify=0.009)
    bind_garment_to_rig(belt, body_source, armature_obj)
    objs.append(belt)

    buckle = make_box_mesh("Outfit_Mikhail_Buckle", (0.0, 0.138, 0.975), (0.056, 0.016, 0.052), mats["silver"])
    bind_garment_to_rig(buckle, body_source, armature_obj)
    objs.append(buckle)

    # 4. Baggy Dark Forest-Green Hakama (smooth pelvis + voluminous blousing legs)
    pelv_rings = [
        ellipse_ring(0.0, 0.008, 0.870, 0.150, 0.104, segs=32),
        ellipse_ring(0.0, 0.014, 0.965, 0.160, 0.116, segs=32),
    ]
    pelv = make_loft_mesh("Outfit_Mikhail_HakamaWaist", pelv_rings, mats["green"], closed_u=True, solidify=0.006)
    bind_garment_to_rig(pelv, body_source, armature_obj)
    objs.append(pelv)

    for side, tag in ((-1, "L"), (1, "R")):
        leg_specs = [
            (0.415, 0.068, -0.036, 0.060, 0.066),  # Gathered tight into shin wraps
            (0.485, 0.088, -0.024, 0.118, 0.124),  # Blousing wide above calf!
            (0.620, 0.092, -0.004, 0.124, 0.128),  # Full hakama volume
            (0.780, 0.086,  0.006, 0.106, 0.112),
            (0.950, 0.078,  0.010, 0.092, 0.104),
        ]
        l_rings = [ellipse_ring(side * cx, cy, z, rx, ry, segs=26) for z, cx, cy, rx, ry in leg_specs]
        leg = make_loft_mesh(f"Outfit_Mikhail_HakamaLeg_{tag}", l_rings, mats["green"], closed_u=True, solidify=0.006)
        bind_garment_to_rig(leg, body_source, armature_obj)
        objs.append(leg)

        # 5. White Shin Wraps (Kyahan) with layered bandage bands
        wrap_specs = [
            (0.100, 0.052, -0.018, 0.045, 0.058),
            (0.195, 0.056, -0.032, 0.046, 0.054),
            (0.310, 0.062, -0.040, 0.056, 0.064),
            (0.435, 0.068, -0.035, 0.060, 0.066),
        ]
        w_rings = [ellipse_ring(side * cx, cy, z, rx, ry, segs=24) for z, cx, cy, rx, ry in wrap_specs]
        wrap = make_loft_mesh(f"Outfit_Mikhail_ShinWrap_{tag}", w_rings, mats["wrap"], closed_u=True, solidify=0.005)
        bind_garment_to_rig(wrap, body_source, armature_obj)
        objs.append(wrap)

        # Wrap seam bands
        for bz in (0.155, 0.225, 0.295, 0.365):
            k = (bz - 0.100) / 0.335
            cx = 0.052 + 0.016 * k
            cy = -0.020 - 0.018 * math.sin(math.pi * k)
            rx = 0.048 + 0.014 * k
            ry = 0.058 + 0.010 * k
            br = [
                ellipse_ring(side * cx, cy, bz - 0.007, rx, ry, segs=24),
                ellipse_ring(side * cx, cy, bz + 0.007, rx, ry, segs=24),
            ]
            band = make_loft_mesh(f"Outfit_Mikhail_WrapBand_{tag}_{int(bz*100)}", br, mats["wrap_shadow"], closed_u=True, solidify=0.003)
            bind_garment_to_rig(band, body_source, armature_obj)
            objs.append(band)

        # 6. Dark Green Tabi Socks + Zori Sandals
        tabi_specs = [
            (0.016, 0.054, 0.042, 0.048, 0.132),
            (0.046, 0.054, 0.044, 0.050, 0.134),
            (0.088, 0.052, 0.002, 0.044, 0.072),
        ]
        t_rings = [ellipse_ring(side * cx, cy, z, rx, ry, segs=22) for z, cx, cy, rx, ry in tabi_specs]
        tabi = make_loft_mesh(f"Outfit_Mikhail_Tabi_{tag}", t_rings, mats["green"], closed_u=True, solidify=0.003)
        bind_garment_to_rig(tabi, body_source, armature_obj)
        objs.append(tabi)

        sole_rings = [
            ellipse_ring(side * 0.054, 0.044, 0.000, 0.054, 0.142, segs=22),
            ellipse_ring(side * 0.054, 0.044, 0.018, 0.054, 0.142, segs=22),
        ]
        sole = make_loft_mesh(f"Outfit_Mikhail_SandalSole_{tag}", sole_rings, mats["sole"], closed_u=True, solidify=0.003)
        bind_garment_to_rig(sole, body_source, armature_obj)
        objs.append(sole)

    return objs


def build_shinkai_outfit(mats, body_source, armature_obj):
    """Shinkai: crisp white unbuttoned shirt + long dark storm-collar trench coat + leather belt + slim dark trousers + combat boots."""
    objs = []

    # 1. White dress shirt (crisp unbuttoned V-neck collar at top, tucked into trousers)
    shirt_specs = [
        (0.955, 0.018, 0.148, 0.106, 0.00),
        (1.090, 0.024, 0.134, 0.114, 0.00),
        (1.220, 0.026, 0.128, 0.118, 0.00),
        (1.335, 0.018, 0.146, 0.114, 0.14),
        (1.425, 0.010, 0.162, 0.094, 0.34),
        (1.460, 0.006, 0.074, 0.066, 0.44),
    ]
    sh_rings = [ellipse_ring(0.0, cy, z, rx, ry, segs=30, open_front_rad=op) for z, cy, rx, ry, op in shirt_specs]
    shirt = make_loft_mesh("Outfit_Shinkai_Shirt", sh_rings, mats["shirt"], closed_u=False, solidify=0.005)
    bind_garment_to_rig(shirt, body_source, armature_obj)
    objs.append(shirt)

    # Shirt collar wings (open V-neck)
    sc_rings = [
        ellipse_ring(0.0, 0.006, 1.448, 0.066, 0.062, segs=24, open_front_rad=0.45),
        ellipse_ring(0.0, 0.006, 1.498, 0.072, 0.068, segs=24, open_front_rad=0.52),
    ]
    sc = make_loft_mesh("Outfit_Shinkai_ShirtCollar", sc_rings, mats["shirt"], closed_u=False, solidify=0.004)
    bind_garment_to_rig(sc, body_source, armature_obj)
    objs.append(sc)

    # Peeking white cuffs at wrists
    for side, tag in ((-1, "L"), (1, "R")):
        cf_rings = arm_sleeve_rings(side, [
            (0.555, 0.022, 1.394, 0.042, 0.036, 0.036),
            (0.596, 0.024, 1.394, 0.038, 0.032, 0.032),
        ], segs=20)
        cf = make_loft_mesh(f"Outfit_Shinkai_ShirtCuff_{tag}", cf_rings, mats["shirt"], closed_u=True, solidify=0.003)
        bind_garment_to_rig(cf, body_source, armature_obj)
        objs.append(cf)

    # 2. Long Dark Charcoal Storm-Collar Trench Coat (open front, flared mid-thigh skirts)
    coat_specs = [
        (0.590, 0.004, 0.228, 0.168, 0.72),  # Flared mid-thigh hem
        (0.760, 0.010, 0.205, 0.150, 0.64),
        (0.940, 0.016, 0.174, 0.132, 0.56),  # Waist
        (1.120, 0.020, 0.160, 0.136, 0.52),
        (1.290, 0.018, 0.172, 0.134, 0.48),
        (1.410, 0.010, 0.190, 0.118, 0.44),
        (1.460, 0.006, 0.095, 0.082, 0.38),
    ]
    ct_rings = [ellipse_ring(0.0, cy, z, rx, ry, segs=36, open_front_rad=op) for z, cy, rx, ry, op in coat_specs]
    coat = make_loft_mesh("Outfit_Shinkai_Coat", ct_rings, mats["coal"], closed_u=False, solidify=0.008)
    bind_garment_to_rig(coat, body_source, armature_obj)
    objs.append(coat)

    # Popped upturned storm collar (iconic shinkai_sheet.png silhouette!)
    st_rings = [
        ellipse_ring(0.0, 0.004, 1.448, 0.082, 0.076, segs=28, open_front_rad=0.42),
        ellipse_ring(0.0, 0.000, 1.505, 0.096, 0.090, segs=28, open_front_rad=0.46),
        ellipse_ring(0.0, -0.004, 1.552, 0.112, 0.104, segs=28, open_front_rad=0.50),
    ]
    storm_collar = make_loft_mesh("Outfit_Shinkai_StormCollar", st_rings, mats["coal"], closed_u=False, solidify=0.007)
    bind_garment_to_rig(storm_collar, body_source, armature_obj)
    objs.append(storm_collar)

    # Long fitted coat sleeves (starting cleanly inside shoulder at |X|=0.115)
    for side, tag in ((-1, "L"), (1, "R")):
        sl_rings = arm_sleeve_rings(side, [
            (0.115, 0.010, 1.398, 0.078, 0.072, 0.072),
            (0.180, 0.010, 1.396, 0.072, 0.064, 0.066),
            (0.275, 0.012, 1.394, 0.064, 0.056, 0.058),
            (0.390, 0.014, 1.392, 0.058, 0.050, 0.052),
            (0.510, 0.018, 1.392, 0.052, 0.046, 0.046),
            (0.578, 0.022, 1.394, 0.048, 0.042, 0.042),
        ], segs=22)
        sl = make_loft_mesh(f"Outfit_Shinkai_Sleeve_{tag}", sl_rings, mats["coal"], closed_u=True, solidify=0.006)
        bind_garment_to_rig(sl, body_source, armature_obj)
        objs.append(sl)

    # 3. Dark Brown Leather Belt + Buckle
    bl_rings = [
        ellipse_ring(0.0, 0.016, 0.955, 0.156, 0.114, segs=32),
        ellipse_ring(0.0, 0.016, 1.005, 0.156, 0.114, segs=32),
    ]
    belt = make_loft_mesh("Outfit_Shinkai_Belt", bl_rings, mats["leather_brown"], closed_u=True, solidify=0.007)
    bind_garment_to_rig(belt, body_source, armature_obj)
    objs.append(belt)

    buckle = make_box_mesh("Outfit_Shinkai_Buckle", (0.0, 0.132, 0.980), (0.048, 0.014, 0.044), mats["brass"])
    bind_garment_to_rig(buckle, body_source, armature_obj)
    objs.append(buckle)

    # 4. Slim Dark Charcoal Trousers
    pelv_rings = [
        ellipse_ring(0.0, 0.008, 0.875, 0.146, 0.100, segs=30),
        ellipse_ring(0.0, 0.014, 0.975, 0.154, 0.112, segs=30),
    ]
    pelv = make_loft_mesh("Outfit_Shinkai_TrouserWaist", pelv_rings, mats["coal_dark"], closed_u=True, solidify=0.005)
    bind_garment_to_rig(pelv, body_source, armature_obj)
    objs.append(pelv)

    for side, tag in ((-1, "L"), (1, "R")):
        leg_specs = [
            (0.240, 0.058, -0.034, 0.046, 0.054),
            (0.420, 0.068, -0.036, 0.060, 0.068),
            (0.600, 0.072, -0.008, 0.066, 0.074),
            (0.780, 0.078,  0.006, 0.078, 0.086),
            (0.955, 0.076,  0.008, 0.082, 0.096),
        ]
        l_rings = [ellipse_ring(side * cx, cy, z, rx, ry, segs=24) for z, cx, cy, rx, ry in leg_specs]
        leg = make_loft_mesh(f"Outfit_Shinkai_TrouserLeg_{tag}", l_rings, mats["coal_dark"], closed_u=True, solidify=0.005)
        bind_garment_to_rig(leg, body_source, armature_obj)
        objs.append(leg)

    # 5. Laced Dark Charcoal Combat Boots
    objs.extend(build_boot_pair("Outfit_Shinkai_Boot", mats["leather"], mats["sole"], None, 0.275, body_source, armature_obj, has_white_cuff=False))

    return objs


def build_thomas_outfit(mats, body_source, armature_obj):
    """Thomas: tailored dark navy-slate dress uniform jacket with silver-white piping, chest emblem, red pendant, oval-buckle belt, trousers & tall piped boots."""
    objs = []

    # 1. Tailored Dark Navy-Slate Dress Uniform Jacket (closed front, flared lower tunic skirt)
    jacket_specs = [
        (0.755, 0.010, 0.194, 0.142),  # Lower tunic hem
        (0.870, 0.014, 0.172, 0.128),
        (0.985, 0.016, 0.156, 0.118),  # Fitted waist
        (1.130, 0.022, 0.146, 0.124),
        (1.275, 0.020, 0.162, 0.126),  # Athletic chest
        (1.405, 0.012, 0.184, 0.112),  # Structured shoulders
        (1.460, 0.008, 0.084, 0.074),
    ]
    j_rings = [ellipse_ring(0.0, cy, z, rx, ry, segs=36) for z, cy, rx, ry in jacket_specs]
    jacket = make_loft_mesh("Outfit_Thomas_Jacket", j_rings, mats["navy"], closed_u=True, solidify=0.007)
    bind_garment_to_rig(jacket, body_source, armature_obj)
    objs.append(jacket)

    # High standing military collar + crisp silver-white top piping
    col_rings = [
        ellipse_ring(0.0, 0.006, 1.448, 0.068, 0.064, segs=28),
        ellipse_ring(0.0, 0.006, 1.522, 0.065, 0.061, segs=28),
    ]
    collar = make_loft_mesh("Outfit_Thomas_Collar", col_rings, mats["navy"], closed_u=True, solidify=0.006)
    bind_garment_to_rig(collar, body_source, armature_obj)
    objs.append(collar)

    # White collar piping (top + base)
    for cz in (1.516, 1.454):
        pr = [
            ellipse_ring(0.0, 0.006, cz - 0.005, 0.070, 0.066, segs=28),
            ellipse_ring(0.0, 0.006, cz + 0.005, 0.070, 0.066, segs=28),
        ]
        p_obj = make_loft_mesh(f"Outfit_Thomas_CollarPipe_{int(cz*1000)}", pr, mats["piping"], closed_u=True, solidify=0.003)
        bind_garment_to_rig(p_obj, body_source, armature_obj)
        objs.append(p_obj)

    # Bottom jacket hem white piping
    hem_rings = [
        ellipse_ring(0.0, 0.010, 0.752, 0.198, 0.146, segs=36),
        ellipse_ring(0.0, 0.010, 0.766, 0.198, 0.146, segs=36),
    ]
    hem = make_loft_mesh("Outfit_Thomas_HemPipe", hem_rings, mats["piping"], closed_u=True, solidify=0.004)
    bind_garment_to_rig(hem, body_source, armature_obj)
    objs.append(hem)

    # Vertical silver-white front & back princess seam piping lines (matching thomas_sheet.png!)
    for side in (-1, 1):
        # Front seam line
        f_pipe = make_box_mesh(
            f"Outfit_Thomas_FrontPipe_{'L' if side < 0 else 'R'}",
            (side * 0.088, 0.128, 1.120),
            (0.009, 0.010, 0.650),
            mats["piping"],
        )
        bind_garment_to_rig(f_pipe, body_source, armature_obj)
        objs.append(f_pipe)
        # Back seam line
        b_pipe = make_box_mesh(
            f"Outfit_Thomas_BackPipe_{'L' if side < 0 else 'R'}",
            (side * 0.084, -0.106, 1.100),
            (0.009, 0.010, 0.620),
            mats["piping"],
        )
        bind_garment_to_rig(b_pipe, body_source, armature_obj)
        objs.append(b_pipe)

    # Center chest geometric diamond-cross silver-white emblem (matching thomas_sheet.png!)
    emblem_parts = [
        ("Vert", (0.0, 0.148, 1.245), (0.012, 0.008, 0.210), (0, 0, 0)),
        ("Horiz", (0.0, 0.148, 1.250), (0.095, 0.008, 0.012), (0, 0, 0)),
        ("Diag1", (-0.024, 0.148, 1.280), (0.010, 0.008, 0.085), (0, 0.58, 0)),
        ("Diag2", (0.024, 0.148, 1.280), (0.010, 0.008, 0.085), (0, -0.58, 0)),
        ("Diag3", (-0.024, 0.148, 1.215), (0.010, 0.008, 0.085), (0, -0.58, 0)),
        ("Diag4", (0.024, 0.148, 1.215), (0.010, 0.008, 0.085), (0, 0.58, 0)),
    ]
    for tag, pos, sz, rot in emblem_parts:
        ep = make_box_mesh(f"Outfit_Thomas_Emblem_{tag}", pos, sz, mats["piping"], rot_euler=rot)
        bind_garment_to_rig(ep, body_source, armature_obj)
        objs.append(ep)

    # Left-chest silver shield crest + signature red cylindrical pendant!
    crest = make_box_mesh("Outfit_Thomas_Crest", (-0.078, 0.140, 1.298), (0.036, 0.010, 0.044), mats["silver"])
    bind_garment_to_rig(crest, body_source, armature_obj)
    objs.append(crest)

    pendant = make_box_mesh("Outfit_Thomas_RedPendant", (-0.038, 0.144, 1.355), (0.014, 0.014, 0.034), mats["red"])
    bind_garment_to_rig(pendant, body_source, armature_obj)
    objs.append(pendant)

    # Long fitted sleeves + silver-white cuff bands (starting cleanly inside shoulders at |X|=0.115)
    for side, tag in ((-1, "L"), (1, "R")):
        sl_rings = arm_sleeve_rings(side, [
            (0.115, 0.010, 1.398, 0.076, 0.072, 0.070),
            (0.180, 0.010, 1.396, 0.070, 0.064, 0.066),
            (0.275, 0.012, 1.394, 0.062, 0.056, 0.058),
            (0.390, 0.014, 1.392, 0.056, 0.050, 0.052),
            (0.515, 0.018, 1.392, 0.050, 0.045, 0.046),
            (0.588, 0.022, 1.394, 0.048, 0.044, 0.044),
        ], segs=22)
        sl = make_loft_mesh(f"Outfit_Thomas_Sleeve_{tag}", sl_rings, mats["navy"], closed_u=True, solidify=0.006)
        bind_garment_to_rig(sl, body_source, armature_obj)
        objs.append(sl)

        # White piped cuff band
        cf_rings = arm_sleeve_rings(side, [
            (0.545, 0.020, 1.393, 0.054, 0.049, 0.049),
            (0.560, 0.021, 1.393, 0.054, 0.049, 0.049),
        ], segs=22)
        cf = make_loft_mesh(f"Outfit_Thomas_CuffPipe_{tag}", cf_rings, mats["piping"], closed_u=True, solidify=0.003)
        bind_garment_to_rig(cf, body_source, armature_obj)
        objs.append(cf)

    # 2. Dark Charcoal-Violet Belt + Oval Silver Buckle
    bl_rings = [
        ellipse_ring(0.0, 0.016, 0.960, 0.164, 0.125, segs=32),
        ellipse_ring(0.0, 0.016, 1.012, 0.164, 0.125, segs=32),
    ]
    belt = make_loft_mesh("Outfit_Thomas_Belt", bl_rings, mats["belt"], closed_u=True, solidify=0.008)
    bind_garment_to_rig(belt, body_source, armature_obj)
    objs.append(belt)

    # Oval silver buckle
    bm_bk = bmesh.new()
    bmesh.ops.create_icosphere(bm_bk, subdivisions=2, radius=1.0)
    mat_bk = Matrix.Translation(Vector((0.0, 0.145, 0.986))) @ Matrix.Diagonal((0.036, 0.012, 0.028, 1.0))
    bmesh.ops.transform(bm_bk, matrix=mat_bk, verts=bm_bk.verts)
    for f in bm_bk.faces:
        f.smooth = True
    me_bk = bpy.data.meshes.new("Outfit_Thomas_Buckle")
    bm_bk.to_mesh(me_bk)
    bm_bk.free()
    me_bk.materials.append(mats["silver"])
    bk_obj = bpy.data.objects.new("Outfit_Thomas_Buckle", me_bk)
    bpy.context.collection.objects.link(bk_obj)
    bind_garment_to_rig(bk_obj, body_source, armature_obj)
    objs.append(bk_obj)

    # 3. Tailored Dark Navy-Slate Uniform Trousers
    pelv_rings = [
        ellipse_ring(0.0, 0.010, 0.855, 0.162, 0.116, segs=30),
        ellipse_ring(0.0, 0.014, 0.975, 0.156, 0.112, segs=30),
    ]
    pelv = make_loft_mesh("Outfit_Thomas_TrouserWaist", pelv_rings, mats["navy_dark"], closed_u=True, solidify=0.005)
    bind_garment_to_rig(pelv, body_source, armature_obj)
    objs.append(pelv)

    for side, tag in ((-1, "L"), (1, "R")):
        leg_specs = [
            (0.300, 0.062, -0.038, 0.052, 0.060),
            (0.460, 0.068, -0.030, 0.062, 0.070),
            (0.620, 0.072, -0.004, 0.068, 0.076),
            (0.780, 0.078,  0.006, 0.078, 0.088),
            (0.920, 0.078,  0.005, 0.082, 0.092),
        ]
        l_rings = [ellipse_ring(side * cx, cy, z, rx, ry, segs=24) for z, cx, cy, rx, ry in leg_specs]
        leg = make_loft_mesh(f"Outfit_Thomas_TrouserLeg_{tag}", l_rings, mats["navy_dark"], closed_u=True, solidify=0.005)
        bind_garment_to_rig(leg, body_source, armature_obj)
        objs.append(leg)

    # 4. Tall Dark Charcoal Uniform Boots with Silver-White Piped Cuffs
    objs.extend(build_boot_pair("Outfit_Thomas_Boot", mats["leather"], mats["sole"], mats["piping"], 0.340, body_source, armature_obj, has_white_cuff=True))

    return objs


# ---------------------------------------------------------------------------
# Material & Texture Helpers
# ---------------------------------------------------------------------------

def make_material(name, base_hex=None, tex_path=None, normal_path=None, roughness=0.68, metallic=0.0, use_alpha=False):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    nodes = mat.node_tree.nodes
    links = mat.node_tree.links
    bsdf = nodes.get("Principled BSDF")
    bsdf.inputs["Roughness"].default_value = roughness
    bsdf.inputs["Metallic"].default_value = metallic
    if "Specular IOR Level" in bsdf.inputs:
        bsdf.inputs["Specular IOR Level"].default_value = 0.25 if metallic == 0.0 else 0.7

    rgba = hex_rgba(base_hex) if base_hex else (1.0, 1.0, 1.0, 1.0)
    bsdf.inputs["Base Color"].default_value = rgba
    mat.diffuse_color = rgba

    if tex_path and Path(tex_path).exists():
        tex = nodes.new("ShaderNodeTexImage")
        tex.image = bpy.data.images.load(str(tex_path), check_existing=True)
        if base_hex and base_hex.lower() != "#ffffff":
            mix = nodes.new("ShaderNodeMix")
            mix.data_type = "RGBA"
            mix.blend_type = "MULTIPLY"
            mix.inputs["Factor"].default_value = 1.0
            mix.inputs[7].default_value = rgba
            links.new(tex.outputs["Color"], mix.inputs[6])
            links.new(mix.outputs[2], bsdf.inputs["Base Color"])
        else:
            links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
        if use_alpha:
            links.new(tex.outputs["Alpha"], bsdf.inputs["Alpha"])
            if hasattr(mat, "blend_method"):
                mat.blend_method = "CLIP"
            if hasattr(mat, "alpha_threshold"):
                mat.alpha_threshold = 0.35

    if normal_path and Path(normal_path).exists():
        ntex = nodes.new("ShaderNodeTexImage")
        ntex.image = bpy.data.images.load(str(normal_path), check_existing=True)
        ntex.image.colorspace_settings.name = "Non-Color"
        nmap = nodes.new("ShaderNodeNormalMap")
        nmap.inputs["Strength"].default_value = 0.28
        links.new(ntex.outputs["Color"], nmap.inputs["Color"])
        links.new(nmap.outputs["Normal"], bsdf.inputs["Normal"])

    return mat


def add_weapon_socket(armature_obj):
    """Add Socket_Weapon_R non-deforming bone parented to J_Bip_R_Hand."""
    bpy.context.view_layer.objects.active = armature_obj
    bpy.ops.object.mode_set(mode="EDIT")
    eb = armature_obj.data.edit_bones
    hand = eb.get("J_Bip_R_Hand")
    if hand is None:
        raise RuntimeError("VRoid rig missing J_Bip_R_Hand!")
    sock = eb.new("Socket_Weapon_R")
    sock.parent = hand
    sock.use_connect = False
    sock.use_deform = False
    # Right palm grip position (+X right, +Y forward, +Z up)
    sock.head = hand.head + Vector((0.055, 0.015, -0.020))
    sock.tail = sock.head + Vector((0.0, 0.100, 0.0))
    bpy.ops.object.mode_set(mode="OBJECT")


def strip_default_vroid_clothes(body_obj):
    """Remove VRoid's default clothing polygons (Tops, Tie, Bottoms, Shoes), keeping full Body skin & HairBack scalp."""
    keep_tokens = ("Body_00_SKIN", "HairBack")
    keep_indices = {
        idx for idx, m in enumerate(body_obj.data.materials)
        if m and any(tok in m.name for tok in keep_tokens)
    }
    bm = bmesh.new()
    bm.from_mesh(body_obj.data)
    del_faces = [f for f in bm.faces if f.material_index not in keep_indices]
    if del_faces:
        bmesh.ops.delete(bm, geom=del_faces, context="FACES")
    bm.to_mesh(body_obj.data)
    bm.free()
    body_obj.data.update()


def configure_vroid_face_and_body_materials(hero, face_obj, body_obj, tex_dir, hair_deep_hex):
    """Swap VRoid Face & Body material textures to our 2K hero-specific cel-shaded maps."""
    def replace_slot(obj, token, new_mat):
        for i, m in enumerate(obj.data.materials):
            if m and token in m.name:
                obj.data.materials[i] = new_mat

    mat_face = make_material(f"VAT_{hero}_Face", tex_path=tex_dir / "Face.png", roughness=0.72)
    mat_body = make_material(f"VAT_{hero}_Body", tex_path=tex_dir / "Body.png", roughness=0.72)
    mat_iris = make_material(f"VAT_{hero}_Iris", tex_path=tex_dir / "Iris.png", roughness=0.25, use_alpha=True)
    mat_brow = make_material(f"VAT_{hero}_Brow", tex_path=tex_dir / "Brow.png", roughness=0.75, use_alpha=True)
    mat_scalp = make_material(f"VAT_{hero}_HairScalp", base_hex=hair_deep_hex, tex_path=tex_dir / "Hair.png", roughness=0.58)

    replace_slot(face_obj, "Face_00_SKIN", mat_face)
    replace_slot(face_obj, "EyeIris", mat_iris)
    replace_slot(face_obj, "FaceBrow", mat_brow)
    replace_slot(body_obj, "Body_00_SKIN", mat_body)
    replace_slot(body_obj, "HairBack", mat_scalp)

    # Ensure VRoid eyelash/eyeline/highlight/eyewhite alpha modes are clean
    for m in face_obj.data.materials:
        if not m:
            continue
        if any(k in m.name for k in ("Eyelash", "Eyeline", "Highlight", "EyeExtra")):
            if hasattr(m, "blend_method"):
                m.blend_method = "CLIP"
            if hasattr(m, "alpha_threshold"):
                m.alpha_threshold = 0.25
        if "EyeWhite" in m.name and m.use_nodes:
            bsdf = m.node_tree.nodes.get("Principled BSDF")
            if bsdf:
                bsdf.inputs["Base Color"].default_value = (0.96, 0.95, 0.94, 1.0)


# ---------------------------------------------------------------------------
# Studio Multi-Angle Render for Visual QC & Comparison Sheet
# ---------------------------------------------------------------------------

def render_hero_views(hero, render_dir: Path):
    """Render 4 crisp studio views (Front, 3/4, Profile, Face Close-up) using Blender Cycles CPU (fast denoised) or EEVEE."""
    render_dir.mkdir(parents=True, exist_ok=True)
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = 24
    scene.cycles.use_denoising = False
    scene.cycles.max_bounces = 4
    scene.cycles.diffuse_bounces = 2
    scene.cycles.glossy_bounces = 2
    scene.render.resolution_x = 640
    scene.render.resolution_y = 960
    scene.render.image_settings.file_format = "PNG"
    scene.view_settings.view_transform = "Standard"
    scene.view_settings.look = "None"

    # Soft bright studio world background
    world = bpy.data.worlds.new("StudioWorld")
    scene.world = world
    world.use_nodes = True
    bg = world.node_tree.nodes.get("Background")
    bg.inputs["Color"].default_value = (0.86, 0.88, 0.91, 1.0)
    bg.inputs["Strength"].default_value = 0.85

    # 3-point anime studio lighting (Key front-right, cool fill left, rim back)
    lights = []
    def add_sun(name, rot_deg, energy, col):
        ldata = bpy.data.lights.new(name, type="SUN")
        ldata.energy = energy
        ldata.color = col
        ldata.angle = math.radians(12)
        lobj = bpy.data.objects.new(name, ldata)
        bpy.context.collection.objects.link(lobj)
        lobj.rotation_euler = Euler(tuple(math.radians(a) for a in rot_deg), "XYZ")
        lights.append(lobj)

    add_sun("KeyLight", (42, 0, -150), 2.4, (1.0, 0.97, 0.93))
    add_sun("FillLight", (35, 0, 145), 1.0, (0.88, 0.93, 1.0))
    add_sun("RimLight", (50, 0, 20), 1.4, (1.0, 0.96, 0.90))

    cam_data = bpy.data.cameras.new("StudioCam")
    cam_data.lens = 68
    cam_obj = bpy.data.objects.new("StudioCam", cam_data)
    bpy.context.collection.objects.link(cam_obj)
    scene.camera = cam_obj

    def aim(cam, loc, target):
        cam.location = Vector(loc)
        direction = Vector(target) - cam.location
        cam.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()

    # In VRoid Blender coords: +Y is FRONT, +Z is UP, +X is character's RIGHT
    views = [
        ("front",   (0.0,  3.85, 0.96), (0.0, 0.0, 0.90), 68, 640, 960),
        ("threeq",  (2.20, 3.15, 0.98), (0.0, 0.0, 0.90), 68, 640, 960),
        ("profile", (3.85, 0.0,  0.96), (0.0, 0.0, 0.90), 68, 640, 960),
        ("face",    (0.10, 1.08, 1.62), (0.0, 0.04, 1.60), 85, 640, 640),
    ]
    for tag, loc, tgt, lens, rx, ry in views:
        cam_data.lens = lens
        scene.render.resolution_x = rx
        scene.render.resolution_y = ry
        aim(cam_obj, loc, tgt)
        scene.render.filepath = str(render_dir / f"{hero.lower()}_{tag}.png")
        bpy.ops.render.render(write_still=True)

    # Clean up temporary studio objects before export
    bpy.data.objects.remove(cam_obj, do_unlink=True)
    for lobj in lights:
        bpy.data.objects.remove(lobj, do_unlink=True)


def build_hero(hero: str, vroid_path: Path, textures_root: Path, out_dir: Path, render_dir: Path | None):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.context.scene.unit_settings.system = "METRIC"
    bpy.ops.import_scene.gltf(filepath=str(vroid_path))

    # Remove stray Icosphere from VRM import
    ico = bpy.data.objects.get("Icosphere")
    if ico:
        bpy.data.objects.remove(ico, do_unlink=True)

    armature = bpy.data.objects["Armature"]
    body = bpy.data.objects["Body"]
    face = bpy.data.objects["Face"]

    # Add Socket_Weapon_R bone to right hand
    add_weapon_socket(armature)

    # Strip default VRoid clothes, leaving full male Body skin + HairBack scalp
    strip_default_vroid_clothes(body)

    tex_dir = textures_root / hero
    cloth_c = tex_dir / "Cloth.png"
    cloth_n = tex_dir / "ClothNormal.png"
    hair_c = tex_dir / "Hair.png"

    # Build hero materials
    hero_hair_deep = {
        "Mikhail": "#1a1a1f",
        "Shinkai": "#10141e",
        "Thomas": "#8d95ab",
    }[hero]
    configure_vroid_face_and_body_materials(hero, face, body, tex_dir, hero_hair_deep)

    mats = {
        "ivory": make_material(f"VAT_{hero}_Cloth_Ivory", "#ece8dc", cloth_c, cloth_n, roughness=0.72),
        "ivory_shadow": make_material(f"VAT_{hero}_Cloth_IvoryShadow", "#a8a398", cloth_c, cloth_n, roughness=0.76),
        "green": make_material(f"VAT_{hero}_Cloth_Green", "#26382e", cloth_c, cloth_n, roughness=0.74),
        "wrap": make_material(f"VAT_{hero}_Cloth_Wrap", "#e6e6ea", cloth_c, cloth_n, roughness=0.78),
        "wrap_shadow": make_material(f"VAT_{hero}_Cloth_WrapShadow", "#b8bcc4", cloth_c, cloth_n, roughness=0.80),
        "coal": make_material(f"VAT_{hero}_Cloth_Coal", "#222630", cloth_c, cloth_n, roughness=0.72),
        "coal_dark": make_material(f"VAT_{hero}_Cloth_CoalDark", "#1d1f26", cloth_c, cloth_n, roughness=0.75),
        "shirt": make_material(f"VAT_{hero}_Cloth_Shirt", "#ececf2", cloth_c, cloth_n, roughness=0.68),
        "navy": make_material(f"VAT_{hero}_Cloth_Navy", "#2c374e", cloth_c, cloth_n, roughness=0.70),
        "navy_dark": make_material(f"VAT_{hero}_Cloth_NavyDark", "#232b3e", cloth_c, cloth_n, roughness=0.74),
        "piping": make_material(f"VAT_{hero}_Cloth_Piping", "#e4e8f2", cloth_c, None, roughness=0.55),
        "belt": make_material(f"VAT_{hero}_Cloth_Belt", "#3b374a", cloth_c, cloth_n, roughness=0.58),
        "leather": make_material(f"VAT_{hero}_Cloth_Leather", "#1e2026", cloth_c, cloth_n, roughness=0.52),
        "leather_brown": make_material(f"VAT_{hero}_Cloth_LeatherBrown", "#5a3d2a", cloth_c, cloth_n, roughness=0.56),
        "sole": make_material(f"VAT_{hero}_Cloth_Sole", "#15161a", None, None, roughness=0.85),
        "silver": make_material(f"VAT_{hero}_Metal_Silver", "#cbd2de", None, None, roughness=0.28, metallic=0.85),
        "brass": make_material(f"VAT_{hero}_Metal_Brass", "#b59656", None, None, roughness=0.32, metallic=0.82),
        "red": make_material(f"VAT_{hero}_Metal_Red", "#bd2836", None, None, roughness=0.32, metallic=0.25),
    }

    head_center = Vector((0.0, 0.014, 1.636))

    # Build curved tapered anime hair + layered outfit per hero
    if hero == "Mikhail":
        mat_h_main = make_material("VAT_Mikhail_Hair", "#ffffff", hair_c, None, roughness=0.54)
        mat_h_deep = make_material("VAT_Mikhail_HairDeep", "#70727a", hair_c, None, roughness=0.62)
        build_mikhail_hair(head_center, mat_h_main, mat_h_deep, armature)
        build_mikhail_outfit(mats, body, armature)
    elif hero == "Shinkai":
        mat_h_main = make_material("VAT_Shinkai_Hair", "#ffffff", hair_c, None, roughness=0.52)
        mat_h_deep = make_material("VAT_Shinkai_HairDeep", "#687082", hair_c, None, roughness=0.60)
        build_shinkai_hair(head_center, mat_h_main, mat_h_deep, armature)
        build_shinkai_outfit(mats, body, armature)
    elif hero == "Thomas":
        mat_h_main = make_material("VAT_Thomas_Hair", "#ffffff", hair_c, None, roughness=0.50)
        mat_h_deep = make_material("VAT_Thomas_HairDeep", "#b4bccf", hair_c, None, roughness=0.58)
        mat_h_streak = make_material("VAT_Thomas_HairStreak", "#1c1f29", None, None, roughness=0.48)
        build_thomas_hair(head_center, mat_h_main, mat_h_deep, mat_h_streak, armature)
        build_thomas_outfit(mats, body, armature)

    # Render preview views BEFORE export (cleans up studio cam/lights afterward)
    if render_dir is not None:
        render_hero_views(hero, render_dir)

    # Export FBX (Unity Humanoid standard)
    out_dir.mkdir(parents=True, exist_ok=True)
    fbx_path = out_dir / f"{hero}.fbx"
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.export_scene.fbx(
        filepath=str(fbx_path),
        use_selection=False,
        apply_scale_options="FBX_SCALE_ALL",
        axis_forward="-Z",
        axis_up="Y",
        add_leaf_bones=False,
        bake_anim=False,
        mesh_smooth_type="FACE",
        path_mode="COPY",
        embed_textures=False,
    )
    print(f"Exported FBX: {fbx_path} ({fbx_path.stat().st_size:,} bytes)")

    # Export Mikhail.glb with embedded 2K textures for instant preview
    if hero == "Mikhail":
        glb_path = out_dir / "Mikhail.glb"
        bpy.ops.export_scene.gltf(
            filepath=str(glb_path),
            export_format="GLB",
            export_texcoords=True,
            export_normals=True,
            export_materials="EXPORT",
            export_skins=True,
            export_morph=True,
            export_image_format="AUTO",
        )
        print(f"Exported GLB: {glb_path} ({glb_path.stat().st_size:,} bytes)")


def main():
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    parser = argparse.ArgumentParser()
    parser.add_argument("--vroid", type=Path, required=True)
    parser.add_argument("--textures", type=Path, required=True)
    parser.add_argument("--out", type=Path, required=True)
    parser.add_argument("--renders", type=Path, default=None)
    parser.add_argument("--heroes", nargs="+", default=["Mikhail", "Shinkai", "Thomas"])
    args = parser.parse_args(argv)

    for hero in args.heroes:
        build_hero(hero, args.vroid, args.textures, args.out, args.renders)


if __name__ == "__main__":
    main()
