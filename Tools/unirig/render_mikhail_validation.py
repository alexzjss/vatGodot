"""Render a labeled Mikhail contact sheet and WebP using Blender and Pillow."""

import argparse
import json
import subprocess
import sys
import tempfile
from pathlib import Path


CLIPS = {
    "Run": (4, 10, 16, 22),
    "Attack_Light_1": (8, 14, 19, 26),
    "Attack_Light_2": (10, 16, 21, 28),
    "Attack_Light_3": (10, 23, 29, 38),
    "Attack_Light_4": (12, 29, 35, 43),
    "Skill_Wakaze": (30, 39, 46, 58),
    "Skill_CanhaoDeAura": (45, 52, 66, 79),
}


def schedule(path, step):
    metadata = json.loads(path.read_text(encoding="utf-8"))
    fps = metadata["fps"]
    if fps != 30:
        raise ValueError(f"Expected 30 fps metadata, found {fps}")
    clips = {clip["name"]: clip for clip in metadata["clips"]}
    plan = []
    for name, (windup, peak, follow, recovery) in CLIPS.items():
        clip = clips[name]
        last = clip["frame_count"] - 1
        impacts = [event["frame"] for event in clip["SkillEvents"] if event["event_type"] == "impact"]
        keys = [0, windup, impacts[0] if impacts else peak, follow, recovery]
        if sorted(set(keys)) != keys or keys[-1] > last:
            raise ValueError(f"Invalid contact frames {keys} for {name} (last frame {last})")
        preview = list(range(0, last + 1, step))
        if preview[-1] != last:
            preview.append(last)
        plan.append(dict(name=name, keys=keys, preview=preview, fps=fps))
    return plan


def build_stage(bpy, scene, rig):
    from mathutils import Vector

    def material(name, color, roughness):
        m = bpy.data.materials.new(name)
        m.diffuse_color = (*color, 1)
        m.use_nodes = True
        shader = m.node_tree.nodes.get("Principled BSDF")
        shader.inputs["Base Color"].default_value = m.diffuse_color
        shader.inputs["Roughness"].default_value = roughness
        return m

    bpy.ops.mesh.primitive_plane_add(size=200)
    floor = bpy.context.object
    floor.name = "Validation floor"
    floor.data.materials.append(material("Graphite blue", (.085, .12, .16), .78))
    vertices, faces = [], []
    for i in range(-24, 25):
        a, b = i * .25 - .00125, i * .25 + .00125
        for points in (((a, -6), (b, -6), (b, 6), (a, 6)),
                       ((-6, a), (6, a), (6, b), (-6, b))):
            n = len(vertices)
            vertices.extend((x, y, .0003) for x, y in points)
            faces.append((n, n + 1, n + 2, n + 3))
    mesh = bpy.data.meshes.new("25 cm grid")
    mesh.from_pydata(vertices, [], faces)
    grid = bpy.data.objects.new(mesh.name, mesh)
    scene.collection.objects.link(grid)
    grid.data.materials.append(material("Grid blue", (.15, .22, .29), .83))

    scene.world = bpy.data.worlds.new("Validation ambient")
    scene.world.use_nodes = True
    background = scene.world.node_tree.nodes.get("Background")
    background.inputs["Color"].default_value = (.38, .49, .67, 1)
    background.inputs["Strength"].default_value = .28

    def area(name, xyz, rgb, watts, size):
        data = bpy.data.lights.new(name, "AREA")
        data.energy, data.color, data.shape, data.size = watts, rgb, "DISK", size
        obj = bpy.data.objects.new(name, data)
        scene.collection.objects.link(obj)
        obj.location = xyz
        obj.rotation_euler = (Vector((0, -.55, .92)) - obj.location).to_track_quat("-Z", "Y").to_euler()

    area("Warm key", (-3.4, -4.8, 5.6), (1, .83, .68), 660, 3.7)
    area("Cool fill", (3.0, -2.5, 3.4), (.54, .72, 1), 330, 4.5)
    area("Blue rim", (1.5, 3.3, 4.4), (.56, .78, 1), 750, 2.9)
    camera = bpy.data.objects.new("Three-quarter hero", bpy.data.cameras.new("Three-quarter hero"))
    scene.collection.objects.link(camera)
    scene.camera = camera
    camera.data.type = "ORTHO"
    root_bone = rig.pose.bones["Root"]
    origin = rig.matrix_world @ root_bone.bone.head_local

    def frame_actor(name):
        current = rig.matrix_world @ root_bone.head
        offset = current - origin
        offset.z = 0.
        target = origin + offset * .90 + Vector((.01, -.02, 1.00))
        camera.data.ortho_scale = 3.65 if name == "Attack_Light_4" else 3.4
        camera.location = target + Vector((-3.7, -7.8, 2.7))
        camera.rotation_euler = (target - camera.location).to_track_quat("-Z", "Y").to_euler()

    return frame_actor


