"""Sculpt, skin and export the campaign creature lineup in Blender 4.2."""

import argparse
from math import cos, pi, sin
from pathlib import Path
import sys
from uuid import NAMESPACE_URL, uuid5

import bpy
from mathutils import Vector

sys.path.insert(0, str(Path(__file__).resolve().parent))
from build_campaign_batch1 import join, mesh, reconstruction_ratio, shade
from build_trio_hybrid import MODELS, TEXTURES, export_fbx, image_map, ink_material
from campaign_creature_rigs import BIPEDS, CREATURES, hierarchy
from character_texture_meta import metadata


# Height scale, trunk profiles (front to rear), head and accent palette.
QUADRUPEDS = {
    "fubuki": (.59, .83, .25, .35, .82, "d7dce7", "f8f4ec", "8795af", "312d38"),
    "dragao_filhote": (.77, .84, .30, .35, 1.16, "28232d", "655241", "d6a043", "ffd063"),
    "lobo_meianoite": (1.30, 1.36, .30, .34, .87, "292934", "464555", "161820", "d9b779"),
    "lobo_void": (1.07, 1.13, .33, .37, .94, "211f2d", "353743", "31b582", "96efb3"),
    "elemental_de_neve": (2.25, 1.49, .50, .55, .66, "dddce6", "f3eee1", "64acdf", "a7edff"),
    "john_montaria": (1.75, 1.55, .31, .38, .85, "2a2228", "c4a78e", "ee5633", "ffb749"),
}

BIPED_ART = {
    "cogumelo_golem": (2.5, "46674c", "755198", "b6a7d4", "e6e2a8"),
    "nightslasher": (2.12, "212135", "513146", "302d50", "f37b9a"),
}

VOLUMES = dict(zip(CREATURES, ("I10_fubuki", "cogumelo_golem", "dragao_filhote",
    "lobo_meianoite", "I13_lobo", "I09_elemental_de_neve", "nightslasher_b",
    "I16_john_cavaleiro_fantasma")))


def painted_maps(folder, colors, kind):
    from PIL import Image, ImageDraw

    folder.mkdir(parents=True, exist_ok=True)
    metadata(folder.with_suffix(".meta"), folder=True)
    materials = {}
    for slot, color in zip(("Hide", "Plate", "Accent", "Glow"), colors):
        rgb = tuple(int(color[i:i+2], 16) for i in (0, 2, 4))
        w = 2048
        image = Image.new("RGB", (w, w), rgb)
        draw = ImageDraw.Draw(image)
        tone = lambda factor: tuple(min(255, int(c*factor)) for c in rgb)
        if slot != "Glow":
            for repeat in (-1, 0, 1):
                x = repeat*1024
                dark = [(x-110, 0), (x+290, 0), (x+425, 680),
                        (x+350, 1150), (x+545, 2048), (x-150, 2048)]
                draw.polygon(dark, fill=tone(.74))
                draw.line(dark[1:-1], fill=tone(.53), width=8)
                draw.polygon([(x+420,0),(x+507,0),(x+665,675),
                              (x+625,1130),(x+733,2048),(x+630,2048),
                              (x+515,1150),(x+555,685)], fill=tone(1.12))
            if kind == "golem" and slot == "Plate":
                for i in range(122):
                    x, y, r = (i*743) % w, (i*537) % w, 8 + i*11 % 28
                    draw.ellipse((x-r, y-r, x+r, y+r), fill=tone(1.44))
            else:
                for i in range(96):
                    x, y = (i*379) % w, (i*419) % w
                    draw.line([(x,y),(x+16,y+8),(x+42,y+38)],
                              fill=tone(.68), width=3+(i % 4))
        path = folder/f"{slot}.png"
        image.save(path)
        metadata(path.with_suffix(".png.meta"))
        texture = image_map(folder, slot)
        texture.pack()
        materials[slot] = ink_material(f"VAT_Creature_{slot}", shade(color), texture)
    return materials


def cubic(p0, p1, p2, p3, t):
    return .5*((2*p1)+(-p0+p2)*t+(2*p0-5*p1+4*p2-p3)*t*t+
               (-p0+3*p1-3*p2+p3)*t*t*t)


