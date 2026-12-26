"""Export modular characters and TripoSR outfits on pixiv's CC0 VRoid male base."""

import argparse
import json
from math import exp, pi
from pathlib import Path
import struct
import sys

import bmesh
import bpy
from mathutils import Matrix, Vector, kdtree
import numpy as np


ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(Path(__file__).resolve().parent))
from trio_hair import anime_hair
from trio_anatomy import anatomy_surface, strengthen_body, write_body_maps
from trio_master_binding import bind_master

CACHE = Path.home() / ".cache"
MODELS = ROOT / "Assets/_Project/Art/Models"
MASTER_RIGS = ROOT / "Assets/_Project/Art/Rigging/Presets"
TEXTURES = ROOT / "Assets/_Project/Art/Textures/Characters"
HEROES = {
    # Height, dress collar, wrist (lateral, height), elbow (lateral, height), skin tint.
    "Shinkai": (1.83, 1.49, (.415, .93), (.322, 1.15), (240, 191, 152)),
    "Thomas": (1.85, 1.50, (.351, .94), (.278, 1.15), (243, 200, 166)),
    "Mikhail": (1.82, 1.47, (.426, .956), (.339, 1.13), (220, 165, 131)),
}
UNITY = {
    "hips": "Hips", "spine": "Spine", "chest": "Chest", "upperChest": "UpperChest",
    "neck": "Neck", "head": "Head",
}
SIDES = {"left": "L", "right": "R"}
LIMBS = ("Shoulder", "UpperArm", "LowerArm", "Hand", "UpperLeg", "LowerLeg", "Foot", "Toes", "Eye")
for side, suffix in SIDES.items():
    UNITY.update({f"{side}{part}": f"{part}_{suffix}" for part in LIMBS})


def md_selection(obj):
    bpy.ops.object.select_all(action="DESELECT")
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj


def load_gltf(path):
    before = set(bpy.context.scene.objects)
    bpy.ops.import_scene.gltf(filepath=str(path), merge_vertices=True)
    return [obj for obj in bpy.context.scene.objects if obj not in before]


def vrm_names(path):
    with path.open("rb") as source:
        size = struct.unpack("<5I", source.read(20))[3]
        data = json.loads(source.read(size))
    return {item["bone"]: data["nodes"][item["node"]]["name"]
            for item in data["extensions"]["VRM"]["humanoid"]["humanBones"]}


def array_coords(mesh):
    coords = np.empty((len(mesh.vertices), 3), dtype=np.float32)
    mesh.vertices.foreach_get("co", coords.ravel())
    return coords


def save_coords(mesh, coords):
    mesh.vertices.foreach_set("co", np.ascontiguousarray(coords, dtype=np.float32).ravel())
    mesh.update()


def clothes_rig(rig, anatomy, wrists, elbows):
    original = {bone.name: bone.matrix_local.copy() for bone in rig.data.bones}
    segments = {}
    md_selection(rig)
    bpy.ops.object.mode_set(mode="EDIT")
    bones = rig.data.edit_bones
    for sign, side in ((-1, "L"), (1, "R")):
        upper, lower, hand = [bones[f"{name}_{side}"] for name in ("UpperArm", "LowerArm", "Hand")]
        # Keep the original phalanges parented to the VRoid wrist; move them as a unit.
        wrist = Vector((sign*wrists[0], .014, wrists[1]))
        elbow = Vector((sign*elbows[0], .002, elbows[1]))
        wrist_old = hand.head.copy()
        shoulder = upper.head.copy()
        elbow_old = lower.head.copy()
        for name, start, end, new_end in (
            (upper.name, shoulder, elbow_old, elbow),
            (lower.name, elbow_old, wrist_old, wrist),
        ):
            new_start = shoulder if name == upper.name else elbow
            axis, target = end-start, new_end-new_start
            direction = axis.normalized()
            scale = Matrix.Identity(3)
            stretch = target.length/axis.length-1
            for i in range(3):
                for j in range(3):
                    scale[i][j] += stretch*direction[i]*direction[j]
            transform = (axis.rotation_difference(target).to_matrix() @ scale).to_4x4()
            transform.translation = new_start - transform.to_3x3() @ start
            segments[name] = transform
        turn = (wrist_old-lower.head).rotation_difference(wrist-elbow)
        hand_descendants = [hand, *hand.children_recursive]
        for bone in hand_descendants:
            x, z = bone.head.copy(), bone.tail.copy()
            roll_axis = bone.matrix.to_quaternion() @ Vector((0, 0, 1))
            bone.use_connect = False
            bone.head = wrist + turn @ (x-wrist_old)
            bone.tail = wrist + turn @ (z-wrist_old)
            bone.align_roll(turn @ roll_axis)
        upper.tail = elbow
        lower.use_connect = False
        lower.head, lower.tail = elbow, wrist
    add_sockets(bones)
    bpy.ops.object.mode_set(mode="OBJECT")
    bpy.context.view_layer.update()
    change = {bone.name: bone.matrix_local @ original[bone.name].inverted()
              for bone in rig.data.bones if bone.name in original}
    change.update(segments)
    names = [group.name for group in anatomy.vertex_groups]
    for vertex in anatomy.data.vertices:
        point = vertex.co.copy()
        weights = [(change[names[g.group]], g.weight) for g in vertex.groups
                   if names[g.group] in change and g.weight > 0]
        if weights:
            vertex.co = sum((weight*(transform @ point) for transform, weight in weights), Vector()) / sum(
                weight for _, weight in weights)
    anatomy.data.update()


