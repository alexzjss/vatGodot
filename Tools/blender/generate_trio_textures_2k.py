"""Paint the hybrid trio maps, including four-view garment atlases and a directional face SDF."""

import argparse
import json
from pathlib import Path
import struct

import numpy as np
from PIL import Image, ImageDraw, ImageFilter
from scipy.ndimage import binary_erosion, binary_fill_holes, distance_transform_edt, label

from generate_trio_textures import iris, metadata


REPO = Path(__file__).resolve().parents[2]
CACHE = Path.home() / ".cache"
SIZE = 2048
TILE = SIZE // 2
SKIN = {"Shinkai": (240, 191, 152), "Thomas": (243, 200, 166), "Mikhail": (220, 165, 131)}
EYES = {"Shinkai": (220, 165, 52), "Thomas": (222, 170, 46), "Mikhail": (156, 77, 239)}
SIDE_VIEWS = {
    "Shinkai": ((338, 31, 443, 541), (491, 31, 592, 541)),
    "Thomas": ((309, 22, 396, 452), (464, 22, 553, 452)),
    "Mikhail": ((404, 43, 549, 737), (1136, 41, 1326, 462)),
}
HAIR_SIDES = {
    "Shinkai": ((193, 546, 346, 680), (352, 546, 509, 680)),
    "Thomas": ((233, 452, 386, 575), (418, 452, 563, 577)),
    "Mikhail": ((1021, 469, 1148, 569), (1145, 470, 1278, 596)),
}


def trim_paint(img, hair_hero=None, preserve_interior=False):
    pixels = np.asarray(img.convert("RGB"))
    pigment = np.min(pixels, axis=2) < 226
    yy, xx = np.where(pigment)
    if xx.size == 0:
        raise ValueError("A concept crop contains no paint")
    min_x, max_x, min_y, max_y = xx.min(), xx.max()+1, yy.min(), yy.max()+1
    pixels = pixels[min_y:max_y, min_x:max_x]
    pigment = pigment[min_y:max_y, min_x:max_x]
    if preserve_interior:
        pigment = binary_fill_holes(np.pad(pigment, 1))[1:-1, 1:-1]
    if hair_hero:
        red, green, blue = np.moveaxis(pixels.astype(np.int16), 2, 0)
        warm = (red-blue > 10) & (red-green > 3)
        if hair_hero != "Thomas":
            pigment = (pixels.max(axis=2) < 130) & ~warm
        else:
            pigment &= ~warm
        labels, _ = label(pigment)
        biggest = np.bincount(labels.ravel())[1:].argmax()+1
        pigment = labels == biggest
    inside = binary_erosion(pigment, iterations=2 if hair_hero else 4)
    nearest = distance_transform_edt(~inside, return_distances=False, return_indices=True)
    return Image.fromarray(np.where(inside[..., None], pixels, pixels[tuple(nearest)]))


