"""Generate 2K UV-aligned cel-shaded textures for Mikhail, Shinkai, and Thomas on VRoid Male CC0 UVs.

Usage:
  python3 Tools/blender/generate_trio_vroid_textures.py \
      --vroid-tex /home/ubuntu/work_vroid/vroid_textures \
      --out Assets/_Project/Art/Textures/Characters
"""
import argparse
import math
from pathlib import Path
from uuid import NAMESPACE_URL, uuid5

import numpy as np
from PIL import Image, ImageDraw, ImageFilter


SIZE = 2048


def hex_rgb(code: str) -> np.ndarray:
    h = code.lstrip("#")
    return np.array([int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16)], dtype=np.float32)


def clamp_u8(arr: np.ndarray) -> np.ndarray:
    return np.clip(arr, 0, 255).astype(np.uint8)


def write_tex_meta(path: Path, normal: bool = False, repeat: bool = False):
    meta = Path(str(path) + ".meta")
    if meta.exists():
        return
    rel = str(path).split("Assets/", 1)[-1]
    guid = uuid5(NAMESPACE_URL, "vat-unity:vroid-tex:" + rel).hex
    wrap = 0 if repeat else 1
    content = (
        f"fileFormatVersion: 2\n"
        f"guid: {guid}\n"
        f"TextureImporter:\n"
        f"  internalIDToNameTable: []\n"
        f"  externalObjects: {{}}\n"
        f"  serializedVersion: 12\n"
        f"  mipmaps:\n"
        f"    enableMipMap: 1\n"
        f"    sRGBTexture: {int(not normal)}\n"
        f"  textureSettings:\n"
        f"    serializedVersion: 2\n"
        f"    filterMode: 2\n"
        f"    aniso: 4\n"
        f"    wrapU: {wrap}\n"
        f"    wrapV: {wrap}\n"
        f"    wrapW: {wrap}\n"
        f"  maxTextureSize: 2048\n"
        f"  textureType: {int(normal)}\n"
        f"  textureShape: 1\n"
    )
    meta.write_text(content, encoding="utf-8")


def write_folder_meta(folder: Path):
    meta = Path(str(folder) + ".meta")
    if meta.exists():
        return
    rel = str(folder).split("Assets/", 1)[-1]
    guid = uuid5(NAMESPACE_URL, "vat-unity:vroid-folder:" + rel).hex
    meta.write_text(
        f"fileFormatVersion: 2\nguid: {guid}\nfolderAsset: yes\nDefaultImporter:\n  externalObjects: {{}}\n",
        encoding="utf-8",
    )


def draw_jagged_scar(draw: ImageDraw.ImageDraw, pts, width: int, fill_col, edge_col, core_col):
    """Draw an organic tapered anime battle scar with pointed tips and subtle uneven edges."""
    # Sample dense polyline with tapered width (0 at ends, full in middle)
    dense = []
    for i in range(len(pts) - 1):
        x0, y0 = pts[i]
        x1, y1 = pts[i + 1]
        steps = max(8, int(math.hypot(x1 - x0, y1 - y0) / 5))
        for s in range(steps):
            t = s / steps
            dense.append((x0 + (x1 - x0) * t, y0 + (y1 - y0) * t))
    dense.append(pts[-1])
    n = len(dense)
    for layer_scale, col in [(1.35, edge_col), (1.0, fill_col), (0.38, core_col)]:
        poly_l, poly_r = [], []
        for idx, (px, py) in enumerate(dense):
            u = idx / max(1, n - 1)
            taper = math.sin(math.pi * u) ** 0.55
            jitter = 1.0 + 0.18 * math.sin(idx * 1.7)
            r = max(0.8, 0.5 * width * layer_scale * taper * jitter)
            prev_p = dense[max(0, idx - 1)]
            next_p = dense[min(n - 1, idx + 1)]
            dx, dy = next_p[0] - prev_p[0], next_p[1] - prev_p[1]
            ln = max(1e-4, math.hypot(dx, dy))
            nx, ny = -dy / ln, dx / ln
            poly_l.append((px + nx * r, py + ny * r))
            poly_r.append((px - nx * r, py - ny * r))
        draw.polygon(poly_l + list(reversed(poly_r)), fill=col)


