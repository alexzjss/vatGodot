"""Bake VAT's exported catalog to 30 fps Humanoid FBX clips and Unity import metadata."""

import argparse
import json
import math
from pathlib import Path
import sys
import uuid

import bpy
from mathutils import Matrix, Quaternion, Vector

FPS = 30
UP = Vector((0, 0, 1))
FORWARD = Vector((0, -1, 0))
RIGHT = Vector((1, 0, 0))
RAD = math.radians

SPINE = (
    ("Root", None, (0, 0, 0), (0, 0, .18), None),
    ("Hips", "Root", (0, 0, .94), (0, 0, 1.045), "Hips"),
    ("Spine", "Hips", (0, 0, 1.045), (0, 0, 1.205), "Spine"),
    ("Chest", "Spine", (0, 0, 1.205), (0, 0, 1.335), "Chest"),
    ("UpperChest", "Chest", (0, 0, 1.335), (0, 0, 1.445), "UpperChest"),
    ("Neck", "UpperChest", (0, 0, 1.445), (0, 0, 1.555), "Neck"),
    ("Head", "Neck", (0, 0, 1.555), (0, -.015, 1.765), "Head"),
)


def limbs(side, sign, human_side):
    shoulder, elbow, wrist = [(sign * x, 0, 1.408) for x in (.189, .475, .734)]
    hip = (sign * .102, 0, .94)
    knee = (sign * .102, -.009, .51)
    ankle = (sign * .102, 0, .092)
    toe = (sign * .102, -.155, .039)
    return (
        ("Shoulder", "UpperChest", (0, 0, 1.408), shoulder, "Shoulder"),
        ("UpperArm", "Shoulder", shoulder, elbow, "UpperArm"),
        ("LowerArm", "UpperArm", elbow, wrist, "LowerArm"),
        ("Hand", "LowerArm", wrist, (sign * .83, 0, 1.408), "Hand"),
        ("UpperLeg", "Hips", hip, knee, "UpperLeg"),
        ("LowerLeg", "UpperLeg", knee, ankle, "LowerLeg"),
        ("Foot", "LowerLeg", ankle, toe, "Foot"),
        ("Toes", "Foot", toe, (sign * .102, -.222, .039), "Toes"),
    ), side, human_side


BONES = list(SPINE)
for specs, side, human_side in [limbs("L", 1, "Left"), limbs("R", -1, "Right")]:
    for name, parent, head, tail, human in specs:
        BONES.append((name + "_" + side, parent if parent in ("Hips", "UpperChest") else parent + "_" + side,
                      head, tail, human_side + human))
BONE_NAMES = frozenset(b[0] for b in BONES)
PARENTS = {name: parent for name, parent, *_ in BONES}
GUID_NAMESPACE = uuid.UUID("faf04ed2-359b-4fa1-a859-1668eadc1785")


def clamp(value, low=0, high=1):
    return min(high, max(low, value))


def smooth(value):
    t = clamp(value)
    return t * t * (3 - 2 * t)


def sample(spec, seconds):
    progress = clamp(seconds / spec["totalDurationSeconds"])
    keys = spec["keyframes"]["keyframes"]
    for a, b in zip(keys, keys[1:]):
        if progress <= b["timeNormalized"]:
            t = smooth((progress - a["timeNormalized"]) / (b["timeNormalized"] - a["timeNormalized"]))
            return {key: start + (b["pose"][key] - start) * t for key, start in a["pose"].items()}
    return keys[-1]["pose"]


def root_at(spec, seconds):
    phase = spec["phases"][1]
    u = clamp((seconds - phase["startSeconds"]) / phase["durationSeconds"])
    root = spec["rootMotion"]
    h = (1 if u >= .5 else 0) if root["teleportsOrBlinks"] else smooth(u)
    return Vector((root["lateralMeters"] * h, -root["forwardMeters"] * h, root["verticalMeters"] * 4 * u * (1 - u)))


def build_rig():
    armature = bpy.data.armatures.new("VAT_Humanoid_Master")
    rig = bpy.data.objects.new("VAT_Humanoid_Master", armature)
    bpy.context.collection.objects.link(rig)
    bpy.context.view_layer.objects.active = rig
    rig.select_set(True)
    bpy.ops.object.mode_set(mode="EDIT")
    for name, parent, head, tail, _ in BONES:
        bone = armature.edit_bones.new(name)
        bone.head = head
        bone.tail = tail
        bone.use_deform = name != "Root"
        if parent:
            bone.parent = armature.edit_bones[parent]
    bpy.ops.object.mode_set(mode="OBJECT")
    for bone in rig.pose.bones:
        bone.rotation_mode = "QUATERNION"
    return rig


