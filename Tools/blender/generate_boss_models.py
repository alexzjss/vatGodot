"""Build, export and preview the VAT bosses on the CC0 VRoid Base_Male rig."""

import argparse
import math
from pathlib import Path
from random import Random
import sys

import bmesh
import bpy
from mathutils import Quaternion, Vector

sys.path.insert(0, str(Path(__file__).resolve().parent))
from generate_boss_textures import BASE, OUTPUT, PROFILES, ROOT, glb, guid, meta


HEAD = "J_Bip_C_Head"
CHEST = "J_Bip_C_UpperChest"
HIPS = "J_Bip_C_Hips"
SPINE = "J_Bip_C_Spine"
FACE_CENTER = Vector((.001, .026, 1.628))
TAU = math.tau


def bone(side, name):
    return f"J_Bip_{side}_{name}"


def srgb(code):
    values = [int(code[i:i+2], 16)/255 for i in (0,2,4)]
    return tuple(v/12.92 if v < .04045 else ((v+.055)/1.055)**2.4 for v in values)


def source_rig(base):
    data, _ = glb(base)
    vrm = data["extensions"]["VRM"]
    if vrm["meta"]["licenseName"] != "CC0" or vrm["meta"]["title"] != "Base_Male":
        raise ValueError("Expected CC0 Base_Male.vrm")
    mapping = {b["bone"]: data["nodes"][b["node"]]["name"] for b in vrm["humanoid"]["humanBones"]}
    if len(mapping) != 54 or {len(skin["joints"]) for skin in data["skins"]} != {67}:
        raise ValueError("Expected 54 Humanoid mappings and 67 source joints")
    return mapping


def delete_slots(obj, removed):
    mesh = obj.data
    bm = bmesh.new()
    try:
        bm.from_mesh(mesh)
        bmesh.ops.delete(bm, geom=[f for f in bm.faces if f.material_index in removed],
                         context="FACES")
        bm.to_mesh(mesh)
    finally:
        bm.free()
    mesh.update()


