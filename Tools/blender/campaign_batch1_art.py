"""Approved Prologues A/B palette and 2K paint recipes."""

from dataclasses import dataclass
from pathlib import Path

import numpy as np


@dataclass(frozen=True)
class Design:
    reference: str
    hair_style: str
    hair: str
    eyes: str
    skin: str
    garment: str
    cloth: str
    inner: str
    trim: str
    pants: str
    build: float
    maturity: float
    female: bool = False


A = "prologo_a/prologoA_refs/"
B = "prologos_b_c/"
DESIGNS = {
    "caim": Design(A+"cozinha.jpg", "slick", "4d4540", "537477", "d8af95",
                   "shirt", "d8c4b2", "a99485", "695147", "463b35", 1.15, .64),
    "dominik": Design(A+"dominik.jpg", "beret", "2c242a", "8a714c", "cea289",
                      "suit", "272633", "a9a1ac", "937057", "302b39", 1.04, .36),
    "ekklai": Design(A+"ekklai_avatar.png", "fringe", "211e2b", "30333d", "d6bab0",
                     "civil", "2d2b37", "55515d", "807278", "302e3b", .87, -.36),
    "musashi": Design(A+"musashi_avatar_b.png", "wild", "d8cbbc", "958997", "d8b0a3",
                      "highcoat", "2e2a3a", "4d3e56", "8a737f", "383340", .95, -.10),
    "mizu": Design(A+"mizu.jpg", "messy", "3f2726", "527745", "d9a47f",
                   "tee", "c46a38", "884229", "62a9aa", "514039", .96, -.24),
    "andromeda": Design(B+"B01_andromeda.png", "long", "e4e1ee", "ad354e", "e4c0bd",
                        "scarf", "33323f", "514b59", "c5ac8a", "3b3746", .89, -.38, True),
    "kenny": Design(B+"B02_kenny.png", "spikes", "ddd4c4", "526781", "dcb199",
                    "jacket", "265c96", "252b38", "809cc5", "393e4b", .93, -.22),
    "snape": Design(B+"B03_snape.jpg", "elder", "6c6161", "6a6359", "c3a092",
                    "apron", "2e303c", "584234", "a18363", "453d42", 1.02, .90),
}


def rgb(hex_color):
    return np.array([int(hex_color[i:i+2], 16) for i in (0, 2, 4)], dtype=np.float32)


def paint(id, target, design=None, detail=None):
    from PIL import Image, ImageDraw
    from character_texture_meta import metadata
    from generate_trio_textures_2k import face_maps, iris_alpha

    design = design or DESIGNS[id]
    target.mkdir(parents=True, exist_ok=True)
    metadata(target.with_suffix(".meta"), folder=True)
    size = 2048
    u = np.linspace(0, 1, size, dtype=np.float32)[None, :]
    v = u.T
    tau = 2*np.pi
    random = np.random.default_rng(sum(map(ord, id)))
    noise = random.normal(0, .9, (size, size)).astype(np.float32)

    def ramp(color, value):
        return Image.fromarray(np.uint8(np.clip(rgb(color)*value[..., None], 0, 255)), "RGB")

    phase = u*5 - v*.8 + .10*np.sin(v*tau*4) + .07*np.sin(u*tau*3)
    fold = np.sin(phase*tau)
    crease = np.where(fold > .65, .035, np.where(fold < -.82, -.042, 0))
    crease *= .51+.49*np.cos(v*tau)**2
    pigment = .986 + crease
    weave = (noise+1.4*np.cos(u*tau*300)*np.cos(v*tau*385))/255
    seam = np.abs(np.sin(u*tau*2 + .035*np.sin(tau*v))) < .014
    stitches = seam & (np.sin(v*tau*105) > .32)
    maps = {"Cloth": ramp(design.cloth, pigment + weave - .085*seam + .1*stitches),
            "Lining": ramp(design.inner, .98 + .035*fold + weave),
            "Trousers": ramp(design.pants, .98 + .055*fold + weave)}
    leather = .97 + .04*np.sin(tau*(u*6+v*2)) + 1.6*weave
    maps["Leather"] = ramp(design.inner if id == "snape" else "342b35", leather)
    band = .085*np.exp(-((v-.43-.05*np.cos(u*tau))/.08)**2)
    filaments = .038*np.sin(tau*(u*21 + .31*np.sin(tau*v))) + .021*np.cos(tau*(u*47-v*.58))
    maps["Hair"] = ramp(design.hair, .90+band+filaments+.065*np.cos(tau*(u-.42)))
    tint = tuple(map(int, rgb(design.skin)))
    maps["Face"], maps["FaceSDF"] = face_maps("Shinkai", skin_color=tint,
                                              brow_color=tuple(map(int, rgb("4c3c43" if id != "andromeda" else "716071"))),
                                              brow_drop=.008*design.maturity,
                                              half_width=.081+.012*design.maturity)
    maps["Iris"] = iris_alpha("Shinkai", color=tuple(map(int, rgb(design.eyes))))
    face = ImageDraw.Draw(maps["Face"])

    def ink(points, color, width):
        face.line([(round(x*size), round(y*size)) for x,y in points], fill=color, width=width, joint="curve")

    if id in {"snape", "caim", "dominik"}:
        for side in (-1, 1):
            for shift in (0, .031):
                ink([(.5+side*.24, .537+shift), (.5+side*.277, .549+shift),
                     (.5+side*.299, .568+shift)], "#98666b", 10 if id == "snape" else 6)
            ink([(.5+side*.102, .621), (.5+side*.132, .687), (.5+side*.145, .735)],
                "#a87672", 11 if id == "snape" else 6)
    if id == "musashi":
        face.polygon([(int(x*size), int(y*size)) for x,y in
                      ((.67,.37),(.731,.403),(.72,.473),(.755,.54),(.73,.58),(.736,.654),
                       (.694,.638),(.671,.576),(.650,.54),(.665,.467))], fill="#4a3c52")
        ink([(.687,.389),(.703,.476),(.678,.525),(.712,.59),(.716,.633)], "#252332", 16)
        ink([(.690,.407),(.719,.466),(.698,.545),(.730,.624)], "#866a74", 8)
    if id == "mizu":
        draw = ImageDraw.Draw(maps["Cloth"])
        draw.line([(1000, 680), (1017, 651), (1034, 680), (1017, 699), (1000, 680)],
                  fill="#e9bd8a", width=8)
    if detail:
        detail(maps, size)
    for name, im in maps.items():
        path = target / f"{name}.png"
        im.save(path, compress_level=3)
        meta = path.with_suffix(".png.meta")
        metadata(meta)
        if name == "FaceSDF":
            meta.write_text(meta.read_text().replace("sRGBTexture: 1", "sRGBTexture: 0"))


if __name__ == "__main__":
    import argparse
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--character", action="append", choices=DESIGNS)
    args = parser.parse_args()
    args.output.mkdir(parents=True, exist_ok=True)
    from character_texture_meta import metadata
    metadata(args.output.with_suffix(".meta"), folder=True)
    for character in args.character or DESIGNS:
        paint(character, args.output/character)
        print(f"{character}: {len(list((args.output/character).glob('*.png')))} mapas 2048 × 2048", flush=True)
