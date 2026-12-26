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


def import_glb(source, web_model=False):
    with source.open("rb") as file:
        magic, version, _ = struct.unpack("<4sII", file.read(12))
        length, chunk_type = struct.unpack("<I4s", file.read(8))
        if magic != b"glTF" or version != 2 or chunk_type != b"JSON":
            raise ValueError(f"GLB 2.0 inválido: {source}")
        extensions = set(json.loads(file.read(length)).get("extensionsRequired", []))

    if web_model or extensions & {"EXT_meshopt_compression", "EXT_texture_webp", "KHR_mesh_quantization"}:
        with TemporaryDirectory(prefix="vat-glb-") as directory:
            compatible = Path(directory) / "compatible.glb"
            script = Path(__file__).with_name("normalize_glb.mjs")
            command = ["node", str(script), str(source), str(compatible)]
            if web_model:
                command.append("--web-look")
            subprocess.run(command, check=True)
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


def expose_web_atlas(material):
    if not material.use_nodes:
        return
    tree = material.node_tree
    shader = next((node for node in tree.nodes if node.type == "BSDF_PRINCIPLED"), None)
    if shader is None or not shader.inputs["Base Color"].is_linked:
        return
    mix = shader.inputs["Base Color"].links[0].from_node
    if mix.type != "MIX_RGB" or mix.blend_type != "MULTIPLY":
        return
    sources = [link.from_node for socket in mix.inputs[1:] for link in socket.links]
    if {node.type for node in sources} != {"TEX_IMAGE", "VERTEX_COLOR"}:
        return
    atlas = next(node for node in sources if node.type == "TEX_IMAGE")
    tree.links.new(atlas.outputs["Color"], shader.inputs["Base Color"])
    if shader.inputs["Alpha"].is_linked:
        tree.links.new(atlas.outputs["Alpha"], shader.inputs["Alpha"])


def apply_web_cloth_color(obj):
    color = obj.data.get("colorOut")
    if not obj.name.startswith("cloth_") or color is None or len(color) != 3:
        return
    material = bpy.data.materials.new(obj.name)
    material.use_nodes = True
    material.diffuse_color = (*color, 1)
    shader = material.node_tree.nodes.get("Principled BSDF")
    shader.inputs["Base Color"].default_value = material.diffuse_color
    shader.inputs["Roughness"].default_value = 1
    obj.data.materials[0] = material


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("source", type=Path)
    parser.add_argument("destination", type=Path)
    parser.add_argument("--web-model", action="store_true")
    args = parser.parse_args(sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else [])
    source = args.source.resolve()
    destination = args.destination.resolve()
    if source.suffix.lower() != ".glb" or not source.is_file():
        parser.error(f"arquivo GLB inexistente ou inválido: {source}")
    if destination.suffix.lower() != ".fbx":
        parser.error("a saída precisa ter extensão .fbx")

    bpy.ops.wm.read_factory_settings(use_empty=True)
    if "FINISHED" not in import_glb(source, args.web_model):
        raise RuntimeError(f"não foi possível importar {source}")
    meshes = [obj for obj in bpy.context.scene.objects if obj.type == "MESH"]
    if not meshes:
        raise ValueError(f"não há malhas em {source}")

    if args.web_model:
        for material in bpy.data.materials:
            expose_web_atlas(material)

    bpy.ops.object.select_all(action="DESELECT")
    for obj in meshes:
        if obj.data.users > 1:
            obj.data = obj.data.copy()
        if args.web_model:
            apply_web_cloth_color(obj)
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
