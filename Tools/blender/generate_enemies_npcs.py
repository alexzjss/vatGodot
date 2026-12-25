"""Crie e valide o elenco original: blender -b -t 4 --python-exit-code 1 --python Tools/blender/generate_enemies_npcs.py."""

import argparse
from math import cos, isfinite, pi, sin
from pathlib import Path
from random import Random
import re
import site
import sys
from unicodedata import normalize

import bpy
from mathutils import Quaternion, Vector

sys.path.insert(0, str(Path(__file__).resolve().parent))
import generate_trio_models as base
from generate_enemies_npcs_textures import ART, MAPS, PROFILES, SIZE, SLOTS, TEXTURES, folder_meta, guid


MODELS = ART / "Models/Enemies"
PREVIEWS = Path(__file__).resolve().parent / "previews/enemies"
TEMPLATE = ART / "Models/Mikhail.fbx.meta"
SHADER_META = ART.parent / "Shaders/VAT_AnimeCelLit.shader.meta"
TAU = 2*pi
BUILD = {
    # Ombro, profundidade, cintura, quadril, escala, cabeça, cabelo
    "Omega": (.203, .129, .107, .136, 1.086, .98, "swept"),
    "TrovaoBranco": (.219, .140, .120, .143, 1.098, 1.00, None),
    "Cronos": (.229, .151, .130, .149, 1.114, 1.05, "spikes"),
    "Azazel": (.180, .112, .091, .114, 1.151, .94, "waves"),
    "Kaiser": (.171, .115, .101, .115, .989, 1.025, "mohawk"),
    "OniComum": (.178, .115, .091, .112, 1.035, 1.02, "ragged"),
    "OniEspadaFogo": (.239, .146, .127, .148, 1.166, 1.10, "rage"),
    "GangueMembro": (.205, .135, .116, .130, 1.026, 1.00, "crop"),
    "LadraoVapor": (.163, .112, .093, .114, .996, .98, None),
    "Azrael": (.185, .118, .100, .121, 1.048, 1.005, "flare"),
    "Newt": (.178, .116, .111, .123, 1.038, .96, "fringe"),
    "Andromeda": (.147, .103, .084, .126, .970, 1.02, "long"),
    "MestreDaLua": (.181, .113, .094, .122, 1.098, .97, "tied"),
}
GROUPS = {"face": "Face", "skin": "Face", "skin-shadow": "Face", "iris": "Iris", "hair": "Hair"}
TRIMS = {"lip": "contrast", "eye-white": "white", "eye-light": "white"}
HIERARCHY = {"Hips": None, "Spine": "Hips", "Chest": "Spine", "Neck": "Chest", "Head": "Neck",
             "WeaponSheath": "Hips"}
for side in ("L", "R"):
    HIERARCHY.update({f"{bone}.{side}": parent if parent in ("Hips", "Chest") else f"{parent}.{side}"
                      for bone, parent in (
                          ("Shoulder", "Chest"), ("UpperArm", "Shoulder"), ("LowerArm", "UpperArm"),
                          ("Hand", "LowerArm"), ("WeaponMount", "Hand"), ("UpperLeg", "Hips"),
                          ("LowerLeg", "UpperLeg"), ("Foot", "LowerLeg"), ("Toe", "Foot"))})


def rgb(value):
    return tuple((v/255/12.92 if v < 11 else ((v/255+.055)/1.055)**2.4) for v in bytes.fromhex(value))


def unity_material(kind):
    return f"VAT_{kind}"


