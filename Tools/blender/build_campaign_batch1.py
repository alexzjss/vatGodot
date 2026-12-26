"""Build the approved eight campaign humanoids on the VAT master rig."""

import argparse
from math import cos, exp, pi, radians, sin
from pathlib import Path
import sys
from uuid import NAMESPACE_URL, uuid5

import bmesh
import bpy
from mathutils import Quaternion, Vector
from mathutils.bvhtree import BVHTree
from mathutils.geometry import interpolate_bezier
import numpy as np

sys.path.insert(0, str(Path(__file__).resolve().parent))
from build_trio_hybrid import (CACHE, MODELS, ROOT, TEXTURES, apply_ink, export_fbx,
                              eye_projection, image_map, ink_material, outline, planar_uv,
                              rigid_skin, setup_base, skin_transfer)
from campaign_batch1_art import DESIGNS, rgb
from character_texture_meta import metadata
from trio_hair import PROFILE
from trio_master_binding import bind_master


MASTER = ROOT / "Assets/_Project/Art/Rigging/VAT_HumanoidMasterRig.fbx"
MASTER_META = MASTER.with_suffix(".fbx.meta")


def shade(color):
    source = rgb(color)/255
    return tuple(np.where(source <= .04045, source/12.92, ((source+.055)/1.055)**2.4)) + (1,)


def mesh(name, rows, material, *, wrap=False, cap=False):
    verts = [tuple(p) for row in rows for p in row]
    n = len(rows[0])
    faces, coords = [], []
    steps = n if wrap else n-1
    for j in range(len(rows)-1):
        v0, v1 = j/(len(rows)-1), (j+1)/(len(rows)-1)
        for i in range(steps):
            k = (i+1) % n
            faces.append((j*n+i, j*n+k, (j+1)*n+k, (j+1)*n+i))
            coords.append(((i/steps,v0), ((i+1)/steps,v0), ((i+1)/steps,v1), (i/steps,v1)))
    if cap:
        for indexes, v in [(tuple(reversed(range(n))), 0), (tuple(range(len(verts)-n, len(verts))), 1)]:
            faces.append(indexes)
            coords.append(tuple((i/n, v) for i in range(n)))
    data = bpy.data.meshes.new(name)
    data.from_pydata(verts, [], faces)
    uv = data.uv_layers.new()
    for poly, uv_face in zip(data.polygons, coords):
        poly.use_smooth = len(poly.vertices) == 4
        for loop, pair in zip(poly.loop_indices, uv_face):
            uv.data[loop].uv = pair
    bm = bmesh.new()
    bm.from_mesh(data)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    bm.to_mesh(data)
    bm.free()
    obj = bpy.data.objects.new(name, data)
    bpy.context.collection.objects.link(obj)
    data.materials.append(material)
    return obj


def loft(name, profiles, material, *, begin=0., end=2*pi, wave=.002, cap=False, steps=48):
    closed = end-begin >= 2*pi-.001
    rows = []
    for j, (z,x,y,rx,ry) in enumerate(profiles):
        row = []
        for i in range(steps if closed else steps+1):
            a = begin+(end-begin)*i/steps
            d = wave*(sin(a*5+.4*j)+.35*cos(a*11-.2*j))
            row.append((x+(rx+d)*cos(a), y+(ry+d)*sin(a), z))
        rows.append(row)
    return mesh(name, rows, material, wrap=closed, cap=cap)


def strip(name, points, widths, material, *, depth=.55, normal=(0,1,0), profile=PROFILE):
    pts = list(map(Vector, points))
    rows = []
    for j, (p,w) in enumerate(zip(pts, widths)):
        direction = (pts[min(j+1,len(pts)-1)]-pts[max(0,j-1)]).normalized()
        across = direction.cross(Vector(normal)).normalized()
        if across.length < .5:
            across = direction.orthogonal().normalized()
        outward = across.cross(direction)
        rows.append([p+w*(x*across+y*depth*outward) for x,y in profile])
    return mesh(name, rows, material, wrap=True, cap=True)


def stroke(name, controls, width, material, *, normal=(0,1,0), depth=1., tapered=False):
    points = interpolate_bezier(*(Vector(p) for p in controls), 16)
    widths = [width*(max(.028,(1-t/15)**.72)*(.72+.70*sin(pi*t/15)) if tapered else 1)
              for t in range(16)]
    return strip(name, points, widths, material, normal=normal, depth=depth)


def join(objects, name):
    bpy.ops.object.select_all(action="DESELECT")
    for obj in objects:
        obj.select_set(True)
    bpy.context.view_layer.objects.active = objects[0]
    bpy.ops.object.join()
    objects[0].name = name
    return objects[0]


