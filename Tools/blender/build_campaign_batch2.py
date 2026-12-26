"""Build the remaining campaign humanoids using the shared VRoid-to-VAT pipeline."""

from math import cos, pi, radians, sin
from pathlib import Path
import sys

import bpy
from mathutils import Quaternion, Vector

sys.path.insert(0, str(Path(__file__).resolve().parent))
from build_campaign_batch1 import (build, join, loft, mesh, on_body, shade, stroke)
from build_trio_hybrid import ink_material, rigid_skin
from campaign_batch2_art import DESIGNS


def jewel(name, pos, radii, material, points=8):
    x,y,z = pos
    w,depth,height = radii
    rows = [[(x+k*w*cos(i*2*pi/points), y+k*depth*sin(i*2*pi/points), z+t*height)
             for i in range(points)] for t,k in ((-1,.01),(-.13,.82),(.14,1),(1,.01))]
    return mesh(name,rows,material,wrap=True,cap=True)


def link(name, center, width, height, wire, material, twist=0):
    rows = []
    for i in range(20):
        a = i*2*pi/20
        row = []
        for j in range(8):
            b = j*pi/4
            r = width+wire*cos(b)
            x,y = r*cos(a), wire*sin(b)
            row.append((center[0]+x*cos(twist)-y*sin(twist),
                        center[1]+x*sin(twist)+y*cos(twist),
                        center[2]+(height+wire*cos(b))*sin(a)))
        rows.append(row)
    return mesh(name,rows+[rows[0]],material,wrap=True)


def head_frame(face, volume):
    points = [v.co for v in face.data.vertices]
    x0,x1 = min(p.x for p in points),max(p.x for p in points)
    y0,y1 = min(p.y for p in points),max(p.y for p in points)
    z0,z1 = min(p.z for p in points),max(p.z for p in points)
    center = Vector(((x0+x1)/2, (y0+y1)/2-.010, z0+.103))
    fullness = 1+max(-.035,min(.07,(volume-.72)*.08))
    w, d, h = (x1-x0)*.51*fullness,(y1-y0)*.58,z1-center.z+.013

    def local(x,y,z):
        return center+Vector((x*w,y*d,z*h))

    return local


def crown_surface(name, local, material, end):
    rows = []
    for j in range(20):
        ring = []
        for i in range(68):
            a = i*pi/34
            t = .009+(end(a)-.009)*j/19
            ring.append(local(cos(a)*sin(t), sin(a)*sin(t), cos(t)))
        rows.append(ring)
    return mesh(name,rows,material,wrap=True)


def flames(local, material, core):
    pieces = []
    for i in range(25):
        a = i*2*pi/25
        x,y = cos(a),sin(a)
        height = .86+.69*(.5+.5*sin(i*2.4))
        bend = .25*cos(i*1.8)
        controls = [local(x*.80,y*.84,.55),local(x*1.10+.13,y*.89-.14,.94),
                    local(x*.91+bend+.21,y*.72-.34,height),local(x*.60+bend+.62,y*.52-.64,height+.18)]
        pieces.append(stroke("Spectral flame tongue",controls,.014+.004*sin(i*4),material,
                             normal=(x,y,.22),depth=.61,tapered=True))
        if i%2 == 0:
            pieces.append(stroke("Hot inner flame",
                                 [local(x*.82,y*.9,.61),local(x*1.06+.14,y*.97,1.00),
                                  local(x*.91+bend,y*.79-.23,1.17),local(x*.79+bend,y*.63-.31,height)],
                                 .009,core,normal=(x,y,.17),depth=.65,tapered=True))
    return pieces


