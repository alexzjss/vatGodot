"""Compose the legacy artwork and EEVEE boss previews without repainting either."""

import argparse
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont, ImageOps

from generate_boss_textures import ROOT


ROWS = {
    "omega": ("Ômega", "Rosto jovem, olhos azul-gelo, mechas prata e casaco azul-noite."),
    "azazel": ("Azazel", "Chapéu branco, terno preto de lapelas bordadas e olhos amarelos fendidos."),
    "trovao": ("Trovão Branco", "Armadura segmentada branca e preta, detalhes ouro, visor V e garras."),
    "trovao2": ("2º Trovão Branco", "Armadura monocromática, máscara escura, fendas brancas e grade."),
    "trent": ("Trent", "Armadura queimada, visor rubro, respirador, cristal e capa rasgada."),
    "cronos": ("Cronos", "Cabelo rosa, íris-relógio, marcas escuras e ombreira de bronze."),
    "mamon": ("Mamon", "Gola rubra, marcas faciais e lâmina cristalina no antebraço direito."),
    "one": ("The One", "Louro de olhos azuis, traje carvão, capa azul e número 1 dourado."),
    "sirius": ("Sirius", "Armadura de escamas azul-noite, estrela dourada e capa vinho."),
    "samael": ("Samael", "Capuz profundo, bronze esverdeado, vestes em camadas e seis asas."),
    "kaiser": ("Kaiser", "Pele morena, moicano, olhos vermelhos e roupa marcial de rua."),
    "kaizer": ("Kaizer", "Juba rubra, olhos âmbar, uniforme escuro e manto de brasa."),
    "morpheus": ("Morpheus", "Mechas turquesa, olhos âmbar, manto assimétrico e máscara na têmpora."),
}


def load_font(path, size):
    try:
        return ImageFont.truetype(path, size)
    except OSError:
        return ImageFont.load_default()


def compose(legacy, previews, output):
    width, row = 2160, 540
    board = Image.new("RGB", (width, 170 + row*len(ROWS)), "#141922")
    draw = ImageDraw.Draw(board)
    title = load_font("DejaVuSans-Bold.ttf", 58)
    name = load_font("DejaVuSans-Bold.ttf", 40)
    desc = load_font("DejaVuSans.ttf", 26)
    label = load_font("DejaVuSans-Bold.ttf", 23)
    draw.text((48,24), "VÍNCULOS ALÉM DO TEMPO   /   CHEFES", "#e8e5df", font=title)
    draw.text((50,106), "VATBATTLES · REFERÊNCIAS   /   VROID CC0 · RENDERS BLENDER", "#8fbad0", font=label)

    def paste(source, box):
        x,y,w,h = box
        draw.rectangle((x,y,x+w-1,y+h-1), fill="#222835")
        with Image.open(source) as file:
            art = ImageOps.contain(file.convert("RGBA"), (w,h), Image.Resampling.LANCZOS)
            board.paste(art, (x+(w-art.width)//2, y+(h-art.height)//2), art)

    for i,(id,(person,description)) in enumerate(ROWS.items()):
        y=158+i*row
        draw.line((48,y,width-48,y), fill="#47576b", width=3)
        draw.text((48,y+19), f"{i+1:02d}   {person}", "#eae9e4", font=name)
        draw.text((52,y+74), description, "#bcc8d2", font=desc)
        for x,text in [(52,"REFERÊNCIA"),(688,"VROID  /  CORPO ¾"),(1489,"VROID  /  CLOSE")]:
            draw.text((x,y+119), text, "#8fbad0", font=label)
        paste(legacy/id/"splash.webp",(52,y+151,380,362))
        paste(legacy/id/"face.webp",(451,y+151,189,189))
        paste(previews/(id+"-full.png"),(688,y+151,756,362))
        paste(previews/(id+"-face.png"),(1489,y+151,619,362))
    output.parent.mkdir(parents=True, exist_ok=True)
    board.save(output)
    print(f"{output}: {board.width}×{board.height}, {len(ROWS)} comparações")


if __name__ == "__main__":
    cli=argparse.ArgumentParser(description=__doc__)
    cli.add_argument("--legacy",type=Path,default=ROOT.parent/"vatBattles/fighters")
    cli.add_argument("--previews",type=Path,default=ROOT/"AssetDownloads/boss-previews")
    cli.add_argument("--output",type=Path,required=True)
    args=cli.parse_args()
    compose(args.legacy,args.previews,args.output)
