"""Generate the three VAT character art drafts and their fantasy accessories in Blender 3.0+.

blender -b --python-exit-code 1 --python Tools/blender/generate_trio_models.py -- [--output DIR] [--preview DIR]
"""
import argparse
from math import cos, exp, pi, sin
from pathlib import Path
import sys

import bmesh
import bpy
from mathutils import Vector


PALETTE = {
    "skin": "e5ab87", "skin-shadow": "ae6c5a", "lip": "91584f", "eye-white": "fff3e3",
    "ink": "1c171b", "eye-light": "ffffff", "gold": "dca147", "violet": "a574e8",
    "shirt": "dedfe2", "shirt-shadow": "aab3bc", "coal": "212630", "coal-edge": "394152",
    "dark-blue": "222d44", "navy": "344766", "navy-edge": "4b5d79", "silver": "aab4c3",
    "steel": "d0dbe3", "steel-edge": "eefaff", "brass": "a28a52", "leather": "232124",
    "sole": "151519", "rubber": "303033", "red": "a12833", "wrap": "d4d2c8",
    "wrap-shadow": "a8a9a0", "green": "263e36", "green-edge": "415750", "green-steel": "588a6a",
    "ivory": "e4e1d6", "ivory-shadow": "aaa99e", "hair-blue": "161d2c", "hair-blue-light": "2a374e",
    "hair-dark": "222020", "hair-dark-light": "403a3a", "hair-white": "d4dfef", "hair-white-light": "eef4ff",
    "face": "ffffff", "iris": "ffffff",
}
PROFILES = {
    "Shinkai": (.175, .125, "gold", "hair-blue", "hair-blue-light"),
    "Thomas": (.190, .139, "gold", "hair-white", "hair-white-light"),
    "Mikhail": (.206, .152, "violet", "hair-dark", "hair-dark-light"),
}
SEGMENTS = 20
MATERIALS = {}
CLOTH = {"coal", "coal-edge", "shirt", "shirt-shadow", "navy", "navy-edge", "dark-blue", "ivory",
         "ivory-shadow", "green", "green-edge", "wrap", "wrap-shadow", "leather"}
TEXTURES = Path(__file__).resolve().parents[2] / "Assets/_Project/Art/Textures/Characters"
CHARACTER = None


def reset(character=None):
    global CHARACTER
    CHARACTER = character
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.context.scene.unit_settings.system = "METRIC"
    MATERIALS.clear()


def material(name):
    if name not in MATERIALS:
        values = bytes.fromhex(PALETTE[name])
        rgb = tuple((v / 255 / 12.92 if v < 11 else ((v / 255 + .055) / 1.055) ** 2.4) for v in values)
        mat = bpy.data.materials.new(("VAT_" if CHARACTER else "VAT/") + name)
        mat.diffuse_color = (*rgb, 1)
        mat.use_nodes = True
        shader = mat.node_tree.nodes.get("Principled BSDF")
        shader.inputs["Base Color"].default_value = mat.diffuse_color
        shader.inputs["Roughness"].default_value = .34 if name in {"steel", "silver", "brass", "green-steel", "steel-edge"} else .65
        if CHARACTER:
            texture = {"face": "Face", "iris": "Iris"}.get(name)
            if name.startswith("hair-"):
                texture = "Hair"
            elif name in CLOTH:
                texture = "Cloth"
            if texture:
                nodes, links = mat.node_tree.nodes, mat.node_tree.links
                albedo = nodes.new("ShaderNodeTexImage")
                albedo.image = bpy.data.images.load(str(TEXTURES / CHARACTER / (texture + ".png")), check_existing=True)
                if texture in {"Face", "Iris"}:
                    links.new(albedo.outputs["Color"], shader.inputs["Base Color"])
                else:
                    mix = nodes.new("ShaderNodeMixRGB")
                    mix.blend_type = "MULTIPLY"
                    mix.inputs[0].default_value = 1
                    mix.inputs[2].default_value = mat.diffuse_color
                    links.new(albedo.outputs["Color"], mix.inputs[1])
                    links.new(mix.outputs[0], shader.inputs["Base Color"])
                if texture == "Cloth":
                    image = nodes.new("ShaderNodeTexImage")
                    image.image = bpy.data.images.load(str(TEXTURES / CHARACTER / "ClothNormal.png"), check_existing=True)
                    image.image.colorspace_settings.name = "Non-Color"
                    bump = nodes.new("ShaderNodeNormalMap")
                    bump.inputs["Strength"].default_value = .3
                    links.new(image.outputs["Color"], bump.inputs["Color"])
                    links.new(bump.outputs["Normal"], shader.inputs["Normal"])
        MATERIALS[name] = mat
    return MATERIALS[name]


def mesh(name, vertices, faces, color, rig=None, weights=None, smooth=True, uv_faces=None):
    data = bpy.data.meshes.new(name)
    data.from_pydata(vertices, [], faces)
    editable = bmesh.new()
    editable.from_mesh(data)
    bmesh.ops.recalc_face_normals(editable, faces=list(editable.faces))
    editable.to_mesh(data)
    editable.free()
    data.update()
    obj = bpy.data.objects.new(name, data)
    bpy.context.collection.objects.link(obj)
    data.materials.append(material(color))
    for face in data.polygons:
        face.use_smooth = smooth
    if uv_faces:
        uv = data.uv_layers.new(name="UVMap")
        for polygon, coords in zip(data.polygons, uv_faces):
            # BMesh can reverse the loop order when fixing normals.
            by_vertex = dict(zip(faces[polygon.index], coords))
            for loop in polygon.loop_indices:
                uv.data[loop].uv = by_vertex[data.loops[loop].vertex_index]
    else:
        bpy.context.view_layer.objects.active = obj
        obj.select_set(True)
        bpy.ops.object.mode_set(mode="EDIT")
        bpy.ops.mesh.select_all(action="SELECT")
        bpy.ops.uv.smart_project(island_margin=.03)
        bpy.ops.object.mode_set(mode="OBJECT")
        obj.select_set(False)
    if rig is not None:
        if isinstance(weights, str):
            weights = [{weights: 1.0}] * len(vertices)
        groups = {}
        for index, influence in enumerate(weights):
            for bone, value in influence.items():
                if bone not in groups:
                    groups[bone] = obj.vertex_groups.new(name=bone)
                groups[bone].add([index], value, "REPLACE")
        obj.parent = rig
        modifier = obj.modifiers.new("Deformação VAT", "ARMATURE")
        modifier.object = rig
    return obj


