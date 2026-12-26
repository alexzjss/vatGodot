"""Build VAT campaign FBXs from VRoid Project's VRoid Studio CC0 VRM 0.x bases.

Extract Base_Male.vrm and Base_Female.vrm from the archives linked at VRM_SOURCE.
blender -b --python-exit-code 1 --python Tools/blender/generate_campaign_chars.py -- \
    dominik --base-dir /path/to/bases --preview /path/to/dominik.png
Use 'all --base-dir /path/to/bases --preview-dir /path/to/renders' for the campaign.
"""

import argparse
import json
from math import cos, pi, sin, tau
from pathlib import Path
import shutil
import struct
import sys
import tempfile
from uuid import NAMESPACE_URL, uuid5
import zlib

import bmesh
import bpy
from mathutils import Quaternion, Vector
from mathutils.bvhtree import BVHTree
import numpy as np

sys.path.insert(0, str(Path(__file__).resolve().parent))
from campaign_profiles import PROFILES as CAST
from generate_trio_models import preview as render_preview


ROOT = Path(__file__).resolve().parents[2]
SIZE = 2048
CEL = "76e0890ce9f34fca805df93fd2385265"
LIT = "933532a4fcc9baf4fa0491de14d08ed7"
VRM_SOURCE = "https://opengameart.org/content/vroid-studio-cc0-models"


def guid(relative):
    return uuid5(NAMESPACE_URL, "vat-unity:campaign:" + relative).hex


def meta(path, settings, asset):
    path.with_name(path.name + ".meta").write_text(
        f"fileFormatVersion: 2\nguid: {guid(asset)}\n" + settings, encoding="utf-8")


def folder(path, asset):
    path.mkdir(parents=True, exist_ok=True)
    meta(path, "folderAsset: yes\nDefaultImporter:\n  externalObjects: {}\n", asset)


def import_base(path):
    with path.open("rb") as vrm_file:
        magic, version, _, size, chunk = struct.unpack("<4sIII4s", vrm_file.read(20))
        if (magic, version, chunk) != (b"glTF", 2, b"JSON"):
            raise ValueError(f"Não é um VRM binário/glTF 2.0: {path}")
        data = json.loads(vrm_file.read(size))
    vrm = data["extensions"]["VRM"]
    if vrm["meta"]["licenseName"] != "CC0":
        raise ValueError(f"O VRM não declara CC0: {path}")
    humanoid = {bone["bone"]: data["nodes"][bone["node"]]["name"]
                for bone in vrm["humanoid"]["humanBones"]}
    if len(humanoid) != 54 or len(set(humanoid.values())) != 54:
        raise ValueError("A base precisa ter os 54 mapeamentos Humanoid distintos do VRoid")
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.context.scene.unit_settings.system = "METRIC"
    with tempfile.TemporaryDirectory() as work:
        source = Path(work) / "Base.glb"
        shutil.copyfile(path, source)
        bpy.ops.import_scene.gltf(filepath=str(source))
    rig, = (obj for obj in bpy.context.scene.objects if obj.type == "ARMATURE")
    if not set(humanoid.values()).issubset(rig.data.bones.keys()):
        raise ValueError("O importador glTF não preservou todos os ossos Humanoid")
    return rig, humanoid, vrm["blendShapeMaster"]["blendShapeGroups"]


def image_pixels(image, size=SIZE):
    copied = image.copy()
    if tuple(copied.size) != (size, size):
        copied.scale(size, size)
    pixels = np.empty(size * size * 4, np.float32)
    copied.pixels.foreach_get(pixels)
    bpy.data.images.remove(copied)
    return pixels.reshape(size, size, 4)[::-1]


def write_png(path, data):
    pixels = np.clip(data * 255 + .5, 0, 255).astype(np.uint8)
    h, w, channels = pixels.shape

    def chunk(id_, payload):
        return (struct.pack(">I", len(payload)) + id_ + payload +
                struct.pack(">I", zlib.crc32(id_ + payload)))

    filtered = np.empty((h, w * channels + 1), np.uint8)
    filtered[:, 0] = 1
    filtered[:, 1:channels + 1] = pixels[:, 0]
    filtered[:, channels + 1:] = (pixels[:, 1:] - pixels[:, :-1]).reshape(h, -1)
    path.write_bytes(b"\x89PNG\r\n\x1a\n" +
                     chunk(b"IHDR", struct.pack(">IIBBBBB", w, h, 8, 6 if channels == 4 else 2, 0, 0, 0)) +
                     chunk(b"IDAT", zlib.compress(filtered.tobytes(), 7)) + chunk(b"IEND", b""))


class Palette:
    def __init__(self, output, name):
        self.root = output / name
        self.prefix = "Campaign/" + name
        self.materials = {}
        self.remaps = {}
        folder(output, "Campaign")
        folder(self.root, self.prefix)

    def material(self, slot, pixels, alpha=False):
        path = self.root / (slot + ".png")
        if isinstance(pixels, bpy.types.Image):
            path.write_bytes(pixels.packed_file.data)
        else:
            write_png(path, pixels)
        tex_asset = f"{self.prefix}/{path.name}"
        meta(path, "TextureImporter:\n  internalIDToNameTable: []\n  externalObjects: {}\n"
             "  serializedVersion: 12\n  mipmaps:\n    enableMipMap: 1\n    sRGBTexture: 1\n"
             "  textureSettings:\n    serializedVersion: 2\n    filterMode: 2\n    aniso: 4\n"
             "    wrapU: 1\n    wrapV: 1\n    wrapW: 1\n  maxTextureSize: 2048\n"
             f"  alphaIsTransparency: {int(alpha)}\n  textureType: 0\n  textureShape: 1\n", tex_asset)
        name = "VAT_" + slot
        mat = bpy.data.materials.new(name)
        mat.use_nodes = True
        mat.blend_method = "CLIP" if alpha else "OPAQUE"
        mat.alpha_threshold = .40
        nodes, links = mat.node_tree.nodes, mat.node_tree.links
        texture = nodes.new("ShaderNodeTexImage")
        texture.image = bpy.data.images.load(str(path), check_existing=True)
        bsdf = nodes.get("Principled BSDF")
        bsdf.inputs["Roughness"].default_value = .85
        links.new(texture.outputs["Color"], bsdf.inputs["Base Color"])
        if alpha:
            links.new(texture.outputs["Alpha"], bsdf.inputs["Alpha"])
        mat_path = self.root / (slot + ".mat")
        mat_asset = f"{self.prefix}/{mat_path.name}"
        mat_path.write_text(
            "%YAML 1.1\n%TAG !u! tag:unity3d.com,2011:\n--- !u!21 &2100000\nMaterial:\n"
            f"  serializedVersion: 8\n  m_Name: {name}\n"
            f"  m_Shader: {{fileID: 4800000, guid: {LIT if alpha else CEL}, type: 3}}\n"
            f"  m_ValidKeywords: {'[_ALPHATEST_ON]' if alpha else '[]'}\n  m_InvalidKeywords: []\n"
            f"  m_CustomRenderQueue: {2450 if alpha else -1}\n"
            f"  stringTagMap: {'{RenderType: TransparentCutout}' if alpha else '{}'}\n"
            "  disabledShaderPasses: []\n  m_SavedProperties:\n    serializedVersion: 3\n"
            "    m_TexEnvs:\n    - _BaseMap:\n"
            f"        m_Texture: {{fileID: 2800000, guid: {guid(tex_asset)}, type: 3}}\n"
            "        m_Scale: {x: 1, y: 1}\n        m_Offset: {x: 0, y: 0}\n"
            "    m_Ints: []\n    m_Floats:\n" +
            ("    - _AlphaClip: 1\n    - _Cutoff: 0.4\n    - _Smoothness: 0.12\n"
             if alpha else "    - _BandSoftness: 0.018\n    - _RimStrength: 0.16\n") +
            "    m_Colors:\n    - _BaseColor: {r: 1, g: 1, b: 1, a: 1}\n", encoding="utf-8")
        meta(mat_path, "NativeFormatImporter:\n  externalObjects: {}\n  mainObjectFileID: 2100000\n", mat_asset)
        self.remaps[name] = guid(mat_asset)
        self.materials[slot] = mat
        return mat


