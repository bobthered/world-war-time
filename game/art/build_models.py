"""Regenerate the courtyard and traveler GLBs with Blender in background mode."""
import math
import random
from pathlib import Path

import bpy
from mathutils import Vector

OUT = Path(__file__).resolve().parents[1] / "assets"
OUT.mkdir(exist_ok=True)
rng = random.Random(17)
rand = rng.uniform
pick = rng.choice
sin, cos, tau = math.sin, math.cos, math.tau
light = Vector((-0.65, -0.45, 0.85)).normalized()


def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def export(name):
    bpy.ops.export_scene.gltf(
        filepath=str(OUT / (name + ".glb")), export_format="GLB",
        export_vertex_color="ACTIVE", export_materials="NONE", export_yup=True,
    )


class Mesh:
    """Flat painted facets. Coordinates use X right, Y toward the viewer, Z up."""
    def __init__(self):
        self.vertices = []
        self.faces = []
        self.colors = []

    def face(self, points, color, shade=True):
        a, b, c = (Vector(p) for p in points[:3])
        normal = (b - a).cross(c - a).normalized()
        tone = 1.0
        if shade:
            tone = 0.58 + 0.47 * max(0, normal.dot(light)) + 0.13 * normal.z
            tone *= rand(0.94, 1.06)
        rgb = [min(1.0, int(color[i:i+2], 16) / 255 * tone) for i in (0, 2, 4)]
        start = len(self.vertices)
        self.vertices.extend((x, -y, z) for x, y, z in points)
        self.faces.append(tuple(range(start, start + len(points)))[::-1])
        self.colors.extend([(*rgb, 1)] * len(points))

    def build(self, name, pivot=(0, 0, 0)):
        data = bpy.data.meshes.new(name)
        origin = Vector((pivot[0], -pivot[1], pivot[2]))
        data.from_pydata([Vector(p) - origin for p in self.vertices], [], self.faces)
        attr = data.color_attributes.new(name="Paint", type="BYTE_COLOR", domain="POINT")
        attr.data.foreach_set("color_srgb", [v for c in self.colors for v in c])
        data.color_attributes.active_color = attr
        data.update()
        obj = bpy.data.objects.new(name, data)
        obj.location = origin
        bpy.context.scene.collection.objects.link(obj)
        return obj

    def lathe(self, x, y, levels, color, n=8, angle=0, rough=0, shade=True):
        # Each horizontal ring specifies height, X/Y radii and optional lean.
        angles = [angle + i * tau / n for i in range(n)]
        radial = [rand(1 - rough, 1 + rough) for _ in angles]
        last = None
        for z, w, d, *offset in levels:
            dx, dy = offset or (0, 0)
            ring = [(x + dx + w * cos(a) * r, y + dy + d * sin(a) * r, z)
                    for a, r in zip(angles, radial)]
            if last:
                for i in range(n):
                    self.face([last[i-1], last[i], ring[i], ring[i-1]], color, shade)
            else:
                self.face(ring[::-1], color, shade)
            last = ring
        self.face(ring, color, shade)

    def box(self, x, y, z, w, d, h, color, shade=True):
        self.lathe(x, y, [(z, w / 2**0.5, d / 2**0.5),
                          (z+h, w / 2**0.5, d / 2**0.5)], color, 4, tau/8, shade=shade)

    def gem(self, x, y, z, w, d, h, color, n=7, shade=True):
        self.lathe(x, y, [(z, w*.55, d*.55), (z+h*.4, w, d),
                          (z+h*.85, w*.7, d*.7), (z+h, w*.32, d*.32)],
                   color, n, shade=shade)


def traveler():
    import runpy
    runpy.run_path(str(Path(__file__).with_name("traveler.py")), init_globals=globals())


def disk(m, x, y, z, w, d, color, n=10, rough=.1):
    pts = []
    for i in range(n):
        a, r = tau*i/n, rand(1-rough, 1+rough)
        pts.append((x + w*r*cos(a), y + d*r*sin(a), z))
    m.face(pts, color, False)