def cubic(a, b, c, d, t):
    return b + .5*t*(c-a + t*(2*a-5*b+4*c-d + t*(3*b-a-3*c+d)))


def refine(rows, weights, cuts):
    if cuts == 1:
        return rows, weights
    rows = [tuple(Vector(v) if i < 3 else v for i, v in enumerate(row)) for row in rows]
    dense, skin = [], []
    for i in range(len(rows)-1):
        a, b, c, d = rows[max(0,i-1)], rows[i], rows[i+1], rows[min(len(rows)-1,i+2)]
        for j in range(cuts):
            t = j/cuts
            row = [cubic(*values, t) for values in zip(a,b,c,d)]
            dense.append((*row[:3], max(.00012,row[3]), max(.00012,row[4])))
            if isinstance(weights, list):
                lo, hi = weights[i], weights[i+1]
                skin.append({bone: value for bone in lo.keys() | hi.keys()
                             if (value := lo.get(bone,0)*(1-t)+hi.get(bone,0)*t) > .00001})
    return dense + [rows[-1]], (skin+[weights[-1]] if isinstance(weights, list) else weights)


def rings(name, rows, color, rig=None, weights=None, segments=SEGMENTS, angular=(0, 2*pi),
          cap=True, wave=0, smooth=True, cuts=1, relief=None):
    rows, weights = refine(rows, weights, cuts)
    full = angular == (0, 2*pi)
    vertices, faces, uvs = [], [], []
    for row, (center, a, b, rx, ry) in enumerate(rows):
        t = row/(len(rows)-1)
        for i in range(segments):
            angle = angular[0] + (angular[1] - angular[0]) * i / (segments if full else segments - 1)
            r = 1 + wave * (cos(5*angle + 2.1*t) + .43*cos(9*angle - 3.3*t))
            point = Vector(center) + Vector(a)*(r*rx*cos(angle)) + Vector(b)*(r*ry*sin(angle))
            vertices.append(point if relief is None else relief(point, angle, t))
    for row in range(len(rows)-1):
        for i in range(segments if full else segments-1):
            j = (i+1) % segments
            faces.append((row*segments+i, row*segments+j, (row+1)*segments+j, (row+1)*segments+i))
            u0, u1 = i/(segments if full else segments-1), (i+1)/(segments if full else segments-1)
            v0, v1 = row/(len(rows)-1), (row+1)/(len(rows)-1)
            if cap and full:
                v0, v1 = v0*.70, v1*.70
            uvs.append(((u0,v0),(u1,v0),(u1,v1),(u0,v1)))
    if full and cap:
        for row, cx in ((0, .25), (len(rows)-1, .75)):
            ring = range(row*segments,(row+1)*segments)
            faces.append(tuple(ring))
            uvs.append(tuple((cx+.13*cos(2*pi*i/segments), .85+.13*sin(2*pi*i/segments)) for i in range(segments)))
    if isinstance(weights, list):
        weights = [w for w in weights for _ in range(segments)]
    return mesh(name, vertices, faces, color, rig, weights, smooth, uvs)


def horizontal(name, profile, color, rig, weights, **options):
    rows = [((x,y,z),(1,0,0),(0,1,0),rx,ry) for z,x,y,rx,ry in profile]
    return rings(name, rows, color, rig, weights, **options)


def hem(obj, thickness):
    modifier = obj.modifiers.new("Espessura do tecido", "SOLIDIFY")
    modifier.thickness = thickness
    bpy.context.view_layer.objects.active = obj
    bpy.ops.object.modifier_move_up(modifier=modifier.name)
    surface_faces = len(obj.data.polygons)
    bpy.ops.object.modifier_apply(modifier=modifier.name)
    uv = obj.data.uv_layers.active.data
    for polygon in list(obj.data.polygons)[2*surface_faces:]:
        loops = polygon.loop_indices
        length = max(.008, min(.45, polygon.area / thickness))
        for loop, coordinate in zip(loops, ((0,.95),(length,.95),(length,.966),(0,.966))):
            uv[loop].uv = coordinate
    return obj


def tube(name, path, color, rig=None, weights=None, segments=12, wave=0, cuts=1):
    points = [Vector(row[0]) for row in path]
    rows = []
    for i, (_, rx, ry) in enumerate(path):
        axis = (points[min(i+1,len(path)-1)] - points[max(i-1,0)]).normalized()
        cross = Vector((0,1,0)).cross(axis)
        if cross.length < .01:
            cross = Vector((1,0,0)).cross(axis)
        cross.normalize()
        rows.append((points[i], cross, axis.cross(cross), rx, ry))
    return rings(name, rows, color, rig, weights, segments=segments, wave=wave, cuts=cuts)


def line(name, pts, width, color, rig=None, bone=None):
    return tube(name, [(p,width,width) for p in pts], color, rig, bone, segments=6)


def ellipsoid(name, center, size, color, rig=None, bone=None, sides=20, steps=10):
    x,y,z = center
    rx,ry,rz = size
    profile = [(z+rz*sin(a),x,y,max(.00012,rx*cos(a)),max(.00012,ry*cos(a)))
               for a in (-pi/2+pi*i/steps for i in range(steps+1))]
    return horizontal(name, profile, color, rig, bone, segments=sides)


def plate(name, points, color, rig, bone, thickness=.003):
    n = len(points)
    faces = [tuple(range(n)),tuple(range(n,2*n))]
    faces += [(i,(i+1)%n,(i+1)%n+n,i+n) for i in range(n)]
    return mesh(name, points+[(x,y+thickness,z) for x,y,z in points], faces, color, rig, bone, False)