class Sculpt:
    def __init__(self, kind, materials, scale):
        self.kind, self.materials, self.scale = kind, materials, scale
        self.spec = hierarchy(kind)
        self.bones = {}
        self.surfaces = []

    def bone(self, name, head, tail):
        self.bones[name] = (Vector(head)*self.scale, Vector(tail)*self.scale)

    def form(self, name, controls, slot, chain, *, facets=32, steps=6, ridge=.035):
        points = [Vector(p[:3]) for p in controls]
        profiles = [Vector(p[3:]) for p in controls]
        path, widths = [], []
        for i in range(len(points)-1):
            indices = (max(0,i-1), i, i+1, min(i+2,len(points)-1))
            for j in range(steps):
                frac = j/steps
                path.append(cubic(*(points[k] for k in indices), frac))
                widths.append(cubic(*(profiles[k] for k in indices), frac))
        path.append(points[-1])
        widths.append(profiles[-1])
        axis = Vector((1, 0, 0))
        overall = (points[-1]-points[0]).normalized()
        if abs(overall.dot(axis)) > .72:
            axis = Vector((0, 1, 0))
        rings = []
        for i, (p, (a, b)) in enumerate(zip(path, widths)):
            vector = (path[min(i+1,len(path)-1)]-path[max(0,i-1)]).normalized()
            horizontal = (axis-axis.dot(vector)*vector).normalized()
            vertical = vector.cross(horizontal)
            ring = []
            for j in range(facets):
                t = 2*pi*j/facets
                fluting = 1+ridge*(cos(t*3+i*.18)+.42*sin(7*t-i*.14))
                ring.append((p+horizontal*cos(t)*max(.002,a)*fluting+
                             vertical*sin(t)*max(.002,b)*fluting)*self.scale)
            rings.append(ring)
        self.surfaces.append((mesh(name,rings,self.materials[slot],wrap=True,cap=True), chain))

    def taper(self, name, a, b, c, width, slot, chain, *, depth=.52, sides=8):
        self.form(name, [(*a,width*.66,width*depth),(*b,width,width*depth),
                         (*c,.003,.003)], slot, chain, facets=sides, steps=4, ridge=.09)

    def membrane(self, name, points, slot, chain):
        starts, tips = zip(*points)
        rows = []
        for j in range(9):
            f = j/8
            rows.append([(Vector(a).lerp(Vector(b),f)+Vector((0,.025*sin(pi*f),0)))*self.scale
                         for a,b in zip(starts,tips)])
        surface = mesh(name, rows, self.materials[slot])
        solidify = surface.modifiers.new("Membrane thickness", "SOLIDIFY")
        solidify.thickness = .008*self.scale
        bpy.context.view_layer.objects.active = surface
        bpy.ops.object.modifier_apply(modifier=solidify.name)
        self.surfaces.append((surface, chain))

    def bind(self, name):
        rig = bpy.data.objects.new(name, bpy.data.armatures.new(f"{self.kind.title()} Anatomy"))
        bpy.context.collection.objects.link(rig)
        bpy.context.view_layer.objects.active = rig
        rig.show_in_front = True
        bpy.ops.object.mode_set(mode="EDIT")
        for name, parent in self.spec.items():
            bone = rig.data.edit_bones.new(name)
            bone.head, bone.tail = self.bones[name]
            if parent:
                bone.parent = rig.data.edit_bones[parent]
        bpy.ops.object.mode_set(mode="OBJECT")
        for obj, chain in self.surfaces:
            obj.parent = rig
            modifier = obj.modifiers.new("Anatomical skin", "ARMATURE")
            modifier.object = rig
            modifier.use_deform_preserve_volume = True
            groups = {name: obj.vertex_groups.new(name=name) for name in chain}
            if len(chain) == 1:
                groups[chain[0]].add(list(range(len(obj.data.vertices))), 1., "REPLACE")
                continue
            for vertex in obj.data.vertices:
                distances = {}
                for name in chain:
                    a,b = self.bones[name]
                    axis = b-a
                    t = min(.9,max(.1,(vertex.co-a).dot(axis)/axis.length_squared))
                    distances[name] = (vertex.co-a-axis*t).length
                nearest = sorted(chain, key=distances.get)[:3]
                weights = [(distances[name]+.027*self.scale)**-4 for name in nearest]
                for name, weight in zip(nearest, weights):
                    groups[name].add([vertex.index], weight/sum(weights), "REPLACE")
        return rig


