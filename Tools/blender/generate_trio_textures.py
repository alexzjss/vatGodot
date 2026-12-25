"""Generate 2K Genshin Impact / Demon Slayer anime painted textures + AO + Normal Maps.

Produces per-hero 2048x2048 textures in Assets/_Project/Art/Textures/Characters/{Hero}/:
  - Face.png        (anime facial shading, blush, nose/lip shadow, AO, Mikhail scars)
  - Iris.png        (jewel-like multi-layered anime iris with radial fibers & crescent glow)
  - Hair.png        (layered hair strands, root AO, jagged anime specular halo ring)
  - Cloth.png       (anime cel-painted fabric with fold AO & subtle ink crease accents)
  - ClothNormal.png (crisp tangent-space normal map with fabric drape folds & weave relief)
  - Skin.png        (body skin shading, subtle anatomical AO, Mikhail chest/forearm scars)
"""
import argparse
from pathlib import Path
from uuid import NAMESPACE_URL, uuid5

import numpy as np
from PIL import Image


SIZE = 2048
_LIN = np.arange(SIZE, dtype=np.float32) / SIZE
U, V = np.meshgrid(_LIN, 1.0 - _LIN, sparse=True)

HEROES = {
    "Shinkai": {
        "skin_base": (242, 206, 180),
        "skin_shadow": (205, 146, 122),
        "skin_blush": (236, 152, 134),
        "iris_top": (84, 48, 12),
        "iris_mid": (212, 142, 32),
        "iris_glow": (255, 224, 118),
        "iris_ring": (22, 16, 26),
        "hair_tint": (214, 226, 250),
        "hair_halo": (245, 250, 255),
        "pupil_r": 0.25,
        "seed": 7,
    },
    "Thomas": {
        "skin_base": (245, 212, 188),
        "skin_shadow": (208, 154, 132),
        "skin_blush": (238, 160, 144),
        "iris_top": (108, 72, 18),
        "iris_mid": (228, 174, 46),
        "iris_glow": (255, 240, 148),
        "iris_ring": (28, 22, 32),
        "hair_tint": (236, 242, 252),
        "hair_halo": (255, 255, 255),
        "pupil_r": 0.24,
        "seed": 17,
    },
    "Mikhail": {
        "skin_base": (236, 194, 164),
        "skin_shadow": (190, 128, 104),
        "skin_blush": (218, 136, 118),
        "iris_top": (64, 24, 108),
        "iris_mid": (152, 74, 222),
        "iris_glow": (234, 176, 255),
        "iris_ring": (22, 12, 32),
        "hair_tint": (236, 228, 222),
        "hair_halo": (255, 248, 240),
        "pupil_r": 0.21,
        "seed": 31,
    },
}


def rgb(array):
    return np.clip(array, 0, 255).astype(np.uint8)


def smoothstep(edge0, edge1, x):
    t = np.clip((x - edge0) / (edge1 - edge0 + 1e-8), 0.0, 1.0)
    return t * t * (3.0 - 2.0 * t)


def gauss(u, v, sx, sy, u_grid=U, v_grid=V):
    return np.exp(-((u_grid - u) / sx) ** 2 - ((v_grid - v) / sy) ** 2)


def segment_dist(px, py, ax, ay, bx, by):
    vx, vy = bx - ax, by - ay
    wx, wy = px - ax, py - ay
    t = np.clip((wx * vx + wy * vy) / (vx * vx + vy * vy + 1e-8), 0.0, 1.0)
    dx = px - (ax + t * vx)
    dy = py - (ay + t * vy)
    return np.sqrt(dx * dx + dy * dy)