def source_image(mat):
    return next(node.image for node in mat.node_tree.nodes if node.type == "TEX_IMAGE" and node.image)


def face_paint(image, tint=(.985, .942, .916)):
    source = image_pixels(image)
    x, y = np.meshgrid(np.linspace(0, 1, SIZE, dtype=np.float32),
                       np.linspace(0, 1, SIZE, dtype=np.float32), sparse=True)
    light = np.exp(-((x - .50) / .35)**4 - ((y - .43) / .32)**4)
    cool = np.clip((y - .66 + .04 * np.cos(tau * x)) / .065, 0, 1)
    pixels = source[..., :3] * np.array(tint)
    pixels += light[..., None] * np.array([.025, .017, .011])
    pixels -= cool[..., None] * np.array([.017, .030, .033])
    return pixels


def facial_detail(slot, image, brow=(.145, .101, .091), iris=(.73, .81, .85)):
    if slot in {"FaceBrow", "FaceEyelash", "FaceEyeline"}:
        pixels = image_pixels(image, image.size[0])
        luminance = pixels[..., :3].mean(axis=-1)
        pixels[..., :3] = np.array(brow) + .09 * luminance[..., None]
        return pixels
    if slot == "EyeIris":
        pixels = image_pixels(image, image.size[0])
        light = pixels[..., :3].max(axis=-1)
        pixels[..., :3] = (.76 * light[..., None]) * np.array(iris)
        return pixels
    return image


def textile(tint, style, source=None):
    x, y = np.meshgrid(np.linspace(0, 1, SIZE, dtype=np.float32),
                       np.linspace(0, 1, SIZE, dtype=np.float32), sparse=True)
    warp = np.cos(tau * x * 257)
    weave = warp * np.sin(tau * y * 293)
    fold = np.clip((np.cos(tau * (3 * x + .11 * np.sin(tau * y))) - .48) * 1.7, 0, 1)
    level = .90 + .025 * weave + .10 * fold
    if style == "hair":
        level = .68 + .30 * np.exp(-((y - .40 - .04 * np.cos(tau * x)) / .12)**4)
        level = level + .08 * np.cos(tau * (10 * x + .08 * np.sin(tau * y)))
    if style == "plaid":
        vertical = np.abs(np.cos(tau * 4 * x))
        horizontal = np.abs(np.cos(tau * 5 * y))
        level = .49 + .19 * (vertical > .58) + .19 * (horizontal > .65) + .025 * weave
        level += .12 * ((vertical > .97) | (horizontal > .97))
    if source is not None:
        original = image_pixels(source)
        level *= .66 + .36 * original[..., :3].mean(axis=-1)
    return level[..., None] * np.array(tint)


def take(body, name, slot, material, visible=lambda _: True):
    piece = body.copy()
    piece.data = body.data.copy()
    piece.name = name
    piece.data.name = name
    bpy.context.collection.objects.link(piece)
    mesh = bmesh.new()
    mesh.from_mesh(piece.data)
    bmesh.ops.delete(mesh, geom=[p for p in mesh.faces if p.material_index != slot or not visible(p)], context="FACES")
    bmesh.ops.delete(mesh, geom=[v for v in mesh.verts if not v.link_faces], context="VERTS")
    for p in mesh.faces:
        p.material_index = 0
    mesh.to_mesh(piece.data)
    mesh.free()
    piece.data.materials.clear()
    piece.data.materials.append(material)
    return piece


def surface(rig, name, verts, faces, material, weights, uv):
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(verts, [], faces)
    normals = bmesh.new()
    normals.from_mesh(mesh)
    bmesh.ops.recalc_face_normals(normals, faces=list(normals.faces))
    normals.to_mesh(mesh)
    normals.free()
    layer = mesh.uv_layers.new(name="UVMap")
    for p in mesh.polygons:
        p.use_smooth = True
        for loop in p.loop_indices:
            vi = mesh.loops[loop].vertex_index
            u, v = uv[vi]
            if u == 0 and any(uv[j][0] > .9 for j in p.vertices):
                u = 1
            layer.data[loop].uv = (u, v)
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    mesh.materials.append(material)
    obj.parent = rig
    groups = {}
    for i, influences in enumerate(weights):
        for bone, weight in influences.items():
            if weight > 0:
                if bone not in groups:
                    groups[bone] = obj.vertex_groups.new(name=bone)
                groups[bone].add([i], weight, "REPLACE")
    obj.modifiers.new("VRoid Skin", "ARMATURE").object = rig
    return obj


def rings(rig, name, rows, material, samples=32, closed=True):
    width = samples if closed else samples + 1
    verts, uv, weights, faces = [], [], [], []
    for row, (sweep, influence) in enumerate(rows):
        for j in range(width):
            u = j / samples
            verts.append(sweep(u))
            uv.append((u, row / (len(rows) - 1)))
            weights.append(influence)
    for i in range(len(rows) - 1):
        for j in range(samples):
            a, b = i * width + j, i * width + (j + 1) % width
            faces.append((a, b, b + width, a + width))
    if closed:
        faces.extend([tuple(reversed(range(width))), tuple(range(len(verts) - width, len(verts)))])
    return surface(rig, name, verts, faces, material, weights, uv)


def oval(z, x, y, rx, front, back, gap=0, tilt=0):
    def point(u):
        a = gap + (tau - 2 * gap) * u
        cx, cy = sin(a), cos(a)
        return (x + rx * cx, y + (front if cy > 0 else back) * cy, z + tilt * cx)
    return point


def tubular(center, tangent, ru, rv):
    axis = tangent.normalized()
    x = axis.cross(Vector((0, 1, 0))).normalized()
    if x.length < .1:
        x = Vector((1, 0, 0))
    y = axis.cross(x)
    return lambda u: center + x * (ru * cos(tau * u)) + y * (rv * sin(tau * u))


def hair_lock(rig, name, root, bend, tip, width, material, head):
    a, b, c = map(Vector, (root, bend, tip))
    rows = []
    for i in range(11):
        t = i / 10
        center = (1 - t)**2 * a + 2 * (1 - t) * t * b + t**2 * c
        tangent = (1 - t) * (b - a) + t * (c - b)
        taper = max(.022, (1 - t)**.65 * (.72 + .65 * sin(pi * t)))
        rows.append((tubular(center, tangent, width * taper, width * taper * .54), {head: 1}))
    return rings(rig, name, rows, material, samples=12)


def paint_face(face, name, expressions, pal, tint=None, brow=None, iris=None, stern=.38):
    face.name = name + "_Face"
    angry = next(group for group in expressions if group["presetName"] == "angry")["binds"][0]["index"]
    keys = face.data.shape_keys.key_blocks
    split = min(v.co.z for v in keys[0].data) + .29 * (
        max(v.co.z for v in keys[0].data) - min(v.co.z for v in keys[0].data))
    offsets = [(p.co - q.co) * (stern if q.co.z > split else .018)
               for p, q in zip(keys[angry + 1].data, keys[0].data)]
    for key in keys:
        for v, offset in zip(key.data, offsets):
            v.co += offset
    for i, material in enumerate(list(face.data.materials)):
        image = source_image(material)
        slot = "Face" if material.name.endswith("_SKIN") else material.name.split("_")[3]
        if slot == "Face":
            pixels = face_paint(image, tint) if tint else face_paint(image)
        else:
            colors = {k: v for k, v in {"brow": brow, "iris": iris}.items() if v is not None}
            pixels = facial_detail(slot, image, **colors)
        face.data.materials[i] = pal.material(slot, pixels,
                                             alpha=material.blend_method != "OPAQUE")