def styled_face(face, id, materials, directory, design):
    data = face.data
    old = list(data.materials)
    slots = {m.name.split("_")[3]: i for i,m in enumerate(old)}
    skin, mouth, iris = [slots[key] for key in ("Face", "FaceMouth", "EyeIris")]
    planar_uv(face, skin, mouth)
    eye_projection(face, iris)
    eye_vertices = {i for p in data.polygons if p.material_index in
                    {slots[k] for k in ("EyeIris","EyeHighlight","EyeWhite","EyeExtra","FaceEyelash","FaceEyeline")}
                    for i in p.vertices}
    chin = min(v.co.z for v in data.vertices)
    crown = max(v.co.z for v in data.vertices)
    points = [data.vertices[i].co for i in eye_vertices]
    eye_z = sum(p.z for p in points)/len(points)
    layers = [key.data for key in data.shape_keys.key_blocks] if data.shape_keys else [data.vertices]
    for layer in layers:
        for index, vertex in enumerate(layer):
            x,y,z = vertex.co
            t = (z-chin)/(crown-chin)
            jaw = exp(-((t-.17)/.18)**2)*max(0, min(1, (t-.035)/.10))
            nose = exp(-(x/.014)**2-((t-.397)/.10)**2)
            if y > .04:
                vertex.co.x *= 1+.10*design.maturity*jaw
                vertex.co.y += .008*design.maturity*nose*min(1,(y-.04)/.05)
                if index in eye_vertices:
                    squeeze = .97-.08*max(0,design.maturity)
                    if id == "ekklai":
                        squeeze = .77
                    vertex.co.z = eye_z+(z-eye_z)*squeeze
    for polygon in data.polygons:
        if polygon.material_index == mouth:
            polygon.material_index = skin
        polygon.use_smooth = True
    for i, previous in enumerate(old):
        name = previous.name.split("_")[3]
        original = next((n.image for n in previous.node_tree.nodes if n.type == "TEX_IMAGE"), None)
        if name == "Face":
            data.materials[i] = materials["Face"]
        elif name in ("FaceBrow", "FaceMouth"):
            data.materials[i] = ink_material("VAT_"+name, shade("51404a"), alpha=original) if original else materials["Face"]
        elif name in {"EyeIris", "EyeExtra"}:
            pupils = image_map(directory, "Iris")
            data.materials[i] = ink_material("VAT_"+name, image=pupils, alpha=pupils)
        else:
            data.materials[i] = ink_material("VAT_"+name, image=original, alpha=original) if original else materials["Face"]
    data.update()
    face.name = f"{id}_Face"


def dress_surface(body, rig, design, materials, id):
    data = body.data
    bones = rig.data.bones
    shoulder_z = bones["UpperArm_L"].head_local.z
    wrist = bones["Hand_L"].head_local
    elbow = bones["LowerArm_L"].head_local
    field_names = [group.name for group in body.vertex_groups]
    for vertex in data.vertices:
        x,y,z = vertex.co
        shoulder = exp(-((z-(shoulder_z-.09))/.19)**2)*exp(-(abs(x)/.24)**4)
        widen = (design.build-1)*shoulder
        if design.female:
            widen -= .06*shoulder
        vertex.co.x *= 1+widen
        vertex.co.y += (y-.005)*widen*.81
    data.update()
    bm = bmesh.new()
    bm.from_mesh(data)
    bmesh.ops.subdivide_edges(bm, edges=[e for e in bm.edges if all(v.co.z < shoulder_z+.01 for v in e.verts)],
                             cuts=1, use_grid_fill=True)
    bm.to_mesh(data)
    bm.free()
    body.name = f"{id}_TailoredBase"
    names = ("Skin", "Cloth", "Lining", "Trousers", "Leather", "Trim")
    data.materials.clear()
    for name in names:
        data.materials.append(materials[name])
    data.update()
    for vertex in data.vertices:
        x,y,z = vertex.co
        arm = sum(group.weight for group in vertex.groups if field_names[group.group].startswith(("UpperArm","LowerArm")))
        if z < .95 or (z < shoulder_z+.025 and abs(x) < .21) or arm > .70:
            displacement = .005 + .0022*sin(35*z+19*x+3*sin(y*14)) + .0010*cos(78*z-23*x)
            vertex.co += vertex.normal*displacement
    data.update()
    uv = data.uv_layers.active
    torso_bottom = bones["Hips"].head_local.z-.075
    for polygon in data.polygons:
        position = sum((data.vertices[i].co for i in polygon.vertices), Vector())/len(polygon.vertices)
        x,y,z = position
        a = abs(x)
        if z < .148:
            style = "Leather"
        elif z < torso_bottom:
            style = "Trousers"
        elif a > abs(wrist.x)-.012:
            style = "Skin"
        elif design.garment == "tee" and a > abs(elbow.x)-.025:
            style = "Skin"
        elif z > shoulder_z+.035 and a < .064:
            style = "Skin"
        elif design.garment in {"suit","jacket","scarf","apron","highcoat"} and y > .010 and a < .074+(.24*(z-shoulder_z)):
            style = "Lining"
        else:
            style = "Cloth"
        polygon.material_index = names.index(style)
        polygon.use_smooth = True
        if style in {"Skin","Trim"}:
            continue
        for index in polygon.loop_indices:
            point = data.vertices[data.loops[index].vertex_index].co
            u = .5 + (point.x if y >= 0 else -point.x)/.84
            uv.data[index].uv = (min(1,max(0,u)), (point.z/.84)%1)
    data.update()