def sculpt_skull(local, rig, id, materials):
    bone = ink_material("VAT_CharredIvory",shade("a99b85"))
    cavity = ink_material("VAT_SkullCavity",shade("261c25"))
    eye = ink_material("VAT_SpectralEye",shade("ff842b"))
    profiles = [(-.93,.37,.39,.43),(-.78,.59,.54,.43),(-.55,.71,.61,.44),
                (-.36,.70,.62,.41),(-.11,.80,.76,.37),(.13,.87,.78,.29),
                (.41,.91,.85,.12),(.76,.80,.82,.06),(1.01,.55,.60,.03),(1.10,.07,.10,0)]
    rows = [[local(w*cos(i*pi/28), center+d*sin(i*pi/28), z) for i in range(56)]
            for z,w,d,center in profiles]
    pieces = [mesh("Cranium and tapering mandible", rows,materials["Face"],wrap=True,cap=True)]
    for side in (-1,1):
        rows=[]
        for t in (0,.56,1):
            rows.append([local(side*.45+t*.286*cos(i*pi/20),
                               1.18-.12*t-.08*abs(side*.45+t*.286*cos(i*pi/20)),
                               .065+t*.235*sin(i*pi/20)+side*.08*t*cos(i*pi/20))
                         for i in range(40)])
        pieces.append(mesh("Sunken orbital socket",rows,cavity,wrap=True))
        pieces.append(stroke("Flaring cheekbone",
                            [local(side*x,y,z) for x,y,z in ((.24,1.12,-.18),(.43,1.06,-.25),
                                                           (.70,.94,-.15),(.80,.81,-.04))],
                            .010,bone,depth=.44,tapered=True))
        p = local(side*.44,1.155,.056)
        pieces.append(jewel("Hellfire ember in orbit",p,(.010,.003,.0065),eye))
    rows = [[local(0,1.14,-.072),local(-.145,1.115,-.39),local(.145,1.115,-.39)],
            [local(0,1.123,-.10),local(-.099,1.116,-.35),local(.099,1.116,-.35)]]
    pieces.append(mesh("Nasal cavity",rows,cavity,wrap=True,cap=True))
    mouth = [local(x,1.085-.19*x*x,-.59-.08*x*x) for x in (-.61,-.24,.24,.61)]
    pieces.append(stroke("Dark gape between the teeth",mouth,.013,cavity,tapered=False))
    for jaw in (-1,1):
        for index in range(10):
            x=(index-4.5)*.109
            p=local(x,1.10-.21*x*x,-.59+(.079 if jaw>0 else -.079)-.08*x*x)
            pieces.append(jewel("Individual enamel tooth",p,(.0042,.006,.006 if jaw>0 else .0046),bone))
    skull=join(pieces,f"{id}_Face")
    rigid_skin(skull,rig,"Head")


