"""Render seven reimported VAT FBXs; compose PNG and WebP using system Python and Pillow."""

import argparse
import math
from pathlib import Path
import subprocess
import sys

SHOWCASE = (
    ("raijin", "Raijin", "Shinkai", "#ffd03c"),
    ("mil_trovoes", "Mil Trovões", "Shinkai", "#ffd03c"),
    ("suplex", "Suplex", "Thomas", "#52ff6e"),
    ("soco_doentio", "Soco Doentio", "Thomas", "#52ff6e"),
    ("wakaze", "Wakaze", "Mikhail", "#6be8ff"),
    ("canhao_de_aura", "Canhão de Aura", "Mikhail", "#e0e7ff"),
    ("cruz_do_sol_nascente", "Cruz do Sol Nascente", "Kaiser", "#ff9e2c"),
)
RES = (420, 270)
STEP_MS = 83
PHASES = ("Antecipação", "Impacto", "Continuação", "Recuperação")


def compose(work, output):
    from PIL import Image, ImageDraw, ImageFont

    def font(size):
        return ImageFont.truetype("DejaVuSans.ttf", size)

    bg, white, muted = "#0b101a", "#f3f5fb", "#aeb8ca"
    gap = 18
    cell_w, cell_h = RES[0] // 2, RES[1] // 2
    label_w, title_h, row_h = 180, 85, cell_h + 13
    sheet = Image.new("RGB", (gap * 3 + label_w + cell_w * 4, title_h + row_h * len(SHOWCASE) + gap), bg)
    draw = ImageDraw.Draw(sheet)
    draw.text((gap, 13), "VÍNCULOS ALÉM DO TEMPO   /   ESTUDO DE MOVIMENTO 3D", font=font(21), fill=white)
    draw.text((gap, 43), "Sete habilidades · rig Humanoid mestre · quadros extraídos dos FBXs", font=font(14), fill=muted)
    for i, phase in enumerate(PHASES):
        draw.text((gap * 2 + label_w + cell_w * i, 64), phase, font=font(12), fill=muted)
    showcase, durations = [], []
    for index, (skill_id, name, actor, accent) in enumerate(SHOWCASE):
        folder = work / skill_id
        y = title_h + row_h * index
        draw.rectangle((gap, y + 24, gap + 3, y + 66), fill=accent)
        draw.text((gap + 12, y + 26), actor.upper(), font=font(12), fill=accent)
        draw.text((gap + 12, y + 48), name, font=font(13), fill=white)
        for i in range(len(PHASES)):
            with Image.open(folder / f"phase_{i}.png") as frame:
                sheet.paste(frame.resize((cell_w - 7, cell_h), Image.Resampling.LANCZOS),
                            (gap * 2 + label_w + cell_w * i, y))
        paths = sorted(folder.glob("motion_*.png"))
        for i, path in enumerate(paths):
            frame = Image.new("RGB", (RES[0], RES[1] + 63), bg)
            with Image.open(path) as picture:
                frame.paste(picture, (0, 42))
            overlay = ImageDraw.Draw(frame)
            overlay.text((14, 8), actor.upper(), font=font(10), fill=accent)
            overlay.text((14, 21), name, font=font(14), fill=white)
            overlay.text((RES[0] - 93, 14), f"RIG 3D · {index + 1}/{len(SHOWCASE)}", font=font(10), fill=muted)
            overlay.rectangle((0, RES[1] + 42, int(i / (len(paths) - 1) * RES[0]), RES[1] + 45), fill=accent)
            overlay.text((14, RES[1] + 48), "PRÉVIA DE ANIMAÇÃO  •  HUMANOID FBX", font=font(9), fill=muted)
            showcase.append(frame)
            durations.append(STEP_MS + (240 if i in (0, len(paths) - 1) else 0))
    sheet.save(output / "vat_skills_3d_contact_sheet.png", optimize=True)
    showcase[0].save(output / "vat_skills_3d_showcase.webp", save_all=True, append_images=showcase[1:],
                     duration=durations, loop=0, quality=86, method=4)
    print(f"Prévia: {len(SHOWCASE)} FBXs, {len(showcase)} quadros WebP, {len(SHOWCASE) * len(PHASES)} poses na folha.")