def on_body(body):
    search = BVHTree.FromPolygons([v.co for v in body.data.vertices], [tuple(p.vertices) for p in body.data.polygons])

    def front(x,z,margin=.012):
        hit = search.ray_cast(Vector((x,.7,z)), Vector((0,-1,0)), 1.2)[0]
        return (hit.y if hit else .042) + margin

    return front


def garments(rig, body, id, materials, design=None, custom=None):
    d = design or DESIGNS[id]
    cloth, lining, trim, leather = [materials[k] for k in ("Cloth","Lining","Trim","Leather")]
    bones = rig.data.bones
    s, neck, waist = (bones[n].head_local.z for n in ("UpperArm_L","Neck","Hips"))
    front = on_body(body)
    result = []

    def panel(name, levels, material, margin):
        rows = []
        for z,left,right in levels:
            row = []
            for j in range(17):
                t = j/16
                x = left+(right-left)*t
                y = front(x,z,margin)+.002*sin(pi*t)+.002*cos(3*pi*t)
                row.append((x,y,z))
            rows.append(row)
        obj = mesh(name, rows, material)
        # From side to side, the unclosed panels must face the front of the base.
        if obj.data.polygons[0].normal.y < 0:
            bm = bmesh.new()
            bm.from_mesh(obj.data)
            bmesh.ops.reverse_faces(bm, faces=bm.faces[:])
            bm.to_mesh(obj.data)
            bm.free()
        result.append(obj)

    kind = d.garment
    neck_width = .056 if not d.female else .047
    yaw = [(neck-.028,0,.004,neck_width+.016,.066),
           (neck-.010,0,.007,neck_width+.010,.059),
           (neck+.034,0,.007,neck_width+.002,.057)]
    if kind in {"apron","suit","shirt","civil","jacket","highcoat","tee","scarf"}:
        h = {"highcoat":.065,"jacket":.032,"civil":.021,"shirt":.016,"tee":.009,
             "scarf":.037,"apron":.040,"suit":.025}[kind]
        yaw[-1] = (neck+h,0,.005,neck_width+.003,.058)
        start,end = ((.93,pi*2+.63) if kind in {"shirt","suit","apron"} else (0,2*pi))
        result.append(loft("Raised collar · woven facing", yaw, cloth if kind != "tee" else lining,
                           begin=start,end=end,wave=.001))
        hem = [(neck-.026,0,0,neck_width+.018,.067),(neck-.021,0,0,neck_width+.019,.068)]
        result.append(loft("Double-stitched neckline", hem, trim if kind == "highcoat" else cloth,
                           begin=start,end=end,wave=.001))
    if kind in {"suit","apron","jacket","scarf","highcoat"}:
        end_z = waist-{"apron":.247,"suit":.155,"highcoat":.245,"scarf":.141,"jacket":.079}[kind]
        half = (.141 if d.female else .154)*d.build
        coat_profile = [(end_z,0,-.005,half+.021,.099),(end_z+.025,0,-.006,half+.016,.102),
                        (waist-.045,0,-.006,half+.008,.108),(waist+.018,0,-.005,half-.002,.096),
                        (waist+.074,0,-.003,half-.016,.088)]
        result.append(loft("Split coat skirts · side and back drape", coat_profile, cloth,
                           begin=1.94,end=2*pi+1.20,wave=.005))
        result.append(loft("Weighted double hem", [coat_profile[0],
                                             (end_z+.007,0,-.005,half+.022,.101)],
                           lining,begin=1.94,end=2*pi+1.20,wave=.004))
        for side in (-1,1):
            levels = [(waist-.062,side*.037,side*.130), (waist+.018,side*.028,side*.141),
                      (s-.178,side*.041,side*.143),(s-.075,side*.065,side*.140),
                      (s-.020,side*.080,side*.133),(s+.018, side*.062,side*.091)]
            panel("Raised coat panel", [(z,min(a,b),max(a,b)) for z,a,b in sorted(levels)], cloth,.017)
            points = [(.035,s-.231),(.076,s-.129),(.104,s-.043),(.052,s+.033)]
            controls = [(side*x,front(side*x,z,.037),z) for x,z in points]
            result.append(stroke("Padded turnover lapel", controls,
                                 .031 if kind in {"suit","apron"} else .019, lining,depth=.29,tapered=False))
            pocket_z = waist+.084
            px = [side*x for x in (.065,.085,.106,.123)]
            pocket_controls = [(x,front(x,pocket_z,.023),pocket_z+(abs(x)-.065)*.14) for x in px]
            result.append(stroke("Welt pocket", pocket_controls,.009,trim,depth=.30))
        for i in range(3):
            z = waist+.071+i*.046
            x = -.019 if kind == "jacket" else .024
            y = front(x,z,.041)
            result.append(loft("Stamped fastening", [(z-.005,x,y,.006,.004),(z+.004,x,y+.001,.006,.004)],
                               trim,cap=True,steps=16,wave=0))
    if kind in {"shirt","civil","tee"}:
        if kind != "tee":
            for i in range(4):
                z = waist+.085+i*.068
                y = front(0,z,.014)
                result.append(loft("Fly placket button", [(z-.005,0,y,.006,.004),(z+.005,0,y,.006,.005)],
                                   trim,cap=True,steps=16,wave=0))
            levels = [(waist+.071,-.010,.010),(waist+.189,-.011,.010),(s-.05,-.011,.010),
                      (s+.029,-.008,.012)]
            panel("Sewn shirt placket", sorted(levels), lining,.007)
        if kind == "tee":
            z = s-.17
            controls = [(-.075,z+.012),(-.025,z-.043),(.027,z+.032),(.078,z-.011)]
            for offset in (0,.018):
                result.append(stroke("Mizurehai embroidered wave",
                                     [(x,front(x,h+offset,.008),h+offset) for x,h in controls],
                                     .0035,trim,depth=.30))
    if kind == "suit":
        zs = [s-.244,s-.165,s-.060,neck-.032]
        panel("Woven purple tie", [(z,-w,w) for z,w in zip(zs,(.003,.023,.015,.009))],
              materials["Accent"],.029)
        p = [(.085,s-.063),(.090,s-.048),(.075,s-.050),(.081,s-.036)]
        result.append(strip("Gold thunder pin", [(x,front(x,z,.058),z) for x,z in p],
                            [.0026]*4,trim,depth=.50))
    if kind == "apron":
        levels = [(waist-.257,-.171,.171),(waist-.236,-.164,.164),(waist-.146,-.154,.154),
                  (waist-.045,-.146,.146),(waist+.057,-.134,.134),(s-.196,-.103,.103),
                  (s-.118,-.091,.091),(s-.105,-.086,.086)]
        panel("Weathered cobbler apron", sorted(levels),leather,.063)
        for side in (-1,1):
            points = [(side*.102,s-.235),(side*.081,s-.157),(side*.079,s-.077),(side*.069,s-.007)]
            result.append(stroke("Apron shoulder strap",[(x,front(x,z,.049),z) for x,z in points],
                                 .014,leather,depth=.32))
        panel("Apron tool pocket",[(waist-.125,-.098,.086),(waist-.043,-.102,.089)],
              trim,.068)
    if kind == "scarf":
        scarf = [(neck-.055,0,.012,.100,.072),(neck-.046,0,.024,.103,.079),
                 (neck-.028,0,.015,.098,.084),(neck-.023,0,.018,.099,.083),
                 (neck-.004,0,.012,.092,.077),(neck+.010,0,.012,.090,.073),
                 (neck+.026,0,.011,.079,.069)]
        result.append(loft("Layered beige scarf",scarf,trim,wave=.004))
        for side in (-1,1):
            points = [(side*.066,neck-.021),(side*.076,s-.137),(side*.09,s-.22),
                      (side*.087,s-.291-(.043 if side>0 else 0))]
            result.append(stroke("Folded scarf end",[(x,front(x,z,.053),z) for x,z in points],
                                 .030,trim,depth=.30))
    if custom:
        result.extend(custom(rig, body, id, materials))
    for side in "LR":
        shoulder, elbow, wrist = (bones[f"{bone}_{side}"].head_local for bone in ("UpperArm","LowerArm","Hand"))
        if kind == "tee":
            axis = (elbow-shoulder).normalized()
            center = elbow-axis*.034
            radius = (.051,.043)
        else:
            axis = (wrist-elbow).normalized()
            center = wrist-axis*.018
            radius = (.038 if not d.female else .033,.030)
        across = axis.cross(Vector((0,1,0))).normalized()
        normal = across.cross(axis)
        rows = [[center+t*axis+(radius[0]+flare)*cos(j*pi/12)*across+
                 (radius[1]+flare)*sin(j*pi/12)*normal for j in range(24)]
                for t,flare in [(-.025,.005),(-.014,.006),(.000,.004),(.008,.002)]]
        result.append(mesh("Rolled sleeve cuff", rows, lining if kind == "tee" else cloth, wrap=True))
        ankle = bones[f"Foot_{side}"].head_local
        x = ankle.x
        boot = [(.022,x,.040,.058,.116),(.028,x,.040,.062,.119),
                (.042,x,.039,.061,.117),(.059,x,.036,.056,.111),
                (.086,x,.004,.054,.080),(.112,x,-.018,.051,.070),
                (.151,x,-.025,.053,.061),(.177,x,-.022,.053,.063)]
        result.append(loft("Panelled leather boot",boot,leather,wave=.002))
        result.append(loft("Bevelled laminated outsole",boot[:3],materials["Sole"],wave=0))
        for z in (.101,.120,.139):
            yy = -.018+.073
            result.append(stroke("Boot crossing stitch", [(x-.025,yy,z),(x-.010,yy+.008,z+.005),
                                  (x+.011,yy+.009,z+.008),(x+.025,yy,z+.011)],
                                 .0028,lining,depth=.6))
    tailored = join(result,f"{id}_LayeredGarments")
    skin_transfer(tailored,body,rig)