def quadruped(s, id, ratio):
    _, length, wide, deep, muzzle, *_ = QUADRUPEDS[id]
    # Reconstruction guides girth only: mixed sheets and the mount image are not topology sources.
    wide *= ratio
    horse, dragon, snow, feral = (s.kind == kind for kind in ("horse","dragon","snow","feral"))
    pup = id == "fubuki"
    chest = 1.33 if snow else 1.04 if feral else .79 if pup else .91
    rump = .82 if feral or pup else 1.02 if snow else .90
    mid = (rump+chest)*.53
    hy = -length*(.78 if horse else .91)
    hz = (1.62 if horse else 1.20 if not snow else .89)
    hr = .255 if snow else .202 if pup else .195 if dragon else .144 if horse else .165
    snout = hy - hr*(1.74 if horse else 1.34)*muzzle
    tip_z = hz-(.25 if horse else .075)
    s.bone("Root",(0,0,0),(0,0,.23))
    s.bone("Pelvis",(0,length*.42,rump),(0,length*.20,rump))
    s.bone("Spine",(0,length*.20,rump),(0,-length*.17,chest))
    s.bone("Chest",(0,-length*.17,chest),(0,-length*.46,chest))
    s.bone("Neck",(0,-length*.46,chest),(0,hy,hz))
    s.bone("Head",(0,hy,hz),(0,snout,tip_z))
    s.bone("Jaw",(0,hy-.01,hz-.067),(0,snout,tip_z-.055))
    if horse:
        s.bone("Socket_Rider",(0,0,1.15),(0,0,1.31))
    trunk = ("Pelvis","Spine","Chest")
    s.form("Sculpted scapula, ribs and haunches",
           [(0,-length*.60,chest,.06,.10),(0,-length*.44,chest,wide*.77,deep*.85),
            (0,-length*.18,chest,wide,deep),(0,length*.11,mid,wide*.69,deep*.69),
            (0,length*.34,rump,wide*.83,deep*.82),(0,length*.57,rump,wide*.64,deep*.64),
            (0,length*.66,rump,.04,.05)], "Hide", trunk, ridge=.07)
    s.form("Swept throat and neck",
           [(0,-length*.32,chest-.04,wide*.60,deep*.72),
            (0,-length*.54,(chest+hz)*.5,wide*.58,deep*.65),
            (0,hy+.04,hz-.03,hr*.82,hr*.86),(0,hy-.03,hz,hr*.61,hr*.66)],
           "Hide", ("Chest","Neck","Head"), ridge=.06)
    s.form("Cranium, cheek arches and nasal bridge",
           [(0,hy+.12,hz+.02,hr*.35,hr*.57),(0,hy+.046,hz+.035,hr,hr*.87),
            (0,hy-.046,hz+.017,hr*.94,hr*.73),(0,hy-.11,hz-.007,hr*.70,hr*.52),
            (0,snout+.035,tip_z,hr*.55,hr*.40),(0,snout,tip_z-.012,hr*.37,hr*.31)],
           "Plate" if horse or snow else "Hide", ("Head",), ridge=.07)
    s.form("Lower jaw and lip line",
           [(0,hy+.045,hz-.065,hr*.63,hr*.43),(0,hy-.08,hz-.098,hr*.57,hr*.27),
            (0,snout+.025,tip_z-.05,hr*.39,hr*.20),(0,snout-.003,tip_z-.04,hr*.22,hr*.14)],
           "Plate", ("Jaw",))
    s.form("Nose leather",[(0,snout+.018,tip_z,hr*.43,hr*.30),
                          (0,snout-.021,tip_z-.01,hr*.32,hr*.19)],
           "Accent" if snow else "Hide", ("Head",))
    tail = [(0,length*.50,rump),(0,length*.79,rump+(.14 if dragon else -.05)),
            (.04,length*1.02,rump+(.02 if dragon else -.22)),
            (.13,length*1.18,rump+(.14 if dragon else -.28)),
            (.17,length*1.30,rump+(.29 if dragon else -.23))]
    tails = tuple(f"Tail_{i}" for i in range(1,5))
    for name, a, b in zip(tails,tail,tail[1:]):
        s.bone(name,a,b)
    tail_radii = (.126,.136,.115,.071,.004) if pup else (.115,.101,.084,.047,.004)
    s.form("Jointed tail", [(*p,w,w*.72) for p,w in zip(tail,tail_radii)],
           "Accent" if horse else "Hide", tails, ridge=.12)
    for side, sign in (("L",1),("R",-1)):
        for front in (True,False):
            y = length*(-.36 if front else .43)
            x = sign*wide*(.68 if front else .71)
            h = chest if front else rump
            foot = .125 if snow else .074 if horse else .085
            joints = [(x*.85,y,h+.09),(x,y+(.045 if front else .10),h*.81),
                      (x*1.12,y+(.04 if front else -.12),h*.51),
                      (x*1.15,y+(.095 if front else .12),h*.20),
                      (x*1.16,y-.034,foot),(x*1.16,y-.16,foot)]
            seq = ("Scapula","ForeUpper","ForeLower","ForePaw") if front else (
                "HindUpper","HindLower","Hock","HindPaw")
            chain = tuple(f"{part}_{side}" for part in seq)
            anchors = joints[1:] if not front else [*joints[:4],joints[-1]]
            for name, a, b in zip(chain,anchors,anchors[1:]):
                s.bone(name,a,b)
            radius = wide*(.50 if snow else .38 if not horse else .30)
            radii = [radius*.60,radius*1.21,radius*.68,radius*.43,radius*.49,.018]
            s.form(f"{'Fore' if front else 'Hind'} leg {side}",
                   [(*p,w,w*(1.25 if j<3 else .90)) for j,(p,w) in enumerate(zip(joints,radii))],
                   "Hide", chain, ridge=.09)
            s.form(f"{'Hoof' if horse else 'Paw'} {side} {front}",
                   [(x*1.16,y+.055,foot,.033,.037),(x*1.16,y,foot,radius*.72,foot*.81),
                    (x*1.16,y-.13,foot*.80,radius*.74,foot*.63),
                    (x*1.16,y-.18,foot*.75,radius*.47,foot*.43)],
                   "Plate", (chain[-1],), facets=24)
            for j in range(5 if horse else 3):
                cx = x*1.16+(j-(2 if horse else 1))*radius*.43
                end = (cx,y-.213-(.047 if feral else 0),foot*.44)
                if horse:
                    s.taper("Hoof flame",(cx,y-.13,foot*.55),
                            (cx*1.01,y-.19+.019*j,foot*1.47),
                            (cx*1.03,y-.18+.033*j,foot*(2.14+.48*sin(j*2))),
                            radius*.26,"Accent" if j%2 else "Glow",(chain[-1],))
                else:
                    s.taper("Keratin claw",(cx,y-.13,foot*.77),(cx,y-.183,foot*.72),
                            end,radius*.14,"Accent",(chain[-1],))
        ex, ey, ez = sign*hr*.82, hy-.082, hz+.052
        s.form(f"Ink eye surround {side}",[(ex*.91,ey+.05,ez+.006,.008,.008),
               (ex*1.08,ey,ez+.002,.044,.030),(ex*.9,ey-.031,ez-.01,.013,.010)],
               "Hide", ("Head",), facets=16)
        s.form(f"Eye {side}",[(ex*1.10,ey+.024,ez+.006,.005,.004),
               (ex*1.14,ey-.005,ez,.028 if dragon else .022,.016),
               (ex,ey-.036,ez-.005,.004,.004)], "Glow", ("Head",), facets=18)
        s.taper("Brow ridge",(ex*.86,ey-.048,ez+.012),(ex*1.15,ey+.001,ez+.035),
                (ex*.91,ey+.065,ez+.021),hr*.15,"Plate",("Head",))
        if dragon:
            s.taper("Swept gold horn",(sign*hr*.69,hy+.015,hz+hr*.51),
                    (sign*hr*.98,hy+.11,hz+hr*.90),(sign*hr*1.25,hy+.225,hz+hr*1.12),
                    hr*.32,"Accent",("Head",),sides=13)
            wing = [(sign*.13,-length*.26,1.05),(sign*.42,-length*.24,1.30),
                    (sign*.71,-length*.14,1.35),(sign*.99,length*.17,1.15)]
            names = tuple(f"Wing{part}_{side}" for part in ("Shoulder","Elbow","Wrist"))
            for name,a,b in zip(names,wing,wing[1:]):
                s.bone(name,a,b)
            s.form("Wing leading edge",[(*p,w,w*.8) for p,w in zip(wing,(.054,.043,.027,.006))],
                   "Accent",names,facets=16)
            points = [(wing[0],(sign*.16,length*.27,.90)),(wing[1],(sign*.36,length*.50,.95)),
                      (wing[2],(sign*.62,length*.46,1.00)),
                      (wing[3],(sign*.978,wing[3][1]+.025,wing[3][2]-.012))]
            s.membrane("Scalloped leather flight membrane",points,"Plate",names)
            for a,b in points[:-1]:
                s.taper("Membrane finger",a,Vector(a).lerp(Vector(b),.45),b,.02,"Accent",names)
        else:
            a=(sign*hr*.63,hy+.04,hz+hr*.46)
            b=(sign*hr*.86,hy+.073,hz+hr*.81)
            c=(sign*hr*(1.14 if feral else .97),hy+.11,hz+hr*(1.54 if horse else 1.41))
            ear = f"Ear_{side}"
            s.bone(ear,a,c)
            s.taper("Angular pinna",a,b,c,hr*.49,"Plate",(ear,),depth=.40)
            s.taper("Inner pinna",(a[0],a[1]-.032,a[2]),(b[0],b[1]-.033,b[2]),
                    (c[0]*.98,c[1]-.018,c[2]-.022),hr*.26,"Hide",(ear,),depth=.22)
        if horse:
            for i in range(7):
                y = -length*.35+i*length*.12
                z = .95-.085*sin(i*pi/8)
                s.taper("Exposed curved rib",(sign*.08,y,z+.20),(sign*wide*.98,y-.06,z+.04),
                        (sign*.10,y+.073,z-.22),.042,"Plate",trunk,sides=14)
        if id in ("fubuki","lobo_void","lobo_meianoite","elemental_de_neve"):
            for row in range(3):
                for i in range(7):
                    x = sign*(hr*.62+row*.043+i*.018)
                    y = hy+.057+i*(length*.085)
                    z = hz-.037-row*.071-(i*.037 if not snow else -.023*i)
                    slot = "Plate" if id == "fubuki" else "Accent" if row == 1 else "Hide"
                    s.taper("Layered ruff" if not snow else "Ice shoulder shard",(x,y,z),
                            (x+sign*.064,y+.08,z+.027),(x+sign*.110,y+.198,z+(.10 if snow else -.053)),
                            .059 if snow else .045,slot,("Neck","Chest"),depth=.37 if not snow else .9)
    for i in range(13):
        f=i/12
        y = -length*.55 + f*length*1.12
        z = chest+(rump-chest)*f+deep*(.75+.20*sin(pi*f))
        if s.kind not in ("snow","dragon","feral","horse") and id != "lobo_void":
            continue
        up = .23+.36*sin(pi*f)**2 if snow else .20+.10*cos(i*1.45) if horse else .13 if feral else .09
        for sign in (-1,1):
            x=sign*(.035+(.19 if snow else .03)*sin(pi*f))
            s.taper("Dorsal shard" if snow else "Mane or dorsal spine",(x,y,z-.045),
                    (x*1.25,y+.04,z+up*.6),(x*1.55,y+.14,z+up),
                    .095 if snow else .048,"Accent",trunk,depth=.7)
    if horse:
        for i in range(19):
            f=i/18
            y=hy+(length*.3)*f
            z=hz-.29*f
            x=.048*sin(i*2)
            s.taper("Flame lick",(x,y+.085,z),(x*1.8,y+.142,z+.16),
                    (x*1.2+.045,y+.26,z+.31+.08*sin(i*1.7)),.058,
                    "Glow" if i%3==0 else "Accent",("Head","Neck","Chest"),depth=.55)
        for i,p in enumerate(tail[1:]):
            for side in (-1,1):
                x,y,z=p
                s.taper("Spectral tail fire",p,(x+side*.08,y+.10,z+.04),
                        (x+side*.14,y+.25,z+.18),.072,
                        "Accent" if side < 0 else "Glow",(tails[i],))