class Character:
    def __init__(self, name):
        self.name = name
        self.width, self.depth, self.waist, self.hip, self.height, self.head_scale, self.hair_style = BUILD[name]
        self.skin = name.startswith("Oni") or name == "Cronos"
        self.gloves = {"Omega": "dark", "TrovaoBranco": "main", "Azazel": "white",
                       "GangueMembro": "black", "LadraoVapor": "dark"}
        base.reset()
        for slot in (*SLOTS, *GROUPS, *TRIMS):
            base.MATERIALS[slot] = bpy.data.materials.new(slot)
        self.rig, self.limbs = base.rig_for(name, self.width)

    def ell(self, label, at, size, slot, bone, sides=20, steps=10):
        return base.ellipsoid(label, at, size, slot, self.rig, bone, sides, steps)

    def line(self, label, points, width, slot, bone):
        return base.line(label, points, width, slot, self.rig, bone)

    def tube(self, label, points, slot, weights, segments=16, wave=0, cuts=2):
        return base.tube(label, points, slot, self.rig, weights, segments=segments, wave=wave, cuts=cuts)

    def rings(self, label, profile, slot, weights, **options):
        return base.horizontal(label, profile, slot, self.rig, weights, **options)

    def plate(self, label, points, slot, bone, depth=.004):
        n = len(points)
        faces = [tuple(range(n)), tuple(range(n,2*n))]
        faces.extend((i,(i+1)%n,(i+1)%n+n,i+n) for i in range(n))
        z0, z1 = min(v[2] for v in points), max(v[2] for v in points)
        x0, x1 = min(v[0] for v in points), max(v[0] for v in points)
        uv = [((x-x0)/max(.001,x1-x0), (z-z0)/max(.001,z1-z0)) for x, _, z in points]
        uv_faces = [uv, uv] + [((0,.45),(1,.45),(1,.55),(0,.55))]*n
        return base.mesh(label, points+[(x,y+depth,z) for x,y,z in points],
                         faces, slot, self.rig, bone, False, uv_faces)

    def fit(self, x, z, offset=0):
        rx = self.waist + (self.width-self.waist)*min(1,max(0,(z-1.06)/.34))
        ry = self.depth*(.75+.25*min(1,max(0,(z-1.04)/.34)))
        return -(max(.13, 1-(x/(rx+.013))**2)**.5 * ry + offset)

    def chest_plate(self, label, outline, slot, offset=.013, depth=.004):
        return self.plate(label, [(x,self.fit(x,z,offset),z) for x,z in outline], slot, "Chest", depth)

    def panel(self, label, rows, slot, bone, thickness=.006, drape=.009, uneven=0):
        verts, faces, uv = [], [], []
        columns = 12
        for r,(z,cx,y,width) in enumerate(rows):
            t = r/(len(rows)-1)
            for j in range(columns+1):
                u = j/columns
                arch = drape*(cos(4*pi*u+.5*t)+.28*cos(7*pi*u))*sin(.5*pi*t+.2)
                drop = uneven*t**3*(.7*sin(5*pi*u)+.3*cos(9*pi*u))
                verts.append((cx+width*(2*u-1),y+arch,z+drop))
        n=len(verts)
        verts += [(x,y+thickness,z) for x,y,z in verts]
        for i in range(len(rows)-1):
            for j in range(columns):
                a=i*(columns+1)+j
                f=(a,a+1,a+columns+2,a+columns+1)
                faces.extend((f,tuple(k+n for k in reversed(f))))
                u0,u1=j/columns,(j+1)/columns
                v0,v1=1-i/(len(rows)-1),1-(i+1)/(len(rows)-1)
                p=((u0,v0),(u1,v0),(u1,v1),(u0,v1))
                uv.extend((p,tuple(reversed(p))))
        edges = [tuple(range(columns+1)), tuple(range(n-columns-1,n)),
                 tuple(range(0,n,columns+1)), tuple(range(columns,n,columns+1))]
        for edge in edges:
            for a,b in zip(edge,edge[1:]):
                faces.append((a,b,b+n,a+n))
                uv.append(((0,.95),(1,.95),(1,.98),(0,.98)))
        return base.mesh(label, verts, faces, slot, self.rig, bone, True, uv)

    def torso(self):
        w,d,b,h = self.width,self.depth,self.waist,self.hip
        profiles = [(0.872,0,0,h*.76,d*.68),(.940,0,.011,h,d*.80),
                    (1.015,0,.010,b*1.04,d*.75),(1.087,0,.009,b,d*.73),
                    (1.174,0,.007,b+(w-b)*.29,d*.86),(1.270,0,.006,w*.93,d),
                    (1.345,0,.011,w*1.01,d*.94),(1.409,0,.011,w*.83,d*.77),
                    (1.462,0,.004,.065,.055),(1.476,0,.003,.053,.052)]
        if self.name == "Andromeda":
            def shaping(p, angle, _):
                if sin(angle) < 0:
                    p.y -= .019*max(0, 1-abs(p.z-1.31)/.080)*sin(angle)**2
                return p
        else:
            def shaping(p, angle, _):
                if sin(angle) < 0:
                    p.y -= .012*max(0, 1-abs(p.z-1.32)/.093)*sin(angle)**2
                return p
        slot = "skin" if self.skin else ("main" if self.name in {"Kaiser", "TrovaoBranco"} else "under")
        self.rings("Tronco anatômico", profiles, slot, [base.body_weights(p[0]) for p in profiles],
                   segments=48, cuts=3, wave=.014, relief=shaping)
        collar = "skin" if self.name != "TrovaoBranco" else "dark"
        self.rings("Pescoço", [(1.440,0,0,.055,.052),(1.486,0,.001,.047,.045),
                              (1.547,0,.004,.056,.051)], collar,
                   [{"Chest":1},{"Neck":1},{"Head":1}], cuts=2, segments=24)

    def limbs_and_shoes(self):
        pants = {"TrovaoBranco":"main","Cronos":"light","OniComum":"under",
                 "OniEspadaFogo":"dark","GangueMembro":"main"}.get(self.name,"dark")
        self.rings("Cós anatômico da calça",[(.867,0,.003,self.hip*.80,self.depth*.67),
                   (.918,0,.009,self.hip*1.026,self.depth*.83),
                   (.977,0,.012,self.hip*.946,self.depth*.797),
                   (1.008,0,.009,self.waist*1.09,self.depth*.766)],
                   pants,"Hips",segments=40,cuts=3,wave=.016)
        for side,(s,upper,elbow,wrist,knuckles,hip,knee,ankle) in self.limbs.items():
            arm, fore, hand = (f"{part}.{side}" for part in ("UpperArm","LowerArm","Hand"))
            thigh, shin, foot = (f"{part}.{side}" for part in ("UpperLeg","LowerLeg","Foot"))
            muscle = self.width/.190
            if self.name == "OniComum":
                muscle *= .79
            sleeveless = self.skin or self.name in {"Kaiser", "GangueMembro", "Andromeda"}
            arm_slot = "skin" if sleeveless else ("under" if self.name == "TrovaoBranco" else "main")
            middle = upper.lerp(elbow,.43)
            self.tube("Manga anatômica" if not sleeveless else "Braço", [
                (upper.lerp(elbow,-.14),.062*muscle,.067*muscle),
                (upper.lerp(elbow,.13),.067*muscle,.071*muscle),
                (middle,.056*muscle,.058*muscle),
                (elbow,.039*muscle,.045*muscle),
                (elbow.lerp(wrist,.25),.046*muscle,.045*muscle),
                (elbow.lerp(wrist,.54),.039*muscle,.037*muscle),
                (wrist,.027*muscle,.025*muscle)],
                arm_slot,[{"Chest":.35,arm:.65},{arm:1},{arm:1},{arm:.5,fore:.5},{fore:1},{fore:1},{fore:.8,hand:.2}],
                segments=28, wave=.023)
            palm = wrist.lerp(knuckles,.59)
            glove = self.gloves.get(self.name,"skin")
            self.tube("Mão", [(wrist,.024,.024),(palm,.031,.025),(knuckles,.031,.018)],glove,hand)
            wrist_axis = (knuckles-wrist).normalized()
            spread = Vector((0,1,0))
            for i,(r,l) in enumerate(((-.023,.036),(-.008,.049),(.009,.045),(.023,.036))):
                start=knuckles+spread*r
                end=start+wrist_axis*(l+.012)+Vector((0,-.009,0))
                self.tube("Dedo",[(start,.010,.009),(start.lerp(end,.56),.009,.008),
                                  (end,.006,.006)],glove,hand,segments=10)
                if self.skin and self.name != "Cronos":
                    self.tube("Garra curva",[(end-wrist_axis*.007,.007,.007),
                                              (end+wrist_axis*.017,.005,.005),
                                              (end+wrist_axis*.030+Vector((0,-.010,0)),.001,.001)],
                              "bone",hand,segments=10)
            self.tube("Polegar",[(palm+spread*-.014,.014,.012),(palm+spread*-.035,.011,.009),
                                 (palm+spread*-.045+wrist_axis*.018,.006,.006)],glove,hand,segments=10)
            if self.name == "Kaiser":
                self.arm_layer(side, -.02,.40,"main",.008)
                self.arm_layer(side, .31,.40,"accent",.010)
            elif self.name == "GangueMembro":
                self.arm_layer(side,.70,1,"dark",.012)
            elif self.name == "TrovaoBranco":
                self.arm_layer(side,.66,1,"main",.021)
                self.arm_layer(side,.77,.90,"accent",.027)
            scale = self.hip/.13
            self.tube("Calça com pregas sobre o joelho", [
                (hip+Vector((0,0,.026)),.073*scale,.077*scale),
                (hip.lerp(knee,.27),.083*scale,.080*scale),
                (hip.lerp(knee,.64),.064*scale,.060*scale),
                (knee,.048*scale,.045*scale),
                (knee.lerp(ankle,.30),.054*scale,.054*scale),
                (knee.lerp(ankle,.68),.038*scale,.043*scale),
                (ankle,.030*scale,.035*scale)],
                pants,[{"Hips":.42,thigh:.58},{thigh:1},{thigh:1},{thigh:.48,shin:.52},
                       {shin:1},{shin:1},{shin:.84,foot:.16}],segments=30,wave=.046)
            self.shoe(side, ankle, shin, foot)

    def arm_layer(self, side, start, end, slot, bulk):
        _,a,e,w,*_ = self.limbs[side]
        def point(t):
            return a.lerp(e,t/.5) if t < .5 else e.lerp(w,(t-.5)/.5)
        def radius(t):
            return (.069-.041*t)*(self.width/.190)+bulk
        rows = [(point(t),radius(t),radius(t)*1.02) for t in (start,(start+end)*.5,end)]
        weights = [{f"UpperArm.{side}":1} if t < .46 else {f"LowerArm.{side}":1}
                   for t in (start,(start+end)*.5,end)]
        return self.tube("Camada da manga", rows, slot, weights, segments=24, wave=.033)

    def shoe(self, side, ankle, shin, foot):
        x = ankle.x
        tall = {"Omega":.33,"MestreDaLua":.35,"Andromeda":.39,
                "Newt":.137,"Kaiser":.192,"TrovaoBranco":.27,
                "OniComum":.155,"Cronos":.205}.get(self.name,.263)
        slot = {"Kaiser":"light","TrovaoBranco":"main","Cronos":"main",
                "OniComum":"under"}.get(self.name,"dark")
        toe_bone = f"Toe.{side}"
        profiles = [(.022,x,-.058,.055,.123),(.039,x,-.052,.066,.131),(.065,x,-.050,.068,.130),
                    (.094,x,-.046,.063,.112),(.112,x,-.010,.057,.079),
                    (.140,x,.001,.052,.062),(tall,x,.006,.052,.057)]
        if tall < .145:
            profiles.pop(-2)
        self.rings("Bota anatômica", profiles, slot, [
            ({foot:.82,toe_bone:.18} if z<=.065 else {foot:1} if z<.115 else {foot:.32,shin:.68})
            for z,*_ in profiles], segments=28, cuts=2, wave=.022)
        self.rings("Sola chanfrada",[(.016,x,-.058,.061,.128),(.029,x,-.058,.068,.132),
                                   (.039,x,-.055,.065,.129)],"black",foot,segments=28)
        seam = "accent" if self.name in {"Kaiser","TrovaoBranco"} else "light" if self.name=="Cronos" else "trim"
        self.rings("Vivo da bota",[(tall-.013,x,.006,.055,.059),(tall,x,.006,.052,.058)],seam,shin,segments=24)
        if self.name in {"Kaiser","GangueMembro","LadraoVapor"}:
            for i in range(4):
                y=-.106+i*.019
                z=.101+i*.013
                self.line("Cadarço",( (x-.029,y,z), (x,y-.006,z-.009), (x+.029,y,z) ),.003,
                          "black" if self.name=="Kaiser" else "light",foot)

    def face(self):
        if self.name == "TrovaoBranco":
            return
        known={o.as_pointer() for o in bpy.context.scene.objects}
        base.face(self.name, self.rig)
        for obj in bpy.context.scene.objects:
            if obj.type != "MESH" or obj.as_pointer() in known:
                continue
            if obj.name.startswith("Pescoço"):
                continue
            eye = obj.name.startswith(("Olho branco","Íris","Brilho ocular","Pálpebra"))
            brow = obj.name.startswith("Sobrancelha")
            for v in obj.data.vertices:
                if eye:
                    center = .043 if v.co.x>0 else -.043
                    v.co.x = center+(v.co.x-center)*1.11
                    v.co.z = 1.612+(v.co.z-1.616)*1.34
                    v.co.y -= .005
                elif brow:
                    v.co.y -= .003
                if self.hair_style and obj.name.startswith("Cabeça"):
                    jaw = max(0,1-abs(v.co.z-1.547)/.067)
                    v.co.x *= 1-.090*jaw
                v.co.z = 1.54+(v.co.z-1.54)*self.head_scale
                v.co.x *= self.head_scale*(.965 if self.hair_style else 1)
                if self.name == "Andromeda":
                    v.co.x *= .94
                if self.name in {"OniComum","OniEspadaFogo"}:
                    v.co.x *= 1+.12*max(0,1-abs(v.co.z-1.564)/.063)
            if obj.name.startswith("Boca") and self.name=="Cronos":
                for v in obj.data.vertices:
                    v.co.z += .005*(abs(v.co.x)/.022)**1.2
        for obj in list(bpy.context.scene.objects):
            if obj.type == "MESH" and obj.as_pointer() not in known and obj.name.startswith("Pescoço"):
                bpy.data.objects.remove(obj,do_unlink=True)

    def lock(self, points, width, curl=0):
        p0,p1,p2,p3 = map(Vector,points)
        rows = []
        for i in range(14):
            t=i/13
            q=(1-t)**3*p0+3*t*(1-t)**2*p1+3*t*t*(1-t)*p2+t**3*p3
            q.x += curl*sin(TAU*t)*sin(pi*t)
            taper=max(.018,(1-t)**.78*(.66+.73*sin(pi*t)))
            rows.append((q,width*taper,width*taper*(.76-.20*t)))
        return self.tube("Mecha esculpida",rows,"hair","Head",segments=20,wave=.12,cuts=1)

    def hair(self):
        style = self.hair_style
        if style is None:
            return
        rng=Random(list(BUILD).index(self.name)+83)
        cap = [(1.637,0,.027,.091,.064),(1.685,0,.021,.102,.082),
               (1.730,0,.017,.093,.091),(1.764,0,.017,.067,.065),(1.788,0,.018,.011,.012)]
        if style in {"mohawk","rage"}:
            cap=[(z-.010,x,y,rx*.98,ry) for z,x,y,rx,ry in cap]
        if style != "waves":
            self.rings("Base de cabelo",cap,"hair","Head",segments=36,cuts=3,wave=.019)
        if style in {"swept","spikes","flare","rage","mohawk"}:
            styles = {
                "swept":(17,.090,.077,.024,.039,.108),
                "spikes":(19,.093,.098,.032,.110,.070),
                "flare":(21,.095,.095,.036,.102,.062),
                "rage":(18,.086,.092,.037,.144,.084),
                "mohawk":(18,.061,.116,.033,.142,.138),
            }
            count,span,reach,w,rise,back=styles[style]
            for i in range(count):
                f=(i/(count-1)*2-1)
                x=f*span
                y=-.076+.051*abs(f)**1.5 + rng.uniform(-.021,.034)
                z=1.716+.032*(1-abs(f)) + rng.uniform(-.014,.030)
                drift=.024*rng.uniform(-1,1)+(.05*f if style!="mohawk" else .018)
                lift=rise*rng.uniform(.43,1.16)*(1-.43*abs(f))
                self.lock(((x,y,z),(x*.90,y-reach*.30,z+lift),
                           (x+drift,y+back*.40,z+lift*1.2),(x+drift*1.3,y+back,z+lift*.44)),
                          w*rng.uniform(.70,1.12),.021 if style=="mohawk" else .004)
            for i in range(5):
                x=(i-2)*span*.40
                self.lock(((x,.018,1.747),(x,.053,1.814),(x*1.22,.105,1.807),
                           (x*1.39,.118,1.726)),w*.78,.013)
        if style in {"long","waves","tied","fringe","ragged","flare","crop"}:
            long = {"long":.48,"waves":.17,"tied":.26,"fringe":.14,"ragged":.22,"flare":.14,"crop":.073}[style]
            for i in range(18):
                a = -.30+(pi+.60)*i/17
                x,y = .087*cos(a),.005+.083*sin(a)
                dz = long*rng.uniform(.65,1.09)
                out = (1 if x>0 else -1)*rng.uniform(.01,.072)*(1.3 if style=="long" else 1)
                root,bend = (1.679,1.672) if style=="waves" else (1.748,1.771)
                self.lock(((x*.69,y*.76,root),(x*1.32,y+.060,bend),
                           (x*1.29,y+.049,min(1.726-dz*.55,root)),(x+out,y+.049,1.72-dz)),
                          rng.uniform(.018,.031),.013 if style in {"long","waves"} else 0)
            for i in range({"waves":0,"tied":4,"crop":5}.get(style,7)):
                x=.087-.024*i
                fall=.051+rng.uniform(0,.069)
                swing=-.042 if style in {"long","fringe","tied"} else -.018
                self.lock(((x*.55,-.031,1.768),(x+.028,-.069,1.764),
                           (x+.012,-.108,1.727),(x+swing,-.097,1.748-fall)),
                          rng.uniform(.017,.026),.009)
        if style == "tied":
            self.ell("Nó prateado",(.012,.140,1.660),(.053,.028,.036),"accent","Head")
            for i in range(8):
                x=(i-3.5)*.014
                self.lock(((x,.154,1.659),(x*.88,.203,1.646),(x-.006,.180,1.48),
                           (x+.018,.182,1.34+abs(x))),.024,.008)
        if style == "mohawk":
            self.line("Zigue-zague raspado",[(.086,-.031,1.701),(.096,.008,1.683),
                                           (.099,.015,1.707),(.094,.050,1.696),
                                           (.088,.071,1.710)],.0036,"skin","Head")
            self.ell("Brinco",(-.099,-.007,1.584),(.008,.006,.008),"steel","Head",14,9)

    def chest_line(self, label, path, width, slot, offset=.026):
        self.line(label,[(x,self.fit(x,z,offset),z) for x,z in path],width,slot,"Chest")

    def badge(self, label, x, y, z, radius, slot, bone, points=5, angle=pi/2):
        coords = []
        for i in range(2*points):
            a = angle + i*pi/points
            r = radius*(1 if i%2==0 else .44)
            coords.append((x+r*cos(a),y,z+r*sin(a)))
        self.plate(label,coords,slot,bone,.002)

    def waist_layer(self, label, z, height, slot, radius=.015, buckle=None):
        rx,ry=self.waist+radius,self.depth*.79+radius
        rows=[(z+t*height,0,.002,rx+w,ry+w) for t,w in ((-.5,-.003),(-.40,.002),(.40,.002),(.5,-.003))]
        self.rings(label,rows,slot,"Hips",segments=44,cuts=2,wave=.012)
        if buckle:
            y=-ry-.007
            self.plate("Fivela",self.rect(0,y,z,.040,height*.59),buckle,"Hips",.010)
            self.plate("Encaixe da fivela",self.rect(0,y-.004,z,.024,height*.36),"dark","Hips")

    @staticmethod
    def rect(x,y,z,w,h):
        return [(x-w/2,y,z-h/2),(x+w/2,y,z-h/2),(x+w/2,y,z+h/2),(x-w/2,y,z+h/2)]

    def pouch(self, x, z, slot="leather", w=.069, h=.082):
        y=self.fit(x,max(1.045,z),.034)
        self.ell("Bolsa estruturada",(x,y,z),(w*.53,.029,h*.52),slot,"Hips")
        self.plate("Aba da bolsa",[(x-w/2,y-.022,z+.027),(x+w/2,y-.022,z+.027),
                                    (x+w*.39,y-.032,z-.005),(x,y-.037,z-.019),
                                    (x-w*.39,y-.032,z-.005)],slot,"Hips")
        self.ell("Fecho da bolsa",(x,y-.039,z-.005),(.008,.005,.008),"metal","Hips",12,7)

    def buttons(self, path, slot, size=.007, offset=.023):
        for x,z in path:
            self.ell("Botão facetado",(x,self.fit(x,z,offset),z),(size,size*.48,size),slot,"Chest",12,7)

    def jacket(self, slot, lapel, piping, *, flare=.13, hem=.55, split=.032, tail=True):
        w,d=self.width,self.depth
        shell = [(1.002,0,.009,self.waist+.020,d*.80+.020),
                 (1.110,0,.009,self.waist+.029,d*.82+.019),
                 (1.250,0,.008,w*.91+.020,d+.015),
                 (1.364,0,.010,w*1.04+.014,d*.95+.017),
                 (1.414,0,.008,w*.87+.015,d*.78+.017),
                 (1.460,0,.004,.078,.065)]
        def opening(p, angle, t):
            if p.y<-d*.56 and sin(angle)<0:
                p.x += (.60+.42*t)*split*(1 if p.x>0 else -1)
            return p
        for s in (-1,1):
            arc = (-1.39,pi/2) if s>0 else (pi/2,pi+1.39)
            back=base.horizontal("Casaco sobreposto",shell,slot,self.rig,[base.body_weights(r[0]) for r in shell],
                                  segments=26,cuts=3,wave=.017,relief=opening,angular=arc,cap=False)
            base.hem(back,.005)
            x0=split+.026
            outline=[(s*(x0+.011),1.442),(s*(x0+.074),1.387),(s*(x0+.048),1.325),
                     (s*(x0+.065),1.300),(s*(x0-.020),1.162),(s*(x0-.032),1.283)]
            self.chest_plate("Lapela em duas dobras",outline,lapel,.033,.009)
            self.chest_line("Vivo da lapela",outline[:5],.003,piping,.042)
            self.chest_line("Costura do painel",[(s*x0,1.400),(s*x0,1.270),(s*(split+.012),1.11),
                                                  (s*(split+.015),1.035)],.0028,piping,.033)
            if tail:
                for front in (True,False):
                    sign=-1 if front else 1
                    reach=d*(1.01 if front else 1.20)
                    q=.066 if front else .076
                    h=hem+(.081 if front else 0)
                    rows=[(1.062,s*q,sign*reach,.061),(1.002,s*(q+.011),sign*(reach+.012),.069),
                          (.912,s*(q+.024),sign*(reach+.026),.071),(.768,s*(q+.043),sign*(reach+.033),.068),
                          ((h+.10),s*(q+flare*.71),sign*(reach+.054),.053),
                          (h,s*(q+flare),sign*(reach+.076),.029)]
                    rows=sorted(rows,reverse=True)
                    self.panel("Cauda de casaco com pregas",rows,slot,"Hips",drape=.012,uneven=.012)
                    for edge in (-1,1):
                        self.line("Filete de alfaiataria",[(cx+edge*(p-.004),y-.009,z) for z,cx,y,p in rows],
                                  .003,piping,"Hips")

    def strap(self, label, coords, width, slot, offset=.031):
        a,b=coords[0],coords[-1]
        d=Vector((b[1]-a[1],a[0]-b[0])).normalized()*width/2
        contour = [(x+d.x,z+d.y) for x,z in coords] + [(x-d.x,z-d.y) for x,z in reversed(coords)]
        self.chest_plate(label,contour,slot,offset,.008)

    def shoulder(self, side, slot, rim, count=3, wing=False, bulk=1):
        s,a,e,*_=self.limbs[side]
        bone=f"UpperArm.{side}"
        for i in range(count):
            t=i*.12
            p=a.lerp(e,t)
            sz=(.084-i*.012)*bulk
            self.ell("Placa sobreposta da ombreira",(p.x,.012,p.z+.036-i*.006),
                     (sz,.083*bulk,.058*bulk),slot,bone)
            outline=[(p.x+s*(x*bulk),-.064*bulk,p.z+z*bulk)
                     for x,z in ((-.049,.045),(.027,.073),(.079,.034),(.061,-.020),(.014,-.032))]
            self.plate("Friso da ombreira",outline,rim,bone,.012)
        if wing:
            for i in range(4):
                dx=.038+i*.021
                p=a.x+s*dx
                z=a.z+.078-i*.021
                contour=[(p-s*.042,-.079,z-.067),(p+s*.014,-.052,z+.046),
                         (p+s*(.092-i*.012),-.038,z+.082-i*.006),(p+s*.052,-.074,z-.014)]
                self.plate("Pena rígida da asa",contour,rim if i%2==0 else slot,bone,.022)

    def cuff(self, side, color, broad=.90):
        self.arm_layer(side,broad-.14,1.015,color,.017)
        self.arm_layer(side,broad-.16,broad-.12,"metal",.018)
        self.arm_layer(side,.96,.982,"trim",.020)

    def wrap_arms(self, slot, edge, count=7):
        for side,(_,_,elbow,wrist,*_) in self.limbs.items():
            for i in range(count):
                t=.22+.72*i/count
                p=elbow.lerp(wrist,t)
                self.tube("Faixa de punho em camadas",[(p,.043-.014*t,.046-.016*t),
                          (p.lerp(wrist,.060),.042-.014*t,.045-.016*t)],
                          edge if i==count-1 else slot,f"LowerArm.{side}",segments=22,cuts=1)

    def cloth_collar(self, label, slot, lower=1.41, upper=1.51, size=.077):
        return self.rings(label,[(lower,0,0,size+.014,size*.85),
                ((lower+upper)/2,0,.001,size,size*.82),(upper,0,.006,size*.87,size*.76)],
                slot,[{"Chest":1},{"Chest":.6,"Neck":.4},{"Neck":1}],segments=34,cuts=2,wave=.054)

    def omega(self):
        self.jacket("main","dark","accent",flare=.108,hem=.43,split=.050)
        self.chest_plate("Colete azul com ponta dupla",[(-.074,1.398),(0,1.334),(.075,1.398),(.085,1.11),
                         (.036,1.032),(0,1.079),(-.046,1.034),(-.082,1.118)],"under",.031)
        self.chest_line("Fecho central",[(0,1.325),(0,1.234),(0,1.104)],.004,"steel",.04)
        self.buttons([(.033,1.304),(.032,1.251),(.031,1.192),(.030,1.140)],"metal",.006,.039)
        self.cloth_collar("Gola alta do sobretudo","dark",upper=1.504)
        self.shoulder("R","trim","accent",3,True)
        for side in self.limbs:
            self.cuff(side,"main")
            for i in range(2):
                self.arm_layer(side,.68+i*.122,.71+i*.122,"accent",.019)
        self.waist_layer("Cinto suspenso",1.008,.052,"dark",.028,"metal")
        self.pouch(-.107,.957,"trim",.062,.084)
        self.odachi()

    def odachi(self):
        bone="Hips"
        mouth,tip=Vector((-.172,.030,1.051)),Vector((.201,.197,.275))
        mid=mouth.lerp(tip,.49)+Vector((-.085,.025,-.037))
        self.tube("Bainha curva do odachi",[(mouth,.031,.021),(mid,.024,.017),(tip,.014,.013)],
                  "black",bone,segments=18,cuts=9)
        self.tube("Lacre metálico da bainha",[(tip,.015,.014),(tip.lerp(mid,.096),.020,.016)],
                  "metal",bone)
        axis=(mouth-mid).normalized()
        hilt=mouth+axis*.221
        self.tube("Empunhadura do odachi",[(mouth,.024,.016),(hilt,.022,.014)],"main",bone)
        self.ell("Guarda do odachi",mouth+axis*.025,(.052,.023,.017),"metal",bone)
        self.ell("Pomo do odachi",hilt,(.025,.020,.022),"steel",bone)
        for i in range(6):
            p=mouth+axis*(.047+i*.023)
            self.tube("Enrolamento da empunhadura",[(p,.024,.017),(p+axis*.006,.024,.017)],
                      "accent",bone,segments=14,cuts=1)
        self.line("Laço do odachi",[(mouth.x,-.008,1.046),(-.114,-.104,1.008),(-.073,-.113,.989)],
                  .009,"trim",bone)

    def trovao(self):
        w=self.width
        for s,side in ((-1,"R"),(1,"L")):
            shape=[(s*.024,1.113),(s*.042,1.214),(s*(w-.021),1.436),
                   (s*(w+.017),1.405),(s*.130,1.255),(s*.102,1.171),(s*.062,1.124)]
            self.chest_plate("Aba do peitoral em V",shape,"accent",.027,.014)
            self.chest_line("Friso dourado do peitoral",shape[:3],.005,"trim",.047)
            for i in range(3):
                z=1.252+i*.064
                q=.075+i*.025
                self.chest_plate("Garrotes pretos da couraça",[(s*q,z-.022),(s*(q+.102),z+.031),
                                      (s*(q+.079),z-.016),(s*(q+.048),z-.031)],"dark",.053,.009)
            self.shoulder(side,"main","accent",2,False,.93)
            knee=self.limbs[side][-2]
            x,y,z=knee
            self.ell("Joelho dourado",(x,y-.046,z+.005),(.059,.035,.067),"metal",f"LowerLeg.{side}")
            self.badge("Estrela na joelheira",x,y-.082,z+.006,.041,"trim",f"LowerLeg.{side}",4)
        self.waist_layer("Cinturão da armadura",1.006,.057,"dark",.031,"metal")
        self.cloth_collar("Vedação da armadura","under",upper=1.589,size=.085)
        self.helmet()

    def helmet(self):
        self.rings("Elmo de concha",[(1.538,0,-.008,.058,.063),(1.570,0,.003,.098,.091),
             (1.624,0,.003,.106,.103),(1.701,0,.014,.103,.109),(1.768,0,.022,.073,.076),
             (1.798,0,.018,.009,.014)],"main","Head",segments=52,cuts=3)
        self.plate("Visor contínuo",[(-.095,-.080,1.681),(-.074,-.111,1.647),(-.023,-.120,1.652),
                   (0,-.120,1.619),(.023,-.120,1.652),(.074,-.111,1.647),(.095,-.080,1.681),
                   (.042,-.121,1.674),(0,-.128,1.689),(-.042,-.121,1.674)],"dark","Head",.009)
        self.badge("Fecho estelar do visor",0,-.132,1.664,.040,"accent","Head",4)
        for s in (-1,1):
            for i in range(3):
                q=.083+i*.019
                self.plate("Aleta do elmo",[(s*.059,-.126,1.639+i*.014),
                           (s*q,-.111,1.670+i*.015),(s*(.149+i*.008),-.040,1.715+i*.018),
                           (s*.111,-.065,1.650+i*.014)],"steel" if i%2==0 else "accent","Head",.011)
        self.tube("Crista preta do elmo",[((0,-.083,1.747),.024,.022),((0,-.020,1.810),.032,.028),
                  ((0,.057,1.855),.031,.034),((0,.138,1.817),.023,.023),((0,.157,1.758),.006,.008)],
                  "black","Head",segments=20,cuts=4)

    def cronos(self):
        for s in (-1,1):
            outline=[(s*.072,1.451),(s*.173,1.416),(s*.193,1.311),(s*.100,1.159),
                     (s*.042,1.138),(s*.091,1.314)]
            self.chest_plate("Colete vinho aberto",outline,"main",.026,.010)
            self.chest_line("Costura de couro do colete",outline[-3:]+outline[:1],.005,"contrast",.039)
            self.panel("Cauda dupla escura",[(1.023,s*.077,.158,.068),(.903,s*.098,.173,.067),
                        (.715,s*.135,.196,.061),(.536,s*.152,.218,.045),(.435,s*.176,.233,.035)],
                       "dark","Hips",drape=.017,uneven=.022)
            for i in range(3):
                x=s*(.056+i*.036)
                self.panel("Fita vinho",[(1.006,x,-.130,.014),(.922,x+s*.012,-.156,.015),
                           (.824,x+s*.025,-.182,.016),(.756+i*.040,x+s*.038,-.187,.008)],
                           "contrast","Hips",thickness=.004,uneven=.012)
        self.strap("Arnês diagonal",[(-.148,1.205),(0,1.278),(.158,1.412)],.034,"leather",.04)
        self.shoulder("L","metal","trim",3,False,1.10)
        self.waist_layer("Faixa turquesa",1.006,.090,"accent",.031,"metal")
        self.ell("Relógio de bolso aro bronze",(0,-.156,.980),(.053,.014,.053),"metal","Hips",32,10)
        self.ell("Mostrador do relógio",(0,-.168,.980),(.044,.010,.044),"bone","Hips",28,10)
        for i in range(12):
            a=i*TAU/12
            self.line("Índice do relógio",[(.032*cos(a),-.178,.98+.032*sin(a)),
                      (.038*cos(a),-.177,.98+.038*sin(a))],.0016,"dark","Hips")
        self.line("Ponteiros",[(0,-.182,1.009),(0,-.185,.980),(.027,-.182,.983)],.003,"dark","Hips")
        self.wrap_arms("contrast","metal",5)

    def azazel(self):
        self.jacket("main","under","accent",hem=.717,split=.038,flare=.070)
        self.chest_plate("Peitilho do terno",[(-.055,1.415),(0,1.438),(.056,1.415),(.049,1.197),
                         (0,1.162),(-.052,1.197)],"under",.031)
        self.chest_plate("Gravata branca",[(0,1.397),(.025,1.371),(.016,1.336),(.028,1.193),
                         (.004,1.151),(-.021,1.188),(-.013,1.335),(-.027,1.372)],"light",.049)
        for s,side in ((-1,"R"),(1,"L")):
            self.chest_line("Bordado da lapela",[(s*(.088+.027*sin(t*TAU*1.55)),1.205+t*.176)
                            for t in (i/18 for i in range(19))],.0023,"accent",.052)
            self.buttons([(s*(.067+.005*i),1.204+i*.019) for i in range(9)],"metal",.0027,.052)
            self.cuff(side,"white")
        self.chain([(.121,-.138,1.132),(.073,-.164,1.087),(.01,-.154,1.077),(-.053,-.149,1.116)],"metal","Chest")
        self.badge("Alfinete do terno",-.095,-.157,1.338,.015,"red","Chest",4)
        self.fedora()

    def fedora(self):
        def tilt(p, *_):
            p.z += .24*p.y-.17*p.x-.010
            return p
        self.rings("Aba inclinada do fedora",[(1.686,0,.031,.215,.207),(1.693,0,.030,.220,.212),
                   (1.704,0,.030,.209,.203),(1.710,0,.030,.125,.126)],
                   "light","Head",segments=56,cuts=2,wave=.020,relief=tilt)
        self.rings("Copa beliscada",[(1.701,0,.032,.128,.124),(1.743,0,.034,.120,.120),
                   (1.777,0,.039,.107,.104),(1.824,0,.047,.094,.103),(1.843,.010,.046,.082,.094)],
                   "light","Head",segments=56,cuts=3,wave=.051,relief=tilt)
        self.rings("Fita preta do fedora",[(1.704,0,.032,.132,.129),(1.724,0,.033,.128,.126),
                                            (1.739,0,.035,.126,.123)],
                   "black","Head",segments=52,cuts=2,relief=tilt)

    def chain(self, route, slot, bone):
        for i,(p,q) in enumerate(zip(route,route[1:])):
            a,b=Vector(p),Vector(q)
            for j in range(1+int((b-a).length/.014)):
                c=a.lerp(b,min(j*.014/(b-a).length,.99))
                d=(b-a).normalized()*.007
                e=Vector((-d.z,.001,d.x))*(.52 if j%2 else .78)
                points=[c+d*cos(TAU*k/12)+e*sin(TAU*k/12) for k in range(13)]
                self.line("Elo da corrente",points,.0019,slot,bone)

    def kaiser(self):
        for s,side in ((-1,"R"),(1,"L")):
            self.chest_plate("Barra vermelha do ombro",[(s*.108,1.427),(s*.133,1.397),
                             (s*.143,1.342),(s*.126,1.345)],"accent",.018)
            self.chest_line("Costura da camiseta",[(s*.135,1.388),(s*.167,1.319),
                            (s*.139,1.228),(s*.117,1.144)],.003,"under",.021)
            _,_,_,_,_,hip,knee,ankle=self.limbs[side]
            for j,(a,b,bone,col,r) in enumerate(((hip,knee,f"UpperLeg.{side}","light",.060),
                                               (knee,ankle,f"LowerLeg.{side}","accent",.042))):
                points=[(v.x+s*r,v.y-.019,v.z) for v in (a.lerp(b,.13),a.lerp(b,.56),a.lerp(b,.95))]
                self.line(f"Friso da calça {j}",points,.009,col,bone)
        self.cloth_collar("Decote canelado","dark",1.405,1.460,.066)
        self.waist_layer("Barra da camiseta",.992,.060,"main",.023)
        self.wrap_arms("accent","light",7)
        self.chain([(-.062,-.066,1.423),(-.085,-.121,1.343),(0,-.160,1.294),
                    (.086,-.120,1.347),(.070,-.066,1.418)],"steel","Chest")
        self.plate("Pingente",self.rect(0,-.173,1.275,.020,.037),"steel","Chest",.005)

    def oni(self, fire=False):
        for s,side in ((-1,"R"),(1,"L")):
            self.tube("Chifre curvo",[
                ((s*.073,-.010,1.715),.035,.029),((s*.114,-.013,1.773),.027,.024),
                ((s*(.140 if fire else .126),-.006,1.830),.017,.016),
                ((s*(.174 if fire else .131),.010,1.877 if fire else 1.845),.001,.001)],
                "dark" if fire else "bone","Head",segments=22,cuts=4,wave=.084)
            self.tube("Presa", [((s*.033,-.074,1.549),.009,.007),
                      ((s*.038,-.088,1.532),.006,.006),((s*.037,-.089,1.520),.001,.001)],
                      "bone","Head",segments=10)
            if fire:
                self.shoulder(side,"main","dark",3,True,1.17)
            else:
                z=1.381 if s<0 else 1.309
                x=s*(self.width-.033)
                self.panel("Retalho sobre o ombro",[(z+.055,x,-.062,.060),(z,x+s*.011,-.098,.073),
                           (z-.077,x+s*.027,-.119,.056),(z-.134,x+s*.031,-.100,.028)],
                           "main",f"UpperArm.{side}",drape=.010,uneven=.036)
            for i in range(3 if not fire else 4):
                x=s*(.036+i*.033)
                self.panel("Proteção de cintura rasgada",[(1.021,x,-.113,.037),(.933,x+s*.02,-.133,.035),
                       (.806-i*.016,x+s*.045,-.141,.041),(.700-i*.019,x+s*.066,-.163,.017)],
                       ("metal","main","dark","accent")[i] if fire else ("under","main","trim")[i],
                       "Hips",drape=.013,uneven=.039)
            if fire:
                self.ember_arm(side)
        self.panel("Pano traseiro rasgado",[(1.005,0,.132,.13),(.908,0,.141,.117),(.752,.011,.170,.088),
                  (.652,-.007,.182,.058)],"dark" if fire else "under","Hips",uneven=.064,drape=.023)
        self.waist_layer("Amarra serrilhada",1.005,.076,"dark" if fire else "trim",.027,"metal")
        self.wrap_arms("trim" if fire else "main","metal" if fire else "light",5)
        if fire:
            for sign in (-1,1):
                for i in range(4):
                    x=sign*(.041+i*.025)
                    path=[(x-.018,1.405),(x,1.357),(x-.022,1.321),(x+.019,1.272),(x+.006,1.233)]
                    self.chest_line("Contorno vulcânico",path,.007,"dark",.019)
                    self.chest_line("Fissura incandescente",path,.0034,"accent",.025)
                    self.chest_line("Ramificação incandescente",path[2:3]+[(x-.029,1.291)],.0023,"light",.027)
            self.broadsword()
        else:
            for s in (-1,1):
                for i in range(3):
                    z=1.175+i*.048
                    self.chest_line("Ranhura de costela",[(s*.034,z-.010),(s*.073,z+.014),
                                    (s*.109,z+.027)],.004,"trim",.019)

    def ember_arm(self, side):
        _,a,e,w,*_=self.limbs[side]
        for j,(root,tip,bone) in enumerate(((a,e,f"UpperArm.{side}"),(e,w,f"LowerArm.{side}"))):
            for i in range(3):
                path=[]
                for k in range(6):
                    t=.11+k*.154
                    p=root.lerp(tip,t)
                    p.y-= (.075 if j==0 else .047)*(1-.37*t)-.006*i
                    p.z+=(i-1)*.024+.012*((k%2)-.5)
                    path.append(p)
                self.line("Fissura no braço",path,.0028,"accent",bone)

    def broadsword(self):
        bone="Hips"
        x,y,z=.165,.208,1.190
        self.tube("Braçadeira da espada", [((x,y,z+.012),.026,.028),((x+.119,y,.988),.033,.030)],
                  "metal",bone,segments=16)
        self.plate("Espada de obsidiana",[(x-.096,y,1.115),(x+.083,y,1.188),(.448,y,.571),(.478,y,.325),
                  (.327,y,.417),(.175,y,.673),(.198,y,.792)],"main",bone,.044)
        self.line("Aresta em brasa",[(x+.083,y-.003,1.188),(.448,y-.003,.571),(.478,y-.003,.325),
                  (.327,y-.003,.417),(.175,y-.003,.673)],.011,"accent",bone)
        self.line("Sulco incandescente",[(x,y-.008,1.105),(.247,y-.008,.894),(.224,y-.008,.842),
                  (.345,y-.008,.591),(.385,y-.008,.464)],.006,"light",bone)
        self.ell("Guarda de pedra",(x,y,1.197),(.107,.047,.033),"metal",bone)
        self.tube("Punho envolto", [((x,y,1.193),.025,.024),((x-.096,y,1.373),.022,.020)],
                  "dark",bone,segments=16)

    def gang(self):
        self.jacket("dark","main","accent",tail=False,split=.046)
        self.shoulder("R","dark","accent",3,False,.93)
        self.shoulder("L","accent","trim",1,False,.83)
        self.chest_plate("Pala de gola",[(0,1.357),(-.083,1.439),(-.131,1.445),
                         (-.100,1.468),(.097,1.468),(.112,1.414)],"accent",.046)
        self.cloth_collar("Lenço carmim amarrado","accent",1.44,1.51,.083)
        self.panel("Ponta do lenço",[(1.463,.062,.054,.033),(1.405,.089,.084,.032),
                   (1.365,.146,.122,.021),(1.319,.181,.152,.003)],"accent","Chest",uneven=.013)
        self.waist_layer("Cinto de fivelas",1.006,.069,"leather",.029,"metal")
        for side,(s,*_,hip,knee,ankle) in self.limbs.items():
            p=hip.lerp(knee,.39)
            self.ell("Bolso cargo",(p.x+s*.053,-.048,p.z),(.043,.041,.079),"light",f"UpperLeg.{side}")
            self.plate("Aba do bolso cargo",self.rect(p.x+s*.064,-.085,p.z+.05,.065,.032),"dark",f"UpperLeg.{side}")
            self.arm_layer(side,.307,.394,"accent",.015)
        self.strap("Alça de carga",[(-.126,1.391),(-.067,1.300),(.048,1.150)],.032,"leather",.052)
        self.pouch(.106,.982,"dark",.065,.087)

    def rogue(self):
        self.jacket("main","under","trim",flare=.057,hem=.665,split=.018)
        self.cloth_collar("Gola de máscara","dark",1.44,1.579,.087)
        self.ell("Máscara do vapor",(0,-.064,1.553),(.075,.053,.043),"under","Head")
        folds=[(1.537,.018,0,.075,.073),(1.580,.010,.036,.105,.095),
               (1.658,.000,.017,.118,.112),(1.728,-.014,.029,.117,.119),
               (1.788,-.027,.043,.082,.100),(1.822,-.042,.057,.020,.045)]
        self.rings("Capuz drapeado",folds,"main","Head",segments=38,cuts=3,wave=.054,
                   angular=(-.57,pi+.57),cap=False)
        for s in (-1,1):
            self.line("Pesponto grosso do capuz",[(s*.075,-.046,1.531),(s*.092,-.071,1.611),
                      (s*.100,-.090,1.680),(s*.065,-.062,1.757),(-.022,-.031,1.783)],
                      .008,"accent","Head")
        self.wrap_arms("light","accent",8)
        self.waist_layer("Cinto utilitário",1.004,.056,"dark",.027,"metal")
        self.pouch(-.100,.972,"main")
        self.pouch(.107,.882,"leather",.080,.108)
        self.strap("Bandoleira",[(-.143,1.405),(-.051,1.289),(.046,1.215),(.104,1.102)],.024,"under",.040)

    def azrael(self):
        cap=[(1.408,0,.013,self.width*.94,self.depth*.89),
             (1.438,0,.031,self.width*.89,self.depth*.82),
             (1.480,0,.013,.070,.071)]
        self.rings("Manto sobre o ombro",cap,"accent", "Chest",segments=36,cuts=3,wave=.088,
                   angular=(-1.15,pi+1.16),cap=False)
        for s in (-1,1):
            self.panel("Capa longa estrelada",[(1.426,s*.076,.104,.083),(1.302,s*.108,.128,.105),
                       (1.133,s*.133,.160,.110),(.899,s*.163,.206,.115),
                       (.711,s*.199,.232,.116),(.541,s*.235,.272,.106)],
                       "main","Chest",drape=.024,uneven=.058)
            for i in range(6):
                z=1.305-i*.111
                x=s*(.108+i*.021+.041*cos(i*2.5))
                y=.137+i*.028
                self.badge("Constelação do manto",x,y+.020,z,.013+.002*(i%3),"light","Chest",4)
            self.panel("Painel dianteiro do manto",[(1.428,s*.098,-.088,.062),(1.361,s*.105,-.139,.055),
                       (1.254,s*.099,-.154,.054),(1.108,s*.104,-.142,.050),
                       (.937,s*.130,-.124,.034)],"accent","Chest",drape=.010,uneven=.026)
            self.badge("Estrela da lapela",s*.109,-.169,1.273,.029,"light","Chest",5)
        self.buttons([(0,1.414),(0,1.366),(0,1.315)],"metal",.008,.033)
        self.waist_layer("Cinto branco do uniforme",1.005,.051,"light",.026,"metal")
        self.cloth_collar("Gola do uniforme","under")

    def newt(self):
        self.jacket("main","trim","light",flare=.067,hem=.628,split=.053)
        self.chest_plate("Colete verde sobre camisa",[(-.080,1.333),(-.046,1.385),(0,1.331),
                         (.046,1.385),(.084,1.333),(.052,1.064),(0,1.107),(-.050,1.064)],"under",.037)
        self.chest_plate("Camisa rígida",[(-.034,1.393),(-.041,1.442),(0,1.466),(.041,1.441),
                         (.034,1.393),(0,1.332)],"light",.049)
        self.chest_plate("Gravata-borboleta",[(-.054,1.437),(-.043,1.395),(0,1.413),
                         (.045,1.395),(.053,1.437),(0,1.421)],"contrast",.060)
        self.buttons([(0,1.405)],"metal",.009,.064)
        self.buttons([(0,1.285),(0,1.239),(0,1.198),(0,1.149)],"accent",.006,.049)
        self.pouch(-.112,.921,"leather",.078,.087)
        self.briefcase()

    def briefcase(self):
        _,_,_,_,p,*_=self.limbs["R"]
        x=p.x-.035
        y=p.y-.019
        z=p.z-.177
        bone="Hand.R"
        body=[(x-.116,y,z-.083),(x-.111,y,z+.080),(x+.114,y,z+.080),
              (x+.126,y,z+.063),(x+.122,y,z-.069),(x+.108,y,z-.086)]
        self.plate("Maleta de couro",body,"leather",bone,.066)
        self.line("Moldura da maleta",[(a,b-.007,c) for a,b,c in body+body[:1]],.006,"accent",bone)
        self.line("Alça da maleta",[(x-.053,y+.026,z+.069),(x-.038,y+.030,z+.137),
                  (x+.032,y+.031,z+.137),(x+.049,y+.028,z+.070)],.011,"dark",bone)
        for s in (-1,1):
            self.plate("Correia da maleta",self.rect(x+s*.066,y-.015,z,.021,.163),"dark",bone)
            self.plate("Fivela da maleta",self.rect(x+s*.066,y-.020,z+.040,.032,.025),"metal",bone)

    def andromeda(self):
        self.chest_plate("Túnica cruzada",[(.099,1.408),(.133,1.354),(.028,1.154),(-.075,1.072),
                         (-.101,1.292),(-.067,1.343),(-.055,1.265)],"main",.032,.009)
        self.strap("Vivo da túnica",[(.106,1.398),(.028,1.271),(-.067,1.163)],.022,"trim",.046)
        for s in (-1,1):
            for i in range(3):
                x=s*(.115+i*.012)
                self.chest_line("Amarra de ombro",[(x,1.382),(x+s*.019,1.346)],.004,"accent",.044)
            self.panel("Saia em envelope",[(1.005,s*.068,-.124,.073),(.911,s*.091,-.142,.093),
                       (.821,s*.112,-.134,.093),(.748+s*.038,s*.136,-.123,.062)],
                       "main","Hips",drape=.022,uneven=.021)
            self.panel("Faixa atrás da saia",[(1.004,s*.070,.114,.067),(.902,s*.087,.132,.081),
                       (.779,s*.111,.150,.077),(.686,s*.128,.173,.050)],
                       "under","Hips",drape=.017,uneven=.029)
        self.cloth_collar("Cachecol cor de areia","accent",1.412,1.525,.090)
        self.cloth_collar("Dobra superior do cachecol","light",1.452,1.510,.094)
        self.panel("Ponta longa do cachecol",[(1.463,-.063,.070,.048),(1.323,-.099,.138,.060),
                    (1.196,-.143,.154,.060),(1.065,-.167,.184,.047),
                    (.892,-.235,.211,.034)],"accent","Chest",drape=.011,uneven=.033)
        self.waist_layer("Faixa da túnica",1.020,.071,"contrast",.032,"metal")
        self.crescent(.073,-.080,1.707,.026,"dark","Head")

    def crescent(self, x, y, z, r, slot, bone, angle=.0):
        contour=[]
        for i in range(19):
            a=.32+5.64*i/18
            contour.append((r*cos(a),r*sin(a)))
        for i in range(18,-1,-1):
            a=.42+5.44*i/18
            contour.append((r*(cos(a)*.82+.34),r*sin(a)*.83))
        coords=[(x+a*cos(angle)-b*sin(angle),y,z+a*sin(angle)+b*cos(angle)) for a,b in contour]
        self.plate("Lua crescente em relevo",coords,slot,bone)

    def moon(self):
        self.jacket("main","trim","accent",flare=.085,hem=.420,split=.048)
        self.cloth_collar("Gola com fecho alto","under",1.403,1.510,.072)
        self.chest_plate("Jabô de seda",[(-.049,1.446),(0,1.465),(.049,1.446),(.027,1.389),
                         (.044,1.322),(.018,1.274),(0,1.292),(-.025,1.264),(-.038,1.325),
                         (-.016,1.382)],"light",.048)
        self.chest_line("Prega do jabô",[(0,1.422),(-.009,1.394),(.014,1.354),(.021,1.308)],
                        .004,"white",.055)
        self.buttons([(0,1.387),(.034,1.245),(.031,1.201),(.027,1.153),(.022,1.103)],"metal",.008,.050)
        for s,side in ((-1,"R"),(1,"L")):
            self.crescent(s*.112,-.139,1.337,.032,"accent","Chest",s*.40)
            self.crescent(s*.162,.228,.699,.029,"accent","Hips")
            self.cuff(side,"trim")
        self.waist_layer("Cinto com prata",1.006,.046,"under",.023,"metal")
        self.rapier()

    def rapier(self):
        start,end=Vector((.143,.043,1.028)),Vector((-.075,.139,.361))
        p=start.lerp(end,-.235)
        self.tube("Bainha de rapier",[(start,.017,.014),(end,.006,.007)],"dark","Hips",segments=14)
        self.tube("Empunhadura da rapier",[(start,.020,.017),(p,.013,.014)],"trim","Hips",segments=14)
        self.ell("Guarda da rapier",start,(.062,.027,.021),"metal","Hips",22,10)
        self.line("Arco do copo",[start+Vector((.052,0,0)), start+Vector((.043,-.025,.087)),p],
                  .005,"accent","Hips")

    def build(self, textures):
        self.torso()
        self.limbs_and_shoes()
        self.face()
        self.hair()
        outfits = {"Omega": self.omega, "TrovaoBranco": self.trovao, "Cronos": self.cronos,
                   "Azazel": self.azazel, "Kaiser": self.kaiser, "OniComum": self.oni,
                   "OniEspadaFogo": lambda: self.oni(fire=True), "GangueMembro": self.gang,
                   "LadraoVapor": self.rogue, "Azrael": self.azrael, "Newt": self.newt,
                   "Andromeda": self.andromeda, "MestreDaLua": self.moon}
        outfits[self.name]()
        pieces = [o for o in bpy.context.scene.objects if o.type == "MESH"]
        materials = {}
        for piece in pieces:
            slot = piece.data.materials[0].name
            kind = GROUPS.get(slot, "Cloth")
            if kind not in materials:
                materials[kind] = fbx_material(kind, textures)
            uv = piece.data.uv_layers.active.data
            if kind == "Cloth":
                row,col=divmod(SLOTS.index(TRIMS.get(slot,slot)),4)
                for p in uv:
                    p.uv = ((col+.024+min(1,max(0,p.uv.x))*.952)/4,
                            (3-row+.024+min(1,max(0,p.uv.y))*.952)/4)
            elif slot in {"skin","skin-shadow"}:
                v=.53 if slot=="skin" else .23
                for p in uv:
                    p.uv = (.72+.05*p.uv.x,v+.050*p.uv.y)
            piece.data.materials[0] = materials[kind]
            for vertex in piece.data.vertices:
                vertex.co *= self.height
        base.combine(self.name+"_Body", pieces)
        bpy.context.view_layer.objects.active = self.rig
        self.rig.select_set(True)
        bpy.ops.object.mode_set(mode="EDIT")
        for bone in self.rig.data.edit_bones:
            bone.head *= self.height
            bone.tail *= self.height
        bpy.ops.object.mode_set(mode="OBJECT")
        return tuple(sorted(materials))