def hairstyle(face, rig, id, materials, volume):
    d = DESIGNS[id]
    style = d.hair_style
    hair = materials["Hair"]
    points = [v.co for v in face.data.vertices]
    x0,x1 = min(p.x for p in points),max(p.x for p in points)
    y0,y1 = min(p.y for p in points),max(p.y for p in points)
    z0,z1 = min(p.z for p in points),max(p.z for p in points)
    center = Vector(((x0+x1)/2,(y0+y1)/2-.014,z0+.098))
    rx = (x1-x0)*.50
    ry = (y1-y0)*.60
    top = z1-center.z+.010
    fullness = 1 + max(-.025,min(.035,(volume-.75)*.04))

    def local(x,y,z):
        return center+Vector((x*rx*fullness,y*ry*fullness,z*top))

    def point(angle,x,z):
        return local(x*cos(angle),x*sin(angle),z)

    cap_rows = []
    for j in range(16):
        row=[]
        for i in range(72):
            a = i*2*pi/72
            end = 1.68-.76*max(0,sin(a))**.65+.43*max(0,-sin(a))
            b = .011+(end-.011)*j/15
            row.append(point(a,sin(b)*(1+.009*cos(a*15)),cos(b)))
        cap_rows.append(row)
    parts = [mesh("Sculpted fitted hairline",cap_rows,hair,wrap=True)]

    def lock(name, coords, width, normal):
        parts.append(stroke(name,coords,width,hair,normal=normal,depth=.52,tapered=True))

    turbulent = style in {"wild","spikes","messy"}
    for j in range(29):
        a = j*2*pi/29 + .09*sin(j*6.3)
        front = max(0,sin(a))
        tip = (.10+.25*sin(j*1.75)) if not turbulent else (.28+.29*sin(j*2.7))
        spread = 1.03+.07*sin(j*2.45)
        if style in {"elder","long"} and front < .65:
            tip = -.96-.31*cos(j*1.2)
            spread = 1.10+.15*sin(j*2.46)
        if style in {"beret","slick"}:
            tip, spread = .20+.17*sin(j*1.3), 1.01
        if front < .72 or turbulent:
            sweep = -.24 if style == "slick" else .33*sin(j*1.4)
            lock("Crown lock", [point(a-.4,.12,.93),point(a-.19,.68,.97),
                 point(a,.93,tip+.53),point(a+sweep,spread,tip)],.018 if turbulent else .015,
                 (cos(a),sin(a),.61))
    if turbulent:
        heights = {"wild":(.85,1.67), "messy":(.66,1.49), "spikes":(1.13,1.71)}
        lower, upper = heights[style]
        for j in range(17):
            a = 2*pi*j/17
            peak = lower+(upper-lower)*(sin(j*2.4)+1)/2
            lock("Lifted crown spike",[point(a-.07,.24,.81),point(a,.50,1.03),
                 point(a+.08,.77,peak-.03),point(a+.32+.15*sin(j),.94+.19*cos(j),peak)],
                 .019+.003*cos(j), (cos(a),sin(a),.46))
    for j in range(10 if style not in {"slick","beret"} else 8):
        x = (j-4.5)/4.7
        if style in {"slick","beret"}:
            lock("Brushed-back strand",[local(x*.70,1.01-.23*abs(x),.68+.13*sin(j*.31)),
                 local(x*.75-.19,.88,1.07),local(x*.91-.16,.19,1.09),
                 local(x*.97,-.72,.62+.09*sin(j))],.0105,(0,.55,.83))
            continue
        tip = {"fringe":-.13,"long":-.30,"elder":-.58,"messy":.14,"spikes":.15,"wild":.07}[style]
        tip += .21*sin(j*2.34)
        if style == "long":
            tip = -.51 if j in {4,8,9} else .27+.18*sin(j*2.13)
        if style == "elder":
            tip = -.58 if j in {0,1,8,9} else .42+.10*cos(j)
        if style == "fringe":
            tip = -.11+.14*sin(j*1.15) + .14*abs(x)
        offset = .22 if style == "long" else .12*sin(j*2.1)
        lock("Fringe",[local(x*.47-.12,.40,.94),local(x*.61-.23,.95,.83),
                       local(x+.07,1.05-.25*x*x,tip+.31),
                       local(x+offset,.99-.34*x*x,tip)],.015+.003*cos(j),(0,1,.23))
    if style in {"elder","long"}:
        for i in range(10):
            a = pi*.73+i*pi*.171
            h = -1.56-.28*sin(i*2.3) if style == "elder" else -1.03-.30*sin(i*2.3)
            lock("Loose shoulder lock",[point(a,.64,.72),point(a-.22,1.06,.23),
                 point(a-.10,1.14,-.73),point(a+.04,1.30+.13*cos(i),h)],.018,(cos(a),sin(a),.16))
    hair_object = join(parts,f"{id}_SculptedHair")
    rigid_skin(hair_object,rig,"Head")
    if style == "beret":
        rows=[]
        for i,(z,r) in enumerate([(.47,.88),(.52,.98),(.60,1.01),(.68,1.09),(.81,1.18),
                                  (.95,1.25),(1.07,1.19),(1.14,1.03),(1.19,.79),(1.21,.46),(1.22,.025)]):
            row=[]
            for j in range(68):
                a=2*pi*j/68
                row.append(local(.21+r*cos(a),.04+r*.99*sin(a),z-.13*cos(a)+.03*sin(3*a+i*.14)))
            rows.append(row)
        beret=mesh("Dominik_BlackWoolBeret",rows,materials["Sole"],wrap=True,cap=True)
        rigid_skin(beret,rig,"Head")
        piping=mesh("Beret woven band",rows[1:3],materials["Ink"],wrap=True)
        rigid_skin(piping,rig,"Head")
    if style == "long":
        center += Vector((-.059,ry*1.05,.089))
        outer,inner=[],[]
        for i in range(25):
            a=.96+i*4.57/24
            q=sin(pi*i/24)
            outer.append(center+Vector((.030*cos(a),.036,.034*sin(a))))
            inner.append(center+Vector((.030*cos(a)+.017*q,.035,.034*sin(a)*(.78+.22*(1-q)))))
        charm=mesh("Andromeda_CrescentHairOrnament",[outer,inner],materials["Sole"])
        charm.modifiers.new("Engraved crescent thickness","SOLIDIFY").thickness=.004
        rigid_skin(charm,rig,"Head")
    if id in {"caim","snape"}:
        beard_parts=[]
        beard=materials["Beard"]
        jaw_surface = on_body(face) if id == "caim" else None
        count = 31 if jaw_surface else 19
        for j in range(count):
            t=2*j/(count-1)-1
            a=abs(t)
            start=Vector((t*.077,y1-.059-.021*a,z0+.074+.028*a))
            end=Vector((t*.049,y1-.020-.034*a,z0+(.003 if id=="caim" else -.021)+a*.039))
            if id=="snape":
                start.x*=.64
                start.z-=.013
            controls=[start,start.lerp(end,.38)+Vector((0,.008,0)),end+Vector((0,.006,.024)),end]
            if jaw_surface:
                for point in controls:
                    point.y = max(point.y,jaw_surface(point.x,point.z,.004))
                controls[-1].y -= .002
            strand = materials["BeardSilver"] if jaw_surface and j%3 == 1 else beard
            beard_parts.append(stroke("Graying jaw lock",controls,.008 if jaw_surface else .006,
                                      strand,depth=.68,tapered=True))
        for side in (-1,1):
            controls=[(side*x,y1+yy,z0+z) for x,yy,z in
                      ((.004,-.008,.065),(.022,-.002,.064),(.037,-.006,.060),(.045,-.022,.067))]
            beard_parts.append(stroke("Tapered moustache",controls,.005,beard,depth=.76,tapered=True))
        whiskers=join(beard_parts,f"{id}_Beard")
        rigid_skin(whiskers,rig,"Head")
    return hair_object