def paving(m, x, y, w, d):
    bevel = rand(.05, .24)
    top = rand(.025, .06)
    color = pick(["fcce80","f8c478","ffce82","ffd995","f6bb75","eeb567"])
    base = [(x+dx*w, y+dy*d, top) for dx,dy in [
        (-.5+bevel,-.5),(.42,-.5),(.5,-.36),(.5,.36),(.37,.5),
        (-.38,.5),(-.5,.42),(-.5,-.5+bevel)]]
    m.face(base, color, False)
    for i in range(8):
        a,b = base[i-1], base[i]
        m.face([(*a[:2],-.01),(*b[:2],-.01),b,a], "343555")
    if rand(0,1) < .47:
        disk(m,x-.24*w,y-.34*d,top+.003,.14*w,.04,"ffe19d",5)
    if rand(0,1) < .35:
        m.face([(x+.5*w,y-.16,top+.002),(x+.5*w,y-.05,top+.002),
                (x+.09*w,y+.13,top+.002)],"d89555",False)


def terrain(m):
    # Include the visible ground beyond the walls at all four corners.
    m.box(0,0,-1,164,164,.92,"79bd55")
    for _ in range(4700):
        x,y = rand(-80,80),rand(-80,80)
        disk(m,x,y,rand(-.075,-.04),rand(.65,4.4),rand(.6,3.9),
             pick(["81c35c","76be57","7bc652","78c153","7fc55c","85c75a"]),8,.26)
    for j in range(-60,61):
        for i in range(-55,56):
            x,y = (i + (j%2)*.5)*1.43, j*1.28
            # A worn path crosses an octagonal flagstone clearing.
            dist = min(abs(x - 1.1*sin(y*.23)) - 2.2,
                       abs(y - 1.6*sin(x*.28)) - 1.8, math.hypot(x, y) - 4.8)
            if dist < rand(-.3,1.6):
                paving(m,x,y,rand(1.23,1.4),rand(1.1,1.25))
            elif dist < 2.2:
                disk(m,x,y,.008,.5,.34,"b4c764",6)
    for i in range(10500):
        # Concentrate finer detail in the playable area.
        reach = 37 if i < 6200 else 80
        x,y = rand(-reach,reach),rand(-reach,reach)
        if abs(x - 1.1*sin(y*.23)) < 2.8 or abs(y - 1.6*sin(x*.28)) < 2.25 or x*x+y*y < 27:
            continue
        shade = pick(["479849","579836","59ab48","60a544","428e48","489451","378644"])
        for k in range(4):
            px,py = x+rand(-.24,.24), y+rand(-.13,.13)
            h = rand(.05,.34)
            m.face([(px-.07,py,-.09),(px+.07,py,-.09),(px+rand(-.19,.19),py,h)],shade,False)
        if rand(0,1)<.10:
            m.gem(x,y,.17,.086,.094,.14,pick(["ff9d3e","fe6571","65ffe4"]),4,False)
    # Inlaid compass rose around the spawn, broken up at stone joints.
    for i in range(48):
        a = i*tau/48
        r = 3.43
        for radius, width, color in [(r, .18, "b15a39"),(r+.24,.065,"ffecae")]:
            pts = [(cos(t)*s,sin(t)*s,.064) for t,s in [
                (a,radius),(a+.119,radius),(a+.119,radius+width),(a,radius+width)]]
            m.face(pts, color, False)
        if i%6 == 0:
            reach = 4.18 if i%12==0 else 3.14
            origin = (cos(a)*1.64, sin(a)*1.64, .066)
            tip = (cos(a)*reach, sin(a)*reach, .066)
            for sign, color in [(1,"fff4ce"),(-1,"d4874d")]:
                side = (cos(a+sign*.15)*2.65, sin(a+sign*.15)*2.65,.066)
                m.face([origin,side,tip],color,False)
    for _ in range(2600):
        x,y=rand(-36,36),rand(-36,36)
        if x*x+y*y > 1.9:
            disk(m,x,y,rand(.067,.08),rand(.025,.135),rand(.025,.07),
                 pick(["bf5342","e88d3e","ee7351","549592","354763"]),5)