def rig_for(name, width):
    arm = bpy.data.armatures.new(name+" Skeleton")
    rig = bpy.data.objects.new(name+"_Rig", arm)
    bpy.context.collection.objects.link(rig)
    bpy.context.view_layer.objects.active = rig
    rig.select_set(True)
    bpy.ops.object.mode_set(mode="EDIT")
    def bone(id, a, b, parent=None, deform=True):
        edit = arm.edit_bones.new(id)
        edit.head, edit.tail, edit.use_deform = a, b, deform
        if parent:
            edit.parent = arm.edit_bones[parent]
            edit.use_connect = (edit.parent.tail-edit.head).length < .0001
    bone("Hips",(0,0,.89),(0,0,1.02))
    bone("Spine",(0,0,1.02),(0,0,1.19),"Hips")
    bone("Chest",(0,0,1.19),(0,0,1.43),"Spine")
    bone("Neck",(0,0,1.43),(0,0,1.53),"Chest")
    bone("Head",(0,0,1.53),(0,0,1.77),"Neck")
    bone("WeaponSheath",(width*.74,.025,.97),(width*.88,.025,.87),"Hips",False)
    landmarks = {}
    for side, sign in (("L",1),("R",-1)):
        upper = Vector((sign*width,0,1.40))
        elbow = Vector((sign*(width+.175),.005,1.25))
        wrist = Vector((sign*(width+.321),-.022,1.115))
        knuckles = wrist+Vector((sign*.048,-.002,-.048))
        hip = Vector((sign*width*.51,0,.93))
        knee = Vector((sign*(width*.55+.015),-.017,.53))
        ankle = Vector((sign*(width*.62+.017),.005,.124))
        toe = Vector((ankle.x,-.113,.056))
        for id,a,b,p in [
            ("Shoulder",(0,0,1.40),upper,"Chest"), ("UpperArm",upper,elbow,"Shoulder."+side),
            ("LowerArm",elbow,wrist,"UpperArm."+side), ("Hand",wrist,knuckles,"LowerArm."+side),
            ("UpperLeg",hip,knee,"Hips"), ("LowerLeg",knee,ankle,"UpperLeg."+side),
            ("Foot",ankle,toe,"LowerLeg."+side), ("Toe",toe,(toe.x,-.166,.056),"Foot."+side),
            ("WeaponMount",knuckles,knuckles+Vector((0,-.075,0)),"Hand."+side),
        ]:
            bone(id+"."+side,a,b,p,id!="WeaponMount")
        landmarks[side] = (sign,upper,elbow,wrist,knuckles,hip,knee,ankle)
    bpy.ops.object.mode_set(mode="OBJECT")
    rig.select_set(False)
    return rig,landmarks


def body_weights(z):
    if z < 1.02:
        return {"Hips":1.0}
    if z < 1.19:
        t=(z-1.02)/.17
        return {"Hips":1-t,"Spine":t}
    t=min((z-1.19)/.18,1)
    return {"Spine":1-t,"Chest":t}