def paint_scar(color, u0, v0, u1, v1, width=0.0045, jagged=0.0025):
    """Paint a crisp anime battle scar with dark recessed core and pale raised edge."""
    # Add subtle organic jag along the scar line
    t_approx = np.clip(((U - u0) * (u1 - u0) + (V - v0) * (v1 - v0)) /
                       ((u1 - u0) ** 2 + (v1 - v0) ** 2 + 1e-8), 0.0, 1.0)
    du = -(v1 - v0)
    dv = (u1 - u0)
    length = np.sqrt(du * du + dv * dv) + 1e-8
    du, dv = du / length, dv / length
    offset = jagged * (np.sin(24.0 * t_approx) * 0.6 + np.sin(53.0 * t_approx) * 0.4)
    d = segment_dist(U + du * offset, V + dv * offset, u0, v0, u1, v1)
    # Taper tips smoothly
    taper = np.maximum(0.0, np.sin(np.pi * np.clip(t_approx, 0.0, 1.0))) ** 0.5
    eff_w = width * (0.35 + 0.65 * taper)
    core = np.exp(-(d / (eff_w + 1e-6)) ** 2)
    ridge = np.exp(-((d - eff_w * 1.45) / (eff_w * 0.85 + 1e-6)) ** 2) * taper
    # Warm rose-brown recessed scar + pale highlight rim
    scar_col = np.array([134.0, 68.0, 66.0], dtype=np.float32)
    rim_col = np.array([250.0, 222, 202.0], dtype=np.float32)
    color = color * (1.0 - 0.78 * core[..., None]) + scar_col * (0.78 * core[..., None])
    color = color * (1.0 - 0.30 * ridge[..., None]) + rim_col * (0.30 * ridge[..., None])
    return color


