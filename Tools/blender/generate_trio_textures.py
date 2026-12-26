"""Generate the trio's original 2K painted maps (Python 3, Pillow and NumPy)."""
import argparse
from pathlib import Path
from uuid import NAMESPACE_URL, uuid5

import numpy as np
from PIL import Image


SIZE = 2048
U, V = np.meshgrid(np.arange(SIZE, dtype=np.float32) / SIZE,
                   1 - np.arange(SIZE, dtype=np.float32) / SIZE, sparse=True)
HEROES = {
    "Shinkai": ((184, 109, 33), (185, 212, 255), 7),
    "Thomas": ((204, 152, 44), (221, 235, 255), 17),
    "Mikhail": ((124, 62, 180), (238, 218, 199), 31),
}


def rgb(array):
    return np.clip(array, 0, 255).astype(np.uint8)


def gaussian(u, v, sx, sy):
    return np.exp(-((U-u)/sx)**2 - ((V-v)/sy)**2)


def face(hero, noise):
    shade = 16 * gaussian(.75, .26, .12, .13) - 22 * gaussian(.75, .58, .19, .18)
    warm = gaussian(.67, .30, .05, .08) + gaussian(.83, .30, .05, .08)
    brow = gaussian(.699, .414, .035, .014) + gaussian(.801, .414, .035, .014)
    color = np.array([231, 178, 146], np.float32) + shade[..., None]
    color += warm[..., None] * np.array([10, -13, -15])
    color += brow[..., None] * np.array([-10, -18, -22])
    color += noise[..., None] * .65
    if hero == "Mikhail":
        side = np.abs(U - .75)
        cut = np.exp(-((V - (.305 - .9*(side-.115))) / .006)**2 - ((side-.115) / .029)**8)
        nose_cut = np.exp(-((V-(.327+.8*(U-.75)))/.006)**2 - ((U-.75)/.031)**8)
        color += (cut + nose_cut)[..., None] * np.array([-37, -59, -53])
    return rgb(color)


def iris(hue):
    x, y = 2*U-1, 2*V-1
    radius, theta = np.sqrt(x*x+y*y), np.arctan2(y,x)
    fibers = np.cos(53*theta+3*radius) + .38*np.sin(97*theta-7*radius) + .28*np.cos(31*theta)
    ring = np.exp(-((radius-.68)/.19)**2)
    light = .72 + .26*ring + .12*fibers*ring - .34*y
    color = np.array(hue) * light[..., None] + 60 * ring[..., None] * np.array([1, .76, .49])
    edge = np.clip((radius-.78)/.20, 0, 1) + np.clip((.41-radius)/.10, 0, 1)
    return rgb(color*(1-edge[..., None]) + np.array([19, 14, 23])*edge[..., None])


def hair(tint, noise):
    # Lock rings run along V; these ridges follow the geometry's longitudinal flow.
    wave = U + .017*np.sin(2*np.pi*V) + .006*np.sin(4*np.pi*V)
    strands = (.48*np.cos(28*2*np.pi*wave) + .25*np.cos(71*2*np.pi*wave)
               + .18*np.sin(119*2*np.pi*wave) + .09*np.sin(173*2*np.pi*wave))
    sheen = np.exp(-((V-.37-.055*np.cos(4*np.pi*U))/.16)**2)
    level = .70 + .29*sheen + strands*(.082+.11*sheen) + noise*.003
    return rgb(level[..., None] * np.array(tint))


def fabric(noise, seed):
    tau = 2*np.pi
    warp = np.sin(tau*74*U)
    weft = np.sin(tau*88*V)
    weave = .58*warp*weft + .19*np.cos(2*tau*74*U) + .19*np.cos(2*tau*88*V)
    folds = .22*np.cos(tau*(5*U + .27*np.sin(tau*V) + seed/40)) * np.sin(tau*V)**2
    grain = rgb((230 + 10*weave + 17*folds + 1.7*noise))
    height = .60*weave + .32*folds
    dy = (np.roll(height, -1, axis=0) - np.roll(height, 1, axis=0)) * .50
    dx = (np.roll(height, -1, axis=1) - np.roll(height, 1, axis=1)) * -.50
    norm = np.sqrt(dx**2+dy**2+1)
    normal = rgb(127.5 + 127.5*np.stack((dx,dy,np.ones_like(dx)), axis=-1)/norm[..., None])
    return grain, normal


def metadata(path, folder=False, normal=False, repeat=False):
    if path.exists():
        return
    asset = str(path).split("/Characters", 1)[-1]
    guid = uuid5(NAMESPACE_URL, "vat-unity:character-textures:" + asset).hex
    if folder:
        data = "folderAsset: yes\nDefaultImporter:\n  externalObjects: {}\n"
    else:
        mode = 0 if repeat else 1
        data = (
            "TextureImporter:\n  internalIDToNameTable: []\n  externalObjects: {}\n"
            f"  serializedVersion: 12\n  mipmaps:\n    enableMipMap: 1\n    sRGBTexture: {int(not normal)}\n"
            f"  textureSettings:\n    serializedVersion: 2\n    filterMode: 2\n    aniso: 4\n"
            f"    wrapU: {mode}\n    wrapV: {mode}\n    wrapW: {mode}\n"
            f"  maxTextureSize: 2048\n  textureType: {int(normal)}\n  textureShape: 1\n"
        )
    path.write_text(f"fileFormatVersion: 2\nguid: {guid}\n{data}", encoding="utf-8")


def generate(root):
    root.mkdir(exist_ok=True, parents=True)
    metadata(root.with_suffix(".meta"), folder=True)
    for hero, (hue, tint, seed) in HEROES.items():
        directory = root / hero
        directory.mkdir(exist_ok=True)
        metadata(directory.with_suffix(".meta"), folder=True)
        noise = np.random.default_rng(seed).standard_normal((SIZE, SIZE), dtype=np.float32)
        cloth, normal = fabric(noise, seed)
        maps = {"Face": face(hero, noise), "Iris": iris(hue), "Hair": hair(tint, noise),
                "Cloth": cloth, "ClothNormal": normal}
        for name, pixels in maps.items():
            image = directory / (name + ".png")
            Image.fromarray(pixels).save(image)
            metadata(image.with_suffix(".png.meta"), normal=name == "ClothNormal", repeat=name.startswith("Cloth"))
        print(f"{hero}: {len(maps)} mapas pintados de {SIZE} x {SIZE}")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--output", type=Path,
                        default=Path(__file__).resolve().parents[2] / "Assets/_Project/Art/Textures/Characters")
    generate(parser.parse_args().output)
