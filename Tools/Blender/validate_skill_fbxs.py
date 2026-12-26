"""Reimport and check every VAT skill FBX in Blender."""

import argparse
import math
from pathlib import Path
import sys

sys.path.insert(0, str(Path(__file__).resolve().parent))

import bpy
from mathutils import Vector

from generate_skill_animations import BONE_NAMES, FPS, PARENTS, read_catalog, root_at, sample, script_args


def require(condition, message):
    if not condition:
        raise ValueError(message)


def import_clip(path):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.context.scene.render.fps = FPS
    status = bpy.ops.import_scene.fbx(filepath=str(path), use_anim=True)
    rigs = [obj for obj in bpy.context.scene.objects if obj.type == "ARMATURE"]
    require("FINISHED" in status and len(rigs) == 1, "deve conter exatamente uma armadura")
    rig = rigs[0]
    require(set(rig.data.bones.keys()) == BONE_NAMES, "nomes de ossos não correspondem ao mestre")
    for bone in rig.data.bones:
        require((bone.parent.name if bone.parent else None) == PARENTS[bone.name], "hierarquia: " + bone.name)
    require(rig.animation_data is not None and rig.animation_data.action is not None, "ação ausente")
    return rig, rig.animation_data.action


def angle(a, b):
    return math.degrees(a.angle(b))


def within(value, expected, tolerance, label):
    require(abs(value - expected) <= tolerance, f"{label}: {value:.3f} (esperado {expected:.3f} ± {tolerance:.3f})")


def validate(path, spec):
    require(path.stat().st_size > 0, "FBX vazio")
    rig, action = import_clip(path)
    require(all(len(c.keyframe_points) > 1 for c in action.fcurves) and len(action.fcurves) > 23,
            "ação sem curvas animadas suficientes")
    require(all(math.isfinite(v) for c in action.fcurves for k in c.keyframe_points for v in k.co),
            "valores não finitos nas curvas")
    start, end = [round(f) for f in action.frame_range]
    require(end - start == math.ceil(spec["totalDurationSeconds"] * FPS), "duração diferente da esperada")
    baseline = None
    for frame in range(start, end + 1):
        bpy.context.scene.frame_set(frame)
        seconds = min(spec["totalDurationSeconds"], (frame - start) / FPS)
        pose = sample(spec, seconds)
        bones = rig.pose.bones
        require(all(math.isfinite(v) for bone in bones for row in bone.matrix for v in row),
                "matriz não finita")
        root = rig.matrix_world @ bones["Root"].head
        if baseline is None:
            baseline = root.copy()
        within((root - baseline - root_at(spec, seconds)).length, 0, .004, "deslocamento de raiz")
        for side, prefix in (("L", "left"), ("R", "right")):
            def direction(name):
                bone = bones[f"{name}_{side}"]
                return bone.tail - bone.head

            elbow = angle(direction("UpperArm"), direction("LowerArm"))
            within(elbow, pose[prefix + "ElbowFlex"], .5, "flexão do cotovelo " + side)
            require(elbow <= 145.5, "cotovelo fora do limite")
            wrist = angle(direction("LowerArm"), direction("Hand"))
            require(wrist <= 12.5, f"punho fora do limite: {wrist:.2f}")
            knee = angle(direction("UpperLeg"), direction("LowerLeg"))
            require(0 <= knee <= 140, f"joelho fora do limite: {knee:.2f}")
            foot = bones["Foot_" + side]
            toe = bones["Toes_" + side]
            for marker in (foot.head, foot.tail, toe.tail):
                point = rig.matrix_world @ marker
                require(point.z >= -.045, f"pé atravessa o piso: {point.z:.3f} m")
            for name in ("Spine", "Chest", "UpperChest", "Hand_" + side, "Foot_" + side):
                bone = bones[name]
                relative_rest = bone.parent.bone.matrix_local.inverted() @ bone.bone.matrix_local
                relative_pose = bone.parent.matrix.inverted() @ bone.matrix
                delta = (relative_rest.inverted() @ relative_pose).to_quaternion()
                delta_angle = math.degrees(delta.angle)
                limit = 72 if name.startswith("Foot_") else 30
                require(min(delta_angle, 360 - delta_angle) <= limit,
                        f"{name}: rotação local acima de {limit}° ({delta_angle:.1f})")
    return end - start + 1


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("catalog", type=Path)
    parser.add_argument("folder", type=Path)
    args = script_args(parser)
    catalog = read_catalog(args.catalog)
    expected = {spec["id"] + ".fbx" for spec in catalog}
    actual = {path.name for path in args.folder.glob("*.fbx")}
    require(actual == expected, f"Arquivos faltando: {expected - actual}; extras: {actual - expected}.")
    failures = []
    checked = 0
    for spec in catalog:
        try:
            checked += validate(args.folder / (spec["id"] + ".fbx"), spec)
        except (ValueError, OSError) as error:
            failures.append(f'{spec["id"]}: {error}')
    for failure in failures:
        print("FALHA:", failure)
    print(f"Validação Blender: {len(catalog) - len(failures)}/{len(catalog)} FBXs válidos; "
          f"{len(BONE_NAMES)} ossos, {checked} quadros verificados; {len(failures)} falhas.")
    require(not failures, "Validação FBX falhou.")


if __name__ == "__main__":
    main()