def fbx_material(kind, textures):
    mat = bpy.data.materials.new(unity_material(kind))
    mat.use_nodes = True
    nodes, links = mat.node_tree.nodes, mat.node_tree.links
    bsdf = nodes.get("Principled BSDF")
    bsdf.inputs["Roughness"].default_value = .68 if kind == "Cloth" else .48
    color = nodes.new("ShaderNodeTexImage")
    color.image = bpy.data.images.load(str(textures / f"{kind}.png"))
    links.new(color.outputs["Color"],bsdf.inputs["Base Color"])
    if kind == "Cloth":
        normal = nodes.new("ShaderNodeTexImage")
        normal.image = bpy.data.images.load(str(textures / "ClothNormal.png"))
        normal.image.colorspace_settings.name = "Non-Color" if bpy.app.build_options.opencolorio else "Linear"
        bump = nodes.new("ShaderNodeNormalMap")
        bump.inputs["Strength"].default_value = .24
        links.new(normal.outputs["Color"],bump.inputs["Color"])
        links.new(bump.outputs["Normal"],bsdf.inputs["Normal"])
    return mat


def texture_guid(textures, name, kind):
    meta = textures / f"{kind}.png.meta"
    try:
        content = meta.read_text(encoding="utf-8-sig")
    except FileNotFoundError:
        return guid(f"textures/{name}/{kind}")
    match = re.search(r"(?m)^guid:[ \t]*([0-9a-fA-F]{32})[ \t]*$", content)
    if not match:
        raise ValueError(f"GUID Unity inválido: {meta}")
    return match[1].lower()