def torso(name, width, depth, rig):
    green = name == "Mikhail"
    thomas = name == "Thomas"
    outline = [(.87,.90,.78),(.94,1.00,.94),(1.00,.83,.91),(1.08,.82,.90),
               (1.17,.92,.97),(1.27,.99,1.03),(1.36,1.07,1.03),(1.405,1.06,.86),
               (1.445,.62,.67),(1.463,.36,.49)]
    profile = [(z,0,.008,width*w,depth*d) for z,w,d in outline]
    def layer(label, pr, color, **options):
        return horizontal(label, pr, color, rig, [body_weights(row[0]) for row in pr], cuts=2, segments=28, **options)
    if thomas:
        layer("Casaca de academia",profile[1:],"navy",wave=.026)
        layer("Bascos da casaca",[(z,0,0,width*w,depth*d) for z,w,d in
              [(.82,1.02,.89),(.85,1.05,.94),(.92,.92,.94),(1.00,.84,.91)]],"dark-blue",wave=.045)
        for s in (-1,1):
            for back in (-1,1):
                line("Vivo da casaca", [(s*.129,back*.091,.836),(s*.105,back*.115,.93),
                     (s*.094,back*.124,1.025)],.003,"silver",rig,"Hips")
                line("Vivo do peito",[(s*.095,back*.122,1.038),(s*.115,back*.125,1.19),
                     (s*.126,back*.119,1.34),(s*.166,back*.088,1.398)],.003,"silver",rig,"Chest")
            line("Vivo das costas",[(0,.137,1.323),(s*.113,.120,1.323),(s*.175,.060,1.397)],.0025,"silver",rig,"Chest")
        line("Fecho frontal",[(0,-.133,.835),(0,-.146,1.10),(0,-.149,1.32),(0,-.118,1.42)],.004,"silver",rig,"Chest")
        border=[(0,-.150,1.357),(.061,-.137,1.267),(0,-.153,1.169),(-.061,-.137,1.267),(0,-.150,1.357)]
        line("Emblema geométrico",border,.005,"silver",rig,"Chest")
        line("Travessa do emblema",[(-.055,-.141,1.267),(0,-.157,1.267),(.055,-.141,1.267)],.0035,"silver",rig,"Chest")
        line("Cordão do pingente",[(.04,-.096,1.492),(.055,-.123,1.412),(.075,-.139,1.363)],.002,"silver",rig,"Chest")
        tube("Pingente cilíndrico",[((.075,-.141,1.367),.005,.005),((.083,-.144,1.342),.005,.005)],"red",rig,"Chest")
        plate("Distintivo da Academia",[(.08,-.126,1.30),(.12,-.113,1.297),(.115,-.119,1.27),
              (.099,-.130,1.259),(.081,-.133,1.273)],"silver",rig,"Chest")
    else:
        open_angle = (-.99, pi+.99) if green else (-1.15,pi+1.15)
        layer("Pele e tronco" if green else "Camisa branca",[(z,x,y,rx*.935,ry*.956) for z,x,y,rx,ry in profile[1:]],
              "skin" if green else "shirt",wave=.025)
        hem(layer("Uniforme verde" if green else "Casaco preto aberto",
            [(z,x,y,rx*1.027,ry*1.04) for z,x,y,rx,ry in profile[1:]],
            "green" if green else "coal",angular=open_angle,cap=False,wave=.053), .0025)
        for s in (-1,1):
            if green:
                line("Vivo da lapela verde",[(s*.041,-.064,1.492),(s*.051,-.097,1.414),
                      (s*.083,-.129,1.245),(s*.080,-.135,1.106),(s*.058,-.144,1.017)],.0085,"green-edge",rig,"Chest")
                line("Contorno muscular",[(0,-.146,1.174),(s*.039,-.150,1.157),(s*.067,-.142,1.176)],.003,"skin-shadow",rig,"Chest")
                line("Linha peitoral",[(0,-.148,1.249),(s*.043,-.150,1.263),(s*.078,-.138,1.279)],.0035,"skin-shadow",rig,"Chest")
                for z in (1.218,1.196,1.129,1.107):
                    line("Marcas do torso",[(s*.005,-.146,z+.019),(s*.026,-.151,z+.007),(s*.055,-.142,z)],.0025,"skin-shadow",rig,"Chest")
            else:
                plate("Lapela escura",[(s*.049,-.074,1.489),(s*.091,-.067,1.500),(s*.105,-.108,1.404),
                      (s*.074,-.121,1.368),(s*.055,-.128,1.293),(s*.040,-.130,1.255)],
                      "coal",rig,"Chest")
                plate("Colarinho da camisa",[(s*.035,-.061,1.477),(s*.057,-.089,1.449),
                      (s*.037,-.111,1.412),(s*.005,-.123,1.434)],"shirt-shadow",rig,"Chest")
        if green:
            layer("Haori marfim",[(z,x,y,rx*1.09,ry*1.11) for z,x,y,rx,ry in profile[2:]],
                  "ivory",angular=(-.62,pi+.62),cap=False,wave=.025)
            plate("Brasão dorsal", [(-.082,.142,1.208),(0,.164,1.272),(.082,.142,1.208),
                  (.050,.156,1.177),(0,.165,1.167),(-.050,.156,1.177)],"ivory-shadow",rig,"Chest")
        else:
            layer("Cauda aberta do casaco",[(.71,0,.027,width*1.12,depth*.96),(.75,0,.026,width*1.10,depth),
                  (.84,0,.023,width*1.08,depth),(.94,0,.008,width,depth*.96)],
                  "coal",angular=(-.90,pi+.90),cap=False,wave=.055)
            for z in (1.088,1.15,1.219,1.276,1.35):
                ellipsoid("Botão de camisa",(0,-depth*1.01,z),(.004,.0025,.005),"silver",rig,"Chest",12,6)
    collar = "dark-blue" if thomas else ("green" if green else "coal")
    horizontal("Gola alta",[(1.42,0,0,.072,.063),(1.463,0,0,.070,.061),
        (1.504 if not thomas else 1.490,0,.008,.063,.057)],collar,rig,"Chest",
        angular=(0,2*pi) if thomas else (-.97,pi+.97),cap=False)
    if thomas:
        line("Friso do colarinho",[(.062*cos(a),.061*sin(a),1.49) for a in
             [-pi/2+2*pi*i/24 for i in range(25)]],.0027,"silver",rig,"Chest")
    horizontal("Cinto",[(.957,0,0,width*.944,depth*.936),(.966,0,0,width*.952,depth*.955),
        (.999,0,0,width*.926,depth*.948),(1.004,0,0,width*.911,depth*.930)],
        "wrap" if green else "leather", rig,"Hips",wave=.016)
    if thomas:
        ellipsoid("Fivela oval",(0,-depth*.984,.980),(.037,.010,.024),"silver",rig,"Hips")
        ellipsoid("Miolo da fivela",(0,-depth*1.037,.980),(.028,.006,.016),"navy-edge",rig,"Hips")
    else:
        for z in (.963,.994):
            line("Travessa da fivela",[(-.027,-depth*.995,z),(.027,-depth*.995,z)],.0035,"silver",rig,"Hips")
        for x in (-.027,.027):
            line("Moldura da fivela",[(x,-depth*.995,.963),(x,-depth*.995,.994)],.0035,"silver",rig,"Hips")
        line("Pino da fivela",[(-.024,-depth*1.015,.981),(.013,-depth*1.015,.981)],.002,"silver",rig,"Hips")
    for i in range(5):
        ellipsoid("Ilhó do cinto",(.036+i*.009,-depth*.951,.981),(.0026,.0018,.0026),"silver",rig,"Hips",10,5)

def blend(a, b, t):
    return {a: 1-t, b: t}


def arm_and_hand(name, rig, side, points):
    s, shoulder, elbow, wrist, knuckle, _, _, _ = points
    upper, lower, hand = ("UpperArm."+side, "LowerArm."+side, "Hand."+side)
    green = name == "Mikhail"
    thomas = name == "Thomas"
    cuff = wrist.lerp(elbow, .27 if green else .10)
    shape = [(shoulder.lerp(elbow,-.28),.039,.061),(shoulder.lerp(elbow,-.08),.064,.071),
             (shoulder.lerp(elbow,.34),.064,.066),(shoulder.lerp(elbow,.75),.050,.057),
             (elbow,.048,.053),(elbow.lerp(cuff,.32),.044,.049),
             (elbow.lerp(cuff,.74),.040,.046),(cuff,.037,.040)]
    if green:
        shape = [(p, r*(1+.85*i/7), t*(1+.85*i/7)) for i,(p,r,t) in enumerate(shape)]
    tube("Manga "+side,shape,"ivory" if green else ("navy" if thomas else "coal"),rig,
         [blend("Chest",upper,.34),blend("Chest",upper,.83),{upper:1},{upper:1},
          blend(upper,lower,.5),{lower:1},{lower:1},{lower:1}],segments=28,wave=.064,cuts=2)
    edge=shape[-1][1:]
    cuff_color = "ivory-shadow" if green else "navy-edge" if thomas else "coal-edge"
    cuff_edge = cuff.lerp(wrist,.08)
    tube("Punho da manga "+side,[(cuff.lerp(elbow,.11),edge[0]*1.12,edge[1]*1.12),
         (cuff,edge[0]*1.12,edge[1]*1.12),(cuff_edge,edge[0]*1.02,edge[1]*1.02)],
         cuff_color,rig,lower,segments=28)
    if not green:
        end=cuff.lerp(wrist,.29)
        tube("Friso do punho "+side,[(cuff_edge,edge[0]*.86,edge[1]*.86),(end,.033,.032)],
             "silver" if thomas else "shirt",rig,lower,segments=24)
    tube("Antebraço "+side,[(cuff.lerp(elbow,.1),.030,.029),(cuff.lerp(wrist,.45),.027,.023),
         (wrist,.024,.018)],"skin",rig,[{lower:1},{lower:1},blend(lower,hand,.50)])
    line("Costura da manga "+side,[(p.x,p.y-r*.9,p.z) for p,r,_ in shape[2:]],.0026,
         "ivory-shadow" if green else ("navy-edge" if thomas else "coal-edge"),rig,upper)
    forward=(knuckle-wrist).normalized()
    across=Vector((s,0,1)).normalized()
    palm=wrist.lerp(knuckle,.60)
    tube("Palma "+side,[(wrist,.023,.017),(palm,.035,.019),(knuckle,.034,.015),
         (knuckle+forward*.008,.029,.012)],"skin",rig,[blend(lower,hand,.45),{hand:1},{hand:1},{hand:1}])
    for i,length in enumerate((.038,.047,.043,.031)):
        start=knuckle+across*((i-1.5)*.016)
        tube("Dedo "+side,[(start,.008,.008),(start+forward*length*.46,.0077,.0067),
             (start+forward*length*.83+Vector((0,.006,0)),.0064,.0054),
             (start+forward*length+Vector((0,.010,0)),.0036,.0034)],"skin",rig,hand,segments=10)
    thumb=palm-across*.026
    tube("Polegar "+side,[(thumb,.010,.009),(thumb-across*.018+forward*.019,.009,.007),
         (thumb-across*.017+forward*.038,.005,.004)],"skin",rig,hand,segments=10)


