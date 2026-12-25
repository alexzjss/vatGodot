"""Build PBR-ready VAT landmarks and terrain drafts from the shared exploration elevation.

blender -b --python-exit-code 1 --python Tools/blender/generate_world_regions.py -- [--output DIR]
"""
import argparse
import json
import math
from pathlib import Path
import random
import sys

import bpy
from mathutils import Vector


ROOT = Path(__file__).resolve().parents[2]
DATA = ROOT / "Assets/_Project/Data/World"
MATERIALS = {}


def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.context.scene.unit_settings.system = "METRIC"
    MATERIALS.clear()


def material(key, color, roughness=.8, glow=0, texture=None):
    if key in MATERIALS:
        return MATERIALS[key]
    mat = bpy.data.materials.new("VAT/" + key)
    mat.use_nodes = True
    mat.diffuse_color = (*color, 1)
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = mat.diffuse_color
    bsdf.inputs["Roughness"].default_value = roughness
    if texture:
        image = mat.node_tree.nodes.new("ShaderNodeTexImage")
        image.image = bpy.data.images.load(str(ROOT / "Assets/_Project/Art/Textures" / texture), check_existing=True)
        tint = mat.node_tree.nodes.new("ShaderNodeMixRGB")
        tint.blend_type = "MULTIPLY"
        tint.inputs[0].default_value = 1
        tint.inputs[2].default_value = mat.diffuse_color
        mat.node_tree.links.new(image.outputs["Color"], tint.inputs[1])
        mat.node_tree.links.new(tint.outputs["Color"], bsdf.inputs["Base Color"])
    if glow:
        emission = bsdf.inputs.get("Emission Color") or bsdf.inputs.get("Emission")
        emission.default_value = mat.diffuse_color
        bsdf.inputs["Emission Strength"].default_value = glow
    MATERIALS[key] = mat
    return mat


def palette():
    return {
        "loam": material("meadow_loam", (.47, .59, .30), texture="Ground037_1K-JPG_Color.jpg"),
        "stone": material("weathered_slate", (.68, .61, .54), texture="aerial_rocks_02_diff_1k.jpg"),
        "grass": material("grass_canopy", (.32, .47, .19), texture="Ground037_1K-JPG_Color.jpg"),
        "sand": material("river_sand", (.38, .32, .21)),
        "wood": material("carved_oak", (.15, .08, .045)),
        "bark": material("ancient_bark", (.23, .15, .092)),
        "leaf": material("golden_canopy", (.44, .33, .12), .75, .12),
        "light": material("resonance_vein", (.56, .77, .94), .32, 1.6),
        "roof": material("aged_roof", (.11, .15, .16)),
    }


def mesh(name, vertices, faces, surface, smooth=False):
    data = bpy.data.meshes.new(name)
    data.from_pydata(vertices, [], faces)
    data.update()
    obj = bpy.data.objects.new(name, data)
    bpy.context.collection.objects.link(obj)
    obj.data.materials.append(surface)
    uv = data.uv_layers.new(name="UVMap")
    for poly in data.polygons:
        poly.use_smooth = smooth
        axis = max(range(3), key=lambda i: abs(poly.normal[i]))
        a, b = ((1, 2), (0, 2), (0, 1))[axis]
        for loop in poly.loop_indices:
            vertex = data.vertices[data.loops[loop].vertex_index].co
            uv.data[loop].uv = (vertex[a] / 8, vertex[b] / 8)
    return obj


def clamp(value, low=0, high=1):
    return max(low, min(high, value))


def lerp(a, b, t):
    return a + (b - a) * t


class Relief:
    def __init__(self, grids, x, z, y):
        self.grids = grids
        self.x = x
        self.z = z
        self.y = y

    def height(self, x, z):
        wx, wz = x + self.x, z + self.z
        height = 0
        for k, grid in enumerate(self.grids):
            b = grid["bounds"]
            edge = min(wx - b["minX"], b["maxX"] - wx, wz - b["minZ"], b["maxZ"] - wz)
            if k and edge <= 0:
                continue
            n, m = grid["columns"], grid["rows"]
            u = clamp((wx - b["minX"]) / (b["maxX"] - b["minX"])) * (n - 1)
            v = clamp((wz - b["minZ"]) / (b["maxZ"] - b["minZ"])) * (m - 1)
            i, j = min(int(u), n - 2), min(int(v), m - 2)
            a, b = u - i, v - j
            k0 = j * n + i
            h = grid["heights"]
            sample = lerp(lerp(h[k0], h[k0 + 1], a), lerp(h[k0 + n], h[k0 + n + 1], a), b)
            t = clamp(edge / grid["feather"]) if grid["feather"] else 1
            height = lerp(height, sample, t * t * (3 - 2 * t))
        return height - self.y

    def at(self, x, z, offset=0):
        return (x, -z, self.height(x, z) + offset)