def build_face(hero, cfg, noise):
    """2K Genshin-style face map using cylindrical UV: u=0.50 is center front, v in [0,1] from z=1.49..1.77."""
    base = np.array(cfg["skin_base"], dtype=np.float32)
    shadow = np.array(cfg["skin_shadow"], dtype=np.float32)
    blush = np.array(cfg["skin_blush"], dtype=np.float32)

    color = np.broadcast_to(base, (SIZE, SIZE, 3)).copy()

    # Soft luminous center-face highlight (forehead, nose bridge, cheeks)
    center_glow = (
        0.55 * gauss(0.50, 0.56, 0.08, 0.09)
        + 0.45 * gauss(0.50, 0.34, 0.04, 0.07)
        + 0.35 * gauss(0.44, 0.34, 0.045, 0.045)
        + 0.35 * gauss(0.56, 0.34, 0.045, 0.045)
    )
    color += center_glow[..., None] * np.array([10.0, 9.0, 8.0], dtype=np.float32)

    # Warm anime cheek blush & subtle nose-bridge warmth
    cheek_blush = (
        0.42 * gauss(0.432, 0.365, 0.036, 0.022)
        + 0.42 * gauss(0.568, 0.365, 0.036, 0.022)
        + 0.16 * gauss(0.50, 0.355, 0.030, 0.016)
    )
    color = color * (1.0 - cheek_blush[..., None]) + blush * cheek_blush[..., None]

    # Ambient occlusion: under-chin / neck transition, upper hairline shadow, side-of-head & ear recess
    ao = (
        0.55 * smoothstep(0.16, 0.04, V)  # under chin shadow
        + 0.32 * smoothstep(0.62, 0.80, V)  # hairline cast shadow from bangs
        + 0.30 * gauss(0.438, 0.475, 0.036, 0.020)  # left eye socket top AO
        + 0.30 * gauss(0.562, 0.475, 0.036, 0.020)  # right eye socket top AO
        + 0.25 * gauss(0.26, 0.38, 0.06, 0.12)  # side-ear AO
        + 0.25 * gauss(0.74, 0.38, 0.06, 0.12)
        + 0.22 * smoothstep(0.18, 0.34, np.abs(U - 0.50))  # back/side of head
    )
    ao = np.clip(ao, 0.0, 0.82)
    color = color * (1.0 - ao[..., None]) + shadow * ao[..., None]

    # Clean Genshin-style anime nose cast shadow (subtle right-side triangle + tip underside)
    nose_side = gauss(0.508, 0.355, 0.0085, 0.024) * smoothstep(0.497, 0.504, U)
    nose_under = gauss(0.50, 0.318, 0.012, 0.0065)
    nose_ao = np.clip(0.55 * nose_side + 0.52 * nose_under, 0.0, 0.72)
    color = color * (1.0 - nose_ao[..., None]) + shadow * nose_ao[..., None]

    # Crisp Genshin-style painted anime mouth (delicate curved line + subtle center break + soft lower lip shadow)
    mouth_v = 0.214 + 0.0028 * ((U - 0.50) / 0.022) ** 2
    mouth_d = np.abs(V - mouth_v)
    mouth_span = smoothstep(0.024, 0.017, np.abs(U - 0.50))
    # Tiny anime highlight break near center for expressive hand-drawn feel
    mouth_break = 1.0 - 0.45 * np.exp(-((U - 0.502) / 0.0032) ** 2)
    mouth_line = np.exp(-(mouth_d / 0.0017) ** 2) * mouth_span * mouth_break
    lip_col = np.array([112.0, 62.0, 58.0], dtype=np.float32)
    color = color * (1.0 - 0.85 * mouth_line[..., None]) + lip_col * (0.85 * mouth_line[..., None])

    lip_shadow = 0.38 * gauss(0.50, 0.200, 0.016, 0.0065)
    lip_hi = 0.22 * gauss(0.50, 0.207, 0.012, 0.0035)
    color = color * (1.0 - lip_shadow[..., None]) + shadow * lip_shadow[..., None]
    color += lip_hi[..., None] * np.array([16.0, 12.0, 10.0], dtype=np.float32)

    # Subtle upper eyelid crease + delicate lower lash line painted cleanly on skin
    for sign in (-1.0, 1.0):
        eu = 0.50 + sign * 0.064
        crease_d = segment_dist(U, V, eu - sign * 0.024, 0.484, eu + sign * 0.024, 0.492)
        crease = np.exp(-(crease_d / 0.0016) ** 2) * 0.48
        color = color * (1.0 - crease[..., None]) + np.array([120.0, 70.0, 64.0]) * crease[..., None]
        # Delicate lower lash shadow (no thick black outline!)
        low_d = segment_dist(U, V, eu - sign * 0.018, 0.416, eu + sign * 0.020, 0.422)
        low_lash = np.exp(-(low_d / 0.0014) ** 2) * (0.55 if hero == "Mikhail" else 0.34)
        color = color * (1.0 - low_lash[..., None]) + np.array([72.0, 44.0, 46.0]) * low_lash[..., None]

    if hero == "Mikhail":
        # Intense dark under-eye shadow rings matching mikhail_sheet.png
        for sign in (-1.0, 1.0):
            eu = 0.50 + sign * 0.062
            ring = 0.42 * gauss(eu, 0.415, 0.032, 0.012)
            color = color * (1.0 - ring[..., None]) + np.array([138.0, 88.0, 92.0]) * ring[..., None]
        # Iconic diagonal scar across nose bridge to left cheek
        color = paint_scar(color, 0.455, 0.365, 0.555, 0.398, width=0.0055, jagged=0.0022)
        # Jagged cheek scars below both eyes
        color = paint_scar(color, 0.382, 0.395, 0.452, 0.352, width=0.0048, jagged=0.0024)
        color = paint_scar(color, 0.548, 0.355, 0.618, 0.396, width=0.0048, jagged=0.0024)
        # Forehead / temple scar above viewer's left eye
        color = paint_scar(color, 0.405, 0.560, 0.460, 0.505, width=0.0046, jagged=0.0020)
        color = paint_scar(color, 0.435, 0.558, 0.458, 0.530, width=0.0032, jagged=0.0015)

    # Very fine porcelain grain so skin never bands
    color += noise[..., None] * 0.45
    return rgb(color)