def legs_and_boots(name, rig, side, points):
    s, _, _, _, _, hip, knee, ankle = points
    upper, lower, foot, toe = ("UpperLeg."+side,"LowerLeg."+side,"Foot."+side,"Toe."+side)
    green, thomas = name=="Mikhail", name=="Thomas"
    cloth = "green" if green else "dark-blue" if thomas else "leather"
    cuff = .299 if green else .26 if thomas else .215
    shape = [(.94,hip.x*.89,.002,.105,.104),(.887,hip.x*.99,.006,.102,.107),
             (.81,hip.x*1.05,.004,.089,.092),(.70,hip.x*1.09,-.003,.074,.079),
             (.58,knee.x,-.016,.068,.072),(.535,knee.x,-.016,.067,.067),
             (.48,knee.x*1.03,-.005,.064,.064),(.35,ankle.x,.007,.061,.061),
             (cuff,ankle.x,.005,.049,.051)]
    if green:
        shape = [(z,x+s*.008,y,r*t,q*t) for (z,x,y,r,q),t in zip(shape,(1.01,1.15,1.25,1.49,1.66,1.70,1.83,1.67,1.07))]
    shape.reverse()
    horizontal("Pernas com pregas "+side,shape,cloth,rig,[{lower:1} if z<.5 else
        blend(lower,upper,max(0,min(1,(z-.50)/.13))) if z<.63 else
        blend(upper,"Hips",.40 if z>.90 else .12 if z>.81 else 0)
        for z,*_ in shape],segments=36,wave=.103 if green else .065,cuts=2)
    for off in (-1,1):
        crease=[(x+off*rx*.46,y-ry*.91,z) for z,x,y,rx,ry in shape[1:5]]
        line("Prega frontal "+side,crease,.0028,"green-edge" if green else ("navy-edge" if thomas else "rubber"),rig,lower)
    x=ankle.x
    shoe = "green" if green else "sole"
    horizontal("Sola anatomica "+side,[(.016,x,-.058,.059,.119),(.020,x,-.061,.065,.120),
        (.035,x,-.062,.064,.118),(.044,x,-.060,.056,.113)],"rubber",rig,
        [{foot:.80,toe:.20}]*4,segments=24,wave=.02)
    horizontal("Cabedal "+side,[(.038,x,-.059,.061,.114),(.062,x,-.053,.061,.113),
        (.078,x,-.045,.054,.100),(.098,x,-.026,.050,.073),(.125,x,.004,.048,.044)],shoe,rig,
        [{foot:.80,toe:.20},{foot:.90,toe:.10},{foot:1},{foot:1},blend(foot,lower,.37)],segments=24)
    if green:
        horizontal("Perneira de kyahan "+side,[(.089,x,.002,.048,.045),(.145,x,.005,.049,.048),
            (.20,x,.007,.053,.052),(.26,x,.006,.063,.059),(.303,x,.003,.064,.061)],"wrap",rig,
            [blend(foot,lower,.45),blend(foot,lower,.81),{lower:1},{lower:1},{lower:1}],wave=.015)
        for i in range(5):
            z=.125+.034*i
            radius=.050+i*.003
            for direction in (-1,1):
                line("Volta de faixa "+side,[(x+radius*cos(a),.004+radius*sin(a),z+direction*.012*cos(a))
                    for a in [-pi/2+2*pi*j/24 for j in range(25)]],.0026,"wrap-shadow",rig,lower)
        for sign in (-1,1):
            line("Tira da sandália "+side,[(x+sign*.042,-.041,.085),(x+sign*.025,-.086,.086),
                 (x+s*.016,-.145,.077)],.006,"green-edge",rig,foot)
    else:
        boot=.308 if thomas else .217
        horizontal("Cano da bota "+side,[(.092,x,.002,.049,.048),(.135,x,.003,.047,.049),
            (boot-.073,x,.004,.052,.053),(boot-.015,x,.006,.055,.054),(boot,x,.007,.055,.054)],
            "leather" if thomas else "sole",rig,[{foot:1},blend(foot,lower,.73),{lower:1},{lower:1},{lower:1}],wave=.037)
        for off in (0,.017):
            line("Debrum da boca da bota "+side,[(x+.055*cos(a),.007+.055*sin(a),boot-off)
                 for a in [2*pi*j/20 for j in range(21)]],.0028,"rubber",rig,lower)
        for i in range(5):
            z=.119+i*(.027 if thomas else .017)
            if thomas:
                for off in (-1,1):
                    line("Costura vertical da bota "+side,[(x+off*.028,-.044,z),(x+off*.028,-.044,z+.016)],
                         .0025,"navy-edge",rig,lower)
            else:
                line("Cadarço cruzado "+side,[(x-.023,-.050,z),(x+.022,-.051,z+.013)],.0021,"coal-edge",rig,lower)
                for off in (-1,1):
                    ellipsoid("Ilhós da bota "+side,(x+off*.024,-.050,z),(.004,.002,.0038),"rubber",rig,lower,10,5)


