from math import cos, pi, sin, tau

from geometry import badge, blade, collar, curl, grip, jewel, loupe, outline, path, ribbon, turned


PALETTES = {
    "LancaRa":{"steel":"c06d31","edge":"f3c971","dark":"482129","gold":"dc923b","trim":"f7db92",
               "grip":"4b202a","wrap":"6b2735","core":"ff611e","light":"ffec83","cloth":"f8df9c",
               "bone":"eee4ca","wood":"5b2630"},
    "LancaSerpente":{"steel":"8b9faa","edge":"eaf1f3","dark":"27303b","gold":"b99550","trim":"e4c77b",
                    "grip":"56232a","wrap":"7d3039","core":"b8c5bf","light":"f2fffb","wood":"6f2934"},
    "PerfuradoraMontanhas":{"steel":"75828d","edge":"c3ced8","dark":"29333e","gold":"987653","trim":"cbad83",
                            "grip":"302e32","wrap":"5c4540","core":"618e9e","light":"b3dbe1","wood":"6e3e35"},
    "LancaGeada":{"steel":"a2d6ed","edge":"d4fbff","dark":"426c96","gold":"8ea8c2","trim":"e0f1ff",
                  "grip":"2d3d54","wrap":"506f96","core":"78d6ee","light":"e2ffff","wood":"54698f"},
    "BengalaSnape":{"steel":"a68c5e","edge":"e9d9ad","dark":"62513b","gold":"b49a65","trim":"e1c78b",
                    "bone":"d9c397","core":"ae8a5e","light":"f0d7a3","wood":"ac9562","patina":"826644"},
}
EMISSIVE = {"LancaRa","LancaGeada"}


def shaft(lo, hi, color="wood", base=.018):
    turned("Haft | tapered carved stiffening flutes",[(lo+(hi-lo)*i/16,
           base*(.77+.22*sin(pi*i/16)+.035*cos(i*1.3)),
           base*(.79+.22*sin(pi*i/16))) for i in range(17)],color,flutes=8)
    for z in (lo+.046,lo+.077,hi-.049,hi-.022):
        collar("Haft | chasing and reinforcing ferrule",z,base*1.30,.027)
        loupe("Haft | narrow raised trim",base*1.28,.0028,z+.012,"trim",n=24)


def ra():
    shaft(-.91,.76,base=.021)
    grip(-.235,.130,.022,.022,8,double=False)
    collar("Phoenix | taloned basal socket",.77,.050,.162,flutes=6)
    outline("Ra | cutout-flame outer copper spearhead",[
        (-.016,.69),(-.054,.759),(-.070,.867),(-.050,.842),(-.049,.942),(-.076,1.004),
        (-.032,.991),(-.030,1.094),(-.055,1.160),(-.022,1.175),(-.012,1.264),
        (0,1.398),(.018,1.269),(.013,1.217),(.043,1.161),(.039,1.076),
        (.065,1.023),(.036,.955),(.070,.894),(.057,.840),(.038,.768),(.011,.69)],.018,"gold",.007)
    blade("Ra | tempered gold cutting facets",[(.776,0,.015,.014),(.90,0,.050,.025),
          (1.02,.008,.032,.023),(1.10,-.007,.031,.018),(1.20,.002,.022,.014),(1.394,0,.0008,.001)])
    for s in (-1,1):
        jewel("Phoenix | ember heart seated between feather wings",.857,.026,.031,.127,"core",0,s*.020)
        path("Phoenix | incandescent forged vein",[(s*.021,-.006,.885),(s*.027,.012,.96),
            (s*.023,-.002,1.008),(s*.022,.011,1.071),(s*.020,-.008,1.141),(s*.011,.002,1.228),
            (s*.002,.001,1.364)],.0032,"light")
        for d in (-1,1):
            for i in range(5):
                u=.021*i
                z=.793+.031*i
                outline("Phoenix | individually beveled ivory feather",
                        [(d*.009,z-.010),(d*(.036+u*.35),z-.024),(d*(.063+u*.37),z+.007),
                         (d*(.068+u*.37),z+.052),(d*(.039+u*.34),z+.033),(d*.018,z+.012)],
                        .0047,"bone" if i%2 else "trim",.0022,s*(.017+i*.0022))
                path("Phoenix | feather gold rachis",[(s*.023,d*.021,z-.013),
                     (s*.031,d*(.038+u*.3),z+.005),(s*.027,d*(.061+u*.37),z+.034)],
                     .0017,"gold",6)
    for s in (-1,1):
        pts=[(.010*sin(i*.45+s),s*(.030+.12*sin(i*.12))+.022*sin(i*.38),
              .729-i*.034) for i in range(24)]
        ribbon("Phoenix | pale-gold floating ribbon",pts,[.003+.020*sin(pi*i/23) for i in range(24)],"cloth")
        curl("Phoenix | chased flame scroll",.709,s*.023,.018,"gold",s*.021,tube=.0025)
    collar("Phoenix | carved tail cap",-.92,.027,.070)
    jewel("Phoenix | amber tail counterweight",-.984,.027,.031,.118)
    for s in (-1,1):
        path("Phoenix | split prong around amber",[(0,s*.012,-1.045),(.012,s*.026,-1.000),
             (.011,s*.022,-.955),(0,s*.009,-.938)],.0034,"trim")


