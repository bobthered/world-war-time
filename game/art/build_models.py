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
    reset()
    m = Mesh()
    ink, gold, cream, red = "231f43", "ffae32", "fff3be", "ed384c"
    for sign, name in [(-1, "LeftBoot"), (1, "RightBoot")]:
        x = sign * .215
        leg = Mesh()
        leg.box(x, 0, .21, .29, .31, .56, "403458")
        leg.box(x, .07, .02, .33, .48, .31, ink)
        leg.box(x, .02, .31, .34, .39, .1, "bf6040")
        leg.build(name, (x, 0, .72))
        m.gem(sign*.52, .04, .82, .2, .21, .53, "35557a")
        m.gem(sign*.55, .13, .67, .17, .18, .29, ink)
        m.box(sign*.55, .13, .91, .33, .35, .1, gold)
    m.lathe(0, 0, [(.54,.57,.39),(.96,.39,.27),(1.34,.53,.32)], "276388")
    m.lathe(0, 0, [(.86,.48,.34),(.99,.44,.32)], ink)
    m.box(0,.35,.85,.22,.09,.16,gold)
    m.gem(0,0,1.16,.66,.51,.44,red)
    m.lathe(0,0,[(1.42,.58,.5),(1.74,.74,.63),(2.2,.65,.54),
                 (2.44,.39,.32,0,-.09),(2.52,.08,.06,.08,-.21)],gold,9)
    m.gem(0,.39,1.51,.58,.36,.8,cream,8)
    m.gem(0,.48,1.54,.52,.37,.73,ink,8,False)
    for sign in [-1,1]:
        m.box(sign*.19,.84,1.88,.105,.055,.19,"7cffff",False)
    m.gem(0,.44,1.31,.56,.39,.29,"ff4938")
    m.box(-.33,.67,1.36,.15,.11,.17,cream,False)
    m.build("TravelerBody")
    cape = Mesh()
    cape.lathe(0,-.31,[(.48,.7,.16,.16,-.42),(.95,.57,.19,.06,-.21),
                       (1.4,.54,.14)], red, 7)
    cape.build("Cloak", (0,-.31,1.4))
    export("traveler")


def disk(m, x, y, z, w, d, color, n=10, rough=.1):
    pts = []
    for i in range(n):
        a, r = tau*i/n, rand(1-rough, 1+rough)
        pts.append((x + w*r*cos(a), y + d*r*sin(a), z))
    m.face(pts, color, False)


def paving(m, x, y, w, d):
    bevel = rand(.05, .24)
    top = rand(.025, .06)
    color = pick(["55668b","586989","617598","687e98","596683","566988"])
    base = [(x+dx*w, y+dy*d, top) for dx,dy in [
        (-.5+bevel,-.5),(.42,-.5),(.5,-.36),(.5,.36),(.37,.5),
        (-.38,.5),(-.5,.42),(-.5,-.5+bevel)]]
    m.face(base, color, False)
    for i in range(8):
        a,b = base[i-1], base[i]
        m.face([(*a[:2],-.01),(*b[:2],-.01),b,a], "343555")
    if rand(0,1) < .47:
        disk(m,x-.24*w,y-.34*d,top+.003,.14*w,.04,"849bb0",5)
    if rand(0,1) < .35:
        m.face([(x+.5*w,y-.16,top+.002),(x+.5*w,y-.05,top+.002),
                (x+.09*w,y+.13,top+.002)],"404867",False)


