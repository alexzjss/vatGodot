from math import cos, pi, sin, tau

from geometry import badge, blade, collar, curl, grip, jewel, loupe, outline, path, ribbon, turned


KATANAS = {
    "ShinkaiKatana": (1.00, .052, .283, "crest", {
        "steel":"3c414b","edge":"ce9a45","dark":"151820","gold":"d6a447","trim":"f8cf78",
        "grip":"772632","wrap":"222027","core":"8e283c","light":"f68061","lacquer":"171821","cloth":"7a2835"}),
    "MikhailKatana": (1.13, .068, .308, "wind", {
        "steel":"aebdca","edge":"e2f7ff","dark":"3b5264","gold":"95c4d0","trim":"e0fffc",
        "grip":"263e50","wrap":"3c95ac","core":"52d1e6","light":"d8fffa","lacquer":"25455a","cloth":"57a7b2"}),
    "Kazerehai": (1.07, .075, .295, "dragon", {
        "steel":"829aaf","edge":"b1f4f9","dark":"3e2f54","gold":"dca648","trim":"fce2a1",
        "grip":"3e2754","wrap":"6a416d","core":"54dfd7","light":"c4fff5","lacquer":"543368","cloth":"75518d"}),
    "RetalhadoraNuvens": (1.00, .120, .260, "jade", {
        "steel":"303d48","edge":"59bfa9","dark":"203f32","gold":"c8984f","trim":"e6d19b",
        "grip":"193a38","wrap":"476957","core":"58dab3","light":"e0fff3","cloth":"436863"}),
    "KatanaCacadora": (.90, .083, .253, "pierced", {
        "steel":"b89240","edge":"f0d179","dark":"69603b","gold":"a57943","trim":"d5b271",
        "grip":"c7bb9b","wrap":"392221","patina":"914831","cloth":"8d2833"}),
    "Aurora": (.98, .065, .242, "sun", {
        "steel":"db9e39","edge":"ffe6a0","dark":"85613e","gold":"e3a23d","trim":"fff0b1",
        "grip":"bc9853","wrap":"eee4c6","core":"ffb930","light":"fff0a2"}),
    "NoiteSata": (.96, .073, .277, "night", {
        "steel":"23233c","edge":"6f4ca4","dark":"14151c","gold":"b59652","trim":"d9b777",
        "grip":"4f275d","wrap":"1e1b2a","core":"aa43fc","light":"e8b1ff"}),
    "Mizurehai": (.92, .059, .262, "square", {
        "steel":"4d90b8","edge":"9defff","dark":"1c516e","gold":"aa7b3f","trim":"e1bf78",
        "grip":"253e33","wrap":"334a3c","core":"3bb7de","light":"b9f8ff"}),
    "Denkirehai": (1.29, .095, .398, "small", {
        "steel":"526eac","edge":"b6d7ff","dark":"2e486f","gold":"d2a53d","trim":"fff199",
        "grip":"32699f","wrap":"e5ad38","core":"f5b927","light":"fff3a2"}),
}
SHEATHS = ("ShinkaiKatana", "MikhailKatana", "Kazerehai")
EMISSIVE = {"Kazerehai","RetalhadoraNuvens","Aurora","NoiteSata","Mizurehai","Denkirehai"}


def katana_rows(length, curve, jade=False):
    rows=[]
    for i in range(49):
        t=i/48
        y=-curve*t*t + .013*max(0,(t-.87)/.13)**1.5
        w=(.030 if jade else .023)*(1-.22*t)*min(1,max(.022,(1-t)*9)**.60)
        if jade:
            w*=1+.15*sin(t*tau*9)*sin(t*pi)
        rows.append((.113+length*t,y,w,max(.0006,.0069*(1-.70*t))*min(1,max(.25,(1-t)*14))))
    return rows


