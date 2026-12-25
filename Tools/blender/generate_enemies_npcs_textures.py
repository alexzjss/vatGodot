"""Pinte as texturas originais do elenco: python3 Tools/blender/generate_enemies_npcs_textures.py."""

import argparse
from pathlib import Path
import site
from uuid import NAMESPACE_URL, uuid5


ART = Path(__file__).resolve().parents[2] / "Assets/_Project/Art"
TEXTURES = ART / "Textures/Enemies"
SIZE = 2048
MAPS = ("Face", "Iris", "Hair", "Cloth", "ClothNormal")
SLOTS = ("main", "under", "accent", "light", "dark", "metal", "trim", "contrast",
         "red", "white", "black", "glow", "ink", "bone", "leather", "steel")
SHARED = "bb3344 f8f4ed 1a1c28 ff8146 211927 e3d5bd 67463b b0c6d8"
# Pele, íris, cabelo, oito cores de figurino (mais oito cores de acabamento comuns).
PROFILES = {
    "Omega": ("f0c8b8", "73c8ff", "cfdbef", "25354e 385f94 8cd4f5 526c92 172036 c4a063 253e69 7492b5"),
    "TrovaoBranco": ("dca78e", "9a6a44", "363641", "efedf4 262435 e3ad48 9baacd 151925 d6a45b f5d891 485370"),
    "Cronos": ("e0c7a7", "ffb728", "e4537f", "703047 273348 3b9d8c f0e7d8 291d32 b2894d f3c482 a7475b"),
    "Azazel": ("f2e1e5", "f4ca38", "332d42", "2b293b 1b192b cabecf f4edf0 191622 b29661 646077 936083"),
    "Kaiser": ("b67755", "ef4548", "492c2b", "2b2835 37313d e7444e eee7ec 191827 bbc0cc 973044 695563"),
    "OniComum": ("827789", "ff926c", "3d3247", "535165 746476 bd8179 b5a1a0 312938 796970 885768 54404b"),
    "OniEspadaFogo": ("52464f", "ffb938", "322336", "37303c 554250 f47243 ffb54b 2a2332 69565d 8e4d4d 742b47"),
    "GangueMembro": ("c88d71", "9d6650", "432f39", "403843 746572 a72e47 8d8795 242633 9d8290 7a344d 5b5062"),
    "LadraoVapor": ("bd9280", "7e9da6", "403642", "435862 344250 9fb1ae bfb1a3 26303d a48d76 647b81 7d7f86"),
    "Azrael": ("edb591", "fdc15b", "f6b344", "ec9a48 333443 f8ca60 ece1c5 282a3b b68b5b f2a54c f36b44"),
    "Newt": ("ecc3a7", "9b8463", "71492f", "293e60 5d6b5f b99770 eee4d8 222a41 a98562 55728b 654259"),
    "Andromeda": ("f1c6ba", "e94463", "e8deef", "352b3e 514052 c3a683 e0c8a1 272339 c3ad8e 7f5f63 ac7782"),
    "MestreDaLua": ("edccc3", "81b6da", "dfe9f4", "2d476d 26354f b3cce5 f1e9e8 1a2438 97b6cd 526f98 687caa"),
}


def guid(asset):
    return uuid5(NAMESPACE_URL, "vat-unity:enemies:" + asset).hex


def folder_meta(path, key):
    (path.parent / f"{path.name}.meta").write_text(
        f"fileFormatVersion: 2\nguid: {guid(key)}\nfolderAsset: yes\nDefaultImporter:\n  externalObjects: {{}}\n",
        encoding="utf-8",
    )


def texture_meta(path, key, normal):
    path.with_suffix(".png.meta").write_text(
        f"fileFormatVersion: 2\nguid: {guid(key)}\nTextureImporter:\n"
        "  internalIDToNameTable: []\n  externalObjects: {}\n  serializedVersion: 12\n"
        f"  mipmaps:\n    enableMipMap: 1\n    sRGBTexture: {int(not normal)}\n"
        "  textureSettings:\n    serializedVersion: 2\n    filterMode: 2\n    aniso: 4\n"
        "    wrapU: 1\n    wrapV: 1\n    wrapW: 1\n"
        f"  maxTextureSize: {SIZE}\n  textureType: {int(normal)}\n  textureShape: 1\n",
        encoding="utf-8",
    )


def palette(name):
    return dict(zip(SLOTS, (PROFILES[name][3] + " " + SHARED).split()))