def terrain(m):
    # Include the visible ground beyond the walls at all four corners.
    m.box(0,0,-1,164,164,.92,"203952")
    for _ in range(4700):
        x,y = rand(-80,80),rand(-80,80)
        disk(m,x,y,rand(-.075,-.04),rand(.65,4.4),rand(.6,3.9),
             pick(["1e344d","233c56","20505d","1c4559","273556","214452"]),8,.26)
    for j in range(-60,61):
        for i in range(-55,56):
            x,y = (i + (j%2)*.5)*1.43, j*1.28
            # A worn path crosses an octagonal flagstone clearing.
            dist = min(abs(x - 1.1*sin(y*.23)) - 2.2,
                       abs(y - 1.6*sin(x*.28)) - 1.8, math.hypot(x, y) - 4.8)
            if dist < rand(-.3,1.6):
                paving(m,x,y,rand(1.23,1.4),rand(1.1,1.25))
            elif dist < 2.2:
                disk(m,x,y,.008,.5,.34,"425b78",6)
    for i in range(10500):
        # Concentrate finer detail in the playable area.
        reach = 37 if i < 6200 else 80
        x,y = rand(-reach,reach),rand(-reach,reach)
        if abs(x - 1.1*sin(y*.23)) < 2.8 or abs(y - 1.6*sin(x*.28)) < 2.25 or x*x+y*y < 27:
            continue
        shade = pick(["116370","1b7073","227576","306684","237783","265370","318a80"])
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
        for radius, width, color in [(r, .18, "394768"),(r+.24,.065,"9ca7b1")]:
            pts = [(cos(t)*s,sin(t)*s,.064) for t,s in [
                (a,radius),(a+.119,radius),(a+.119,radius+width),(a,radius+width)]]
            m.face(pts, color, False)
        if i%6 == 0:
            reach = 4.18 if i%12==0 else 3.14
            origin = (cos(a)*1.64, sin(a)*1.64, .066)
            tip = (cos(a)*reach, sin(a)*reach, .066)
            for sign, color in [(1,"95a6b0"),(-1,"3e4c6c")]:
                side = (cos(a+sign*.15)*2.65, sin(a+sign*.15)*2.65,.066)
                m.face([origin,side,tip],color,False)
    for _ in range(2600):
        x,y=rand(-36,36),rand(-36,36)
        if x*x+y*y > 1.9:
            disk(m,x,y,rand(.067,.08),rand(.025,.135),rand(.025,.07),
                 pick(["bf5342","e88d3e","ee7351","549592","354763"]),5)


def tree(m,x,y,z=0):
    disk(m,x+.6,y+.4,.11,3.95,2.9,"1a2a47")
    for i in range(6):
        a = i*tau/6
        m.lathe(x,y,[(z,.26,.24,cos(a)*1.28,sin(a)*1.28),(z+1.4,.29,.25)],"463050",5)
    m.lathe(x,y,[(z,.86,.82),(z+1.6,.52,.46,.12,0),(z+4.6,.4,.38,-.25,0),
                 (z+9,.2,.18,.42,0)],"513452",7,rough=.18)
    for i in range(6):
        a = tau*i/6
        m.lathe(x,y,[(z+3.3+i*.32,.34,.3,-.15,0),
                     (z+6.9+i*.38,.14,.14,cos(a)*2.6,sin(a)*2.6)],"523456",5)
    for i in range(12):
        a = i * 2.4
        radius = 3.3*(1-i/13)
        xx,yy = x+cos(a)*radius,y+sin(a)*radius
        h = z+5.35+.42*i+rand(-.55,.55)
        m.lathe(xx,yy,[(h,.84,.84),(h+1.03,2.54,2.28),(h+2.5,2.05,1.88),
                       (h+3.6,.74,.63)],pick(["b92853","d53d44","e0503e","ee6937"]),7,a,.22)
        for _ in range(18):
            u = rand(0,tau)
            disk(m,xx+1.94*cos(u),yy+1.93*sin(u),h+rand(1.86,3.4),.32,.29,
                 pick(["ff9843","ef4b35","ffbd57","e34949"]),5,.35)


def rock(m,x,y):
    disk(m,x+.36,y+.17,.084,1.46,1,"182945")
    m.lathe(x,y,[(-.05,1.08,.95),(.51,1,.95),(1.19,.68,.63,-.15,0),
                 (1.36,.39,.43,-.18,0)],"525481",7,rand(0,3),.18)
    m.gem(x-.13,y,1.16,.65,.59,.25,"31877d")
    m.gem(x+.76,y+.48,-.01,.54,.47,.74,"545d81")
    m.gem(x-.6,y+.77,-.01,.36,.37,.38,"444373")


