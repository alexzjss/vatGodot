import argparse
import os
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont, ImageOps


WEAPONS = [
    ("ShinkaiKatana","Katana de Shinkai","Aço negro · ouro · tsuka-ito","katana.jpg"),
    ("MikhailKatana","Katana de Mikhail","Aço polido · prata · vento ciano",None),
    ("LancaRa","Lança da Criação: Ra","Cobre · penas marfim · núcleo de fogo","I18_lanca_ra.jpg"),
    ("LancaSerpente","Lança da Criação: Serpente","Prata · crescentes · tridente","I18_lanca_serpente.jpg"),
    ("Kazerehai","Kazerehai","Nuvens turquesa · dragão · bainha com kanji","B13_kazerehai.jpg"),
    ("EspadaRubra","Espada Rubra","Rubi facetado · guarda assimétrica",None),
    ("PerfuradoraMontanhas","Perfuradora de Montanhas","Broca helicoidal · manopla reforçada",None),
    ("RetalhadoraNuvens","Retalhadora de Nuvens","Aço escuro · jade · dragão dourado",None),
    ("Starcutter","Starcutter","Vento azul · guarda bifurcada · correntes",None),
    ("KatanaCacadora","Katana Caçadora","Aço oxidado · tsuba vazada · seda vermelha",None),
    ("Rapieira","Rapieira","Guarda de cesta · águia coroada",None),
    ("MachadinhaCombate","Machadinha de Combate","Ferro · lâmina barbada · espigão",None),
    ("EspadaSaqueadora","Espada Saqueadora","Montante serrilhado · runas verdes",None),
    ("BengalaSnape","Bengala do Snape","Marfim poroso · cabeça curva de fêmur","B03_snape_bengala.jpg"),
    ("Aurora","Aurora","Ouro · tsuba solar · trança branca",None),
    ("Marreta","Marreta","Ferro forjado · madeira · tiras rebitadas",None),
    ("EspadaOsso","Espada de Osso","Vértebras · presas · guarda mandibular",None),
    ("LancaGeada","Lança de Geada","Estilhaços cristalinos · prata",None),
    ("MachadoChifre","Machado de Chifre","Ferro escuro · chifres · fendas de brasa",None),
    ("NoiteSata","Noite de Satã","Aço negro · fio violeta · ouro antigo",None),
    ("Mizurehai","Mizurehai","Aço água-azul · bronze · espirais verdes","laminas_iniciais.jpg"),
    ("Denkirehai","Denkirehai","Odachi azul · relâmpagos · trança dourada","raio.jpg"),
]
SHEATHS={"ShinkaiKatana","MikhailKatana","Kazerehai"}
BG=(14,17,22)
TEXT=(231,223,205)
MUTED=(164,160,150)
GOLD=(195,159,101)
FRAME=(62,59,55)
SANS="/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf"
SERIF="/usr/share/fonts/truetype/dejavu/DejaVuSerif.ttf"


def font(size, serif=False):
    windows=Path(os.environ.get("WINDIR","C:/Windows"))/"Fonts"
    macos=Path("/System/Library/Fonts/Supplemental")
    candidates=(
        (SERIF,windows/"times.ttf",macos/"Times New Roman.ttf") if serif else
        (SANS,windows/"arial.ttf",macos/"Arial.ttf")
    )
    for path in candidates:
        try:
            return ImageFont.truetype(str(path),size)
        except OSError:
            continue
    return ImageFont.load_default(size=size)


def fitted(draw, txt, max_width, start, serif=False):
    for n in range(start,10,-1):
        f=font(n,serif)
        if draw.textlength(txt,font=f)<=max_width:
            return f
    return font(10,serif)


def background(size):
    return Image.new("RGB",size,BG)


