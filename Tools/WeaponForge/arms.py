from math import cos, pi, sin, tau

from geometry import badge, blade, collar, curl, grip, jewel, loupe, outline, path, rings, turned
from polearms import shaft


PALETTES = {
    "EspadaRubra":{"steel":"a21a34","edge":"ee5b69","dark":"37242e","gold":"98635c","trim":"ff9e84",
                   "grip":"40232a","wrap":"682831","core":"ed2c44","light":"ffd1bc"},
    "Starcutter":{"steel":"2c75d3","edge":"77ceff","dark":"1c2137","gold":"666989","trim":"aad5f2",
                  "grip":"272b41","wrap":"313952","core":"409dff","light":"d6f8ff"},
    "Rapieira":{"steel":"a4b3c5","edge":"e3effc","dark":"394d61","gold":"bd9759","trim":"dbe7e8",
                "grip":"51343a","wrap":"35384d","core":"496e87","light":"e5edf7"},
    "MachadinhaCombate":{"steel":"747d8b","edge":"bfc6cd","dark":"30333e","gold":"9f7452","trim":"dcc0a2",
                         "grip":"49413c","wrap":"292c37","patina":"702e32","wood":"684237"},
    "EspadaSaqueadora":{"steel":"526560","edge":"b8c9bc","dark":"263530","gold":"9f814b","trim":"d1b276",
                        "grip":"503628","wrap":"392c28","core":"4bdf83","light":"b4ffab"},
    "Marreta":{"steel":"616b7a","edge":"bac3ca","dark":"3c424d","gold":"976f51","trim":"ccad7c",
               "grip":"493426","wrap":"6a4738","patina":"6a4d42","wood":"805840"},
    "EspadaOsso":{"steel":"b69d70","edge":"f2e4bd","dark":"705039","gold":"8c673c","trim":"f4d69c",
                  "grip":"513c32","wrap":"70533c","bone":"dcc99c","patina":"9a7653"},
    "MachadoChifre":{"steel":"67554e","edge":"c3a08e","dark":"2b242b","gold":"a37b58","trim":"f0a65b",
                    "grip":"512d2b","wrap":"3f2730","core":"e44c28","light":"ffae56","bone":"70402c","wood":"553b3b"},
}
EMISSIVE = {"EspadaRubra","Starcutter","EspadaSaqueadora","MachadoChifre"}


def rubra():
    blade("Rubra | rough-hewn faceted blood ruby",[(.091,0,.025,.014),(.18,-.006,.038,.020),
          (.285,.013,.048,.021),(.38,.008,.038,.024),(.52,-.003,.052,.027),(.647,.006,.043,.019),
          (.77,-.004,.027,.017),(.921,.004,.001,.001)],("steel","edge","edge","dark","steel","edge","edge","steel"))
    grip(-.237,.064,.021,.026,7,"wrap")
    collar("Rubra | scalloped gemstone cage",.077,.033,.071,"dark")
    jewel("Rubra | carved ruby pommel",-.264,.027,.024,.068,"core")
    for s in (-1,1):
        yz=[(s*.018,.029),(s*.069,.026),(s*.102,.054),(s*.118,.097+s*.029),
            (s*.102,.083+s*.018),(s*.067,.048),(s*.020,.073)]
        outline("Rubra | wrought asymmetric hooked quillon",yz,.011,"dark",.0045)
        curl("Rubra | inset scroll on guard",.054,s*.066,.019,"gold",s*.012,s*.8,tube=.0024)
        jewel("Rubra | guard ruby",.083,.011,.015,.056,"core",0,s*.027)
        pts=[(s*d,y,z) for d,y,z in ((.016,0,.111),(.023,.010,.24),(.025,-.012,.337),
             (.026,.007,.488),(.023,.016,.576),(.020,-.006,.650),(.016,.009,.744),(.009,.004,.830))]
        path("Rubra | internal ruby vein",pts,lambda t:.003*(1-.72*t),"core")
        path("Rubra | glassy branching highlight",[pts[1],pts[2],(s*.026,-.025,.399),(s*.024,-.018,.456)],
             .0013,"light")