def build_iris(cfg):
    """2K jewel-like Genshin Impact anime iris with dark limbal ring, top cast shadow,
    luminous lower crescent, radial crystalline fibers, and crisp pupil."""
    x = 2.0 * U - 1.0
    y = 2.0 * V - 1.0
    r = np.sqrt(x * x + y * y)
    theta = np.arctan2(y, x)

    top = np.array(cfg["iris_top"], dtype=np.float32)
    mid = np.array(cfg["iris_mid"], dtype=np.float32)
    glow = np.array(cfg["iris_glow"], dtype=np.float32)
    ring = np.array(cfg["iris_ring"], dtype=np.float32)

    # Vertical gradient: dark top shadow -> rich midtone -> bright lower crescent
    t_vert = smoothstep(0.55, -0.55, y)
    color = np.broadcast_to(
        top * (1.0 - t_vert[..., None]) + mid * t_vert[..., None], (SIZE, SIZE, 3)
    ).copy()

    # Radial crystalline anime fibers
    fibers = (
        0.50 * np.cos(36.0 * theta + 2.5 * r)
        + 0.30 * np.sin(72.0 * theta - 4.0 * r)
        + 0.20 * np.cos(18.0 * theta)
    )
    fiber_band = np.exp(-((r - 0.56) / 0.24) ** 2)
    color += (fibers * fiber_band * 26.0)[..., None]

    # Luminous lower crescent glow (signature Genshin eye sparkle)
    crescent = (
        np.exp(-((r - 0.54) / 0.21) ** 2)
        * smoothstep(0.08, -0.52, y)
        * (0.78 + 0.22 * np.cos(24.0 * theta))
    )
    color = color * (1.0 - 0.85 * crescent[..., None]) + glow * (0.85 * crescent[..., None])

    # Crisp inner jewel halo ring around pupil
    halo = np.exp(-((r - (cfg["pupil_r"] + 0.08)) / 0.045) ** 2) * 0.45
    color = color * (1.0 - halo[..., None]) + glow * halo[..., None]

    # Upper eyelash cast shadow band
    lash_shadow = smoothstep(0.18, 0.62, y) * 0.58
    color = color * (1.0 - lash_shadow[..., None]) + ring * lash_shadow[..., None]

    # Outer dark limbal ring + inner dark pupil
    outer = smoothstep(0.74, 0.91, r)
    pupil = 1.0 - smoothstep(cfg["pupil_r"] - 0.03, cfg["pupil_r"] + 0.03, r)
    mask = np.clip(outer + pupil, 0.0, 1.0)
    color = color * (1.0 - mask[..., None]) + ring * mask[..., None]

    # Crisp painted dual anime catchlights (large upper-left + tiny lower-right dot)
    hi_main = 1.0 - smoothstep(0.11, 0.145, np.sqrt((x + 0.30) ** 2 + (y - 0.30) ** 2))
    hi_sub = 1.0 - smoothstep(0.045, 0.068, np.sqrt((x - 0.28) ** 2 + (y + 0.26) ** 2))
    hi = np.clip(hi_main * 0.95 + hi_sub * 0.85, 0.0, 1.0)
    color = color * (1.0 - hi[..., None]) + np.array([255.0, 255.0, 255.0]) * hi[..., None]

    return rgb(color)


