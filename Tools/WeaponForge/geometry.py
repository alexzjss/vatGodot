from math import atan2, cos, pi, sin, sqrt, tau

import bpy
from mathutils import Vector


SLOTS = ("steel", "edge", "dark", "gold", "trim", "grip", "wrap", "inset",
         "core", "light", "leather", "bone", "patina", "wood", "lacquer", "cloth")


def mesh(name, vertices, faces, colors, smooth=False, uv=None):
    data = bpy.data.meshes.new(name)
    data.from_pydata(vertices, [], faces)
    data.update()
    obj = bpy.data.objects.new(name, data)
    bpy.context.collection.objects.link(obj)
    obj["forge_slots"] = ",".join(colors)
    layer = data.uv_layers.new(name="WeaponAtlas")
    lo = [min(p[i] for p in vertices) for i in range(3)]
    span = [max(p[i] for p in vertices) - lo[i] for i in range(3)]
    scale = lambda p, i: (p[i] - lo[i]) / max(span[i], 1e-7)
    palette = [SLOTS.index(c) for c in colors]
    for poly in data.polygons:
        poly.use_smooth = smooth
        slot = palette[poly.index % len(palette)]
        for k, loop in enumerate(poly.loop_indices):
            vertex = data.loops[loop].vertex_index
            p = vertices[vertex]
            if uv:
                u, v = uv(vertex, poly.index, k)
            else:
                u = scale(p, 1 if abs(poly.normal.x) > .32 else 0)
                v = scale(p, 2) if span[2] > min(span[0], span[1]) * .7 else scale(p, 1)
            layer.data[loop].uv = (slot % 4 * .25 + .012 + .226 * u,
                                   slot // 4 * .25 + .012 + .226 * v)
    return obj


def rings(name, sections, colors, smooth=False, caps=True):
    n = len(sections[0])
    vertices = [p for row in sections for p in row]
    faces = [(j*n+i, j*n+(i+1)%n, (j+1)*n+(i+1)%n, (j+1)*n+i)
             for j in range(len(sections)-1) for i in range(n)]
    if caps:
        faces.extend([tuple(range(n-1, -1, -1)), tuple(range(len(vertices)-n, len(vertices)))])

    def uv(vertex, face, corner):
        j, i = divmod(vertex, n)
        if face >= n * (len(sections)-1):
            return (.5 + .47 * cos(i*tau/n), .5 + .47 * sin(i*tau/n))
        return ((i or (n if face % n == n-1 else 0))/n, j/(len(sections)-1))

    return mesh(name, vertices, faces, colors, smooth, uv)


def turned(name, profile, color, n=24, flutes=0, phase=0, y=0):
    rows = []
    for z, rx, ry in profile:
        row = []
        for i in range(n):
            a = i*tau/n + phase
            flare = 1 + .12*cos(flutes*a) if flutes else 1
            row.append((rx*cos(a)*flare, y + ry*sin(a)*flare, z))
        rows.append(row)
    return rings(name, rows, (color,), smooth=True)


def path(name, points, radius, color, sides=8, aspect=1):
    sections = []
    for i, p in enumerate(map(Vector, points)):
        tangent = (Vector(points[min(i+1, len(points)-1)]) - Vector(points[max(i-1, 0)])).normalized()
        guide = Vector((1, 0, 0)) if abs(tangent.x) < .85 else Vector((0, 1, 0))
        u = guide.cross(tangent).normalized()
        v = tangent.cross(u).normalized()
        r = radius(i/(len(points)-1)) if callable(radius) else radius
        sections.append([tuple(p + r*(u*cos(j*tau/sides) + aspect*v*sin(j*tau/sides)))
                         for j in range(sides)])
    return rings(name, sections, (color,), smooth=True)


def outline(name, yz, thickness, color, bevel=.004, offset=0):
    center = (sum(p[0] for p in yz)/len(yz), sum(p[1] for p in yz)/len(yz))
    vertices = []
    for x, inset in ((-thickness, bevel), (-thickness*.55, 0), (thickness*.55, 0), (thickness, bevel)):
        for y, z in yz:
            a = atan2(z-center[1], y-center[0])
            vertices.append((offset+x, y-inset*cos(a), z-inset*sin(a)))
    n = len(yz)
    faces = [(j*n+i, j*n+(i+1)%n, (j+1)*n+(i+1)%n, (j+1)*n+i)
             for j in range(3) for i in range(n)]
    faces.extend([tuple(range(n-1,-1,-1)), tuple(range(3*n,4*n))])
    obj = mesh(name, vertices, faces, (color,))
    # Concave contours are triangulated in Blender before FBX export.
    return obj


def jewel(name, z, rx, ry, length, color="core", y=0, x=0):
    profile = [(z-length/2, .05, .05), (z-length*.3, .64, .73),
               (z-length*.10, .90, 1), (z+length*.12, 1, .88),
               (z+length*.35, .66, .55), (z+length/2, .04, .04)]
    sections = [[(x+rx*a*cos(i*tau/8), y+ry*b*sin(i*tau/8), zz)
                 for i in range(8)] for zz, a, b in profile]
    return rings(name, sections, (color, color, "light", color, color, color, color, color))


def loupe(name, r, tube, z, color, x=None, y=0, squash=1, n=36, lobes=0):
    points = []
    for i in range(n+1):
        a = i*tau/n
        d = r*(1+.12*cos(lobes*a)) if lobes else r
        points.append((d*cos(a)*squash, y+d*sin(a), z) if x is None else
                      (x, y+d*cos(a)*squash, z+d*sin(a)))
    path(name, points, tube, color)


def collar(name, z, r, h, mat="gold", flutes=8):
    turned(name, [(z-h*.5,r*.74,r*.88), (z-h*.40,r,r*1.13),
                  (z-h*.24,r*.96,r*1.08), (z,r*.88,r),
                  (z+h*.21,r*.96,r*1.08), (z+h*.39,r,r*1.13),
                  (z+h*.5,r*.74,r*.88)], mat, flutes=flutes)


def grip(lo, hi, rx=.024, ry=.032, turns=7, mat="wrap", inset="grip", double=True):
    prof = []
    for i in range(13):
        t = i/12
        r = .89 + .11*sin(pi*t) + .035*cos(t*tau*3)
        prof.append((lo+(hi-lo)*t, r*rx, r*ry))
    turned("Grip | shaped textured core", prof, inset, flutes=6)
    for s in ((1,-1) if double else (1,)):
        pts = []
        for i in range(turns*24+1):
            t = i/(turns*24)
            a = s*t*tau*turns + (0 if s == 1 else pi/2)
            r = .94 + .10*sin(t*pi) + .032*cos(a*2+s*.7)
            pts.append((r*rx*cos(a), r*ry*sin(a), lo+(hi-lo)*t))
        path("Tsuka ito | raised interlaced braid", pts, min(rx,ry)*.19, mat, 7, .65)
    collar("Fuchi | fluted throat",hi, max(rx,ry)*.90,.030)
    collar("Kashira | sculpted end cap",lo,max(rx,ry)*.93,.034,"dark")
    for s in (-1,1):
        jewel("Menuki | clasp", (hi+lo)*.5, .0038, .009, .049, "gold", x=s*rx)


def blade(name, rows, materials=("steel","edge","edge","steel","dark","steel","steel","dark")):
    sections = []
    for z, y, w, depth in rows:
        sections.append([(0,y+w,z), (-depth*.52,y+w*.62,z), (-depth,y+w*.26,z),
                         (-depth*.82,y-w*.83,z), (-depth*.30,y-w,z), (depth*.30,y-w,z),
                         (depth*.82,y-w*.83,z), (depth,y+w*.26,z),
                         (depth*.52,y+w*.62,z), (depth*.12,y+w*.95,z)])
    return rings(name, sections, (*materials,"edge","edge"))


def curl(name, z, y, r, color="gold", x=.021, angle=0, turns=.85, tube=.003):
    pts=[]
    for i in range(29):
        t=i/28
        a=angle+t*tau*turns
        p=r*(1-.83*t)
        pts.append((x,y+p*cos(a),z+p*sin(a)))
    path(name,pts,lambda t:tube*(1-.70*t),color)


def badge(name, z, y, r, x, color="gold", petals=5):
    loupe(name, r, r*.105, z, color, x=x, y=y, lobes=petals)
    jewel(name+" | inset",z,r*.3,r*.35,r*.86,"core",y,x)


def ribbon(name, points, widths, color):
    sections = []
    for i,(x,y,z) in enumerate(points):
        a=i*.59
        w=widths[i]
        sections.append([(x+.001*cos(j*tau/10)+w*sin(j*tau/10)*cos(a),
                          y+.001*cos(j*tau/10)+w*sin(j*tau/10)*sin(a),z)
                         for j in range(10)])
    return rings(name, sections, (color,), smooth=True)