def star():
    blade("Starcutter | angular sculpted wind blade",[(.085,0,.022,.012),(.137,-.002,.016,.010),
          (.221,-.009,.042,.021),(.282,.002,.030,.013),(.367,-.010,.043,.018),
          (.50,-.014,.030,.015),(.688,-.034,.026,.012),(.968,-.068,.001,.001)],
          ("core","edge","core","steel","dark","steel","core","edge"))
    grip(-.251,.064,.022,.029,7)
    for s in (-1,1):
        outline("Starcutter | split steel wind-vane guard",[(s*.010,.052),(s*.051,.033),
           (s*.095,.064),(s*.121,.126),(s*.093,.104),(s*.066,.106),(s*.072,.162),
           (s*.045,.109),(s*.017,.083)],.012,"dark",.0055)
        path("Starcutter | bright crossguard channel",[(s*.014,.018,.061),(s*.015,s*.060,.061),
             (s*.009,s*.080,.085),(s*.009,s*.100,.111)],.0021,"trim")
        path("Starcutter | directional blade wake",[(s*d,y,z) for d,y,z in
             ((.017,-.008,.160),(.023,-.016,.239),(.016,-.003,.286),(.019,-.020,.393),
              (.017,-.021,.494),(.013,-.049,.642),(.008,-.046,.772),(.004,-.064,.894))],
             lambda t:.0041*(1-.78*t),"light")
        for i in range(3):
            z=.181+i*.068
            outline("Starcutter | separated wind splinter",[(s*.016,z-.019),(s*.032,z+.002),
                   (s*.053,z+.078),(s*.037,z+.055),(s*.023,z+.047)],.0035,
                   "edge",.0018,s*.001)
    collar("Starcutter | fluted blue metal pommel",-.250,.033,.053,"dark")
    loupe("Starcutter | ring pommel",.039,.008,-.313,"steel",x=0, squash=.84)
    for s in (-1,1):
        for j in range(5):
            z=-.348-j*.018
            y=s*(.014+j*.0065)
            a=(j%2)*pi/2+.38
            path("Starcutter | individually interlocked chain link",
                 [(.009*cos(i*tau/24)*cos(a),y+.009*cos(i*tau/24)*sin(a),z+.013*sin(i*tau/24))
                  for i in range(25)],.0020,"gold",7)


def rapier():
    blade("Rapieira | extended beveled narrow point",[(.094,0,.013,.012),(.16,0,.016,.009),
          (.40,0,.012,.006),(.69,-.005,.009,.005),(.965,-.016,.006,.0039),(1.15,-.031,.0008,.001)])
    grip(-.218,.083,.020,.024,8)
    collar("Rapieira | engraved pommel housing",-.234,.029,.047,"gold")
    jewel("Rapieira | pommel stone",-.263,.019,.018,.057,"dark")
    for s in (-1,1):
        path("Rapieira | shaded central fuller",[(s*d,y,z) for d,y,z in
             ((.011,0,.13),(.009,0,.19),(.0065,0,.4),(.0054,-.004,.68),(.0037,-.015,.947))],
             lambda t:.0017*(1-.75*t),"dark",6)
        for j in range(4):
            coef=.58+j*.14
            pts=[(s*coef*(.020+.073*sin(pi*i/24)**1.16),coef*(.011+.058*sin(pi*i/24))*cos(i*.112+j*.63),
                  .082-.308*i/24) for i in range(25)]
            path("Rapieira | shaped swept hilt basket rib",pts,.0045+j*.00055,"steel",8)
        path("Rapieira | swept quillon",[(0,0,.073),(s*.013,s*.056,.087),(s*.008,s*.100,.099),
             (0,s*.117,.137)],lambda t:.008*(1-.64*t),"steel")
        yz=[(0,-.102),(-.050,-.062),(-.069,-.025),(-.050,-.036),(-.049,-.021),
            (-.022,-.049),(-.009,-.045),(-.001,-.038),(.010,-.038),(.020,-.050),
            (.050,-.021),(.048,-.035),(.069,-.025),(.050,-.062)]
        outline("Rapieira | repoussé crowned eagle",yz,.0051,"gold",.0025,s*.083)
        outline("Rapieira | eagle crown",[(y,z) for y,z in ((-.022,-.019),(-.026,.009),(-.014,.000),
                (0,.016),(.013,.001),(.023,.009),(.020,-.020))],.004,"trim",.0015,s*.083)