def generate_face(vroid_face_path: Path, hero: str, spec: dict, out_path: Path):
    """Generate 2048x2048 VRoid-UV-aligned anime face texture."""
    base = Image.open(vroid_face_path).convert("RGB").resize((SIZE, SIZE), Image.Resampling.LANCZOS)
    arr = np.asarray(base, dtype=np.float32)

    # Remap VRoid base skin tone to hero's target skin tone while preserving ear/socket/mouth shading
    src_skin = np.array([250.0, 224.0, 206.0], dtype=np.float32)
    dst_skin = hex_rgb(spec["skin"])
    ratio = dst_skin / np.maximum(src_skin, 1.0)
    # Apply gentle tone shift and slightly boost contrast for crisp cel-shading
    arr = arr * (0.35 + 0.65 * ratio[None, None, :])

    # Subtle anime blush on cheeks and nose bridge warmth
    yy, xx = np.mgrid[0:SIZE, 0:SIZE].astype(np.float32) / SIZE
    cheek_l = np.exp(-(((xx - 0.34) / 0.075) ** 2 + ((yy - 0.63) / 0.045) ** 2))
    cheek_r = np.exp(-(((xx - 0.66) / 0.075) ** 2 + ((yy - 0.63) / 0.045) ** 2))
    blush = (cheek_l + cheek_r) * 0.22
    blush_col = hex_rgb(spec["blush"])
    arr = arr * (1.0 - blush[..., None]) + blush_col[None, None, :] * blush[..., None]

    # Slight forehead top shadow (under bangs) for anime depth
    forehead_sh = np.exp(-(((xx - 0.50) / 0.26) ** 2 + ((yy - 0.36) / 0.09) ** 2)) * 0.10
    arr = arr * (1.0 - forehead_sh[..., None]) + (dst_skin * 0.84)[None, None, :] * forehead_sh[..., None]

    img = Image.fromarray(clamp_u8(arr), mode="RGB")
    draw = ImageDraw.Draw(img, "RGBA")

    # Crisp anime nose shadow & line (VRoid nose is centered at x=0.50, y=0.61..0.67)
    nx = int(0.50 * SIZE)
    draw.polygon(
        [(nx, int(0.605 * SIZE)), (nx + 10, int(0.658 * SIZE)), (nx - 3, int(0.665 * SIZE))],
        fill=(155, 108, 92, 130),
    )
    draw.line([(nx - 1, int(0.615 * SIZE)), (nx - 2, int(0.660 * SIZE))], fill=(92, 58, 48, 185), width=4)

    # Crisp determined anime mouth line (VRoid mouth is centered at x=0.50, y=0.752)
    my = int(0.753 * SIZE)
    mw = int(0.068 * SIZE)
    mouth_col = (110, 62, 56, 210)
    if hero == "Mikhail":
        # Fierce slight scowl
        draw.line([(nx - mw, my + 6), (nx - mw // 3, my - 2), (nx + mw // 3, my - 2), (nx + mw, my + 6)],
                  fill=mouth_col, width=7, joint="curve")
    elif hero == "Shinkai":
        # Cool stoic flat mouth
        draw.line([(nx - mw, my + 1), (nx, my + 2), (nx + mw, my + 1)], fill=mouth_col, width=6)
    else:
        # Thomas: firm confident line
        draw.line([(nx - mw, my + 2), (nx, my), (nx + mw, my + 2)], fill=mouth_col, width=6)
    # Subtle lower lip shadow
    draw.line([(nx - mw // 2, my + 18), (nx + mw // 2, my + 18)], fill=(175, 125, 110, 95), width=5)

    # Mikhail's signature facial scars (nose bridge + cheeks + right brow/temple scar from mikhail_sheet.png)
    if hero == "Mikhail":
        scar_layer = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
        sdraw = ImageDraw.Draw(scar_layer, "RGBA")
        # Broad scar crossing the nose bridge and both cheeks
        pts_main = [
            (int(0.24 * SIZE), int(0.625 * SIZE)),
            (int(0.32 * SIZE), int(0.635 * SIZE)),
            (int(0.41 * SIZE), int(0.618 * SIZE)),
            (int(0.50 * SIZE), int(0.605 * SIZE)),
            (int(0.59 * SIZE), int(0.618 * SIZE)),
            (int(0.68 * SIZE), int(0.635 * SIZE)),
            (int(0.76 * SIZE), int(0.625 * SIZE)),
        ]
        draw_jagged_scar(
            sdraw,
            pts_main,
            width=18,
            fill_col=(188, 126, 112, 220),
            edge_col=(156, 98, 86, 140),
            core_col=(128, 72, 64, 235),
        )
        # Forehead / right temple scar (visible on right side of his face in mikhail_sheet.png)
        pts_brow = [
            (int(0.30 * SIZE), int(0.405 * SIZE)),
            (int(0.33 * SIZE), int(0.445 * SIZE)),
            (int(0.355 * SIZE), int(0.490 * SIZE)),
        ]
        draw_jagged_scar(
            sdraw,
            pts_brow,
            width=12,
            fill_col=(186, 124, 110, 210),
            edge_col=(154, 96, 84, 130),
            core_col=(126, 70, 62, 220),
        )
        # Subtle chin/jaw nick
        pts_jaw = [
            (int(0.63 * SIZE), int(0.70 * SIZE)),
            (int(0.67 * SIZE), int(0.72 * SIZE)),
        ]
        draw_jagged_scar(
            sdraw,
            pts_jaw,
            width=9,
            fill_col=(186, 124, 110, 180),
            edge_col=(154, 96, 84, 110),
            core_col=(126, 70, 62, 190),
        )
        scar_soft = scar_layer.filter(ImageFilter.GaussianBlur(radius=1.2))
        img = Image.alpha_composite(img.convert("RGBA"), scar_soft).convert("RGB")

    img.save(out_path, "PNG")
    write_tex_meta(out_path)


def generate_body(vroid_body_path: Path, hero: str, spec: dict, out_path: Path):
    """Generate 2048x2048 VRoid-UV-aligned body skin texture (with Mikhail's chest/ab/wrist scars)."""
    base = Image.open(vroid_body_path).convert("RGB").resize((SIZE, SIZE), Image.Resampling.LANCZOS)
    arr = np.asarray(base, dtype=np.float32)

    src_skin = np.array([250.0, 224.0, 206.0], dtype=np.float32)
    dst_skin = hex_rgb(spec["skin"])
    ratio = dst_skin / np.maximum(src_skin, 1.0)
    arr = arr * (0.30 + 0.70 * ratio[None, None, :])
    img = Image.fromarray(clamp_u8(arr), mode="RGB")

    if hero == "Mikhail":
        # Remove VRoid's dark underwear waistband on the lower abs so Mikhail's bare torso meets his white belt cleanly
        y0, y1 = int(0.415 * SIZE), int(0.515 * SIZE)
        x0, x1 = int(0.24 * SIZE), int(0.76 * SIZE)
        skin_patch = np.array([240.0, 200.0, 174.0], dtype=np.float32)
        sub = arr[y0:y1, x0:x1]
        dark_mask = (sub.mean(axis=-1) < 120.0)[..., None]
        arr[y0:y1, x0:x1] = np.where(dark_mask, skin_patch[None, None, :], sub)
        img = Image.fromarray(clamp_u8(arr), mode="RGB")

        # Mikhail's open vest shows muscular pecs, abs, and criss-cross battle scars!
        # In VRoid Body UV (2048x2048):
        # Front chest/abs live in x = 0.28..0.72, y = 0.08..0.43 (center x = 0.50).
        overlay = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
        odraw = ImageDraw.Draw(overlay, "RGBA")

        # Sculpted cel-shaded pec & ab linework
        musc_sh = (182, 132, 112, 135)
        musc_ln = (128, 84, 68, 175)
        cx = int(0.50 * SIZE)
        # Collarbones
        odraw.line([(cx - 210, int(0.155 * SIZE)), (cx - 25, int(0.180 * SIZE))], fill=musc_ln, width=6)
        odraw.line([(cx + 210, int(0.155 * SIZE)), (cx + 25, int(0.180 * SIZE))], fill=musc_ln, width=6)
        # Pectoral lower contours
        for side in (-1, 1):
            pts_pec = [
                (cx + side * 18, int(0.240 * SIZE)),
                (cx + side * 110, int(0.268 * SIZE)),
                (cx + side * 205, int(0.248 * SIZE)),
            ]
            odraw.line(pts_pec, fill=musc_sh, width=16, joint="curve")
            odraw.line(pts_pec, fill=musc_ln, width=5, joint="curve")
        # Center sternum & linea alba
        odraw.line([(cx, int(0.195 * SIZE)), (cx, int(0.415 * SIZE))], fill=musc_sh, width=12)
        odraw.line([(cx, int(0.210 * SIZE)), (cx, int(0.410 * SIZE))], fill=musc_ln, width=4)
        # 6-pack abs horizontal divisions
        for ay in (0.312, 0.362, 0.405):
            y = int(ay * SIZE)
            odraw.line([(cx - 125, y + 6), (cx, y - 4), (cx + 125, y + 6)], fill=musc_sh, width=14)
            odraw.line([(cx - 115, y + 5), (cx, y - 3), (cx + 115, y + 5)], fill=musc_ln, width=4)

        # Criss-cross battle scars on chest & abs (matching mikhail_sheet.png)
        scars = [
            [(int(0.39 * SIZE), int(0.205 * SIZE)), (int(0.50 * SIZE), int(0.255 * SIZE)), (int(0.61 * SIZE), int(0.295 * SIZE))],
            [(int(0.60 * SIZE), int(0.210 * SIZE)), (int(0.49 * SIZE), int(0.260 * SIZE)), (int(0.38 * SIZE), int(0.315 * SIZE))],
            [(int(0.41 * SIZE), int(0.340 * SIZE)), (int(0.52 * SIZE), int(0.365 * SIZE)), (int(0.60 * SIZE), int(0.395 * SIZE))],
            [(int(0.58 * SIZE), int(0.335 * SIZE)), (int(0.45 * SIZE), int(0.380 * SIZE))],
            # Forearm / wrist scars (arms sit in x=0.0..0.23 and x=0.77..1.0, y=0.52..0.90)
            [(int(0.05 * SIZE), int(0.76 * SIZE)), (int(0.18 * SIZE), int(0.79 * SIZE))],
            [(int(0.82 * SIZE), int(0.79 * SIZE)), (int(0.95 * SIZE), int(0.76 * SIZE))],
        ]
        for pts in scars:
            draw_jagged_scar(
                odraw,
                pts,
                width=16,
                fill_col=(188, 126, 112, 225),
                edge_col=(154, 96, 84, 145),
                core_col=(124, 68, 60, 235),
            )
        overlay = overlay.filter(ImageFilter.GaussianBlur(radius=1.0))
        img = Image.alpha_composite(img.convert("RGBA"), overlay).convert("RGB")

    img.save(out_path, "PNG")
    write_tex_meta(out_path)


def generate_iris(vroid_iris_path: Path, hero: str, spec: dict, out_path: Path):
    """Generate vibrant 2048x1024 anime irises aligned to VRoid EyeIris UV mask."""
    W, H = 2048, 1024
    ref = Image.open(vroid_iris_path).convert("RGBA").resize((W, H), Image.Resampling.LANCZOS)
    alpha = np.asarray(ref, dtype=np.float32)[..., 3] / 255.0

    # Find centers of left and right iris from alpha mask
    yy, xx = np.mgrid[0:H, 0:W].astype(np.float32)
    out = np.zeros((H, W, 4), dtype=np.float32)

    main_c = hex_rgb(spec["eye_main"])
    dark_c = hex_rgb(spec["eye_dark"])
    light_c = hex_rgb(spec["eye_light"])

    for half_idx, (x0, x1) in enumerate([(0, W // 2), (W // 2, W)]):
        sub_a = alpha[:, x0:x1]
        ys, xs = np.where(sub_a > 0.25)
        cx = float(xs.mean()) + x0
        cy = float(ys.mean())
        rx = max(1.0, (float(xs.max() - xs.min()) * 0.5))
        ry = max(1.0, (float(ys.max() - ys.min()) * 0.5))

        nx = (xx - cx) / rx
        ny = (yy - cy) / ry
        r = np.sqrt(nx * nx + ny * ny)
        theta = np.arctan2(ny, nx)

        # Radial anime iris fibers
        fibers = (
            0.50 * np.cos(36 * theta + 2.5 * r)
            + 0.30 * np.sin(72 * theta - 4.0 * r)
            + 0.20 * np.cos(18 * theta)
        )

        # Base vertical anime gradient: darker top under upper lid, vivid middle, luminous lower crescent
        top_shade = np.clip((-ny + 0.15) * 0.95, 0.0, 1.0)
        low_glow = np.exp(-((ny - 0.42) / 0.30) ** 2 - (nx / 0.62) ** 2)
        ring = np.exp(-((r - 0.62) / 0.22) ** 2)

        col = (
            main_c[None, None, :] * (0.85 + 0.22 * fibers[..., None] * ring[..., None])
            * (1.0 - 0.55 * top_shade[..., None])
            + dark_c[None, None, :] * (0.55 * top_shade[..., None])
            + light_c[None, None, :] * (0.85 * low_glow[..., None])
        )

        # Outer dark limbal ring
        limbal = np.clip((r - 0.80) / 0.16, 0.0, 1.0)
        col = col * (1.0 - limbal[..., None]) + (dark_c * 0.35)[None, None, :] * limbal[..., None]

        # Crisp dark anime pupil
        pupil_r = 0.26 if hero == "Mikhail" else 0.30
        pupil = np.clip((pupil_r - r) / 0.055, 0.0, 1.0)
        col = col * (1.0 - pupil[..., None]) + np.array([18.0, 14.0, 24.0])[None, None, :] * pupil[..., None]

        # Bright anime catchlights (upper-left primary + lower-right secondary spark)
        h1 = np.exp(-(((nx + 0.30) / 0.17) ** 2 + ((ny + 0.28) / 0.16) ** 2))
        h2 = np.exp(-(((nx - 0.32) / 0.09) ** 2 + ((ny - 0.30) / 0.09) ** 2))
        hl = np.clip(h1 * 1.15 + h2 * 0.85, 0.0, 1.0)
        col = col * (1.0 - hl[..., None]) + np.array([255.0, 255.0, 255.0])[None, None, :] * hl[..., None]

        mask = (xx >= x0) & (xx < x1)
        out[mask, :3] = col[mask]

    out[..., 3] = alpha * 255.0
    Image.fromarray(clamp_u8(out), mode="RGBA").save(out_path, "PNG")
    write_tex_meta(out_path)


def generate_brow(vroid_brow_path: Path, brow_hex: str, out_path: Path):
    """Recolor VRoid eyebrow texture cleanly to match hero's hair."""
    ref = Image.open(vroid_brow_path).convert("RGBA")
    arr = np.asarray(ref, dtype=np.float32)
    c = hex_rgb(brow_hex)
    lum = (0.299 * arr[..., 0] + 0.587 * arr[..., 1] + 0.114 * arr[..., 2]) / 255.0
    arr[..., 0] = c[0] * (0.45 + 0.55 * lum)
    arr[..., 1] = c[1] * (0.45 + 0.55 * lum)
    arr[..., 2] = c[2] * (0.45 + 0.55 * lum)
    Image.fromarray(clamp_u8(arr), mode="RGBA").save(out_path, "PNG")
    write_tex_meta(out_path)


def generate_hair_tex(spec: dict, out_path: Path):
    """Generate 2048x2048 anisotropic cel-shaded anime hair texture with angel-ring highlight."""
    u = np.linspace(0.0, 1.0, SIZE, dtype=np.float32)[None, :]
    v = np.linspace(0.0, 1.0, SIZE, dtype=np.float32)[:, None]

    # Strand flow runs along V (root=0 -> tip=1), fibers across U
    wave = u + 0.012 * np.sin(2.0 * math.pi * v)
    strands = (
        0.50 * np.cos(24.0 * 2.0 * math.pi * wave)
        + 0.28 * np.cos(62.0 * 2.0 * math.pi * wave)
        + 0.22 * np.sin(110.0 * 2.0 * math.pi * wave)
    )
    # Two-tone anime cel-shaded angel ring highlight band around v=0.38
    ring_wave = 0.38 + 0.045 * np.sin(4.0 * math.pi * u) + 0.025 * np.cos(10.0 * math.pi * u)
    ring = np.exp(-(((v - ring_wave) / 0.085) ** 2))
    ring_sharp = np.clip((ring - 0.35) / 0.28, 0.0, 1.0)

    # Root-to-tip depth gradient (slightly deeper at root and very tip)
    root_dark = np.exp(-((v / 0.18) ** 2)) * 0.22
    tip_tint = np.clip((v - 0.72) / 0.28, 0.0, 1.0) * 0.12

    base = hex_rgb(spec["hair_main"])
    deep = hex_rgb(spec["hair_deep"])
    hi = hex_rgb(spec["hair_hi"])

    col = base[None, None, :] * (1.0 - root_dark[..., None]) + deep[None, None, :] * root_dark[..., None]
    col = col * (1.0 + 0.09 * strands[..., None])
    col = col * (1.0 - 0.55 * ring_sharp[..., None]) + hi[None, None, :] * (0.55 * ring_sharp[..., None])
    col = col * (1.0 - tip_tint[..., None]) + deep[None, None, :] * tip_tint[..., None]

    Image.fromarray(clamp_u8(col), mode="RGB").save(out_path, "PNG")
    write_tex_meta(out_path, repeat=True)


def generate_cloth_tex(seed: int, out_color: Path, out_normal: Path):
    """Generate 2048x2048 anime cel-shaded fabric weave & normal map."""
    u = np.linspace(0.0, 1.0, SIZE, dtype=np.float32)[None, :]
    v = np.linspace(0.0, 1.0, SIZE, dtype=np.float32)[:, None]
    tau = 2.0 * math.pi

    warp = np.sin(tau * 96.0 * u)
    weft = np.sin(tau * 112.0 * v)
    weave = 0.55 * warp * weft + 0.22 * np.cos(tau * 192.0 * u) + 0.22 * np.cos(tau * 224.0 * v)
    folds = 0.20 * np.cos(tau * (4.0 * u + 0.25 * np.sin(tau * v) + seed * 0.07)) * (np.sin(tau * v) ** 2)

    rng = np.random.default_rng(seed)
    grain = rng.normal(0.0, 1.5, (SIZE, SIZE)).astype(np.float32)

    albedo = np.clip(236.0 + 7.5 * weave + 14.0 * folds + grain, 0, 255).astype(np.uint8)
    Image.fromarray(np.stack([albedo, albedo, albedo], axis=-1), mode="RGB").save(out_color, "PNG")
    write_tex_meta(out_color, normal=False, repeat=True)

    height = 0.55 * weave + 0.35 * folds
    dy = (np.roll(height, -1, axis=0) - np.roll(height, 1, axis=0)) * 0.45
    dx = (np.roll(height, -1, axis=1) - np.roll(height, 1, axis=1)) * -0.45
    norm = np.sqrt(dx * dx + dy * dy + 1.0)
    normal_img = clamp_u8(127.5 + 127.5 * np.stack((dx, dy, np.ones_like(dx)), axis=-1) / norm[..., None])
    Image.fromarray(normal_img, mode="RGB").save(out_normal, "PNG")
    write_tex_meta(out_normal, normal=True, repeat=True)


HERO_SPECS = {
    "Mikhail": {
        "skin": "#f5cfb4",
        "blush": "#e49d82",
        "eye_main": "#9464cc",
        "eye_dark": "#3b1c60",
        "eye_light": "#d8b4ff",
        "brow": "#28262b",
        "hair_main": "#303036",
        "hair_deep": "#19191e",
        "hair_hi": "#626472",
        "seed": 31,
    },
    "Shinkai": {
        "skin": "#f4d1b6",
        "blush": "#e2a288",
        "eye_main": "#e6ae44",
        "eye_dark": "#6e4010",
        "eye_light": "#fff0a8",
        "brow": "#181c26",
        "hair_main": "#1d222e",
        "hair_deep": "#0f121a",
        "hair_hi": "#485670",
        "seed": 7,
    },
    "Thomas": {
        "skin": "#f9dcc8",
        "blush": "#e8ad98",
        "eye_main": "#cca94c",
        "eye_dark": "#524218",
        "eye_light": "#faf0b4",
        "brow": "#7a8096",
        "hair_main": "#dce2ee",
        "hair_deep": "#9099b0",
        "hair_hi": "#ffffff",
        "seed": 17,
    },
}


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--vroid-tex", type=Path, required=True)
    parser.add_argument("--out", type=Path, required=True)
    args = parser.parse_args()

    vroid_face = args.vroid_tex / "M00_000_00_Face_00.png"
    vroid_body = args.vroid_tex / "M00_001_00_Body_00.png"
    vroid_iris = args.vroid_tex / "M00_000_00_EyeIris_00.png"
    vroid_brow = args.vroid_tex / "M00_000_00_FaceBrow_00.png"

    args.out.mkdir(parents=True, exist_ok=True)
    write_folder_meta(args.out)

    for hero, spec in HERO_SPECS.items():
        hdir = args.out / hero
        hdir.mkdir(parents=True, exist_ok=True)
        write_folder_meta(hdir)
        generate_face(vroid_face, hero, spec, hdir / "Face.png")
        generate_body(vroid_body, hero, spec, hdir / "Body.png")
        generate_iris(vroid_iris, hero, spec, hdir / "Iris.png")
        generate_brow(vroid_brow, spec["brow"], hdir / "Brow.png")
        generate_hair_tex(spec, hdir / "Hair.png")
        generate_cloth_tex(spec["seed"], hdir / "Cloth.png", hdir / "ClothNormal.png")
        print(f"Generated 2K VRoid textures for {hero} -> {hdir}")


if __name__ == "__main__":
    main()
