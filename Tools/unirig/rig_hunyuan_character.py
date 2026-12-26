"""Generate and export a canonical humanoid rig using UniRig GPU inference."""

import argparse
import json
import os
from pathlib import Path
import subprocess
import sys
import tempfile
import time


TORSO = ("Hips", "Spine", "Chest", "UpperChest", "Neck", "Head")
ARM = ("Shoulder", "UpperArm", "LowerArm", "Hand")
LEG = ("UpperLeg", "LowerLeg", "Foot", "Toes")
PARENTS = {"Root": None, **dict(zip(TORSO, ("Root", *TORSO[:-1])))}
for side in ("L", "R"):
    for chain, parent in ((ARM, "UpperChest"), (LEG, "Hips")):
        for part in chain:
            name = f"{part}_{side}"
            PARENTS[name] = parent
            parent = name
PARENTS["Socket_Weapon_R"] = "Hand_R"
DEFORM = tuple(name for name in PARENTS if name not in ("Root", "Socket_Weapon_R"))


def load_mesh(path):
    import bpy

    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=str(path), disable_bone_shape=True)
    meshes = [obj for obj in bpy.context.scene.objects if obj.type == "MESH"]
    if not meshes or not any(obj.data.polygons for obj in meshes):
        raise ValueError(f"No mesh faces in {path}")
    return meshes


def strip_rig(meshes):
    import bpy

    for mesh in meshes:
        world = mesh.matrix_world.copy()
        mesh.parent = None
        mesh.matrix_world = world
        for modifier in list(mesh.modifiers):
            if modifier.type == "ARMATURE":
                mesh.modifiers.remove(modifier)
        mesh.vertex_groups.clear()
        mesh.animation_data_clear()
    for obj in list(bpy.context.scene.objects):
        if obj not in meshes:
            bpy.data.objects.remove(obj, do_unlink=True)


def extract_mesh(source, destination):
    import bpy

    meshes = load_mesh(source)
    strip_rig(meshes)
    bpy.ops.export_scene.gltf(
        filepath=str(destination), export_format="GLB", export_animations=False, export_skins=False
    )


def checked_run(command, *, log, cwd=None, env=None):
    began = time.monotonic()
    print(f"Running {log.stem}; log: {log}", flush=True)
    with log.open("w", encoding="utf-8") as stream:
        proc = subprocess.Popen(
            [str(part) for part in command], stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
            cwd=cwd, env=env, text=True, errors="replace",
        )
        with proc.stdout:
            for line in proc.stdout:
                stream.write(line)
                stream.flush()
        code = proc.wait()
    elapsed = time.monotonic() - began
    print(f"{log.stem}: {elapsed:.2f}s, exit {code}", flush=True)
    if code:
        raise RuntimeError(f"{log.stem} failed; see {log}")


def uninfer(work, stage, checkpoint, opt_config):
    import runpy

    import torch
    import yaml
    from box import Box

    if not torch.cuda.is_available():
        raise RuntimeError("CUDA is required for UniRig inference")
    print(f"UniRig {stage}: {torch.cuda.get_device_name()} / CUDA {torch.version.cuda}", flush=True)
    started = time.monotonic()
    torch.cuda.reset_peak_memory_stats()
    model_stem = {
        "skeleton": "unirig_ar_350m_1024_81920_float32",
        "skin": "unirig_skin",
    }[stage]
    task_stem = {
        "skeleton": "quick_inference_skeleton_articulationxl_ar_256",
        "skin": "quick_inference_unirig_skin",
    }[stage]
    def read(path):
        return yaml.safe_load(Path(path).read_text(encoding="utf-8"))

    task = read(f"configs/task/{task_stem}.yaml")
    model = read(f"configs/model/{model_stem}.yaml")
    data = read("configs/data/quick_inference.yaml")["predict_dataset_config"]
    (work / "dataset.txt").write_text("sample\n", encoding="utf-8")
    data["num_workers"] = 0
    data["datapath_config"].update(
        input_dataset_dir=str(work),
        data_path={"inference": [[str(work / "dataset.txt"), 1.0]]},
    )
    task["components"].update(data=str(work / "data"), model=str(work / f"{stage}_model"))
    task["resume_from_checkpoint"] = str(checkpoint)
    task["trainer"]["precision"] = "32-true"
    task["writer"].update(output_dir=None, export_fbx=None)
    if stage == "skeleton":
        model["llm"]["_attn_implementation"] = "sdpa"
        if opt_config:
            model["llm"]["pretrained_model_name_or_path"] = str(opt_config)
        task["writer"]["export_obj"] = None
    else:
        model["mesh_encoder"]["enable_flash"] = False
    for path, config in (
        (work / "data.yaml", {"predict_dataset_config": data}),
        (work / f"{stage}_model.yaml", model),
        (work / f"{stage}_task.yaml", task),
    ):
        path.write_text(yaml.safe_dump(config), encoding="utf-8")
    sys.path.insert(0, str(Path.cwd()))
    sys.argv = ["run.py", "--task", str(work / f"{stage}_task.yaml"), "--seed", "12345"]
    with torch.serialization.safe_globals([Box]):
        runpy.run_path("run.py", run_name="__main__")
    print(
        f"UniRig {stage}: {time.monotonic() - started:.2f}s; peak CUDA memory "
        f"{torch.cuda.max_memory_allocated() / 2**20:.1f} MiB allocated, "
        f"{torch.cuda.max_memory_reserved() / 2**20:.1f} MiB reserved",
        flush=True,
    )