def face(name, rig):
    horizontal("Pescoço",[(1.425,0,.001,.053,.053),(1.482,0,.001,.048,.047),
        (1.545,0,.004,.053,.047)],"skin",rig,[{"Chest":1},{"Neck":1},{"Head":1}])
    profile = [(1.508,0,-.041,.019,.024),(1.518,0,-.032,.040,.034),(1.540,0,-.010,.063,.047),
        (1.565,0,.000,.084,.064),(1.588,0,.004,.093,.075),(1.620,0,.007,.095,.084),
        (1.651,0,.011,.096,.091),(1.684,0,.020,.093,.091),(1.717,0,.027,.082,.080),
        (1.745,0,.026,.048,.054),(1.755,0,.024,.012,.016)]
    def expression(p, angle, _):
        if sin(angle) >= 0:
            return p
        x, z = abs(p.x), p.z
        socket = .008*exp(-((x-.042)/.029)**2 - ((z-1.616)/.018)**2)
        brow = .007*exp(-((x-.043)/.031)**2 - ((z-1.642)/.011)**2)
        cheek = .006*exp(-((x-.056)/.028)**2 - ((z-1.584)/.022)**2)
        bridge = .023*exp(-(x/.014)**2 - ((z-1.601)/.026)**2)
        nose_tip = .021*exp(-(x/.017)**2 - ((z-1.578)/.009)**2)
        p.y += socket - brow - cheek - bridge - nose_tip
        if name == "Thomas":
            p.x *= 1.035
        elif name == "Mikhail":
            p.x *= 1 + .060*exp(-((z-1.55)/.042)**2)
        return p
    horizontal("Cabeça com maxilar esculpido",profile,"face",rig,"Head",segments=80,cuts=3,relief=expression)
    line("Boca",[(-.021,-.068,1.547),(-.009,-.074,1.546),(0,-.076,1.546),
         (.010,-.073,1.546),(.020,-.068,1.548)],.0017,"lip",rig,"Head")
    for s in (-1,1):
        ellipsoid("Orelha",(s*.089,.004,1.595),(.016,.014,.027),"skin",rig,"Head")
        ellipsoid("Concha da orelha",(s*.095,-.008,1.595),(.009,.005,.016),"skin-shadow",rig,"Head",14,8)
        outline=[(s*.015,-.078,1.613),(s*.031,-.085,1.624),(s*.056,-.076,1.627),
                 (s*.078,-.053,1.623),(s*.062,-.069,1.609),(s*.038,-.082,1.607)]
        plate("Olho branco",outline,"eye-white",rig,"Head",.013)
        ellipsoid("Íris",(s*.041,-.080,1.616),(.012,.007,.010),"ink",rig,"Head",20,10)
        lens = ellipsoid("Íris pintada",(s*.041,-.085,1.616),(.0103,.0052,.0091),"iris",rig,"Head",24,14)
        uv = lens.data.uv_layers.active
        for polygon in lens.data.polygons:
            if polygon.loop_total != 4:
                continue
            for index in polygon.loop_indices:
                x, _, z = lens.data.vertices[lens.data.loops[index].vertex_index].co
                uv.data[index].uv = (.5+(x-s*.041)/.0206, .5+(z-1.616)/.0182)
        ellipsoid("Brilho ocular",(s*.037,-.0918,1.621),(.003,.0011,.003),"eye-light",rig,"Head",12,6)
        line("Pálpebra superior",outline[:4],.0026,"ink",rig,"Head")
        line("Pálpebra inferior",outline[3:]+outline[:1],.0010,"skin-shadow",rig,"Head")
        plate("Sobrancelha",[(s*.017,-.081,1.637),(s*.050,-.078,1.647),(s*.077,-.060,1.644),
              (s*.058,-.073,1.639),(s*.029,-.080,1.634)],"ink",rig,"Head")


def lock(label, root, bend, tip, width, color, rig):
    root, bend, tip = map(Vector, (root, bend, tip))
    path = []
    for i in range(10):
        t = i/9
        center = (1-t)**2*root + 2*(1-t)*t*bend + t*t*tip
        taper = max(.016, (1-t)**.74 * (.68 + .60*sin(pi*t)))
        path.append((center, width*taper, width*(.61-.12*t)*taper))
    tube(label, path, color, rig, "Head", segments=18, wave=.098)


