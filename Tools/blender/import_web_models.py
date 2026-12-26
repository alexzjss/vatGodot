"""Convert the existing model files from a sibling vatBattles checkout."""

import argparse
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path
import subprocess
from uuid import NAMESPACE_URL, uuid5


DESTINATION = Path("Assets/_Project/Art/Models/ImportedFromWeb")
CONVERTER = Path(__file__).with_name("convert_glb_to_fbx.py").resolve()


def write_meta(path, asset, importer):
    meta = path.with_name(path.name + ".meta")
    if not meta.exists():
        guid = uuid5(NAMESPACE_URL, "https://github.com/alexzjss/vatGodot/" + asset.as_posix())
        meta.write_text(f"fileFormatVersion: 2\nguid: {guid.hex}\n" + importer, encoding="utf-8")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("fighters", type=Path)
    parser.add_argument("--blender", default="blender")
    parser.add_argument("--jobs", type=int, default=4)
    args = parser.parse_args()
    root = Path(__file__).resolve().parents[2]
    source = args.fighters.resolve()
    models = sorted(source.rglob("*.glb"))
    if not models or args.jobs < 1:
        parser.error("Informe a pasta fighters com GLBs e pelo menos um processo.")

    def convert(model):
        relative = model.relative_to(source)
        asset = DESTINATION / relative.with_suffix(".fbx")
        output = root / asset
        command = [args.blender, "-b", "-t", "1", "--python-exit-code", "1",
                   "--python", str(CONVERTER), "--", "--web-model", str(model), str(output)]
        result = subprocess.run(command, text=True, stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
        if result.returncode:
            return relative, result.stdout
        return relative, None

    with ThreadPoolExecutor(max_workers=args.jobs) as pool:
        results = list(pool.map(convert, models))
    failures = [(relative, log) for relative, log in results if log is not None]
    for relative, log in failures:
        print(f"Falha: {relative}\n{log}")
    if failures:
        raise SystemExit(1)

    assets = [DESTINATION / model.relative_to(source).with_suffix(".fbx") for model in models]
    folders = {parent for asset in assets for parent in asset.parents if DESTINATION in (parent, *parent.parents)}
    for folder in sorted(folders):
        write_meta(root / folder, folder, "folderAsset: yes\nDefaultImporter:\n  externalObjects: {}\n")
    for asset in assets:
        write_meta(root / asset, asset, """ModelImporter:
  serializedVersion: 22200
  materials:
    materialImportMode: 2
  meshes:
    globalScale: 1
    useFileScale: 1
    preserveHierarchy: 1
    weldVertices: 0
    importBlendShapes: 1
  tangentSpace:
    normalImportMode: 0
""")
    bases = sum(model.name == "model.glb" for model in models)
    print(f"{len(models)}/{len(models)} FBXs exportados: {bases} modelos-base, {len(models)-bases} trajes.")


if __name__ == "__main__":
    main()