def prepare_npz(work):
    sys.path.insert(0, str(Path.cwd()))
    from src.data.extract import extract_builtin

    sample = work / "sample"
    extract_builtin(str(work), 50000, 1, 0, f"vat_{work.name}", [
        (str(work / "mesh.glb"), str(sample)),
    ])
    if not (sample / "raw_data.npz").is_file():
        raise RuntimeError("UniRig mesh extraction did not produce raw_data.npz")


def frame(points, extra=None):
    import numpy as np

    lo, hi = points.min(axis=0), points.max(axis=0)
    if extra is not None:
        lo, hi = np.minimum(lo, extra.min(axis=0)), np.maximum(hi, extra.max(axis=0))
    scale = float((hi - lo).max() / 2)
    if not np.isfinite(scale) or scale <= 0:
        raise ValueError("Mesh has invalid normalization bounds")
    return (hi + lo) / 2, scale


def ancestors(index, parents):
    path = []
    while index is not None:
        if index in path or not 0 <= index < len(parents):
            raise ValueError("Invalid UniRig parent hierarchy")
        path.append(index)
        index = parents[index]
    return path


def infer_map(joints, parents, ground, height):
    import numpy as np

    paths = [ancestors(i, parents)[::-1] for i in range(len(parents))]
    head_height = ground + 0.85 * height
    candidates = [
        i for i, path in enumerate(paths)
        if joints[i, 2] > ground + .73 * height and len(path) >= 3
    ]
    if not candidates:
        raise ValueError("UniRig did not predict a humanoid spine; supply --bone-map")
    head = min(candidates, key=lambda i: abs(joints[i, 2] - head_height)
               + 1.5 * abs(joints[i, 0] - joints[paths[i][0], 0]))
    path = paths[head]
    hips = min(path[:-1], key=lambda i: abs(joints[i, 2] - ground - .53 * height))
    spine = path[path.index(hips):]
    if len(spine) < 4:
        raise ValueError("UniRig torso is too short to map; supply --bone-map")
    if len(spine) == len(TORSO):
        mapping = dict(zip(TORSO, spine))
    else:
        mapping = {"Hips": hips, "Head": head}
        targets = (.15, .37, .60, .84)
        span = joints[head, 2] - joints[hips, 2]
        available = set(spine[1:-1])
        for name, fraction in zip(TORSO[1:-1], targets):
            target = joints[hips, 2] + fraction * span
            nearest = min(available, key=lambda i: abs(joints[i, 2] - target), default=None)
            if nearest is not None and abs(joints[nearest, 2] - target) < span * .16:
                mapping[name] = nearest
                available.remove(nearest)

    branches = []
    for route in paths:
        common = max((i for i, node in enumerate(route) if node in spine), default=-1)
        if common >= 0 and len(route) > common + 2 and route[common + 1] not in spine:
            branches.append((route[common], route[common + 1:]))
    used = set(mapping.values())
    for side, sign in (("L", 1), ("R", -1)):
        for limb, is_leg in ((ARM, False), (LEG, True)):
            ranked = []
            for origin, route in branches:
                if any(index in used for index in route[:3]):
                    continue
                first, last = joints[route[0]], joints[route[-1]]
                offset = sign * (first[0] - joints[hips, 0])
                reach = sign * (last[0] - joints[origin, 0])
                if is_leg:
                    if offset <= 0 or joints[origin, 2] > joints[hips, 2] + .1 * height:
                        continue
                    score = first[2] - last[2]
                    if last[2] > ground + .22 * height:
                        continue
                else:
                    if offset <= 0 or joints[origin, 2] < joints[hips, 2] + .15 * height:
                        continue
                    score = reach + .25 * np.linalg.norm(last - first)
                    if reach < .065 * height:
                        continue
                ranked.append((score, route))
            route = max(ranked, default=(0, []))[1]
            if len(route) < 3:
                raise ValueError(f"Could not identify {limb[0]}_{side}; supply --bone-map")
            parts = limb[:-1] if is_leg and len(route) == 3 else limb
            if not is_leg and len(route) == 3:
                parts = limb[1:]
            for part, index in zip(parts, route):
                mapping[f"{part}_{side}"] = index
                used.add(index)
    return mapping