def blender_render(args):
    import bpy

    bpy.ops.wm.open_mainfile(filepath=str(args.input))
    scene = bpy.context.scene
    rig = next((o for o in scene.objects if o.type == "ARMATURE" and "Socket_Weapon_R" in o.pose.bones), None)
    if rig is None or not any(o.parent == rig and o.parent_bone == "Socket_Weapon_R" for o in scene.objects):
        raise ValueError("Expected the animated Humanoid Master rig with its mounted katana")
    rig.animation_data.use_nla = False
    scene.render.engine = "CYCLES"
    scene.render.resolution_percentage = 100
    scene.render.image_settings.file_format = "PNG"
    scene.render.image_settings.color_mode = "RGB"
    scene.render.image_settings.compression = 15
    scene.render.film_transparent = False
    scene.render.use_persistent_data = True
    scene.cycles.use_denoising = True
    scene.cycles.max_bounces = 4
    scene.cycles.diffuse_bounces = 2
    scene.cycles.glossy_bounces = 2
    scene.view_settings.view_transform = "AgX"
    if args.device != "CPU":
        prefs = bpy.context.preferences.addons["cycles"].preferences
        prefs.compute_device_type = args.device
        prefs.refresh_devices()
        eligible = [d for d in prefs.devices if d.type == args.device]
        if not eligible:
            raise RuntimeError(f"No Cycles {args.device} device; use --device CPU or another supported backend")
        for d in prefs.devices:
            d.use = d in eligible
        scene.cycles.device = "GPU"
        print(f"Cycles {args.device}: {', '.join(d.name for d in eligible)}", flush=True)
    else:
        scene.cycles.device = "CPU"
    track_camera = build_stage(bpy, scene, rig)
    plan = json.loads(args.plan.read_text(encoding="utf-8"))
    for clip in plan:
        name = clip["name"]
        action = bpy.data.actions.get(name)
        if action is None or clip["preview"][-1] != round(action.frame_range[1]):
            raise ValueError(f"{name}: action missing or frame range disagrees with event metadata")
        rig.animation_data.action = action
        for kind, size, samples, frames in (
            ("tile", args.tile_size, args.samples, clip["keys"]),
            ("preview", args.preview_size, args.preview_samples, clip["preview"]),
        ):
            scene.render.resolution_x = scene.render.resolution_y = size
            scene.cycles.samples = samples
            for frame in frames:
                scene.frame_set(frame)
                track_camera(name)
                scene.render.filepath = str(args.plan.parent / f"{kind}_{name}_{frame:03}.png")
                bpy.ops.render.render(write_still=True)
        print(f"Rendered {name}: {len(clip['keys'])} tiles + {len(clip['preview'])} preview frames", flush=True)


