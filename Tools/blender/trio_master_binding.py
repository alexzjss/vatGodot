"""Bind the assembled VRoid meshes to the VAT master preset."""

from math import radians

import bpy
from mathutils import Matrix, Quaternion, Vector


ARM_CHAIN = ("UpperArm", "LowerArm", "Hand")
LEG_CHAIN = ("UpperLeg", "LowerLeg", "Foot", "Toes")
FINGERS = ("Index", "Little", "Middle", "Ring", "Thumb")
PHALANGES = ("Proximal", "Intermediate", "Distal")


def bone_aliases():
    return {f"J_Bip_{side}_{finger}{i}": f"{finger}{segment}_{side}"
            for side in "LR" for finger in FINGERS for i, segment in enumerate(PHALANGES, 1)}


def a_pose(rig):
    bpy.context.view_layer.update()
    inverse = rig.matrix_world.inverted()
    for side, sign in (("L", 1), ("R", -1)):
        for segment, angle in (("UpperArm", 34), ("LowerArm", 6)):
            bone = rig.pose.bones[f"{segment}_{side}"]
            frame = bone.matrix.to_quaternion()
            axis = frame.inverted() @ (inverse.to_quaternion() @ Vector((0, sign, 0)))
            bone.rotation_mode = "QUATERNION"
            bone.rotation_quaternion = Quaternion(axis, radians(angle))
            bpy.context.view_layer.update()


def stretch(start, end, target, tip):
    source, dest = end-start, tip-target
    direction = source.normalized()
    matrix = Matrix.Identity(3)
    ratio = dest.length/source.length-1
    for r in range(3):
        for c in range(3):
            matrix[r][c] += direction[r]*direction[c]*ratio
    transform = (source.rotation_difference(dest).to_matrix() @ matrix).to_4x4()
    transform.translation = target-transform.to_3x3() @ start
    return transform


def smooth(value):
    t = min(max(value, 0.), 1.)
    return t*t*(3-2*t)