def canonical_rest(joints, tails, parents, mesh_bounds, explicit):
    import numpy as np

    low, high = mesh_bounds
    height = high[2] - low[2]
    if not np.isfinite(height) or height <= 0:
        raise ValueError("Character must have a positive height in Blender Z-up space")
    mapping = infer_map(joints, parents, low[2], height) if explicit is None else explicit
    if (not isinstance(mapping, dict) or set(mapping).difference(DEFORM)
            or any(type(i) is not int or not 0 <= i < len(joints) for i in mapping.values())
            or len(set(mapping.values())) != len(mapping)):
        raise ValueError("--bone-map must map distinct canonical deform bone names to UniRig joint indices")
    heads = {name: joints[index].copy() for name, index in mapping.items()}
    for name in ("Hips", "Head", *(f"{part}_{side}" for side in ("L", "R")
                                    for part in (*ARM[1:], *LEG[:-1]))):
        if name not in heads:
            raise ValueError(f"Missing required neural pivot {name}")
    for i, name in enumerate(TORSO):
        if name not in heads:
            before = max(j for j in range(i) if TORSO[j] in heads)
            after = min(j for j in range(i + 1, len(TORSO)) if TORSO[j] in heads)
            u = (i - before) / (after - before)
            heads[name] = (1 - u) * heads[TORSO[before]] + u * heads[TORSO[after]]
    for side in ("L", "R"):
        shoulder, arm = f"Shoulder_{side}", f"UpperArm_{side}"
        foot, toes = f"Foot_{side}", f"Toes_{side}"
        if shoulder not in heads:
            heads[shoulder] = .75 * heads["UpperChest"] + .25 * heads[arm]
        if toes not in heads:
            heads[toes] = tails[mapping[foot]].copy()
            if np.linalg.norm(heads[toes] - heads[foot]) < .015 * height:
                heads[toes] += (0, -.07 * height, -.035 * height)
        heads[toes][2] = max(heads[toes][2], low[2] + .006 * height)
    heads["Root"] = heads["Hips"].copy()
    heads["Root"][2] = low[2]
    end_points = {}
    for chain in (TORSO, *(
        tuple(f"{part}_{side}" for part in limb)
        for side in ("L", "R") for limb in (ARM, LEG)
    )):
        end_points.update({a: heads[b] for a, b in zip(chain, chain[1:])})
    end_points["Root"] = heads["Root"] + (0, 0, .12 * height)
    end_points["Head"] = heads["Head"] + (0, 0, max(.06 * height, high[2] - heads["Head"][2]))
    for side in ("L", "R"):
        hand, toes, foot = f"Hand_{side}", f"Toes_{side}", f"Foot_{side}"
        hand_tail = tails[mapping[hand]]
        if np.linalg.norm(hand_tail - heads[hand]) < .015 * height:
            hand_tail = heads[hand] + .35 * (heads[hand] - heads[f"LowerArm_{side}"])
        end_points[hand] = hand_tail
        end_points[toes] = (tails[mapping[toes]].copy() if toes in mapping
                            else heads[toes] + .4 * (heads[toes] - heads[foot]))
        end_points[toes][2] = max(end_points[toes][2], low[2] + .005 * height)
        if np.linalg.norm(end_points[toes] - heads[toes]) < .012 * height:
            end_points[toes] = heads[toes] + (0, -.025 * height, 0)
    socket = "Socket_Weapon_R"
    heads[socket] = heads["Hand_R"] + .50 * (end_points["Hand_R"] - heads["Hand_R"])
    end_points[socket] = heads[socket] + (0, -.045 * height, 0)
    rest = {name: (heads[name], end_points[name]) for name in PARENTS}
    for name, (head, tail) in rest.items():
        if not np.isfinite((head, tail)).all() or np.linalg.norm(tail - head) < .001 * height:
            raise ValueError(f"Invalid canonical bone: {name}")
    return mapping, rest