def tree(m,x,y,z=0):
    # Scalloped, overlapping leaf clusters. The foliage shader preserves
    # the steps of the green ramp when mapping to another habitat.
    disk(m,x+.16,y+.16,z+.048,2.54,2.17,"264343",12,.055)
    for i in range(6):
        a = i*tau/6
        m.lathe(x,y,[(z,.272,.247,cos(a)*.894,sin(a)*.894),
                     (z+.87,.22,.23,cos(a)*.417,sin(a)*.417)],"80402c",6)
    m.lathe(x,y,[(z,.825,.758),(z+.92,.556,.499),(z+2.6,.618,.542),
                 (z+3.4,.35,.325)],"b26132",9)
    for i in range(9):
        a = i*tau/9
        m.lathe(x+.536*cos(a),y+.492*sin(a),[(z+.3,.082,.062),
                (z+1.26,.071,.077),(z+2.35,.018,.026)],"653039",5)

    def leaves(dx,dy,h,w):
        # Curved lobes share a dark underside and sloping light caps.
        for color,low,high,r,top in [
                ("174044",0,.29,.56,.925),("127145",.29,.69,.925,1.),
                ("32ad4a",.69,1.16,1.,.76),("8dd83f",1.16,1.38,.76,.31)]:
            m.lathe(dx,dy,[(h+w*low,w*r,w*r),(h+w*high,w*top,w*top,-.059*w,0)],color,
                    8,angle=.28,shade=False)
        for k in range(7):
            a = k*tau/7+.53
            fx,fy = dx+.674*w*cos(a),dy+.674*w*sin(a)
            # Pointed leaf fans wrap the entire crown, including its sides.
            x0,y0 = cos(a),sin(a)
            for side in [-1,1]:
                def leaf(u,v,up):
                    return (fx+w*(u*x0-v*y0*side),fy+w*(u*y0+v*x0*side),h+up*w)
                m.face([leaf(-.15,0,1.34),leaf(.175,.232,1.165),
                        leaf(.37,.193,.833),leaf(.117,.034,1.158)],
                       "cfec61" if (k+side)%3==0 else "72d14a",False)
                m.face([leaf(.289,0,.85),leaf(.39,.165,.726),
                        leaf(.43,.076,.579),leaf(.361,0,.681)],"209455",False)
    for j in range(2):
        count = 8 if j==0 else 5
        for k in range(count):
            a = tau*k/count+j*.37
            radius = (1.54-j*.56)*rand(.883,1.133)
            leaves(x+radius*cos(a),y+radius*sin(a),z+1.714+j*1.165+rand(-.31,.44),rand(1.056,1.38))
    leaves(x-.36,y-.13,z+3.629,1.61)
    leaves(x+.45,y+.45,z+3.842,1.284)


def rock(m,x,y):
    disk(m,x+.36,y+.17,.084,1.34,1,"284746")
    m.lathe(x,y,[(-.05,1.08,.95),(.51,1,.95),(1.19,.68,.63,-.15,0),
                 (1.36,.39,.43,-.18,0)],"8583a3",7,rand(0,3),.18)
    m.gem(x-.13,y,1.16,.65,.59,.25,"54bb65")
    m.gem(x+.76,y+.48,-.01,.54,.47,.74,"545d81")
    m.gem(x-.6,y+.77,-.01,.36,.37,.38,"444373")


def lantern(m, x, y):
    disk(m,x+.3,y+.14,.082,1.36,.89,"192844")
    for z,w,h,color in [(0,1.62,.29,"655583"),(.29,1.38,.13,"b6cad4"),
                        (.42,1.18,.36,"494870"),(.78,.94,1.21,"81709a"),
                        (1.92,1.16,.17,"302747"),(2.09,1.48,.23,"8490a9"),
                        (2.32,1.07,.25,"3d3152"),(2.57,.92,.12,"e28740"),
                        (2.69,.74,.82,"ffcf53"),(3.51,1.25,.13,"422d53")]:
        m.box(x,y,z,w,w,h,color,color!="ffcf53")
    for i in (-.39,.39):
        for j in (-.39,.39):
            m.box(x+i,y+j,2.66,.09,.09,.9,"492842")
    m.lathe(x,y,[(3.64,1,1),(4.14,.26,.26)],"127989",4,tau/8)
    m.gem(x,y,4.12,.18,.18,.36,"ffb733")
    m.box(x,y+.48,.96,.39,.04,.83,"292647")
    m.gem(x,y+.52,1.12,.11,.07,.47,"74fdeb",4,False)