def lantern(m, x, y):
    disk(m,x+.3,y+.14,.082,1.36,.89,"192844")
    for z,w,h,color in [(0,1.62,.29,"43456e"),(.29,1.38,.13,"8395ab"),
                        (.42,1.18,.36,"494870"),(.78,.94,1.21,"605582"),
                        (1.92,1.16,.17,"302747"),(2.09,1.48,.23,"8490a9"),
                        (2.32,1.07,.25,"3d3152"),(2.57,.92,.12,"e28740"),
                        (2.69,.74,.82,"ffcf53"),(3.51,1.25,.13,"422d53")]:
        m.box(x,y,z,w,w,h,color,color!="ffcf53")
    for i in (-.39,.39):
        for j in (-.39,.39):
            m.box(x+i,y+j,2.66,.09,.09,.9,"492842")
    m.lathe(x,y,[(3.64,1,1),(4.14,.26,.26)],"2c6681",4,tau/8)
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

if "--duo" not in sys.argv:
    traveler()
    for name, draw in [("rock",rock),("maple",tree),("lantern",lantern),("wall",wall)]:
        reset()
        mesh = Mesh()
        draw(mesh,0,0)
        mesh.build(name.title())
        export(name)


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
    head.gem(0, .94, .93, .57, .63, .83, "494270")
    head.gem(0, 1.45, .85, .37, .52, .42, "ffd89d")
    head.box(0, 1.87, 1, .38, .2, .2, "211c36")
    for s in (-1, 1):
        head.box(s*.27, 1.46, 1.33, .23, .12, .15, "ffea6a", False)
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
    m.lathe(0, 0, [(0,.9,.86),(2,.35,.31),(8,.17,.13)], "503554", 7)
    for i in range(4):
        w = 2.1 - i * .31
        z = 2.5 + i * 1.65
        m.lathe(0, 0, [(z,w,w), (z+1,w*.87,w*.87), (z+4,.08,.07)],
                ["164559","176060","288482","50ab8f"][i], 8, rough=.17)


def relic(m):
    m.lathe(0, 0, [(0,.82,.76),(.36,.7,.67),(1.14,.47,.5)], "625988", 6)
    m.lathe(0, 0, [(1.1,.61,.59),(1.3,.61,.59)], "f7ae4b", 6)
    m.lathe(0, 0, [(1.53,.05,.05),(2.44,.56,.51),(3.12,.04,.04)], "6effe4", 5)
    for s in (-1, 1):
        m.gem(s*.84, 0, 1.92, .12, .12, .46, "ffdd64", 4, False)


if "--duo" not in sys.argv:
    reset()
    ground = Mesh()
    terrain(ground)
    ground.build("Glade")
    export("glade")