def build_hair(cfg, noise):
    """2K Genshin-style hair blade texture: root AO, crisp strand ridges, jagged anime halo."""
    tint = np.array(cfg["hair_tint"], dtype=np.float32)
    halo_col = np.array(cfg["hair_halo"], dtype=np.float32)

    # Fine longitudinal strand lines following V (root=0 -> tip=1)
    wave = U + 0.012 * np.sin(2.0 * np.pi * V)
    strands = (
        0.46 * np.cos(18.0 * 2.0 * np.pi * wave)
        + 0.28 * np.cos(47.0 * 2.0 * np.pi * wave)
        + 0.16 * np.sin(93.0 * 2.0 * np.pi * wave)
        + 0.10 * np.cos(151.0 * 2.0 * np.pi * wave)
    )

    # Cross-blade bevel shading: center ridge (u=0.5) brighter, outer edges (u=0,1) darker AO
    edge_ao = 0.78 + 0.22 * np.sin(np.pi * U) ** 0.7
    # Root-to-tip gradient: deep rich roots for layered depth, brighter crisp tips
    root_grad = 0.68 + 0.32 * smoothstep(0.02, 0.38, V) + 0.08 * smoothstep(0.75, 0.98, V)

    # Jagged Genshin Impact anime halo highlight band around V=0.50
    zigzag = 0.065 * np.cos(14.0 * 2.0 * np.pi * U) + 0.032 * np.sin(29.0 * 2.0 * np.pi * U)
    halo = np.exp(-((V - (0.50 + zigzag)) / 0.065) ** 2) * (0.65 + 0.35 * np.clip(strands, -0.5, 1.0))
    halo = smoothstep(0.32, 0.62, halo)  # crisp cel-shaded specular band!

    # Dark ink micro-grooves between strands
    ink_lines = smoothstep(-0.72, -0.92, strands) * 0.22

    level = np.clip(root_grad * edge_ao * (0.92 + 0.11 * strands) - ink_lines + noise * 0.004, 0.42, 1.12)
    color = level[..., None] * tint
    color = color * (1.0 - 0.55 * halo[..., None]) + halo_col * (0.55 * halo[..., None])
    return rgb(color)


def build_cloth(noise, seed):
    """2K anime cel-painted fabric albedo (AO + ink fold accents) and strong normal map."""
    tau = 2.0 * np.pi
    phase = seed * 0.17

    # Subtle diagonal twill weave (clean at distance, crisp up close)
    diag = np.sin(tau * (92.0 * U + 92.0 * V))
    warp = np.sin(tau * 64.0 * U)
    weft = np.sin(tau * 76.0 * V)
    weave = 0.45 * diag + 0.30 * warp * weft + 0.25 * np.cos(tau * 64.0 * U)

    # Sculpted anime cloth drape folds (broad primary ridges + sharper diagonal tension creases)
    fold_primary = (
        0.55 * np.cos(tau * (3.0 * U + 0.22 * np.sin(tau * V) + phase))
        + 0.30 * np.cos(tau * (6.0 * U - 0.18 * np.cos(tau * V) + phase * 1.7))
        + 0.15 * np.sin(tau * (2.0 * V + 0.35 * np.sin(tau * 2.0 * U)))
    )
    # Sharp anime tension crease valleys (gives Demon Slayer / Genshin inked-fold feel)
    crease_wave = np.abs(np.sin(tau * (3.0 * U + 0.18 * np.sin(tau * V) + phase)))
    crease_valley = 1.0 - smoothstep(0.0, 0.18, crease_wave)

    # Hand-painted vertical gradient (brighter upper/shoulder lighting -> richer shadow near hem)
    vert_grad = 0.86 + 0.19 * smoothstep(0.05, 0.72, V)

    # Subtle cel-shaded albedo modulation + crisp Demon-Slayer / Genshin inked fold lines
    ink_fold = smoothstep(0.62, 0.92, crease_valley) * 44.0
    albedo_val = (
        (232.0 + 18.0 * fold_primary - 28.0 * crease_valley - ink_fold + 5.0 * weave + 1.1 * noise)
        * vert_grad
    )
    albedo = rgb(np.repeat(albedo_val[..., None], 3, axis=-1))

    # Strong tangent-space normal map (OpenGL +Y up) combining drape folds, crease bevels, and twill
    height = 0.72 * fold_primary - 0.48 * crease_valley + 0.16 * weave
    dx = (np.roll(height, -1, axis=1) - np.roll(height, 1, axis=1)) * -4.2
    dy = (np.roll(height, -1, axis=0) - np.roll(height, 1, axis=0)) * 4.2
    inv_len = 1.0 / np.sqrt(dx * dx + dy * dy + 1.0)
    normal = rgb(127.5 + 127.5 * np.stack((dx * inv_len, dy * inv_len, inv_len), axis=-1))
    return albedo, normal