def assemble(args, plan, folder):
    from PIL import Image, ImageDraw, ImageFont

    def font(size):
        return ImageFont.truetype(args.font, size) if args.font else ImageFont.load_default(size=size)

    def open_frame(kind, clip, frame):
        path = folder / f"{kind}_{clip['name']}_{frame:03}.png"
        with Image.open(path) as image:
            return image.convert("RGB")

    bg, panel = "#0e151e", "#182431"
    white, secondary = "#f1f5fc", "#adbfce"
    gap, title, bar = 12, 95, 55
    n = args.tile_size
    width, height = 5 * n + 6 * gap, title + len(plan) * (n + bar + gap)
    sheet = Image.new("RGB", (width, height), bg)
    canvas = ImageDraw.Draw(sheet)
    canvas.text((gap + 10, 14), "MIKHAIL  /  MOTION VALIDATION", font=font(33), fill=white)
    canvas.text((gap + 10, 57), "HUNYUAN3D-2  •  NEURAL SKIN  /  30 FPS  /  25 CM FLOOR GRID",
                font=font(17), fill=secondary)
    phase = ("START", "ANTICIPATION / CHARGE", "PEAK / IMPACT", "FOLLOW-THROUGH", "RECOVERY")
    running = ("STRIKE", "LOAD", "DRIVE", "FLIGHT", "CYCLE RETURN")
    main_font, small_font = font(21), font(15)
    for row, clip in enumerate(plan):
        y = title + row * (n + bar + gap)
        for column, frame in enumerate(clip["keys"]):
            x = gap + column * (n + gap)
            sheet.paste(open_frame("tile", clip, frame), (x, y))
            canvas.rectangle((x, y + n, x + n - 1, y + n + bar - 1), fill=panel)
            canvas.text((x + 10, y + n + 4), clip["name"], font=main_font, fill=white)
            label = (running if clip["name"] == "Run" else phase)[column]
            canvas.text((x + 10, y + n + 30), f"{label}  /  FRAME {frame:03}", font=small_font, fill=secondary)
    sheet.save(args.contact, optimize=True)

    frames, durations = [], []
    for i, clip in enumerate(plan, start=1):
        seq = clip["preview"]
        timeline = [round(f * 1000 / clip["fps"]) for f in seq]
        durations.extend(b - a for a, b in zip(timeline, timeline[1:]))
        durations.append(350)
        for frame in seq:
            n = args.preview_size
            page = Image.new("RGB", (n, n + 34), panel)
            page.paste(open_frame("preview", clip, frame), (0, 0))
            draw = ImageDraw.Draw(page)
            draw.text((8, n + 4), clip["name"], font=font(15), fill=white)
            draw.text((n - 60, n + 5), f"F{frame:03}", font=font(14), fill=secondary)
            draw.rectangle((0, n + 28, round((n - 1) * (i - 1 + frame / seq[-1]) / len(plan)), n + 33),
                           fill="#61bdce")
            frames.append(page)
    frames[0].save(args.webp, save_all=True, append_images=frames[1:], duration=durations,
                   loop=0, quality=83, method=4)


def main(argv):
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--input", type=Path, required=True)
    parser.add_argument("--device", choices=("CUDA", "OPTIX", "CPU"), default="CUDA")
    parser.add_argument("--tile-size", type=int, default=512)
    parser.add_argument("--preview-size", type=int, default=352)
    parser.add_argument("--samples", type=int, default=16)
    parser.add_argument("--preview-samples", type=int, default=8)
    parser.add_argument("--plan", type=Path, help=argparse.SUPPRESS)
    parser.add_argument("--blender", type=Path)
    parser.add_argument("--events", type=Path)
    parser.add_argument("--contact", type=Path)
    parser.add_argument("--webp", type=Path)
    parser.add_argument("--font", type=Path, help="Optional font for preview labels")
    parser.add_argument("--preview-step", type=int, default=1)
    args = parser.parse_args(argv)
    if args.plan:
        blender_render(args)
        return
    for name in ("input", "events", "blender"):
        path = getattr(args, name)
        if path is None or not path.expanduser().is_file():
            parser.error(f"--{name} must name an existing file")
        setattr(args, name, path.expanduser().resolve())
    for name, suffix in (("contact", ".png"), ("webp", ".webp")):
        path = getattr(args, name)
        if path is None or path.suffix.lower() != suffix:
            parser.error(f"--{name} must name a {suffix} output")
        path = path.expanduser().resolve()
        path.parent.mkdir(parents=True, exist_ok=True)
        setattr(args, name, path)
    if min(args.samples, args.preview_samples, args.preview_step) < 1 or min(args.tile_size, args.preview_size) < 240:
        parser.error("Sizes must be at least 240 and sample counts and preview step must be positive")
    if args.font:
        args.font = str(args.font.expanduser())
    plan = schedule(args.events, args.preview_step)
    with tempfile.TemporaryDirectory(prefix="mikhail-render-", dir=args.contact.parent) as work:
        folder = Path(work)
        manifest = folder / "plan.json"
        manifest.write_text(json.dumps(plan), encoding="utf-8")
        cmd = [str(args.blender), "--background", "--factory-startup", "--python-exit-code", "1",
               "--python", str(Path(__file__).resolve()), "--", "--input", str(args.input),
               "--plan", str(manifest), "--device", args.device]
        for option in ("tile_size", "preview_size", "samples", "preview_samples"):
            cmd.extend(("--" + option.replace("_", "-"), str(getattr(args, option))))
        subprocess.run(cmd, check=True)
        assemble(args, plan, folder)
    for path in (args.contact, args.webp):
        print(f"{path}: {path.stat().st_size} bytes", flush=True)


if __name__ == "__main__":
    main(sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else sys.argv[1:])