def hairstyle(face, rig, id, materials, volume):
    style = DESIGNS[id].hair_style
    local = head_frame(face,volume)
    hair = materials["Hair"]
    pieces = []
    if style == "flame":
        bpy.data.objects.remove(face,do_unlink=True)
        sculpt_skull(local,rig,id,materials)
        orange = ink_material("VAT_SpectralFlame",shade("e65b29"))
        gold = ink_material("VAT_WhiteHotCore",shade("ffd274"))
        for mat,power in ((orange,1.3),(gold,2.2)):
            nodes=mat.node_tree.nodes
            for n in nodes:
                if n.type == "EMISSION":
                    n.inputs["Strength"].default_value=power
            surface=nodes.get("FBX Surface")
            surface.inputs["Emission Color"].default_value=mat.diffuse_color
            surface.inputs["Emission Strength"].default_value=power
        pieces = flames(local,orange,gold)
    else:
        end = lambda a: 1.68-.67*max(0,sin(a))**.65+.24*max(0,-sin(a))
        pieces.append(crown_surface("Fitted scalp and swept hairline",local,hair,end))
        count = 36 if style in {"violet","waves","ice"} else 26
        for j in range(count):
            a=j*2*pi/count
            front=sin(a)
            x,y=cos(a),sin(a)
            side=cos(a-.29)
            wave = sin(j*2.8)
            length = {"hood":.38,"waves":.27,"parted":.83,"fedora":.58,"violet":1.94,"ice":1.04}[style]
            if front>.42:
                tip = .34+.12*wave
                if style == "waves":
                    tip = .16+.13*wave-.79*max(0,side)
                elif style == "violet":
                    tip = -.12-.11*wave
                elif style == "ice":
                    tip = .14+.16*wave-.34*max(0,side)
            else:
                tip = -length+.16*wave
                if style == "waves":
                    tip -= .20*(.5+.5*cos(j*1.3))
            shift = .28 if style == "waves" else .11 if style == "ice" else .05
            flare = 1.07+(.15 if style in {"waves","violet","ice"} else .08)*wave
            root = 1.11 if style == "waves" else 1.04
            pts=[local(.40*x-.12,.37*y,root+.07*wave),local(.88*x-shift,.83*y,root-.08),
                 local(x*1.07-shift*.3,y*1.12,tip*.60+.40),
                 local(x*flare+shift,y*flare+.15*sin(j*2),tip)]
            if style == "waves":
                pts[2]=local(x*1.24-.33,y*1.19,tip*.64+.23)
                pts[3]=local(x*flare+.32-.22*wave,y*flare+.18*sin(j*2),tip+.12)
            if style in {"violet","ice"} and front<.35:
                pts[-1]=local(x*(1.34+.18*wave),y*1.19-.19,tip)
            pieces.append(stroke("Painted sculpted anime lock",pts,.016+.004*wave,hair,
                                 normal=(x,y,.31),depth=.58,tapered=True))
    fitted=join(pieces,f"{id}_SculptedHair")
    rigid_skin(fitted,rig,"Head")
    if style == "hood":
        black = materials["Cloth"]
        hood_local = lambda x,y,z: local(x*1.34,y*1.33-.07,z*1.23+.12)
        outer = crown_surface("Draped hood with peaked brow",hood_local,black,
                             lambda a: 2.39-.99*max(0,sin(a))**.95)
        inner = crown_surface("Hood lining",lambda x,y,z: hood_local(x*.975,y*.975,z*.975),
                             materials["Sole"],lambda a: 2.40-.99*max(0,sin(a))**.95)
        shadow = mesh("Deep shadow behind the hood opening",
                      [[local(x,y,z) for x,y in zip(xs,ys)] for z,xs,ys in
                       ((.70,(-.55,0,.55),(.97,1.12,.97)),(.27,(-.78,0,.78),(1.01,1.26,1.01)),
                        (-.29,(-.69,0,.69),(1.01,1.28,1.01)),(-.73,(-.41,0,.41),(.99,1.13,.99)))],
                      materials["Sole"])
        rigid_skin(join([outer,inner,shadow],"RaisedMantleHood"),rig,"Head")
    if style == "fedora":
        hat_rows=[]
        def hat_ring(level,r):
            return [local(r*cos(i*pi/32),r*.91*sin(i*pi/32),
                          level-.15*sin(i*pi/32)+.073*cos(i*pi/16)) for i in range(64)]

        for level,r in ((.52,1.10),(.55,1.52),(.59,1.54),(.66,1.14),(.77,1.13),(.99,1.09),
                        (1.34,.94),(1.39,.80),(1.34,.12)):
            hat_rows.append(hat_ring(level,r))
        hat=mesh("Creased felt fedora",hat_rows,materials["Sole"],wrap=True,cap=True)
        band=mesh("Grosgrain hat ribbon",[hat_ring(.66,1.165),hat_ring(.77,1.155)],
                  materials["Lining"],wrap=True)
        rigid_skin(join([hat,band],"BoxingCoachFedora"),rig,"Head")
    if style == "violet":
        rows = [[local(x,y,z+abs(x)*.10) for x,y in
                 ((-.91,.69),(-.68,.97),(-.36,1.12),(0,1.22),(.36,1.12),(.68,.97),(.91,.69))]
                for z in (-.59,-.31,-.16)]
        mask = mesh("Faceted violet half-mask",rows,materials["Sole"])
        mask.modifiers.new("Mask thickness","SOLIDIFY").thickness=.004
        trims = [mask,stroke("Purple rim",rows[-1][1:5],.0038,materials["Trim"])]
        for x in (-.37,.37):
            trims.append(jewel("Mask fastener",local(x,1.14,-.31),(.0055,.003,.006),materials["Steel"]))
        rigid_skin(join(trims,"YamanakaMask"),rig,"Head")
    if style == "ice":
        parts=[]
        for side in (-1,1):
            for j in range(3):
                pts=[local(side*x,y,z) for x,y,z in ((.69,.38,.50),(.81,.36,.71),
                                                    (.96+j*.12,.30,.90-j*.12),
                                                    (1.09+j*.12,.21,1.13-j*.15))]
                parts.append(stroke("Silver and blue feather clasp",pts,.010,materials["Trim"],tapered=True))
        rigid_skin(join(parts,"FrostHairClasps"),rig,"Head")
    return fitted