def fungicap(s, at, r, bone):
    x,y,z = at
    s.form("Underside gills",[(x,y,z-.22*r,r*.24,r*.23),(x,y,z,r*.97,r*.90),
                             (x,y,z+.025*r,r*.99,r*.91)],
           "Accent", (bone,), facets=56, ridge=.053)
    s.form("Painted mushroom cap",[(x,y,z,r*.96,r*.87),(x,y,z+.095*r,r*1.05,r*.95),
           (x,y+.02*r,z+.345*r,r*.91,r*.86),(x,y+.07*r,z+.54*r,r*.66,r*.63),
           (x,y+.11*r,z+.62*r,r*.29,r*.26),(x,y+.12*r,z+.63*r,.004,.005)],
           "Plate" if r>.10 else "Glow",(bone,),facets=72,ridge=.017)


def biped(s, ratio):
    golem = s.kind == "golem"
    w=(.28 if golem else .158)*ratio
    s.bone("Root",(0,0,0),(0,0,.12))
    s.bone("Pelvis",(0,0,.40),(0,0,.49))
    s.bone("Spine",(0,0,.49),(0,.015,.62))
    s.bone("Chest",(0,.015,.62),(0,.007,.73))
    s.bone("Neck",(0,.007,.73),(0,-.013,.81))
    s.bone("Head",(0,-.013,.81),(0,-.02,.92))
    s.bone("Jaw",(0,-.052,.84),(0,-.08,.804))
    s.form("Sculpted abdomen and chest",
           [(0,0,.30,w*.26,w*.44),(0,0,.37,w*.77,w*.59),(0,0,.47,w*(.99 if golem else .62),w*.68),
            (0,.012,.58,w*(.90 if golem else .66),w*.65),(0,.021,.69,w*.84,w*.54),
            (0,.01,.73,w*.64,w*.43),(0,-.01,.80,w*.27,w*.30)],
           "Hide",("Pelvis","Spine","Chest","Neck"),ridge=.080)
    s.form("Carved head and nape",[(0,-.025,.771,w*.24,w*.25),(0,-.026,.811,w*.38,w*.29),
                                   (0,-.022,.86,w*.46,w*.38),(0,-.015,.907,w*.31,w*.25),
                                   (0,-.012,.925,w*.06,w*.09)],"Hide",("Head",))
    s.form("Chin",[(0,-.061,.80,w*.17,.014),(0,-.086,.82,w*.27,.022),
                   (0,-.061,.837,w*.33,.019)],"Accent",("Jaw",))
    if golem:
        fungicap(s,(0,-.014,.844),.247,"Head")
    else:
        s.form("Demonic face plate",[(0,-.112,.825,.016,.008),
               (0,-.111,.850,.045,.015),(0,-.099,.879,.039,.012),
               (0,-.079,.894,.013,.007)],"Plate",("Head",),facets=26)
    for side, sign in (("L",1),("R",-1)):
        arms = [(sign*w*.55,.008,.71),(sign*w*.83,.01,.682),(sign*w*1.16,-.01,.54),
                (sign*w*1.43,-.062,.41),(sign*w*1.50,-.081,.354)]
        legs = [(sign*w*.52,.01,.434),(sign*w*.61,-.035,.245),(sign*w*.72,.022,.085),
                (sign*w*.75,-.05,.039),(sign*w*.79,-.12,.035)]
        for label, points, names, fractions in (
            ("Arm",arms,("Shoulder","UpperArm","LowerArm","Hand"),(.71,1,.67,.46,.61)),
            ("Leg",legs,("UpperLeg","LowerLeg","Foot","Toes"),(1,.72,.49,.75,.42))):
            chain = tuple(f"{n}_{side}" for n in names)
            r = (.107 if golem else .049) * (1.20 if label=="Leg" else 1)
            for name,a,b in zip(chain,points,points[1:]):
                s.bone(name,a,b)
            s.form(f"{label} {side}",[(*p,r*f,r*f*.77) for p,f in zip(points,fractions)],
                   "Hide",chain,ridge=.095)
            for i in range(4):
                x,y,z=points[-1]
                offset=(i-1.5)*r*.38
                s.taper("Rooted digit" if golem else "Demonic talon",(x+offset,y,z),
                        (x+offset*1.33,y-.021,z-(.028 if label=="Arm" else .009)),
                        (x+offset*1.55,y-(.024 if label=="Arm" else .045),z-(.057 if label=="Arm" else .018)),
                        r*.25,"Plate", (chain[-1],))
        s.taper("Eye slit",(sign*w*.10,-.113,.854),(sign*w*.23,-.113,.854),
                (sign*w*.36,-.102,.869),.012,"Glow",("Head",),depth=.33)
        if golem:
            for i in range(6):
                y = -.15+.063*i
                fungicap(s,(sign*w*(.69+.14*sin(i*2)),y,.62+.041*cos(i)),.052+.014*(i%3),"Chest")
            for i in range(3):
                x=sign*w*(.58+i*.16)
                fungicap(s,(x,-.11+.022*i,.149+.044*i),.045+.009*i,f"LowerLeg_{side}")
        else:
            s.taper("Swept demon horn",(sign*.051,-.012,.878),(sign*.101,.006,.923),
                    (sign*.114,.099,1.010),.025,"Hide",("Head",),sides=14)
            for i in range(5):
                f=i/4
                z=.68-f*.27
                x=sign*w*(.53+.16*sin(i))
                s.taper("Obsidian rib ridge",(x*.34,-.103,z),(x*.77,-.096,z+.026),
                        (x,-.041,z+.053),.018,"Plate",("Spine","Chest"))
            for i in range(8):
                f=i/7
                z=.39+.38*f
                s.taper("Spectral smoke ribbon",(sign*.047,.088,z),(sign*(.07+.06*f),.11,z+.081),
                        (sign*(.10+.18*f),.18,z+.19),.023,"Accent",("Spine","Chest"),depth=.24)


