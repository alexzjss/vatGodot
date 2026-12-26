"""Valida o esqueleto mestre e os FBXs existentes em poses extremas.

blender --background --factory-startup --python-exit-code 1 \
  --python Tools/blender/validate_skeleton.py -- [--report relatorio.json] [fbx ...]
"""
import argparse
import json
import sys
from math import acos, degrees, isfinite
from pathlib import Path

import bpy
from mathutils import Euler, Matrix, Vector

sys.path.insert(0, str(Path(__file__).resolve().parent))
import vat_animations as animations
import vat_skeleton_spec as spec
from generate_master_skeleton import REPO, RIGGING, bl, bl_quat

MODELS = REPO/"Assets/_Project/Art/Models"
ANIMATIONS = REPO/"Assets/_Project/Art/Animations"
UNRIGGED = ("Weapon_", "Accessory_")
HELD_PROPS = {
    "musashi": "UnsheathedKatana", "mizu": "Mizurehai", "snape": "BoneCane",
    "newt": "Briefcase", "seraphine": "GlacialGreatsword",
}
REQUIRED = ["Hips", "Spine", "Head"]+[f"{b}_{s}" for b in ("UpperArm", "LowerArm", "Hand", "UpperLeg",
                                                          "LowerLeg", "Foot") for s in "LR"]
ALIASES = {"Spine1": "Chest", "Spine2": "UpperChest", "LeftEye": "Eye_L", "RightEye": "Eye_R"}
for _side, _prefix in (("L", "Left"), ("R", "Right")):
    for _mixamo, _name in (("Shoulder", "Shoulder"), ("Arm", "UpperArm"), ("ForeArm", "LowerArm"), ("Hand", "Hand"),
                           ("UpLeg", "UpperLeg"), ("Leg", "LowerLeg"), ("Foot", "Foot"), ("ToeBase", "Toes")):
        ALIASES[_prefix+_mixamo] = f"{_name}_{_side}"
    for _finger in spec.FINGERS:
        for _i, _phalanx in enumerate(spec.PHALANGES):
            _source = "Pinky" if _finger == "Little" else _finger
            ALIASES[f"{_prefix}Hand{_source}{_i+1}"] = f"{_finger}{_phalanx}_{_side}"
    for _legacy in ("Shoulder", "UpperArm", "LowerArm", "Hand", "UpperLeg", "LowerLeg", "Foot"):
        ALIASES[f"{_legacy}.{_side}"] = f"{_legacy}_{_side}"
    ALIASES[f"Toe.{_side}"] = f"Toes_{_side}"

PARENTS = dict(spec.BONES)
MASTER_SOCKETS = [s[0] for s in spec.SOCKETS]


def resolve(name):
    name = name.split(":")[-1]
    return name if name in PARENTS else ALIASES.get(name)


def unity(v):
    return (-v[0], v[2], -v[1])


def unity_quat(q):
    return (q.x, -q.z, q.y, q.w)


def angle_between(a, b):
    a, b = Vector(a).normalized(), Vector(b).normalized()
    return degrees(acos(max(-1, min(1, a.dot(b)))))


def mirrored(pose):
    """Pose espelhada: troca os lados e inverte yaw/roll dos ossos centrais."""
    angles = {}
    for name, (pitch, yaw, roll) in pose["angles"].items():
        if name.endswith(("_L", "_R")):
            angles[name[:-1]+("R" if name[-1] == "L" else "L")] = (pitch, yaw, roll)
        else:
            angles[name] = (pitch, -yaw, -roll)
    x, y, z = pose.get("hips", (0, 0, 0))
    return {"angles": angles, "hips": (-x, y, z)}


class Report:
    def __init__(self, path):
        self.path, self.errors, self.warnings, self.checks = path, [], [], {}

    def check(self, label, ok, detail=""):
        self.checks[label] = self.checks.get(label, 0)+1
        if not ok:
            self.errors.append(f"{label}: {detail}")

    def data(self):
        return {"file": str(self.path.relative_to(REPO) if self.path.is_relative_to(REPO) else self.path),
                "errors": self.errors, "warnings": self.warnings, "checks": self.checks}