def make_dominik(rig, bones, expressions, pal):
    face, body = bpy.data.objects["Face"], bpy.data.objects["Body"]
    paint_face(face, "Dominik", expressions, pal)

    def original(part, label, tint, visible=lambda _: True):
        i, material = next((i, m) for i, m in enumerate(body.data.materials) if part in m.name)
        return take(body, "Dominik_" + label, i,
                    pal.material(label, textile(tint, "cloth", source_image(material))), visible)

    skin, = [i for i, m in enumerate(body.data.materials) if m.name.endswith("_SKIN")]
    take(body, "Dominik_Skin", skin, pal.material("Skin", source_image(body.data.materials[skin])),
         lambda p: all(abs(v.co.x) > .598 or v.co.z > 1.444 for v in p.verts))
    shirt_idx, = [i for i, m in enumerate(body.data.materials) if "_Tops_" in m.name]
    shirt = pal.material("Shirt", textile((.88, .87, .82), "cloth"))
    take(body, "Dominik_ShirtCollar", shirt_idx, shirt,
         lambda p: all(abs(v.co.x) < .084 and v.co.z > 1.441 for v in p.verts))
    original("_Bottoms_", "Slacks", (.195, .205, .222))
    original("_Shoes_", "Shoes", (.18, .16, .16))
    bpy.data.objects.remove(body, do_unlink=True)

    def weight(**parts):
        return {bones[bone]: value for bone, value in parts.items()}

    coat = pal.material("Jacket", textile((.205, .219, .243), "cloth"))
    lapel = pal.material("Lapel", textile((.245, .257, .279), "cloth"))
    beret = pal.material("Beret", textile((.115, .116, .131), "cloth"))
    band = pal.material("HatBand", textile((.088, .089, .098), "cloth"))
    hair = pal.material("Hair", textile((.190, .160, .142), "hair"))
    tie = pal.material("Tie", textile((.30, .16, .205), "cloth"))
    torso = [
        (1.025, .151, .125, .112, .062, weight(hips=1)),
        (1.095, .156, .121, .114, .018, weight(hips=.76, spine=.24)),
        (1.176, .153, .122, .118, .020, weight(spine=.78, chest=.22)),
        (1.257, .170, .136, .111, .063, weight(spine=.25, chest=.75)),
        (1.345, .188, .139, .109, .35, weight(chest=.70, upperChest=.30)),
        (1.413, .185, .124, .093, .51, weight(chest=.18, upperChest=.82)),
        (1.462, .104, .066, .067, .64, weight(upperChest=1)),
        (1.482, .063, .059, .062, .71, weight(upperChest=1)),
    ]
    rings(rig, "Dominik_Jacket", [(oval(z, 0, .001, x, f, b, g), skin)
                                  for z, x, f, b, g, skin in torso], coat, closed=False)

    def front_panel(z, width, depth, crown):
        return lambda u: ((2 * u - 1) * width, depth - crown * (2 * u - 1)**2, z)

    rings(rig, "Dominik_ShirtFront", [(front_panel(z, w, d, c), sk) for z, w, d, c, sk in [
        (1.017, .075, .108, .025, weight(hips=1)),
        (1.176, .073, .111, .025, weight(spine=.78, chest=.22)),
        (1.257, .096, .124, .032, weight(spine=.25, chest=.75)),
        (1.345, .095, .130, .034, weight(chest=.70, upperChest=.30)),
        (1.413, .084, .119, .034, weight(chest=.18, upperChest=.82)),
        (1.465, .059, .077, .023, weight(upperChest=1)),
    ]], shirt, samples=12, closed=False)

    for name, rows in (
        ("TieBlade", [(1.285, 0, .139, weight(spine=.24, chest=.76)),
                       (1.310, .023, .141, weight(chest=.90, upperChest=.10)),
                       (1.350, .018, .143, weight(chest=.70, upperChest=.30)),
                       (1.396, .014, .140, weight(chest=.25, upperChest=.75)),
                       (1.434, .010, .110, weight(upperChest=1))]),
        ("TieKnot", [(1.426, .008, .124, weight(upperChest=1)),
                       (1.440, .016, .113, weight(upperChest=1)),
                       (1.452, .017, .102, weight(upperChest=1)),
                       (1.461, .011, .095, weight(upperChest=1))]),
    ):
        rings(rig, "Dominik_" + name, [(front_panel(z, max(.0003, w), d, .005), sk)
                                       for z, w, d, sk in rows], tie, samples=10, closed=False)

    for index, (z, y, sk) in enumerate(((1.244, .139, weight(spine=.25, chest=.75)),
                                        (1.166, .128, weight(spine=.78, chest=.22)))):
        rings(rig, f"Dominik_JacketButton_{index + 1}",
              [(tubular(Vector((.010, y + t, z)), Vector((0, 1, 0)), .008, .008), sk)
               for t in (0, .004)], band, samples=16)

    for side, sign in (("left", -1), ("right", 1)):
        upper, elbow, wrist = (rig.data.bones[bones[side + part]].head_local.copy()
                               for part in ("UpperArm", "LowerArm", "Hand"))
        up, low, hand = (bones[side + part] for part in ("UpperArm", "LowerArm", "Hand"))
        direction = (wrist - upper).normalized()
        sleeve = [(upper - direction * .021, .059, .063, {up: .48, bones["upperChest"]: .52}),
                  (upper + direction * .026, .065, .064, {up: .84, bones["upperChest"]: .16}),
                  (upper + direction * .061, .063, .062, {up: 1}),
                  (upper.lerp(elbow, .72), .048, .052, {up: 1}),
                  (elbow, .044, .047, {up: .50, low: .50}),
                  (elbow.lerp(wrist, .44), .040, .042, {low: 1}),
                  (wrist - direction * .015, .0305, .0345, {low: 1})]
        rings(rig, f"Dominik_{side}_Sleeve", [(tubular(a, direction, r, s), sk) for a, r, s, sk in sleeve], coat)
        rings(rig, f"Dominik_{side}_Cuff", [(tubular(wrist + direction * t, direction, .028, .032),
                                              {low: .85, hand: .15}) for t in (-.022, .002)],
              pal.materials["Shirt"])
        points = [(sign * .042, .055, 1.483), (sign * .103, .109, 1.415), (sign * .073, .132, 1.391),
                  (sign * .097, .138, 1.383), (sign * .033, .145, 1.278), (sign * .050, .117, 1.395)]
        surface(rig, f"Dominik_{side}_Lapel", points, [(0, 1, 2, 5), (2, 3, 4, 5)], lapel,
                [weight(upperChest=1)] * 4 + [weight(chest=.65, spine=.35), weight(upperChest=.75, chest=.25)],
                [(.43, .92), (.83, .72), (.62, .63), (.76, .60), (.21, .08), (.48, .64)])

    head = bones["head"]
    rings(rig, "Dominik_BeretBand", [(oval(z, -.004, .032, rx, f, b, tilt=.012), {head: 1})
                                     for z, rx, f, b in [(1.663, .109, .088, .085), (1.687, .113, .096, .091)]],
          band, samples=48)
    rings(rig, "Dominik_WoolBeret", [(oval(z, x, y, rx, ry, ry, tilt=tilt), {head: 1})
                                     for z, x, y, rx, ry, tilt in [
                                         (1.671, -.005, .022, .106, .093, .015),
                                         (1.682, -.009, .019, .128, .102, .020),
                                         (1.698, -.014, .017, .138, .108, .023),
                                         (1.713, -.018, .014, .139, .113, .023),
                                         (1.728, -.022, .011, .132, .111, .022),
                                         (1.740, -.023, .012, .116, .097, .019),
                                         (1.749, -.024, .012, .095, .083, .016),
                                         (1.757, -.034, .007, .046, .044, .009),
                                         (1.755, -.043, .004, .003, .003, 0),
                                     ]], beret, samples=56)
    for k in range(19):
        a = tau * k / 19
        front = cos(a) > .23
        x, y = sin(a), cos(a)
        root = (.093 * x, .026 + .076 * y, 1.695 + x * .010)
        bend = (.112 * x + .012, .018 + .091 * y, 1.674 if front else 1.643)
        tip = ((.091 if front else .087) * x + .014, .024 + .079 * y,
               (1.650 + .015 * (1 - abs(x))) if front else 1.549 + .060 * abs(x))
        hair_lock(rig, f"Dominik_Lock_{k + 1:02}", root, bend, tip, .0175, hair, head)
    for side in (-1, 1):
        for i in range(3):
            y = .035 + .016 * i
            hair_lock(rig, f"Dominik_Temple_{side}_{i + 1}", (.094 * side, y, 1.685),
                      ((.119 - i * .004) * side, y + .014, 1.665),
                      ((.108 - i * .006) * side, y + .012, 1.627 + i * .007), .013, hair, head)