def bind_master(source, path):
    before = set(bpy.context.scene.objects)
    if bpy.ops.import_scene.fbx(filepath=str(path)) != {"FINISHED"}:
        raise RuntimeError(f"Cannot import master preset: {path}")
    imported = set(bpy.context.scene.objects)-before
    rig, = (obj for obj in imported if obj.type == "ARMATURE")
    for obj in imported-{rig}:
        bpy.data.objects.remove(obj, do_unlink=True)
    a_pose(rig)
    aliases = bone_aliases()
    bones = rig.pose.bones
    inv = rig.matrix_world.inverted()
    frame = inv @ source.matrix_world
    rest = source.data.bones
    segments = {}
    sleeves = {}
    trousers = {}
    for side in "LR":
        for chain in (ARM_CHAIN, LEG_CHAIN):
            for start, end in zip(chain, chain[1:]):
                a, b = [f"{item}_{side}" for item in (start, end)]
                segments[a] = stretch(frame @ rest[a].head_local, frame @ rest[b].head_local,
                                      bones[a].head, bones[b].head)
        shoulder, wrist = f"UpperArm_{side}", f"Hand_{side}"
        sleeves[side] = stretch(frame @ rest[shoulder].head_local, frame @ rest[wrist].head_local,
                                bones[shoulder].head, bones[wrist].head)
        hip, ankle = f"UpperLeg_{side}", f"Foot_{side}"
        trousers[side] = stretch(frame @ rest[hip].head_local, frame @ rest[ankle].head_local,
                                  bones[hip].head, bones[ankle].head)
    for side in "LR":
        name = f"Hand_{side}"
        start = frame @ rest[name].head_local
        middle = f"MiddleProximal_{side}"
        end = frame @ rest[f"J_Bip_{side}_Middle1"].head_local
        segments[name] = stretch(start, end, bones[name].head, bones[middle].head)
        for old, new in aliases.items():
            if new.endswith(f"_{side}"):
                segments[old] = segments[name]
    pose = {bone.name: bone.matrix @ bone.bone.matrix_local.inverted() for bone in bones}
    moves = {}
    head = Matrix.Translation(bones["Head"].head-frame @ rest["Head"].head_local)
    for bone in rest:
        name = aliases.get(bone.name, bone.name)
        if name in bones:
            transform = head if name.startswith("Eye_") else segments.get(
                bone.name, Matrix.Translation(bones[name].head-frame @ bone.head_local))
            moves[bone.name] = (name, transform)

    for mesh in list(source.children):
        if mesh.type != "MESH":
            continue
        costume = "_Costume" in mesh.name
        names = [group.name for group in mesh.vertex_groups]
        mapped = []
        for name in names:
            bone = rest.get(name)
            while bone and bone.name not in moves:
                bone = bone.parent
            if bone is None:
                raise ValueError(f"{mesh.name}: no master bone for {name}")
            mapped.append(moves[bone.name])
        layers = list(mesh.data.shape_keys.key_blocks) if mesh.data.shape_keys else []
        normals = [loop.vector.copy() for loop in mesh.data.corner_normals]
        normal_transforms = []
        weights = []
        for vertex in mesh.data.vertices:
            influences = [(mapped[g.group], g.weight) for g in vertex.groups if g.weight > 0]
            total = sum(w for _, w in influences)
            if not total:
                raise ValueError(f"{mesh.name}: unweighted vertex {vertex.index}")
            combined, skin = Matrix(((0,)*4,)*4), Matrix(((0,)*4,)*4)
            target_weights = {}
            for (name, move), weight in influences:
                w = weight/total
                combined += w*move
                skin += w*pose[name]
                target_weights[name] = target_weights.get(name, 0)+w
            if costume:
                x, _, z = frame @ vertex.co
                envelope = smooth((z-.72)/.25)
                neck_offset = bones["Neck"].head.z-(frame @ rest["Neck"].head_local).z
                torso = Matrix.Translation((0, 0, envelope*neck_offset))
                leg_blend = smooth((.88-z)/.43)
                lateral = smooth((x+.06)/.12)
                legs = trousers["L"]*lateral+trousers["R"]*(1-lateral)
                waist = Matrix.Translation(bones["Hips"].head-frame @ rest["Hips"].head_local)
                shape = waist*(1-leg_blend)+legs*leg_blend
                shoe = smooth((.16-z)/.095)
                combined = shape*(1-shoe)+combined*shoe
                combined = combined*(1-envelope)+torso*envelope
                sleeve_floor = .73+max(.28-abs(x), 0.)*1.9
                factor = smooth((abs(x)-.12)/.16)*smooth((z-sleeve_floor)/.115)
                side = "L" if x > 0 else "R"
                combined = combined*(1-factor)+sleeves[side]*factor
            transform = skin.inverted() @ combined @ frame
            normal_transforms.append(transform.to_3x3().inverted().transposed())
            weights.append(target_weights)
            vertex.co = transform @ vertex.co
            for layer in layers:
                layer.data[vertex.index].co = transform @ layer.data[vertex.index].co
        mesh.data.normals_split_custom_set([
            (normal_transforms[loop.vertex_index] @ normal).normalized()
            for loop, normal in zip(mesh.data.loops, normals)])
        mesh.vertex_groups.clear()
        groups = {}
        for index, influences in enumerate(weights):
            for name, weight in influences.items():
                if name not in groups:
                    groups[name] = mesh.vertex_groups.new(name=name)
                groups[name].add([index], weight, "REPLACE")
        mesh.parent = rig
        mesh.matrix_parent_inverse = Matrix.Identity(4)
        mesh.matrix_basis = Matrix.Identity(4)
        next(modifier for modifier in mesh.modifiers if modifier.type == "ARMATURE").object = rig
    bpy.data.objects.remove(source, do_unlink=True)
    return rig