def render(args):
    from validate_skill_fbxs import import_clip
    from generate_skill_animations import FPS, read_catalog, root_at
    import bpy
    from mathutils import Vector

    def sphere(name, tint):
        bpy.ops.mesh.primitive_uv_sphere_add(segments=24, ring_count=12)
        obj = bpy.context.object
        obj.name = name
        obj.color = (*tint, 1)
        for poly in obj.data.polygons:
            poly.use_smooth = True
        return obj

    def stage():
        bpy.ops.mesh.primitive_plane_add(size=200)
        bpy.context.object.color = (.042, .059, .09, 1)
        for y in range(-14, 5):
            bpy.ops.mesh.primitive_cube_add(size=1, location=(0, y, .002))
            obj = bpy.context.object
            obj.scale = (10, .012, .002)
            obj.color = (.070, .095, .13, 1)
        bpy.ops.object.camera_add()
        cam = bpy.context.object
        cam.data.type = "ORTHO"
        cam.data.ortho_scale = 3.95
        scene = bpy.context.scene
        scene.camera = cam
        scene.render.engine = "BLENDER_WORKBENCH"
        scene.render.image_settings.file_format = "PNG"
        scene.render.resolution_x, scene.render.resolution_y = RES
        scene.render.resolution_percentage = 100
        scene.display.render_aa = "16"
        shading = scene.display.shading
        shading.light = "STUDIO"
        shading.color_type = "OBJECT"
        shading.show_cavity = True
        shading.cavity_type = "BOTH"
        shading.show_shadows = True
        shading.show_object_outline = False
        return cam

    def shift_camera(cam, center):
        focus = center + Vector((0, 0, .91))
        cam.location = focus + Vector((4.2, -6.2, 2.15))
        cam.rotation_euler = (focus - cam.location).to_track_quat("-Z", "Y").to_euler()

    sizes = {
        "Hips": (.17, .113, .145), "Spine": (.151, .103, .126), "Chest": (.179, .111, .115),
        "UpperChest": (.19, .108, .108), "Neck": (.046, .047, .065), "Head": (.087, .087, .119),
        "UpperArm": (.058, .054, 0), "LowerArm": (.045, .041, 0), "Hand": (.046, .033, 0),
        "UpperLeg": (.085, .077, 0), "LowerLeg": (.062, .058, 0), "Foot": (.050, .043, 0),
        "Toes": (.045, .034, 0),
    }
    specs = {spec["id"]: spec for spec in read_catalog(args.catalog)}
    for skill_id, _, _, hex_color in SHOWCASE:
        folder = args.work / skill_id
        folder.mkdir(parents=True, exist_ok=True)
        spec = specs[skill_id]
        rig, action = import_clip(args.fbx / (skill_id + ".fbx"))
        cam = stage()
        scene = bpy.context.scene
        first, last = action.frame_range
        accent = tuple((int(hex_color[i:i + 2], 16) / 255) ** 2.2 for i in (1, 3, 5))
        dark = (.089, .137, .209)
        parts = {}
        joints = {}
        for name, bone in rig.pose.bones.items():
            segment = name.split("_")[0]
            if segment not in sizes:
                continue
            tint = accent if segment in ("Chest", "UpperChest", "Hand") else (
                (.45, .55, .69) if segment == "Head" else dark)
            parts[name] = sphere(name + "_surface", tint)
            if segment in ("UpperArm", "LowerArm", "UpperLeg", "LowerLeg"):
                joints[name] = sphere(name + "_joint", tuple(x * .52 for x in accent))
        direction = Vector((0, -1, 0))
        face = sphere("Visor", (.028, .048, .084))

        def frame_at(frame, path):
            scene.frame_set(math.floor(frame), subframe=frame % 1)
            for name, obj in parts.items():
                bone = rig.pose.bones[name]
                start, end = (rig.matrix_world @ point for point in (bone.head, bone.tail))
                size = sizes[name.split("_")[0]]
                obj.location = (start + end) / 2
                obj.rotation_euler = (end - start).to_track_quat("Z", "Y").to_euler()
                obj.scale = (size[0], size[1], size[2] or (end - start).length * .61)
                if name in joints:
                    joint = joints[name]
                    joint.location = start
                    joint.scale = (size[0] * .86,) * 3
            head = rig.pose.bones["Head"]
            turn = (rig.matrix_world @ head.matrix @ head.bone.matrix_local.inverted()).to_quaternion()
            face.location = parts["Head"].location + turn @ (direction * .076 + Vector((0, 0, .014)))
            face.rotation_euler = turn.to_euler()
            face.scale = (.070, .016, .022)
            root = root_at(spec, (frame - first) / FPS)
            center = Vector((root.x, root.y, 0))
            shift_camera(cam, center)
            scene.render.filepath = str(path)
            bpy.ops.render.render(write_still=True)

        for index, phase in enumerate(spec["phases"]):
            at = phase["startSeconds"] + phase["durationSeconds"] * (.81 if index == 0 else .48)
            if index == 1:
                impacts = [e["timeSeconds"] for e in spec["events"] if e["kind"] == "DamageBox"]
                if impacts:
                    at = impacts[len(impacts) // 2]
            frame_at(first + at * FPS, folder / f"phase_{index}.png")
        count = math.ceil((last - first) * 12 / FPS)
        for i in range(count + 1):
            frame_at(first + (last - first) * i / count, folder / f"motion_{i:03}.png")
    subprocess.run(["python3", __file__, "--compose", str(args.work), str(args.output)], check=True)


def main():
    if sys.argv[1] == "--compose":
        compose(Path(sys.argv[2]), Path(sys.argv[3]))
        return
    sys.path.insert(0, str(Path(__file__).resolve().parent))
    from generate_skill_animations import script_args

    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("catalog", type=Path)
    parser.add_argument("fbx", type=Path)
    parser.add_argument("output", type=lambda value: Path(value).resolve())
    parser.add_argument("work", type=lambda value: Path(value).resolve())
    render(script_args(parser))


if __name__ == "__main__":
    main()