def canonical_weights(weights, skin_order, parents, mapping):
    import numpy as np

    inverse = {index: name for name, index in mapping.items()}
    columns = {name: i for i, name in enumerate(DEFORM)}
    merged = np.zeros((len(weights), len(DEFORM)), dtype=np.float32)
    weights = np.where(np.isfinite(weights) & (weights > 0), weights, 0)
    for column, index in enumerate(skin_order):
        target = next((inverse[i] for i in ancestors(int(index), parents) if i in inverse), "Hips")
        merged[:, columns[target]] += weights[:, column]
    return merged


def limit_weights(weights):
    import numpy as np

    ids = np.argsort(-weights, axis=1, kind="stable")[:, :4]
    values = np.take_along_axis(weights, ids, axis=1)
    totals = values.sum(axis=1, keepdims=True)
    np.divide(values, totals, out=values, where=totals > 0)
    return ids, values


def fallback_weights(point, starts, ends):
    import numpy as np

    direction = ends - starts
    t = np.clip(((point - starts) * direction).sum(axis=1) / (direction * direction).sum(axis=1), 0, 1)
    residual = point - (starts + t[:, None] * direction)
    return 1 / np.maximum((residual * residual).sum(axis=1), 1e-8) ** 2


def build_rig(meshes, rest, name):
    import bpy
    from mathutils import Vector

    armature = bpy.data.armatures.new("VAT_HumanoidMasterRig")
    rig = bpy.data.objects.new("VAT_HumanoidMasterRig", armature)
    bpy.context.collection.objects.link(rig)
    rig["Character"] = name
    bpy.context.view_layer.objects.active = rig
    rig.select_set(True)
    bpy.ops.object.mode_set(mode="EDIT")
    for bone_name, parent in PARENTS.items():
        bone = armature.edit_bones.new(bone_name)
        bone.head, bone.tail = map(Vector, rest[bone_name])
        if parent:
            bone.parent = armature.edit_bones[parent]
        bone.use_deform = bone_name in DEFORM
        reference = Vector((0, -1, 0))
        if abs((bone.tail - bone.head).normalized().dot(reference)) > .85:
            reference = Vector((0, 0, 1))
        bone.align_roll(reference)
    bpy.ops.object.mode_set(mode="OBJECT")
    for bone in rig.pose.bones:
        bone.rotation_mode = "QUATERNION"
    for mesh in meshes:
        world = mesh.matrix_world.copy()
        mesh.parent = rig
        mesh.matrix_world = world
        modifier = mesh.modifiers.new("UniRig skin", "ARMATURE")
        modifier.object = rig
    return rig