def rgb(hex_color):
    return tuple(c / 255 for c in bytes.fromhex(hex_color))


class CampaignFigure:
    def __init__(self, rig, bones, palette, profile):
        self.rig, self.bones, self.palette, self.profile = rig, bones, palette, profile
        self.head = bones["head"]
        self.scale = self.bone("head").z / 1.5454
        self.s = self.scale
        self.width = profile.width * min(1, abs(self.bone("leftUpperArm").x) / (.147 * self.s))

    def bone(self, key):
        return self.rig.data.bones[self.bones[key]].head_local.copy()

    def name(self, label):
        return self.profile.name + "_" + label

    def mat(self, label, hex_color, style="cloth", source=None):
        return self.palette.material(label, textile(rgb(hex_color), style, source))

    def weight(self, **bones):
        return {self.bones[k]: v for k, v in bones.items()}

    def shell(self, name, specs, mat, closed=False, samples=48):
        rows = [(oval(z * self.s, x * self.s, y * self.s, rx * self.s, f * self.s, b * self.s,
                      gap, tilt * self.s), weights) for z, x, y, rx, f, b, gap, tilt, weights in specs]
        return rings(self.rig, self.name(name), rows, mat, closed=closed, samples=samples)

    def panel(self, name, rows, mat, cols=10, pleat=0):
        def sweep(row):
            x, z, y, width, curve, _ = row
            return lambda u: Vector((x + width * (2 * u - 1), y - curve * (2 * u - 1)**2 +
                                     pleat * cos(u * tau * 3), z)) * self.s
        return rings(self.rig, self.name(name), [(sweep(row), row[-1]) for row in rows],
                     mat, closed=False, samples=cols)

    def plate(self, name, points, mat, weight, faces=None):
        faces = faces or [tuple(range(len(points)))]
        return surface(self.rig, self.name(name), [Vector(p) * self.s for p in points], faces, mat,
                       [weight] * len(points), [(p[0] + .5, p[2] % 1) for p in points])

    def strand(self, name, a, b, c, width, mat):
        return hair_lock(self.rig, self.name(name), *(Vector(p) * self.s for p in (a, b, c)),
                         width * self.s, mat, self.head)

    def band(self, name, z, height, width, front, back, mat, weight, gap=0):
        return self.shell(name, [(z + h, 0, .006, width, front, back, gap, 0, weight)
                                 for h in (0, height)], mat, closed=not gap, samples=40)

    def drape(self, name, rows, mat, pleats=5):
        def sweep(row):
            z, rx, ry, start, end, flare, _ = row
            return lambda u: Vector(((rx + flare * cos(tau * u * pleats)) * sin(start + (end - start) * u),
                                     (ry + flare * cos(tau * u * pleats)) * cos(start + (end - start) * u),
                                     z + flare * .55 * cos(tau * u * pleats))) * self.s
        return rings(self.rig, self.name(name), [(sweep(r), r[-1]) for r in rows], mat,
                     closed=False, samples=44)

    def sleeves(self, top, cuff):
        for side in ("left", "right"):
            a, b, c = (self.bone(side + n) for n in ("UpperArm", "LowerArm", "Hand"))
            up, low, hand = (self.bones[side + n] for n in ("UpperArm", "LowerArm", "Hand"))
            direction = (c - a).normalized()
            t_elbow = (b - a).length / (c - a).length
            end = self.profile.sleeves
            wide = self.profile.outfit == "court"
            for layer, limits, material in (("Sleeve", (-.047, end), top), ("Cuff", (end - .045, end + .012), cuff)):
                lower, upper = limits
                samples = sorted({lower, upper} | {t for t in (.015, .10, .31, t_elbow, .68, .86) if lower < t < upper})
                rows = []
                for t in samples:
                    center = a.lerp(b, max(-.10, t / t_elbow)) if t < t_elbow else b.lerp(c, (t - t_elbow) / (1 - t_elbow))
                    radius = (.064 - .029 * max(0, t)) * self.s * (1 + (self.profile.width - 1) * .75)
                    radius *= (.89 if t < 0 else 1) + (.76 * t**3 if wide else 0)
                    radius += .0025 * (layer == "Cuff")
                    if t < .10:
                        amount = .45 + .55 * max(0, t / .10)
                        weight = {up: amount, self.bones["upperChest"]: 1 - amount}
                    elif t > .92:
                        weight = {low: .95, hand: .05}
                    else:
                        w = min(1, max(0, .5 + (t - t_elbow) / .16))
                        weight = {up: 1 - w, low: w}
                    rows.append((tubular(center, direction, radius, radius * (1.15 if wide else 1.04)), weight))
                rings(self.rig, self.name(side + "_" + layer), rows, material, samples=24)

    def trousers(self, material):
        for side in ("left", "right"):
            hip, knee, ankle = (self.bone(side + n) for n in ("UpperLeg", "LowerLeg", "Foot"))
            thigh, shin, foot = (self.bones[side + n] for n in ("UpperLeg", "LowerLeg", "Foot"))
            direction = (ankle - hip).normalized()
            rows = [(hip + Vector((0, 0, .076 * self.s)), .087, .107, self.weight(hips=1)),
                    (hip + Vector((0, 0, -.018 * self.s)), .086, .099, {thigh: .79, self.bones["hips"]: .21}),
                    (hip.lerp(knee, .51), .064, .074, {thigh: 1}),
                    (knee, .057, .064, {thigh: .52, shin: .48}),
                    (knee.lerp(ankle, .47), .047, .055, {shin: 1}),
                    (ankle - Vector((0, 0, .038 * self.s)), .039, .046, {shin: .92, foot: .08})]
            rings(self.rig, self.name(side + "_Trousers"),
                  [(tubular(p, direction, r * self.s, f * self.s), w) for p, r, f, w in rows], material)

    def hair(self, base):
        cut = self.profile.hair_cut
        if cut == "none":
            return
        weights = {self.head: 1}
        scale = self.s
        if cut not in {"bald", "temples"}:
            fuller_crown = self.profile.base == "Female"

            def cap(u, rx, ry, z, hairline):
                a = u * tau
                if fuller_crown:
                    lift = min(1, max(0, (z - 1.620) / .11))
                    rx *= 1.10
                    ry *= 1.08
                    z += .030 * lift
                return Vector((rx * sin(a), .020 + ry * cos(a), z + hairline * cos(a))) * scale
            rings(self.rig, self.name("HairCap"),
                  [(lambda u, r=r: cap(u, *r), weights) for r in [(.099, .102, 1.620, .053),
                   (.114, .120, 1.652, .037), (.111, .114, 1.702, .023),
                   (.090, .093, 1.744, .010), (.002, .002, 1.788, 0)]], base)
        for i in range(27):
            angle = tau * i / 27
            x, y = sin(angle), cos(angle)
            front = y > .49
            variation = sin(i * 3.17) * .023
            if cut in {"bald", "temples"} and y > .30:
                continue
            if cut == "temples" and y < -.57:
                continue
            root = (.075 * x, .02 + .082 * y, 1.696 + .04 * y)
            bend = (.112 * x, .02 + .106 * y, 1.670 + .048 * y)
            tip = (.096 * x, .02 + .110 * y, 1.585 + .065 * y + variation)
            width = .025
            if cut in {"long", "shoulder", "ice", "nape", "bald"} and not front:
                lower = {"long": .995, "shoulder": 1.357, "ice": 1.367, "nape": 1.485, "bald": 1.272}[cut]
                root = (.089 * x, .017 + .090 * y, 1.676 if cut == "bald" else 1.711)
                bend = (.123 * x, .018 + .121 * y, 1.54)
                tip = ((.109 + (1.50 - lower) * .18) * x, .011 + (.116 + (1.50 - lower) * .18) * y, lower + variation)
                width = .030 if cut != "bald" else .023
            elif cut == "swept":
                bend = (.099 * x + .024, .014 + .123 * y, 1.738)
                tip = (.089 * x + .030, -.022 + .072 * y, 1.655 + variation * .60)
            elif cut in {"spikes", "wild", "choppy"}:
                lift = {"spikes": .103, "wild": .062, "choppy": .047}[cut]
                root = (.075 * x, .020 + .081 * y, 1.700 + .022 * y)
                bend = (.120 * x, .019 + .111 * y, 1.708 + .032 * y)
                tip = ((.118 + lift * .38) * x + .020, .015 + (.116 + lift * .27) * y,
                       1.724 + lift * (.45 + .55 * (i % 4) / 3) + variation if not front else 1.615 + variation)
                width = .026 if cut != "spikes" else .033
            elif front and cut in {"fringe", "waves", "long", "shoulder", "ice", "nape"}:
                end = {"fringe": 1.595, "waves": 1.600, "long": 1.635, "shoulder": 1.587,
                       "ice": 1.631, "nape": 1.668}[cut]
                sweep = .027 if cut in {"waves", "ice"} else 0
                bend = (.100 * x + sweep, .125, 1.690)
                tip = (.087 * x + sweep * .85, .133, end + (.006 if cut == "long" else variation))
            self.strand(f"Lock_{i + 1:02}", root, bend, tip, width, base)
        if cut in {"wild", "choppy", "spikes", "swept", "waves"}:
            for i in range(7):
                x = (i - 3) * .019
                height = {"spikes": .102, "wild": .061, "choppy": .042, "swept": .018, "waves": .033}[cut]
                self.strand(f"Crown_{i + 1}", (x, .012, 1.718), (x + .023, .039, 1.755 + height * .48),
                            (x + .046, -.060 + .01 * (i % 3), 1.752 + height + .018 * sin(i * 2)), .024, base)

    def hat(self, material, band, western):
        w = self.weight(head=1)
        radius = .172 if western else .126
        self.shell("HatBrim", [(z, 0, .024, r, r * .87, r * .87, 0, -.024 if western else -.018, w)
                               for z, r in [(1.648, .100), (1.655, radius), (1.667, radius), (1.674, .105)]], material, closed=True)
        self.shell("HatCrown", [(z, 0, .022, r, r * .82, r * .85, 0, -.019, w)
                                for z, r in [(1.664, .105), (1.718, .100), (1.761, .089), (1.779, .064)]], material, closed=True)
        self.shell("HatRibbon", [(z, 0, .022, .107, .090, .094, 0, -.019, w)
                                 for z in (1.678, 1.699)], band, closed=True)


