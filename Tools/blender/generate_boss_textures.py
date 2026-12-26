"""Paint the VRoid Base_Male UVs and the VAT garment/strand maps."""

import argparse
from io import BytesIO
import json
from pathlib import Path
import struct
from uuid import NAMESPACE_URL, uuid5

ROOT = Path(__file__).resolve().parents[2]
OUTPUT = ROOT / "Assets/_Project/Art/Models/Bosses"
BASE = ROOT / "AssetDownloads/Base_Male.glb"
SIZE = 2048
# id, asset name, skin, iris, hair, textile, secondary, trim
PROFILES = {
    "omega": ("Omega", "efd1c3", "79d6ff", "e2eaf8", "242e47", "365d94", "9accdf"),
    "azazel": ("Azazel", "e6dce2", "ffcb33", "252130", "292635", "181721", "eee9eb"),
    "trovao": ("TrovaoBranco", "dcb397", "805633", "25222b", "e1e7ed", "242832", "d4a448"),
    "trovao2": ("SegundoTrovaoBranco", "dcb397", "805633", "25222b", "ebedf0", "26262b", "c6c8ca"),
    "trent": ("Trent", "d4a88b", "85634d", "201c24", "292932", "19191f", "b91d35"),
    "cronos": ("Cronos", "e7d4cd", "f2b526", "d74775", "e2d9e4", "762e49", "ae8446"),
    "mamon": ("Mamon", "e8bb9c", "df354f", "b54859", "252430", "762032", "be303e"),
    "one": ("TheOne", "edc3a6", "4b9bed", "d6a94e", "41495b", "204c9a", "e2b45d"),
    "sirius": ("Sirius", "d3a58c", "6c99c3", "b98d49", "202f5c", "663045", "c5a262"),
    "samael": ("Samael", "83b29a", "b6ffe0", "254e47", "44685c", "263e39", "8ca291"),
    "kaiser": ("Kaiser", "a46b52", "c82946", "38262a", "24242b", "34252e", "c13045"),
    "kaizer": ("Kaizer", "e2aa8a", "f4a845", "a32829", "242230", "7d292b", "ed8b4a"),
    "morpheus": ("Morpheus", "e8c1a7", "e59a44", "202332", "242733", "214a48", "4eac9c"),
}


def glb(path):
    with path.open("rb") as source:
        magic, version, _ = struct.unpack("<4sII", source.read(12))
        size, kind = struct.unpack("<I4s", source.read(8))
        if (magic, version, kind) != (b"glTF", 2, b"JSON"):
            raise ValueError(f"Not a binary glTF 2.0: {path}")
        data = json.loads(source.read(size))
        source.read(8)
        return data, source.read()


def guid(asset):
    anchor = "/Bosses/"
    key = str(asset.resolve()).replace("\\", "/")
    if anchor in key:
        key = "Bosses/" + key.split(anchor, 1)[1]
    elif asset.name in {"Bosses", "Bosses.meta"}:
        key = asset.name
    return uuid5(NAMESPACE_URL, "vat-unity:boss:" + key).hex


def meta(asset, importer):
    Path(str(asset) + ".meta").write_text(
        f"fileFormatVersion: 2\nguid: {guid(asset)}\n{importer}", encoding="utf-8")


def folder_meta(asset):
    meta(asset, "folderAsset: yes\nDefaultImporter:\n  externalObjects: {}\n")


def texture_meta(asset, repeat=False):
    mode = int(not repeat)
    meta(asset, "TextureImporter:\n  internalIDToNameTable: []\n  externalObjects: {}\n"
         "  serializedVersion: 12\n  mipmaps:\n    enableMipMap: 1\n    sRGBTexture: 1\n"
         "  textureSettings:\n    serializedVersion: 2\n    filterMode: 2\n    aniso: 4\n"
         f"    wrapU: {mode}\n    wrapV: {mode}\n    wrapW: {mode}\n"
         "  maxTextureSize: 2048\n  textureType: 0\n  textureShape: 1\n")


def color(code):
    return np.array(ImageColor.getrgb("#" + code), dtype=np.float32)


def image_from(data, binary, slot):
    material = next(m for m in data["materials"] if slot in m["name"])
    tex = material["pbrMetallicRoughness"]["baseColorTexture"]["index"]
    view = data["bufferViews"][data["images"][data["textures"][tex]["source"]]["bufferView"]]
    start = view.get("byteOffset", 0)
    return Image.open(BytesIO(binary[start:start + view["byteLength"]])).convert("RGBA")


def save(pixels, path, repeat=False):
    img = pixels if isinstance(pixels, Image.Image) else Image.fromarray(np.uint8(np.clip(pixels, 0, 255)))
    img.save(path)
    texture_meta(path, repeat)