class Boss:
    def __init__(self, id, base, out, mapping):
        self.id = id
        self.name, self.skin, _, self.hair_color, self.main, self.alt, self.trim = PROFILES[id]
        self.path = out / self.name
        self.materials = {}
        self.maps = {}
        self.mapping = mapping
        bpy.ops.wm.read_factory_settings(use_empty=True)
        bpy.context.scene.unit_settings.system = "METRIC"
        bpy.ops.import_scene.gltf(filepath=str(base))
        self.rig = next(o for o in bpy.context.scene.objects if o.type == "ARMATURE")
        if len(self.rig.data.bones) != 67 or set(mapping.values()) - set(self.rig.data.bones.keys()):
            raise ValueError("Imported Blender armature does not match the original VRM")
        self.rig.name = f"{self.name}_Rig"
        self.face = bpy.data.objects["Face"]
        self.body = bpy.data.objects["Body"]
        for obj in list(bpy.context.scene.objects):
            if obj not in (self.face, self.body, self.rig):
                bpy.data.objects.remove(obj, do_unlink=True)
        delete_slots(self.body, {i for i,m in enumerate(self.body.data.materials) if "Body_00_SKIN" not in m.name})
        delete_slots(self.face, {i for i,m in enumerate(self.face.data.materials) if "EyeExtra" in m.name or "EyeHighlight" in m.name})
        self.body.data.materials.clear()
        self.body.data.materials.append(self.mat("Skin","ffffff","Skin"))
        for i, material in enumerate(self.face.data.materials):
            label = next((v for s,v in (("FaceBrow","Brow"),("FaceMouth","Mouth"),("EyeIris","Iris"),
                          ("EyeWhite","Sclera"),("Face_00_SKIN","Face"),("FaceEyelash","Lash"),
                          ("FaceEyeline","Liner")) if s in material.name), None)
            if not label:
                continue
            tint = ("40333b" if label == "Brow" else "302431" if label in {"Lash","Liner"} else "ffffff")
            if self.id == "azazel" and label == "Sclera":
                tint = "b68731"
            if self.id == "cronos" and label == "Sclera":
                tint = "7ea1d4"
            self.face.data.materials[i] = self.mat(label, tint, label, label in {"Brow","Iris","Lash","Liner"})
        self.mt = self.mat("Cloth",self.main,"Cloth")
        self.ac = self.mat("Layer",self.alt,"Cloth")
        self.ed = self.mat("Trim",self.trim)
        self.dk = self.mat("Dark","171923","Cloth")
        self.hr = self.mat("Hair","ffffff","Hair")
        self.gloves = {}

    def mat(self, name, color, texture=None, cut=False):
        if name in self.materials:
            return self.materials[name]
        material = bpy.data.materials.new("VAT_" + name)
        rgb = srgb(color)
        material.diffuse_color = (*rgb,1)
        material.use_nodes = True
        nodes = material.node_tree.nodes
        links = material.node_tree.links
        material.node_tree.nodes.clear()
        out = nodes.new("ShaderNodeOutputMaterial")
        diffuse = nodes.new("ShaderNodeBsdfDiffuse")
        diffuse.inputs["Color"].default_value = (1,1,1,1)
        bands = nodes.new("ShaderNodeShaderToRGB")
        links.new(diffuse.outputs[0], bands.inputs[0])
        ramp = nodes.new("ShaderNodeValToRGB")
        ramp.color_ramp.interpolation = "CONSTANT"
        ramp.color_ramp.elements.remove(ramp.color_ramp.elements[1])
        ramp.color_ramp.elements[0].color = (.48,.43,.49,1)
        ramp.color_ramp.elements.new(.29).color = (.74,.70,.75,1)
        ramp.color_ramp.elements.new(.52).color = (1,.98,.95,1)
        links.new(bands.outputs[0],ramp.inputs[0])
        glow = name in {"VisorRed","VisorWhite","Crystal","BladeLight"}
        mix = nodes.new("ShaderNodeMixRGB")
        mix.blend_type = "MULTIPLY"
        mix.inputs[0].default_value = 0 if glow else 1
        mix.inputs[1].default_value = (*rgb,1)
        links.new(ramp.outputs[0],mix.inputs[2])
        path = None
        if texture:
            path = (self.path.parent / "Shared" if texture in {"Brow","Lash","Liner","Sclera","Mouth"}
                    else self.path) / (texture + ".png")
            tex = nodes.new("ShaderNodeTexImage")
            tex.image = bpy.data.images.load(str(path), check_existing=True)
            if texture == "Cloth" or rgb != (1.,1.,1.):
                tint = nodes.new("ShaderNodeMixRGB")
                tint.blend_type = "MULTIPLY"
                tint.inputs[0].default_value = 1
                tint.inputs[1].default_value = (*rgb,1)
                links.new(tex.outputs["Color"],tint.inputs[2])
                links.new(tint.outputs[0],mix.inputs[1])
            else:
                links.new(tex.outputs["Color"],mix.inputs[1])
        em = nodes.new("ShaderNodeEmission")
        links.new(mix.outputs[0],em.inputs["Color"])
        if glow:
            em.inputs["Strength"].default_value = 1.35
        if cut:
            transp = nodes.new("ShaderNodeBsdfTransparent")
            blend = nodes.new("ShaderNodeMixShader")
            links.new(tex.outputs["Alpha"],blend.inputs[0])
            links.new(transp.outputs[0],blend.inputs[1])
            links.new(em.outputs[0],blend.inputs[2])
            links.new(blend.outputs[0],out.inputs[0])
            material.surface_render_method = "DITHERED"
        else:
            links.new(em.outputs[0],out.inputs[0])
        self.maps[name] = (path,rgb,cut,glow)
        self.materials[name] = material
        return material

    def mesh(self, name, vertices, faces, material, weights, uvs=None, smooth=True):
        data = bpy.data.meshes.new(name)
        data.from_pydata(vertices, [], faces)
        data.update()
        uv = data.uv_layers.new()
        for poly in data.polygons:
            poly.use_smooth = smooth
            for loop in poly.loop_indices:
                i = data.loops[loop].vertex_index
                uv.data[loop].uv = uvs[i] if uvs else (vertices[i][0]+.5,vertices[i][2])
        obj = bpy.data.objects.new(name, data)
        bpy.context.collection.objects.link(obj)
        obj.parent = self.rig
        data.materials.append(material)
        modifier = obj.modifiers.new("VRoid skin", "ARMATURE")
        modifier.object = self.rig
        groups = {}
        for i, vertex in enumerate(vertices):
            w = {weights:1.} if isinstance(weights,str) else weights(vertex)
            for joint, amount in w.items():
                if amount <= 0:
                    continue
                if joint not in groups:
                    groups[joint] = obj.vertex_groups.new(name=joint)
                groups[joint].add([i],amount,"REPLACE")
        return obj

    def tube(self, name, points, radii, mat, weights, sides=12, ratio=1., fixed=None):
        path = list(map(Vector,points))
        verts, uvs, faces = [], [], []
        for i, (p,radius) in enumerate(zip(path,radii)):
            t = (path[min(i+1,len(path)-1)]-path[max(0,i-1)]).normalized()
            axis = Vector(fixed) if fixed else Vector((0,0,1)) if abs(t.z) < .92 else Vector((0,1,0))
            a = axis.cross(t).normalized()
            b = t.cross(a)
            r = (radius,radius*ratio) if isinstance(radius,(int,float)) else radius
            for j in range(sides):
                th = TAU*j/sides
                verts.append(p + a*r[0]*math.cos(th) + b*r[1]*math.sin(th))
                uvs.append((j/sides, i/(len(path)-1)))
        for i in range(len(path)-1):
            for j in range(sides):
                k = i*sides+j
                q = i*sides+(j+1)%sides
                faces.append((k,q,q+sides,k+sides))
        faces.extend((tuple(reversed(range(sides))),tuple(range(len(verts)-sides,len(verts)))))
        return self.mesh(name,verts,faces,mat,weights,uvs)

    def tube_z(self,name,rings,mat,weights,sides=24):
        verts, faces, uv = [], [], []
        for i,(z,x,y,w,d) in enumerate(rings):
            for j in range(sides):
                a = TAU*j/sides
                verts.append((x+w*math.cos(a),y+d*math.sin(a),z))
                uv.append((j/sides,i/(len(rings)-1)))
        for k in range(len(rings)-1):
            for j in range(sides):
                a = k*sides+j
                b = k*sides+(j+1)%sides
                faces.append((a,b,b+sides,a+sides))
        faces.extend((tuple(reversed(range(sides))),tuple(range(len(verts)-sides,len(verts)))))
        return self.mesh(name,verts,faces,mat,weights,uv)

    def ball(self,name,center,scale,mat,weights,sides=16,steps=10,smooth=True):
        x,y,z = center
        w,d,h = scale
        verts = [(x,y,z-h)]
        for i in range(1,steps):
            t = math.pi*i/steps
            for j in range(sides):
                a = TAU*j/sides
                verts.append((x+w*math.sin(t)*math.cos(a),y+d*math.sin(t)*math.sin(a),z-h*math.cos(t)))
        verts.append((x,y,z+h))
        faces = [(0,1+(j+1)%sides,1+j) for j in range(sides)]
        for i in range(steps-2):
            for j in range(sides):
                a = 1+i*sides+j
                b = 1+i*sides+(j+1)%sides
                faces.append((a,b,b+sides,a+sides))
        p = len(verts)-sides-1
        faces.extend((p+j,p+(j+1)%sides,len(verts)-1) for j in range(sides))
        return self.mesh(name,verts,faces,mat,weights,smooth=smooth)

    def plate(self,name,points,mat,weights,depth=.009,axis=(0,1,0)):
        points = list(map(Vector,points))
        n = len(points)
        shift = Vector(axis)*depth/2
        verts = [p+shift for p in points] + [p-shift for p in points]
        faces = [tuple(reversed(range(n))),tuple(range(n,2*n))]
        faces.extend((i,(i+1)%n,(i+1)%n+n,i+n) for i in range(n))
        obj = self.mesh(name,verts,faces,mat,weights,smooth=False)
        bm = bmesh.new()
        try:
            bm.from_mesh(obj.data)
            bmesh.ops.recalc_face_normals(bm,faces=list(bm.faces))
            bm.to_mesh(obj.data)
        finally:
            bm.free()
        return obj

    def lock(self,name,root,bend,tip,width,mat=None):
        a,b,c = map(Vector,(root,bend,tip))
        points, radii = [], []
        for i in range(11):
            t = i/10
            points.append((1-t)**2*a+2*(1-t)*t*b+t*t*c)
            radii.append(width*max(.012,(1-t)**.72 * (.68+.62*math.sin(math.pi*t))))
        return self.tube(name,points,radii,mat or self.hr,HEAD,sides=10,ratio=.55)

    def hair(self,style):
        rng = Random(self.id)
        cap = self.mat("Scalp",self.hair_color)
        if style == "hood":
            return
        if style == "mohawk":
            self.ball("Shaved crown",(.001,.016,1.676),(.103,.093,.065),self.mat("Shaved","473236"),HEAD)
            for row in range(4):
                for i in range(7):
                    x = (i-3)*.014
                    y = .089-row*.039
                    self.lock("Mohawk curl",(x,y,1.711),(x*1.25+.017,y+.032,1.82),
                              (x-.014,y-.060,1.813+rng.uniform(-.01,.028)),.020)
            return
        self.ball("Crown",(.001,-.014,1.699),(.094,.082,.052),cap,HEAD)
        for s in (-1,1):
            for i in range(6):
                x = s*(.048+.008*i)
                z = 1.713-.007*i
                self.lock("Temple sweep",(x,.067,z),(x*1.18,.028,z+.058),
                          (x*1.07,-.075,z-.059+(i%2)*.010),.023)
        crown_count = 9 if self.id == "omega" else 13
        for i in range(crown_count):
            x = (i-(crown_count-1)/2)*(.019 if self.id == "omega" else .013)
            if style in {"spiked","lion"}:
                self.lock("Crown spike",(x,.076,1.719),(x*1.24,.066,1.77),
                          (x*1.55,-.027+rng.uniform(-.04,.04),1.81+rng.uniform(-.018,.039)),.020)
            elif style == "wind":
                self.lock("Wind-swept fringe",(x*.83,.014,1.729),(x-.026,.16,1.751),
                          (x-.034,.120,1.62+abs(x)*.45),.019,
                          self.mat("TealStreak","3d9d95") if i in {3,4,8} else self.hr)
            elif self.id == "omega":
                wave = (.011,.025,.040,.050,.038,.026,.032,.014,.005)[i]
                self.lock("Swept platinum crown",
                          (x,.073-abs(x)*.22,1.710-abs(x)*.32),
                          (x+.045,.128-abs(x)*.30,1.783+wave),
                          (x*1.15-.020,-.108+abs(x)*.27,1.719+wave),.026)
            else:
                self.lock("Swept crown",(x,.104-abs(x)*.34,1.699-abs(x)*.29),
                          (x*1.04+.016,.040,1.834-abs(x)*.60),
                          (x*1.12,-.113,1.746-abs(x)*.55+rng.uniform(-.008,.008)),.021)
        for i in range(13):
            x = (i-6)*.014
            self.lock("Nape sweep",(x,-.035,1.732),(x*1.14,-.115,1.722),
                      (x*1.14,-.091,1.633-abs(x)*.25),.017)
        if style == "lion":
            for s in (-1,1):
                for i in range(8):
                    t = i/7
                    self.lock("Long mane",(s*(.055+.032*t),.063-.130*t,1.73),
                              (s*(.133+.024*t),.035-.11*t,1.65),
                              (s*(.137+.035*t),-.012-.075*t,1.47+.06*t+rng.uniform(-.018,.042)),.034)

    def garment_weights(self, point):
        x,y,z = point
        h = max(0.,min(1.,(z-1.00)/.30))
        if h <= .55:
            return {HIPS:1-h/.55,SPINE:h/.55}
        return {SPINE:(1-h)/.45,CHEST:(h-.55)/.45}

    def torso(self,material=None,fit=1.,width=1.):
        rings = [(z,0,.010,w*fit*width,d*fit) for z,w,d in [
            (.99,.153,.115),(1.06,.148,.119),(1.18,.129,.119),(1.28,.145,.129),
            (1.36,.177,.123),(1.42,.182,.106),(1.472,.140,.069),(1.496,.069,.056)]]
        return self.tube_z("Torso layer",rings,material or self.mt,self.garment_weights)

    def limb_weights(self,s,upper,lower,knee,span,coordinate):
        def weight(p):
            k = max(0.,min(1.,.5+(coordinate(p)-knee)/span))
            return {bone(s,upper):1-k,bone(s,lower):k}
        return weight

    def pants(self,mat=None,loose=1.,short=False):
        for s,a in (("L",-1),("R",1)):
            weight = self.limb_weights(s,"UpperLeg","LowerLeg",-.577,.15,lambda p:-p[2])
            rings = [(z,a*x,y,w*loose,d*loose) for z,x,y,w,d in [
                (.14,.051,-.018,.048,.053),(.24,.051,-.036,.057,.060),(.37,.055,-.035,.066,.072),
                (.54,.063,-.009,.062,.069),(.66,.071,.006,.067,.075),
                (.83,.076,.010,.079,.099),(.98,.079,.007,.086,.104),(1.035,.076,.012,.082,.101)]]
            self.tube_z("Trouser leg",rings[2:] if short else rings,mat or self.mt,weight)

    def arms(self,mat=None,short=False,glove=None,skip_right=False,width=1.):
        for s,a in (("L",-1),("R",1)):
            weight = self.limb_weights(s,"UpperArm","LowerArm",.367,.11,lambda p:abs(p[0]))
            points = [(a*x,y,z) for x,y,z in [(.127,.001,1.407),(.205,.003,1.401),(.294,.006,1.396),
                      (.370,.010,1.394),(.432,.017,1.394),(.523,.020,1.393),(.615,.026,1.394)]]
            radii = [(x*width,z*width) for x,z in [(.074,.079),(.071,.070),(.048,.053),
                     (.043,.051),(.050,.053),(.038,.040),(.031,.033)]]
            end = 3 if short else 4 if skip_right and s=="R" else len(points)
            if not short:
                self.tube("Tailored sleeve",points[:end],radii[:end],mat or self.mt,weight,sides=20,fixed=(0,0,1))
            else:
                self.tube("Short sleeve",points[:3],radii[:3],mat or self.mt,weight,sides=20,fixed=(0,0,1))
            if glove and not (skip_right and s=="R"):
                self.gloves[s]=glove

    def boots(self, material=None, accent=None, tall=False):
        for s,a in (("L",-1),("R",1)):
            foot=bone(s,"Foot")
            self.ball("Sole",(a*.052,.041,.029),(.063,.136,.026),self.dk,foot)
            self.ball("Boot upper",(a*.052,.040,.065),(.060,.127,.057),material or self.dk,foot)
            end = .38 if tall else .175
            self.tube_z("Boot shaft",[(.064,a*.050,-.025,.053,.063),(.12,a*.050,-.032,.058,.058),
                                      (end,a*.053,-.033,.065 if tall else .052,.069 if tall else .056)],
                        material or self.dk,foot if not tall else
                        self.limb_weights(s,"Foot","LowerLeg",.135,.095,lambda p:p[2]))
            if accent:
                self.tube_z("Boot trim",[(end-.021,a*.052,-.034,.068,.073),
                                         (end-.004,a*.052,-.034,.069,.074)],accent,
                            bone(s,"LowerLeg") if tall else foot)

    def collar(self,material,z=1.483,height=.056,width=.088,back=False):
        if not back:
            return self.tube_z("Collar",[(z-.016,0,.012,width,.068),(z+height,0,.018,width*.88,.067)],
                               material,CHEST)
        verts=[]
        faces=[]
        for v in (0,1):
            for i in range(23):
                a = math.pi*.14 + i*math.pi*1.72/22
                verts.append((width*math.sin(a),-.070*math.cos(a)-.013,z+height*v-.016*math.sin(a)**2))
        for i in range(22):
            faces.append((i,i+1,i+24,i+23))
        return self.mesh("Standing collar",verts,faces,material,CHEST)

    def belt(self,mat=None,z=1.01):
        self.tube_z("Belt",[(z-.023,0,.010,.156,.115),(z+.023,0,.009,.156,.116)],mat or self.dk,HIPS)
        self.plate("Buckle",[(-.027,.133,z-.022),(.027,.133,z-.022),(.027,.133,z+.022),(-.027,.133,z+.022)],self.ed,HIPS)

    def trims(self, name, points, radius, mat, weights):
        self.tube(name,points,[radius]*len(points),mat,weights,sides=7)

    def cape(self,material,length,span=.39,offset=0.,half=False,ragged=False):
        cols, rows = 23, 22
        vertices, faces, uv = [],[],[]
        for j in range(rows):
            v=j/(rows-1)
            for i in range(cols):
                u=2*i/(cols-1)-1
                w = (span*.64 if half else span*.55) + span*.45*v
                vertices.append((offset+w*u+.042*v*v,
                                 -.093-.088*v+(1-u*u)*-.035+.014*math.cos(u*17)*v,
                                 1.445-length*v-.055*u*u+(max(0,v-.72)/.28)*(.05*math.sin(i*2.3) if ragged else 0)))
                uv.append(((u+1)/2,v))
        for j in range(rows-1):
            for i in range(cols-1):
                k=j*cols+i
                faces.append((k,k+cols,k+cols+1,k+1))
        obj=self.mesh("Asymmetric mantle" if half else "Long cape",vertices,faces,material,CHEST,uv)
        solid=obj.modifiers.new("Lining thickness","SOLIDIFY")
        solid.thickness=.004
        self.trims("Cape edge",vertices[:cols],.007,self.ed,CHEST)
        for i in (0,cols-1):
            self.trims("Cape piping",[vertices[j*cols+i] for j in range(rows)],.005,self.ed,CHEST)

    def shoulder(self,side,mat,accent=None,size=1.):
        a = -1 if side=="L" else 1
        w=bone(side,"UpperArm")
        for i in range(3):
            x=a*(.17+.043*i)
            z=1.458-.021*i
            self.ball("Overlapping shoulder lame",(x,.003,z),(.081*size,.089*size,.047*size),mat,w,12,7,False)
            if accent:
                self.trims("Shoulder bead",[(x-a*.040,.065,z+.013),(x,.082,z+.02),(x+a*.044,.065,z+.008)],.007,accent,w)

    def emblem(self, name, x, y, z, radius, mat, star=False, weights=CHEST):
        n = 8 if star else 24
        pts=[]
        for i in range(n):
            a=i*TAU/n
            r=radius*(.34 if star and i%2 else 1)
            pts.append((x+r*math.sin(a),y,z+r*math.cos(a)))
        self.plate(name,pts,mat,weights)

    def mask_helmet(self,variant):
        mono=variant=="trovao2"
        dark=variant=="trent"
        shell=self.mt
        mask=self.mat("FaceGuard","111217" if mono else "272631" if dark else "a2aebf")
        visor=self.mat("VisorWhite" if mono else "VisorRed","e6f3ff" if mono else "ed1838")
        self.ball("Helmet shell",(.001,.023,1.638),(.112,.119,.123),shell,HEAD,20,12)
        self.ball("Face guard",(0,.105,1.610),(.080,.046,.084),mask,HEAD,16,9)
        if mono:
            for s in (-1,1):
                self.plate("White visor slit",[(s*.009,.153,1.649),(s*.061,.143,1.656),
                           (s*.065,.142,1.643),(s*.013,.152,1.637)],visor,HEAD)
        else:
            self.plate("Angular V visor",[(-.094,.132,1.688),(-.070,.151,1.658),(0,.163,1.637),
                       (.070,.151,1.658),(.094,.132,1.688),(.084,.150,1.624),(.060,.155,1.628),
                       (0,.166,1.603),(-.060,.155,1.628),(-.084,.150,1.624)],visor,HEAD)
        for z in (1.558,1.571,1.584):
            self.trims("Breathing grille",[(-.026,.143,z),(0,.153,z),(.026,.143,z)],.0035,self.dk if dark else self.ed,HEAD)
        self.plate("Crest",[(0,.099,1.718),(0,.051,1.775 if mono else 1.814),
                   (0,-.093,1.728),(0,-.10,1.694)],self.dk,HEAD,.018,(1,0,0))
        if dark:
            for s in (-1,1):
                self.plate("Burnt helmet horn",[(s*.092,.035,1.726),(s*.120,.002,1.819),
                           (s*.058,.027,1.730)],self.dk,HEAD,.025)
                points=[(s*.053,.146,1.579),(s*.088,.118,1.55),(s*.090,.132,1.49),
                        (s*.077,.152,1.414),(s*.037,.163,1.361)]
                weights=lambda p: {HEAD:max(0.,min(1.,(p[2]-1.420)/.125)),
                                  CHEST:1-max(0.,min(1.,(p[2]-1.420)/.125))}
                self.tube("Respirator hose",points,[.016,.016,.016,.017,.019],self.dk,weights)
                for p,q in zip(points,points[1:]):
                    for k in (1,2,3,4):
                        m=Vector(p).lerp(Vector(q),k/5)
                        direction=(Vector(q)-Vector(p)).normalized()
                        self.trims("Hose rib",[m-direction*.002,m+direction*.002],.018,self.mt,weights)

    def sword(self,name,length,blade_mat,sheathed=False):
        x,y,z=.737,.055,1.392
        joint=bone("R","Hand")
        if sheathed:
            x,y,z=-.176,.003,1.012
            joint=HIPS
        self.trims("Wrapped grip",[(x,y,z-.058),(x,y,z+.115)],.023,self.dk,joint)
        self.ball("Sword guard",(x,y,z-.065),(.061,.038,.012),self.ed,joint,12,7)
        self.plate(name,[(x-.026,y,z-.074),(x+.024,y,z-.074),(x+.016,y+.056,z-length*.84),
                   (x-.015,y+.073,z-length),(x-.022,y+.039,z-length*.83)],blade_mat,joint,.023)

    def lapels(self,coat,edge=None,long=False):
        edge = edge or self.ed
        for s in (-1,1):
            pts = [(s*.074,.075,1.457),(s*.135,.119,1.367),(s*.089,.145,1.295),
                   (s*.114,.143,1.280),(s*.027,.142,1.101),(s*.044,.142,1.285)]
            self.plate("Tailored lapel",pts,coat,CHEST,.012)
            self.trims("Lapel piping",pts[1:5],.005,edge,CHEST)
            if long:
                self.plate("Coat skirt",[(s*.027,.132,1.13),(s*.145,.095,1.193),
                           (s*.184,.034,.63),(s*.111,.099,.59),(s*.048,.141,.90)],
                           coat,self.garment_weights,.015)
                self.trims("Coat opening",[(s*.027,.145,1.13),(s*.048,.149,.90),(s*.111,.108,.59)],
                           .005,edge,self.garment_weights)

    def omega(self):
        self.torso(self.ac)
        self.pants(self.dk)
        self.arms(self.mt,glove=self.dk)
        self.boots(self.dk,self.ed,True)
        self.collar(self.mt,height=.092,back=True)
        self.lapels(self.mt,long=True)
        self.cape(self.mt,.95,.24,ragged=False)
        self.belt(self.dk)
        self.hair("swept")
        for s in (-1,1):
            for i in range(4):
                y=.133+.012*(i>1)
                z=1.19+i*.063
                self.ball("Vest silver button",(s*.047,y+.015,z),(.008,.007,.008),self.ed,CHEST,8,6)
                v=s*(.22+i*.063)
                self.trims("Cold embroidered thorn",[(v,.063,1.40),(v+s*.026,.070,1.432),
                           (v+s*.047,.059,1.411)],.004,self.ed,bone("R" if s>0 else "L","UpperArm" if i<2 else "LowerArm"))
        self.sword("Odachi scabbard",1.02,self.dk,True)

    def azazel(self):
        self.torso()
        self.pants(self.ac,.98)
        self.arms(glove=self.ed,width=.91)
        self.boots()
        for side in (-1,1):
            for i in range(7):
                y=.065-i*.022
                self.lock("Hair below hat",(side*.091,y,1.668),(side*.112,y-.019,1.60),
                          (side*.094,y-.032,1.535+(i%3)*.016),.018)
        self.lapels(self.ac,self.mat("LapelBead","8f8693"))
        self.plate("White tie",[(-.027,.113,1.431),(.027,.113,1.431),(.010,.15,1.375),
                   (.026,.148,1.217),(0,.149,1.186),(-.025,.148,1.217),(-.010,.15,1.375)],self.ed,CHEST)
        for s in (-1,1):
            for i in range(10):
                t=i/9
                self.ball("Beaded lapel",(s*(.101-.059*t),.153,1.32-.154*t),
                          (.0045,.004,.0045),self.ed,CHEST,7,5)
        self.tube_z("Fedora brim",[(1.665,0,.032,.177,.152),(1.675,0,.032,.181,.154)],
                    self.ed,HEAD,40)
        self.tube_z("Fedora crown",[(1.672,0,.014,.110,.106),(1.761,0,.011,.109,.103),
                    (1.797,0,.007,.090,.094),(1.804,0,.004,.068,.079)],self.ed,HEAD,36)
        self.tube_z("Black hat ribbon",[(1.686,0,.013,.113,.110),(1.719,0,.013,.113,.109)],self.dk,HEAD,36)

    def thunder(self):
        dark=self.id=="trent"
        self.head_hidden=True
        self.torso(self.ac)
        self.pants(self.mt)
        self.arms(self.ac,glove=self.mt)
        self.boots(self.mt,self.ed,True)
        self.collar(self.dk,1.472,.084,.076)
        self.mask_helmet(self.id)
        self.belt(self.dk)
        for s, a in (("L",-1),("R",1)):
            self.shoulder(s,self.mt,self.ed,1.02)
            for i in range(5):
                z=1.087+i*.067
                self.plate("Segment rib",[(a*.014,.146,z-.023),(a*.096,.119,z-.005),
                           (a*.144,.087,z+.047),(a*.093,.122,z+.029)],
                           self.mt if dark else self.dk,self.garment_weights,.014)
            x=a*.066
            self.ball("Knee plate",(x,.063,.553),(.054,.026,.061),self.dk if dark else self.ed,bone(s,"LowerLeg"),12,8,False)
            for i in range(4):
                x=a*(.429+i*.051)
                self.plate("Forearm lames",[(x-a*.026,.056,1.359),(x+a*.033,.055,1.363),
                           (x+a*.023,.060,1.428),(x-a*.047,.046,1.442)],self.mt,bone(s,"LowerArm"),.012)
            if not dark:
                for i in range(3):
                    z=1.365+.024*i
                    self.plate("Fang claw",[(a*.623,.069,z),(a*.687,.082,z+.021),
                               (a*.751,.089,z+.011),(a*.788,.098,z-.009),(a*.720,.081,z+.011)],
                               self.mt if self.id=="trovao" else self.dk,bone(s,"Hand"),.012)
        if dark:
            self.cape(self.mat("BurntCape","25212b","Cloth"),1.30,.33,ragged=True)
            self.emblem("Red crystal housing",0,.160,1.362,.074,self.dk,True)
            self.ball("Chest crystal",(0,.174,1.365),(.038,.025,.059),self.mat("Crystal","f8314d"),CHEST,5,5,False)
            self.sword("Burnt red sabre",.96,self.mat("BladeLight","e9233d"))
        else:
            self.plate("V chest shield",[(-.169,.113,1.412),(-.107,.139,1.403),(0,.159,1.327),
                       (.107,.139,1.403),(.169,.113,1.412),(.114,.143,1.321),(0,.163,1.247),
                       (-.114,.143,1.321)],self.mt,CHEST,.016)
            self.trims("V trim",[(-.162,.124,1.400),(-.105,.150,1.321),(0,.172,1.245),
                       (.105,.150,1.321),(.162,.124,1.400)],.008,self.ed,CHEST)

    def clock(self, x,y,z,r,weights):
        self.emblem("Clock rim",x,y,z,r,self.ed,False,weights)
        self.emblem("Ivory clock dial",x,y+.008,z,r*.80,self.mat("Ivory","dfccab"),False,weights)
        for i in range(12):
            a=i*TAU/12
            self.trims("Clock tick",[(x+r*k*math.sin(a),y+.016,z+r*k*math.cos(a)) for k in (.60,.71)],
                       r*.039,self.dk,weights)
        for dx,dz in ((.19,.54),(-.42,-.15)):
            self.trims("Clock hand",[(x,y+.019,z),(x+dx*r,y+.019,z+dz*r)],r*.061,self.dk,weights)

    def cronos(self):
        self.hair("spiked")
        self.pants(self.mt,1.12)
        self.boots(self.mat("IndigoBoots","25274a"),self.ed)
        self.belt(self.mat("TealSash","2d8276"),1.027)
        self.clock(0,.156,1.027,.047,HIPS)
        self.shoulder("L",self.ed,self.mat("BrightBronze","d4a65e"),1.13)
        self.lapels(self.ac,self.mat("VestSeam","a65369"))
        ink=self.mat("BodyInk","26263e")
        for s,a in (("L",-1),("R",1)):
            for j in range(6):
                x=a*(.193+.061*j)
                joint=bone(s,"UpperArm" if abs(x)<.36 else "LowerArm")
                self.trims("Arm sigil",[(x,.055,1.441-j*.004),(x+a*.023,.070,1.401),
                           (x+a*.030,.049,1.357+j*.003)],.009,ink,joint)
            for k in range(3):
                z=1.153+.085*k
                self.trims("Torso sigil",[(a*.025,.125,z),(a*.075,.131,z+.03),(a*.123,.091,z+.066)],.011,ink,CHEST)
        self.cape(self.ac,.70,.23,offset=.015,ragged=True)

    def mamon(self):
        self.hair("spiked")
        self.torso()
        self.pants(self.dk)
        self.arms(short=True,skip_right=True)
        self.boots(self.dk,self.ed)
        self.belt()
        self.collar(self.ac,1.467,.072,.133)
        self.trims("Hood lip",[(-.108,.064,1.529),(0,.117,1.513),(.108,.064,1.529)],.017,self.ed,CHEST)
        self.trims("Jacket front zip",[(0,.144,1.487),(0,.146,1.24),(0,.137,1.03)],.004,self.dk,self.garment_weights)
        for i in range(2):
            x=-.546-i*.037
            self.tube("Crimson wrist wrap",[(x-.011,.023,1.394),(x+.011,.023,1.394)],[(.043,.047)]*2,
                      self.ed,bone("L","LowerArm"))
        root=(.368,.006,1.394)
        joint=bone("R","LowerArm")
        crystal=self.mat("Crystal","df173f")
        self.tube("Crystal conversion",[root,(.424,.016,1.394),(.530,.024,1.387)],
                  [(.052,.057),(.069,.071),(.033,.039)],self.ac,joint,8)
        self.plate("Crimson forearm blade",[root,(.491,.059,1.461),(.786,.045,1.458),
                   (1.091,.039,1.398),(.799,.042,1.351),(.461,.027,1.334)],crystal,joint,.042)
        self.plate("Long crystal cutting facet",[(.462,.086,1.431),(.793,.070,1.451),
                   (1.091,.047,1.399),(.757,.069,1.411)],self.mat("BladeLight","ff7584"),joint,.008)

    def hero(self):
        tall=self.id=="sirius"
        self.hair("swept")
        self.torso(width=1.15 if tall else 1.0)
        self.pants(self.mt,1.10 if tall else 1.02)
        self.arms(self.mt,glove=self.dk,width=1.12 if tall else 1.02)
        self.boots(self.dk,self.ed,True)
        self.belt(self.dk)
        self.collar(self.mt,height=.047,width=.080)
        self.cape(self.ac,1.25,.38 if tall else .33)
        for s,a in (("L",-1),("R",1)):
            self.shoulder(s,self.mt if tall else self.ac,self.ed,1.20 if tall else .93)
            self.ball("Cape clasp",(a*.115,.127,1.414),(.025,.012,.025),self.ed,CHEST)
            for j in range(4):
                for i in range(3 if tall else 1):
                    x=a*(.027+.036*i)
                    z=1.120+.057*j
                    mat=self.mat("HighlightScale","324574" if tall else "4d566c")
                    self.plate("Overlapping chest scales",[(x-a*.021,.138,z+.022),(x+a*.031,.139,z+.026),
                               (x+a*.031,.151,z-.007),(x,.155,z-.024),(x-a*.021,.151,z-.010)],
                               mat,self.garment_weights,.011)
        if tall:
            self.emblem("Sirius star",0,.169,1.346,.073,self.ed,True)
        else:
            self.emblem("Number plaque",0,.156,1.356,.059,self.ed)
            self.emblem("Number inset",0,.166,1.356,.049,self.dk)
            self.plate("Golden number 1",[(-.019,.174,1.373),(0,.174,1.391),(.014,.174,1.391),
                       (.014,.174,1.326),(-.004,.174,1.326),(-.004,.174,1.372),(-.015,.174,1.365)],
                       self.ed,CHEST)

    def samael(self):
        self.torso()
        self.pants(self.ac)
        self.arms(self.ac,glove=self.ed)
        self.boots(self.mt,self.ed,True)
        self.belt()
        self.cape(self.ac,1.37,.38)
        hood=self.mat("Hood","213630","Cloth")
        verts, faces=[],[]
        for j in range(13):
            t=j/12
            for i in range(27):
                a=math.pi*.23+i*(math.pi*1.54)/26
                r=.122*math.sin(math.pi*(.29+.71*t))+.003
                verts.append((math.sin(a)*r,.024+math.cos(a)*r*1.10,1.507+.264*t))
        for j in range(12):
            for i in range(26):
                k=j*27+i
                faces.append((k,k+1,k+28,k+27))
        shell=self.mesh("Deep cowl",verts,faces,hood,HEAD)
        shell.modifiers.new("Cowl thickness","SOLIDIFY").thickness=.008
        for i in (0,26):
            self.trims("Cowl braid",[verts[j*27+i] for j in range(13)],.009,self.mt,HEAD)
        self.collar(hood,1.480,.035,.105)
        for i in range(12):
            a=i*TAU/12
            x=math.sin(a)*.141
            y=.006+math.cos(a)*.105
            self.plate("Bronze robe lappet",[(x-.036,y,1.020),(x+.037,y,1.020),
                       (x*1.24+.037,y*1.2,.691-(i%2)*.065),(x*1.24,y*1.2,.642-(i%2)*.065),
                       (x*1.24-.037,y*1.2,.690-(i%2)*.065)],self.mt,HIPS,.011)
        for s in (-1,1):
            for i in range(5):
                x=s*(.020+.029*i)
                self.plate("Bronze breast feather",[(0,.156,1.334),(x,.130,1.328+.021*i),
                           (x+s*.024,.121,1.350+.022*i),(x+s*.015,.129,1.305+.017*i)],
                           self.ed,CHEST,.018)
        pin=self.mat("WingRachis","405d4c")
        for s in (-1,1):
            for pair in range(3):
                top=[.83,.26,-.35][pair]
                span=[.66,.94,.76][pair]
                root=Vector((s*.082,-.112,1.31-pair*.061))
                tip=root+Vector((s*span,-.12,top))
                elbow=root.lerp(tip,.58)+Vector((0,-.035,.16))
                self.tube("Wing mount", [root,root.lerp(elbow,.5),elbow,tip],[.029,.040,.025,.004],pin,CHEST)
                for j in range(15):
                    t=j/15
                    start=root.lerp(elbow,t/.58) if t<.58 else elbow.lerp(tip,(t-.58)/.42)
                    length=(.16+.16*math.sin(math.pi*t))*(1-.22*pair/3)
                    end=start+Vector((s*(.065+.19*t),-.031,-length))
                    w=.032-.015*t
                    self.plate("Patinated wing feather",[start,start.lerp(end,.45)+Vector((s*w,.018,0)),end,
                               start.lerp(end,.67)-Vector((s*w*.76,0,0))],
                               self.mat("WingFeather"+str(j%3),("50775d","466e5a","5c8369")[j%3]),CHEST,.013)
        self.sword("Bronze Lanceta",.88,self.ed)

    def street(self):
        self.hair("mohawk")
        self.torso(width=1.04)
        self.pants(self.mt,1.07)
        self.arms(short=True,width=1.045)
        white=self.mat("SneakerRubber","ece5e2")
        self.boots(self.dk,self.ed)
        for s,a in (("L",-1),("R",1)):
            self.ball("Sneaker white welt",(a*.052,.069,.031),(.065,.107,.018),white,bone(s,"Foot"))
            self.trims("Track stripe",[(a*.157,.034,1.012),(a*.152,.035,.850),(a*.142,.040,.664),
                       (a*.134,.025,.547),(a*.126,-.029,.432),(a*.107,-.021,.227)],
                       .008,self.ed,self.limb_weights(s,"UpperLeg","LowerLeg",-.577,.18,lambda p:-p[2]))
            self.trims("Red sleeve bar",[(a*.248,.063,1.459),(a*.270,.072,1.408),(a*.282,.058,1.359)],.009,self.ed,bone(s,"UpperArm"))
            self.ball("Ear stud",(a*.099,.034,1.584),(.012,.010,.013),white,HEAD)
        self.trims("Silver necklace",[(-.074,.054,1.483),(-.047,.125,1.422),(0,.147,1.374),
                   (.047,.125,1.422),(.074,.054,1.483)],.004,white,CHEST)

    def yaksha(self):
        ember=self.id=="kaizer"
        self.hair("lion" if ember else "wind")
        self.torso()
        self.pants(self.mt,1.17)
        self.arms(self.mt)
        self.boots(self.ac,self.ed,True)
        self.belt(self.ac)
        self.collar(self.ed,height=.031,width=.078)
        self.cape(self.ac,1.02,.22,-.10,True,ember)
        self.ball("Mantle shoulder",(-.153,.024,1.451),(.112,.117,.051),self.ac,bone("L","UpperArm"),12,7,False)
        self.plate("Asymmetric mantle front",[(-.19,.081,1.467),(-.070,.095,1.473),
                   (-.032,.147,1.328),(-.126,.140,1.283),(-.197,.085,1.359)],self.ac,CHEST,.015)
        self.emblem("Mantle clasp",-.114,.151,1.389,.025,self.ed)
        for i in range(5):
            self.ball("Uniform button",(.010,.140,1.145+i*.063),(.008,.007,.008),self.ed,CHEST,8,6)
        if ember:
            self.sword("Brasido",1.05,self.mat("PolishedSteel","ddd3cf"))
        else:
            mask=self.mat("BoneMask","eae0cc")
            self.ball("Temple half-mask",(.109,.062,1.666),(.049,.027,.072),mask,HEAD,14,10)
            for i in range(3):
                self.trims("Mask wind strokes",[(.076,.084,1.675-i*.015),(.102,.091,1.681-i*.015),
                           (.137,.085,1.677-i*.015)],.0035,self.ac,HEAD)

    def create(self):
        self.head_hidden=False
        {
            "omega":self.omega,"azazel":self.azazel,"trovao":self.thunder,"trovao2":self.thunder,
            "trent":self.thunder,"cronos":self.cronos,"mamon":self.mamon,"one":self.hero,
            "sirius":self.hero,"samael":self.samael,"kaiser":self.street,"kaizer":self.yaksha,
            "morpheus":self.yaksha,
        }[self.id]()
        if self.head_hidden:
            bpy.data.objects.remove(self.face,do_unlink=True)
        body=self.body.data
        remove=[]
        glove_slots={}
        for s, glove in self.gloves.items():
            glove_slots[s]=len(body.materials)
            body.materials.append(glove)
        for face in body.polygons:
            x,y,z=face.center
            if (self.id=="mamon" and x>.377) or z<1.0 or (self.head_hidden and abs(x)<.077 and z>1.47):
                remove.append(face)
            elif abs(x)<.15 and z<1.48 and self.id!="cronos":
                remove.append(face)
            elif self.id!="cronos" and z>1.30 and .15<=abs(x)<(.269 if self.id in {"kaiser","mamon"} else .603):
                remove.append(face)
            elif abs(x)>=.602:
                side="L" if x<0 else "R"
                if side in glove_slots and not (self.id=="omega" and abs(x)>.703):
                    face.material_index=glove_slots[side]
        if remove:
            bm=bmesh.new()
            try:
                bm.from_mesh(body)
                bm.faces.ensure_lookup_table()
                bmesh.ops.delete(bm,geom=[bm.faces[f.index] for f in remove],context="FACES")
                bm.to_mesh(body)
            finally:
                bm.free()
        for obj in list(self.rig.children):
            bpy.context.view_layer.objects.active = obj
            used = {face.material_index for face in obj.data.polygons}
            for i in reversed(range(len(obj.data.materials))):
                if i not in used:
                    obj.data.materials.pop(index=i)
            solid = next((m for m in obj.modifiers if m.type=="SOLIDIFY"),None)
            if solid:
                first_skin = next(m for m in obj.modifiers if m.type=="ARMATURE")
                obj.modifiers.move(obj.modifiers.find(solid.name), obj.modifiers.find(first_skin.name))
                bpy.ops.object.modifier_apply(modifier=solid.name)

    def export_materials(self, objects):
        used = {o.data.materials[p.material_index].name for o in objects if o.type=="MESH"
                for p in o.data.polygons}
        shader = ROOT / "Assets/_Project/Shaders/VAT_AnimeCelLit.shader"
        shader_guid = Path(str(shader)+".meta").read_text().split("guid: ",1)[1].splitlines()[0]
        folder=self.path/"Materials"
        folder.mkdir(exist_ok=True)
        meta(folder,"folderAsset: yes\nDefaultImporter:\n  externalObjects: {}\n")
        remaps = []
        for name,(map_path,rgb,cut,glow) in self.maps.items():
            slot="VAT_"+name
            if slot not in used:
                continue
            asset=folder/(slot+".mat")
            map_ref=f"{{fileID: 2800000, guid: {guid(map_path)}, type: 3}}" if map_path else "{fileID: 0}"
            r,g,b=rgb
            keywords = "  - _VAT_ALPHACLIP\n" if cut else ""
            asset.write_text(
                "%YAML 1.1\n%TAG !u! tag:unity3d.com,2011:\n--- !u!21 &2100000\n"
                "Material:\n  serializedVersion: 8\n  m_ObjectHideFlags: 0\n"
                "  m_CorrespondingSourceObject: {fileID: 0}\n  m_PrefabInstance: {fileID: 0}\n"
                f"  m_PrefabAsset: {{fileID: 0}}\n  m_Name: {slot}\n"
                f"  m_Shader: {{fileID: 4800000, guid: {shader_guid}, type: 3}}\n"
                "  m_Parent: {fileID: 0}\n  m_ModifiedSerializedProperties: 0\n"
                + ("  m_ValidKeywords:\n"+keywords if cut else "  m_ValidKeywords: []\n")
                + "  m_InvalidKeywords: []\n  m_LightmapFlags: 4\n  m_EnableInstancingVariants: 0\n"
                "  m_DoubleSidedGI: 0\n  m_CustomRenderQueue: -1\n  stringTagMap: {}\n"
                "  disabledShaderPasses: []\n  m_LockedProperties:\n  m_SavedProperties:\n"
                "    serializedVersion: 3\n    m_TexEnvs:\n    - _BaseMap:\n"
                f"        m_Texture: {map_ref}\n"
                "        m_Scale: {x: 1, y: 1}\n        m_Offset: {x: 0, y: 0}\n    m_Ints: []\n"
                f"    m_Floats:\n    - _AlphaClip: {int(cut)}\n    - _Glow: {1.35 if glow else 0}\n"
                "    m_Colors:\n"
                f"    - _BaseColor: {{r: {r:.7f}, g: {g:.7f}, b: {b:.7f}, a: 1}}\n",
                encoding="utf-8")
            meta(asset, "NativeFormatImporter:\n  externalObjects: {}\n  mainObjectFileID: 2100000\n")
            remaps.append(f"  - first:\n      type: UnityEngine:Material\n      assembly: UnityEngine.CoreModule\n"
                          f"      name: {slot}\n    second: {{fileID: 2100000, guid: {guid(asset)}, type: 2}}\n")
        return "".join(remaps)

    def export(self):
        destination=self.path/(self.name+".fbx")
        bpy.ops.object.select_all(action="DESELECT")
        objects=[self.rig, *self.rig.children]
        for o in objects:
            o.select_set(True)
        bpy.context.view_layer.objects.active=self.rig
        remaps=self.export_materials(objects)
        result=bpy.ops.export_scene.fbx(filepath=str(destination),use_selection=True,
            object_types={"ARMATURE","MESH"},axis_forward="-Z",axis_up="Y",apply_unit_scale=True,
            apply_scale_options="FBX_SCALE_UNITS",armature_nodetype="NULL",use_armature_deform_only=False,
            add_leaf_bones=False,bake_anim=False,path_mode="RELATIVE")
        if result != {"FINISHED"} or not destination.stat().st_size:
            raise RuntimeError(f"FBX export failed: {destination}")
        human = ""
        fingers = ("Proximal","Intermediate","Distal")
        for avatar,b in self.mapping.items():
            label=avatar[0].upper()+avatar[1:]
            for part in fingers:
                if label.endswith(part):
                    side="Left" if label.startswith("Left") else "Right"
                    digit=label[len(side):-len(part)]
                    label=f"{side} {digit} {part}"
                    break
            human += f"    - boneName: {b}\n      humanName: {label}\n      limit:\n"
            for k in ("min","max","value"):
                human += f"        {k}: {{x: 0, y: 0, z: 0}}\n"
            human += "        length: 0\n        modified: 0\n"
        template=(ROOT/"Assets/_Project/Art/Models/Mikhail.fbx.meta").read_text()
        template=template.split("ModelImporter:\n",1)[1]
        template="ModelImporter:\n"+template.replace("  externalObjects: {}\n","  externalObjects:\n"+remaps,1)
        prefix, skeleton=template.split("    skeleton: []\n",1)
        importer=prefix.split("    human:\n",1)[0]+"    human:\n"+human+"    skeleton: []\n"+skeleton
        meta(destination,importer)
        print(f"{self.id}: exported {destination.name} ({len(self.rig.data.bones)} joints, {len(self.mapping)} Humanoid)")

    def pose(self):
        def rotate(joint,axis,angle):
            pb=self.rig.pose.bones[joint]
            local=pb.bone.matrix_local.to_3x3().inverted()@Vector(axis)
            pb.rotation_quaternion=Quaternion(local,math.radians(angle))
        for side, sign in (("L",-1),("R",1)):
            rotate(bone(side,"UpperArm"),(0,1,0),sign*(66 if self.id=="mamon" and side=="R" else 73))
            rotate(bone(side,"LowerArm"),(1,0,0),-10)
        bpy.context.view_layer.update()

    def preview(self, directory):
        self.pose()
        directory.mkdir(parents=True,exist_ok=True)
        scene=bpy.context.scene
        scene.render.engine="BLENDER_EEVEE_NEXT"
        scene.eevee.taa_render_samples=8
        scene.world=bpy.data.worlds.new("Backdrop")
        scene.world.use_nodes=True
        scene.world.node_tree.nodes["Background"].inputs[0].default_value=(.080,.093,.12,1)
        scene.view_settings.view_transform="Standard"
        scene.render.image_settings.file_format="PNG"
        scene.render.resolution_percentage=100
        scene.render.resolution_x=690
        scene.render.resolution_y=870
        camera=bpy.data.objects.new("Camera",bpy.data.cameras.new("Camera"))
        scene.collection.objects.link(camera)
        camera.data.type="ORTHO"
        scene.camera=camera
        for name,location,energy,size in [("Key",(-2.7,3.4,4.3),520,2.7),("Fill",(3,2.0,2.4),210,3.5),
                                         ("Rim",(-1.5,-2.8,3.3),445,2.0)]:
            light=bpy.data.objects.new(name,bpy.data.lights.new(name,"AREA"))
            scene.collection.objects.link(light)
            light.location=location
            light.rotation_euler=(Vector((0,0,1.03))-light.location).to_track_quat("-Z","Y").to_euler()
            light.data.energy=energy
            light.data.shape="DISK"
            light.data.size=size
        wide=self.id=="samael"
        for shot,look,position,scale in [
            ("full",(0,0,1.06 if wide else .928),(1.19,3.05,1.64),2.77 if wide else 2.02),
            ("face",(0,.020,1.64),(.75 if self.id=="omega" else .24,2.85,1.76),.46 if wide else .407),
        ]:
            camera.location=position
            camera.rotation_euler=(Vector(look)-camera.location).to_track_quat("-Z","Y").to_euler()
            camera.data.ortho_scale=scale
            scene.render.filepath=str(directory/(self.id+"-"+shot+".png"))
            bpy.ops.render.render(write_still=True)