def unity_mat(name, textures, directory, kind, shader):
    mat_name=unity_material(kind)
    asset=f"materials/{name}/{kind}"
    path=directory/f"{mat_name}.mat"
    albedo=texture_guid(textures,name,kind)
    cloth=kind=="Cloth"
    shadow, mid = ("{r: .49, g: .37, b: .46, a: 1}", "{r: .80, g: .71, b: .78, a: 1}")
    if kind == "Face":
        shadow, mid = ("{r: .64, g: .43, b: .49, a: 1}", "{r: .91, g: .75, b: .73, a: 1}")
    normal_ref=(f"fileID: 2800000, guid: {texture_guid(textures,name,'ClothNormal')}, type: 3"
                if cloth else "fileID: 0")
    keywords="\n  - _NORMALMAP" if cloth else " []"
    path.write_text(f"""%YAML 1.1
%TAG !u! tag:unity3d.com,2011:
--- !u!21 &2100000
Material:
  serializedVersion: 8
  m_ObjectHideFlags: 0
  m_CorrespondingSourceObject: {{fileID: 0}}
  m_PrefabInstance: {{fileID: 0}}
  m_PrefabAsset: {{fileID: 0}}
  m_Name: {name}_{mat_name}
  m_Shader: {{fileID: 4800000, guid: {shader}, type: 3}}
  m_Parent: {{fileID: 0}}
  m_ModifiedSerializedProperties: 0
  m_ValidKeywords:{keywords}
  m_InvalidKeywords: []
  m_LightmapFlags: 4
  m_EnableInstancingVariants: 0
  m_DoubleSidedGI: 0
  m_CustomRenderQueue: -1
  stringTagMap: {{}}
  disabledShaderPasses: []
  m_LockedProperties:
  m_SavedProperties:
    serializedVersion: 3
    m_TexEnvs:
    - _BaseMap:
        m_Texture: {{fileID: 2800000, guid: {albedo}, type: 3}}
        m_Scale: {{x: 1, y: 1}}
        m_Offset: {{x: 0, y: 0}}
    - _BumpMap:
        m_Texture: {{{normal_ref}}}
        m_Scale: {{x: 1, y: 1}}
        m_Offset: {{x: 0, y: 0}}
    m_Ints: []
    m_Floats:
    - _AmbientStrength: 0.31
    - _BandSoftness: 0.007
    - _BumpScale: 0.24
    - _LightThreshold: 0.65
    - _OutlineEnabled: 1
    - _OutlineWidth: 0.004
    - _RimPower: 5
    - _RimStrength: 0.15
    - _ShadowThreshold: 0.43
    - _UseMidTone: 0
    m_Colors:
    - _BaseColor: {{r: 1, g: 1, b: 1, a: 1}}
    - _MidColor: {mid}
    - _OutlineColor: {{r: .024, g: .016, b: .028, a: 1}}
    - _ShadowColor: {shadow}
  m_BuildTextureStacks: []
""", encoding="utf-8")
    path.with_suffix(".mat.meta").write_text(
        f"fileFormatVersion: 2\nguid: {guid(asset)}\nNativeFormatImporter:\n  externalObjects: {{}}\n"
        "  mainObjectFileID: 2100000\n  userData: \n  assetBundleName: \n  assetBundleVariant: \n",
        encoding="utf-8")
    return mat_name,guid(asset)


