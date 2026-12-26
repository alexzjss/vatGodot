"""Gera a prévia HTML autocontida do esqueleto mestre (Python puro, sem Blender).

python3 Tools/blender/build_skeleton_preview.py saida/vat_skeleton_preview.html
"""
import json
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import vat_skeleton_spec as spec


def main():
    output = Path(sys.argv[1] if len(sys.argv) > 1 else "vat_skeleton_preview.html")
    data = spec.manifest()
    data["poses"] = {preset: spec.build_poses(preset) for preset in spec.PRESETS}
    template = Path(__file__).with_name("skeleton_preview_template.html").read_text(encoding="utf-8")
    payload = json.dumps(data, ensure_ascii=False, separators=(",", ":"))
    output.parent.mkdir(parents=True, exist_ok=True)
    output.write_text(template.replace("/*DATA*/null", payload), encoding="utf-8")
    print(f"Prévia: {output.resolve()}")


if __name__ == "__main__":
    main()