class Rig:
    """Armadura importada, posta em T-pose e posada a partir dos ângulos da especificação."""

    def __init__(self, obj):
        self.obj = obj
        self.world = obj.matrix_world.copy()
        self.world_rotation = self.world.to_quaternion()
        self.order = []
        pending = [b for b in obj.data.bones if not b.parent]
        while pending:
            bone = pending.pop(0)
            self.order.append(bone)
            pending.extend(bone.children)
        self.bones = {}
        for bone in self.order:
            name = resolve(bone.name)
            if name and name not in self.bones:
                self.bones[name] = bone
        self.sockets = {b.name: b for b in self.order if b.name.startswith("Socket_")}
        self.corrections = self.t_pose_corrections()

    def head(self, bone):
        return self.world @ bone.head_local

    def rest_rotation(self, bone):
        return self.world_rotation @ bone.matrix_local.to_quaternion()

    def t_pose_corrections(self):
        canonical = {bone.name: name for name, bone in self.bones.items()}
        result = {}
        for bone in self.order:
            inherited = result.get(bone.parent.name) if bone.parent else None
            correction = inherited.copy() if inherited else Matrix.Identity(3).to_quaternion()
            name = canonical.get(bone.name, "")
            child = self.bones.get(spec.primary_child(name)) if name else None
            if child and name.endswith(("_L", "_R")) and not name.startswith(("Shoulder", "Foot")):
                current = correction @ (self.head(child)-self.head(bone))
                target = bl(spec.frame(name)[0])
                correction = current.rotation_difference(target) @ correction
            result[bone.name] = correction
        return result

    def apply(self, preset, pose):
        _, rotation = spec.forward_kinematics(preset, pose)
        canonical = {bone.name: name for name, bone in self.bones.items()}
        hips = bl(pose.get("hips", (0, 0, 0)))
        solved = {}
        for bone in self.order:
            rest = bone.matrix_local
            if bone.parent:
                relative = bone.parent.matrix_local.inverted() @ rest
                carried = solved[bone.parent.name] @ relative
            else:
                relative, carried = rest, rest.copy()
            target = carried
            name = canonical.get(bone.name)
            if name:
                world = bl_quat(rotation[name]) @ self.corrections[bone.name] @ self.rest_rotation(bone)
                position = carried.translation
                if name == "Hips":
                    position = position+self.world.inverted().to_3x3() @ hips
                scale = carried.to_scale()
                target = Matrix.Translation(position) @ (self.world_rotation.inverted() @ world).to_matrix().to_4x4() \
                    @ Matrix.Diagonal((*scale, 1))
            basis = relative.inverted() @ (solved[bone.parent.name].inverted() @ target if bone.parent else target)
            self.obj.pose.bones[bone.name].matrix_basis = basis
            solved[bone.name] = target
        bpy.context.view_layer.update()

    def position(self, bone_name):
        return self.world @ self.obj.pose.bones[bone_name].head

    def deltas(self, rotation):
        """Rotações delta (espaço Unity) lidas de volta da armadura avaliada."""
        result = {}
        for name, bone in self.bones.items():
            matrix = self.world @ self.obj.pose.bones[bone.name].matrix
            delta = matrix.to_quaternion() @ (self.corrections[bone.name] @ self.rest_rotation(bone)).inverted()
            result[name] = unity_quat(delta)
        local = {}
        for name in result:
            parent = PARENTS[name]
            reference = result.get(parent, rotation.get(parent, (0, 0, 0, 1)))
            local[name] = spec.qmul(spec.qinv(reference), result[name])
        return result, local


def violations(local, tolerance=.6):
    found = []
    for name, delta in local.items():
        limits = spec.limits_for(name)
        if not limits:
            continue
        angles = spec.decompose(name, delta)
        for axis, value, (low, high) in zip(("pitch", "yaw", "roll"), angles, limits):
            if not low-tolerance <= value <= high+tolerance:
                found.append(f"{name} {axis} {value:.1f}° fora de [{low}, {high}]")
    return found


def meshes_finite(held_prop=None):
    graph = bpy.context.evaluated_depsgraph_get()
    lowest = None
    for obj in bpy.context.scene.objects:
        if obj.type != "MESH":
            continue
        evaluated = obj.evaluated_get(graph)
        mesh = evaluated.to_mesh()
        for vertex in mesh.vertices:
            point = evaluated.matrix_world @ vertex.co
            if not all(isfinite(v) for v in point):
                evaluated.to_mesh_clear()
                return False, lowest
            if obj.name != held_prop:
                lowest = point.z if lowest is None else min(lowest, point.z)
        evaluated.to_mesh_clear()
    return True, lowest