def importer_meta(path, name, kinds, textures):
    shader = re.search(r"(?m)^guid: ([0-9a-f]{32})$",SHADER_META.read_text(encoding="utf-8"))[1]
    directory=textures/"Materials"
    directory.mkdir(exist_ok=True)
    folder_meta(directory,f"materials/{name}")
    refs=[unity_mat(name,textures,directory,kind,shader) for kind in kinds]
    template=TEMPLATE.read_text(encoding="utf-8")
    template=re.sub(r"(?m)^guid: [0-9a-f]+$",f"guid: {guid('models/'+name)}",template,count=1)
    remap="\n".join(f"  - first:\n      type: UnityEngine:Material\n      assembly: UnityEngine.CoreModule\n"
                    f"      name: {label}\n    second: {{fileID: 2100000, guid: {asset}, type: 2}}"
                    for label,asset in refs)
    template=template.replace("  externalObjects: {}","  externalObjects:\n"+remap,1)
    path.with_suffix(".fbx.meta").write_text(template,encoding="utf-8")


def export(path):
    result=bpy.ops.export_scene.fbx(filepath=str(path),object_types={"ARMATURE","MESH"},
        axis_forward="-Z",axis_up="Y",apply_unit_scale=True,apply_scale_options="FBX_SCALE_UNITS",
        armature_nodetype="NULL",use_armature_deform_only=False,add_leaf_bones=False,bake_anim=False,
        path_mode="RELATIVE")
    if "FINISHED" not in result or not path.is_file() or not path.stat().st_size:
        raise RuntimeError(f"FBX não exportado: {path}")