def add_sockets(bones):
    for side in ("L", "R"):
        hand = bones[f"Hand_{side}"]
        forearm = bones[f"LowerArm_{side}"]
        grip = (hand.head-forearm.head).normalized()
        socket = bones.new(f"Socket_Weapon_{side}")
        socket.parent = hand
        socket.head = hand.head + grip*.062 + Vector((0, .014, 0))
        socket.tail = socket.head + Vector((0, .04, 0))
        socket.align_roll(grip)
        socket.use_deform = False
    for name, parent_name, offset, along in (
        ("Socket_Sheath_Hip_L", "Hips", (-.205, -.045, .005), (.022, -.030, -.046)),
        ("Socket_Sheath_Back", "UpperChest", (.036, -.147, .072), (-.027, 0, -.052)),
    ):
        parent = bones[parent_name]
        socket = bones.new(name)
        socket.parent = parent
        socket.head = parent.head+Vector(offset)
        socket.tail = socket.head+Vector(along)
        socket.use_deform = False


def remove_parts(obj, choose, keep_minor=False):
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    bm.verts.ensure_lookup_table()
    doomed = [v for v in bm.verts if not choose(v.index, v.co)]
    if doomed:
        bmesh.ops.delete(bm, geom=doomed, context="VERTS")
    if not keep_minor:
        seen = set()
        groups = []
        for v in bm.verts:
            if v in seen:
                continue
            component = []
            todo = [v]
            seen.add(v)
            while todo:
                p = todo.pop()
                component.append(p)
                for edge in p.link_edges:
                    q = edge.other_vert(p)
                    if q not in seen:
                        seen.add(q)
                        todo.append(q)
            groups.append(component)
        limit = max((len(group) for group in groups), default=0)
        noise = [v for group in groups if len(group) < max(8, limit*.012) for v in group]
        if noise:
            bmesh.ops.delete(bm, geom=noise, context="VERTS")
    bm.to_mesh(obj.data)
    bm.free()
    obj.data.update()


def trim_cuffs(obj, rig):
    mesh = bmesh.new()
    mesh.from_mesh(obj.data)
    for side, sign in (("L", -1), ("R", 1)):
        wrist = rig.data.bones[f"Hand_{side}"].head_local
        elbow = rig.data.bones[f"LowerArm_{side}"].head_local
        outward = (wrist-elbow).normalized()

        def sleeve(point):
            return sign*point.x >= sign*elbow.x and point.z > wrist.z-.20

        vertices = {v for v in mesh.verts if sleeve(v.co)}
        geometry = [*vertices, *(e for e in mesh.edges if all(v in vertices for v in e.verts)),
                    *(f for f in mesh.faces if all(v in vertices for v in f.verts))]
        if geometry:
            bmesh.ops.bisect_plane(mesh, geom=geometry, dist=1e-6, plane_co=wrist,
                                   plane_no=outward, clear_outer=True)
        excess = [v for v in mesh.verts if sleeve(v.co) and (v.co-wrist).dot(outward) > 1e-6]
        if excess:
            bmesh.ops.delete(mesh, geom=excess, context="VERTS")
    mesh.to_mesh(obj.data)
    mesh.free()
    obj.data.update()


def decimate(obj, target):
    if len(obj.data.polygons) > target:
        md_selection(obj)
        modifier = obj.modifiers.new("TripoSR surface cleanup", "DECIMATE")
        modifier.ratio = target/len(obj.data.polygons)
        bpy.ops.object.modifier_apply(modifier=modifier.name)
    for poly in obj.data.polygons:
        poly.use_smooth = True


def reconstruction(path):
    (obj,) = [item for item in load_gltf(path) if item.type == "MESH"]
    coords = array_coords(obj.data)
    # TripoSR's GLB stores Z-up samples in glTF axes. Face the original VRoid forward (+Y).
    coords = np.column_stack((-coords[:, 2], coords[:, 0], -coords[:, 1]))
    obj.matrix_world = Matrix.Identity(4)
    save_coords(obj.data, coords)
    return obj, coords