def equipment(rig, id, materials):
    if id not in {"snape","musashi","mizu"}:
        return
    hand = rig.data.bones["Hand_R"].head_local
    wrist_axis=(hand-rig.data.bones["LowerArm_R"].head_local).normalized()
    center=hand+.076*wrist_axis+Vector((0,.011,0))
    offset=lambda x,y,z: center+Vector((x,y,z))
    trim, leather = materials["Trim"], materials["Leather"]
    parts=[]
    if id=="snape":
        controls=[offset(0,0,.067),offset(-.016,.013,-.14),offset(.021,-.006,-.61),offset(.014,0,-.955)]
        points=interpolate_bezier(*controls,28)
        widths=[.013+.012*exp(-(i/3.1)**2)+.004*sin(i*.71)**2 for i in range(len(points))]
        ivory = materials["Moon"]
        parts.append(strip("Femur shaft and flared joints",points,widths,ivory,depth=.80))
        for sign in (-1,1):
            top=[offset(sign*.030,0,.085),offset(sign*.024,.017,.092),
                 offset(sign*.011,.014,.051),offset(sign*.008,0,.033)]
            parts.append(stroke("Femur condyle",top,.016,ivory,depth=.84))
        parts.append(stroke("Cane grip wrap",[offset(0,0,-.08),offset(0,0,-.06),
                                                offset(0,0,-.035),offset(0,0,.013)],.020,leather,depth=.83))
    else:
        def blade(t, x,y):
            return offset(x+.122*t*t,y+.038*t,-.16-.70*t)

        facets=((-1,0),(0,.22),(1,0),(0,-.22))
        rows=[]
        for t,width in [(0,.025),(.11,.024),(.37,.022),(.62,.018),(.89,.014),(.97,.009),(1,.0006)]:
            rows.append([blade(t,width*x,width*y) for x,y in facets])
        blade_material=materials["Accent"] if id=="mizu" else materials["Steel"]
        parts.append(mesh("Unsheathed faceted blade",rows,blade_material,wrap=True,cap=True))
        for side in (-1,1):
            parts.append(stroke("Hamon along edge",[blade(t,side*w,.002) for t,w in
                                                  ((.01,.024),(.31,.023),(.68,.018),(.964,.009))],
                                .0017,materials["Steel"],depth=.75,tapered=True))
        z=center.z
        parts.append(loft("Oval tsuba",[(z-.162,center.x,center.y,.046,.035),
                                        (z-.148,center.x,center.y,.047,.036)],trim,cap=True,steps=28,wave=.0006))
        points=[offset(0,0,-.147),offset(0,-.003,-.042),offset(0,-.007,.048),offset(0,-.012,.090)]
        parts.append(stroke("Wrapped katana handle",points,.016,leather,depth=.81))
        for i in range(7):
            z0=-.131+i*.030
            controls=[offset(-.011,-.003,z0),offset(-.007,.018,z0+.002),
                      offset(.008,.017,z0+.010),offset(.012,-.001,z0+.012)]
            parts.append(stroke("Braided handle winding",controls,.0035,trim,depth=.7))
    obj=join(parts,{"snape":"snape_BoneCane","musashi":"musashi_UnsheathedKatana","mizu":"mizu_Mizurehai"}[id])
    rigid_skin(obj,rig,"Hand_R")