def check_structure(rig, report, preset, master):
    for bone in rig.order:
        values = [v for row in bone.matrix_local for v in row]
        report.check("zero NaN (repouso)", all(isfinite(v) for v in values), bone.name)
    names = [resolve(b.name) for b in rig.order if resolve(b.name)]
    report.check("sem ossos duplicados", len(names) == len(set(names)), sorted({n for n in names if names.count(n) > 1}))
    expected = [name for name, _ in spec.BONES] if master else REQUIRED
    missing = [name for name in expected if name not in rig.bones]
    report.check("ossos obrigatórios", not missing, f"ausentes: {missing}")
    absent = [name for name, _ in spec.BONES if name not in rig.bones and name not in expected]
    if absent:
        report.warnings.append(f"{len(absent)} ossos do mestre ausentes (rig anterior): {', '.join(absent[:6])}…")

    canonical = {bone.name: name for name, bone in rig.bones.items()}
    for name, bone in rig.bones.items():
        parent = PARENTS[name]
        while parent and parent not in rig.bones:
            parent = PARENTS[parent]
        ancestors = []
        node = bone.parent
        while node:
            ancestors.append(canonical.get(node.name))
            node = node.parent
        report.check("hierarquia pai→filho", parent is None or parent in ancestors, f"{name} fora de {parent}")

    positions = {name: unity(rig.head(bone)) for name, bone in rig.bones.items()}
    center = positions.get("Hips", (0, 0, 0))[0]
    for name, point in positions.items():
        other = positions.get(name[:-1]+"R") if name.endswith("_L") else None
        if other:
            error = (Vector(point)-Vector((2*center-other[0], other[1], other[2]))).length
            report.check("simetria L/R (< 5 mm)", error < .005, f"{name}: {error*1000:.1f} mm")
            report.check("lado correto (L em -X)", point[0] < center+.005, name)

    if master:
        expected_joints = spec.joints(preset)[0]
        for name, point in positions.items():
            error = (Vector(point)-Vector(expected_joints[name])).length
            report.check("proporções do preset (< 1 mm)", error < .001, f"{name}: {error*1000:.2f} mm")
        for socket in spec.SOCKETS:
            name, parent, _, up, forward = socket
            bone = rig.sockets.get(name)
            report.check("sockets presentes", bone is not None, name)
            if bone is None:
                continue
            report.check("socket filho do osso certo", bone.parent and bone.parent.name == parent, name)
            error = (Vector(unity(rig.head(bone)))-Vector(spec.socket_position(preset, socket))).length
            report.check("posição do socket (< 1 mm)", error < .001, f"{name}: {error*1000:.2f} mm")
            rotation = rig.rest_rotation(bone)
            for axis, target in (((0, 1, 0), up), ((0, 0, 1), forward)):
                error = angle_between(unity(rotation @ Vector(axis)), target)
                report.check("eixos do socket (< 1°)", error < 1, f"{name}: {error:.2f}°")


