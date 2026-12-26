"""Sculpted Bézier locks with a flat, ridged bevel and tapered tips."""

from math import cos, pi, sin, sqrt

import bmesh
import bpy
from mathutils import Vector
from mathutils.geometry import interpolate_bezier


# Coordinates are in centimeters relative to the crown's center, in front-facing Blender space.
FRINGE = {
    "Shinkai": [
        ((-1, 4, 11), (-6, 8, 10), (-10, 9, 4), (-11, 8, 1), 2.7),
        ((1, 5, 11), (-3, 8, 9), (-5, 11, 2), (-7.8, 10.5, -.4), 2.6),
        ((3, 3, 12), (1, 8, 11), (-1, 11, 2), (-4.1, 11.5, -2), 2.3),
        ((3, 5, 11), (4, 8, 8), (1.5, 12, 1), (-.7, 12, -3.3), 2.3),
        ((4, 4, 11), (7, 8, 8), (6, 11, 1), (3.1, 11.6, -1.7), 2.2),
        ((5, 3, 10), (8, 7, 8), (9, 9, 3), (7.2, 10, -2.8), 2.5),
        ((5, 1, 10), (10, 4, 8), (10, 7, 4), (11, 6, -.8), 2.1),
    ],
    "Thomas": [
        ((-.8, 2, 12), (-6, 2, 14), (-9, 7, 6), (-10, 8, .1), 2.4),
        ((0, 3, 12), (-5, 5, 11), (-8, 10, 5), (-6, 11, -.7), 2.5),
        ((2, 5, 12), (-1, 7, 11), (-7, 10, 3), (-3, 12, -1), 2.1),
        ((3, 5, 11), (3, 9, 9), (1, 11, 3), (2, 12, -1.5), 2.6),
        ((3, 4, 11), (7, 7, 10), (8, 9, 5), (6, 11, -1), 2.7),
        ((4, 3, 10), (8, 5, 10), (11, 8, 6), (10, 8, 1), 2.4),
        ((.6, 6, 12), (-5, 9, 12), (-4, 12.1, 4), (1.1, 13.1, 2.2), 1.7),
        ((.7, 6, 12.2), (4, 8.6, 14), (6, 11.8, 7), (3.8, 12.3, 3.2), 1.35),
    ],
    "Mikhail": [
        ((-1, 5, 12), (-7, 8, 11), (-9, 10, 3), (-10, 8, -2.2), 2.3),
        ((-1, 5, 11), (-6, 10, 9), (-6, 11, 3), (-7, 11, -.7), 1.8),
        ((-1.4, 6, 11.5), (-2.9, 10, 9.5), (-2.6, 12.7, -.1), (.05, 12.8, -3.9), 2.15),
        ((.3, 6.3, 12), (.1, 10.5, 10.3), (1, 13, .2), (2.1, 12.5, -3.2), 1.95),
        ((1, 5, 11), (5, 9, 10), (6, 11, 5), (6.5, 11, .2), 2),
        ((1, 4, 11), (7, 7, 10), (9, 9, 4), (9.7, 8, -3.5), 2.4),
        ((2, 2, 10), (8, 4, 9), (11, 5, 3), (11, 5, -2), 2.2),
    ],
}