def transfer_weights(meshes, source_points, weights, rest):
    import numpy as np
    from mathutils.kdtree import KDTree

    tree = KDTree(len(source_points))
    for index, point in enumerate(source_points):
        tree.insert(point, index)
    tree.balance()
    starts = np.stack([rest[name][0] for name in DEFORM])
    ends = np.stack([rest[name][1] for name in DEFORM])
    fallback = total = maximum = 0
    min_sum, max_sum = float("inf"), 0.
    for mesh in meshes:
        groups = [mesh.vertex_groups.new(name=name) for name in DEFORM]
        blended = np.zeros((len(mesh.data.vertices), len(DEFORM)), dtype=np.float32)
        for vertex in mesh.data.vertices:
            point = mesh.matrix_world @ vertex.co
            near = tree.find_n(point, min(4, len(source_points)))
            _, closest, distance = near[0]
            if distance <= 1e-6:
                blended[vertex.index] = weights[closest]
            else:
                coefficients = np.array([1. / d**2 for _, _, d in near])
                neighbors = [i for _, i, _ in near]
                blended[vertex.index] = coefficients @ weights[neighbors] / coefficients.sum()
            if not np.any(blended[vertex.index] > 0):
                blended[vertex.index] = fallback_weights(np.asarray(point), starts, ends)
                fallback += 1
        ids, values = limit_weights(blended)
        for i, (vertex_ids, vertex_weights) in enumerate(zip(ids, values)):
            for joint, value in zip(vertex_ids, vertex_weights):
                if value > 0:
                    groups[joint].add([i], float(value), "REPLACE")
        sums = values.sum(axis=1)
        if len(sums):
            min_sum = min(min_sum, float(sums.min()))
            max_sum = max(max_sum, float(sums.max()))
            maximum = max(maximum, int((values > 0).sum(axis=1).max()))
        total += len(sums)
    if not total or min_sum < .99999 or max_sum > 1.00001:
        raise ValueError("Invalid final skin weights")
    print(f"Skin: {total - fallback}/{total} vertices neural, {fallback} fallback; "
          f"sum [{min_sum:.8f}, {max_sum:.8f}], max influences {maximum}", flush=True)


def export_rigged(source, work, output_blend, output_glb, output_fbx, name, bone_map):
    import bpy
    import numpy as np

    sample = work / "sample"
    with np.load(sample / "raw_data.npz", allow_pickle=False) as raw:
        vertices = raw["vertices"]
    center, scale = frame(vertices)
    with np.load(sample / "predict_skeleton.npz", allow_pickle=True) as skeleton:
        joints = skeleton["joints"]
        tails = skeleton["tails"]
        parents = tuple(None if i is None or i == -1 else int(i) for i in skeleton["parents"])
        normalized_vertices = skeleton["vertices"]
    with np.load(sample / "predict_skin.npz", allow_pickle=False) as skin:
        skin_joints, skin_vertices, skin_weights = skin["joints"], skin["vertices"], skin["skin"]
    if not len(joints) or not len(skin_vertices) or not all(
        np.isfinite(array).all() for array in (joints, tails, skin_joints, skin_vertices)
    ):
        raise ValueError("UniRig prediction has empty or invalid geometry")
    if not np.allclose(vertices, normalized_vertices * scale + center, atol=2e-5):
        raise ValueError("UniRig skeleton geometry frame differs from the input mesh")
    offset, factor = frame(normalized_vertices, joints)
    delta = np.linalg.norm((skin_joints[:, None, :] * factor + offset) - joints[None, :, :], axis=2)
    skin_order = delta.argmin(axis=1)
    if (len(skin_order) != len(joints) or len(set(skin_order)) != len(joints)
            or np.any(delta.min(axis=1) > 2e-4)
            or skin_weights.shape != (len(skin_vertices), len(joints))):
        raise ValueError("UniRig skin joint channels do not match the predicted skeleton")
    joints = joints * scale + center
    tails = tails * scale + center
    bounds = (vertices.min(axis=0), vertices.max(axis=0))
    explicit = json.loads(bone_map.read_text(encoding="utf-8")) if bone_map else None
    mapping, rest = canonical_rest(joints, tails, parents, bounds, explicit)
    print(f"UniRig predicted {len(joints)} joints and {len(skin_vertices)} sampled skin rows", flush=True)
    print(f"Canonical to UniRig joint indices: {json.dumps(mapping, sort_keys=True)}", flush=True)
    merged = canonical_weights(skin_weights, skin_order, parents, mapping)
    source_points = (skin_vertices * factor + offset) * scale + center
    meshes = load_mesh(source)
    strip_rig(meshes)
    rig = build_rig(meshes, rest, name)
    transfer_weights(meshes, source_points, merged, rest)
    for mesh in meshes:
        mesh.data.calc_loop_triangles()
    print(f"Triangles: {sum(len(m.data.loop_triangles) for m in meshes)}; "
          f"{len(rig.data.bones)} canonical bones; Socket_Weapon_R parent: "
          f"{rig.data.bones['Socket_Weapon_R'].parent.name}", flush=True)
    bpy.context.scene.render.fps = 30
    bpy.ops.file.pack_all()
    bpy.ops.wm.save_as_mainfile(filepath=str(output_blend))
    bpy.ops.export_scene.gltf(filepath=str(output_glb), export_format="GLB",
                              export_animations=False, export_all_influences=False)
    bpy.ops.export_scene.fbx(filepath=str(output_fbx), object_types={"ARMATURE", "MESH"},
                             axis_forward="-Z", axis_up="Y", add_leaf_bones=False,
                             bake_anim=False, path_mode="COPY", embed_textures=True)