def check_unity_axes(path, report, preset):
    """Lê os nós do FBX e aplica o espelhamento em X do importador do Unity."""
    from io_scene_fbx import parse_fbx
    root = parse_fbx.parse(str(path))[0]
    sections = {element.id: element for element in root.elems}
    unit = 1.0
    for prop in next(e for e in sections[b"GlobalSettings"].elems if e.id == b"Properties70").elems:
        if prop.props[0] == b"UnitScaleFactor":
            unit = prop.props[4]/100
    models = {}
    for element in sections[b"Objects"].elems:
        if element.id != b"Model":
            continue
        values = {}
        for block in element.elems:
            if block.id == b"Properties70":
                values = {p.props[0]: list(p.props[4:]) for p in block.elems}

        def euler(key, values=values):
            return Euler([v*3.141592653589793/180 for v in values.get(key, (0, 0, 0))], "XYZ").to_matrix().to_4x4()

        local = Matrix.Translation(values.get(b"Lcl Translation", (0, 0, 0))) @ euler(b"PreRotation") \
            @ euler(b"Lcl Rotation") @ Matrix.Diagonal((*values.get(b"Lcl Scaling", (1, 1, 1)), 1))
        models[element.props[0]] = (element.props[1].split(b"\x00")[0].decode(), local)
    parents = {c.props[1]: c.props[2] for c in sections[b"Connections"].elems
               if c.props[0] == b"OO" and c.props[1] in models and c.props[2] in models}

    def world(key):
        matrix = models[key][1]
        while key in parents:
            key = parents[key]
            matrix = models[key][1] @ matrix
        return matrix

    mirror = Matrix.Diagonal((-1, 1, 1))
    nodes = {name: key for key, (name, _) in models.items()}
    for socket in spec.SOCKETS:
        name, _, _, up, forward = socket
        if name not in nodes:
            report.check("FBX: socket presente", False, name)
            continue
        matrix = world(nodes[name])
        rotation = mirror @ matrix.to_quaternion().to_matrix() @ mirror
        position = mirror @ matrix.translation*unit
        error = (position-Vector(spec.socket_position(preset, socket))).length
        report.check("Unity: posição do socket (< 1 mm)", error < .001, f"{name}: {error*1000:.2f} mm")
        for axis, target in (((0, 1, 0), up), ((0, 0, 1), forward)):
            error = angle_between(rotation @ Vector(axis), target)
            report.check("Unity: eixos Y-up/Z-forward (< 1°)", error < 1, f"{name}: {error:.2f}°")