def serpent():
    shaft(-.88,.77,base=.021)
    grip(-.233,.127,.021,.023,7,double=False)
    for j in range(7):
        collar("Spear | antique gold band",.267+j*.063,.024,.015)
    blade("Serpente | faceted long silver center point",[(.731,0,.013,.009),(.876,0,.025,.016),
          (.977,0,.033,.020),(1.104,0,.021,.014),(1.353,0,.001,.001)])
    collar("Serpente | stepped seat of central head",.777,.039,.081)
    jewel("Serpente | silver faceted rivet at crest",.882,.020,.024,.100,"edge")
    for s in (-1,1):
        contour=[(s*.015,.785),(s*.091,.794),(s*.111,.853),(s*.122,.913),
                 (s*.146,.984),(s*.140,1.068),(s*.104,1.143),(s*.070,1.172),
                 (s*.090,1.101),(s*.095,1.032),(s*.080,.971),(s*.060,.935),
                 (s*.046,.946),(s*.045,1.00),(s*.029,.959),(s*.029,.895),(s*.056,.866)]
        outline("Serpente | open swept silver crescent",contour,.013,"steel",.0062)
        path("Serpente | bright cutting bevel",[(0,y,z) for y,z in contour[2:8]],.0037,"edge",8)
        for x in (-.014,.014):
            path("Serpente | gilt crescent chasing",[(x,s*.028,.811),(x,s*.073,.824),
                 (x,s*.093,.891),(x,s*.110,.977),(x,s*.123,1.040),(x,s*.106,1.100)],
                 .0025,"gold",8)
            for j in range(3):
                curl("Serpente | interlocking spiral inlay",.821+j*.031,s*(.039+j*.017),
                     .014,"trim",x,angle=s*j,tube=.0018)
        outline("Serpente | fluted trident lateral barb",[(s*.007,-.870),(s*.040,-.894),
            (s*.062,-.946),(s*.051,-1.003),(s*.034,-1.035),(s*.035,-.981),
            (s*.021,-.964),(s*.009,-.990)],.009,"gold",.004)
    blade("Serpente | trident median countertip",[(-1.104,0,.0007,.001),(-1.035,0,.021,.008),
          (-.985,0,.023,.012),(-.895,0,.013,.009)],("gold","edge","edge","gold","trim","gold","gold","trim"))
    collar("Serpente | engraved tail socket",-.880,.035,.075)


def drill():
    shaft(-.39,.104,"dark",.026)
    grip(-.205,.089,.023,.026,6,"leather")
    turned("Drill | multi-step cone arbor",[(.18+i*.98/50,.081*(1-i/50)**1.15+.002,
           .081*(1-i/50)**1.15+.002) for i in range(51)],"steel",n=32,flutes=5)
    for s in (0,pi):
        from geometry import rings
        rows=[]
        for i in range(145):
            t=i/144
            z=.170+.993*t
            a=t*tau*5.65+s
            r=.084*(1-t)**1.17+.001
            reach=.015*(1-t)**.73+.001
            rows.append([((r+k*reach)*cos(a+q),(r+k*reach)*sin(a+q),z+w*max(.003,.018*(1-t)))
                         for k,q,w in ((-.15,-.18,-.45),(.89,-.08,-.22),(1,.045,.01),(.74,.20,.22),(-.12,.22,.55))])
        rings("Drill | forged swept helical cutting flute",rows,("steel","edge","edge","dark","dark"))
    for j in range(8):
        a=j*tau/8
        points=[]
        for i in range(9):
            t=i/8
            rad=.050+.056*sin(t*pi*.65)
            az=a+.17*sin(t*pi)
            points.append((rad*cos(az),rad*sin(az),-.214+.419*t))
        path("Gauntlet | scalloped structural lattice rib",points,lambda t:.025*(.67+.4*sin(pi*t)),"dark",10,.65)
        path("Gauntlet | raised brassy knuckle reinforcement",[(x*1.16,y*1.16,z)
             for x,y,z in points],.0047,"gold",8)
        for i in (2,5,7):
            x,y,z=points[i]
            jewel("Gauntlet | faceted rivet",z,.007,.007,.016,"trim",1.16*y,1.16*x)
    for z,r in ((-.195,.058),(.106,.108),(.169,.095)):
        collar("Gauntlet | fluted roller seat",z,r,.047,"dark",8)
        loupe("Gauntlet | bearing relief",r,.005,z+.013,"edge",n=48)