def blender_run(blender, args, log):
    checked_run(
        [blender, "--background", "--factory-startup", "--python-exit-code", "1",
         "--python", Path(__file__).resolve(), "--", *args],
        log=log,
    )


def main(argv):
    if argv[0:1] == ["_extract"]:
        extract_mesh(*map(Path, argv[1:]))
        return
    if argv[0:1] == ["_prepare"]:
        prepare_npz(Path(argv[1]))
        return
    if argv[0:1] == ["_predict"]:
        uninfer(Path(argv[1]), argv[2], Path(argv[3]), argv[4] or None)
        return
    if argv[0:1] == ["_export"]:
        export_rigged(*map(Path, argv[1:6]), argv[6], Path(argv[7]) if argv[7] else None)
        return

    parser = argparse.ArgumentParser(description=__doc__)
    for option in ("input", "output-blend", "output-glb", "output-fbx", "unirig-dir",
                   "unirig-python", "blender", "skeleton-ckpt", "skin-ckpt"):
        parser.add_argument(f"--{option}", required=True, type=lambda value: Path(value).expanduser().absolute())
    parser.add_argument("--character-name")
    parser.add_argument("--work-dir", type=Path, help="Keep intermediate files and logs under this directory")
    parser.add_argument("--opt-config", type=Path, help="Optional local OPT-350m config.json or its directory")
    parser.add_argument("--bone-map", type=Path, help="Override auto-mapping with canonical bone -> joint index JSON")
    args = parser.parse_args(argv)
    outputs = (args.output_blend, args.output_glb, args.output_fbx)
    if args.input.suffix.lower() != ".glb" or not args.input.is_file():
        parser.error("--input must name an existing .glb file")
    if tuple(path.suffix.lower() for path in outputs) != (".blend", ".glb", ".fbx"):
        parser.error("expected .blend, .glb and .fbx output paths")
    if args.input.resolve() == args.output_glb.resolve():
        parser.error("--output-glb must be different from --input")
    for path in (args.unirig_python, args.blender, args.skeleton_ckpt, args.skin_ckpt,
                 args.unirig_dir / "run.py"):
        if not path.is_file():
            parser.error(f"file not found: {path}")
    for path in outputs:
        path.parent.mkdir(parents=True, exist_ok=True)
    work_parent = args.work_dir.expanduser().resolve() if args.work_dir else args.output_blend.parent
    work_parent.mkdir(parents=True, exist_ok=True)
    work = Path(tempfile.mkdtemp(prefix="unirig-", dir=work_parent))
    print(f"Working directory: {work}", flush=True)
    blender_run(args.blender, ["_extract", args.input, work / "mesh.glb"], work / "blender-extract.log")
    script = Path(__file__).resolve()
    checked_run(
        [args.unirig_python, script, "_prepare", work],
        cwd=args.unirig_dir, log=work / "unirig-prepare.log",
    )
    for stage, checkpoint in (("skeleton", args.skeleton_ckpt), ("skin", args.skin_ckpt)):
        checked_run(
            [args.unirig_python, script, "_predict", work, stage, checkpoint,
             args.opt_config.resolve() if args.opt_config else ""],
            cwd=args.unirig_dir, log=work / f"unirig-{stage}.log",
            env={**os.environ, "PYOPENGL_PLATFORM": "egl"},
        )
        predicted = work / "sample" / f"predict_{stage}.npz"
        if not predicted.is_file():
            raise RuntimeError(f"UniRig did not produce {predicted}; see inference log")
    blender_run(args.blender, [
        "_export", args.input, work, args.output_blend, args.output_glb, args.output_fbx,
        args.character_name or args.input.stem, args.bone_map.resolve() if args.bone_map else "",
    ], work / "blender-rigged.log")


if __name__ == "__main__":
    cli = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else sys.argv[1:]
    main(cli)