def verify(path, kinds, textures):
    base.reset()
    result=bpy.ops.import_scene.fbx(filepath=str(path),use_image_search=False)
    if "FINISHED" not in result:
        raise RuntimeError(f"FBX não reimportado: {path}")
    objects=list(bpy.context.scene.objects)
    meshes=[o for o in objects if o.type=="MESH"]
    rigs=[o for o in objects if o.type=="ARMATURE"]
    if len(rigs)!=1 or not meshes:
        raise ValueError(f"{path.stem}: esperado um rig e pelo menos uma malha")
    rig=rigs[0]
    hierarchy={b.name: b.parent.name if b.parent else None for b in rig.data.bones}
    if hierarchy != HIERARCHY:
        raise ValueError(f"{path.stem}: hierarquia incompatível: {hierarchy}")
    corners, materials, polygons, vertices, uv_layers = [],{},0,0,0
    for obj in meshes:
        mesh=obj.data
        if not mesh.polygons or not mesh.uv_layers.active:
            raise ValueError(f"{path.stem}: malha vazia ou sem UV em {obj.name}")
        if any(not isfinite(v) or not -.001<=v<=1.001
               for loop in mesh.uv_layers.active.data for v in loop.uv):
            raise ValueError(f"{path.stem}: coordenada UV inválida em {obj.name}")
        if not any(m.type=="ARMATURE" and m.object==rig for m in obj.modifiers):
            raise ValueError(f"{path.stem}: skinning ausente em {obj.name}")
        for v in mesh.vertices:
            active=[i for i in v.groups if i.weight>.00001]
            if (not active or len(active)>4 or abs(sum(i.weight for i in active)-1)>.004
                    or any(obj.vertex_groups[i.group].name not in hierarchy for i in active)):
                raise ValueError(f"{path.stem}: pesos inválidos em {obj.name} v{v.index}")
        for p in mesh.polygons:
            mat=mesh.materials[p.material_index] if p.material_index<len(mesh.materials) else None
            if mat is None:
                raise ValueError(f"{path.stem}: polígono sem material em {obj.name}")
            materials[mat.name]=mat
        corners.extend(obj.matrix_world@Vector(corner) for corner in obj.bound_box)
        polygons+=len(mesh.polygons)
        vertices+=len(mesh.vertices)
        uv_layers+=len(mesh.uv_layers)
    if set(materials)!={unity_material(k) for k in kinds}:
        raise ValueError(f"{path.stem}: materiais FBX inesperados: {tuple(materials)}")
    for kind in kinds:
        mat=materials[unity_material(kind)]
        expected={textures/f"{kind}.png"}
        if kind=="Cloth":
            expected.add(textures/"ClothNormal.png")
        imported={Path(bpy.path.abspath(node.image.filepath)).resolve() for node in mat.node_tree.nodes
                  if node.type=="TEX_IMAGE" and node.image}
        if not expected.issubset(imported):
            raise ValueError(f"{path.stem}: texturas não vinculadas em {kind}: {expected-imported}")
    if any(not isfinite(v) for p in corners for v in p):
        raise ValueError(f"{path.stem}: bounding box não finita")
    lo,hi=(Vector(fn(p[i] for p in corners) for i in range(3)) for fn in (min,max))
    dimensions=hi-lo
    if not (.65<dimensions.x<2.1 and .14<dimensions.y<1.2 and 1.5<dimensions.z<2.6 and
            -.03<=lo.z<.055):
        raise ValueError(f"{path.stem}: bounding box ou escala inválida: {lo} a {hi}")
    return (len(meshes),polygons,vertices,uv_layers,len(hierarchy),len(materials),tuple(dimensions)),lo,hi