def projection_uv(obj, minimum, maximum, name="UVMap"):
    mesh = obj.data
    uv = mesh.uv_layers.new(name=name)
    for poly in mesh.polygons:
        normal = poly.normal
        if abs(normal.y) >= .40 or abs(normal.x) < .45:
            slot = 0 if normal.y > 0 else 1
            axis, mirror = 0, slot == 0
        else:
            slot = 2 if normal.x < 0 else 3
            axis, mirror = 1, slot == 2
        for loop_index in poly.loop_indices:
            co = mesh.vertices[mesh.loops[loop_index].vertex_index].co
            u = (co[axis]-minimum[axis])/max(maximum[axis]-minimum[axis], .001)
            if mirror:
                u = 1-u
            v = (co.z-minimum[2])/max(maximum[2]-minimum[2], .001)
            clamp = lambda value: min(.997, max(.003, value))
            uv.data[loop_index].uv = ((slot%2+clamp(u))/2, (1-slot//2+clamp(v))/2)
    mesh.uv_layers.active = uv


def planar_uv(obj, skin, mouth):
    mesh = obj.data
    coords = array_coords(mesh)
    polygons = [poly for poly in mesh.polygons if poly.material_index in {skin, mouth}]
    indices = list({index for poly in polygons if poly.material_index == skin for index in poly.vertices})
    uv = mesh.uv_layers.active
    z_min = coords[indices, 2].min()
    z_span = coords[indices, 2].max()-z_min
    x_range = np.abs(coords[indices, 0]).max()
    for poly in polygons:
        for loop_index in poly.loop_indices:
            point = coords[mesh.loops[loop_index].vertex_index]
            uv.data[loop_index].uv = (.5-point[0]/(2*x_range), (point[2]-z_min)/z_span)


def eye_projection(obj, iris_slot):
    mesh = obj.data
    mesh.uv_layers.active = mesh.uv_layers[0]
    uv = mesh.uv_layers.active
    for sign in (-1, 1):
        polygons = [p for p in mesh.polygons if p.material_index == iris_slot
                    and sum(mesh.vertices[v].co.x for v in p.vertices)*sign > 0]
        if not polygons:
            continue
        points = [mesh.vertices[i].co for p in polygons for i in p.vertices]
        x0, x1 = min(co.x for co in points), max(co.x for co in points)
        z0, z1 = min(co.z for co in points), max(co.z for co in points)
        for poly in polygons:
            for index in poly.loop_indices:
                point = mesh.vertices[mesh.loops[index].vertex_index].co
                uv.data[index].uv = (1-(point.x-x0)/(x1-x0), (point.z-z0)/(z1-z0))


def ink_material(name, color=(1, 1, 1, 1), image=None, sdf=None, alpha=None,
                 vertex_color=None, normal_map=None, soft_shading=False):
    material = bpy.data.materials.new(name)
    material.diffuse_color = color
    material.use_nodes = True
    nodes, links = material.node_tree.nodes, material.node_tree.links
    nodes.clear()
    output = nodes.new("ShaderNodeOutputMaterial")
    source = None
    if image:
        source = nodes.new("ShaderNodeTexImage")
        source.image = image
        source.extension = "EXTEND"
    elif vertex_color:
        source = nodes.new("ShaderNodeVertexColor")
        source.layer_name = vertex_color
    diffuse = nodes.new("ShaderNodeBsdfDiffuse")
    diffuse.inputs[0].default_value = (1, 1, 1, 1)
    if normal_map:
        normal_image = nodes.new("ShaderNodeTexImage")
        normal_image.image = normal_map
        normal_map.colorspace_settings.name = "Non-Color"
        normal = nodes.new("ShaderNodeNormalMap")
        normal.inputs["Strength"].default_value = .65 if soft_shading else .22
        links.new(normal_image.outputs[0], normal.inputs["Color"])
        links.new(normal.outputs[0], diffuse.inputs["Normal"])
    converter = nodes.new("ShaderNodeShaderToRGB")
    links.new(diffuse.outputs[0], converter.inputs[0])
    ramp = nodes.new("ShaderNodeValToRGB")
    links.new(converter.outputs["Color"], ramp.inputs[0])
    ramp.color_ramp.interpolation = "CONSTANT"
    ramp.color_ramp.elements[0].position = 0
    ramp.color_ramp.elements[0].color = (.56, .47, .51, 1)
    ramp.color_ramp.elements[1].position = .49
    ramp.color_ramp.elements[1].color = (1.08, 1.03, .98, 1)
    ramp.color_ramp.elements.new(.24).color = (.79, .70, .72, 1)
    if soft_shading:
        ramp.color_ramp.interpolation = "LINEAR"
        ramp.color_ramp.elements[1].position = .38
        ramp.color_ramp.elements[2].position = .82
    shade = ramp.outputs[0]
    if sdf:
        map_node = nodes.new("ShaderNodeTexImage")
        map_node.image = sdf
        map_node.image.colorspace_settings.name = "Non-Color"
        split = nodes.new("ShaderNodeSeparateColor")
        links.new(map_node.outputs[0], split.inputs[0])
        direction = nodes.new("ShaderNodeValue")
        direction.label = "Key light azimuth (-1 = left, +1 = right)"
        direction.outputs[0].default_value = -.20
        side = nodes.new("ShaderNodeMath")
        side.operation = "GREATER_THAN"
        side.inputs[1].default_value = 0.0
        links.new(direction.outputs[0], side.inputs[0])
        mirror = nodes.new("ShaderNodeMixRGB")
        links.new(side.outputs[0], mirror.inputs[0])
        links.new(split.outputs["Red"], mirror.inputs[1])
        links.new(split.outputs["Green"], mirror.inputs[2])
        threshold = nodes.new("ShaderNodeMath")
        threshold.operation = "MULTIPLY_ADD"
        threshold.inputs[1].default_value = .45
        threshold.inputs[2].default_value = .18
        absolute = nodes.new("ShaderNodeMath")
        absolute.operation = "ABSOLUTE"
        links.new(direction.outputs[0], absolute.inputs[0])
        links.new(absolute.outputs[0], threshold.inputs[0])
        compare = nodes.new("ShaderNodeMath")
        compare.operation = "LESS_THAN"
        links.new(threshold.outputs[0], compare.inputs[1])
        links.new(mirror.outputs[0], compare.inputs[0])
        face_shade = nodes.new("ShaderNodeMixRGB")
        face_shade.inputs[1].default_value = (1, 1, 1, 1)
        face_shade.inputs[2].default_value = (.76, .65, .64, 1)
        links.new(compare.outputs[0], face_shade.inputs[0])
        relief = nodes.new("ShaderNodeMixRGB")
        relief.blend_type = "MULTIPLY"
        relief.inputs[0].default_value = .26
        links.new(face_shade.outputs[0], relief.inputs[1])
        links.new(shade, relief.inputs[2])
        shade = relief.outputs[0]
    multiply = nodes.new("ShaderNodeMixRGB")
    multiply.blend_type = "MULTIPLY"
    multiply.inputs[0].default_value = 1
    multiply.inputs[1].default_value = color
    if source:
        links.new(source.outputs["Color"], multiply.inputs[1])
    links.new(shade, multiply.inputs[2])
    emission = nodes.new("ShaderNodeEmission")
    links.new(multiply.outputs[0], emission.inputs[0])
    surface = emission.outputs[0]
    if alpha:
        if alpha == image:
            alpha_source = source
        else:
            alpha_source = nodes.new("ShaderNodeTexImage")
            alpha_source.image = alpha
        mask = nodes.new("ShaderNodeMixShader")
        transparent = nodes.new("ShaderNodeBsdfTransparent")
        links.new(alpha_source.outputs["Alpha"], mask.inputs[0])
        links.new(transparent.outputs[0], mask.inputs[1])
        links.new(surface, mask.inputs[2])
        surface = mask.outputs[0]
    links.new(surface, output.inputs[0])
    export = nodes.new("ShaderNodeBsdfPrincipled")
    export.name = "FBX Surface"
    export.inputs["Base Color"].default_value = color
    if source:
        links.new(source.outputs["Color"], export.inputs["Base Color"])
    if alpha:
        links.new(alpha_source.outputs["Alpha"], export.inputs["Alpha"])
    if normal_map:
        links.new(normal.outputs[0], export.inputs["Normal"])
    return material


def apply_ink(obj, material):
    obj.data.materials.clear()
    obj.data.materials.append(material)


def image_map(directory, name):
    return bpy.data.images.load(str(directory / f"{name}.png"), check_existing=True)


def refine_face(mesh, materials, skin, mouth, hero, seam):
    eyebands = {"EyeIris", "EyeWhite", "FaceEyelash", "FaceEyeline", "EyeExtra"}
    slots = {i for i, mat in enumerate(materials) if mat.name.split("_")[3] in eyebands}
    eye = {i for p in mesh.polygons if p.material_index in slots for i in p.vertices}
    skin_vertices = {i for p in mesh.polygons if p.material_index == skin for i in p.vertices}
    mouth_vertices = {i for p in mesh.polygons if p.material_index == mouth for i in p.vertices}
    eye_scale, eye_slant, chin_strength = {
        "Shinkai": (.93, .055, .0065),
        "Thomas": (.96, .048, .006),
        "Mikhail": (1.04, .052, .007),
    }[hero]

    layers = [mesh.vertices]
    if mesh.shape_keys:
        layers.extend(key.data for key in mesh.shape_keys.key_blocks)
    for layer in layers:
        for i in (skin_vertices | mouth_vertices) - seam.keys():
            p = layer[i].co
            x, y, z = p
            if y > .065:
                bridge = exp(-(x/.016)**2-((z-1.591)/.031)**2)
                tip = exp(-(x/.011)**2-((z-1.569)/.009)**2)
                muzzle = exp(-(x/.032)**2-((z-1.540)/.012)**2)
                if i in skin_vertices:
                    p.y += .0055*bridge+.0025*tip+.003*muzzle
                    p.x *= 1+.115*exp(-(x/.038)**2-((z-1.540)/.017)**2)
                else:
                    p.x *= 1.21
                    p.y += .004*muzzle
            if p.y > .04 and p.z < 1.57:
                chin = exp(-((p.z-1.514)/.033)**2)
                jaw = min(1., abs(p.x)/.085)
                p.z -= chin_strength*chin*(1-.52*jaw)
                p.y += .007*chin*(1-jaw)
                p.x *= 1-.09*chin*jaw
            if p.y > .035 and abs(p.x) > .076:
                p.x *= 1-.25*min(1., (abs(p.x)-.076)/.04)
        for i in eye:
            p = layer[i].co
            p.z = 1.603 + (p.z-1.603)*eye_scale + (abs(p.x)-.04)*eye_slant
    mesh.update()


def anime_face(obj, directory, hero, seam):
    mesh = obj.data
    old = list(mesh.materials)
    skin = next(i for i, mat in enumerate(old) if "_Face_00_SKIN" in mat.name)
    mouth = next(i for i, mat in enumerate(old) if "_FaceMouth_" in mat.name)
    iris = next(i for i, mat in enumerate(old) if "_EyeIris_" in mat.name)
    refine_face(mesh, old, skin, mouth, hero, seam)
    seam_normals = {tuple(mesh.vertices[index].co): normal for index, normal in seam.items()}
    painted = {i for i, mat in enumerate(old) if mat.name.split("_")[3] in {"FaceBrow", "EyeHighlight"}}
    bm = bmesh.new()
    bm.from_mesh(mesh)
    bmesh.ops.delete(bm, geom=[f for f in bm.faces if f.material_index in painted], context="FACES")
    bmesh.ops.join_triangles(bm, faces=bm.faces[:], cmp_materials=True, cmp_uvs=True,
                            angle_face_threshold=.95, angle_shape_threshold=.86)
    bm.to_mesh(mesh)
    bm.free()
    planar_uv(obj, skin, mouth)
    eye_projection(obj, iris)
    face_material = ink_material("VAT_face", image=image_map(directory, "Face"),
                                 sdf=image_map(directory, "FaceSDF"))
    for poly in mesh.polygons:
        if poly.material_index == mouth:
            poly.material_index = skin
    for i, mat in enumerate(old):
        original = next((node.image for node in mat.node_tree.nodes if node.type == "TEX_IMAGE"), None)
        if i == skin:
            mesh.materials[i] = face_material
        elif i == mouth or i in painted:
            continue
        elif i == iris:
            pupil = image_map(directory, "Iris")
            mesh.materials[i] = ink_material("VAT_iris", image=pupil, alpha=pupil)
        else:
            name = mat.name.split("_")[3]
            if name in {"FaceEyelash", "FaceEyeline"}:
                original = image_map(directory.parent, f"VRoid_{name}")
            mesh.materials[i] = ink_material(f"VAT_{name}", image=original, alpha=original)
    # Blend the directional normal field into the sculpted nose, jaw and lips.
    mesh.update()
    centered = Vector((0, .011, 1.622))
    normals = [normal.vector.copy() for normal in mesh.corner_normals]
    for poly in mesh.polygons:
        if poly.material_index != skin:
            continue
        poly.use_smooth = True
        for loop in poly.loop_indices:
            point = mesh.vertices[mesh.loops[loop].vertex_index].co
            key = tuple(point)
            if key in seam_normals:
                normals[loop] = seam_normals[key]
                continue
            co = point-centered
            softened = Vector((co.x*.65, co.y*1.35, co.z*.4)).normalized()
            relief = max(.12, .70*exp(-(co.x/.049)**2-((point.z-1.568)/.055)**2))
            normals[loop] = softened.lerp(normals[loop], relief).normalized()
    mesh.normals_split_custom_set(normals)
    print(f"{hero} face: {sum(len(p.vertices) == 4 for p in mesh.polygons if p.material_index == skin)} skin quads")
    # Iris, sclera, highlights and lashes remain separate layers from the skin.
    md_selection(obj)
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="DESELECT")
    editable = bmesh.from_edit_mesh(mesh)
    for polygon in editable.faces:
        polygon.select_set("Eye" in old[polygon.material_index].name)
    bmesh.update_edit_mesh(mesh)
    bpy.ops.mesh.separate(type="SELECTED")
    bpy.ops.object.mode_set(mode="OBJECT")
    for part in bpy.context.selected_objects:
        used_slots = {poly.material_index for poly in part.data.polygons}
        for i in reversed(range(len(part.data.materials))):
            if i not in used_slots:
                part.data.materials.pop(index=i)
        if part != obj:
            part.name = f"{hero}_Eyes"
    obj.name = f"{hero}_Face"


def skin_transfer(obj, anatomy, rig):
    names = [group.name for group in anatomy.vertex_groups]
    valid = {bone.name for bone in rig.data.bones}
    samples = []
    for vertex in anatomy.data.vertices:
        weights = {names[g.group]: g.weight for g in vertex.groups if names[g.group] in valid and g.weight > .001}
        if weights:
            samples.append((vertex.co.copy(), weights))
    tree = kdtree.KDTree(len(samples))
    for i, (co, _) in enumerate(samples):
        tree.insert(co, i)
    tree.balance()
    groups = {}
    for vertex in obj.data.vertices:
        merged = {}
        for _, index, distance in tree.find_n(vertex.co, 4):
            for bone, weight in samples[index][1].items():
                merged[bone] = merged.get(bone, 0)+weight/(.004+distance)**2
        relevant = sorted(merged.items(), key=lambda x: x[1], reverse=True)[:4]
        total = sum(w for _, w in relevant)
        for bone, weight in relevant:
            if bone not in groups:
                groups[bone] = obj.vertex_groups.new(name=bone)
            groups[bone].add([vertex.index], weight/total, "REPLACE")
    add_armature(obj, rig)


def add_armature(obj, rig):
    obj.parent = rig
    modifier = obj.modifiers.new("VRoid Humanoid", "ARMATURE")
    modifier.object = rig


def rigid_skin(obj, rig, name):
    obj.vertex_groups.new(name=name).add(list(range(len(obj.data.vertices))), 1, "REPLACE")
    add_armature(obj, rig)


def outline(obj, material, width):
    hull = obj.copy()
    hull.data = obj.data.copy()
    hull.name = obj.name + "_Ink"
    bpy.context.scene.collection.objects.link(hull)
    bm = bmesh.new()
    bm.from_mesh(hull.data)
    for vertex in bm.verts:
        vertex.co += vertex.normal*width
    bmesh.ops.reverse_faces(bm, faces=bm.faces[:])
    bm.to_mesh(hull.data)
    bm.free()
    apply_ink(hull, material)
    hull["preview_ink"] = True
    return hull


def setup_base(base, hero, wrist, elbow):
    imported = load_gltf(base)
    rig = next(obj for obj in imported if obj.type == "ARMATURE")
    face = next(obj for obj in imported if obj.type == "MESH" and obj.name == "Face")
    anatomy = next(obj for obj in imported if obj.type == "MESH" and obj.name == "Body")
    names = vrm_names(base)
    for key, target in UNITY.items():
        bone = rig.data.bones.get(names.get(key, ""))
        if bone:
            prior = bone.name
            bone.name = target
            for obj in (face, anatomy):
                if prior in obj.vertex_groups:
                    obj.vertex_groups[prior].name = target
    rig.name = f"{hero}_Humanoid"
    body = bmesh.new()
    body.from_mesh(anatomy.data)
    indices = {i for i, mat in enumerate(anatomy.data.materials) if "_Body_00_SKIN" in mat.name}
    bmesh.ops.delete(body, geom=[f for f in body.faces if f.material_index not in indices],
                     context="FACES")
    body.to_mesh(anatomy.data)
    body.free()
    clothes_rig(rig, anatomy, wrist, elbow)
    return rig, face, anatomy


def match_neck(face, anatomy):
    tree = kdtree.KDTree(len(anatomy.data.vertices))
    for v in anatomy.data.vertices:
        tree.insert(v.co, v.index)
    tree.balance()
    normals = anatomy.data.vertex_normals
    seam, body_indices = {}, set()
    for v in face.data.vertices:
        point, index, distance = tree.find(v.co)
        if distance > 1e-5:
            continue
        source = anatomy.data.vertices[index]
        for g in list(v.groups):
            face.vertex_groups[g.group].remove([v.index])
        for g in source.groups:
            name = anatomy.vertex_groups[g.group].name
            group = face.vertex_groups.get(name) or face.vertex_groups.new(name=name)
            group.add([v.index], g.weight, "REPLACE")
        for layer in face.data.shape_keys.key_blocks if face.data.shape_keys else ():
            layer.data[v.index].co = point
        v.co = point
        seam[v.index] = normals[index].vector.copy()
        body_indices.add(index)
    if not seam:
        raise ValueError("No matching VRoid head/body seam in the rest pose")
    return seam, body_indices


def cover_baselayer(obj):
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    obj.data.materials.append(ink_material("VAT_baselayer", (.035, .041, .055, 1)))
    for z in (.77, 1.005):
        bmesh.ops.bisect_plane(bm, geom=[*bm.verts, *bm.edges, *bm.faces], dist=.00001,
                              plane_co=(0, 0, z), plane_no=(0, 0, 1))
    for poly in bm.faces:
        p = poly.calc_center_median()
        if abs(p.x) < .23 and .77 < p.z < 1.005:
            poly.material_index = 1
    bm.to_mesh(obj.data)
    bm.free()


def dress(hero, args):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    height, collar, wrists, elbows, skin_tint = HEROES[hero]
    directory = args.textures / hero
    rig, face, anatomy = setup_base(args.base, hero, wrists, elbows)
    anatomy_surface(anatomy, rig, hero)
    seam, neck_vertices = match_neck(face, anatomy)
    anime_face(face, directory, hero, seam)
    shell, coords = reconstruction(args.inputs / f"{hero}-body.glb")
    bottom, top = coords.min(axis=0), coords.max(axis=0)
    middle = (bottom[0]+top[0])/2
    core = coords[(abs(coords[:, 0]-middle) < .08) & (coords[:, 2] > -.04) & (coords[:, 2] < .28)]
    origin_y = np.median(core[:, 1])
    factor = height/(top[2]-bottom[2])
    coords = (coords-[middle, origin_y, bottom[2]])*factor
    save_coords(shell.data, coords)
    low, high = coords.min(axis=0), coords.max(axis=0)
    remove_parts(shell, lambda _, co: co.z < collar)
    decimate(shell, 25000)
    trim_cuffs(shell, rig)
    remove_parts(shell, lambda _, co: True)
    shell.name = f"{hero}_Costume"
    projection_uv(shell, low, high)
    apply_ink(shell, ink_material("VAT_coal", image=image_map(directory, "Cloth"),
                                  normal_map=image_map(directory, "ClothNormal")))
    skin_transfer(shell, anatomy, rig)

    hair = anime_hair(hero)
    apply_ink(hair, ink_material("VAT_hair-dark", image=image_map(directory, "Hair")))
    rigid_skin(hair, rig, "Head")

    fields = [group.name for group in anatomy.vertex_groups]
    digit = ("Hand_", "Thumb", "Index", "Middle", "Ring", "Little")
    cuffs = [(rig.data.bones[f"Hand_{side}"].head_local, rig.data.bones[f"LowerArm_{side}"].head_local)
             for side in SIDES.values()]

    def inside_cuff(point):
        for wrist, elbow in cuffs:
            axis = (wrist-elbow).normalized()
            offset = point-wrist
            distance = offset.dot(axis)
            if -.057 <= distance <= .020 and (offset-distance*axis).length < .041:
                return True
        return False

    neck_base = collar-.016
    keep = {vertex.index for vertex in anatomy.data.vertices
            if (abs(vertex.co.x) > wrists[0]-.055 and wrists[1]-.20 < vertex.co.z < wrists[1]+.035
                and sum(w.weight for w in vertex.groups if any(tag in fields[w.group] for tag in digit)) > .58)
            or inside_cuff(vertex.co) or (abs(vertex.co.x) < .068 and vertex.co.z > neck_base)}
    outfit_skin = anatomy.copy()
    outfit_skin.data = anatomy.data.copy()
    bpy.context.scene.collection.objects.link(outfit_skin)
    for poly in anatomy.data.polygons:
        if neck_vertices.intersection(poly.vertices):
            keep.update(poly.vertices)
    remove_parts(outfit_skin, lambda i, _: i in keep, keep_minor=True)
    strengthen_body(anatomy, rig, hero)
    if hero == "Shinkai":
        for vertex in outfit_skin.data.vertices:
            if abs(vertex.co.x) < .068 and neck_base < vertex.co.z < 1.509:
                t = (vertex.co.z-neck_base)/(1.509-neck_base)
                vertex.co.y -= .018*(1-t)**2
        outfit_skin.data.update()
    anatomy.name = f"{hero}_Body"
    outfit_skin.name = f"{hero}_OutfitSkin"
    skin_map, body_normal = write_body_maps(directory, hero, skin_tint)
    skin_material = ink_material("VAT_skin", image=skin_map, normal_map=body_normal, soft_shading=True)
    apply_ink(anatomy, skin_material)
    apply_ink(outfit_skin, skin_material)
    cover_baselayer(anatomy)

    material = ink_material("VAT_ink", (.018, .013, .020, 1))
    material.use_backface_culling = True
    outfit_ink = outline(shell, material, .0025)
    outline(hair, material, .0009)
    # The library source faces +Y; scene previews and the existing trio face Blender -Y.
    rig.rotation_mode = "XYZ"
    rig.rotation_euler.z = pi
    bpy.context.view_layer.update()
    for item in list(bpy.context.scene.objects):
        if item.type == "MESH" and item.parent != rig:
            bpy.data.objects.remove(item, do_unlink=True)
    rig = bind_master(rig, args.master_rigs / f"VAT_Rig_{hero}.fbx")
    rig.name = f"{hero}_Humanoid"
    for image in bpy.data.images:
        if image.source == "FILE" and not image.packed_file:
            image.pack()
    outfit = (shell, outfit_ink, outfit_skin)
    body = [item for item in rig.children if item.type == "MESH" and item not in outfit]
    path = args.models / "Outfits"
    path.mkdir(parents=True, exist_ok=True)
    rig.data.pose_position = "REST"
    export_fbx(path / f"Outfit_{hero}_Original.fbx", (rig, *outfit))
    export_fbx(args.models / f"{hero}.fbx", (rig, *body))
    rig.data.pose_position = "POSE"
    for obj in outfit:
        obj.hide_render = True
        obj.hide_set(True)
    bpy.ops.wm.save_as_mainfile(filepath=str(args.blends / f"{hero}.blend"))


def export_fbx(path, selected=None):
    restored = []
    for material in bpy.data.materials:
        if not material.node_tree:
            continue
        nodes, links = material.node_tree.nodes, material.node_tree.links
        export = nodes.get("FBX Surface")
        if not export:
            continue
        output = next(node for node in nodes if node.type == "OUTPUT_MATERIAL")
        surface = output.inputs["Surface"]
        original = surface.links[0].from_socket
        links.new(export.outputs[0], surface)
        restored.append((links, original, surface))
    if selected is not None:
        bpy.ops.object.select_all(action="DESELECT")
        for obj in selected:
            obj.select_set(True)
    try:
        result = bpy.ops.export_scene.fbx(
            filepath=str(path), use_selection=selected is not None,
            object_types={"ARMATURE", "MESH"}, axis_forward="-Z", axis_up="Y",
            apply_unit_scale=True, apply_scale_options="FBX_SCALE_UNITS", use_mesh_modifiers=True,
            add_leaf_bones=False, bake_anim=False, path_mode="COPY", embed_textures=True)
        if "FINISHED" not in result:
            raise RuntimeError(f"Export failed: {path}")
    finally:
        for links, original, surface in restored:
            links.new(original, surface)
    objects = selected if selected is not None else bpy.context.scene.objects
    meshes = [obj.data for obj in objects if obj.type == "MESH"]
    bones = sum(len(obj.data.bones) for obj in objects if obj.type == "ARMATURE")
    print(f"{path.name}: {sum(len(m.vertices) for m in meshes)} vertices, "
          f"{sum(len(m.polygons) for m in meshes)} faces, {bones} bones", flush=True)


def sword(hero, args):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    obj, v = reconstruction(args.inputs / f"{hero}-blade.glb")
    lo, hi = v.min(axis=0), v.max(axis=0)
    scale = 1.02/(hi[2]-lo[2])
    save_coords(obj.data, (v-[np.median(v[:, 0]), np.median(v[:, 1]), lo[2]+.09/scale])*scale)
    obj.name = f"{hero}Katana"
    remove_parts(obj, lambda _i, _co: True)
    decimate(obj, 6500)
    color = obj.data.color_attributes.active_color
    tint = (.22, .40, .31, 1) if hero == "Mikhail" else (.38, .43, .45, 1)
    apply_ink(obj, ink_material("VAT_katana", tint, vertex_color=color.name if color else None))
    export_fbx(args.models / f"Weapon_{hero}Katana.fbx")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--inputs", type=Path, default=CACHE / "vat-triposr-out")
    parser.add_argument("--base", type=Path, default=CACHE / "anime_base/Base_Male.glb")
    parser.add_argument("--blends", type=Path, default=CACHE / "vat-trio-blend")
    parser.add_argument("--textures", type=Path, default=TEXTURES)
    parser.add_argument("--models", type=Path, default=MODELS)
    parser.add_argument("--master-rigs", type=Path, default=MASTER_RIGS)
    parser.add_argument("--character", "--hero", action="append", choices=HEROES)
    parser.add_argument("--skip-weapons", action="store_true")
    args = parser.parse_args(sys.argv[sys.argv.index("--")+1:] if "--" in sys.argv else [])
    for hero in args.character or HEROES:
        preset = args.master_rigs / f"VAT_Rig_{hero}.fbx"
        if not preset.is_file():
            parser.error(f"missing master preset: {preset}; see CHARACTER_PIPELINE.md")
    args.blends.mkdir(parents=True, exist_ok=True)
    args.models.mkdir(parents=True, exist_ok=True)
    for hero in args.character or HEROES:
        dress(hero, args)
        if not args.skip_weapons and hero != "Thomas":
            sword(hero, args)


if __name__ == "__main__":
    main()