def painted_maps(name, mesh_texture):
    import numpy as np

    skin, eye, hair, _ = PROFILES[name]
    def color(value):
        return np.array(tuple(bytes.fromhex(value)), np.float32)

    u = np.linspace(0, 1, SIZE, dtype=np.float32)[None, :]
    v = np.linspace(1, 0, SIZE, dtype=np.float32)[:, None]
    tau = 2 * np.pi
    seed = list(PROFILES).index(name)
    def rgb(image):
        return np.uint8(np.clip(image, 0, 255))

    if mesh_texture == "Face":
        cheek = np.exp(-((abs(u-.75)-.105)/.043)**2 - ((v-.31)/.11)**2)
        chin = np.exp(-((u-.75)/.18)**2 - ((v-.19)/.14)**2)
        forehead = np.exp(-((u-.75)/.16)**2 - ((v-.56)/.12)**2)
        image = color(skin) + cheek[..., None]*color("100409") - chin[..., None]*color("141820")
        hairline = np.clip((v-(.59+.035*np.cos(tau*(u-.75))))*24,0,1)
        jaw = np.clip((.20+.59*(u-.75)**2-v)*28,0,1)
        temple = .5+.5*np.cos(tau*(u+.25))
        image += forehead[..., None]*color("0c0c0d")
        image -= (hairline*(.56+.44*temple)+jaw*.70)[..., None]*color("382c38")
        if name == "Cronos":
            ink = (np.abs(v-(.30 + 1.75*(u-.82))) < .008) & (abs(u-.836) < .028)
            ink |= (np.abs(v-(.35 - .60*(u-.82))) < .006) & (abs(u-.846) < .028)
            image[ink] = color("633244")
        if name == "OniComum" or name == "OniEspadaFogo":
            scars = (np.abs(v-(.43+.04*np.cos(91*u))) < .004) & (np.abs(u-.85)<.05)
            image[scars] = color("54404b" if name == "OniComum" else "ff8251")
        return rgb(image)
    if mesh_texture == "Iris":
        x, y = 2*u-1, 2*v-1
        r, a = np.hypot(x, y), np.arctan2(y, x)
        ring = np.exp(-((r-.65)/.20)**2)
        detail = .065*np.cos(39*a+5*r) + .045*np.cos(67*a-2*r)
        tint = (.66+.23*ring+detail*ring-.31*y)[..., None]*color(eye)
        tint += (.24*ring)[..., None]*color("ffe9c5")
        pupil = np.hypot(2.65*x, .72*y) < .33 if name == "Azazel" else r < .33
        if name == "Cronos":
            ticks = (np.cos(12*a) > .94) & (r > .60) & (r < .86)
            hands = ((abs(x) < .038) & (y > 0) & (y < .62)) | ((abs(y+.27*x)<.03) & (x > 0) & (x < .48))
            pupil |= ticks | hands
        tint[pupil | (r > .88)] = color("251625")
        return rgb(tint)
    if mesh_texture == "Hair":
        flow = u + .025*np.sin(tau*v+seed*.23) + .009*np.sin(2*tau*v)
        fibers = .060*np.cos(13*tau*flow) + .024*np.sin(37*tau*flow)
        root = np.clip((.18-v)*5,0,1)
        saw = 2*np.abs((flow*11)%1-.5)
        center = .41+.09*np.cos(tau*u)+.066*saw
        distance = np.abs(v-center)
        shine = np.clip((.071-distance)*72,0,1) * (.45+.55*saw)
        secondary = np.clip((.024-np.abs(v-center+.14))*85,0,1) * .48
        gloss = shine+secondary
        return rgb((.79-.33*root+.23*gloss+fibers)[..., None]*color(hair)
                   + gloss[..., None]*color("403b49"))

    side = SIZE // 4
    yy, xx = np.mgrid[:side, :side].astype(np.float32) / side
    weave = np.cos(tau*39*xx)*np.sin(tau*44*yy) + .35*np.sin(tau*78*xx)
    fold = np.sin(tau*(2.5*xx+.22*np.sin(tau*yy)+.06*seed)) * np.sin(np.pi*yy)**2
    height = .44*weave+.41*fold
    if mesh_texture == "ClothNormal":
        dx = (np.roll(height, 1, 1) - np.roll(height, -1, 1))*.22
        dy = (np.roll(height, -1, 0) - np.roll(height, 1, 0))*.22
        n = np.stack((dx, dy, np.ones_like(dx)), -1)
        pixels = rgb(127.5 + 127.5*n/np.linalg.norm(n, axis=-1, keepdims=True))
        return np.tile(pixels, (4, 4, 1))
    atlas = np.empty((SIZE, SIZE, 3), np.uint8)
    for index, value in enumerate(palette(name).values()):
        row, col = divmod(index, 4)
        if index in (5, 9, 11, 12, 13, 15):
            factor = .97+.024*fold
        else:
            contact = .21*np.exp(-(yy/.16)**2)+.16*np.exp(-((1-yy)/.11)**2)
            fabric = .97+.012*weave+.071*fold-contact
            for start, slope, length in ((.23,.28,.52),(.66,-.21,.73),(.84,.09,.37)):
                phase = (start+index*.047+seed*.018)%1
                stroke = (xx-phase-slope*yy-.11*np.sin(np.pi*yy)+.5)%1-.5
                taper = np.clip((length-yy)*2,0,1)*np.clip(yy*12,0,1)
                width = .004+.022*taper
                fabric -= .32*taper*np.clip((width-abs(stroke))*190,0,1)
                fabric += .14*taper*np.exp(-((stroke-width-.012)/.016)**2)
            seam = np.clip((.004-abs(yy-.907))*270,0,1)
            fabric -= .17*seam
            factor = fabric
        atlas[row*side:(row+1)*side, col*side:(col+1)*side] = rgb(factor[..., None]*color(value))
    return atlas


def generate(root):
    from PIL import Image

    root.mkdir(exist_ok=True, parents=True)
    folder_meta(root, "textures")
    for name in PROFILES:
        directory = root / name
        directory.mkdir(exist_ok=True)
        key = f"textures/{name}"
        folder_meta(directory, key)
        for kind in MAPS:
            image = directory / f"{kind}.png"
            pixels = Image.fromarray(painted_maps(name, kind))
            if kind == "Cloth":
                pixels = pixels.quantize(colors=256)
            elif kind != "ClothNormal":
                pixels = pixels.quantize(colors=96)
            pixels.save(image, optimize=True)
            texture_meta(image, f"{key}/{kind}", kind == "ClothNormal")
        print(f"{name}: {len(MAPS)} PNGs {SIZE}×{SIZE}", flush=True)


if __name__ == "__main__":
    site.addsitedir(site.getusersitepackages())
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--output", type=Path, default=TEXTURES)
    generate(parser.parse_args().output)