def cel_preview_material(mat):
    nodes, links = mat.node_tree.nodes, mat.node_tree.links
    bsdf=next(n for n in nodes if n.type=="BSDF_PRINCIPLED")
    albedo=bsdf.inputs["Base Color"].links[0].from_socket
    output=next(n for n in nodes if n.type=="OUTPUT_MATERIAL")
    diffuse=nodes.new("ShaderNodeBsdfDiffuse")
    diffuse.inputs["Color"].default_value=(.80,.80,.80,1)
    if bsdf.inputs["Normal"].is_linked:
        links.new(bsdf.inputs["Normal"].links[0].from_socket,diffuse.inputs["Normal"])
    capture=nodes.new("ShaderNodeShaderToRGB")
    links.new(diffuse.outputs[0],capture.inputs[0])
    ramp=nodes.new("ShaderNodeValToRGB")
    ramp.color_ramp.interpolation="CONSTANT"
    is_face=mat.name==unity_material("Face")
    shade=("bc8e97","fff2e8") if is_face else ("9082a4","fff7ee")
    ramp.color_ramp.elements[1].position=.42
    for node,value in zip(ramp.color_ramp.elements,shade):
        node.color=(*rgb(value),1)
    links.new(capture.outputs["Color"],ramp.inputs["Fac"])
    mix=nodes.new("ShaderNodeMixRGB")
    mix.blend_type="MULTIPLY"
    mix.inputs[0].default_value=1
    links.new(ramp.outputs["Color"],mix.inputs[1])
    links.new(albedo,mix.inputs[2])
    emission=nodes.new("ShaderNodeEmission")
    links.new(mix.outputs[0],emission.inputs["Color"])
    links.new(emission.outputs[0],output.inputs["Surface"])