def build_skin(hero, cfg, noise):
    """2K painted body skin map with subtle anatomical AO and Mikhail's torso battle scars."""
    base = np.array(cfg["skin_base"], dtype=np.float32)
    shadow = np.array(cfg["skin_shadow"], dtype=np.float32)
    color = np.broadcast_to(base, (SIZE, SIZE, 3)).copy()

    # Soft vertical tonal richness (slightly warmer at extremities, subtle AO in creases)
    # In torso cylindrical UV: u=0.75 is center front, v in [0, 0.70] from hips to collarbone
    center_x = np.abs(U - 0.75)
    sternum_ao = 0.30 * gauss(0.75, 0.46, 0.015, 0.09)
    pec_under = (
        0.34 * gauss(0.705, 0.415, 0.040, 0.014)
        + 0.34 * gauss(0.795, 0.415, 0.040, 0.014)
    )
    ab_ao = (
        0.24 * gauss(0.75, 0.31, 0.008, 0.085)
        + 0.22 * gauss(0.72, 0.355, 0.025, 0.008)
        + 0.22 * gauss(0.78, 0.355, 0.025, 0.008)
        + 0.22 * gauss(0.72, 0.295, 0.024, 0.008)
        + 0.22 * gauss(0.78, 0.295, 0.024, 0.008)
        + 0.18 * gauss(0.72, 0.240, 0.022, 0.008)
        + 0.18 * gauss(0.78, 0.240, 0.022, 0.008)
    )
    clavicle_ao = (
        0.28 * gauss(0.71, 0.565, 0.042, 0.010)
        + 0.28 * gauss(0.79, 0.565, 0.042, 0.010)
    )
    ao_weight = 0.90 if hero == "Mikhail" else 0.35
    ao = np.clip((sternum_ao + pec_under + ab_ao + clavicle_ao) * ao_weight, 0.0, 0.65)
    color = color * (1.0 - ao[..., None]) + shadow * ao[..., None]

    # Subtle side-of-torso shadow
    side_ao = 0.18 * smoothstep(0.08, 0.22, center_x)
    color = color * (1.0 - side_ao[..., None]) + shadow * side_ao[..., None]

    if hero == "Mikhail":
        # Criss-crossing battle scars across pectorals & abs matching mikhail_sheet.png
        color = paint_scar(color, 0.680, 0.515, 0.815, 0.435, width=0.0060, jagged=0.0025)
        color = paint_scar(color, 0.685, 0.430, 0.815, 0.505, width=0.0056, jagged=0.0025)
        color = paint_scar(color, 0.695, 0.385, 0.805, 0.330, width=0.0050, jagged=0.0022)
        color = paint_scar(color, 0.700, 0.285, 0.795, 0.335, width=0.0046, jagged=0.0020)
        color = paint_scar(color, 0.710, 0.245, 0.790, 0.215, width=0.0042, jagged=0.0018)

    color += noise[..., None] * 0.45
    return rgb(color)