def shot(canvas, path, rect, trim=False, tone=(26,29,35)):
    x,y,w,h=rect
    image=Image.open(path).convert("RGBA")
    if path.stem.startswith("Weapon_BengalaSnape"):
        image=image.transpose(Image.Transpose.ROTATE_180)
    if trim:
        image=image.crop(image.getbbox())
    art=ImageOps.contain(image,(w,h),Image.Resampling.LANCZOS)
    if tone:
        panel=Image.new("RGB",(w,h),tone)
        canvas.paste(panel,(x,y))
    canvas.paste(art,(x+(w-art.width)//2,y+(h-art.height)//2),art)


def label(draw, point, text, size=21):
    draw.text(point,text,font=font(size),fill=GOLD)


def single(out, renders, refs, row, index):
    key,name,subtitle,ref=row
    canvas=background((2100,1800))
    d=ImageDraw.Draw(canvas)
    label(d,(90,64),f"VÍNCULOS ALÉM DO TEMPO   /   ARSENAL   /   {index:02d}")
    d.text((86,105),name,font=font(66,True),fill=TEXT)
    d.text((90,193),subtitle,font=font(26),fill=MUTED)
    d.line((90,256,2010,256),fill=FRAME,width=2)
    main=renders/f"Weapon_{key}.png"
    detail=renders/f"Weapon_{key}_Detail.png"
    if key in SHEATHS:
        shot(canvas,main,(92,315,530,1355),trim=True)
        shot(canvas,renders/f"Weapon_{key}_Sheath.png",(635,315,255,1355),trim=True,tone=(24,27,33))
        label(d,(644,1692),"BAINHA",19)
    else:
        shot(canvas,main,(92,315,798,1355),trim=True)
    shot(canvas,detail,(924,315,1084,750))
    label(d,(924,278),"MODELO 3D   /   DETALHE")
    if ref:
        source=next(refs.rglob(ref))
        shot(canvas,source,(924,1122,1084,548),tone=(24,25,31))
        kind="REFERÊNCIA 2D ANÁLOGA   /   KATANA DE MUSASHI" if key=="ShinkaiKatana" else "REFERÊNCIA 2D   /   ARTE FORNECIDA"
        label(d,(924,1081),kind)
    else:
        # Keep a second crop for silhouettes whose source is the game prop.
        shot(canvas,main,(924,1122,1084,548),trim=True,tone=(24,25,31))
        label(d,(924,1081),"MODELO 3D   /   ESTUDO DE SILHUETA")
    label(d,(92,278),"MODELO 3D   /   VISTA COMPLETA")
    d.line((90,1746,2010,1746),fill=FRAME,width=2)
    d.text((90,1758),"BLENDER 4.2 LTS   /   CYCLES   /   MATERIAIS 2K",font=font(18),fill=MUTED)
    canvas.save(out/f"{index:02d}_{key}.png",optimize=True)


def contact(out,renders):
    w,h=3000,2980
    canvas=background((w,h))
    d=ImageDraw.Draw(canvas)
    label(d,(64,53),"VÍNCULOS ALÉM DO TEMPO  /  CAMPANHA",26)
    d.text((60,90),"Arsenal da Campanha",font=font(79,True),fill=TEXT)
    d.text((64,195),"22 armas · 3 bainhas · materiais pintados em 2K",font=font(28),fill=MUTED)
    d.line((64,247,w-64,247),fill=FRAME,width=2)
    for i,(key,name,subtitle,_) in enumerate(WEAPONS):
        row,col=divmod(i,6)
        x,y=64+col*481,281+row*653
        d.rectangle((x,y,x+463,y+624),fill=(26,29,35),outline=FRAME,width=1)
        label(d,(x+18,y+15),f"{i+1:02d}",22)
        if key in SHEATHS:
            shot(canvas,renders/f"Weapon_{key}.png",(x+28,y+48,273,486),trim=True,tone=None)
            shot(canvas,renders/f"Weapon_{key}_Sheath.png",(x+304,y+57,125,468),trim=True,tone=None)
        else:
            shot(canvas,renders/f"Weapon_{key}.png",(x+26,y+45,411,490),trim=True,tone=None)
        d.line((x+18,y+549,x+445,y+549),fill=FRAME,width=1)
        d.text((x+18,y+560),name,font=fitted(d,name,425,28,True),fill=TEXT)
        d.text((x+18,y+596),subtitle,font=fitted(d,subtitle,425,15),fill=MUTED)
    d.line((64,2918,w-64,2918),fill=FRAME,width=2)
    d.text((64,2933),"RENDER DE ESTÚDIO   /   BLENDER CYCLES   /   ARQUIVOS FBX EM ESCALA MÉTRICA",
           font=font(18),fill=MUTED)
    canvas.save(out/"Arsenal_Contact_Sheet.png",optimize=True)


def main():
    cli=argparse.ArgumentParser()
    cli.add_argument("renders",type=Path)
    cli.add_argument("references",type=Path)
    cli.add_argument("output",type=Path)
    args=cli.parse_args()
    args.output.mkdir(parents=True,exist_ok=True)
    contact(args.output,args.renders)
    for index,row in enumerate(WEAPONS,1):
        single(args.output,args.renders,args.references,row,index)
    print(f"Arsenal_Contact_Sheet.png + {len(WEAPONS)} pranchas PNG individuais.")


if __name__=="__main__":
    main()
