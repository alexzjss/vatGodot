"""Monta WebP animado e folha de contato a partir dos quadros de bake_animations.py (requer Pillow).

python3 Tools/blender/assemble_previews.py DIR_DOS_QUADROS DIR_DE_SAIDA
"""
import sys
from pathlib import Path

from PIL import Image, ImageDraw

sys.path.insert(0, str(Path(__file__).resolve().parent))
import vat_animations as animations


def main():
    source, out = Path(sys.argv[1]), Path(sys.argv[2])
    out.mkdir(parents=True, exist_ok=True)
    sheet_rows, animated = [], []
    for clip in animations.CLIPS:
        files = sorted((source/clip.name).glob("*.png"))
        if not files:
            continue
        frames = [Image.open(f).convert("RGB") for f in files]
        for frame in frames:
            ImageDraw.Draw(frame).text((8, 8), f"{clip.name}  ({clip.inspiration})", fill="white")
        frames[0].save(out/f"{clip.name}.webp", save_all=True, append_images=frames[1:],
                       duration=1000*2//animations.FPS, loop=0, quality=80)
        animated.append(frames)
        picks = [frames[round(i*(len(frames)-1)/7)] for i in range(8)]
        row = Image.new("RGB", (8*240, 267))
        for i, frame in enumerate(picks):
            row.paste(frame.resize((240, 267)), (i*240, 0))
        ImageDraw.Draw(row).text((8, 250), clip.name, fill="white")
        sheet_rows.append(row)
    for page in range(0, len(sheet_rows), 7):
        rows = sheet_rows[page:page+7]
        sheet = Image.new("RGB", (rows[0].width, 267*len(rows)))
        for i, row in enumerate(rows):
            sheet.paste(row, (0, i*267))
        sheet.save(out/f"folha_de_contato_{page//7+1}.png")
    columns, total = 5, 90
    mosaic = []
    for tick in range(total):
        board = Image.new("RGB", (columns*270, 300*((len(animated)+columns-1)//columns)), (54, 58, 66))
        for i, frames in enumerate(animated):
            board.paste(frames[tick % len(frames)].resize((270, 300)), (i % columns*270, i//columns*300))
        mosaic.append(board)
    mosaic[0].save(out/"todas_as_animacoes.webp", save_all=True, append_images=mosaic[1:],
                   duration=1000*2//animations.FPS, loop=0, quality=75)
    print(f"Prévias em {out.resolve()}: {len(animated)} clipes")


if __name__ == "__main__":
    main()
