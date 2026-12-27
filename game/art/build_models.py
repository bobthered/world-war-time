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


traveler()
for name, draw in [("rock",rock),("maple",tree),("lantern",lantern),("wall",wall)]:
    reset()
    mesh = Mesh()
    draw(mesh,0,0)
    mesh.build(name.title())
    export(name)
reset()
ground = Mesh()
terrain(ground)
ground.build("Glade")
export("glade")