def hair(name, rig):
    from random import Random
    rng = Random(412+list(PROFILES).index(name))
    _, _, _, base, light = PROFILES[name]
    silver = name == "Thomas"
    green = name == "Mikhail"
    horizontal("Raiz da cabeleira",[(1.605,0,.057,.075,.041),(1.639,0,.039,.098,.073),
        (1.681,0,.022,.104,.097),(1.719,0,.019,.102,.096),(1.751,0,.020,.081,.079),
        (1.780,0,.021,.048,.049),(1.797,0,.025,.012,.013)],base,rig,"Head",segments=48,cuts=2,wave=.038)
    for tier, count in enumerate((14, 19, 15, 10)):
        for i in range(count):
            a = 2*pi*(i+.41*tier)/count
            if tier < 2 and sin(a) < -.33:
                continue
            outward = Vector((cos(a),sin(a),0))
            side = Vector((-sin(a),cos(a),0))
            z = (1.674,1.705,1.742,1.773)[tier]+rng.uniform(-.008,.010)
            radius = (.089,.089,.065,.037)[tier]
            root = outward*radius+Vector((0,.022,z))
            reach = (.049,.074,.081,.061)[tier]*rng.uniform(.75,1.15)
            turn = (.047 if silver else -.031 if green else .020)*rng.uniform(.60,1.15)
            lift = (-.059,-.011,.037,.059)[tier]*rng.uniform(.54,1.20)
            tip = root + outward*reach + side*turn + Vector((0,0,lift))
            bend = root + outward*(reach*.45) - side*(turn*.43) + Vector((0,0,.035+tier*.004))
            lock("Mecha da nuca e coroa",root,bend,tip,rng.uniform(.014,.025),
                 light if i%5==3 and tier>0 else base,rig)

    fringes = {
        "Shinkai": [
            ((-.080,-.030,1.718),(-.109,-.087,1.667),(-.104,-.057,1.593)),
            ((-.063,-.056,1.746),(-.082,-.108,1.694),(-.066,-.088,1.618)),
            ((-.043,-.073,1.763),(-.061,-.124,1.712),(-.026,-.100,1.631)),
            ((-.024,-.071,1.763),(.003,-.127,1.734),(-.011,-.100,1.607)),
            ((.010,-.074,1.768),(.042,-.120,1.730),(.030,-.101,1.632)),
            ((.036,-.061,1.755),(.070,-.112,1.713),(.064,-.087,1.626)),
            ((.057,-.050,1.742),(.102,-.101,1.690),(.084,-.068,1.609)),
            ((.082,-.035,1.712),(.115,-.072,1.681),(.107,-.047,1.607)),
        ],
        "Thomas": [
            ((-.076,-.029,1.721),(-.129,-.079,1.678),(-.097,-.061,1.603)),
            ((-.057,-.058,1.747),(-.111,-.111,1.702),(-.066,-.082,1.630)),
            ((-.020,-.066,1.780),(-.080,-.126,1.734),(-.017,-.098,1.655)),
            ((.004,-.060,1.776),(-.050,-.128,1.753),(.018,-.105,1.624)),
            ((.020,-.066,1.773),(.091,-.123,1.739),(.043,-.100,1.637)),
            ((.044,-.052,1.760),(.121,-.103,1.719),(.070,-.078,1.631)),
            ((.066,-.038,1.739),(.123,-.077,1.693),(.086,-.066,1.608)),
        ],
        "Mikhail": [
            ((-.081,-.038,1.721),(-.126,-.080,1.677),(-.094,-.052,1.596)),
            ((-.061,-.056,1.753),(-.110,-.123,1.711),(-.073,-.078,1.625)),
            ((-.038,-.050,1.775),(-.090,-.126,1.733),(-.044,-.101,1.613)),
            ((-.012,-.052,1.779),(-.063,-.128,1.761),(-.021,-.103,1.601)),
            ((.025,-.059,1.775),(.069,-.121,1.743),(.029,-.102,1.626)),
            ((.042,-.050,1.760),(.114,-.111,1.726),(.066,-.084,1.628)),
            ((.073,-.036,1.735),(.122,-.083,1.699),(.100,-.055,1.605)),
        ],
    }
    for i, (root, bend, tip) in enumerate(fringes[name]):
        color = "hair-dark" if silver and i == 3 else light if i in (2,4) else base
        lock("Franja esculpida", root, bend, tip, .023 if i else .018, color, rig)
    for s in (-1,1):
        for i in range(4):
            z = 1.689+i*.019
            lock("Camada da têmpora", (s*.082,-.015,z), (s*(.127+.003*i),-.038,z+.012),
                 (s*(.105+.004*i),-.006,z-.050), .0145, base, rig)

def sword(green):
    steel, wrap = ("green-steel","green") if green else ("steel","leather")
    accent = "green-edge" if green else "brass"
    tube("Empunhadura",[((0,0,-.220),.016,.012),((0,0,-.212),.019,.015),
         ((0,0,-.015),.019,.015),((0,0,0),.017,.012)],wrap,segments=18)
    for i in range(10):
        z=-.202+i*.021
        for s in (-1,1):
            plate("Losango trançado",[(0,s*.016,z-.007),(.008,s*.016,z),(0,s*.016,z+.007),
                  (-.008,s*.016,z)],accent,None,None,.0009)
    for z in (-.220,-.209,-.010,.003):
        horizontal("Aro da empunhadura",[(z,0,0,.019,.015),(z+.005,0,0,.019,.015)],accent,None,None)
    if green:
        horizontal("Miolo da tsuba floral",[(0,0,0,.023,.020),(.012,0,0,.023,.020)],"brass",None,None)
        for i in range(8):
            a=2*pi*i/8
            ellipsoid("Pétala da tsuba",(.028*cos(a),.025*sin(a),.006),(.012,.012,.005),
                      accent,sides=14,steps=7)
    else:
        horizontal("Tsuba circular de latão",[(0,0,0,.032,.031),(.002,0,0,.041,.039),
                   (.010,0,0,.041,.039),(.013,0,0,.032,.031)],"brass",None,None,segments=44)
        for i in range(12):
            a=2*pi*i/12
            ellipsoid("Ponto gravado",(.034*cos(a),.032*sin(a),.0115),(.0024,.0024,.001),
                      "leather",sides=10,steps=5)
    horizontal("Colar da lâmina",[(.012,0,0,.019,.009),(.032,0,0,.017,.008)],"brass",None,None)
    vertices=[]
    for z, offset, width in [(.028,0,.017),(.21,.0006,.017),(.45,.010,.016),
                              (.66,.022,.014),(.80,.039,.011),(.862,.060,.0014)]:
        vertices.extend([(offset-width,0,z),(offset-width*.55,-.0034,z),(offset+width,-.004,z),
                         (offset+width,.004,z),(offset-width*.55,.0034,z)])
    faces=[(0,1,2,3,4)]
    edge_indices=[]
    for row in range(5):
        for i in range(5):
            j=(i+1)%5
            if i in (0,4):
                edge_indices.append(len(faces))
            faces.append((row*5+i,row*5+j,(row+1)*5+j,(row+1)*5+i))
    faces.append((25,26,27,28,29))
    blade=mesh("Lâmina com bisel",vertices,faces,steel,smooth=False)
    blade.data.materials.append(material("steel-edge" if not green else "steel"))
    for i in edge_indices:
        blade.data.polygons[i].material_index=1