def reconstruction_ratio(path):
    import json
    import struct

    with path.open("rb") as source:
        size = struct.unpack("<5I", source.read(20))[3]
        gltf = json.loads(source.read(size))
    index=gltf["meshes"][0]["primitives"][0]["attributes"]["POSITION"]
    limit=gltf["accessors"][index]
    dx,dy,dz=(b-a for a,b in zip(limit["min"],limit["max"]))
    return dx/max(dy,dz,1e-6)


def model(id,args, *, design=None, custom_garments=None, custom_hair=None, custom_props=None):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    d=design or DESIGNS[id]
    directory=args.textures/id
    texture=lambda name: image_map(directory,name)
    materials={name:ink_material(f"VAT_{name.lower()}_{id}",image=texture(name))
               for name in ("Cloth","Lining","Trousers","Leather","Hair")}
    materials["Face"]=ink_material("VAT_face",image=texture("Face"),sdf=texture("FaceSDF"))
    for name,color in {"Skin":d.skin,"Trim":d.trim,"Sole":"211e2a","Ink":"221b27",
                       "Moon":"d1be98","Steel":"bec7d4","Beard":"7d6d65" if id=="caim" else "8a7c7e",
                       "BeardSilver":"a29389",
                       "Accent":"583c76" if id=="dominik" else "479fbb"}.items():
        materials[name]=ink_material(f"VAT_{name.lower()}_{id}",shade(color))
    palette=Path(d.reference).stem
    base=args.base/f"Base_{'Female' if d.female else 'Male'}.glb"
    rig,face,body=setup_base(base,id,(.363,1.00) if d.female else (.385,1.09),
                             (.259,1.105) if d.female else (.288,1.201))
    for obj in list(bpy.context.scene.objects):
        if obj not in (rig,face,body):
            bpy.data.objects.remove(obj,do_unlink=True)
    styled_face(face,id,materials,directory,d)
    dress_surface(body,rig,d,materials,id)
    garments(rig,body,id,materials,d,custom_garments)
    volume=reconstruction_ratio(args.volumes/f"{palette}.glb")
    hair=custom_hair(face,rig,id,materials,volume) if custom_hair else hairstyle(face,rig,id,materials,volume)
    (custom_props or equipment)(rig,id,materials)
    materials["Ink"].use_backface_culling=True
    hull=outline(hair,materials["Ink"],.00103)
    rig.rotation_mode="XYZ"
    rig.rotation_euler.z=pi
    bpy.context.view_layer.update()
    rig=bind_master(rig,args.master)
    rig.name="VAT_Humanoid"
    meshes=[item for item in rig.children if item.type=="MESH" and item!=hull]
    for image in bpy.data.images:
        if image.source=="FILE" and not image.packed_file:
            image.pack()
    rig.data.pose_position="REST"
    path=args.models/f"{id}.fbx"
    export_fbx(path,(rig,*meshes))
    content=MASTER_META.read_text()
    guid=uuid5(NAMESPACE_URL,"vat-unity:campaign-humanoid:"+id).hex
    lines=content.splitlines()
    lines[1]=f"guid: {guid}"
    path.with_suffix(".fbx.meta").write_text("\n".join(lines)+"\n")
    rig.data.pose_position="POSE"
    inverse = rig.matrix_world.inverted().to_quaternion()
    for side, sign in (("L",1),("R",-1)):
        upper = rig.pose.bones[f"UpperArm_{side}"]
        frame = upper.matrix.to_quaternion().inverted()
        upper.rotation_quaternion @= Quaternion(frame @ (inverse @ Vector((0,sign,0))), radians(31))
        bpy.context.view_layer.update()
        lower = rig.pose.bones[f"LowerArm_{side}"]
        frame = lower.matrix.to_quaternion().inverted()
        lower.rotation_quaternion @= Quaternion(frame @ (inverse @ Vector((sign,0,0))), radians(8))
        bpy.context.view_layer.update()
    if id=="snape":
        for name, angle in [("Spine",.17),("Chest",.11),("UpperChest",.066),("Neck",-.15),("Head",-.10)]:
            bone=rig.pose.bones[name]
            axis=bone.matrix.to_quaternion().inverted()@Vector((1,0,0))
            bone.rotation_mode="QUATERNION"
            bone.rotation_quaternion=Quaternion(axis,angle)
            bpy.context.view_layer.update()
    bpy.ops.wm.save_as_mainfile(filepath=str(args.blends/f"{id}.blend"))


def build(designs, **options):
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--character",action="append",choices=designs)
    parser.add_argument("--blends",type=Path,required=True)
    parser.add_argument("--volumes",type=Path,required=True)
    parser.add_argument("--base",type=Path,default=CACHE/"anime_base")
    parser.add_argument("--master",type=Path,default=MASTER)
    parser.add_argument("--models",type=Path,default=MODELS/"Campaign/Humanoids")
    parser.add_argument("--textures",type=Path,default=TEXTURES/"Campaign")
    args=parser.parse_args(sys.argv[sys.argv.index("--")+1:] if "--" in sys.argv else [])
    args.blends.mkdir(parents=True,exist_ok=True)
    args.models.mkdir(parents=True,exist_ok=True)
    metadata(args.models.parent.with_suffix(".meta"),folder=True)
    metadata(args.models.with_suffix(".meta"),folder=True)
    for id in args.character or designs:
        model(id,args,design=designs[id],**options)


if __name__=="__main__":
    build(DESIGNS)
