"""Surface relief for the continuous VRoid body mesh and its tangent map."""

import bmesh
import bpy
from mathutils import Vector
import numpy as np

from character_texture_meta import metadata


MASS = {"Shinkai": .78, "Thomas": 1.16, "Mikhail": 1.02}
BUILD = {"Shinkai": .90, "Thomas": 1.14, "Mikhail": 1.04}
WIDTH, HEIGHT = .62, 1.76


def bump(x, z, center, level, horizontal, vertical):
    return np.exp(-((x-center)/horizontal)**2-((z-level)/vertical)**2)


def torso_relief(x, z, front, hero):
    side = abs(x)
    if front:
        pec = .019*bump(side, z, .081, 1.358, .065, .053)
        clavicle = .008*bump(side, z-.13*side, .079, 1.427, .078, .018)
        oblique = .009*bump(side, z+.36*side, .097, 1.227, .032, .115)
        abs_ = sum(size*bump(side, z, .036, level, .035, .035)
                   for level, size in ((1.255, .009), (1.194, .010), (1.135, .008), (1.08, .006)))
        result = pec+clavicle+oblique+abs_
        if hero == "Mikhail":
            result -= .0018*bump(x, z-.49*x, .060, 1.304, .067, .0035)
            result -= .0015*bump(x, z+.53*x, -.044, 1.285, .041, .003)
    else:
        lat = .013*bump(side, z-.30*side, .090, 1.262, .058, .10)
        trap = .014*bump(side, z+.54*side, .057, 1.422, .062, .050)
        erectors = .008*bump(side, z, .032, 1.209, .027, .154)
        result = lat+trap+erectors
    return result*MASS[hero]


def anatomy_surface(body, rig, hero):
    mesh = body.data
    dense = bmesh.new()
    dense.from_mesh(mesh)
    bmesh.ops.subdivide_edges(dense, edges=[edge for edge in dense.edges
                           if all(1.00 < v.co.z < 1.45 and abs(v.co.x) < .17 for v in edge.verts)],
                             cuts=1, use_grid_fill=True)
    dense.to_mesh(mesh)
    dense.free()
    bones, fields = rig.data.bones, [group.name for group in body.vertex_groups]
    segments = {}
    for side in "LR":
        for part, child, center, width, gain in (
            ("UpperArm", "LowerArm", .42, .38, .20),
            ("LowerArm", "Hand", .27, .28, .17),
            ("UpperLeg", "LowerLeg", .35, .40, .13),
            ("LowerLeg", "Foot", .27, .26, .20),
        ):
            key = f"{part}_{side}"
            origin = bones[key].head_local
            axis = bones[f"{child}_{side}"].head_local-origin
            segments[key] = (origin, axis, center, width, gain)
    for vertex in mesh.vertices:
        point = vertex.co.copy()
        x, y, z = point
        if z < 1.48:
            front = y > .005
            fade = min(1., abs(y-.005)/.055)*min(1., (1.48-z)/.025)
            vertex.co.y += (1 if front else -1)*fade*torso_relief(x, z, front, hero)
        for weight in vertex.groups:
            segment = segments.get(fields[weight.group])
            if segment is None:
                continue
            origin, axis, center, width, gain = segment
            t = (point-origin).dot(axis)/axis.length_squared
            if 0 < t < 1:
                radius = point-(origin+t*axis)
                envelope = 4*t*(1-t)*np.exp(-((t-center)/width)**2)
                vertex.co += weight.weight*radius*gain*MASS[hero]*envelope
    mesh.update()
    project_body_uv(mesh)
    mesh.normals_split_custom_set([Vector((0, 0, 0))]*len(mesh.loops))