def wardrobe(rig, body, id, materials):
    front=on_body(body)
    bones=rig.data.bones
    neck=bones["Neck"].head_local.z
    shoulder=bones["UpperArm_L"].head_local.z
    waist=bones["Hips"].head_local.z
    cloth,lining,trim,leather,metal=(materials[k] for k in ("Cloth","Lining","Trim","Leather","Steel"))
    pieces=[]

    def seam(name, xz, width, material, margin=.033):
        return stroke(name,[(x,front(x,z,margin),z) for x,z in xz],width,material,
                      depth=.46,tapered=False)

    def panel(name, bands, material, margin=.029):
        rows=[]
        for a,b in zip(bands,bands[1:]):
            for j in range(6):
                t=j/6
                z,left,right=[v+(w-v)*t for v,w in zip(a,b)]
                rows.append([(x,front(x,z,margin)+.002*sin(pi*i/24),z)
                             for i in range(25) for x in (left+(right-left)*i/24,)])
        z,left,right=bands[-1]
        rows.append([(x,front(x,z,margin),z) for i in range(25) for x in (left+(right-left)*i/24,)])
        shell=mesh(name,rows,material)
        shell.modifiers.new("Turned cloth edges","SOLIDIFY").thickness=.003
        return shell

    if id=="homem_de_manto":
        cape=[]
        profiles = [(waist-.292,0,-.025,.307,.214),(waist-.266,0,-.027,.303,.219),
                    (waist-.22,0,-.032,.296,.225),(waist-.15,0,-.058,.276,.232),
                    (waist+.04,0,-.069,.259,.215),(shoulder-.15,0,-.058,.246,.183),
                    (shoulder-.04,0,-.031,.235,.145),(shoulder+.014,0,-.001,.207,.118),
                    (neck+.017,0,.001,.090,.073)]
        cape.append(loft("Deep folds of black wool mantle",profiles,cloth,begin=1.83,end=2*pi+1.32,wave=.014,steps=88))
        hem=[(z,x,y,w+.004,d+.004) for z,x,y,w,d in profiles[:2]]
        cape.append(loft("Bound lower cloak hem",hem,lining,begin=1.83,end=2*pi+1.32,wave=.014,steps=88))
        mantle=join(cape,"FoldedWoolMantle")
        rigid_skin(mantle,rig,"Hips")
        for side in (-1,1):
            pieces.append(seam("Raised satin edge",[(side*.045,neck+.007),(side*.058,shoulder-.058),
                               (side*.091,shoulder-.17),(side*.141,waist-.04)],.012,lining,.043))
        pieces.append(jewel("Dark mantle fastening",(0,front(0,shoulder-.06,.060),shoulder-.06),
                           (.023,.012,.016),metal))
    elif id=="newt":
        pieces.append(loft("Finely tailored open coat tails",[(waist-.245,0,-.011,.211,.137),
                           (waist-.187,0,-.010,.201,.142),(waist-.06,0,-.008,.184,.137),
                           (waist+.045,0,-.005,.161,.111)],cloth,begin=2.16,end=2*pi+.96,wave=.005))
        pieces.append(loft("High collar folded back at the front",[(neck-.041,0,-.009,.090,.079),
                           (neck-.016,0,-.008,.104,.088),(neck+.037,0,-.017,.088,.086)],
                           cloth,begin=2.27,end=2*pi+.81,wave=.003))
        pieces.append(panel("Warm ivory shirt front",[(waist-.037,-.065,.065),(waist+.081,-.078,.078),
                            (shoulder-.104,-.072,.072),(shoulder+.008,-.045,.045)],lining,.021))
        z=shoulder-.062
        for side in (-1,1):
            p=(side*.035,front(side*.035,z,.058),z)
            pieces.append(jewel("Folded bow tie wing",p,(.028,.008,.021),materials["Sole"]))
        pieces.append(jewel("Bow tie knot",(0,front(0,z,.065),z),(.014,.010,.012),materials["Sole"]))
        for side in (-1,1):
            path=[(side*.064,shoulder+.061),(side*.102,shoulder-.031),
                  (side*.091,shoulder-.137),(side*.070,waist+.015)]
            pieces.append(seam("Turned navy lapel",path,.016,cloth,.044))
            pieces.append(seam("Piped coat edge",[(x-side*.008,z) for x,z in path],.003,trim,.051))
    elif id=="oren_winchester":
        pieces.append(panel("Black crew-neck undershirt",[(waist-.06,-.077,.077),(waist+.09,-.068,.068),
                            (shoulder-.13,-.064,.064),(shoulder+.025,-.043,.043)],lining,.021))
        for side in (-1,1):
            pieces.append(seam("Folded open plaid placket",[(side*.046,neck+.012),(side*.071,shoulder-.055),
                               (side*.060,shoulder-.153),(side*.078,waist-.052)],.015,cloth,.028))
            x=side*.107
            pieces.append(panel("Bias-cut plaid patch pocket",[(shoulder-.171,x-.037,x+.034),
                                (shoulder-.114,x-.043,x+.041)],cloth,.034))
            pieces.append(seam("Pocket seam",[(x-.038,shoulder-.122),(x-.010,shoulder-.123),
                              (x+.017,shoulder-.123),(x+.039,shoulder-.122)],.003,trim,.041))
    elif id=="barone":
        for i in range(23):
            t=(i-11)/11
            x=.092*t
            z=shoulder-.166+.159*t*t
            pieces.append(link("Silver necklace link",(x,front(x,z,.030),z),.0056,.007,.0018,metal,
                               pi/3 if i%2 else 0))
        z=shoulder-.208
        pieces.extend([seam("Cross pendant body",[(0,z-.030),(0,z-.006),(0,z+.013),(0,z+.044)],.0057,metal,.034),
                       seam("Cross pendant arm",[(-.019,z+.010),(-.007,z+.010),(.007,z+.010),(.019,z+.010)],
                            .0052,metal,.034)])
        for side in "LR":
            wrist=bones[f"Hand_{side}"].head_local
            axis=(wrist-bones[f"LowerArm_{side}"].head_local).normalized()
            cross=axis.cross(Vector((0,1,0))).normalized()
            normal=cross.cross(axis)
            wrap=[]
            for i in range(108):
                a=i*2*pi/21
                p=wrist+axis*(-.045+i*.00118)+cross*.038*cos(a)+normal*.028*sin(a)
                wrap.append([p-axis*.006,p+axis*.006])
            band=mesh("Overlapping boxing hand wraps",wrap,trim)
            band.name="HandWrap_"+side
            rigid_skin(band,rig,"Hand_"+side)
    elif id in {"rei_yamanaka","seraphine"}:
        is_rei=id=="rei_yamanaka"
        for side in (-1,1):
            panels=[(waist-.12,side*.085,side*.164),(waist-.02,side*.032,side*.176),
                    (waist+.093,side*.035,side*.152),(shoulder-.064,side*.049,side*.127),
                    (shoulder+.016,side*.091,side*.150)]
            pieces.append(panel("Overlapping tailored combative panels",[(z,min(x,y),max(x,y)) for z,x,y in panels],
                                lining,.037))
            pts=[(side*.120,shoulder+.027),(side*.138,shoulder-.075),
                 (side*.082,waist+.055),(side*.129,waist-.096)]
            pieces.append(seam("Embroidered combat piping",pts,.006,trim,.051))
            for j in range(3):
                z=shoulder+.016-j*.033
                x=side*(.137+.009*j)
                p=(x,front(x,z,.072),z)
                pieces.append(jewel("Faceted shoulder ornament",p,(.033,.019,.025),trim if is_rei else metal))
            for j in range(3):
                z=waist+.021+j*.030
                x=side*.070
                pieces.append(jewel("Corset rivet",(x,front(x,z,.061),z),(.007,.006,.010),trim))
        pieces.append(loft("Raised armoured collar",[(neck-.033,0,.016,.073,.073),
                                                     (neck-.017,0,.018,.071,.070),
                                                     (neck+.032,0,.010,.052,.053)],cloth,wave=.002))
        pieces.append(loft("Composite waist belt",[(waist-.013,0,.005,.153,.104),(waist+.025,0,.006,.155,.106)],
                           leather,wave=.002))
        z=shoulder-.092
        pieces.append(jewel("Enamel breastplate crest",(0,front(0,z,.074),z),(.037,.014,.048),trim))
    else:
        pieces.append(loft("Turned rider jacket collar",[(neck-.034,0,.011,.076,.077),
                           (neck-.018,0,.011,.077,.073),(neck+.023,0,.008,.066,.066)],
                           leather,begin=.97,end=2*pi+.62,wave=.0018))
        for side in (-1,1):
            pieces.append(seam("Jacket welt seam",[(side*.132,waist-.039),(side*.113,waist+.055),
                               (side*.114,shoulder-.150),(side*.095,shoulder-.048)],.004,lining,.020))
        pieces.append(seam("Offset jacket zipper",[(.037,waist-.037),(.032,waist+.047),
                           (.025,shoulder-.145),(-.026,shoulder-.050)],.0041,metal,.019))
        for side in (-1,1):
            for j in range(7):
                z=shoulder+.024-(j//3)*.015
                x=side*(.117+(j%3)*.022)
                y=front(x,z,.051)
                pieces.append(jewel("Rider jacket spike",(x,y,z),(.008,.015,.020),metal,points=6))
        for i in range(18):
            t=i/17
            x=.151-.302*t
            z=shoulder-.064-.189*t-.095*sin(pi*t)
            pieces.append(link("Steel rider chain",(x,front(x,z,.073),z),.009,.012,.0027,metal,
                               pi/3 if i%2 else -.21))
    return pieces


def props(rig,id,materials):
    if id not in {"newt","seraphine"}:
        return
    hand=rig.data.bones["Hand_R"].head_local
    direction=(hand-rig.data.bones["LowerArm_R"].head_local).normalized()
    p=hand+.074*direction+Vector((0,.014,0))
    leather, steel, trim=(materials[k] for k in ("Leather","Steel","Trim"))
    pieces=[]
    if id=="newt":
        hide=ink_material("VAT_WeatheredBriefcaseLeather",shade("6b4638"))
        x,y,z=p
        rows=[]
        for t, w,d in ((-.288,.131,.043),(-.278,.150,.056),(-.257,.152,.060),
                       (-.107,.151,.055),(-.083,.136,.046)):
            rows.append([(x+w*cos(i*pi/26),y+d*sin(i*pi/26),z+t) for i in range(52)])
        for row in rows:
            for i,(x1,y1,z1) in enumerate(row):
                xx,yy=x1-x,y1-y
                row[i]=(x+(1 if xx>=0 else -1)*abs(xx/.153)**.34*.153,
                        y+(1 if yy>=0 else -1)*abs(yy/.060)**.34*.060,z1)
        pieces.append(mesh("Bevelled hide briefcase shell",rows,hide,wrap=True,cap=True))
        pieces.append(stroke("Rolled leather carry handle",[(x-.063,y,z-.10),(x-.059,y,z+.053),
                             (x+.066,y,z+.053),(x+.059,y,z-.10)],.010,hide,depth=.82))
        for s in (-1,1):
            c=x+s*.079
            pieces.append(stroke("Case strap",[(c,y+.055,z-.091),(c,y+.066,z-.151),
                                 (c,y+.067,z-.227),(c,y+.060,z-.272)],.014,leather,depth=.26))
            pieces.append(link("Cast brass briefcase buckle",(c,y+.071,z-.174),.016,.021,.0031,trim))
        for i in range(4):
            c=x-.044+i*.017
            pieces.append(stroke("Claw gouge in leather",[(c,y+.064,z-.137),(c-.008,y+.067,z-.152),
                                 (c-.021,y+.067,z-.173),(c-.038,y+.066,z-.200)],.0022,materials["Sole"],depth=.4,tapered=True))
        name="Briefcase"
    else:
        frost=ink_material("VAT_GlacialBlade",shade("53b8ee"))
        deep=ink_material("VAT_BlueBladeFacet",shade("305eaa"))
        facets=[(-1,0),(-.72,.16),(0,.26),(.72,.16),(1,0),(.72,-.16),(0,-.26),(-.72,-.16)]
        sections=[(-.13,.057),(-.218,.093),(-.30,.127),(-.43,.106),(-.77,.079),(-1.00,.055),(-1.18,.0007)]
        rows=[[p+Vector((x*w,y*w,z)) for x,y in facets] for z,w in sections]
        blade=mesh("Oversized glacial greatsword",rows,frost,wrap=True,cap=True)
        blade.data.materials.append(deep)
        for poly in blade.data.polygons:
            if poly.index%8 in {1,4,5,6}:
                poly.material_index=1
        pieces.append(blade)
        for s in (-1,1):
            points=[p+Vector((s*x,y,z)) for x,y,z in ((.019,0,-.15),(.080,.007,-.092),
                                                     (.136,.009,-.082),(.173,0,-.046))]
            pieces.append(stroke("Swept silver guard quillon",points,.024,steel,depth=.67,tapered=True))
        pieces.append(stroke("Wrapped two-hand grip",[p+Vector((0,0,z)) for z in (-.133,-.042,.07,.132)],
                             .016,leather,depth=.86))
        pieces.append(jewel("Glacier crystal pommel",p+Vector((0,0,.15)),(.030,.029,.051),frost))
        name="GlacialGreatsword"
    obj=join(pieces,f"{id}_{name}")
    if id=="seraphine":
        turn=Quaternion((0,1,0),radians(-58))
        origin=obj.matrix_world.inverted()@p
        for vertex in obj.data.vertices:
            vertex.co=origin+turn@(vertex.co-origin)
        obj.data.update()
    rigid_skin(obj,rig,"Hand_R")


if __name__=="__main__":
    build(DESIGNS,custom_garments=wardrobe,custom_hair=hairstyle,custom_props=props)