def frost():
    shaft(-.80,.57,base=.019)
    grip(-.22,.082,.021,.024,6)
    blade("Geada | clear ice crystal spine",[(.482,0,.021,.012),(.558,0,.071,.030),
          (.697,-.006,.042,.027),(.821,-.006,.059,.028),(.938,.002,.037,.019),(1.219,0,.001,.001)])
    for i in range(9):
        z=.518+i*.051
        s=(-1)**i
        y=s*(.033+.014*sin(i*2.17))
        outline("Geada | faceted frigid side splinters",[(0,z-.027),(y*.80,z),
                (y*1.9,z+.106),(y*.75,z+.073),(0,z+.041)],.007+i*.0007,
                "edge" if i%3 else "core",.0025,s*.008)
    for s in (-1,1):
        jewel("Geada | frozen heart below crown",.576,.022,.030,.132,"core",0,s*.023)
        path("Geada | freeze fracture glint",[(s*d,y,z) for z,y,d in
             ((.561,0,.034),(.659,-.022,.031),(.728,.011,.028),(.798,-.007,.030),(.881,.004,.025),(.991,-.003,.017),(1.139,0,.006))],
             .002,"light")
        for j in range(4):
            curl("Geada | ornate silver filigree",.426+j*.033,s*.023,.021,
                 "trim",s*.018,j*.53,tube=.0031)
    jewel("Geada | pointed ice counterweight",-.847,.027,.026,.112,"edge")


def cane():
    profile=[(-.78,.004,.004),(-.766,.006,.006),(-.61,.007,.008),(-.43,.009,.009),
             (-.25,.010,.010),(-.124,.011,.012),(-.052,.015,.017),(-.039,.024,.028),
             (-.023,.030,.028),(.000,.023,.023),(.054,.020,.031),(.091,.022,.038),
             (.120,.020,.038),(.157,.016,.030),(.173,.009,.016)]
    turned("Cane | anatomically tapered femur and tibia",profile,"bone",n=30,flutes=5)
    for s in (-1,1):
        x=s*.007
        outline("Cane | bulbous asymmetrical femoral head and curved spur",
                [(-.067,.097),(-.058,.161),(-.032,.183),(-.003,.199),(.029,.197),
                 (.066,.176),(.076,.150),(.068,.118),(.061,.144),(.040,.151),(.027,.141),
                 (.019,.120),(.016,.079),(.026,.037),(.031,-.016),(.022,-.048),(.008,-.056),
                 (.015,-.019),(-.018,-.028),(-.026,-.064),(-.036,-.050),(-.028,-.023),
                 (-.022,.031),(-.037,.091),(-.045,.119),(-.061,.111)],.016,
                "bone",.006,x)
        for j in range(12):
            z=-.184+j*.012
            y=sin(j*5.183)*(.005+.002*cos(j))
            path("Cane | dark vascular pitting",[(s*.010,y-.001,z-.004),(s*.011,y,z),
                 (s*.011,y+.0013,z+.004)],.0009,"patina",6)
        for j in range(4):
            path("Cane | exposed trabecular branching",[(s*.014,-.016+j*.008,.140),
                 (s*.024,-.012+j*.008,.115),(s*.018,-.015+j*.008,.072),
                 (s*.021,-.014+j*.008,.031)],.0010,"trim",6)


MODELS = {"LancaRa":ra,"LancaSerpente":serpent,"PerfuradoraMontanhas":drill,
          "LancaGeada":frost,"BengalaSnape":cane}