def adorn_face(figure, face, hair, accent):
    outfit = figure.profile.outfit
    if outfit in {"henley", "apron", "flannel"}:
        full = outfit == "henley"
        count = 24 if full else 11 if outfit == "apron" else 12
        for i in range(count):
            x = (i / (count - 1) * 2 - 1) * (.088 if full else .051 if outfit == "apron" else .065)
            v = abs(x) / .088
            tip = 1.478 + .072 * v if full else 1.449 + .105 * v if outfit == "apron" else 1.523 + .040 * v
            figure.strand(f"Beard_{i:02}", (x, .106 - .39 * abs(x), 1.538 + .061 * v),
                          (x * .86, .119 - .39 * abs(x), 1.508 + .045 * v),
                          (x * .78, .108 - .33 * abs(x), tip + .006 * sin(i * 2.3)),
                          .0115 if full else .0065, accent if i % 3 != 0 else hair)
        if outfit != "flannel":
            for sign in (-1, 1):
                figure.strand(f"Moustache_{sign}", (.005 * sign, .128, 1.548), (.025 * sign, .13, 1.552),
                              (.051 * sign, .101, 1.518 if full else 1.497), .013 if full else .0065, accent)
    if outfit == "swordsman":
        mesh = face.data
        skin_slot = next(i for i, m in enumerate(mesh.materials) if m.name == "VAT_Face")
        tree = BVHTree.FromPolygons([v.co for v in mesh.vertices],
                                   [list(p.vertices) for p in mesh.polygons if p.material_index == skin_slot])
        points = []
        for x, z in [(-.071, 1.636), (-.030, 1.644), (-.024, 1.629), (-.047, 1.605),
                     (-.028, 1.585), (-.046, 1.560), (-.065, 1.584), (-.082, 1.600)]:
            p, _, _, _ = tree.ray_cast(Vector((x, .26, z)) * figure.s, Vector((0, -1, 0)))
            if p is not None:
                points.append((x, p.y / figure.s + .0015, z))
        if len(points) >= 3:
            ink = figure.mat("EyeMark", "442c38")
            figure.plate("LeftEyeMark", points, ink, figure.weight(head=1))


def skull(figure, bone, shadows, ember):
    hold = figure.weight(head=1)
    figure.shell("Skull", [(z, 0, y, x, f, b, 0, 0, hold) for z, y, x, f, b in [
        (1.515, .041, .041, .044, .034), (1.555, .048, .063, .062, .057),
        (1.599, .029, .084, .076, .072), (1.655, .017, .096, .088, .085),
        (1.701, .013, .086, .075, .070), (1.736, .012, .057, .059, .053),
        (1.749, .01, .007, .009, .009)]], bone, closed=True)
    figure.shell("Mandible", [(z, 0, .053, x, f, b, .08, 0, hold) for z, x, f, b in [
        (1.480, .032, .047, .026), (1.497, .052, .060, .040), (1.520, .054, .064, .045)]], bone)
    for sign in (-1, 1):
        x = sign * .049
        eye = [(x + cos(i * tau / 12) * .030, .104 - .17 * abs(x + cos(i * tau / 12) * .030),
                1.605 + sin(i * tau / 12) * .025 + sign * cos(i * tau / 12) * .006) for i in range(12)]
        eye = [(q, y + .014, z) for q, y, z in eye]
        figure.plate(f"Orbit_{sign}", eye, shadows, hold)
        figure.plate(f"Ember_{sign}", [(x + cos(i * tau / 8) * .008, .123 - .18 * abs(x),
                                         1.608 + sin(i * tau / 8) * .007) for i in range(8)], ember, hold)
    figure.plate("NasalCavity", [(-.014, .108, 1.568), (.015, .108, 1.568), (0, .116, 1.597)], shadows, hold)
    figure.plate("JawSeam", [(-.048, .112, 1.508), (.048, .112, 1.508), (.053, .112, 1.535),
                              (-.053, .112, 1.535)], shadows, hold)
    for i in range(10):
        x = (i - 4.5) * .0096
        y = .119 - .14 * abs(x)
        for j, z in enumerate((1.518, 1.534)):
            figure.plate(f"Tooth_{i}_{j}", [(x - .004, y, z - .0055), (x + .004, y, z - .0055),
                                             (x + .0037, y, z + .0055), (x - .0037, y, z + .0055)], bone, hold)


