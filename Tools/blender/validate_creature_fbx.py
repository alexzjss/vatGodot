"""Check the anatomical rig and evaluated skin of exported campaign creatures."""

import argparse
from math import isfinite
from pathlib import Path
import sys

import bpy
import numpy as np

sys.path.insert(0, str(Path(__file__).resolve().parent))
from campaign_creature_rigs import BIPEDS, CREATURES, hierarchy


def validate(path):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.fbx(filepath=str(path))
    rigs = [o for o in bpy.context.scene.objects if o.type == "ARMATURE"]
    meshes = [o for o in bpy.context.scene.objects if o.type == "MESH"]
    if len(rigs) != 1 or not meshes:
        return [f"expected one armature and skinned meshes, got {len(rigs)} and {len(meshes)}"]
    errors = []
    rig = rigs[0]
    kind = CREATURES[path.stem]
    expected = hierarchy(kind)
    actual = {bone.name: bone.parent.name if bone.parent else None for bone in rig.data.bones}
    if actual != expected:
        errors.append(f"incorrect hierarchy: {actual.items() ^ expected.items()}")
    for bone in rig.data.bones:
        if bone.length <= .0001 or not all(isfinite(x) for row in bone.matrix_local for x in row):
            errors.append(f"{bone.name}: non-finite or zero-length bind transform")
    used = set()
    for obj in meshes:
        candidates = [m for m in obj.modifiers if m.type == "ARMATURE"]
        if len(candidates) != 1 or candidates[0].object != rig:
            errors.append(f"{obj.name}: incorrect armature modifier")
        names = {g.index:g.name for g in obj.vertex_groups}
        for vertex in obj.data.vertices:
            weights = [(names.get(g.group),g.weight) for g in vertex.groups if g.weight != 0]
            if not weights or len(weights) > 4 or any(
                name not in expected or not isfinite(w) or w <= 0 for name,w in weights
            ) or abs(sum(w for _,w in weights)-1) > .002:
                errors.append(f"{obj.name}: invalid weights at vertex {vertex.index}")
                break
            used.update(name for name,_ in weights)
    missing = expected.keys() - used - {"Root", "Socket_Rider"}
    if missing:
        errors.append(f"unweighted anatomical bones: {sorted(missing)}")
    if errors:
        return errors

    rest = {}
    profiles = [
        {},
        {"Spine": .18, "Neck": -.29, "Jaw": .24, "Tail_1": .29,
         **({"LowerArm_L": .47, "LowerLeg_R": -.35} if kind in BIPEDS else
            {"ForeUpper_L": .38, "HindLower_R": -.36, "WingElbow_L": .27})},
        {"Chest": -.19, "Head": .28, "Tail_2": -.24,
         **({"UpperArm_R": -.31, "UpperLeg_L": .32} if kind in BIPEDS else
            {"ForeLower_R": -.45, "Hock_L": .37, "WingWrist_R": -.30})},
    ]
    for index, profile in enumerate(profiles):
        for bone in rig.pose.bones:
            bone.rotation_mode = "XYZ"
            bone.rotation_euler = (profile.get(bone.name,0.), 0., profile.get(bone.name,0.)*.31)
        bpy.context.view_layer.update()
        graph = bpy.context.evaluated_depsgraph_get()
        movement = False
        for obj in meshes:
            evaluated = obj.evaluated_get(graph)
            coords = np.empty(3*len(evaluated.data.vertices),dtype=np.float32)
            evaluated.data.vertices.foreach_get("co",coords)
            if coords.size != 3*len(obj.data.vertices) or not np.isfinite(coords).all():
                errors.append(f"{obj.name}: invalid evaluated vertices in pose {index}")
                continue
            if index == 0:
                rest[obj.name] = coords
            elif obj.name in rest:
                movement |= bool(np.max(np.abs(coords-rest[obj.name])) > .0001)
        if index and not movement:
            errors.append(f"pose {index}: skin does not move")
    if not errors:
        print(f"[OK] {path.name}: {len(expected)} ossos anatômicos, {len(meshes)} malhas com pesos, "
              f"{len(profiles)} poses finitas, 0 erros", flush=True)
    return errors


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("fbx",type=Path,nargs="+")
    args = parser.parse_args(sys.argv[sys.argv.index("--")+1:] if "--" in sys.argv else [])
    failed = 0
    for path in args.fbx:
        if not path.is_file() or path.stem not in CREATURES:
            parser.error(f"Expected an existing campaign creature FBX: {path}")
        errors = validate(path)
        if errors:
            print(f"[FALHOU] {path.name}: {len(errors)} erro(s)", flush=True)
            for error in errors:
                print(f"  {error}", flush=True)
            failed += 1
    print(f"Arquivos: {len(args.fbx)}, com erro: {failed}", flush=True)
    sys.exit(bool(failed))