def check_poses(rig, report, preset, master):
    height = spec.PRESETS[preset][0]
    socket_reach = {name: (rig.head(bone)-rig.head(bone.parent)).length for name, bone in rig.sockets.items()}
    held_prop = None
    if report.path.is_relative_to(MODELS/"Campaign/Humanoids") and report.path.stem in HELD_PROPS:
        name = f"{report.path.stem}_{HELD_PROPS[report.path.stem]}"
        obj = bpy.context.scene.objects.get(name)
        in_hand = (obj is not None and obj.type == "MESH" and obj.find_armature() == rig.obj
                   and bool(obj.data.vertices)
                   and all(len(v.groups) == 1 and v.groups[0].weight == 1
                           and obj.vertex_groups[v.groups[0].group].name == "Hand_R"
                           for v in obj.data.vertices))
        report.check("acessório rígido na mão direita", in_hand, name)
        if in_hand:
            held_prop = name
    for label, pose in spec.build_poses(preset).items():
        rig.apply(preset, pose)
        _, rotation = spec.forward_kinematics(preset, pose)
        deltas, local = rig.deltas(rotation)
        matrices = [v for b in rig.obj.pose.bones for row in b.matrix for v in row]
        report.check("zero NaN (poses)", all(isfinite(v) for v in matrices), label)
        finite, lowest = meshes_finite(held_prop)
        report.check("zero NaN na malha", finite, label)
        found = violations(local)
        report.check("zero dobras impossíveis", not found, f"{label}: {'; '.join(found[:4])}")

        for side in "LR":
            for upper, lower, end, sign, joint in (("UpperArm", "LowerArm", "Hand", 1, "cotovelo"),
                                                   ("UpperLeg", "LowerLeg", "Foot", -1, "joelho")):
                names = [f"{n}_{side}" for n in (upper, lower, end)]
                if not all(n in rig.bones for n in names):
                    continue
                a, b, c = (Vector(unity(rig.position(rig.bones[n].name))) for n in names)
                delta = deltas[names[0]]
                # no referencial do braço/coxa em T-pose, só pode dobrar para frente (cotovelo) ou trás (joelho)
                segment = Vector(spec.qrot(spec.qinv(delta), tuple((c-b).normalized())))
                report.check(f"{joint} sem hiperextensão", segment.z*sign > -.06, f"{label} {side}: {segment.z:.2f}")

        for name, bone in rig.sockets.items():
            pose_bone = rig.obj.pose.bones[name]
            reach = (rig.position(name)-rig.position(bone.parent.name)).length
            report.check("socket rígido no osso", abs(reach-socket_reach[name]) < .001, f"{label} {name}")
            scale = (rig.world @ pose_bone.matrix).to_scale()
            report.check("socket com escala 1", all(abs(v-1) < .01 for v in scale), f"{label} {name}: {tuple(scale)}")

        hands = [rig.position(rig.bones[n].name) for n in rig.bones
                 if n.startswith("Hand_") or n.startswith(("IndexDistal", "LittleDistal"))]
        spine = [rig.position(rig.bones[n].name) for n in ("Hips", "Spine", "Chest", "UpperChest", "Neck")
                 if n in rig.bones]
        skull = rig.position(rig.bones["Head"].name)+Vector((0, 0, .055*height))
        for point in hands:
            clearance = (point-skull).length
            for a, b in zip(spine, spine[1:]):
                t = max(0, min(1, (point-a).dot(b-a)/(b-a).length_squared))
                clearance = min(clearance, (point-a.lerp(b, t)).length)
            if master:
                report.check("mãos fora do tronco/cabeça", clearance > .05*height, f"{label}: {clearance:.3f} m")

        if master:
            feet = [rig.position(rig.bones[f"{n}_{s}"].name).z for n in ("Foot", "Toes") for s in "LR"]
            report.check("pés acima do chão", min(feet) > -.005, f"{label}: {min(feet):.3f} m")
            if lowest is not None:
                report.check("malha acima do chão (> -3 cm)", lowest > -.03, f"{label}: {lowest:.3f} m")
        if master and "grip" in pose:
            matrix = rig.world @ rig.obj.pose.bones["Socket_Weapon_R"].matrix
            blade = matrix.to_quaternion() @ Vector((0, 1, 0))
            error = angle_between(unity(blade), pose["grip"]["blade"])
            report.check("katana: lâmina alinhada (< 10°)", error < 10, f"{label}: {error:.1f}°")
            off = rig.position("Socket_Weapon_L")-matrix.translation
            distance = (off-blade*off.dot(blade)).length
            report.check("katana: mão esquerda no cabo (< 4 cm)", distance < .04, f"{label}: {distance:.3f} m")

    if master:
        pose = spec.build_poses(preset)["Combate"]
        rig.apply(preset, pose)
        first = {n: unity(rig.position(b.name)) for n, b in rig.bones.items()}
        rig.apply(preset, mirrored(pose))
        for name, bone in rig.bones.items():
            other = name[:-1]+("R" if name[-1] == "L" else "L") if name.endswith(("_L", "_R")) else name
            x, y, z = first[other]
            error = (Vector(unity(rig.position(bone.name)))-Vector((-x, y, z))).length
            report.check("pose espelhada é simétrica (< 2 mm)", error < .002, f"{name}: {error*1000:.1f} mm")

        # Controle negativo: o validador precisa acusar cotovelo invertido e punho torcido.
        impossible = {"angles": {"LowerArm_L": (-60, 0, 0), "Hand_R": (0, 0, 120)}}
        rig.apply(preset, impossible)
        found = violations(rig.deltas(spec.forward_kinematics(preset, impossible)[1])[1])
        report.check("detecta pose impossível", any("LowerArm_L pitch" in f for f in found)
                     and any("Hand_R roll" in f for f in found), found)
        clamped = {"angles": {n: spec.clamp(n, a) for n, a in impossible["angles"].items()}}
        rig.apply(preset, clamped)
        found = violations(rig.deltas(spec.forward_kinematics(preset, clamped)[1])[1])
        report.check("clamp corrige a pose", not found, found)
    rig.apply(preset, {"angles": {}})


def check_animation(rig, report):
    """Cada quadro gravado no FBX deve respeitar os limites, sem NaN e com os pés acima do chão."""
    clip = animations.CLIP.get(report.path.stem.rpartition("@")[2])
    report.check("clipe catalogado", clip is not None, report.path.name)
    data = rig.obj.animation_data
    action = data.action if data else None
    report.check("animação presente", action is not None, report.path.name)
    if not clip or not action:
        return
    start, end = (round(v) for v in action.frame_range)
    expected = len(clip.build())
    report.check("número de quadros", end-start+1 == expected, f"{end-start+1} != {expected}")
    first = previous = None
    for frame in range(start, end+1):
        bpy.context.scene.frame_set(frame)
        bpy.context.view_layer.update()
        rotation, local = rig.deltas({})
        report.check("zero NaN (animação)", all(isfinite(v) for q in rotation.values() for v in q), f"q{frame-start}")
        found = violations(local)
        report.check("limites articulares por quadro", not found, f"q{frame-start}: {'; '.join(found[:3])}")
        feet = min(rig.position(f"{bone}_{side}").z for side in "LR" for bone in ("Foot", "Toes"))
        report.check("pés acima do chão", feet > 0, f"q{frame-start}: {feet*100:.1f} cm")
        positions = [rig.position(name) for name in rig.bones]
        first, previous = first or positions, positions
    if clip.loop:
        error = max((a-b).length for a, b in zip(first, previous))
        report.check("emenda do loop (< 2 mm)", error < .002, f"{error*1000:.1f} mm")


