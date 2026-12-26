"""Reimport and check the modular FBX contract in Blender."""

import argparse
from math import isfinite
from pathlib import Path
import sys

import bpy

sys.path.insert(0, str(Path(__file__).resolve().parent))
from build_trio_hybrid import HEROES, MASTER_RIGS, MODELS, UNITY
from validate_skeleton import Rig, meshes_finite, spec


SOCKETS = {
    "Socket_Weapon_R": "Hand_R", "Socket_Weapon_L": "Hand_L",
    "Socket_Sheath_Hip_L": "Hips", "Socket_Sheath_Back": "UpperChest",
}
STANDARD = {"Root", *(name for name in UNITY.values() if not name.startswith("Eye_"))}


def reimport(path):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    assert bpy.ops.import_scene.fbx(filepath=str(path), use_custom_normals=True) == {"FINISHED"}, path
    objects = bpy.context.scene.objects
    rig, = (obj for obj in objects if obj.type == "ARMATURE")
    bpy.context.view_layer.update()
    bones = rig.data.bones
    assert STANDARD <= set(bones.keys()), path
    assert all(bones[name].parent.name == parent for name, parent in SOCKETS.items()), path
    signature = {bone.name: (bone.parent.name if bone.parent else None,
                             rig.matrix_world @ bone.matrix_local) for bone in bones}
    meshes = {obj.name: obj for obj in objects if obj.type == "MESH"}
    for name, mesh in meshes.items():
        assert mesh.find_armature() == rig and len(mesh.data.polygons), name
        assert all(any(g.weight > 0 and mesh.vertex_groups[g.group].name in bones for g in v.groups)
                   for v in mesh.data.vertices), name
    return signature, meshes


def slots(mesh):
    return [slot.material.name for slot in mesh.material_slots if slot.material]


def compare_rigs(expected, actual, tolerance=2e-5):
    assert expected.keys() == actual.keys(), expected.keys() ^ actual.keys()
    for name in expected:
        p, m = expected[name]
        parent, matrix = actual[name]
        assert p == parent and all(abs(a-b) < tolerance for row, other in zip(m, matrix)
                                   for a, b in zip(row, other)), name


def seam_weights(mesh):
    return {tuple(round(x, 5) for x in mesh.matrix_world @ vertex.co):
            sorted((mesh.vertex_groups[g.group].name, round(g.weight, 5)) for g in vertex.groups)
            for vertex in mesh.data.vertices}


def validate(hero, models, master_rigs):
    master, _ = reimport(master_rigs / f"VAT_Rig_{hero}.fbx")
    base, meshes = reimport(models / f"{hero}.fbx")
    assert set(meshes) == {f"{hero}_{part}" for part in ("Face", "Eyes", "Body", "Hair", "Hair_Ink")}, meshes.keys()
    face, eyes, body = [meshes[f"{hero}_{part}"] for part in ("Face", "Eyes", "Body")]
    assert slots(face) == ["VAT_face"] and all(p.material_index == 0 for p in face.data.polygons)
    assert face.data.has_custom_normals and "VAT_iris" in slots(eyes)
    assert sum(slots(mesh).count("VAT_iris") for mesh in meshes.values()) == 1
    assert set(slots(body)) == {"VAT_skin", "VAT_baselayer"}
    face_weights, body_weights = seam_weights(face), seam_weights(body)
    seam = face_weights.keys() & body_weights.keys()
    assert seam and all(face_weights[p] == body_weights[p] for p in seam), hero

    rig, parts = reimport(models / "Outfits" / f"Outfit_{hero}_Original.fbx")
    assert set(parts) == {f"{hero}_{part}" for part in ("Costume", "Costume_Ink", "OutfitSkin")}, parts.keys()
    assert all(not {"VAT_face", "VAT_iris", "VAT_baselayer"}.intersection(slots(mesh))
               for mesh in parts.values())
    compare_rigs(master, base)
    compare_rigs(master, rig)
    skin = parts[f"{hero}_OutfitSkin"]
    dressed_weights = seam_weights(skin)
    assert all(any(max(abs(a-b) for a, b in zip(p, q)) <= 1.1e-5 and face_weights[p] == weights
                   for q, weights in dressed_weights.items()) for p in seam), hero
    print(f"{hero}: 2 FBXs, {len(STANDARD)} standard bones + {len(SOCKETS)} sockets, "
          f"master bind transforms match, {len(seam)} shared seam points, unique VAT_face and "
          "VAT_iris only on eyes", flush=True)


def validate_campaign(path, expected):
    rig, meshes = reimport(path)
    compare_rigs(expected, rig, tolerance=5e-5)
    assert meshes and sum(len(mesh.data.vertices) for mesh in meshes.values()) > 6500, path
    id = path.stem
    generated = meshes.get(f"{id}_Hunyuan")
    if generated is None:
        assert {f"{id}_{part}" for part in ("Face", "TailoredBase", "LayeredGarments", "SculptedHair")} <= meshes.keys(), path
        assert "VAT_face" in slots(meshes[f"{id}_Face"]), path
    else:
        assert len(generated.data.vertices) > 6500 and generated.data.uv_layers.active is not None, path
        assert all(isfinite(g.weight) and g.weight >= 0 for v in generated.data.vertices for g in v.groups), path
        assert all(abs(1 - sum(g.weight for g in v.groups)) < 1e-4 for v in generated.data.vertices), path
        armature = Rig(generated.find_armature())
        for label, pose in spec.build_poses().items():
            armature.apply(spec.DEFAULT_PRESET, pose)
            assert meshes_finite()[0], (path, label)
    print(f"[OK] {path.name}: {len(STANDARD)} ossos Humanoid, {len(SOCKETS)} sockets, "
          f"{len(rig)} nós comparados ao mestre, {len(meshes)} malhas com pesos, 0 erros", flush=True)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--character", action="append", choices=HEROES)
    parser.add_argument("--models", type=Path, default=MODELS)
    parser.add_argument("--master-rigs", type=Path, default=MASTER_RIGS)
    parser.add_argument("--campaign", nargs="+", metavar="FBX", type=Path)
    args = parser.parse_args(sys.argv[sys.argv.index("--")+1:] if "--" in sys.argv else [])
    if args.campaign:
        expected, _ = reimport(MASTER_RIGS.parent / "VAT_HumanoidMasterRig.fbx")
        for path in args.campaign:
            validate_campaign(path, expected)
    else:
        for hero in args.character or HEROES:
            validate(hero, args.models, args.master_rigs)