def face_map(source, tint, boss):
    src = np.asarray(source.resize((SIZE, SIZE), Image.Resampling.LANCZOS), dtype=np.float32)
    u, v = np.meshgrid(np.arange(SIZE, dtype=np.float32) / SIZE,
                       np.arange(SIZE, dtype=np.float32) / SIZE, sparse=True)
    shade = .53 if boss in {"omega", "one", "kaiser"} else .76
    rgb = color(tint) + (src[:, :, :3] - (249, 208, 179)) * shade
    rgb += (3.5 * np.exp(-(((u - .5) / .15)**2 + ((v - .48) / .19)**2)))[..., None]
    img = Image.fromarray(np.uint8(np.clip(rgb, 0, 255)))
    ink = ImageDraw.Draw(img)
    def polygon(points, paint):
        ink.polygon([(int(x*SIZE), int(y*SIZE)) for x,y in points], fill="#" + paint)
    if boss == "azazel":
        shadow = np.clip((.61-v+.033*np.cos((u-.5)*np.pi*2))*22,0,1)
        shaded = rgb * (1-shadow[...,None]*.37)
        shaded += shadow[...,None]*np.array([0,-8,2])
        img = Image.fromarray(np.uint8(np.clip(shaded,0,255)))
    if boss == "cronos":
        for side in (-1, 1):
            for strip in range(3):
                x = .5 + side * (.103 + .053*strip)
                polygon([(x,.32), (x+side*.025,.34), (x+side*.01,.50),
                         (x+side*.084,.75), (x+side*.052,.74), (x-side*.009,.55)], "26233b")
        polygon([(.48,.27),(.52,.27),(.510,.495),(.490,.495)], "2d293f")
    if boss == "mamon":
        for side in (-1, 1):
            for dx in (.057,.106):
                x = .5 + side*dx
                polygon([(x,.415),(x+side*.014,.446),(x,.466),(x-side*.006,.445)], "522434")
            polygon([(.5+side*.12,.617),(.5+side*.237,.59),(.5+side*.15,.635)], "58303a")
        polygon([(.485,.738),(.5,.708),(.515,.738),(.5,.784)], "522434")
    return img


def iris_map(source, tint, boss):
    src = np.asarray(source.resize((SIZE, SIZE), Image.Resampling.LANCZOS))
    y, x = np.mgrid[:SIZE, :SIZE].astype(np.float32) / SIZE
    near = np.where(x < .5, .246, .755)
    angle = np.arctan2((y-.49)*1.18, (x-near)*2)
    lum = np.max(src[:, :, :3], axis=2) / 255.
    level = np.clip(.42 + .72*lum + .07*np.cos(49*angle), 0, 1.22)
    rgb = level[...,None]*color(tint)
    if boss == "azazel":
        rgb[((x-near)/.012)**2 + ((y-.50)/.18)**2 < 1] = (42, 23, 16)
    elif boss != "cronos":
        rgb[((x-near)/.043)**2 + ((y-.50)/.090)**2 < 1] = (26, 24, 36)
    img = Image.fromarray(np.dstack((np.uint8(np.clip(rgb,0,255)),src[:,:,3])))
    if boss == "cronos":
        draw = ImageDraw.Draw(img)
        from math import cos, sin, tau
        for center in (.246, .755):
            cx, cy = center*SIZE, .495*SIZE
            for tick in range(12):
                a = tick*tau/12
                draw.line([(cx + r*cos(a),cy + 1.69*r*sin(a)) for r in (130,152)],
                          fill="#672a29", width=10)
            draw.line([(cx-47,cy-122),(cx,cy),(cx+85,cy-38)], fill="#48222d", width=16)
    return img


def repeat_maps(path, tint):
    u, v = np.meshgrid(np.arange(SIZE, dtype=np.float32)/SIZE,
                       np.arange(SIZE, dtype=np.float32)/SIZE, sparse=True)
    tau = 2*np.pi
    p = u + .013*np.sin(tau*v)
    sweep = (np.sin(tau*(v + .075*np.sin(tau*u))) > .39)*.16
    strands = .035*np.cos(tau*7*p) + .018*np.cos(tau*19*p)
    save((.79+sweep+strands)[...,None]*color(tint), path / "Hair.png", True)
    warp = np.cos(tau*96*u)*np.cos(tau*112*v)
    folds = np.maximum(0, np.cos(tau*(4*u+.19*np.sin(tau*v))))**5
    weave = 228 + 6*warp + 19*folds + 4*np.cos(tau*8*v)
    save(weave, path / "Cloth.png", True)


def generate(source, output, bosses):
    data, binary = glb(source)
    base_face, base_iris, body = [image_from(data, binary, name)
                                for name in ("Face_00_SKIN", "EyeIris", "Body_00_SKIN")]
    output.mkdir(parents=True, exist_ok=True)
    folder_meta(output)
    shared = output / "Shared"
    shared.mkdir(exist_ok=True)
    folder_meta(shared)
    for label, name in (("Lash","FaceEyelash"), ("Liner","FaceEyeline"), ("Sclera","EyeWhite"),
                        ("Mouth","FaceMouth"), ("Brow","FaceBrow")):
        save(image_from(data, binary, name).resize((SIZE,SIZE), Image.Resampling.LANCZOS),
             shared / (label + ".png"))
    for boss in bosses:
        name, skin, eyes, hair, *_ = PROFILES[boss]
        path = output / name
        path.mkdir(exist_ok=True)
        folder_meta(path)
        save(face_map(base_face,skin,boss), path / "Face.png")
        save(iris_map(base_iris,eyes,boss), path / "Iris.png")
        src = np.asarray(body, dtype=np.float32)
        body_rgb = color(skin) + (src[:,:,:3] - (244,199,172))*.56
        save(body_rgb, path / "Skin.png")
        repeat_maps(path,hair)
        print(f"{boss}: Face / Iris / Skin / Hair / Cloth — 2048×2048")


if __name__ == "__main__":
    import numpy as np
    from PIL import Image, ImageColor, ImageDraw

    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument("--base", type=Path, default=BASE)
    cli.add_argument("--output", type=Path, default=OUTPUT)
    cli.add_argument("--boss", action="append", choices=PROFILES)
    args = cli.parse_args()
    generate(args.base, args.output, args.boss or PROFILES)