def terrain(relief, extent, n, mats, surface):
    vertices = [relief.at((i / n - .5) * extent, (j / n - .5) * extent)
                for j in range(n + 1) for i in range(n + 1)]
    faces = []
    for j in range(n):
        for i in range(n):
            a = j * (n + 1) + i
            faces.extend(((a, a + n + 1, a + 1), (a + 1, a + n + 1, a + n + 2)))
    obj = mesh("Terreno", vertices, faces, mats[surface], True)
    obj.data.materials.append(mats["stone"])
    for poly in obj.data.polygons:
        if poly.normal.z < .72:
            poly.material_index = 1


def block(name, at, size, mat, bevel=.13):
    bpy.ops.mesh.primitive_cube_add(size=1, location=at)
    obj = bpy.context.object
    obj.name, obj.dimensions = name, size
    obj.data.materials.append(mat)
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    if bevel:
        modifier = obj.modifiers.new("Quinas lavradas", "BEVEL")
        modifier.width, modifier.segments = bevel, 2
        obj.modifiers.new("Normais ponderadas", "WEIGHTED_NORMAL")
    return obj


def branch(name, start, end, radius, tip, mat, sides=10):
    start, end = Vector(start), Vector(end)
    d = end - start
    bpy.ops.mesh.primitive_cone_add(vertices=sides, radius1=radius, radius2=tip,
                                   depth=d.length, location=(start + end) / 2)
    obj = bpy.context.object
    obj.name = name
    obj.rotation_euler = d.to_track_quat("Z", "Y").to_euler()
    obj.data.materials.append(mat)
    return obj


def ribbon(name, points, halfwidth, mat):
    vertices = []
    for i, p in enumerate(points):
        a, b = Vector(points[max(0, i - 1)]), Vector(points[min(i + 1, len(points) - 1)])
        direction = b - a
        offset = Vector((-direction.y, direction.x, 0)).normalized() * halfwidth
        vertices.extend((Vector(p) - offset, Vector(p) + offset))
    faces = [(2*i, 2*i+2, 2*i+3, 2*i+1) for i in range(len(points)-1)]
    return mesh(name, vertices, faces, mat, True)


def arch(name, x, z, floor, radius, depth, mat):
    vertices, faces = [], []
    for i in range(17):
        a = i / 16 * math.pi
        for r, d in ((radius, -depth/2), (radius+.8, -depth/2), (radius+.8, depth/2), (radius, depth/2)):
            vertices.append((x + math.cos(a)*r, -z+d, floor+math.sin(a)*r))
    for i in range(16):
        for k in range(4):
            a, b = 4*i+k, 4*i+(k+1)%4
            faces.append((a, b, b+4, a+4))
    faces += [(3, 2, 1, 0), (64, 65, 66, 67)]
    return mesh(name, vertices, faces, mat)


def cliff(relief, x, z, width, depth, rise, turn, mats):
    profile = ((-.49, -.37), (-.26, -.55), (.29, -.51), (.51, -.27),
               (.46, .36), (.26, .52), (-.35, .46), (-.53, .23))
    c, s = math.cos(turn), math.sin(turn)
    floor = relief.height(x, z)
    bands = ((1.12, -8), (1, 0), (.88, rise * .37), (.64, rise * .42),
             (.53, rise * .77), (.31, rise * .81), (.25, rise))
    vertices = []
    for j, (scale, y) in enumerate(bands):
        for i, (u, v) in enumerate(profile):
            a, b = u * width * scale, v * depth * scale
            h = floor + y + math.sin(i * 2.3 + j * .7) * min(1.2, rise * .035)
            vertices.append((x + a*c - b*s, -(z + a*s + b*c), h))
    n = len(profile)
    faces = []
    for j in range(len(bands) - 1):
        for i in range(n):
            a, b = j*n+i, j*n+(i+1)%n
            faces.extend(((b, a, a+n), (b, a+n, b+n)))
    faces.append(tuple(range(n)))
    top = (len(bands)-1)*n
    faces.extend((top+i+1, top+i, top) for i in range(1, n-1))
    return mesh("Penhasco em patamares", vertices, faces, mats["stone"])


