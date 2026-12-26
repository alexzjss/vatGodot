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
    "Shinkai": ((19, 24, 37), (45, 58, 79), (95, 117, 146)),
    "Thomas": ((117, 130, 150), (210, 222, 234), (250, 251, 253)),
    "Mikhail": ((22, 21, 25), (54, 48, 51), (110, 96, 91)),
}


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
    u, v = np.meshgrid(np.linspace(0, 1, TILE, dtype=np.float32),
                       np.linspace(0, 1, SIZE, dtype=np.float32))
    ridge = np.exp(-((u-.31)/.30)**2)
    break_line = .44+.06*np.sin(u*41)+.022*np.sin(u*137)
    band = np.clip(1-abs(v-break_line)/(.045+.065*ridge), 0, 1)**.65*ridge
    profile = np.maximum(0, np.sin(np.pi*np.minimum(v+.10, 1)))
    value = (.27+.51*ridge)*profile**.65
    value += ridge*(.026*np.cos(u*89)+.012*np.cos(u*151))
    image = Image.new("RGB", (SIZE, SIZE))
    for slot, palette in enumerate((HAIR_PIGMENTS[hero], HAIR_PIGMENTS["Shinkai"])):
        shadow, pigment, gloss = np.asarray(palette, dtype=np.float32)
        diffuse = shadow + value[..., None]*(pigment-shadow)
        lit = diffuse + (band*.68)[..., None]*(gloss-diffuse)
        image.paste(as_rgb(lit), (slot*TILE, 0))
    return image


def face_maps(hero):
    u, v = np.meshgrid(np.linspace(-1, 1, SIZE, dtype=np.float32),
                       np.linspace(-1, 1, SIZE, dtype=np.float32))
    cheeks = np.exp(-((np.abs(u)-.47)/.25)**2 - ((v-.32)/.32)**2)
    nose = np.exp(-((u+.026)/.088)**2 - ((v-.226)/.22)**2)
    nose_shadow = np.exp(-((u-.112)/.082)**2 - ((v-.232)/.175)**2)
    nose_base = np.exp(-((u-.025)/.13)**2 - ((v-.39)/.060)**2)
    lower_lip = np.exp(-(u/.195)**4 - ((v-.65)/.077)**2)
    jaw = np.exp(-((v-.88+.25*u*u)/.11)**2)
    under = np.exp(-((v-.90)/.23)**2)
    color = np.array(SKIN[hero], dtype=np.float32)
    color = color + cheeks[..., None]*[7, -10, -12] + nose[..., None]*[16, 18, 17]
    color -= nose_shadow[..., None]*[17, 27, 29] + nose_base[..., None]*[19, 29, 33]
    color -= lower_lip[..., None]*[13, 21, 23]
    color -= (under*.42+jaw*.58)[..., None]*[16, 24, 24]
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
    stroke([(.523, .592), (.514, .652), (.499, .678), (.525, .684)], (143, 87, 75), 9)
    mouth = {
        "Shinkai": [(.394, .793), (.436, .780), (.483, .781), (.520, .778), (.574, .785), (.612, .794)],
        "Thomas": [(.394, .786), (.441, .779), (.483, .783), (.521, .780), (.570, .782), (.609, .785)],
        "Mikhail": [(.385, .805), (.437, .789), (.481, .775), (.516, .776), (.565, .790), (.612, .805)],
    }[hero]
    lip = [(.563, .796), (.528, .811), (.492, .815), (.447, .801)]
    draw.polygon([(round(x*SIZE), round(y*SIZE)) for x, y in mouth+lip], fill=(206, 143, 119))
    stroke(mouth, (97, 52, 54), 14 if intense else 12)
    stroke([(.462, .816), (.502, .820), (.544, .813)], (176, 113, 98), 8)
    if hero == "Mikhail":
        for points in (
            [(.148, .560), (.197, .574), (.231, .603), (.288, .614), (.324, .639)],
            [(.172, .608), (.210, .630), (.244, .636), (.263, .658), (.298, .672)],
            [(.380, .577), (.435, .552), (.487, .545), (.532, .557), (.571, .579), (.618, .589)],
            [(.678, .640), (.707, .616), (.757, .604), (.792, .569), (.844, .554)],
        ):
            stroke([(x, y+.006) for x, y in points], (247, 181, 150), 23)
            stroke(points, (118, 51, 52), 14)
            stroke([(x, y-.003) for x, y in points], (144, 65, 59), 5)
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
    direction = np.linspace(-1, 1, SIZE, dtype=np.float32)
    x, y = np.meshgrid(direction, direction)
    radius = np.sqrt(x*x+y*y)
    angle = np.arctan2(y, x)
    pigment = np.asarray(EYES[hero], dtype=np.float32)
    filaments = .062*np.sin(angle*39+radius*14)+.044*np.cos(angle*71-radius*8)
    light = np.clip(.48+.37*y+.22*np.exp(-((radius-.66)/.18)**2)+filaments, 0, 1.18)
    rgb = pigment*light[..., None]+10
    rim = np.clip((radius-.82)/.15, 0, 1)*.84
    pupil = np.clip((.43-np.sqrt((x*1.13)**2+(y+.14)**2))/.06, 0, 1)
    weight = np.maximum(rim, pupil)[..., None]
    rgb = rgb*(1-weight) + weight*[15, 11, 20]
    glare = np.clip((.133-np.hypot(x+.35, y+.17))/.019, 0, 1)
    pin = .75*np.clip((.055-np.hypot(x-.37, y-.42))/.013, 0, 1)
    specular = np.maximum(glare, pin)[..., None]
    image = as_rgb(rgb*(1-specular) + [253, 246, 230]*specular)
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
    args = parser.parse_args()
    generate(args.inputs, args.output, args.base)