def cottage(m):
    # Timber frame, deep eaves, painted shingles and lit windows.
    disk(m,.45,.3,.06,4.6,3.9,"19263b")
    m.box(0,0,-.18,6.2,5.2,.85,"4a4a6b")
    m.box(0,0,.66,5.93,4.93,2.77,"d69b6a")
    for x in (-2.95,0,2.95):
        for y in (-2.48,2.48):
            m.box(x,y,.37,.26,.26,3.16,"573448")
    for side in (-1,1):
        m.box(side*3,0,.6,.15,4.94,.28,"633d50")
        for yy in (-1.22,1.22):
            m.box(side*3,yy,1.36,.14,1.4,1.38,"472d47")
            for a in (-.26,.26):
                for b in (0,.48):
                    m.box(side*3.09,yy+a,1.51+b,.06,.4,.39,"ffca58",False)
            m.box(side*3.12,yy,1.29,.32,1.6,.14,"914c42")
        m.box(side*1.96,2.55,1.44,1.16,.2,1.33,"513349")
        m.box(side*1.96,2.67,1.62,.86,.05,.94,"ffdf70",False)
        m.box(side*1.96,2.73,1.62,.12,.06,.94,"623449")
        m.box(side*1.96,2.77,2.01,.89,.06,.12,"623449")
        m.face([(side*3,-2.5,3.2),(side*3,2.5,3.2),(side*3,0,5.85)],"864c4d",False)
        for row in range(6):
            y1,y2=side*row*.56,side*(row+1)*.56
            z1=6.1-row*.48
            for i in range(10):
                x=i*.72-3.6
                color=pick(["286282","287791","328ca0","386083","267888"])
                m.face([(x,y1,z1),(x+.72,y1,z1),(x+.72,y2,z1-.48),(x,y2,z1-.48)],color,False)
                m.box(x+.36,y2,z1-.59,.72,.09,.12,"244460")
            for end in (-3.6,3.6):
                m.face([(end,y1,z1),(end,y2,z1-.48),(end,y2,z1-.75),(end,y1,z1-.27)],"bf7540",False)
    m.box(0,0,5.96,7.52,.38,.32,"d9834d")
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
        shell.gem(.39*s,-.14,.37,.59,1,.98,"b02458")
        shell.gem(.45*s,-.2,1.05,.26,.55,.38,"f55a47")
        shell.build("Plate%d" % ((s+1)//2),(s*.09,-.07,1.13))
        jaw = Mesh()
        jaw.lathe(.61*s,.6,[(.4,.16,.23),(.78,.18,.22,.22*s,.38),
                           (1.35,.03,.04,.08*s,.6)],"fdab54",5)
        jaw.build("Jaw%d" % ((s+1)//2),(.61*s,.6,.51))
    m.gem(0,-.24,.23,.76,1.01,.72,"43224a")
    m.gem(0,.67,.26,.76,.53,.83,"2c2444")
    for s in (-1,1):
        m.box(.29*s,1.16,.62,.31,.09,.21,"ff6f36",False)
        m.box(.29*s,1.22,.69,.13,.07,.11,"fff487",False)
    m.gem(0,-.34,1.11,.16,.74,.39,"64315f")


def blade(m, axe):
    m.box(0,0,-.22,.14,.14,1.31 if axe else .56,"8f4d39")
    m.gem(0,0,-.33,.16,.14,.22,"ffc54b")
    if axe:
        m.box(0,0,.87,.4,.31,.37,"59698a")
        m.lathe(.19,0,[(.48,.04,.1,.35,0),(.82,.39,.16),(1.21,.4,.12)],"9eb9db",5)
        m.box(.56,0,.54,.105,.16,.62,"ecffff",False)
    else:
        m.box(0,0,.18,.69,.21,.14,"ffb330")
        m.lathe(0,0,[(.31,.17,.1),(1.41,.13,.08),(1.84,.01,.01)],"d0faff",4,shade=False)
        m.box(.04,0,.4,.05,.21,.94,"5394b2",False)


def chest(m):
    m.box(0,0,0,1.64,1.12,.79,"8d4635")
    m.box(0,0,.82,1.7,1.17,.35,"bc683c")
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
    m.gem(0,0,.49,.25,.23,.54,"ff5461",6,False)
    m.gem(.16,.09,.67,.11,.12,.22,"ffcf68",5,False)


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


for name, draw in [("cottage",cottage),("arch",arch),
                   ("sword",lambda m: blade(m,False)),("axe",lambda m: blade(m,True)),
                   ("chest",chest),("stump",stump),("herb",herb)]:
    reset()
    mesh = Mesh()
    draw(mesh)
    mesh.build(name.title())
    export(name)


# Give each new model its own random stream so later additions cannot change
# previously shipped geometry or vertex colors.
for seed, name, draw in [(62, "merchant", merchant),
                         (63, "cypress", cypress), (64, "relic", relic)]:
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