def strengthen_body(body, rig, hero):
    mesh = body.data
    scale = BUILD[hero]
    bones, fields = rig.data.bones, [group.name for group in body.vertex_groups]
    segments = {}
    for side in "LR":
        for part, child, mass in (
            ("UpperArm", "LowerArm", .24), ("LowerArm", "Hand", .23),
            ("UpperLeg", "LowerLeg", .19), ("LowerLeg", "Foot", .19),
        ):
            name = f"{part}_{side}"
            start = bones[name].head_local
            axis = bones[f"{child}_{side}"].head_local-start
            segments[name] = start, axis, mass
    for vertex in mesh.vertices:
        point = vertex.co.copy()
        x, y, z = point
        width = abs(x)
        if z < 1.48:
            # Leave the neck ring untouched; grow the torso most at the deltoid and dorsal line.
            neck_fade = min(1., (1.48-z)/.055)
            side_fade = np.exp(-((max(0., width-.16))/.073)**2)
            chest = bump(width, z, .132, 1.357, .109, .17)
            shoulders = bump(width, z, .157, 1.415, .055, .052)
            waist = bump(width, z, .091, 1.111, .062, .185)
            growth = scale*neck_fade*side_fade
            vertex.co.x += x*growth*(.125*chest+.105*shoulders+.10*waist)
            front = y > .005
            vertex.co.y += growth*((y-.005)*(.16*chest+.14*waist)
                                   +(1 if front else -1)*.55*torso_relief(x, z, front, hero))
        for group in vertex.groups:
            segment = segments.get(fields[group.group])
            if segment is None:
                continue
            start, axis, mass = segment
            t = (point-start).dot(axis)/axis.length_squared
            if 0 < t < 1:
                radius = point-(start+t*axis)
                # A broad muscle belly, with a gradual return to the joint circumference.
                blend = min(1., t/.20, (1-t)/.30)
                envelope = blend*blend*(3-2*blend)
                vertex.co += radius*(group.weight*scale*mass*envelope)
    mesh.update()
    project_body_uv(mesh)
    mesh.normals_split_custom_set([Vector((0, 0, 0))]*len(mesh.loops))


def project_body_uv(mesh):
    uv = mesh.uv_layers.active
    for polygon in mesh.polygons:
        front = polygon.normal.y >= 0
        for index in polygon.loop_indices:
            x, _, z = mesh.vertices[mesh.loops[index].vertex_index].co
            u = .25-x/(4*WIDTH) if front else .75+x/(4*WIDTH)
            uv.data[index].uv = (u, z/HEIGHT)


def write_texture(directory, name, pixels, normal):
    size = pixels.shape[0]
    image = bpy.data.images.new(name, size, size)
    image.colorspace_settings.name = "Non-Color"
    image.pixels.foreach_set(pixels.ravel())
    path = directory / f"{name}.png"
    image.filepath_raw = str(path)
    image.file_format = "PNG"
    image.save()
    metadata(path.with_suffix(".png.meta"), normal=normal)
    bpy.data.images.remove(image)
    return bpy.data.images.load(str(path), check_existing=True)


def write_body_maps(directory, hero, tint):
    size = 2048
    h = size//2
    edge = (np.arange(h, dtype=np.float32)+.5)/h
    x = (2*edge-1)*WIDTH
    z = ((np.arange(size, dtype=np.float32)+.5)*HEIGHT/size)[:, None]
    front = torso_relief(-x, z, True, hero)
    back = torso_relief(x, z, False, hero)
    pixels = np.ones((size, size, 4), dtype=np.float32)
    for i, relief in enumerate((front, back)):
        dz, dx = np.gradient(relief, HEIGHT/size, 2*WIDTH/h)
        normals = np.stack((-dx*.58, -dz*.58, np.ones_like(dx)), axis=-1)
        normals /= np.linalg.norm(normals, axis=-1, keepdims=True)
        pixels[:, i*h:(i+1)*h, :3] = .5+.5*normals
    normal = write_texture(directory, "BodyNormal", pixels, True)

    side = np.abs(x)
    base = np.array(tint, dtype=np.float32)/255
    pec_line = bump(side, z+.78*(side-.068)**2, .073, 1.315, .069, .023)
    sternum = bump(side, z, 0, 1.346, .017, .087)
    clavicle = bump(side, z-.13*side, .072, 1.408, .065, .014)
    abdomen = sum(bump(side, z, .040, level, .047, .013)
                  for level in (1.227, 1.167, 1.108))
    obliques = bump(side, z+.51*side, .098, 1.227, .034, .100)
    chest = MASS[hero]*(.73*pec_line+.45*sternum+.53*clavicle+.24*abdomen+.34*obliques)
    spine = .50*bump(side, z, 0, 1.247, .021, .187)
    shoulder = .43*bump(side, z+.8*side, .086, 1.431, .069, .032)
    warmth = np.array((.113, .191, .185), dtype=np.float32)
    pixels[:, :h, :3] = base - chest[..., None]*warmth
    pixels[:, h:, :3] = base - (spine+shoulder)[..., None]*warmth
    if hero == "Mikhail":
        scar = bump(-x, z+.49*x, .060, 1.304, .067, .004)
        scar += bump(-x, z-.53*x, -.044, 1.285, .041, .0035)
        pixels[:, :h, :3] -= scar[..., None]*np.array((.13, .19, .18), dtype=np.float32)
    return write_texture(directory, "Body", pixels, False), normal
