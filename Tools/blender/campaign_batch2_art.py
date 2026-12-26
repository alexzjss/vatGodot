"""Reference, palette and texture recipes for the second campaign batch."""

import argparse
from functools import partial
from pathlib import Path

import numpy as np

from campaign_batch1_art import Design, paint
from character_texture_meta import metadata


B = "prologos_b_c/"
I = "ato1/"
DESIGNS = {
    "homem_de_manto": Design(B+"B04_homem_manto.png", "hood", "413128", "514450", "766062",
                             "mantle", "211e27", "35272d", "746164", "272530", 1.02, .32),
    "newt": Design(B+"B05_newt.png", "waves", "514037", "7b674b", "d6ad9b",
                   "tailcoat", "303d55", "b9a597", "82624a", "37353e", .96, .10),
    "oren_winchester": Design(I+"I01_oren_winchester.jpg", "parted", "47342e", "5e766b", "ba8d77",
                               "overshirt", "494851", "353239", "827b77", "4c4544", .94, .47),
    "barone": Design(I+"I02_barone.jpg", "fedora", "252127", "553e38", "b48d7a",
                     "gym", "252733", "383743", "b5aa96", "252632", 1.21, .45),
    "rei_yamanaka": Design(I+"I06_rei_yamanaka.jpg", "violet", "4e377a", "b06cc5", "dec1d3",
                          "combat", "29243c", "43325b", "8772b8", "282439", .99, -.23, True),
    "seraphine": Design(I+"I06_seraphine.jpg", "ice", "a5c8e6", "596eae", "efd1cc",
                       "combat", "354b73", "aac5dc", "c7d9ed", "374764", 1.02, -.23, True),
    "john_cavaleiro_fantasma": Design(I+"I16_john_cavaleiro_fantasma.png", "flame", "271b24", "e87b29",
                                     "c1a38b", "rider", "262330", "463238", "a2939f", "302d38", 1.16, .60),
}


def detail(id, maps, size):
    from PIL import Image, ImageDraw

    if id == "oren_winchester":
        grid = (np.arange(size, dtype=np.float32)/size*8)%1
        band = .23*((grid>.12)&(grid<.46))+.33*((grid>.18)&(grid<.26))+.58*(abs(grid-.65)<.024)
        pigment = np.asarray(maps["Cloth"], dtype=np.float32)
        pigment = pigment*(.77+band[:,None,None]+band[None,:,None])
        pigment += (band[:,None,None]+band[None,:,None])*53
        maps["Cloth"] = Image.fromarray(np.uint8(np.clip(pigment,0,255)))
    if id == "homem_de_manto":
        rgb = np.asarray(maps["Face"], dtype=np.float32).copy()
        t = np.linspace(.26, .77, size)[:,None,None]
        maps["Face"] = Image.fromarray(np.uint8(rgb*t))
    if id == "john_cavaleiro_fantasma":
        y,x = np.ogrid[:size,:size]
        grain = .982+.035*np.sin(x/39+y/48)+.024*np.cos(x/16-y/31)
        soot = .19*np.exp(-((y/size-.12)/.19)**2)
        maps["Face"] = Image.fromarray(np.uint8((grain-soot)[...,None]*[179,165,141]))
    if id in {"rei_yamanaka", "seraphine", "john_cavaleiro_fantasma"}:
        draw = ImageDraw.Draw(maps["Cloth"])
        accent = {"rei_yamanaka":"#624589", "seraphine":"#819dc4",
                  "john_cavaleiro_fantasma":"#605564"}[id]
        for x in (.34,.66):
            draw.line([(int((x+dx)*size),int(y*size)) for dx,y in
                       ((-.019,.04),(0,.35),(.011,.63),(0,.91))],fill=accent,width=8)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--character", action="append", choices=DESIGNS)
    args = parser.parse_args()
    args.output.mkdir(parents=True,exist_ok=True)
    metadata(args.output.with_suffix(".meta"),folder=True)
    for id in args.character or DESIGNS:
        paint(id,args.output/id,DESIGNS[id],partial(detail,id))
        print(f"{id}: 8 mapas 2048 × 2048",flush=True)
