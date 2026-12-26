"""Grava os clipes no esqueleto mestre (um FBX por clipe) e gera prévias animadas.

blender -b --factory-startup --python-exit-code 1 --python Tools/blender/bake_animations.py -- [--renders DIR] [clipe ...]
"""
import argparse
import json
import sys
from pathlib import Path

import bpy
from mathutils import Vector

sys.path.insert(0, str(Path(__file__).resolve().parent))
import vat_animations as animations
import vat_skeleton_spec as spec
from generate_master_skeleton import (REPO, apply_pose, build_rig, figure, floor, reset, select_only, shoot, studio)

ANIMATIONS = REPO/"Assets/_Project/Art/Animations/Humanoid"
PREFIX = "VAT_HumanoidMasterRig@"
MANIFEST = REPO/"Assets/_Project/Data/Seed/animation_clips.json"


def bake(clip, poses):
    reset()
    preset = spec.DEFAULT_PRESET
    rig = build_rig(preset)
    scene = bpy.context.scene
    scene.render.fps, scene.frame_start, scene.frame_end = animations.FPS, 0, len(poses)-1
    rig.animation_data_create()
    rig.animation_data.action = bpy.data.actions.new(clip.name)
    previous = {}
    for frame, pose in enumerate(poses):
        apply_pose(rig, preset, pose)
        for bone in rig.pose.bones:
            if bone.name in previous:
                bone.rotation_quaternion.make_compatible(previous[bone.name])
            previous[bone.name] = bone.rotation_quaternion.copy()
            bone.keyframe_insert("rotation_quaternion", frame=frame, group=bone.name)
            bone.keyframe_insert("location", frame=frame, group=bone.name)
    # o FBX grava o quadro atual como pose dos nós: precisa ser a T-pose para o Avatar
    for bone in rig.pose.bones:
        bone.rotation_quaternion, bone.location = (1, 0, 0, 0), (0, 0, 0)
        bone.keyframe_insert("rotation_quaternion", frame=-1, group=bone.name)
        bone.keyframe_insert("location", frame=-1, group=bone.name)
    scene.frame_set(-1)
    select_only([rig])
    path = ANIMATIONS/f"{PREFIX}{clip.name}.fbx"
    path.parent.mkdir(parents=True, exist_ok=True)
    result = bpy.ops.export_scene.fbx(
        filepath=str(path), use_selection=True, object_types={"ARMATURE"}, axis_forward="-Z", axis_up="Y",
        apply_unit_scale=True, apply_scale_options="FBX_SCALE_UNITS", armature_nodetype="NULL",
        use_armature_deform_only=False, add_leaf_bones=False, bake_anim=True, bake_anim_use_all_bones=True,
        bake_anim_use_nla_strips=False, bake_anim_use_all_actions=False, bake_anim_force_startend_keying=True,
        bake_anim_simplify_factor=0)
    if "FINISHED" not in result or not path.is_file():
        raise RuntimeError(f"Falha ao exportar {path}")
    print(f"Exportado: {path.relative_to(REPO)} ({len(poses)} quadros)", flush=True)


def render(clip, poses, out):
    """Quadros alternados (15 fps) em 3/4; a montagem em WebP fica em assemble_previews.py."""
    reset()
    studio()
    floor()
    preset = spec.DEFAULT_PRESET
    rig, _ = figure(preset, poses[0])
    height = spec.PRESETS[preset][0]
    folder = out/clip.name
    folder.mkdir(parents=True, exist_ok=True)
    scene = bpy.context.scene
    if scene.render.engine == "CYCLES":
        scene.cycles.samples = 8
    count = len(poses)-1 if clip.loop else len(poses)
    for frame in range(0, count, 2):
        apply_pose(rig, preset, poses[frame])
        shoot(folder/f"{frame:03d}.png", Vector((0, 0, height*.56)), (-.75, -1, .16), height*1.45, 360, 400)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("clips", nargs="*")
    parser.add_argument("--renders", type=Path)
    parser.add_argument("--renders-only", action="store_true")
    args = parser.parse_args(sys.argv[sys.argv.index("--")+1:] if "--" in sys.argv else [])
    MANIFEST.write_text(json.dumps(animations.manifest(), indent=2)+"\n", encoding="utf-8")
    for name in args.clips or [clip.name for clip in animations.CLIPS]:
        clip = animations.CLIP[name]
        poses = animations.solve_clip(name)
        if not args.renders_only:
            bake(clip, poses)
        if args.renders:
            render(clip, poses, args.renders.resolve())


if __name__ == "__main__":
    main()