def link_chain(figure, name, path, material, width=.009):
    def node(i):
        return Vector(path[i][0]) * figure.s
    index = 0
    for a in range(len(path) - 1):
        start, end = node(a), node(a + 1)
        count = max(1, int((end - start).length / (width * 1.65 * figure.s) + .5))
        direction = (end - start).normalized()
        across = direction.cross(Vector((0, 1, 0))).normalized()
        for i in range(count):
            index += 1
            center = start.lerp(end, i / count)
            b = across if index % 2 else direction.cross(across).normalized()
            sides = 12
            verts, uv, faces = [], [], []
            for j in range(sides):
                t = tau * j / sides
                p = center + width * figure.s * (1.24 * cos(t) * direction + sin(t) * b)
                tangent = -sin(t) * direction + cos(t) * b
                sweep = tubular(p, tangent, width * .24 * figure.s, width * .24 * figure.s)
                for k in range(6):
                    verts.append(sweep(k / 6))
                    uv.append((j / sides, k / 6))
                    v0, v1 = j * 6 + k, j * 6 + (k + 1) % 6
                    faces.append((v0, v1, (v1 + 6) % (sides * 6), (v0 + 6) % (sides * 6)))
            surface(figure.rig, figure.name(f"{name}_{index:02}"), verts, faces, material,
                    [path[a][1]] * len(verts), uv)


def outfit_details(f, top, under, accent, hair, boot):
    w, outfit = f.weight, f.profile.outfit
    hips, spine, upper, chest = w(hips=1), w(spine=1), w(upperChest=1), w(chest=1)
    if outfit in {"swordsman", "harness", "court", "armor", "duster", "scarf"}:
        collars = {
            "swordsman": (1.406, .102, .077, .50), "harness": (1.415, .089, .074, .44),
            "court": (1.419, .085, .065, .28), "armor": (1.413, .075, .069, .32),
            "duster": (1.405, .122, .093, .83), "scarf": (1.411, .081, .077, 0),
        }
        z, length, r, gap = collars[outfit]
        f.shell("StandingCollar", [(z + h, 0, .010, r + .10 * h, r + .05 * h, r, gap, 0, upper)
                                   for h in (0, length * .92, length)], accent if outfit == "scarf" else
                under if outfit in {"armor", "court"} else top)
    if outfit in {"henley", "street", "tee", "flannel"}:
        f.band("NeckBinding", 1.432, .022, .068, .073, .060, under, upper, .48 if outfit == "flannel" else 0)
    if outfit in {"henley", "street", "swordsman", "scarf", "harness", "court", "armor", "duster", "boxer"}:
        f.band("WaistBelt", 1.014, .051 if outfit != "court" else .095, .151 * f.width + .019,
               .128, .112, under if outfit in {"court", "harness"} else accent, hips)
    if outfit == "henley":
        f.panel("HenleyPlacket", [(0, z, y, width, .004, upper if z > 1.35 else chest)
                                for z, y, width in [(1.290, .142, .018), (1.390, .130, .017), (1.431, .093, .019)]], under)
        for i in range(4):
            z, y = 1.312 + i * .024, .148 - i * .010
            f.plate(f"Button_{i}", [(.003 + cos(j * tau / 10) * .005, y, z + sin(j * tau / 10) * .005)
                                     for j in range(10)], accent, chest if i < 2 else upper)
    if outfit in {"street", "swordsman", "harness"}:
        count = 2 if outfit == "harness" else 1
        for i in range(count):
            sign = (-1, 1)[i]
            f.panel(f"Harness_{i + 1}", [(x * sign, z, y, ww, .003, weight) for x, z, y, ww, weight in [
                (-.106, 1.052, .125, .018, hips), (-.029, 1.195, .143, .018, spine),
                (.07, 1.336, .162, .019, chest), (.138, 1.433, .105, .020, upper)]],
                    under if outfit != "swordsman" else accent)
    if outfit in {"apron", "scarf"}:
        width = .132 if outfit == "apron" else .045
        tp = [(0, .623, .171, width * 1.08, .014, hips), (0, 1.020, .142, width, .018, hips),
              (0, 1.328, .161, width * .65, .014, chest), (0, 1.351, .146, width * .59, .013, upper)] if outfit == "apron" else [
              (-.047, 1.079, .151, width * .82, .009, spine), (-.037, 1.299, .170, width, .012, chest),
              (-.026, 1.44, .111, width, .008, upper)]
        f.panel("LeatherApron" if outfit == "apron" else "ScarfFront", tp, accent, pleat=.003)
        if outfit == "apron":
            for side in (-1, 1):
                f.panel(f"ApronStrap_{side}", [(side * x, z, y, .014, .003, upper)
                       for x, z, y in [(.066, 1.337, .150), (.060, 1.409, .123), (.046, 1.463, .065)]], accent)
        else:
            f.panel("ScarfBack", [(.046, .99, -.179, .036, -.005, hips), (.034, 1.25, -.159, .045, -.005, chest),
                                  (.026, 1.447, -.092, .042, -.005, upper)], accent, pleat=.004)
            hold = w(head=1)
            moon = f.mat("Crescent", "6b5f51")
            pts = [(-.064 + cos(tau * .80 * i / 20 - .8) * .030, .148,
                    1.681 + sin(tau * .80 * i / 20 - .8) * .030) for i in range(21)]
            pts += [(-.057 + cos(tau * .80 * i / 20 - .8) * .022, .148,
                     1.682 + sin(tau * .80 * i / 20 - .8) * .022) for i in reversed(range(21))]
            f.plate("HairCrescent", pts, moon, hold, [(i, i + 1, 40 - i, 41 - i) for i in range(20)])
    if outfit == "tailcoat":
        white = f.mat("Shirt", "e8e4da")
        f.panel("ShirtFront", [(0, 1.339, .159, .049, .015, chest), (0, 1.449, .097, .065, .026, upper)], white)
        bow = f.mat("BowTie", "442a36")
        for side in (-1, 1):
            f.plate(f"BowTie_{side}", [(side * x, y, z) for x, y, z in [(.002, .124, 1.414),
                    (.050, .120, 1.438), (.056, .124, 1.396), (.004, .128, 1.400)]], bow, upper)
        leather = f.mat("CaseLeather", "754d35")
        hand = f.bone("leftHand") / f.s
        hold = w(leftHand=1)
        cx, cy, cz = hand.x - .129, hand.y + .033, hand.z - .016
        verts = [(cx + x, cy + y, cz + z) for x, y, z in [(-.085, -.052, -.113), (.085, -.052, -.113),
                 (.085, .052, -.113), (-.085, .052, -.113), (-.085, -.052, .113), (.085, -.052, .113),
                 (.085, .052, .113), (-.085, .052, .113)]]
        f.plate("LeatherCase", verts, leather, hold,
                [(0, 1, 2, 3), (4, 7, 6, 5), (0, 4, 5, 1), (1, 5, 6, 2), (2, 6, 7, 3), (3, 7, 4, 0)])
        for side in (-1, 1):
            z = cz + .058 * side
            f.plate(f"CaseLatch_{side}", [(cx + x, cy + .053, z + dz) for x, dz in [(.050, -.011),
                    (.073, -.011), (.073, .011), (.050, .011)]], accent, hold)
    if outfit == "cloak":
        h = w(head=1)
        f.drape("RaisedHood", [(1.456, .124, .115, .78, 5.50, .012, upper),
                              (1.548, .133, .126, 1.01, 5.27, .011, h),
                              (1.654, .140, .132, .82, 5.46, .012, h),
                              (1.747, .102, .106, .55, 5.73, .011, h),
                              (1.787, .042, .058, .50, 5.78, .006, h),
                              (1.807, .004, .012, .45, 5.83, .001, h)], top)
        f.drape("Mantle", [(1.456, .086, .091, .74, 5.54, 0, upper), (1.389, .216, .140, .67, 5.62, .009, upper),
                           (1.186, .251, .181, .54, 5.75, .013, chest),
                           (1.04, .263, .189, .65, 5.63, .018, hips),
                           (.70, .288, .186, .66, 5.62, .024, hips),
                           (.38, .322, .223, .64, 5.64, .029, hips)], top, pleats=7)
        link_chain(f, "MantleClasp", [((-.082, .124, 1.391), chest), ((0, .157, 1.345), chest),
                                      ((.082, .124, 1.391), chest)], accent, .006)
    if outfit in {"boxer", "duster"}:
        western = outfit == "duster"
        f.hat(f.mat("FeltHat", "1d171b" if western else "29242b"),
              f.mat("HatRibbon", "442528" if western else "4a242b"), western)
        if western:
            link_chain(f, "ChestChain", [((.150, .132, 1.416), upper), ((.097, .163, 1.347), chest),
                       ((-.018, .178, 1.246), spine), ((-.136, .154, 1.119), hips)], accent, .011)
            link_chain(f, "HipChain", [((-.166, .127, 1.042), hips), ((-.198, .142, .88), hips),
                       ((-.223, .082, .80), hips), ((-.248, .030, .940), hips)], accent, .0095)
        else:
            link_chain(f, "PendantChain", [((-.063, .093, 1.429), upper), ((-.034, .159, 1.343), chest),
                       ((0, .168, 1.306), chest), ((.034, .159, 1.343), chest),
                       ((.063, .093, 1.429), upper)], accent, .004)
            for x, z, a, b in [(0, 1.283, .005, .026), (0, 1.294, .021, .005)]:
                f.plate(f"Cross_{z}", [(x + u * a, .169, z + v * b) for u, v in [(-1, -1), (1, -1),
                                                                                 (1, 1), (-1, 1)]], accent, chest)
    if outfit == "court":
        f.band("GoldObiCord", 1.066, .016, .177 * f.width, .138, .121, accent, hips)
        for side in (-1, 1):
            f.panel(f"CourtTabard_{side}", [(side * x, z, y, ww, .012, hips) for x, z, y, ww in [
                (.103, .269, .236, .078), (.091, .592, .187, .071), (.065, 1.054, .147, .045)]], top, pleat=.005)
        f.panel("CourtLapel", [(.062, 1.078, .149, .015, .004, hips), (0, 1.251, .155, .018, .004, chest),
                              (-.071, 1.423, .118, .019, .004, upper)], accent)
    if outfit in {"armor", "harness"}:
        for side in (-1, 1):
            sign = "left" if side < 0 else "right"
            shin = w(**{sign + "LowerLeg": 1})
            rows = [(side * x, z, y, ww, .016, shin) for x, z, y, ww in [
                (.059, .258 if outfit == "armor" else .484, .073, .037),
                (.074, .491 if outfit == "armor" else .542, .078, .051), (.077, .585, .087, .037)]]
            f.panel(f"ShinPlate_{side}", rows, accent)
        if outfit == "armor":
            for i in range(3):
                x = -.154 - i * .016
                f.panel(f"Pauldron_{i}", [(x, 1.365 - i * .025, .082, .054, .019, w(leftUpperArm=.55, upperChest=.45)),
                                          (x - .006, 1.444 - i * .019, .048, .060, .029, upper)], accent)
            f.drape("HalfCape", [(1.423, .153, .115, 2.0, 3.65, .008, upper),
                                 (1.001, .205, .157, 2.0, 3.65, .016, hips)], top)
            f.drape("Hairband", [(1.671, .115, .118, .37, 5.91, 0, w(head=1)),
                                 (1.685, .114, .114, .37, 5.91, 0, w(head=1))], boot)