def atlas(views, hair_hero=None, preserve_interior=False):
    output = Image.new("RGB", (SIZE, SIZE))
    for slot, view in enumerate(views):
        paint = trim_paint(view, hair_hero, preserve_interior).resize((TILE, TILE), Image.Resampling.LANCZOS)
        output.paste(paint, ((slot % 2)*TILE, (slot // 2)*TILE))
    return output


def as_rgb(pixels):
    return Image.fromarray(np.clip(pixels, 0, 255).astype(np.uint8))


def face_maps(hero):
    u, v = np.meshgrid(np.linspace(-1, 1, SIZE, dtype=np.float32),
                       np.linspace(-1, 1, SIZE, dtype=np.float32))
    cheeks = np.exp(-((np.abs(u)-.47)/.25)**2 - ((v-.32)/.32)**2)
    nose = np.exp(-(u/.22)**2 - ((v-.18)/.45)**2)
    under = np.exp(-((v-.90)/.23)**2)
    color = np.array(SKIN[hero], dtype=np.float32)
    color = color + cheeks[..., None]*[7, -10, -12] + nose[..., None]*[10, 10, 7]
    color -= under[..., None]*[11, 15, 17]
    face = as_rgb(color)
    draw = ImageDraw.Draw(face)

    def stroke(points, tint, width):
        draw.line([(round(x*SIZE), round(y*SIZE)) for x, y in points],
                  fill=tint, width=width, joint="curve")

    intense = hero == "Mikhail"
    ink = {"Shinkai": (40, 31, 33), "Thomas": (67, 56, 58), "Mikhail": (40, 26, 29)}[hero]
    brow = ([(.205, .392), (.247, .382), (.295, .408), (.361, .452), (.398, .475),
             (.377, .481), (.323, .459), (.270, .427), (.237, .404)] if intense else
            [(.202, .421), (.244, .391), (.290, .388), (.342, .407), (.393, .432),
             (.375, .435), (.327, .418), (.280, .410), (.241, .410)])
    if not intense:
        brow = [(x, y+.046) for x, y in brow]
    lash = [(.222, .531), (.255, .512), (.297, .506), (.337, .515), (.374, .534)]
    for mirror in (False, True):
        def point(x, y):
            return (1-x if mirror else x, y)

        draw.polygon([(round(x*SIZE), round(y*SIZE)) for x, y in (point(*p) for p in brow)], fill=ink)
        stroke([point(*p) for p in lash], ink, 10)
        stroke([point(.225, .532), point(.207, .524), point(.195, .511)], ink, 7)
    stroke([(.510, .577), (.494, .620), (.511, .633)], (143, 84, 71), 9)
    mouth = ([(.448, .760), (.485, .749), (.514, .750), (.552, .762)] if intense else
             [(.449, .755), (.482, .752), (.507, .753), (.548, .759)])
    stroke(mouth, (116, 65, 65), 10)
    stroke([(.474, .773), (.501, .778), (.526, .771)], (199, 139, 109), 6)
    if hero == "Mikhail":
        for points in (
            [(.148, .560), (.197, .574), (.231, .603), (.288, .614), (.324, .639)],
            [(.172, .608), (.210, .630), (.244, .636), (.263, .658), (.298, .672)],
            [(.380, .577), (.435, .552), (.487, .545), (.532, .557), (.571, .579), (.618, .589)],
            [(.678, .640), (.707, .616), (.757, .604), (.792, .569), (.844, .554)],
        ):
            stroke([(x, y+.005) for x, y in points], (239, 175, 145), 19)
            stroke(points, (108, 48, 52), 12)
    # Signed thresholds for mirrored left/right key light. Carve around the bridge and cheek.
    bridge = .15*np.exp(-((v-.20)/.24)**2)
    brow = .07*np.exp(-((v+.36)/.13)**2)
    chin = -.13*np.clip((v-.45)*2, 0, 1)
    distance = .5 + .35*u + bridge + brow + chin
    sdf = as_rgb(255*np.stack((distance, distance[:, ::-1], np.full_like(v, .5)), axis=-1))
    return face, sdf


def cloth_normal(image):
    height = np.asarray(image.convert("L").filter(ImageFilter.GaussianBlur(5)), dtype=np.float32)/255
    gy, gx = np.gradient(height)
    n = np.stack((-gx*3, gy*3, np.ones_like(height)), axis=-1)
    n /= np.linalg.norm(n, axis=-1, keepdims=True)
    return as_rgb(127.5*(n+1))


def iris_alpha(hero):
    radius = np.linspace(-1, 1, SIZE, dtype=np.float32)
    circle = radius[:, None]**2+radius[None, :]**2
    alpha = np.uint8(np.clip((.98-circle)*16, 0, 1)*255)
    image = Image.fromarray(iris(EYES[hero]))
    image.putalpha(Image.fromarray(alpha))
    return image


def export_vrm_details(base, output):
    with base.open("rb") as source:
        size = struct.unpack("<5I", source.read(20))[3]
        data = json.loads(source.read(size))
        binary_size, _ = struct.unpack("<2I", source.read(8))
        binary = source.read(binary_size)
    for material in data["materials"]:
        part = material["name"].split("_")[3]
        if not part.startswith(("Face", "Eye")) or part in {"Face", "EyeIris"}:
            continue
        texture = material["pbrMetallicRoughness"]["baseColorTexture"]["index"]
        image = data["images"][data["textures"][texture]["source"]]
        view = data["bufferViews"][image["bufferView"]]
        start = view.get("byteOffset", 0)
        path = output / f"VRoid_{part}.png"
        path.write_bytes(binary[start:start+view["byteLength"]])
        if part in {"FaceEyelash", "FaceEyeline"}:
            with Image.open(path) as original:
                alpha = original.convert("RGBA").getchannel("A")
            eyeliner = Image.new("RGBA", alpha.size, (37, 25, 30))
            eyeliner.putalpha(alpha)
            eyeliner.save(path)
        metadata(path.with_suffix(".png.meta"))


def generate(inputs, output, base):
    output.mkdir(parents=True, exist_ok=True)
    export_vrm_details(base, output)
    for hero in SKIN:
        with Image.open(REPO / "Assets/_Project/Art/Concept" / f"{hero.lower()}_sheet.png") as drawing:
            sheet = Image.new("RGB", drawing.size, "white")
            sheet.paste(drawing, mask=drawing.getchannel("A"))
        directory = output / hero
        directory.mkdir(parents=True, exist_ok=True)
        sides = [sheet.crop(box) for box in SIDE_VIEWS[hero]]
        if hero == "Mikhail":
            profile = np.array(sides[0])
            thigh = profile[325:410]
            red, green, blue = np.moveaxis(thigh.astype(np.int16), 2, 0)
            hand = (red-blue > 18) & (red-green > 9)
            donor = distance_transform_edt(hand, return_distances=False, return_indices=True)
            thigh[hand] = thigh[tuple(donor)][hand]
            sides = [Image.fromarray(profile), Image.fromarray(profile[:, ::-1])]
        cloth = atlas([Image.open(inputs / f"{hero}-{part}.png") for part in ("body", "back")] + sides,
                      preserve_interior=hero == "Shinkai")
        hair = atlas([Image.open(inputs / f"{hero}-{part}.png") for part in ("hair", "hair-back")]
                     + [sheet.crop(box) for box in HAIR_SIDES[hero]], hair_hero=hero)
        face, sdf = face_maps(hero)
        maps = {"Cloth": cloth, "ClothNormal": cloth_normal(cloth), "Hair": hair,
                "Face": face, "FaceSDF": sdf, "Iris": iris_alpha(hero)}
        for name, img in maps.items():
            path = directory / f"{name}.png"
            img.save(path)
            meta = path.with_suffix(".png.meta")
            if name == "FaceSDF" and not meta.exists():
                metadata(meta)
                meta.write_text(meta.read_text().replace("sRGBTexture: 1", "sRGBTexture: 0"))
            else:
                metadata(meta, normal=name == "ClothNormal")
        print(f"{hero}: " + ", ".join(f"{name}.png={img.width}x{img.height}" for name, img in maps.items()))


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--inputs", type=Path, default=CACHE / "vat-triposr-out/inputs")
    parser.add_argument("--output", type=Path, default=REPO / "Assets/_Project/Art/Textures/Characters")
    parser.add_argument("--base", type=Path, default=CACHE / "anime_base/Base_Male.vrm")
    args = parser.parse_args()
    generate(args.inputs, args.output, args.base)