def basis(direction, roll_axis):
    y = direction.normalized()
    z = roll_axis - y * y.dot(roll_axis)
    if z.length_squared < 1e-8:
        alternate = UP if abs(y.z) < .9 else RIGHT
        z = alternate - y * y.dot(alternate)
    z.normalize()
    return Matrix((y.cross(z), y, z)).transposed().to_quaternion()


def sagittal(pitch):
    return FORWARD * math.sin(pitch) - UP * math.cos(pitch)


def solve_leg(hip, ankle, bend, upper_length, lower_length):
    aim = ankle - hip
    direction = aim.normalized()
    bend = bend - direction * direction.dot(bend)
    if bend.length_squared < 1e-8:
        bend = UP - direction * direction.dot(UP)
    bend.normalize()
    shortest = math.sqrt(upper_length ** 2 + lower_length ** 2 + 2 * upper_length * lower_length * math.cos(RAD(136)))
    distance = clamp(aim.length, shortest, upper_length + lower_length - .005)
    projection = (distance ** 2 + upper_length ** 2 - lower_length ** 2) / (2 * distance)
    height = math.sqrt(max(0, upper_length ** 2 - projection ** 2))
    return hip + direction * projection + bend * height, hip + direction * distance


def planted_target(spec, side, root):
    left = side == "L"
    base = Vector((.142 if left else -.142, -.18 if left else .15, .092))
    travel = Vector((root.x, root.y, 0))
    step_meters = travel.length
    final = math.hypot(spec["rootMotion"]["forwardMeters"], spec["rootMotion"]["lateralMeters"])
    if spec["rootMotion"]["teleportsOrBlinks"] or final < .46 or step_meters < .001:
        return base, 0
    stride = 1.15
    phase = (step_meters / stride + (0 if left else .5)) % 1
    if phase < .60:
        longitudinal = (.30 - phase) * stride
        lift = 0
        toe_off = 16 * smooth((phase - .45) / .15)
    else:
        t = (phase - .60) / .40
        longitudinal = (-.30 + .60 * smooth(t)) * stride
        lift = .18 * math.sin(math.pi * t)
        toe_off = 16 * math.cos(math.pi * t)
    blend = smooth(min(step_meters, final - step_meters) / .20)
    return base + travel.normalized() * longitudinal * blend + UP * lift * blend, toe_off * blend