def build(id, args):
    kind = CREATURES[id]
    bpy.ops.wm.read_factory_settings(use_empty=True)
    volume = args.volumes/f"{VOLUMES[id]}.glb"
    measured = reconstruction_ratio(volume)
    ratio = 1. if id in {"lobo_void", "lobo_meianoite", "john_montaria"} else .89+.23*min(1.,measured)
    art = BIPED_ART[id] if kind in BIPEDS else QUADRUPEDS[id]
    sculpt = Sculpt(kind, painted_maps(args.textures/id, art[-4:], kind), art[0])
    if kind in BIPEDS:
        biped(sculpt, ratio)
    else:
        quadruped(sculpt, id, ratio)
    rig = sculpt.bind(f"VAT_{id}")
    by_material = {}
    for surface,_ in sculpt.surfaces:
        by_material.setdefault(surface.data.materials[0].name,[]).append(surface)
    meshes = [join(objects, f"{id}_{material.removeprefix('VAT_Creature_')}")
              for material,objects in by_material.items()]
    path = args.models/f"{id}.fbx"
    export_fbx(path,(rig,*meshes))
    guid = uuid5(NAMESPACE_URL,"vat-unity:campaign-creature:"+id).hex
    path.with_suffix(".fbx.meta").write_text(f"""fileFormatVersion: 2
guid: {guid}
ModelImporter:
  serializedVersion: 22200
  materials:
    materialImportMode: 2
  meshes:
    globalScale: 1
    useFileUnits: 1
  importAnimation: 1
  animationType: 2
  avatarSetup: 1
""")
    bpy.ops.wm.save_as_mainfile(filepath=str(args.blends/f"{id}.blend"))


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--character",action="append",choices=CREATURES)
    parser.add_argument("--blends",type=Path,required=True)
    parser.add_argument("--volumes",type=Path,required=True)
    parser.add_argument("--models",type=Path,default=MODELS/"Campaign/Creatures")
    parser.add_argument("--textures",type=Path,default=TEXTURES/"Campaign")
    args = parser.parse_args(sys.argv[sys.argv.index("--")+1:] if "--" in sys.argv else [])
    args.blends.mkdir(parents=True,exist_ok=True)
    args.models.mkdir(parents=True,exist_ok=True)
    metadata(args.models.with_suffix(".meta"),folder=True)
    for id in args.character or CREATURES:
        build(id,args)
