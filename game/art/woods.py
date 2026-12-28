"""Blender 5.3, run build_models.py -- --woods. Articulated vertex-painted woodland cast."""
INK, CREAM, GOLD = "21172a", "fff0cf", "ffbd38"
BOTH = (-1, 1)


def taper(m, start, end, base, tip, color, n=6):
    # Orient the rings perpendicular to the bone, even for horizontal feathers.
    a, b = Vector(start), Vector(end)
    axis = (b-a).normalized()
    u = axis.orthogonal().normalized()
    v = axis.cross(u)
    spokes = [u*cos(i*tau/n)+v*sin(i*tau/n) for i in range(n)]
    low = [a+t*base for t in spokes]
    high = [b+t*tip for t in spokes]
    for i in range(n):
        m.face([low[i-1],low[i],high[i],high[i-1]], color)
    m.face(low[::-1],color)
    m.face(high,color)


def paws(x, front, back, height, radius, fur, sock, claws=False, hoof=False):
    for s in BOTH:
        for i,y in enumerate((front,back)):
            p = Mesh()
            knee = (.13 if i else -.12)*height
            p.lathe(s*x,y,[(.12,radius*.54,radius*.66),(.39*height,radius*.58,radius*.63,0,-knee),
                (.76*height,radius,radius*1.24,0,knee), (height*1.12,radius*.81,radius)],fur,6)
            p.lathe(s*x,y,[(.05,radius*.75,radius*.86,0,.08),
                (height*.42,radius*.66,radius*.68,0,-knee)],sock,6)
            p.gem(s*x,y+.09,.025,radius*.88,radius*1.31,.12+radius*.56,sock,6)
            if hoof:
                p.box(s*x,y+.19,.03,.042,.23,.16,"25131c")
            if claws:
                for j in (-1,0,1):
                    at = s*x+radius*.54*j
                    taper(p,(at,y+radius,.16),(at,y+radius*1.95,.037),.066,.012,CREAM,4)
            p.build("Leg%d" % (2*i+(s+1)//2),(s*x,y,height))


def eyes(m,x,y,z,r,color=GOLD):
    for s in BOTH:
        m.gem(s*x,y,z,r,r*.75,r*1.38,INK,6,False)
        m.gem(s*x,y+.04,z+.022,r*.68,r*.62,r,color,5,False)
        m.box(s*x,y+r*.81,z+.025,r*.43,.055,r*.8,INK,False)


def fox(m,h,t):
    red, sun = "ec4b17","ff9123"
    paws(.27,.47,-.54,.75,.145,red,INK)
    m.gem(0,-.05,.49,.42,.94,.71,red)
    m.gem(0,.54,.41,.41,.41,.85,CREAM)
    for s in BOTH:
        h.lathe(s*.27,.64,[(1.22,.21,.19),(1.61,.14,.13,s*.085,-.06),
                (1.95,.018,.02,s*.21,-.12)],INK,5)
        h.lathe(s*.27,.75,[(1.3,.17,.135),(1.79,.02,.02,.15*s,-.11)],"ff9566",5)
        taper(h,(0,.89,1.04),(.61*s,.76,1.14),.25,.02,CREAM)
    h.gem(0,.8,.91,.48,.5,.63,sun)
    taper(h,(0,1.03,1.14),(0,1.57,.99),.29,.071,red)
    h.gem(0,1.56,.94,.115,.1,.128,INK)
    eyes(h,.26,1.16,1.15,.099)
    taper(t,(0,-.66,.8),(.18,-1.46,.65),.17,.43,red)
    taper(t,(.18,-1.46,.65),(.29,-1.92,.98),.43,.32,sun)
    taper(t,(.29,-1.92,.98),(.18,-2.46,1.45),.33,.035,CREAM)
    return (.5,1.03),(-.66,.8)


def deer(m,h,t):
    tawny = "c37436"
    paws(.33,.58,-.7,1.33,.157,tawny,"522b28",hoof=True)
    m.gem(0,-.08,1.04,.55,1.18,.96,tawny)
    m.gem(0,-.19,.98,.41,.89,.48,"f8ce86")
    m.lathe(0,.56,[(1.26,.43,.46),(1.85,.34,.36,0,.22),(2.25,.23,.3,0,.37)],"974028",7)
    h.gem(0,1.02,1.94,.375,.52,.61,tawny)
    taper(h,(0,1.22,2.18),(0,1.76,1.97),.26,.16,"ffd393")
    h.gem(0,1.74,1.93,.16,.125,.16,INK)
    eyes(h,.29,1.26,2.18,.086,CREAM)
    for s in BOTH:
        for i in range(5):
            m.gem(s*(.42+.04*(i%2)),-.67+i*.225,1.58+.1*(i%2),.086,.102,.11,CREAM,5)
        taper(h,(.23*s,.88,2.29),(.78*s,.69,2.49),.164,.042,tawny)
        points = [(.18,.94,2.37),(.4,.84,2.77),(.81,.58,2.96),(1.13,.19,3.54)]
        for i,(x,y,z) in enumerate(points[:-1]):
            a,b,c = points[i+1]
            taper(h,(x*s,y,z),(a*s,b,c),.105-.02*i,.085 if i<2 else .016,"ffdc90")
            taper(h,(x*s,y,z+.09),((x+.07)*s,y+.27,z+.57),.074,.012,CREAM,5)
    taper(t,(0,-.9,1.45),(0,-1.39,1.9),.212,.052,CREAM)
    return (.74,1.96),(-.9,1.45)


def bear(m,h,t):
    fur = "69372e"
    paws(.61,.86,-.84,1.25,.46,fur,"402032",True)
    m.gem(0,-.22,.43,1.05,1.57,1.64,fur,9)
    m.gem(0,.59,.62,1.12,1.06,1.79,"8d4725",9)
    for s in BOTH:
        m.lathe(.41*s,1.24,[(.79,.05,.09,-s*.38,.05),(1.32,.24,.27),
                (1.56,.13,.13,s*.18,-.18)],"ffd391",6)
        h.gem(.51*s,1.15,1.85,.241,.225,.48,"482034")
        h.gem(.51*s,1.29,1.92,.143,.135,.28,"c5764d")
    h.gem(0,1.32,1.06,.758,.73,1.1,"78402a",9)
    h.gem(0,1.86,1.03,.47,.52,.61,"e7995b")
    h.gem(0,2.22,1.29,.28,.21,.245,INK)
    eyes(h,.43,1.85,1.54,.131)
    t.gem(0,-1.62,1.15,.21,.3,.41,"51263a")
    return (.93,1.43),(-1.48,1.22)


def bobcat(m,h,t):
    coat = "e7944b"
    paws(.33,.54,-.66,.89,.203,coat,"f6cc8c",True)
    m.gem(0,-.09,.48,.53,1.14,.86,coat)
    m.gem(0,-.64,.58,.56,.63,.89,"c76834")
    h.gem(0,.88,.78,.56,.57,.88,coat)
    for s in BOTH:
        for i in range(5):
            m.gem((.36 if i%2 else .48)*s,-.88+.29*i,1.09 if i%2 else .85,.094,.134,.155,"603034",5)
        for j in (0,1):
            taper(h,(.38*s,.91,1.14+j*.16),((.66+.09*j)*s,.81,.68+j*.22),.2,.013,CREAM,5)
        taper(h,(.31*s,.75,1.4),(.52*s,.68,1.89),.21,.061,"613142",5)
        taper(h,(.5*s,.68,1.82),(.62*s,.57,2.18),.073,.009,INK,4)
        h.gem(.161*s,1.33,.94,.22,.23,.26,CREAM)
        taper(h,(.13*s,1.37,1.39),(.42*s,1.23,1.5),.064,.056,"583035")
    h.gem(0,1.49,1.09,.116,.092,.108,"622035")
    eyes(h,.256,1.32,1.22,.109,"99f6a4")
    taper(t,(0,-1,1),(0,-1.43,1.31),.134,.177,coat)
    taper(t,(0,-1.43,1.31),(0,-1.52,1.48),.181,.091,INK)
    return (.54,1.15),(-1,1)


def wolverine(m,h,t):
    fur, streak = "372635","ffbf55"
    paws(.41,.54,-.65,.66,.26,fur,"271a30",True)
    m.gem(0,-.16,.36,.65,1.18,.91,fur,8)
    m.gem(0,.4,.37,.71,.81,1.04,"593040")
    h.gem(0,1,.5,.56,.59,.78,"351e34")
    h.gem(0,1.42,.52,.37,.33,.45,"ac654b")
    h.box(0,1.67,.73,.31,.16,.14,INK)
    for s in BOTH:
        # Golden saddle runs down both flanks to the rump.
        m.lathe(0,0,[(.75,.11,.19,s*.52,-.89),(.92,.125,.53,s*.54,-.43),
                (1.16,.145,.46,s*.46,.1),(1.38,.119,.14,s*.28,.44)],streak,6)
        h.gem(.41*s,.87,1.02,.151,.194,.31,fur)
        taper(h,(.11*s,1.52,1),(.48*s,1.18,1.105),.081,.122,streak)
        taper(h,(.45*s,.95,.92),(.66*s,.61,.42),.216,.024,"814331")
        taper(h,(.216*s,1.58,.67),(.216*s,1.61,.418),.063,.014,CREAM,4)
    eyes(h,.31,1.408,.812,.09,"ff6743")
    taper(t,(0,-.89,.81),(0,-1.49,.94),.23,.36,"583440")
    taper(t,(0,-1.49,.94),(0,-2.05,.38),.36,.075,INK)
    return (.65,.89),(-.89,.81)


def hawk(m,h,t):
    russet = "ae4726"
    m.gem(0,-.08,.53,.409,1.036,.74,russet)
    m.gem(0,.44,.454,.367,.56,.594,CREAM)
    h.gem(0,.79,.78,.363,.46,.641,"ffefcb")
    taper(h,(0,1.11,1.11),(0,1.485,.983),.16,.085,GOLD)
    taper(h,(0,1.484,1.023),(0,1.444,.79),.087,.011,INK)
    eyes(h,.25,1.082,1.11,.103)
    for s in BOTH:
        wing = Mesh()
        wing.lathe(s*1.08,0,[(.84,.81,.41),(.99,.96,.696),(1.18,.72,.47)],russet,7)
        for i in range(7):
            x = 1.39-.14*i
            y = .56-.176*i
            end = ((2.65-.095*i)*s,.25-i*.278,1.22-.047*i)
            joint = ((x+.66)*s,y-.215,1.12)
            taper(wing,(s*x,y,1.05),joint,.176,.15,"f89b45" if i%2 else "f3c478")
            taper(wing,joint,end,.151,.024,INK if i%2 else "4b2a36")
        wing.build("Wing%d" % ((s+1)//2),(s*.281,.06,1))
        foot = Mesh()
        taper(foot,(s*.19,.19,.74),(s*.26,.431,.355),.075,.094,GOLD)
        for j in (-1,0,1):
            taper(foot,(s*.26,.431,.355),(s*.26+.106*j,.701,.176),.065,.011,INK,4)
        foot.build("Foot%d" % ((s+1)//2),(s*.19,.19,.74))
    for i in range(-2,3):
        taper(t,(.097*i,-.72,.855),(.226*i,-1.69+.044*abs(i),.859),.133,.104,russet if i%2 else GOLD)
        taper(t,(.226*i,-1.69+.044*abs(i),.859),(.26*i,-1.945+.044*abs(i),.857),.108,.08,INK)
    return (.54,1),(-.69,.87)


for i, draw in enumerate([fox, deer, bear, hawk, bobcat, wolverine]):
    reset()
    rng.seed(740+i)
    torso, skull, brush = Mesh(), Mesh(), Mesh()
    neck, root = draw(torso,skull,brush)
    skull.build("Head",(0,*neck))
    brush.build("Tail",(0,*root))
    torso.build("Torso")
    export(draw.__name__)