def foliage(relief, patches, mats, seed):
    rng = random.Random(seed)
    vertices, faces = [], []
    for x, z, spread in patches:
        for _ in range(90):
            angle, distance = rng.random() * math.tau, spread * math.sqrt(rng.random())
            a, b = x + math.cos(angle)*distance, z + math.sin(angle)*distance
            h = relief.height(a, b)
            if h + relief.y < 13 or abs(relief.height(a+.5, b)-h) > .35 or abs(relief.height(a, b+.5)-h) > .35:
                continue
            for _ in range(5):
                w, tall = rng.uniform(.035, .10), rng.uniform(.25, .73)
                angle = rng.random() * math.tau
                dx, dz = math.cos(angle), math.sin(angle)
                k = len(vertices)
                vertices.extend(((a-dx*w, -b-dz*w, h), (a+dx*w, -b+dz*w, h), (a+dz*.2, -b-dx*.2, h+tall)))
                faces.extend(((k, k+1, k+2), (k+2, k+1, k)))
    return mesh("Capim em moitas", vertices, faces, mats["grass"]) if faces else None


def nature(relief, maps, pois, mats):
    terrain(relief, 1260, 157, mats, "loam")
    for road in maps["roads"]:
        points = road["points"]
        if not road["id"].startswith("old-road") or not all(
            max(abs(p["x"]-relief.x), abs(p["z"]-relief.z)) < 630 for p in points
        ):
            continue
        samples = []
        for a, b in zip(points, points[1:]):
            n = max(1, math.ceil(math.hypot(a["x"]-b["x"], a["z"]-b["z"]) / 2))
            samples.extend(relief.at(lerp(a["x"], b["x"], i/n)-relief.x,
                                     lerp(a["z"], b["z"], i/n)-relief.z, .15) for i in range(n))
        p = points[-1]
        samples.append(relief.at(p["x"]-relief.x, p["z"]-relief.z, .15))
        ribbon("Trilha de terra", samples, road["width"], mats["sand"])
    x, z = 135-relief.x, 239-relief.z
    bank = [(x + math.sin(i*.11)*21, z + (i-34)*5) for i in range(69)]
    ribbon("Leito de areia e pedra", [relief.at(a, b, .18) for a, b in bank], 4.5, mats["sand"])
    y = relief.height(x, z)
    arch("Arco da ponte lavrada", x, z, y-1.8, 3.5, 5, mats["stone"])
    block("Tabuleiro da ponte", (x, -z, y+2.8), (12, 5.4, .8), mats["stone"])
    x, z = -105-relief.x, 170-relief.z
    y = relief.height(x, z)
    block("Pouso de estrada", (x, -z, y+2.5), (10, 7, 5), mats["stone"])
    for side in (-1, 1):
        roof = block("Água do telhado", (x, -z+side*1.8, y+5.5), (10.8, 4.5, .35), mats["roof"])
        roof.rotation_euler.x = -side*.47
    camp = next(p["position"] for p in pois if p["id"] == "camp-farm")
    x, z = camp["x"]-relief.x, camp["z"]-relief.z
    for i in range(9):
        a = i*math.tau/9
        block("Círculo da fogueira", relief.at(x+math.cos(a)*1.5, z+math.sin(a)*1.5, .25),
              (1, .8, .52), mats["stone"])
    cliff(relief, 120, 395, 94, 68, 49, .21, mats)
    cliff(relief, 176, 442, 83, 65, 72, -.41, mats)
    foliage(relief, [(-90, 88, 27), (80, 204, 31), (-138, 343, 43), (67, 350, 45)], mats, 139)