def pose_frame(rig, rest, previous, spec, seconds):
    p = sample(spec, seconds)
    travel = root_at(spec, seconds)
    root_rest = rest["Root"]
    rig.pose.bones["Root"].location = root_rest.inverted() @ travel
    phase = spec["phases"][1]
    progress = clamp((seconds - phase["startSeconds"]) / phase["durationSeconds"])
    reach = math.sin(math.pi * progress)
    spin = spec["id"] in ("spin", "corrente_de_vento", "enbu", "forma_prateada_soco_de_tornado")
    spin_angle = (2 * math.pi * smooth(progress)) if spin else 0
    hip_turn = Quaternion(UP, spin_angle - RAD(p["spineYaw"] * .32))
    hip_lean = Quaternion(RIGHT, RAD(p["spinePitch"] * .12))
    hip_rotation = hip_turn @ hip_lean
    lateral = p["hipsOffsetX"] * .72
    knee_load = (p["leftKneeFlex"] + p["rightKneeFlex"]) / 2
    vertical = p["hipsOffsetY"] * .83 - .045 * smooth((knee_load - 20) / 55)
    forward = p["hipsOffsetZ"] * .55
    pelvis = Vector((lateral, -forward, .94 + vertical))
    rig.pose.bones["Hips"].location = rest["Hips"].inverted() @ (pelvis - Vector((0, 0, .94)))
    world = {"Root": root_rest}

    def set_frame(name, desired):
        rest_parent = rest[PARENTS[name]]
        parent = world[PARENTS[name]]
        relative = rest_parent.inverted() @ rest[name]
        quat = (parent @ relative).inverted() @ desired
        quat.normalize()
        if name in previous and previous[name].dot(quat) < 0:
            quat.negate()
        previous[name] = quat.copy()
        rig.pose.bones[name].rotation_quaternion = quat
        world[name] = desired

    set_frame("Hips", hip_rotation @ rest["Hips"])
    torso = hip_rotation
    for name, pitch_weight, twist_weight in (("Spine", .33, .24), ("Chest", .34, .25), ("UpperChest", .21, .19)):
        torso = torso @ Quaternion(UP, -RAD(p["spineYaw"] * twist_weight)) @ Quaternion(RIGHT, RAD(p["spinePitch"] * pitch_weight))
        set_frame(name, torso @ rest[name])
    neck = torso @ Quaternion(RIGHT, -RAD(p["spinePitch"] * .27))
    set_frame("Neck", neck @ rest["Neck"])
    head = neck @ Quaternion(UP, RAD(p["spineYaw"] * .17))
    set_frame("Head", head @ rest["Head"])

    for side, sign, anat in (("L", 1, "left"), ("R", -1, "right")):
        shoulder = torso @ Quaternion(FORWARD, sign * RAD(clamp(p[anat + "ShoulderRoll"] * .14, -4, 12)))
        set_frame("Shoulder_" + side, shoulder @ rest["Shoulder_" + side])
        pitch = RAD(p[anat + "ShoulderPitch"])
        roll = RAD(p[anat + "ShoulderRoll"] * .54)
        upper_dir = shoulder @ (sagittal(pitch) * math.cos(roll) + RIGHT * (sign * math.sin(roll)))
        bend_axis = shoulder @ (FORWARD * math.cos(pitch) + UP * math.sin(pitch))
        normal = upper_dir.cross(bend_axis).normalized()
        flexion = RAD(p[anat + "ElbowFlex"])
        fore_dir = upper_dir * math.cos(flexion) + bend_axis * math.sin(flexion)
        set_frame("UpperArm_" + side, basis(upper_dir, normal * sign))
        twist = RAD(clamp(p[anat + "WristTwist"] * .65, -42, 42))
        fore_basis = basis(fore_dir, Quaternion(fore_dir, twist * sign) @ (normal * sign))
        set_frame("LowerArm_" + side, fore_basis)
        grip = RAD(clamp(p["weaponAngle"] * .09 * sign, -12, 12))
        set_frame("Hand_" + side, fore_basis @ Quaternion(RIGHT, grip))

        hip = pelvis + hip_rotation @ Vector((sign * .102, 0, 0))
        thigh = rig.data.bones["UpperLeg_" + side].length
        shin = rig.data.bones["LowerLeg_" + side].length
        hip_pitch = RAD(p[anat + "HipPitch"])
        knee = RAD(p[anat + "KneeFlex"])
        fk = hip + hip_turn @ (sagittal(hip_pitch) * thigh + sagittal(hip_pitch - knee) * shin)
        target, toe_off = planted_target(spec, side, travel)
        turn = hip_turn if spin else Quaternion(UP, -RAD(p["spineYaw"] * .15))
        target = turn @ target
        kicking = smooth((p[anat + "HipPitch"] - 49) / 27) if spec["id"] == "chute_doentio" else 0
        airborne = max(kicking, smooth(travel.z / .21))
        target = target.lerp(fk, airborne)
        knee_dir = hip_turn @ FORWARD
        knee_pos, ankle_pos = solve_leg(hip, target, knee_dir, thigh, shin)
        upper = knee_pos - hip
        lower = ankle_pos - knee_pos
        normal = upper.cross(lower).normalized()
        if normal.length_squared < 1e-8:
            normal = hip_turn @ RIGHT
        # Match the master rest axes so a reimported clip can use Humanoid retargeting.
        set_frame("UpperLeg_" + side, basis(upper, normal.cross(upper)))
        set_frame("LowerLeg_" + side, basis(lower, normal.cross(lower)))
        foot_name, shin_name, toe_name = ("Foot_" + side, "LowerLeg_" + side, "Toes_" + side)
        grounded = turn @ Quaternion(RIGHT, RAD(toe_off)) @ rest[foot_name]
        shin_frame = world[shin_name] @ rest[shin_name].inverted()
        ankle_pitch = RAD(p[anat + "AnklePitch"] + min(knee * 5, 9) * reach)
        in_air = shin_frame @ Quaternion(RIGHT, ankle_pitch) @ rest[foot_name]
        foot_frame = grounded.slerp(in_air, airborne)
        set_frame(foot_name, foot_frame)
        toe_rotation = Quaternion(RIGHT, RAD(-toe_off * .50 * (1 - airborne)))
        set_frame(toe_name, foot_frame @ rest[foot_name].inverted() @ toe_rotation @ rest[toe_name])