CROWN = {
    "Shinkai": ([(14, 5, 2, .25), (10, 8, 5, .21), (7, 13, 6, .34)], .14),
    "Thomas": ([(13, 4, 2, .41), (9, 8, 5, .51), (6, 12, 5, .59)], -.11),
    "Mikhail": ([(13, 4, 3, .19), (11, 7, 5, .25), (8, 11, 4, .21)], .05),
}
SIDE_NAPE = {
    "Shinkai": [
        ((5, -3, 10), (8, -1, 8), (11.5, -1, 4), (13.7, -1, .5), 2.8),
        ((5, -6, 8), (9, -5, 6), (10, -6, 2), (12, -6.5, -2.7), 2.65),
        ((3, -7, 8), (7, -10, 5), (6, -11, -.8), (8, -13, -4.5), 2.85),
    ],
    "Thomas": [
        ((5, -3, 10), (9, -1, 8), (12, 0, 3), (14.7, -.5, 3.8), 2.85),
        ((5, -6, 8), (9, -6, 7), (11, -6, 1), (13.4, -7.2, 1), 2.85),
        ((3, -7, 8), (7, -10, 7), (7, -12, -.5), (8.5, -13.5, -2.8), 2.65),
    ],
    "Mikhail": [
        ((5, -3, 10), (10, -1, 7), (11, -1, 3), (14.5, -1.8, 2.1), 2.8),
        ((6, -5, 9), (8, -5, 5), (11, -6, 0), (13, -7.5, -3.8), 2.7),
        ((3, -7, 9), (6, -10, 6), (7, -12, 0), (8, -14, -5.1), 2.9),
    ],
}
CREST = {
    "Shinkai": [
        ((-3, -4, 11), (-1, -3, 15), (4, -1, 14), (6, -2, 18), 2.5),
        ((-4, -4, 10), (-1, -4, 14), (4, -4, 13), (10, -5, 15.5), 2.5),
        ((-1, -5, 11), (1, -3, 15), (-2, -1, 16), (-3, -1.5, 18), 1.8),
    ],
    "Thomas": [
        ((-.5, 2, 11.9), (-6, .5, 13.5), (-6, 1, 17.5), (-3.8, 1.8, 20.9), 2.45),
        ((.5, 1.8, 12), (1, 1, 17.5), (5, .5, 20), (8, -.4, 19.6), 2.6),
        ((-1, -4, 11), (-5, -4, 14), (-7, -4, 13), (-9, -3.5, 15.5), 2.6),
        ((3, -3, 11), (7, -3, 13), (9, -1.5, 12), (12, -1.5, 14.5), 2.2),
    ],
    "Mikhail": [
        ((-2, 1, 11), (.5, 1, 14), (3.5, -.5, 15), (3.8, -3, 17.9), 2.55),
        ((-3, -5, 11), (2, -5, 14), (6, -3, 12.5), (8.4, -3, 15.7), 2.4),
        ((2, -4, 11), (-1, -4, 14), (-5, -3, 13), (-8, -2, 15), 2.45),
    ],
}
ORIGIN = Vector((0, .036, 1.631))
PROFILE = ((1, 0), (.76, .51), (.41, .83), (0, 1), (-.41, .83), (-.76, .51),
           (-1, 0), (-.68, -.40), (0, -.58), (.68, -.40))
NAPE = {
    "Shinkai": (9, -7.1, .18),
    "Thomas": (12, -7.8, .30),
    "Mikhail": (11, -8.0, .23),
}


def crown_locks(hero):
    layers, turn = CROWN[hero]
    for row, (count, tip_z, lift, sweep) in enumerate(layers):
        for index in range(count):
            a = 2*pi*(index+.5*(row % 2))/count + turn
            if sin(a) > (.45 if row == 0 else .66):
                continue
            spread = (12.5, 13.1, 10.9)[row] + 1.35*sin(index*2.1+row)
            tip = tip_z + lift*sin(index*2.67+row)*.59
            flow = (sweep+.11*sin(index*1.8))*(-1 if hero == "Thomas" else 1)

            def polar(radius, angle, height):
                depth = 1.11+.16*max(0, -sin(angle)) if sin(angle) < 0 else .96
                return (radius*cos(angle), radius*depth*sin(angle), height)

            yield (polar(2.7, a-flow, 10.5+row*.9),
                   polar(6.8, a-flow*.75, 11.6+row*1.5),
                   polar(spread-2, a-flow*.37, tip-2.5 if row == 2 else tip+1.8),
                   polar(spread, a+flow*.23, tip), 2.65+(.45*sin(index*2.3)))


def cap_section(angle, radius, height):
    back = max(0, -sin(angle))
    front = max(0, sin(angle))
    taper = back*max(0, min(1, (.20-height)/7.4))
    return ((10+1.9*back-1.9*taper)*radius*cos(angle),
            (9.2+8.1*back-.9*front-5.6*taper)*radius*sin(angle))


def nape_locks(hero):
    count, low, sweep = NAPE[hero]
    for row, length in enumerate((count, count-2)):
        for i in range(length):
            a = pi + .23 + (pi-.46)*(i+.35*row)/(length-1+row)
            span = -sin(a)
            tip = low+4.0*row+3.4*(1-span)+.94*sin(i*2.9+row*.6)
            turn = (sweep+.09*row)*(1 if a > 1.5*pi else -1)

            def point(offset, angle, z):
                radius = sqrt(1-(z/13)**2)*offset
                return (*cap_section(angle, radius, z), z)

            yield (point(.91, a-turn, 7.8+2.2*row),
                   point(1.085, a-turn, 3.9+3.5*row),
                   point(1.14, a-turn*.45, tip+2.2),
                   point(.98+row*.10, a, tip), 1.8+.3*row+.29*sin(i*2.6))