def guard_open(style):
    if style == "square":
        profile = [(-.036,-.046),(.036,-.046),(.049,-.031),(.049,.031),(.036,.046),
                   (-.036,.046),(-.049,.031),(-.049,-.031)]
        path("Tsuba | thick chamfered rectangular rim", [(x,y,.091) for x,y in profile+[profile[0]]],
             .009,"gold",10,1.5)
        collar("Tsuba | stepped rectangular mounting boss",.09,.025,.022)
        for x,y in profile[::2]:
            jewel("Recessed bronze stud",.104,.004,.004,.010,"trim",y,x)
        return
    radii={"crest":.061,"wind":.058,"pierced":.061,"sun":.067,"night":.057,"small":.042}
    count={"crest":6,"wind":5,"pierced":4,"sun":12,"night":7,"small":5}[style]
    r=radii[style]
    for z,d,c in ((.083,.005,"dark"),(.091,.004,"gold"),(.097,.003,"trim")):
        loupe("Tsuba | chased open-work rim",r,d,z,c,squash=.77,lobes=count)
    collar("Tsuba | chamfered habaki seat",.090,.026,.027)
    for j in range(count):
        a=tau*j/count
        for k,c in ((-.13,"dark"),(.14,"gold")):
            pts=[]
            for i in range(12):
                t=i/11
                b=a+k+t*(.48 if style=="wind" else -.25)
                dist=.023+(r-.023)*t
                pts.append((dist*cos(b)*.78,dist*sin(b),.087+.009*sin(pi*t)))
            path("Tsuba | curling spoke",pts,lambda t:.0033+.002*sin(pi*t),c)
        jewel("Tsuba | faceted rim stud",.095,.006,.006,.019,"trim",r*sin(a),r*cos(a)*.77)


def dragon(style):
    jade=style=="jade"
    for s in (-1,1):
        x=s*.014
        yz=[(-.049,.072),(-.058,.091),(-.051,.130),(-.034,.160),(-.026,.193),
            (-.014,.182),(-.015,.156),(.011,.149),(.039,.176),(.040,.128),
            (.067,.108),(.061,.082),(.047,.079),(.046,.101),(.018,.099),
            (.020,.078),(.039,.066),(.025,.048),(-.012,.047)]
        if jade:
            yz=[(y*1.22,z+.035*abs(y)/.065) for y,z in yz]
        outline("Dragon | carved gilt head cheek",yz,.009,"gold",.003,x)
        for k in range(3):
            path("Dragon | swept horn",[(x,-.039+k*.010,.13),(x+s*.005,-.065+k*.009,.161),
                 (x+s*.009,-.077+k*.007,.187+k*.010)],lambda t:.006*(1-.9*t),"trim")
        jewel("Dragon | set eye",.122,.008,.008,.013,"core",.026,x*1.55)
        for k in range(3):
            curl("Dragon | chased scales",.074+k*.022,-.035+k*.005,.013,"trim",x*1.66,angle=k,tube=.0021)
        for k in range(3):
            path("Dragon | fang",[(x,.029+k*.008,.104),(x,.026+k*.008,.088)],
                 lambda t:.0031*(1-.85*t),"trim")
    collar("Habaki | decorated dragon collar",.092,.029,.053)


def engrave(rows, style):
    for s in (-1,1):
        line=[]
        for i in range(161):
            t=.045+.885*i/160
            j=min(47,int(t*48))
            a=rows[j]; b=rows[j+1]; u=t*48-j
            z,y,w,d=[p+(q-p)*u for p,q in zip(a,b)]
            side=.49+.16*sin(t*31*pi)+.066*sin(t*83*pi)
            if style in ("dragon","jade","square"):
                side=.56+.19*sin(t*23*pi)+.07*sin(t*46*pi)
            v=y+w*side
            level=d*(1-(side-.26)*(.48/.36)) if side>.26 else d*.98
            line.append((s*(level+.0007),v,z))
        color="light" if style in ("dragon","jade","night","sun","square") else "trim"
        path("Hamon | flowing temper engraving",line,.00125 if style!="dragon" else .0019,color,6,.69)
        if style in ("dragon","jade","wind","square"):
            for i in range(8):
                z,y,w,d=rows[5+i*4]
                curl("Tosho | cloud inlay",z,y+.19*w,.0075,"core",
                     s*(d+.0005),angle=(i%2)*.6,tube=.00115)
        if style=="small":
            for i in range(7):
                j=4+i*5
                pts=[(s*(d+.0009),y+w*offset,z) for (z,y,w,d),offset in
                     zip(rows[j:j+5],(-.15,-.35,.18,-.30,.14))]
                path("Raijin | forked lightning engraving",pts,.0017,"core",6)
                path("Raijin | thin fork",[pts[2],(pts[3][0],pts[3][1]+.010,pts[3][2]-.007),pts[-1]],
                     .001,"light",6)
        if style=="pierced":
            for i in range(12):
                z,y,w,d=rows[5+i*3]
                outline("Pitted oxide | mottled steel",[(y-w*.6,z-.019),(y-w*.25,z-.011),
                    (y+w*.14,z+.004),(y-w*.37,z+.016),(y-w*.66,z+.009)],.00055,
                    "patina",.00025,s*d*.94)