def make_campaign(rig, bones, expressions, palette, profile):
    f = CampaignFigure(rig, bones, palette, profile)
    face, body = bpy.data.objects["Face"], bpy.data.objects["Body"]
    outfit = profile.outfit
    tint = tuple(min(1.19, v / baseline) for v, baseline in zip(rgb(profile.skin), (.93, .73, .61)))
    if outfit == "duster":
        bpy.data.objects.remove(face, do_unlink=True)
        skull(f, f.mat("Face", profile.skin), f.mat("Socket", "211416"), f.mat("Ember", "fb8d36"))
    else:
        brow = tuple(min(.43, v * .65) for v in rgb(profile.hair))
        paint_face(face, profile.name, expressions, palette, tint, brow, rgb(profile.eyes), profile.stern)
    slots = list(body.data.materials)

    def part(token):
        i, material = next((i, m) for i, m in enumerate(slots) if token in m.name)
        return i, source_image(material)

    index, source = part("_SKIN")
    skin = image_pixels(source)[..., :3] * np.array(tint)
    if outfit == "duster":
        skin = textile(rgb("332522"), "cloth")
    cutoff = (abs(f.bone("leftUpperArm").x) + profile.sleeves * (
        abs(f.bone("leftHand").x) - abs(f.bone("leftUpperArm").x))) - .027 * f.s
    take(body, f.name("ExposedSkin"), index, palette.material("Skin", skin),
         lambda p: all(abs(v.co.x) > cutoff or (v.co.z > 1.438 * f.s and
                           (outfit != "duster" or v.co.z < 1.513 * f.s)) for v in p.verts))
    if profile.base == "Male":
        index, source = part("_Bottoms_")
        pants = take(body, f.name("Trousers"), index, f.mat("Trousers", profile.legs, source=source))
        if outfit == "boxer":
            for v in pants.data.vertices:
                v.co.x *= 1.10
    else:
        f.trousers(f.mat("Trousers", profile.legs))
    index, source = part("_Shoes_")
    boot = f.mat("Shoes", profile.boots, source=source)
    take(body, f.name("Shoes"), index, boot)
    bpy.data.objects.remove(body, do_unlink=True)

    top = f.mat("OuterCloth", profile.top, "plaid" if outfit == "flannel" else "cloth")
    under = f.mat("InnerCloth", profile.under)
    accent = f.mat("Trim", profile.accent)
    hair = f.mat("Hair", profile.hair, "hair") if outfit != "duster" else None
    w = f.weight
    spine, hips, chest, upper = w(spine=1), w(hips=1), w(chest=1), w(upperChest=1)
    open_coat = outfit in {"tailcoat", "flannel", "harness", "duster", "cloak", "court", "armor", "boxer"}
    rows = [
        (1.008, .150, .123, .111, .33, hips), (1.068, .152, .125, .113, .27, w(hips=.78, spine=.22)),
        (1.166, .153, .129, .112, .29, w(spine=.77, chest=.23)),
        (1.254, .168, .140, .108, .31, w(chest=.72, spine=.28)),
        (1.343, .185, .149, .108, .37, w(chest=.65, upperChest=.35)),
        (1.413, .179, .127, .100, .46, upper), (1.454, .112, .079, .068, .61, upper),
        (1.469, .067, .067, .066, .63, upper),
    ]
    f.shell("OuterGarment", [(z, 0, .005, rx * f.width, fore, back,
                              gap if open_coat else .025 if outfit == "henley" else 0, 0, weights)
                             for z, rx, fore, back, gap, weights in rows], top)
    if open_coat or outfit == "henley":
        f.panel("Lining", [(0, z, y, width * max(.80, f.width), curve, weight) for z, y, width, curve, weight in [
            (.994, .116, .083, .023, hips), (1.162, .122, .085, .027, spine), (1.254, .134, .103, .035, chest),
            (1.343, .142, .094, .035, chest), (1.410, .124, .091, .037, upper), (1.465, .072, .060, .023, upper),
        ]], under)
    if profile.coat_end and outfit != "cloak":
        close = outfit in {"court", "scarf"}
        start, end = (.04, tau - .04) if close else (.42, tau - .42)
        if outfit == "duster":
            arcs = [(start, pi - .12), (pi + .12, end)]
        else:
            arcs = [(start, end)]
        for i, (a, b) in enumerate(arcs):
            rise = 1.054 - profile.coat_end
            f.drape(f"CoatTail_{i + 1}", [(1.054, .158 * f.width, .129, a, b, .004, hips),
                (1.054 - rise * .25, (.175 + .06 * rise) * f.width, .143 + .055 * rise, a, b, .012, hips),
                (1.054 - rise * .65, (.178 + .11 * rise) * f.width, .155 + .072 * rise, a, b, .017, hips),
                (profile.coat_end, (.184 + .15 * rise) * f.width, .163 + .105 * rise, a, b, .026, hips)],
                f.mat("Skirt", profile.legs) if outfit == "court" else top, pleats=7 if close else 5)
    cuff = f.mat("HandWraps", "c7baab") if outfit == "boxer" else accent if outfit in {"armor", "scarf", "court"} else top
    f.sleeves(top, cuff)
    if outfit == "boxer":
        for side in ("left", "right"):
            b, c = (f.bone(side + n) for n in ("LowerArm", "Hand"))
            axis = (c - b).normalized()
            for i in range(12):
                end = .50 + i * .050
                rows = [(tubular(b.lerp(c, t), axis, .041 * f.s * (1.16 - t * .20),
                                 .043 * f.s * (1.18 - t * .22)), w(**{side + "LowerArm": .95, side + "Hand": .05}))
                        for t in (end - .019, end + .016)]
                rings(rig, f.name(f"{side}_Wrap_{i}"), rows, cuff, samples=20)
    f.hair(hair)
    if outfit != "duster":
        adorn_face(f, face, hair, accent if outfit != "apron" else hair)
    outfit_details(f, top, under, accent, hair, boot)


