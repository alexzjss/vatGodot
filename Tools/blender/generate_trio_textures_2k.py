"""Paint the hybrid trio maps, including four-view garment atlases and a directional face SDF."""

import argparse
import json
from pathlib import Path
import struct

import numpy as np
from PIL import Image, ImageDraw, ImageFilter
from scipy.ndimage import binary_erosion, binary_fill_holes, distance_transform_edt

from generate_trio_textures import metadata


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
HAIR_PIGMENTS = {
    "Shinkai": ((20, 25, 36), (40, 48, 64), (92, 112, 144)),
    "Thomas": ((131, 143, 165), (226, 231, 241), (255, 255, 255)),
    "Mikhail": ((24, 23, 25), (57, 55, 56), (103, 99, 103)),
}
THOMAS_DARK_LOCK = ((12, 13, 20), (29, 33, 44), (74, 86, 112))


def trim_paint(img, preserve_interior=False):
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
    inside = binary_erosion(pigment, iterations=4)
    nearest = distance_transform_edt(~inside, return_distances=False, return_indices=True)
    return Image.fromarray(np.where(inside[..., None], pixels, pixels[tuple(nearest)]))


def atlas(views, preserve_interior=False):
    output = Image.new("RGB", (SIZE, SIZE))
    for slot, view in enumerate(views):
        paint = trim_paint(view, preserve_interior).resize((TILE, TILE), Image.Resampling.LANCZOS)
        output.paste(paint, ((slot % 2)*TILE, (slot // 2)*TILE))
    return output


def as_rgb(pixels):
    return Image.fromarray(np.clip(pixels, 0, 255).astype(np.uint8))


def hair_map(hero):
    width = TILE if hero == "Thomas" else SIZE
    u, v = np.meshgrid(np.linspace(0, 1, width, dtype=np.float32),
                       np.linspace(0, 1, SIZE, dtype=np.float32))
    ridge = np.exp(-((u-.31)/.36)**2)
    edge = .72+.13*np.sin(np.pi*u)+.03*np.cos(27*u)
    value = (.37+.58*ridge)*(.52+.48*np.clip((edge-v)*75, 0, 1))
    value *= .76+.24*np.clip((v-.07)*7, 0, 1)
    fracture = abs((u*9+.17*np.sin(u*43)) % 1-.5)*2
    band = np.clip((.065-.045*fracture-abs(v-.39-.23*(u-.30)**2))*155, 0, 1)*ridge**3

    def paint(palette):
        shadow, pigment, gloss = np.asarray(palette, dtype=np.float32)
        diffuse = shadow + value[..., None]*(pigment-shadow)
        return as_rgb(diffuse + (band*.52)[..., None]*(gloss-diffuse))

    main = paint(HAIR_PIGMENTS[hero])
    if hero != "Thomas":
        return main
    output = Image.new("RGB", (SIZE, SIZE))
    output.paste(main, (0, 0))
    output.paste(paint(THOMAS_DARK_LOCK), (TILE, 0))
    return output


def face_maps(hero, *, skin_color=None, brow_color=None, brow_drop=None, half_width=None):
    u, v = np.meshgrid(np.linspace(-1, 1, SIZE, dtype=np.float32),
                       np.linspace(-1, 1, SIZE, dtype=np.float32))
    cheeks = np.exp(-((np.abs(u)-.52)/.24)**2-((v-.30)/.23)**2)
    ears = np.exp(-((np.abs(u)-.88)/.14)**2-((v-.18)/.37)**2)
    orbital = np.exp(-((np.abs(u)-.43)/.20)**2-((v+.024)/.106)**2)
    nose = np.exp(-((u+.020)/.091)**2-((v-.26)/.23)**2)
    nose_side = np.exp(-((u-.104)/.09)**2-((v-.29)/.14)**2)
    nose_base = np.exp(-(u/.115)**2-((v-.398)/.041)**2)
    lip_tint = np.exp(-(u/.143)**4-((v-.584)/.055)**2)
    lip_light = np.exp(-(u/.10)**2-((v-.618)/.019)**2)
    jaw = np.exp(-((v-.94+.19*u*u)/.16)**2)
    color = np.array(SKIN[hero] if skin_color is None else skin_color, dtype=np.float32)
    color = color + cheeks[..., None]*[6, -10, -11] + ears[..., None]*[4, -9, -9]
    color += nose[..., None]*[9, 13, 12] + lip_light[..., None]*[8, 5, 4]
    color -= orbital[..., None]*[8, 13, 11] + nose_side[..., None]*[8, 13, 13]
    color -= nose_base[..., None]*[13, 22, 22] + lip_tint[..., None]*[3, 12, 12]
    color -= jaw[..., None]*[12, 17, 18]
    face = as_rgb(color)
    draw = ImageDraw.Draw(face)

    def stroke(points, tint, width):
        draw.line([(round(x*SIZE), round(y*SIZE)) for x, y in points],
                  fill=tint, width=width, joint="curve")

    ink, default_drop = {
        "Shinkai": ((45, 35, 40), .005),
        "Thomas": ((82, 72, 76), -.007),
        "Mikhail": ((47, 35, 37), .003),
    }[hero]
    ink = ink if brow_color is None else brow_color
    brow_drop = default_drop if brow_drop is None else brow_drop
    brow = [(.208, .445), (.242, .429), (.284, .426), (.333, .432), (.393, .448),
            (.383, .455), (.336, .445), (.281, .440), (.241, .439)]
    for mirror in (False, True):
        draw.polygon([(round((1-x if mirror else x)*SIZE), round((y+brow_drop)*SIZE))
                      for x, y in brow], fill=ink)
    stroke([(.507, .669), (.498, .678), (.509, .683)], (149, 96, 82), 8)
    if half_width is None:
        half_width = {"Shinkai": .082, "Thomas": .088, "Mikhail": .087}[hero]
    stroke([(.5-half_width, .787), (.458, .785), (.484, .786), (.5, .788),
            (.516, .786), (.542, .785), (.5+half_width, .787)], (125, 76, 70), 10)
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


def iris_alpha(hero, *, color=None):
    direction = np.linspace(-1, 1, SIZE, dtype=np.float32)
    x, y = np.meshgrid(direction, direction)
    radius = np.sqrt(x*x+y*y)
    angle = np.arctan2(y, x)
    pigment = np.asarray(EYES[hero] if color is None else color, dtype=np.float32)
    filaments = .039*np.sin(angle*42+radius*15)+.025*np.cos(angle*68-radius*6)
    light = np.clip(.56+.37*y+.28*np.exp(-((radius-.70)/.19)**2)+filaments, 0, 1.20)
    rgb = pigment*light[..., None]+9
    rim = np.clip((radius-.83)/.14, 0, 1)*.87
    pupil = np.clip((.40-np.hypot(x*1.11, y+.08))/.042, 0, 1)
    weight = np.maximum(rim, pupil)[..., None]
    rgb = rgb*(1-weight) + weight*[15, 11, 20]
    glare = np.clip((.140-np.hypot((x+.30)*1.12, y+.25))/.015, 0, 1)
    pin = .83*np.clip((.049-np.hypot(x-.34, y-.40))/.012, 0, 1)
    specular = np.maximum(glare, pin)[..., None]
    image = as_rgb(rgb*(1-specular) + [255, 253, 251]*specular)
    alpha = np.uint8(np.clip((.985-radius)*42, 0, 1)*255)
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


def generate(inputs, output, base, characters=None):
    output.mkdir(parents=True, exist_ok=True)
    export_vrm_details(base, output)
    for hero in characters or SKIN:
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
        hair = hair_map(hero)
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
    parser.add_argument("--character", action="append", choices=SKIN)
    args = parser.parse_args()
    generate(args.inputs, args.output, args.base, args.character)