def katana(key):
    length,curve,handle,style,_=KATANAS[key]
    rows=katana_rows(length,curve,style=="jade")
    blade("Katana | shinogi, beveled cutting edge and kissaki",rows)
    engrave(rows,style)
    if style in ("dragon","jade"):
        dragon(style)
    else:
        guard_open(style)
    collar("Habaki | stepped blade collar",.120,.027,.048)
    grip(-handle,.075,.0215,.0285,round(handle*22),
         double=style not in ("dragon","jade","square"))
    if style in ("dragon","jade","square"):
        for j in range(6):
            for s in (-1,1):
                curl("Grip | scale and cloud relief",-.028-j*handle/6,0,.013,"gold",
                     s*.026,j*.6,tube=.0028)
    if style=="pierced":
        for s in (-1,1):
            ribbon("Silk | split crimson tassel",[(0,s*.006,-handle),(.014,s*.021,-handle-.022),
                   (.017,s*.036,-handle-.068),(.027,s*.031,-handle-.09)],(.006,.012,.018,.002),"cloth")


def sheath(key):
    length,curve,_,style,_=KATANAS[key]
    sections=[]
    for i in range(51):
        t=i/50
        z=length*t
        taper=(1-.21*t)*min(1,max(.25,(1-t)*14)**.48)
        sections.append([(cos(a)*.018*taper,-curve*t*t+sin(a)*.042*taper,z)
                         for a in (j*tau/24 for j in range(24))])
    from geometry import rings
    rings("Saya | shaped lacquered scabbard",sections,("lacquer",),smooth=True)
    for t in (.016,.061,.70,.951,.983):
        y=-curve*t*t
        rr=.039*(1-.24*t)
        turned("Saya | sculpted engraved gold fitting",[(t*length-.011,rr*.40,rr*.88),
               (t*length-.008,rr*.48,rr),(t*length+.009,rr*.48,rr),
               (t*length+.013,rr*.40,rr*.88)],"gold",flutes=6,y=y)
    for s in (-1,1):
        x=s*.019
        if style=="dragon":
            z=length*.39
            y=-curve*.39**2
            for coords in (((-.012,.020),(.012,.020),(.014,-.020)),
                           ((-.012,.020),(-.015,-.016),(-.020,-.023)),
                           ((-.007,.007),(.008,.007),(.008,-.010),(-.007,-.010),(-.007,.007)),
                           (((0),.011),(0,-.017),(.008,-.018)),
                           (((-.009),-.019),(.013,-.018))):
                path("Saya | gold 風 inlay",[(x,y+u,z+w) for u,w in coords],.0014,"trim",6)
            for j in range(8):
                t=.08+j*.043
                curl("Saya | gilt scrolling cloud",length*t,-curve*t*t+(j%3-1)*.012,
                     .020,"gold",x,j*.54,tube=.0032)
        else:
            for j in range(3):
                t=.15+j*.090
                badge("Saya | raised owner crest",length*t,-curve*t*t,.013,x,"gold",5)
    for i in range(7):
        t=.111+i*.011
        loupe("Sageo | woven suspension cord",.039,.0024,length*t,"cloth",y=-curve*t*t,squash=.53)