def axe():
    shaft(-.47,.372,"wood",.021)
    grip(-.257,.153,.022,.026,9,"wrap")
    yz=[(-.083,.331),(-.046,.385),(-.002,.408),(.067,.379),(.135,.406),(.174,.432),
        (.185,.364),(.184,.299),(.164,.239),(.116,.197),(.093,.209),(.113,.242),
        (.096,.277),(.041,.285),(.010,.260),(-.042,.285)]
    outline("Axe | bearded forged head",yz,.020,"steel",.008)
    outline("Axe | broad visible cutting bevel",[(.148,.409),(.173,.432),(.185,.363),(.183,.296),
            (.163,.242),(.118,.196),(.105,.210),(.143,.250),(.160,.300),(.166,.360)],.013,"edge",.0035)
    outline("Axe | rear thrusting spike",[(.002,.338),(-.077,.382),(-.167,.359),
            (-.204,.322),(-.107,.317),(-.057,.299),(.002,.307)],.014,"dark",.0045)
    for s in (-1,1):
        path("Axe | curved dark blade horn",[(0,s*.030,.360),(s*.016,s*.064,.416),
             (s*.021,s*.072,.472),(s*.016,s*.055,.513),(s*.011,s*.039,.534)],
             lambda t:.017*(1-.94*t),"dark",10)
        for j in range(3):
            curl("Axe | stained etched fuller",.319+j*.022,.036+j*.013,.019,"patina",s*.020,tube=.002)
        jewel("Axe | riveted helm boss",.333,.009,.013,.025,"gold",0,s*.024)


def raider():
    grip(-.444,.086,.031,.039,10)
    collar("Raider | studded pommel",-.453,.043,.065,"dark")
    loupe("Raider | ring suspension and garnet cage",.046,.008,-.513,"gold",x=0)
    jewel("Raider | green pommel stone",-.513,.013,.019,.035,"core")
    blade("Raider | broad chipped and beveled montante",[(.096,0,.052,.021),(.302,.001,.055,.022),
          (.374,.009,.117,.035),(.494,-.004,.093,.030),(.595,.003,.124,.029),
          (.682,-.006,.107,.030),(.793,.010,.133,.031),(.883,.005,.124,.029),
          (.998,.014,.139,.030),(1.117,.025,.109,.023),(1.239,.047,.062,.014),
          (1.344,.068,.0008,.001)])
    collar("Raider | iron quillon boss",.119,.055,.068,"dark")
    for s in (-1,1):
        path("Raider | swept talon quillon",[(0,s*.037,.113),(0,s*.115,.093),(.014,s*.177,.127),
             (.011,s*.209,.173),(0,s*.211,.218)],lambda t:.024*(1-.96*t),"dark",10)
        outline("Raider | ricasso blade hook",[(s*.030,.28),(s*.142,.346),(s*.174,.424),
                (s*.113,.394),(s*.083,.375),(s*.039,.331)],.023,"dark",.006)
        for j in range(5):
            z=.420+j*.130
            if s<0:
                outline("Raider | forged back serration",[(s*.082,z-.028),(s*.144,z-.015),
                       (s*.180,z+.064),(s*.127,z+.040),(s*.090,z+.036)],.0124,"dark",.005)
            x=s*.031
            y=(-1)**j*.015
            path("Raider | split emissive rune",[(x,y,z-.040),(x,y,z+.044),(x,y+.021,z+.015)],
                 .003,"core",6)
            path("Raider | runic branch",[(x,y,z+.007),(x,y-.024,z-.012),(x,y-.020,z-.028)],
                 .0027,"light",6)
        pts=[]
        for i in range(100):
            t=i/99
            a=t*tau*1.78+(0 if s==1 else pi)
            pts.append((.055*cos(a)*(1-t*.64),.151*sin(a)*(1-t*.62)+.044*t,.214+t*1.063))
        path("Raider | sculpted green mana helix",pts,lambda t:.004*(1-.70*t),"core",8)
        jewel("Raider | luminous guard seal",.129,.014,.024,.057,"core",0,s*.041)