def bake(rig, spec):
    rig.animation_data_create()
    if rig.animation_data.action:
        old_action = rig.animation_data.action
        rig.animation_data.action = None
        bpy.data.actions.remove(old_action)
    action = bpy.data.actions.new(spec["id"])
    rig.animation_data.action = action
    scene = bpy.context.scene
    scene.name = spec["id"]
    scene.render.fps = FPS
    scene.frame_start = 1
    scene.frame_end = 1 + math.ceil(spec["totalDurationSeconds"] * FPS)
    rest = {bone.name: bone.matrix_local.to_quaternion() for bone in rig.data.bones}
    previous = {}
    for frame in range(scene.frame_start, scene.frame_end + 1):
        seconds = min(spec["totalDurationSeconds"], (frame - 1) / FPS)
        pose_frame(rig, rest, previous, spec, seconds)
        for bone in rig.pose.bones:
            if bone.name in ("Root", "Hips"):
                bone.keyframe_insert("location", frame=frame, group=bone.name)
            if bone.name != "Root":
                bone.keyframe_insert("rotation_quaternion", frame=frame, group=bone.name)
    for curve in action.fcurves:
        for key in curve.keyframe_points:
            key.interpolation = "LINEAR"
    scene.frame_set(scene.frame_start)


def unity_meta(path, spec, end_frame):
    guid = uuid.uuid5(GUID_NAMESPACE, spec["id"]).hex
    mapping = "".join(
        f"    - boneName: {name}\n      humanName: {human}\n      limit:\n"
        "        min: {x: 0, y: 0, z: 0}\n        max: {x: 0, y: 0, z: 0}\n"
        "        value: {x: 0, y: 0, z: 0}\n        length: 0\n        modified: 0\n"
        for name, _, _, _, human in BONES if human
    )
    path.write_text(f"""fileFormatVersion: 2
guid: {guid}
ModelImporter:
  serializedVersion: 22200
  internalIDToNameTable: []
  externalObjects: {{}}
  materials:
    materialImportMode: 0
  animations:
    optimizeGameObjects: 0
    animationCompression: 0
    isReadable: 0
    clipAnimations:
    - serializedVersion: 16
      name: {spec["id"]}
      takeName: {spec["id"]}
      firstFrame: 0
      lastFrame: {end_frame}
      loopTime: 0
      loopBlend: 0
      keepOriginalOrientation: 1
      keepOriginalPositionY: 1
      keepOriginalPositionXZ: 1
      lockRootRotation: 0
      lockRootHeightY: 0
      lockRootPositionXZ: 0
      heightFromFeet: 0
  meshes:
    globalScale: 1
    useFileScale: 1
    preserveHierarchy: 1
  importAnimation: 1
  humanDescription:
    serializedVersion: 3
    human:
{mapping}    skeleton: []
    armTwist: 0.5
    foreArmTwist: 0.5
    upperLegTwist: 0.5
    legTwist: 0.5
    armStretch: 0.05
    legStretch: 0.05
    feetSpacing: 0
    globalScale: 1
    hasTranslationDoF: 0
    hasExtraRoot: 1
    skeletonHasParents: 1
  lastHumanDescriptionAvatarSource: {{instanceID: 0}}
  animationType: 3
  avatarSetup: 1
  autoGenerateAvatarMappingIfUnspecified: 0
""", encoding="utf-8")


def read_catalog(path):
    catalog = json.loads(path.read_text(encoding="utf-8"))
    if len(catalog) != 56 or len({s["id"] for s in catalog}) != 56:
        raise ValueError("O catálogo precisa fornecer as 56 habilidades únicas.")
    return catalog


def script_args(parser):
    return parser.parse_args(sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else [])


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("catalog", type=Path)
    parser.add_argument("output", type=Path)
    args = script_args(parser)
    catalog = read_catalog(args.catalog)
    args.output.mkdir(parents=True, exist_ok=True)

    bpy.ops.wm.read_factory_settings(use_empty=True)
    rig = build_rig()
    for spec in catalog:
        bake(rig, spec)
        path = args.output / (spec["id"] + ".fbx")
        result = bpy.ops.export_scene.fbx(
            filepath=str(path), object_types={"ARMATURE"}, use_selection=True, add_leaf_bones=False,
            axis_forward="-Z", axis_up="Y", apply_unit_scale=True, apply_scale_options="FBX_SCALE_UNITS",
            armature_nodetype="NULL", bake_anim=True, bake_anim_use_nla_strips=False,
            bake_anim_use_all_actions=False, bake_anim_force_startend_keying=True, bake_anim_simplify_factor=0,
            use_metadata=False,
        )
        if "FINISHED" not in result or not path.stat().st_size:
            raise RuntimeError("Falha ao exportar " + str(path))
        unity_meta(path.with_suffix(".fbx.meta"), spec, bpy.context.scene.frame_end - 1)
    print(f"Exportação: {len(catalog)} FBXs Humanoid, {len(BONES)} ossos por clipe, {FPS} fps.")


if __name__ == "__main__":
    main()