def wall(m,x,y):
    m.box(0,0,-.12,1.99,1.2,1.1,"373553")
    for i in range(2):
        m.box(i-.5,0,.98,.97,1.25,.46,pick(["585679","50547a"]))
    for i in range(3):
        m.box(.66*(i-1),0,1.44,.64,1.46,.19,"687999")
    for i in range(13):
        px,py = rand(-.94,.94),rand(-.68,.68)
        m.gem(px,py,1.55,rand(.15,.46),.25,rand(.12,.32),pick(["2e7772","388076","206072"]))
        if py>.1:
            for k in range(rng.randint(2,7)):
                m.gem(px+.06*(-1)**k,.68,1.57-k*.14,.11,.1,.19,"318573",5)


import sys
if "--people" in sys.argv:
    import runpy
    runpy.run_path(str(Path(__file__).with_name("people.py")), init_globals=globals())
    sys.exit(0)

if "--woods" in sys.argv:
    import runpy
    runpy.run_path(str(Path(__file__).with_name("woods.py")), init_globals=globals())
    sys.exit(0)

if "--bestiary" in sys.argv:
    import runpy
    runpy.run_path(str(Path(__file__).with_name("bestiary.py")), init_globals=globals())
    sys.exit(0)

if "--landscapes" in sys.argv:
    import runpy
    runpy.run_path(str(Path(__file__).with_name("landscapes.py")), init_globals=globals())
    sys.exit(0)

if "--wildlife" in sys.argv:
    import runpy
    runpy.run_path(str(Path(__file__).with_name("wildlife.py")), init_globals=globals())
    sys.exit(0)

if not any(flag in sys.argv for flag in ("--duo","--village","--glade")):
    traveler()
    if "--traveler" in sys.argv:
        sys.exit(0)