def scabbard(green):
    wrap = "green" if green else "leather"
    shape=[(.023,0,0,.021,.013),(.08,0,0,.021,.014),(.30,.004,0,.021,.013),
           (.57,.016,0,.019,.013),(.78,.036,0,.016,.012),(.86,.058,0,.011,.010),
           (.887,.064,0,.004,.004)]
    horizontal("Bainha laqueada",shape,wrap,None,None,segments=28)
    for z,x,rx,ry in ((.022,0,.022,.014),(.049,0,.022,.014),(.850,.055,.013,.011)):
        horizontal("Guarnição da bainha",[(z,x,0,rx,ry),(z+.011,x+.0006,0,rx,ry)],
                   "green-edge" if green else "brass",None,None,segments=24)
    for i in range(6):
        z=.076+i*.010
        line("Amarração da bainha",[(.022*cos(a),.015*sin(a),z+.004*sin(a))
             for a in [2*pi*j/18 for j in range(19)]],.0028,"rubber")


def combine(name, objects):
    bpy.ops.object.select_all(action="DESELECT")
    for obj in objects:
        obj.select_set(True)
    root = objects[0]
    bpy.context.view_layer.objects.active = root
    if len(objects) > 1:
        bpy.ops.object.join()
    root.name = root.data.name = name
    root.select_set(False)
    return root


def accessory(name, generate, green, rig=None):
    before=set(bpy.context.scene.objects)
    generate(green)
    item=combine(name,[obj for obj in bpy.context.scene.objects if obj not in before])
    if rig:
        item.rotation_euler=(.17,2.84,-.52)
        item.location=(.161,.072,.969)
        bpy.context.view_layer.update()
        world=item.matrix_world.copy()
        item.parent=rig
        item.parent_type="BONE"
        item.parent_bone="WeaponSheath"
        item.matrix_world=world
    return item


def make_character(name):
    reset(name)
    width,depth,*_=PROFILES[name]
    rig, landmarks=rig_for(name,width)
    torso(name,width,depth,rig)
    for side,points in landmarks.items():
        arm_and_hand(name,rig,side,points)
        legs_and_boots(name,rig,side,points)
    face(name,rig)
    hair(name,rig)
    combine(name+"_Body",[obj for obj in bpy.context.scene.objects if obj.type=="MESH"])
    if name != "Thomas":
        accessory(name+"_Katana",sword,name=="Mikhail",rig)
        accessory(name+"_Scabbard",scabbard,name=="Mikhail",rig)


def export(path):
    result=bpy.ops.export_scene.fbx(filepath=str(path),object_types={"ARMATURE","MESH"},
        axis_forward="-Z",axis_up="Y",apply_unit_scale=True,apply_scale_options="FBX_SCALE_UNITS",
        armature_nodetype="NULL",use_armature_deform_only=False,add_leaf_bones=False,bake_anim=False)
    if "FINISHED" not in result or not path.is_file() or path.stat().st_size==0:
        raise RuntimeError(f"Falha ao exportar {path}")
    print(f"Exportado: {path.name}",flush=True)


def preview(path, detail=False, three_quarter=False):
    scene=bpy.context.scene
    scene.render.engine="BLENDER_EEVEE"
    scene.eevee.taa_render_samples=16
    scene.world=bpy.data.worlds.new("VAT Preview")
    scene.world.use_nodes=True
    scene.world.node_tree.nodes["Background"].inputs["Color"].default_value=(.19,.22,.26,1)
    scene.world.node_tree.nodes["Background"].inputs["Strength"].default_value=.6
    scene.view_settings.view_transform="Standard"
    subject=Vector((0,0,1.20))
    lights=[]
    for location,power,color,size in [
        ((-2.5,-3,3.7),355,(1,.85,.73),2.8),
        ((2.4,-2.4,2.6),240,(.73,.85,1),2.5),
        ((.7,1.9,2.8),310,(.79,.88,1),2.0),
    ]:
        lamp=bpy.data.lights.new("VAT Softbox", "AREA")
        lamp.energy, lamp.color, lamp.size = power, color, size
        obj=bpy.data.objects.new(lamp.name, lamp)
        scene.collection.objects.link(obj)
        obj.location=location
        obj.rotation_euler=(subject-obj.location).to_track_quat("-Z","Y").to_euler()
        lights.append(obj)
    cam=bpy.data.objects.new("VAT Preview",bpy.data.cameras.new("VAT Preview"))
    scene.collection.objects.link(cam)
    scene.camera=cam
    cam.location=((2.55 if three_quarter else 0),-3.8,1.65 if detail else 1.15)
    focus=Vector((0,0,1.63 if detail else .94))
    cam.rotation_euler=(focus-cam.location).to_track_quat("-Z","Y").to_euler()
    cam.data.type="ORTHO"
    cam.data.ortho_scale=.49 if detail else 2.06
    scene.render.resolution_x=620 if detail else 720
    scene.render.resolution_y=620 if detail else 1000
    scene.render.resolution_percentage=100
    scene.render.filepath=str(path)
    bpy.ops.render.render(write_still=True)
    for light in lights:
        bpy.data.objects.remove(light,do_unlink=True)
    bpy.data.objects.remove(cam,do_unlink=True)


def main():
    repo=Path(__file__).resolve().parents[2]
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--output",type=Path,default=repo/"Assets/_Project/Art/Models")
    parser.add_argument("--preview",type=Path)
    parser.add_argument("--characters-only",action="store_true")
    args=parser.parse_args(sys.argv[sys.argv.index("--")+1:] if "--" in sys.argv else [])
    args.output.mkdir(exist_ok=True,parents=True)
    if args.preview:
        args.preview.mkdir(exist_ok=True,parents=True)
    for name in PROFILES:
        make_character(name)
        export(args.output/(name+".fbx"))
        if args.preview:
            preview(args.preview/(name+".png"))
            preview(args.preview/(name+"_ThreeQuarter.png"),three_quarter=True)
            preview(args.preview/(name+"_Face.png"),detail=True,three_quarter=True)
    if args.characters_only:
        return
    for name in ("Shinkai","Mikhail"):
        reset()
        accessory(name+"_Katana",sword,name=="Mikhail")
        scabbard_obj=accessory(name+"_Scabbard",scabbard,name=="Mikhail")
        scabbard_obj.location.x=.16
        export(args.output/("Weapon_"+name+"Katana.fbx"))


if __name__=="__main__":
    main()