def missing_for_poses(rig, master):
    if not master:
        return [name for name in REQUIRED if name not in rig.bones]+[
            name for name, bone in rig.sockets.items() if not bone.parent]
    return [name for name, _ in spec.BONES if name not in rig.bones]+[
        name for name, parent, *_ in spec.SOCKETS
        if name not in rig.sockets or not rig.sockets[name].parent or rig.sockets[name].parent.name != parent]


def validate(path):
    report = Report(path)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.fbx(filepath=str(path))
    bpy.context.view_layer.update()
    armatures = [o for o in bpy.context.scene.objects if o.type == "ARMATURE"]
    if not armatures:
        report.check("zero NaN na malha", meshes_finite()[0], path.name)
        if path.stem.startswith(UNRIGGED) and not path.is_relative_to(RIGGING) \
                and not path.is_relative_to(ANIMATIONS):
            report.warnings.append("sem armadura (arma/acessório): apenas NaN verificado")
        else:
            report.check("armadura presente", False, "FBX de personagem/rig sem armadura")
        return report
    report.check("uma única armadura", len(armatures) == 1, len(armatures))

    animated = path.is_relative_to(ANIMATIONS)
    master = animated or path.is_relative_to(RIGGING) or path.is_relative_to(MODELS/"Campaign/Humanoids")
    stem = path.stem.removeprefix("VAT_Rig_")
    preset = stem if stem in spec.PRESETS else spec.DEFAULT_PRESET
    rig = Rig(armatures[0])
    if master:
        rig.corrections = {b.name: Matrix.Identity(3).to_quaternion() for b in rig.order}
    check_structure(rig, report, preset, master)
    if master:
        check_unity_axes(path, report, preset)
    missing = missing_for_poses(rig, master)
    if animated and not missing:
        check_animation(rig, report)
    elif missing:
        report.check("poses avaliadas", False, f"faltam nós ou pais: {', '.join(missing[:6])}")
    else:
        check_poses(rig, report, preset, master)
    return report


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("files", nargs="*", type=Path)
    parser.add_argument("--report", type=Path)
    args = parser.parse_args(sys.argv[sys.argv.index("--")+1:] if "--" in sys.argv else [])
    files = [f.resolve() for f in args.files] or sorted(RIGGING.rglob("*.fbx"))+sorted(ANIMATIONS.rglob("*.fbx"))+sorted(
        MODELS.glob("*.fbx"))
    if not files:
        raise SystemExit("Nenhum FBX encontrado.")
    reports = [validate(path) for path in files]
    for report in reports:
        data = report.data()
        status = "FALHOU" if report.errors else "OK"
        print(f"[{status}] {data['file']}: {sum(report.checks.values())} verificações, "
              f"{len(report.errors)} erro(s), {len(report.warnings)} aviso(s)")
        for message in report.errors[:15]:
            print(f"    erro: {message}")
        for message in report.warnings:
            print(f"    aviso: {message}")
    labels = {}
    for report in reports:
        for label, count in report.checks.items():
            labels[label] = labels.get(label, 0)+count
    for label, count in labels.items():
        print(f"  {label}: {count}")
    if args.report:
        args.report.write_text(json.dumps([r.data() for r in reports], indent=1, ensure_ascii=False), encoding="utf-8")
    failed = sum(bool(r.errors) for r in reports)
    print(f"Arquivos: {len(reports)}, com erro: {failed}")
    if failed:
        sys.exit(1)


if __name__ == "__main__":
    main()