def wolf(m):
    disk(m, 0, 0, .025, .82, 1.48, "242038")
    head = Mesh()
    for s in (-1, 1):
        for i, y in enumerate((.68, -.82)):
            leg = Mesh()
            x = s*.43
            knee = -.16 if not i else .19
            leg.lathe(x, y, [(.08,.14,.16), (.38,.13,.14,0,-knee*.5),
                              (.65,.21,.23,0,knee), (1.1,.26,.31)], "433256", 5)
            leg.box(x, y+.1, .10, .36, .52, .21, "b36459")
            leg.box(x, y+.26, .12, .34, .25, .17, "ffc47d")
            leg.build("Leg%d" % (2*i+(s+1)//2), (x,y,.95))
        head.gem(s*.29, .75, 1.28, .19, .24, .75, "433256", 4)
        head.gem(s*.29, .92, 1.35, .12, .08, .52, "e57957", 4)
    tail = Mesh()
    tail.lathe(0, -1, [(.7,.18,.22), (1.1,.32,.36,0,-.67), (1.7,.08,.08,0,-1)], "f89f61", 5)
    tail.build("Tail", (0,-1,.87))
    m.gem(0, -.15, .57, .65, 1.21, 1, "6c557f")
    m.gem(0, .55, .56, .75, .62, 1.18, "cf6657")
    head.gem(0, .94, .858, .723, .699, 1.095, "535193",9)
    for s in (-1,1):
        head.lathe(.32*s,.77,[(1.62,.296,.282),(1.914,.226,.203,.08*s,0),
                   (2.221,.048,.048,.18*s,-.058)],"373064",6)
        head.gem(.433*s,.944,1.822,.12,.089,.247,"fa6d52",5)
        head.gem(.47*s,1.191,.985,.284,.287,.53,"ffe3ae",7)
        head.gem(.316*s,1.49,1.285,.177,.115,.317,"2d1936",7,False)
        head.gem(.319*s,1.571,1.32,.105,.083,.214,"ffb52c",7,False)
        head.gem(.318*s,1.641,1.361,.052,.02,.147,"331938",6,False)
        head.lathe(.31*s,1.575,[(1.535,.133,.078),(1.636,.244,.082,.115*s,-.072)],"201734",5)
    head.gem(0, 1.45, .85, .37, .52, .42, "ffd89d")
    head.box(0, 1.87, 1, .38, .2, .2, "211c36")
    for s in (-1, 1):
        head.lathe(s*.24, 1.61, [(.69,.02,.02), (1,.1,.1)], "fff1cf", 4)
    head.build("Head", (0,.61,1.16))


def merchant(m):
    disk(m, 0, 0, .05, .86, .61, "262140")
    m.lathe(0, 0, [(.07,.59,.42),(.29,.61,.45),(1.18,.39,.32)], "168477")
    m.lathe(0, 0, [(.23,.63,.48),(.37,.61,.46)], "fbbe57")
    m.box(0, -.38, .6, 1.15, .45, 1.05, "9e5040")
    m.gem(0, 0, 1, .46, .4, .7, "ffcf8c")
    for s in (-1, 1):
        m.box(.2*s, .36, 1.32, .1, .06, .09, "432044")
        m.gem(.45*s, .08, .64, .21, .23, .59, "52c4a9")
    m.lathe(0, 0, [(1.59,.91,.81),(1.78,.79,.7),(2.29,.17,.16,-.29,0)], "5b3273")
    m.lathe(0, 0, [(1.81,.78,.7),(1.97,.59,.52,-.09,0)], "ffc052")
    m.gem(-.36, 0, 2.25, .15, .16, .3, "fff179", shade=False)
    m.box(0, .76, 0, 2.05, .74, .83, "723b43")
    m.box(0, .76, .76, 2.16, .83, .15, "e88856")
    for i, c in enumerate(["ff5779","ffd259","62fcd1"]):
        m.gem((i-1)*.54, .8, .91, .19, .18, .34, c)


def cypress(m):
    disk(m, 0, 0, .06, 1.56, 1.35, "18273c")
    m.lathe(0, 0, [(0,.9,.86),(2,.35,.31),(5,.17,.13)], "503554", 7)
    for i in range(4):
        w = 1.94 - i * .31
        z = 1.44 + i * .926
        m.lathe(0, 0, [(z,w,w), (z+1,w*.87,w*.87), (z+2.35,.08,.07)],
                ["164559","176060","288482","50ab8f"][i], 8, rough=.17)


def relic(m):
    m.lathe(0, 0, [(0,.82,.76),(.36,.7,.67),(1.14,.47,.5)], "625988", 6)
    m.lathe(0, 0, [(1.1,.61,.59),(1.3,.61,.59)], "f7ae4b", 6)
    m.lathe(0, 0, [(1.53,.05,.05),(2.44,.56,.51),(3.12,.04,.04)], "6effe4", 5)
    for s in (-1, 1):
        m.gem(s*.84, 0, 1.92, .12, .12, .46, "ffdd64", 4, False)


if "--duo" not in sys.argv and "--village" not in sys.argv:
    rng.seed(17)
    reset()
    ground = Mesh()
    terrain(ground)
    ground.build("Glade")
    export("glade")
    if "--glade" in sys.argv:
        sys.exit(0)


def cottage(m):
    # Timber frame, deep eaves, painted shingles and lit windows.
    disk(m,.45,.3,.06,4.6,3.9,"19263b")
    m.box(0,0,-.18,6.2,5.2,.85,"6d5d71")
    for k in range(8):
        for side in [-1,1]:
            m.box(3.08*side,.628*(k-3.5),.04,.11,.596,.51,"bda89a")
            m.box(.76*(k-3.5),2.596*side,.04,.721,.093,.51,"e0b693")
    m.box(0,0,.66,5.93,4.93,2.77,"ffe4ac")
    for x in (-2.95,0,2.95):
        for y in (-2.48,2.48):
            m.box(x,y,.37,.26,.26,3.16,"573448")
    for side in (-1,1):
        # Framed gables, round attic lights, terracotta planters and flowers.
        for u in [-2.39,0,2.39]:
            m.box(side*3.042,u,.49,.18,.19,2.84,"954232")
        m.box(side*3.071,0,3.09,.18,5.153,.23,"753745")
        m.box(side*3.013,0,3.16,.231,.215,2.577,"823731")
        m.gem(side*3.153,0,3.734,.14,.604,1.071,"622c34",10,False)
        m.gem(side*3.197,0,3.877,.161,.406,.764,"ffbd3a",10,False)
        for j in [-1,1]:
            m.box(side*3,j*1.2,1.179,.676,1.528,.285,"993831")
            m.box(side*3,j*1.2,1.425,.732,1.641,.091,"ef7034")
            for k in range(5):
                y = j*1.2+.272*(k-2)
                m.gem(side*3.288,y,1.484,.193,.215,.294,"27884a",6)
                m.gem(side*3.38,y,1.673,.107,.118,.165,["fff2bb","ff5a71","ffb227"][k%3],6,False)
        m.box(side*3,0,.6,.15,4.94,.28,"633d50")
        for yy in (-1.22,1.22):
            m.box(side*3,yy,1.36,.14,1.4,1.38,"522640")
            for a in (-.26,.26):
                for b in (0,.48):
                    m.box(side*3.09,yy+a,1.51+b,.06,.4,.39,"ffca58",False)
            m.box(side*3.12,yy,1.29,.32,1.6,.14,"914c42")
        m.box(side*1.96,2.55,1.44,1.16,.2,1.33,"513349")
        m.box(side*1.96,2.67,1.62,.86,.05,.94,"ffdf70",False)
        m.box(side*1.96,2.73,1.62,.12,.06,.94,"623449")
        m.box(side*1.96,2.77,2.01,.89,.06,.12,"623449")
        m.face([(side*3,-2.5,3.2),(side*3,2.5,3.2),(side*3,0,5.85)],"f7af72",False)
        for row in range(6):
            y1,y2=side*row*.56,side*(row+1)*.56
            z1=6.1-row*.48
            for i in range(10):
                x=i*.72-3.6
                color=pick(["ed5738","df4230","ed5738","f66a37","f05829"])
                m.face([(x,y1,z1),(x+.72,y1,z1),(x+.72,y2,z1-.48),(x,y2,z1-.48)],color,False)
                m.box(x+.36,y2,z1-.59,.72,.09,.12,"922b39")
                m.face([(x+.054,y1,z1+.01),(x+.648,y1,z1+.01),
                        (x+.648,y2,z1-.46),(x+.552,y2+side*.06,z1-.505),
                        (x+.156,y2+side*.06,z1-.505),(x+.054,y2,z1-.46)],color,False)
                m.box(x+.366,y2-side*.067,z1-.409,.502,.073,.049,"ff9941",False)
                m.box(x+.03,(y1+y2)*.5,z1-.26,.044,.089,.074,"b0362c",False)
            for end in (-3.6,3.6):
                m.face([(end,y1,z1),(end,y2,z1-.48),(end,y2,z1-.75),(end,y1,z1-.27)],"bf7540",False)
    for k in range(12):
        m.box((k-5.5)*.616,0,6.026,.586,.445,.368,"ff933b")
    m.box(0,0,5.96,7.52,.38,.32,"a03735")
    for s in (-1,1):
        m.box(s*1.084,2.573,.459,.182,.222,2.633,"77313a")
    m.box(0,2.609,2.906,2.56,.389,.242,"96352b")
    m.box(0,2.65,.44,1.84,.21,2.6,"382643")
    for i in range(5):
        m.box((i-2)*.28,2.79,.51,.25,.13,2.2,"974936")
    m.gem(.48,2.94,1.46,.11,.1,.18,"ffd064",5,False)
    for i in range(3):
        m.box(0,2.95+.34*i,0,2.26,.48,.52-.16*i,"73789a")
    for i in range(6):
        m.box(1.9,-1.55,4.25+i*.43,1,1,.42,"70516a")
    m.box(1.9,-1.55,6.81,1.24,1.24,.32,"ada0a1")
    m.box(1.9,-1.55,7.13,.79,.79,.03,"332c48")


def arch(m):
    for s in (-1,1):
        x=s*2.12
        for z in range(6):
            m.box(x,0,z*.66,1.44 if z==0 else 1.14,1.46,.63,pick(["66739a","615e85","717b95"]))
        m.box(x,0,3.93,1.59,1.76,.36,"9191aa")
        m.box(s*1.72,0,4.3,1.78,1.45,.52,"494565")
        m.box(s*1.35,0,4.84,1.65,1.42,.61,"757898")
        for k in range(6):
            m.gem(x+rand(-.52,.52),.73,4.53+rand(-.4,.4),.45,.27,.55,"3b887d")
    m.box(0,0,4.5,1.06,1.62,1.19,"b28867")
    m.gem(0,.87,4.81,.26,.1,.59,"70e8d1",5,False)
    for i in range(10):
        m.gem(rand(-2.6,2.6),rand(-.68,.68),5.36,.6,.4,rand(.28,.67),"32766c")


def beetle(m):
    disk(m,0,0,.025,1.08,.82,"201c38")
    for s in (-1,1):
        for i in (-1,0,1):
            leg = Mesh()
            leg.lathe(0,.52*i,[(.04,.11,.15,s*1.21,.25*i),(.61,.19,.15,s*.97,.12*i),
                              (.42,.22,.2,s*.4,0)],"442745",5)
            leg.gem(s*1.2,.77*i,.025,.16,.21,.18,"ff9560",5,False)
            leg.build("Leg%d" % (2*(1-i)+(s+1)//2),(s*.42,.52*i,.42))
        shell = Mesh()
        shell.gem(.39*s,-.14,.37,.626,1,1.069,"b02458",9)
        shell.gem(.46*s,-.2,1.059,.41,.664,.456,"ff4f31",8)
        shell.gem(.501*s,-.19,1.437,.207,.26,.118,"ffc434",7,False)
        shell.gem(.49*s,-.19,1.492,.148,.173,.09,"732136",7,False)
        shell.build("Plate%d" % ((s+1)//2),(s*.09,-.07,1.13))
        jaw = Mesh()
        jaw.lathe(.61*s,.6,[(.4,.16,.23),(.78,.18,.22,.22*s,.38),
                           (1.35,.03,.04,.08*s,.6)],"fdab54",5)
        jaw.build("Jaw%d" % ((s+1)//2),(.61*s,.6,.51))
    m.gem(0,-.24,.23,.76,1.01,.72,"43224a")
    m.gem(0,.67,.26,.76,.53,.83,"2c2444")
    for s in (-1,1):
        m.gem(.293*s,1.093,.574,.209,.184,.486,"ffb41a",9,False)
        m.gem(.286*s,1.209,.631,.125,.091,.336,"271b3f",8,False)
        m.gem(.276*s,1.264,.873,.072,.049,.107,"fffdcb",6,False)
    m.gem(0,-.34,1.11,.16,.74,.39,"64315f")


def chest(m):
    m.box(0,0,0,1.64,1.12,.79,"8d4635")
    m.box(0,0,.82,1.7,1.17,.35,"d64731")
    m.box(0,0,1.14,1.62,1.08,.128,"ff8342")
    m.box(0,0,.077,1.71,1.2,.091,"ffc342")
    for x in (-.6,.6):
        m.box(x,0,.04,.17,1.23,1.18,"40354e")
    m.box(0,0,.72,1.79,1.3,.14,"f7a843")
    m.box(0,.68,.52,.36,.08,.45,"ffd764",False)


def stump(m):
    m.lathe(0,0,[(-.1,.79,.72),(.56,.56,.52)],"674054",8,rough=.1)
    disk(m,0,0,.57,.46,.42,"ddb071",8)
    disk(m,0,0,.58,.22,.2,"a95c4c",8)


def herb(m):
    for i in range(6):
        a=tau*i/6
        m.lathe(0,0,[(0,.08,.08),(.31,.21,.19,.29*cos(a),.29*sin(a)),
                     (.63,.02,.01,.43*cos(a),.43*sin(a))],"33c58b",5)
    for k in range(5):
        a = tau*k/5
        m.gem(.21*cos(a),.21*sin(a),.506,.199,.192,.398,"ff3654",7,False)
    m.gem(0,0,.65,.19,.193,.34,"ffdf65",7,False)
    m.gem(.16,.09,.67,.11,.12,.22,"ffcf68",5,False)


# Keep the village identical in complete and scoped exports.
if "--duo" not in sys.argv:
    rng.seed(17)
    for name,draw in [("maple",tree),("lantern",lantern),("rock",rock),
                      ("cottage",cottage),("herb",herb),("chest",chest),("cypress",cypress)]:
        reset()
        mesh = Mesh()
        if name in ["maple","lantern","rock"]:
            draw(mesh,0,0)
        else:
            draw(mesh)
        mesh.build(name.title())
        export(name)
    if "--village" in sys.argv:
        sys.exit(0)


# Build the same two articulated models in both export modes.
state = rng.getstate()
for seed, name, draw in [(61,"wolf",wolf),(67,"beetle",beetle)]:
    reset()
    rng.seed(seed)
    mesh = Mesh()
    draw(mesh)
    mesh.build(name.title())
    export(name)
rng.setstate(state)
if "--duo" in sys.argv:
    sys.exit(0)


for name, draw in [("wall",wall),("arch",arch),("stump",stump)]:
    reset()
    mesh = Mesh()
    if name == "wall":
        draw(mesh,0,0)
    else:
        draw(mesh)
    mesh.build(name.title())
    export(name)


# Give each new model its own random stream so later additions cannot change
# previously shipped geometry or vertex colors.
for seed, name, draw in [(62, "merchant", merchant),
                         (64, "relic", relic)]:
    rng.seed(seed)
    reset()
    mesh = Mesh()
    draw(mesh)
    mesh.build(name.title())
    export(name)


# Downloadable revisions live outside the Godot project. Never republish changed
# bytes under an existing name. Build into staging.
def bank(m):
    slate, teal, gold = "343152", "219587", "ffbf4a"
    m.box(0, 0, 0, 2.5, 1.65, .27, slate)
    m.box(0, 0, .27, 2.1, 1.3, 1.53, "635675")
    m.box(0, .64, .36, 1.36, .18, 1.35, "221f42")
    for side in (-1, 1):
        m.box(side*.93, .65, .27, .32, .34, 1.55, "ffd782")
        m.box(side*.93, .65, .36, .34, .36, .18, gold)
    m.box(0, 0, 1.8, 2.55, 1.73, .19, gold)
    m.lathe(0, 0, [(1.99, 2.03, 1.44), (2.86, .56, .52)], teal, 4, tau/8)
    m.gem(0, 0, 2.79, .31, .31, .55, gold, 6, False)
    for i in range(12):
        m.box(.49*cos(i*tau/12), .8, 1+.49*sin(i*tau/12), .21, .14, .21, gold)
    m.box(0, .85, 1, .8, .1, .12, "fff6bc")
    m.box(0, .85, .61, .12, .1, .8, "fff6bc")
    m.box(0, .91, .85, .3, .1, .3, teal)


def dais(m):
    for z, r, color in [(0, 1.6, "352945"), (.19, 1.36, "eca24a"), (.24, 1.25, "79507c")]:
        m.lathe(0, 0, [(z, r, r), (z+.19, r, r)], color, 8)
    for i in range(8):
        m.gem(cos(i*tau/8)*1.2, sin(i*tau/8)*1.2, .37, .16, .16, .65, "ffe876", 5, False)


OUT = Path(__file__).resolve().parents[1] / ".godot" / "content"
OUT.mkdir(parents=True, exist_ok=True)
for seed, name, draw in [(65, "bank-1", bank), (66, "sun-dais-1", dais)]:
    rng.seed(seed)
    reset()
    mesh = Mesh()
    draw(mesh)
    mesh.build(name)
    export(name)