def hammer():
    shaft(-.474,.624,base=.030)
    grip(-.220,.167,.031,.034,9)
    for z in (.264,.366,.478):
        collar("Hammer | knurled wood-to-iron reinforcing band",z,.036,.028,"dark",10)
    yz=[(-.227,.529),(-.217,.503),(-.175,.491),(-.075,.505),(.075,.505),(.175,.491),
        (.217,.504),(.229,.530),(.237,.631),(.220,.655),(.177,.667),(.069,.660),
        (0,.672),(-.059,.661),(-.177,.671),(-.217,.658),(-.237,.632)]
    outline("Hammer | folded iron head with faceted striking faces",yz,.084,"steel",.016)
    for s in (-1,1):
        yz=[(s*.147,.513),(s*.181,.491),(s*.220,.497),(s*.235,.526),(s*.240,.635),
            (s*.220,.657),(s*.175,.669),(s*.147,.647)]
        outline("Hammer | beveled steel reinforced cheek",yz,.095,"edge",.012)
        for y in (-.147,-.075,.075,.147):
            path("Hammer | raised riveted iron face straps",[(s*.058,y,.507),(s*.092,y,.538),
                 (s*.093,y,.619),(s*.059,y,.655)],.0090,"dark",9)
            for z in (.540,.617):
                jewel("Hammer | hammered strap rivet",z,.008,.009,.016,"gold",y,s*.097)
        badge("Hammer | forged crest medallion",.580,0,.042,s*.086,"gold",8)


def bones():
    blade("Bone sword | tapered polished bone spine",[(.079,0,.024,.014),(.28,-.003,.033,.017),
          (.46,.006,.032,.021),(.67,.017,.026,.015),(.83,.029,.015,.012),(.994,.064,.001,.001)],
          ("bone","edge","bone","patina","bone","patina","bone","bone"))
    grip(-.258,.081,.023,.026,7,"leather")
    for j in range(8):
        z=.184+j*.087
        size=1-j*.073
        y=-.018+max(0,j-4)*.007
        turned("Bone sword | carved interlocking vertebra",[(z-.026,.012*size,.014*size),
               (z-.019,.025*size,.026*size),(z-.004,.030*size,.032*size),
               (z+.014,.025*size,.029*size),(z+.025,.014*size,.018*size)],
               "bone",20,flutes=5,y=y)
        for s in (-1,1):
            path("Bone sword | spinous processes",[(s*.016*size,y,z),(s*.026*size,y-.021,z+.009),
                 (s*.035*size,y-.030,z+.027)],lambda t:.010*size*(1-.92*t),"edge",7)
    for s in (-1,1):
        path("Bone sword | sculpted mandibular arch",[(0,s*.022,.063),(.012,s*.063,.074),
             (.012,s*.102,.102),(0,s*.121,.159),(0,s*.113,.199)],
             lambda t:.018*(1-.58*t),"bone",12)
        for j in range(4):
            y=s*(.051+j*.016)
            z=.071+j*.012
            path("Bone sword | curved jaw tooth",[(s*.009,y,z),(s*.011,y-s*.008,z+.027),
                 (s*.008,y-s*.014,z+.053)],lambda t:.0094*(1-.94*t),"edge",8)
    jewel("Bone sword | polished knucklebone pommel",-.267,.027,.028,.055,"bone")


def horns():
    shaft(-.447,.436,"dark",.025)
    grip(-.217,.120,.028,.030,8)
    collar("Horn axe | dark sculpted muzzle",.393,.073,.118,"dark",5)
    for s in (-1,1):
        for off in (-.027,.028):
            pts=[]
            for j in range(31):
                t=j/30
                pts.append((s*(.010+.036*sin(pi*t)),s*(.039+.105*sin(pi*.85*t)+.042*t),
                            .370+off+.278*t-.118*t**3))
            path("Horn axe | spiral-ridged tapered demon horn",pts,
                 lambda t:(.049*(1-t)**.87+.0018)*(1+.14*sin(t*44)), "bone",16,.87)
            pts2=[(x+s*(.042*(1-i/30)**.87),y+.006*sin(i*2.6),z) for i,(x,y,z) in enumerate(pts)]
            path("Horn axe | ember fissure",pts2,lambda t:.0045*(1-.85*t),"core",7)
            for j in (3,8,13):
                x,y,z=pts2[j]
                path("Horn axe | branching ember crack",[(x,y,z),(x-s*.007,y+s*.010,z+.009),
                     (x-s*.011,y+s*.013,z+.023)],.0019,"light",6)
        jewel("Horn axe | trapped coal in iron mount",.405,.019,.029,.101,"core",0,s*.038)
    jewel("Horn axe | hammered hook pommel",-.467,.030,.027,.066,"dark")


MODELS = {"EspadaRubra":rubra,"Starcutter":star,"Rapieira":rapier,"MachadinhaCombate":axe,
          "EspadaSaqueadora":raider,"Marreta":hammer,"EspadaOsso":bones,"MachadoChifre":horns}
