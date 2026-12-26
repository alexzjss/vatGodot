"""Render a campaign character and its original reference into one QC PNG."""

import argparse
from pathlib import Path
import subprocess
import sys
from tempfile import TemporaryDirectory

import bpy
from mathutils import Vector


def subject_bounds():
    depsgraph = bpy.context.evaluated_depsgraph_get()
    points = []
    for obj in bpy.context.scene.objects:
        if obj.type == "MESH" and not obj.hide_render:
            evaluated = obj.evaluated_get(depsgraph)
            points.extend(evaluated.matrix_world @ Vector(point) for point in evaluated.bound_box)
    if not points:
        raise ValueError("No renderable meshes were found")
    low = Vector(tuple(min(point[i] for point in points) for i in range(3)))
    high = Vector(tuple(max(point[i] for point in points) for i in range(3)))
    return (low + high) / 2, max(high - low)


def point_at(obj, target):
    obj.rotation_euler = (target - obj.location).to_track_quat("-Z", "Y").to_euler()


def render(args):
    bpy.ops.wm.open_mainfile(filepath=str(args.blend))
    scene = bpy.context.scene
    focus, size = subject_bounds()
    if size <= 0:
        raise ValueError("Subject has no measurable size")
    for obj in scene.objects:
        if obj.type == "LIGHT":
            obj.hide_render = True
    scene.world = bpy.data.worlds.new("Campaign QC")
    scene.world.use_nodes = True
    scene.world.node_tree.nodes["Background"].inputs[0].default_value = (.065, .075, .09, 1)
    for offset, strength, diameter in [
        ((-1, -2, 2), 150, .9), ((1, -1, .7), 60, 1.1), ((.5, 1, 1.5), 170, .8),
    ]:
        lamp = bpy.data.lights.new("Campaign QC Light", "AREA")
        lamp.energy, lamp.size = strength * size**2, diameter * size
        light = bpy.data.objects.new(lamp.name, lamp)
        scene.collection.objects.link(light)
        light.location = focus + Vector(offset) * size
        point_at(light, focus)
    scene.render.engine = "BLENDER_EEVEE_NEXT"
    scene.eevee.taa_render_samples = 32
    scene.render.film_transparent = False
    scene.render.use_compositing = False
    scene.render.use_sequencer = False
    scene.render.use_border = False
    camera = bpy.data.objects.new("Campaign QC Camera", bpy.data.cameras.new("Campaign QC Camera"))
    scene.collection.objects.link(camera)
    scene.camera = camera
    camera.data.type = "ORTHO"
    camera.data.clip_end = size * 10
    camera.data.ortho_scale = size * 1.12
    if args.portrait:
        focus.z += size * .268
        camera.data.ortho_scale = size * .57
    camera.location = focus + Vector((args.azimuth, -2.5, .13)) * size
    point_at(camera, focus)
    scene.render.resolution_x = scene.render.resolution_y = args.panel_size
    scene.render.resolution_percentage = 100
    scene.render.image_settings.file_format = "PNG"
    scene.render.image_settings.color_mode = "RGB"
    args.output.parent.mkdir(parents=True, exist_ok=True)
    with TemporaryDirectory(dir=args.output.parent) as work:
        panel = Path(work) / "model.png"
        scene.render.filepath = str(panel)
        bpy.ops.render.render(write_still=True)
        dimensions = f"{args.panel_size}x{args.panel_size}"
        subprocess.run([
            "montage", "-font", "DejaVu-Sans", "-pointsize", str(max(16, args.panel_size // 40)),
            "-background", "#181c24", "-fill", "white", "-label", "Arte 2D original",
            f"{args.reference}[0]", "-label", "Modelo 3D", str(panel),
            "-tile", "2x1", "-geometry", f"{dimensions}+6+6", str(args.output),
        ], check=True)
    print(f"QC: {args.output}", flush=True)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--blend", type=Path, required=True)
    parser.add_argument("--reference", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--panel-size", type=int, default=1440)
    parser.add_argument("--azimuth", type=float, default=.65)
    parser.add_argument("--portrait", action="store_true")
    args = parser.parse_args(sys.argv[sys.argv.index("--")+1:] if "--" in sys.argv else [])
    if not args.blend.is_file() or not args.reference.is_file():
        parser.error("--blend and --reference must be existing files")
    if args.output.suffix.lower() != ".png" or args.panel_size < 64:
        parser.error("Specify a PNG output and a panel size of at least 64")
    render(args)