def render_preview(path, lo, hi, name):
    scene=bpy.context.scene
    scene.render.engine="BLENDER_EEVEE"
    scene.eevee.taa_render_samples=12
    scene.world=bpy.data.worlds.new("Estúdio VAT")
    scene.world.use_nodes=True
    scene.world.node_tree.nodes["Background"].inputs["Color"].default_value=(*rgb("2c3549"),1)
    scene.world.node_tree.nodes["Background"].inputs["Strength"].default_value=.75
    scene.view_settings.view_transform="Standard"
    scene.render.resolution_x=530
    scene.render.resolution_y=630
    scene.render.resolution_percentage=100
    scene.render.use_freestyle=True
    ink=bpy.context.view_layer.freestyle_settings.linesets[0]
    ink.select_silhouette=False
    ink.select_crease=False
    ink.select_border=False
    ink.select_external_contour=True
    ink.linestyle=bpy.data.linestyles.new("Nanquim")
    ink.linestyle.color=(.018,.011,.026)
    ink.linestyle.thickness=2.2
    scene.render.image_settings.file_format="PNG"
    scene.render.image_settings.color_mode="RGB"
    scene.render.filepath=str(path)
    for mat in bpy.data.materials:
        if mat.name.startswith("VAT_"):
            cel_preview_material(mat)
    rig = next(o for o in scene.objects if o.type=="ARMATURE")
    for sign,side in ((-1,"R"),(1,"L")):
        pose = rig.pose.bones[f"UpperArm.{side}"]
        axis = (rig.matrix_world@pose.bone.matrix_local).to_3x3().inverted()@Vector((0,1,0))
        pose.rotation_mode = "QUATERNION"
        pose.rotation_quaternion = Quaternion(axis,.52*sign)
    for label, direction, energy in (
        ("Principal",(-3.0,-4.0,6.0),2.20),("Preenchimento",(4.0,-4.0,2.0),.45),
        ("Recorte",(.5,4.0,3),1.16),
    ):
        data=bpy.data.lights.new(label,"SUN")
        data.energy=energy
        lamp=bpy.data.objects.new(label,data)
        scene.collection.objects.link(lamp)
        lamp.rotation_euler=(-Vector(direction)).to_track_quat("-Z","Y").to_euler()
    camera=bpy.data.objects.new("Enquadramento",bpy.data.cameras.new("Enquadramento"))
    scene.collection.objects.link(camera)
    scene.camera=camera
    focus=Vector(((lo.x+hi.x)*.23,0,(lo.z+hi.z)*.51))
    side=-1 if name in {"Omega","TrovaoBranco","LadraoVapor","Newt"} else 1
    camera.location=(side*1.46,-4.6,focus.z+.20)
    camera.rotation_euler=(focus-camera.location).to_track_quat("-Z","Y").to_euler()
    camera.data.type="ORTHO"
    camera.data.ortho_scale=(hi.z-lo.z)*1.12
    bpy.ops.render.render(write_still=True)
    if not path.is_file() or not path.stat().st_size:
        raise RuntimeError(f"Preview não renderizado: {path}")


def contact_sheet(folder, names):
    from PIL import Image, ImageDraw, ImageFont

    w,h=230,280
    ncols=min(len(names),5)
    nrows=(len(names)+ncols-1)//ncols
    sheet=Image.new("RGB",(ncols*w+24,nrows*h+65),"#151b2b")
    draw=ImageDraw.Draw(sheet)
    font_name = None
    for candidate in ("DejaVuSans.ttf","Arial.ttf"):
        try:
            title_font = ImageFont.truetype(candidate,20,layout_engine=ImageFont.Layout.BASIC)
            font_name = candidate
            break
        except OSError:
            continue
    if font_name is None:
        title_font = ImageFont.load_default_imagefont()
        caption_font = title_font
    else:
        caption_font = ImageFont.truetype(font_name,16,layout_engine=ImageFont.Layout.BASIC)

    def caption(text):
        return text if font_name else normalize("NFKD",text).encode("ascii","ignore").decode("ascii")

    draw.text((17,11),caption("VÍNCULOS ALÉM DO TEMPO  /  ELENCO"),font=title_font,fill="#f2ddad")
    headings={"TrovaoBranco":"Trovão Branco","OniComum":"Oni Comum","OniEspadaFogo":"Oni da Espada de Fogo",
              "GangueMembro":"Membro da Gangue","LadraoVapor":"Ladrão do Vapor","Andromeda":"Andrômeda",
              "MestreDaLua":"Mestre da Lua","Omega":"Ômega"}
    for i,name in enumerate(names):
        x,y=12+(i%ncols)*w,46+(i//ncols)*h
        with Image.open(folder/f"{name}_preview.png") as opened:
            preview=opened.copy()
        preview.thumbnail((w-10,h-27),Image.Resampling.LANCZOS)
        sheet.paste(preview,(x+(w-preview.width)//2,y))
        draw.text((x+w//2,y+h-17),caption(headings.get(name,name)),font=caption_font,
                  fill="#e3e8f3",anchor="mm")
    sheet.save(folder/"contact_sheet.png",optimize=True)


def main():
    site.addsitedir(site.getusersitepackages())
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--output",type=Path,default=MODELS)
    parser.add_argument("--textures",type=Path,default=TEXTURES)
    parser.add_argument("--previews",type=Path,default=PREVIEWS)
    parser.add_argument("--only",nargs="+",choices=tuple(BUILD))
    args=parser.parse_args(sys.argv[sys.argv.index("--")+1:] if "--" in sys.argv else [])
    names=list(dict.fromkeys(args.only or BUILD))
    output,textures,previews=(p.resolve() for p in (args.output,args.textures,args.previews))
    from PIL import Image

    for name in names:
        for kind in MAPS:
            path=textures/name/f"{kind}.png"
            with Image.open(path) as image:
                if image.size != (SIZE,SIZE) or image.format != "PNG":
                    raise ValueError(f"Mapa deve ser PNG {SIZE}×{SIZE}: {path}")
    output.mkdir(exist_ok=True,parents=True)
    previews.mkdir(exist_ok=True,parents=True)
    folder_meta(output,"models")
    print(f"Esculturas: {len(names)}; Blender {bpy.app.version_string}",flush=True)
    rows=[]
    for name in names:
        path=output/f"{name}.fbx"
        kinds=Character(name).build(textures/name)
        export(path)
        importer_meta(path,name,kinds,textures/name)
        row,lo,hi=verify(path,kinds,textures/name)
        rows.append((name,*row))
        render_preview(previews/f"{name}_preview.png",lo,hi,name)
        print(f"Reimportado e renderizado: {name}",flush=True)
    contact_sheet(previews,names)
    print("\nModelo            | Malhas | Polígonos | Vértices | UVs | Ossos | Materiais | Dimensões XYZ (m) | Estado")
    for name,meshes,polys,verts,uv,bones,mats,dims in rows:
        bbox=" × ".join(f"{d:.3f}" for d in dims)
        print(f"{name:17} | {meshes:6} | {polys:9} | {verts:8} | {uv:3} | {bones:5} | {mats:9} | {bbox} | OK")
    print(f"Validados: {len(rows)}/{len(names)} FBXs; {len(rows)} previews e 1 folha de contato",flush=True)


if __name__=="__main__":
    main()