def unity_name(bone):
    for side in ("left", "right"):
        for digit in ("Thumb", "Index", "Middle", "Ring", "Little"):
            prefix = side + digit
            if bone.startswith(prefix):
                return side.title() + " " + digit + " " + bone[len(prefix):]
    return bone[0].upper() + bone[1:]


def export(rig, humanoid, palette, output, name):
    source = (ROOT / "Assets/_Project/Art/Models/Mikhail.fbx.meta").read_text(encoding="utf-8")
    settings = source.split("ModelImporter:\n", 1)[1]
    remaps = "  externalObjects:\n" + "".join(
        "  - first:\n      type: UnityEngine:Material\n      assembly: UnityEngine.CoreModule\n"
        f"      name: {slot}\n    second: {{fileID: 2100000, guid: {id_}, type: 2}}\n"
        for slot, id_ in palette.remaps.items())
    settings = settings.replace("  externalObjects: {}\n", remaps, 1)
    old_mapping = settings.split("    human:\n", 1)[1].split("    skeleton: []", 1)[0]
    limit = old_mapping.split("      limit:\n", 1)[1].split("    - boneName:", 1)[0]
    mapping = "".join(f"    - boneName: {actual}\n      humanName: {unity_name(human)}\n      limit:\n{limit}"
                      for human, actual in humanoid.items())
    fbx = output / (name + ".fbx")
    meta(fbx, "ModelImporter:\n" + settings.replace(old_mapping, mapping), "Campaign/" + fbx.name)
    meshes = [o for o in bpy.context.scene.objects if o.type == "MESH"]
    for obj in meshes:
        if not any(m.type == "ARMATURE" and m.object == rig for m in obj.modifiers):
            raise RuntimeError(f"Peça sem rig: {obj.name}")
        if any(not v.groups for v in obj.data.vertices):
            raise RuntimeError(f"Peça com vértice não ponderado: {obj.name}")
    result = bpy.ops.export_scene.fbx(filepath=str(fbx), object_types={"ARMATURE", "MESH"},
        axis_forward="-Z", axis_up="Y", apply_unit_scale=True, apply_scale_options="FBX_SCALE_UNITS",
        armature_nodetype="NULL", use_armature_deform_only=False, add_leaf_bones=False, bake_anim=False,
        path_mode="RELATIVE")
    if "FINISHED" not in result or not fbx.is_file() or not fbx.stat().st_size:
        raise RuntimeError(f"Falha ao exportar {fbx}")
    triangles = sum(p.loop_total - 2 for o in meshes for p in o.data.polygons)
    print(f"{fbx.name}: {len(meshes)} malhas, {sum(len(o.data.vertices) for o in meshes)} vértices, "
          f"{triangles} triângulos, {len(rig.data.bones)} ossos ({len(humanoid)} Humanoid)", flush=True)


def preview(path, rig, bones, palette, detail=False):
    for side, sign in (("left", 1), ("right", -1)):
        arm = rig.pose.bones[bones[side + "UpperArm"]]
        rotation = Quaternion((0, 1, 0), -sign * 1.27)
        basis = arm.bone.matrix_local.to_quaternion()
        arm.rotation_mode = "QUATERNION"
        arm.rotation_quaternion = basis.inverted() @ rotation @ basis
    for mat in palette.materials.values():
        nodes, links = mat.node_tree.nodes, mat.node_tree.links
        bsdf = nodes.get("Principled BSDF")
        texture = next(n for n in nodes if n.type == "TEX_IMAGE")
        diffuse = nodes.new("ShaderNodeBsdfDiffuse")
        lighting = nodes.new("ShaderNodeShaderToRGB")
        links.new(diffuse.outputs[0], lighting.inputs[0])
        ramp = nodes.new("ShaderNodeValToRGB")
        ramp.color_ramp.interpolation = "CONSTANT"
        ramp.color_ramp.elements[0].position = 0
        ramp.color_ramp.elements[0].color = (.45, .39, .44, 1)
        ramp.color_ramp.elements[1].position = .55
        ramp.color_ramp.elements[1].color = (1, 1, 1, 1)
        ramp.color_ramp.elements.new(.22).color = (.76, .72, .77, 1)
        links.new(lighting.outputs[0], ramp.inputs[0])
        mix = nodes.new("ShaderNodeMixRGB")
        mix.blend_type = "MULTIPLY"
        mix.inputs[0].default_value = 1
        links.new(ramp.outputs[0], mix.inputs[1])
        links.new(texture.outputs[0], mix.inputs[2])
        emission = nodes.new("ShaderNodeEmission")
        links.new(mix.outputs[0], emission.inputs[0])
        output = nodes.get("Material Output")
        if mat.blend_method == "CLIP":
            transparent = nodes.new("ShaderNodeBsdfTransparent")
            alpha = nodes.new("ShaderNodeMixShader")
            links.new(bsdf.inputs["Alpha"].links[0].from_socket, alpha.inputs[0])
            links.new(transparent.outputs[0], alpha.inputs[1])
            links.new(emission.outputs[0], alpha.inputs[2])
            links.new(alpha.outputs[0], output.inputs[0])
        else:
            links.new(emission.outputs[0], output.inputs[0])
    path.parent.mkdir(parents=True, exist_ok=True)
    render_preview(path, three_quarter=True)
    if detail:
        render_preview(path.with_name(path.stem + "_face.png"), detail=True, three_quarter=True)


def main():
    parser = argparse.ArgumentParser(description=__doc__, epilog=VRM_SOURCE)
    parser.add_argument("character", choices=("all", "dominik", *CAST))
    parser.add_argument("--base-dir", type=Path, required=True)
    parser.add_argument("--output", type=Path, default=ROOT / "Assets/_Project/Art/Models/Campaign")
    preview_paths = parser.add_mutually_exclusive_group()
    preview_paths.add_argument("--preview", type=Path)
    preview_paths.add_argument("--preview-dir", type=Path)
    args = parser.parse_args(sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else [])
    if args.character == "all" and args.preview:
        parser.error("Use --preview-dir com all")
    for char in ("dominik", *CAST) if args.character == "all" else (args.character,):
        profile = CAST.get(char)
        name, base = (profile.name, profile.base) if profile else ("Dominik", "Male")
        rig, humanoid, expressions = import_base(args.base_dir / ("Base_" + base + ".vrm"))
        rig.name = name + "_Rig"
        palette = Palette(args.output, name)
        if profile:
            make_campaign(rig, humanoid, expressions, palette, profile)
        else:
            make_dominik(rig, humanoid, expressions, palette)
        rig.rotation_mode = "XYZ"
        rig.rotation_euler.z = pi
        export(rig, humanoid, palette, args.output, name)
        path = args.preview or (args.preview_dir / (char + ".png") if args.preview_dir else None)
        if path:
            preview(path, rig, humanoid, palette, detail=char == "dominik")


if __name__ == "__main__":
    main()
