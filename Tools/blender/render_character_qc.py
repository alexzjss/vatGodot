"""Render front and three-quarter QC comparisons for a modular character."""

import argparse
from pathlib import Path
import subprocess
import sys
from tempfile import TemporaryDirectory

import bpy
from mathutils import Vector

sys.path.insert(0, str(Path(__file__).resolve().parent))
from build_trio_hybrid import CACHE, HEROES


def render(hero, directory):
    bpy.ops.wm.open_mainfile(filepath=str(directory / f"{hero}.blend"))
    scene = bpy.context.scene
    scene.render.engine = "BLENDER_EEVEE_NEXT"
    scene.eevee.taa_render_samples = 12
    scene.view_settings.view_transform = "Standard"
    scene.world = bpy.data.worlds.new("QC Backdrop")
    scene.world.color = (.09, .105, .125)
    for location, power, size in [((-2.1, -2.4, 2.7), 245, 1.4), ((2, -2, 2), 45, 2), ((0, 2, 3), 280, 2)]:
        light = bpy.data.lights.new("QC Key", "AREA")
        light.energy, light.size = power, size
        obj = bpy.data.objects.new(light.name, light)
        scene.collection.objects.link(obj)
        obj.location = location
        obj.rotation_euler = (Vector((0, 0, 1.2))-obj.location).to_track_quat("-Z", "Y").to_euler()
    camera = bpy.data.objects.new("QC Camera", bpy.data.cameras.new("QC Camera"))
    scene.collection.objects.link(camera)
    scene.camera = camera
    camera.data.type = "ORTHO"
    scene.render.image_settings.file_format = "PNG"
    scene.render.resolution_x, scene.render.resolution_y = 800, 920
    scene.render.resolution_percentage = 100
    body = bpy.data.objects[f"{hero}_Body"]
    outfit = [bpy.data.objects[f"{hero}_{name}"] for name in ("Costume", "Costume_Ink", "OutfitSkin")]
    output = directory / f"qc-{hero}-base-and-outfit.png"
    with TemporaryDirectory(dir=directory) as scratch:
        images = []
        for label, target, offset, zoom in [
            ("Frente", (0, 0, .89), (0, -3, .015), 1.98),
            ("Encaixe 3/4", (0, 0, 1.55), (1.48, -2.5, .06), .68),
        ]:
            camera.location = Vector(target)+Vector(offset)
            camera.rotation_euler = (Vector(target)-camera.location).to_track_quat("-Z", "Y").to_euler()
            camera.data.ortho_scale = zoom
            for dressed in (False, True):
                body.hide_render = dressed
                for obj in outfit:
                    obj.hide_render = not dressed
                    obj.hide_set(not dressed)
                title = "Traje Original" if dressed else "Corpo base"
                path = Path(scratch) / f"{len(images)}.png"
                scene.render.filepath = str(path)
                bpy.ops.render.render(write_still=True)
                images.extend(["-label", f"{hero} | {title} | {label}", str(path)])
        subprocess.run(["montage", "-font", "DejaVu-Sans", "-pointsize", "24",
                        "-background", "#181c24", "-fill", "white", *images,
                        "-tile", "2x2", "-geometry", "+4+4", str(output)], check=True)
    print(f"QC: {output}", flush=True)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--character", action="append", choices=HEROES)
    parser.add_argument("--blends", type=Path, default=CACHE / "vat-trio-blend")
    args = parser.parse_args(sys.argv[sys.argv.index("--")+1:] if "--" in sys.argv else [])
    for hero in args.character or HEROES:
        render(hero, args.blends)