def main():
    cli=argparse.ArgumentParser(description=__doc__)
    cli.add_argument("--base",type=Path,default=BASE)
    cli.add_argument("--output",type=Path,default=OUTPUT)
    cli.add_argument("--preview",type=Path)
    cli.add_argument("--preview-only",action="store_true")
    cli.add_argument("--verify",action="store_true")
    cli.add_argument("--boss",action="append",choices=PROFILES)
    args=cli.parse_args(sys.argv[sys.argv.index("--")+1:] if "--" in sys.argv else [])
    for id in args.boss or PROFILES:
        if args.verify:
            verify(args.output, id, source_rig(args.base))
            continue
        boss=Boss(id,args.base.resolve(),args.output,source_rig(args.base))
        boss.create()
        if not args.preview_only:
            boss.export()
        if args.preview:
            boss.preview(args.preview.resolve())


def verify(out, id, mapping):
    name=PROFILES[id][0]
    file=out/name/(name+".fbx")
    if not file.stat().st_size:
        raise RuntimeError(f"Empty FBX: {file}")
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.fbx(filepath=str(file.resolve()))
    rigs=[o for o in bpy.context.scene.objects if o.type=="ARMATURE"]
    mesh=[o for o in bpy.context.scene.objects if o.type=="MESH"]
    if len(rigs)!=1 or len(rigs[0].data.bones)!=67 or set(mapping.values())-set(rigs[0].data.bones.keys()):
        raise RuntimeError(f"Import did not preserve the 67-joint VRoid armature: {file}")
    if not mesh or any(o.find_armature()!=rigs[0] for o in mesh):
        raise RuntimeError(f"Unbound mesh: {file}")
    for image in sorted((out/name).glob("*.png")):
        texture=bpy.data.images.load(str(image.resolve()))
        if tuple(texture.size)!=(2048,2048):
            raise RuntimeError(f"Texture is not 2K: {image}")
    print(f"{name}: {file.stat().st_size} bytes, 67 joints, 54 mapped bones, {len(mesh)} bound meshes")


if __name__=="__main__":
    main()
