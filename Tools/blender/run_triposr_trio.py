"""Reconstruct meshes from prepared images or the trio concept sheets with TripoSR."""

import argparse
import os
from pathlib import Path
import runpy
import sys
import types

from PIL import Image, ImageDraw
import numpy as np
from scipy.ndimage import binary_fill_holes
import torch


REPO = Path(__file__).resolve().parents[2]
CACHE = Path.home() / ".cache"
SHEETS = REPO / "Assets/_Project/Art/Concept"
# Pixel coordinates in the original 1344 × 756 drawings.
CROPS = {
    "Shinkai": {
        "body": (39, 31, 318, 541),
        "back": (618, 31, 892, 541),
        "hair": (37, 548, 187, 677),
        "hair-back": (513, 546, 663, 677),
        "blade": (974, 553, 1306, 593),
    },
    "Thomas": {
        "body": (59, 22, 245, 452),
        "back": (609, 22, 794, 452),
        "hair": (56, 452, 195, 572),
        "hair-back": (601, 452, 739, 573),
    },
    "Mikhail": {
        "body": (12, 43, 395, 737),
        "back": (556, 43, 937, 737),
        "hair": (886, 469, 1012, 570),
        "hair-back": (882, 612, 1013, 718),
        "blade": (1144, 543, 1321, 738),
    },
}
MIKHAIL_BLADE = [(1145, 736), (1185, 675), (1265, 609), (1260, 598),
                  (1272, 591), (1307, 544), (1320, 555), (1288, 608),
                  (1279, 628), (1223, 677), (1181, 721)]


def crop_inputs(output):
    output.mkdir(parents=True, exist_ok=True)
    inputs = []
    for hero, pieces in CROPS.items():
        with Image.open(SHEETS / f"{hero.lower()}_sheet.png") as drawing:
            sheet = Image.new("RGB", drawing.size, "white")
            sheet.paste(drawing, mask=drawing.getchannel("A"))
        for part, box in pieces.items():
            item = sheet.crop(box)
            if part == "blade":
                if hero == "Mikhail":
                    mask = Image.new("1", item.size)
                    ImageDraw.Draw(mask).polygon([(x-box[0], y-box[1]) for x, y in MIKHAIL_BLADE], 1)
                    item = Image.composite(item, Image.new("RGB", item.size, "white"), mask)
                item = item.rotate(219 if hero == "Mikhail" else 90, expand=True, fillcolor="white")
                pigment = np.asarray(item).min(axis=2)
                foreground = binary_fill_holes(pigment < 246)
                mask = Image.fromarray(np.uint8(foreground)*255)
                item.putalpha(mask)
                item = item.crop(mask.getbbox())
            path = output / f"{hero}-{part}.png"
            item.save(path)
            if part not in {"back", "hair-back"}:
                inputs.append(path)
    return inputs


def use_cpu_marching_cubes():
    from skimage.measure import marching_cubes

    module = types.ModuleType("torchmcubes")

    def extract(volume, threshold):
        vertices, faces, _, _ = marching_cubes(
            volume.detach().cpu().float().numpy(), threshold,
            gradient_direction="ascent", allow_degenerate=False,
        )
        return (
            torch.as_tensor(vertices[:, ::-1].copy(), device=volume.device),
            torch.as_tensor(np.ascontiguousarray(faces), dtype=torch.long, device=volume.device),
        )

    module.marching_cubes = extract
    sys.modules["torchmcubes"] = module


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--triposr", type=Path, default=CACHE / "TripoSR")
    parser.add_argument("--weights", default=str(CACHE / "vat-triposr-weights"))
    parser.add_argument("--output", type=Path, default=CACHE / "vat-triposr-out")
    parser.add_argument("--device", default="cuda:0" if torch.cuda.is_available() else "cpu")
    parser.add_argument("--resolution", type=int, default=256)
    source = parser.add_mutually_exclusive_group()
    source.add_argument("--only", nargs="+", metavar="HERO-PART")
    source.add_argument("--image", action="append", type=Path, metavar="PATH")
    args = parser.parse_args()
    if args.device.startswith("cuda") and not torch.cuda.is_available():
        parser.error(f"{args.device} is not available")
    if args.image:
        inputs = [path.resolve() for path in args.image]
        if any(not path.is_file() for path in inputs):
            parser.error("Every --image must be an existing file")
        if len({path.stem for path in inputs}) != len(inputs):
            parser.error("--image filenames must have unique stems")
        (args.output / "inputs").mkdir(parents=True, exist_ok=True)
    else:
        inputs = crop_inputs(args.output / "inputs")
    if args.only:
        wanted = set(args.only)
        inputs = [path for path in inputs if path.stem in wanted]
        if {path.stem for path in inputs} != wanted:
            parser.error(f"Unknown input: {', '.join(sorted(wanted - {p.stem for p in inputs}))}")
    os.environ.setdefault("U2NET_HOME", str(CACHE / "vat-rembg-models"))
    use_cpu_marching_cubes()
    print(f"TripoSR: {args.device}, {len(inputs)} inputs, grid {args.resolution}³", flush=True)
    sys.path.insert(0, str(args.triposr))
    sys.argv = [
        str(args.triposr / "run.py"), *(str(path) for path in inputs),
        "--device", args.device, "--mc-resolution", str(args.resolution),
        "--pretrained-model-name-or-path", args.weights,
        "--output-dir", str(args.output), "--model-save-format", "glb",
    ]
    runpy.run_path(sys.argv[0], run_name="__main__")
    for index, path in enumerate(inputs):
        generated = args.output / str(index)
        (generated / "mesh.glb").replace(args.output / f"{path.stem}.glb")
        (generated / "input.png").replace(args.output / "inputs" / f"{path.stem}-conditioned.png")
        generated.rmdir()


if __name__ == "__main__":
    main()