def anime_hair(hero):
    verts, faces, uv_faces = [], [], []

    def face(indices, uv):
        faces.append(indices)
        uv_faces.append(uv)

    # The close-fitted hair beneath the locks only closes seams on the back and temples.
    steps, rows = 80, 14
    for row in range(rows+1):
        t = row/rows
        for col in range(steps):
            a = 2*pi*col/steps
            back = max(0, -sin(a))
            front = max(0, sin(a))
            end = 1.92-.80*front+.14*back+.075*back*cos(18*a+.4*sin(3*a))
            b = .012+(end-.012)*t
            z = 13*cos(b)
            verts.append(ORIGIN + .01*Vector((*cap_section(a, sin(b), z), z)))
    for row in range(rows):
        for col in range(steps):
            c = (col+1) % steps
            face((row*steps+col, (row+1)*steps+col, (row+1)*steps+c, row*steps+c), ((.23, .96),)*4)
    face(tuple(reversed(range(steps))), ((.23, .96),)*steps)
    face(tuple(range(rows*steps, (rows+1)*steps)), ((.23, .96),)*steps)

    nape = list(nape_locks(hero))
    crown = list(crown_locks(hero)) + CREST[hero]
    crown += SIDE_NAPE[hero]
    for *handles, width in SIDE_NAPE[hero]:
        crown.append(tuple((-x, y-.65*(n/3), z+.65*(n/3)) for n, (x, y, z) in enumerate(handles))
                     + (width*.94,))
    hair_locks = [(lock, hero == "Thomas" and i in {2, 19}) for i, lock in enumerate(nape)]
    hair_locks.extend((lock, False) for lock in crown)
    hair_locks.extend((lock, hero == "Thomas" and i == 6) for i, lock in enumerate(FRINGE[hero]))
    for i, ((*handles, width), black) in enumerate(hair_locks):
        points = interpolate_bezier(*(Vector(p) for p in handles), 20)
        base = len(verts)
        gleam = .029*sin(i*2.3)
        for j, p in enumerate(points):
            t = j/(len(points)-1)
            direction = (points[min(len(points)-1, j+1)]-points[max(0, j-1)]).normalized()
            radial = Vector((p.x, p.y, max(0, p.z)*.68)).normalized()
            across = direction.cross(radial).normalized()
            normal = across.cross(direction)
            taper = max(.009, (1-t)**.79*(.58+1.2*sin(pi*t)))
            for x, y in PROFILE:
                pos = p + width*taper*(x*across + .52*y*normal)
                verts.append(ORIGIN + .01*pos)

        def uv(t, k):
            u = .02+.96*k/len(PROFILE)
            if hero == "Thomas":
                u = .5*u+(.5 if black else 0)
            return (u, .035+.89*(1-t)+gleam)

        ring = len(PROFILE)
        for j in range(len(points)-1):
            t, s = j/(len(points)-1), (j+1)/(len(points)-1)
            for k in range(ring):
                a, b = base+j*ring+k, base+j*ring+((k+1) % ring)
                face((a, b, b+ring, a+ring), (uv(t, k), uv(t, k+1), uv(s, k+1), uv(s, k)))
        face(tuple(reversed(range(base, base+ring))), (uv(0, ring//4),)*ring)
        face(tuple(range(len(verts)-ring, len(verts))), (uv(1, ring//4),)*ring)

    mesh = bpy.data.meshes.new(f"{hero}_BezierHair")
    mesh.from_pydata(verts, [], faces)
    coordinates = mesh.uv_layers.new(name="StrandUV")
    for polygon, strand_uv in zip(mesh.polygons, uv_faces):
        polygon.use_smooth = True
        for loop, value in zip(polygon.loop_indices, strand_uv):
            coordinates.data[loop].uv = value
    bm = bmesh.new()
    bm.from_mesh(mesh)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(f"{hero}_Hair", mesh)
    bpy.context.scene.collection.objects.link(obj)
    return obj
