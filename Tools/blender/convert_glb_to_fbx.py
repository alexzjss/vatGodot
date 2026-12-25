"""Convert a binary glTF to an FBX using Blender's bundled importers."""

import argparse
import json
from pathlib import Path
import struct
import subprocess
import sys
from tempfile import TemporaryDirectory

import bmesh
import bpy


def import_glb(source):
    with source.open("rb") as file:
        magic, version, _ = struct.unpack("<4sII", file.read(12))
        length, chunk_type = struct.unpack("<I4s", file.read(8))
        if magic != b"glTF" or version != 2 or chunk_type != b"JSON":
            raise ValueError(f"GLB 2.0 inválido: {source}")
        extensions = set(json.loads(file.read(length)).get("extensionsRequired", []))

    if extensions & {"EXT_meshopt_compression", "EXT_texture_webp", "KHR_mesh_quantization"}:
        with TemporaryDirectory(prefix="vat-glb-") as directory:
            compatible = Path(directory) / "compatible.glb"
            script = Path(__file__).with_name("normalize_glb.mjs")
            subprocess.run(["node", str(script), str(source), str(compatible)], check=True)
            return bpy.ops.import_scene.gltf(filepath=str(compatible))

    return bpy.ops.import_scene.gltf(filepath=str(source))


def is_animated(obj):
    while obj is not None:
        if obj.type == "ARMATURE" or obj.animation_data is not None:
            return True
        obj = obj.parent
    return False


def prepare_mesh(obj):
    mesh = obj.data
    mesh.validate(clean_customdata=False)
    if not mesh.has_custom_normals and mesh.shape_keys is None:
        editable = bmesh.new()
        try:
            editable.from_mesh(mesh)
            bmesh.ops.recalc_face_normals(editable, faces=list(editable.faces))
            editable.to_mesh(mesh)
        finally:
            editable.free()
    mesh.update()


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("source", type=Path)
    parser.add_argument("destination", type=Path)
    args = parser.parse_args(sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else [])
    source = args.source.resolve()
    destination = args.destination.resolve()
    if source.suffix.lower() != ".glb" or not source.is_file():
        parser.error(f"arquivo GLB inexistente ou inválido: {source}")
    if destination.suffix.lower() != ".fbx":
        parser.error("a saída precisa ter extensão .fbx")

    bpy.ops.wm.read_factory_settings(use_empty=True)
    if "FINISHED" not in import_glb(source):
        raise RuntimeError(f"não foi possível importar {source}")
    meshes = [obj for obj in bpy.context.scene.objects if obj.type == "MESH"]
    if not meshes:
        raise ValueError(f"não há malhas em {source}")

    bpy.ops.object.select_all(action="DESELECT")
    for obj in meshes:
        if obj.data.users > 1:
            obj.data = obj.data.copy()
        prepare_mesh(obj)
        if not (obj.children or obj.data.shape_keys or obj.find_armature() or is_animated(obj)):
            obj.select_set(True)

    static_count = len(bpy.context.selected_objects)
    if static_count:
        bpy.context.view_layer.objects.active = bpy.context.selected_objects[0]
        bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)

    destination.parent.mkdir(parents=True, exist_ok=True)
    result = bpy.ops.export_scene.fbx(
        filepath=str(destination),
        object_types={"ARMATURE", "EMPTY", "MESH"},
        axis_forward="-Z",
        axis_up="Y",
        apply_unit_scale=True,
        apply_scale_options="FBX_SCALE_UNITS",
        use_space_transform=True,
        bake_space_transform=False,
        mesh_smooth_type="OFF",
        add_leaf_bones=False,
        bake_anim_use_all_actions=False,
        path_mode="COPY",
        embed_textures=True,
    )
    if "FINISHED" not in result or not destination.is_file() or not destination.stat().st_size:
        raise RuntimeError(f"não foi possível exportar {destination}")
    print(f"GLB -> FBX: {len(meshes)} malhas, {static_count} com transforms aplicados")
    print(f"{destination} ({destination.stat().st_size} bytes)")


if __name__ == "__main__":
    main()
