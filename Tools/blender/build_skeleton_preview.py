"""Gera a prévia HTML autocontida do esqueleto mestre (Python puro, sem Blender).

python3 Tools/blender/build_skeleton_preview.py saida/vat_skeleton_preview.html
"""
import json
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import vat_animations as animations
import vat_skeleton_spec as spec


def compact(pose):
    return {"angles": {bone: [round(v, 1) for v in angles] for bone, angles in pose["angles"].items()},
            "hips": [round(v, 4) for v in pose["hips"]]}


def main():
    output = Path(sys.argv[1] if len(sys.argv) > 1 else "vat_skeleton_preview.html")
    data = spec.manifest()
    data["poses"] = {preset: spec.build_poses(preset) for preset in spec.PRESETS}
    for bone in data["bones"]:
        if bone["name"] == "Hips":
            bone["axes"] = spec.axes("Hips")
    data["fps"] = animations.FPS
    data["animations"] = {clip.name: {
        "label": clip.label, "inspiration": clip.inspiration, "loop": clip.loop, "hit": clip.hit, "speed": clip.speed,
        "frames": {preset: [compact(pose) for pose in animations.solve_clip(clip.name, preset)]
                   for preset in spec.PRESETS},
    } for clip in animations.CLIPS}
    template = Path(__file__).with_name("skeleton_preview_template.html").read_text(encoding="utf-8")
    payload = json.dumps(data, ensure_ascii=False, separators=(",", ":"))
    output.parent.mkdir(parents=True, exist_ok=True)
    output.write_text(template.replace("/*DATA*/null", payload), encoding="utf-8")
    print(f"Prévia: {output.resolve()}")


if __name__ == "__main__":
    main()