def build_face_sdf():
    """Generate Genshin Impact / Honkai Star Rail style anime Face SDF Shadow Map (512x512).
    Matches head_uv: u=0.50 is nose bridge center, u=0.20..0.80 spans cheek-to-cheek,
    v=0.10 (chin) .. 0.85 (forehead). Values 0..1 encode light-angle shadow threshold (0-180 deg).
    """
    s = 512
    lin = np.linspace(0.0, 1.0, s, dtype=np.float32)
    u, v = np.meshgrid(lin, 1.0 - lin)
    # Signed horizontal offset from nose bridge (left side < 0, right side > 0)
    dx = (u - 0.50) / 0.30
    # Smooth Genshin anime shadow sweep across cheek -> nose bridge -> opposite cheek
    # Nose bridge casts a subtle triangular shadow; cheek curves smoothly; forehead stays bright
    nose_curve = 0.14 * np.exp(-((v - 0.42) / 0.14) ** 2) * np.exp(-(np.abs(dx - 0.10) / 0.22) ** 2)
    cheek_curve = 0.08 * np.exp(-((v - 0.32) / 0.18) ** 2) * np.clip(dx, -1.0, 1.0)
    brow_curve = 0.07 * np.exp(-((v - 0.58) / 0.10) ** 2)
    # Linear SDF threshold from 0.05 (far right) to 0.95 (far left)
    sdf = np.clip(0.50 - 0.42 * dx - nose_curve + cheek_curve + brow_curve, 0.02, 0.98)
    # Mirror-ready single-channel grayscale stored across RGB for clean Unity sampling
    val = np.clip(sdf * 255.0, 0.0, 255.0).astype(np.uint8)
    return np.repeat(val[..., None], 3, axis=-1)


def metadata(path, folder=False, normal=False, repeat=False, linear=False):
    if path.exists():
        return
    asset = str(path).split("/Characters", 1)[-1]
    guid = uuid5(NAMESPACE_URL, "vat-unity:character-textures:" + asset).hex
    if folder:
        data = "folderAsset: yes\nDefaultImporter:\n  externalObjects: {}\n"
    else:
        mode = 0 if repeat else 1
        srgb = int((not normal) and (not linear))
        data = (
            "TextureImporter:\n  internalIDToNameTable: []\n  externalObjects: {}\n"
            f"  serializedVersion: 12\n  mipmaps:\n    enableMipMap: 1\n    sRGBTexture: {srgb}\n"
            f"  textureSettings:\n    serializedVersion: 2\n    filterMode: 2\n    aniso: 4\n"
            f"    wrapU: {mode}\n    wrapV: {mode}\n    wrapW: {mode}\n"
            f"  maxTextureSize: 2048\n  textureType: {int(normal)}\n  textureShape: 1\n"
        )
    path.write_text(f"fileFormatVersion: 2\nguid: {guid}\n{data}", encoding="utf-8")


def generate(root):
    root.mkdir(exist_ok=True, parents=True)
    metadata(root.with_suffix(".meta"), folder=True)
    for hero, cfg in HEROES.items():
        directory = root / hero
        directory.mkdir(exist_ok=True)
        metadata(directory.with_suffix(".meta"), folder=True)
        noise = np.random.default_rng(cfg["seed"]).standard_normal((SIZE, SIZE), dtype=np.float32)
        cloth, normal = build_cloth(noise, cfg["seed"])
        maps = {
            "Face": build_face(hero, cfg, noise),
            "FaceSDF": build_face_sdf(),
            "Iris": build_iris(cfg),
            "Hair": build_hair(cfg, noise),
            "Cloth": cloth,
            "ClothNormal": normal,
            "Skin": build_skin(hero, cfg, noise),
        }
        for name, pixels in maps.items():
            image = directory / (name + ".png")
            Image.fromarray(pixels).save(image)
            metadata(
                image.with_suffix(".png.meta"),
                normal=name == "ClothNormal",
                repeat=name.startswith("Cloth"),
                linear=name == "FaceSDF",
            )
        print(f"{hero}: {len(maps)} mapas pintados de {SIZE}x{SIZE}")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument(
        "--output",
        type=Path,
        default=Path(__file__).resolve().parents[2] / "Assets/_Project/Art/Textures/Characters",
    )
    generate(parser.parse_args().output)