def tree(relief, maps, pois, mats):
    terrain(relief, 360, 90, mats, "loam")
    y = relief.height(0, 0)
    rng = random.Random(2704)
    branch("Tronco da Árvore de Luz", (0, 0, y-.8), (1, -1, y+80), 10, 5, mats["bark"], 17)
    for i in range(11):
        a = i*math.tau/11 + rng.random()*.2
        c, s = math.cos(a), math.sin(a)
        d = 25 + rng.random()*15
        branch("Raiz antiga", (0, 0, y+5), relief.at(d*c, d*s, .65), 3.6, .4, mats["bark"])
        top = (c*28, -s*28, y+66+rng.random()*24)
        branch("Galho primevo", (0, 0, y+37+rng.random()*28), top, 4, 1.2, mats["bark"])
        bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=3, radius=1, location=top)
        obj = bpy.context.object
        obj.name = "Copa dourada"
        obj.scale = (rng.uniform(13, 21), rng.uniform(14, 20), rng.uniform(9, 15))
        obj.data.materials.append(mats["leaf"])
    for i in range(28):
        a = i*math.tau/28
        pos = relief.at(48*math.cos(a), 48*math.sin(a), 1.05)
        block("Pedra do anel", pos, (3, 2, 2.4), mats["stone"], .24).rotation_euler.z = -a
    p = next(p["position"] for p in pois if p["id"] == "ressonancia-arvore-de-luz")
    x, z = p["x"]-relief.x, p["z"]-relief.z
    branch("Marco de ressonância", relief.at(x, z), relief.at(x, z, 3.4), 1.1, .28, mats["light"], 6)
    cliff(relief, -77, -58, 39, 52, 22, .37, mats)
    foliage(relief, [(59, -15, 17), (-37, 50, 18), (13, -62, 21)], mats, 2704)


def academy(relief, maps, pois, mats):
    terrain(relief, 825, 137, mats, "loam")
    volumes = next(r["volumes"] for r in maps["regions"] if r["id"] == "akademia")
    for index, volume in enumerate(volumes):
        point, size = volume["center"], volume["size"]
        x, z = point["x"]-relief.x, point["z"]-relief.z
        y = point["y"]-relief.y
        obj = block(f"Alvenaria {index:02}", (x, -z, y), (size["x"], size["z"], size["y"]), mats["stone"])
        obj.rotation_euler.z = -math.radians(volume["yaw"])
    y = relief.height(0, 0)
    for i in range(4):
        block("Terraço", (0, -10-i*4, y-i*.7), (58-i*5, 36, 1.3), mats["stone"])
    for i in range(25):
        block("Degrau da escadaria", (0, -28-i*.65, y-i*.23), (9, .74, .32), mats["stone"], .05)
    for x in (-17, 17):
        branch("Torre principal", (x, 13, y), (x, 13, y+44), 6.5, 5.9, mats["stone"], 12)
        branch("Telhado da torre", (x, 13, y+43), (x, 13, y+59), 7, .25, mats["roof"], 12)
    branch("Torre alta da Akademia", (0, 31, y), (0, 31, y+60), 9, 5, mats["stone"], 12)
    branch("Agulha da Akademia", (0, 31, y+59), (0, 31, y+77), 6, .15, mats["roof"], 12)
    arch("Portal sobre a escadaria", 0, -8, y+2.8, 5, 3, mats["stone"])
    for x in (-6, 6):
        block("Pilar do portal", (x, 8, y+1.4), (1.6, 3, 2.8), mats["stone"])
    cliff(relief, -97, -32, 63, 48, 40, -.28, mats)
    cliff(relief, 100, 55, 79, 59, 35, .3, mats)
    foliage(relief, [(-44, 51, 24), (-59, -81, 26), (50, 34, 26), (62, -47, 21)], mats, 509)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--output", type=Path, default=ROOT / "AssetDownloads/models/world")
    args = parser.parse_args(sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else [])
    args.output.mkdir(parents=True, exist_ok=True)
    maps = json.loads((DATA / "world_regions.json").read_text(encoding="utf-8"))
    pois = json.loads((DATA / "world_pois.json").read_text(encoding="utf-8"))["pois"]
    jobs = (
        ("natureza", "Region_NacaoDaNatureza", nature),
        ("arvore-de-luz", "Region_ArvoreDeLuz", tree),
        ("akademia", "Region_Akademia", academy),
    )
    for key, name, build in jobs:
        reset()
        center = next(r["center"] for r in maps["regions"] if r["id"] == key)
        relief = Relief(maps["terrain"], center["x"], center["z"], center["y"])
        build(relief, maps, pois, palette())
        path = args.output / (name + ".fbx")
        bpy.ops.export_scene.fbx(filepath=str(path.resolve()), object_types={"MESH"}, axis_forward="-Z", axis_up="Y",
                                 use_mesh_modifiers=True, bake_anim=False, add_leaf_bones=False)
        print(f"{key}: {path} | world origin (x, y, z) = {center['x']}, {center['y']}, {center['z']}")


if __name__ == "__main__":
    main()
