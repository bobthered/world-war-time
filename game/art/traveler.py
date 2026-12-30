"""The Vale traveler and optional armor. Model in metres in Godot's basis (+Y up, +Z forward).

Run through build_models.py -- --traveler. Limbs point down their local Y
axes. The game places the joint origins, including the two weapon grips.
"""
from math import cos, sin, tau, pi
from mathutils import Vector
import bpy

steel, silver, dark = "6d9fcc", "edfcff", "354278"
ink, leather, gold, light = "261b37", "873939", "ffa726", "fff396"
sky, cobalt, navy = "24cafa", "1976ce", "153e88"
red, orange, skin = "d73335", "ff7623", "ffbc76"
hair, auburn, copper = "6d2530", "ad3922", "eb5a22"


class Part:
    def __init__(self):
        self.verts = []
        self.colors = []
        self.polys = []

    def ring(self, points, color):
        start = len(self.verts)
        rgb = [int(color[i:i+2], 16) / 255 for i in (0, 2, 4)]
        for x, y, z in points:
            self.verts.append((x, -z, y))
            self.colors.extend((*rgb, 1.0))
        return list(range(start, len(self.verts)))

    def surface(self, rows, color, closed=True, caps=False):
        prev = None
        for row in rows:
            ids = self.ring(row, color)
            if prev is None:
                if caps:
                    self.polys.append(tuple(ids))
            else:
                for i in range(0 if closed else 1, len(ids)):
                    self.polys.append((prev[i-1], ids[i-1], ids[i], prev[i]))
            prev = ids
        if caps:
            self.polys.append(tuple(reversed(ids)))

    def profile(self, color, levels, n=12, arc=None, warp=None):
        # Cross sections are (height, half width, half depth, [forward, side]).
        def point(level, angle):
            y, w, d, *offsets = level
            z, x = (offsets + [0, 0])[:2]
            p = (x + w*sin(angle), y, z + d*cos(angle))
            return warp(*p, angle) if warp else p

        angles = ([arc[0] + (arc[1]-arc[0])*i/n for i in range(n+1)]
                  if arc else [tau*i/n for i in range(n)])
        # sin/cos traverse the section clockwise when seen from below.
        self.surface([[point(level, -a) for a in angles] for level in levels],
                     color, not arc, not arc)

    def oval(self, color, x, y, z, w, h, d, n=9):
        levels = []
        steps = 4 if max(w, h, d) < .04 else 6
        for i in range(steps+1):
            a = (i/steps-.5)*pi
            r = max(.03, cos(a))
            levels.append((y + h*sin(a), w*r, d*r, z, x))
        self.profile(color, levels, n)

    def stroke(self, color, points, radius=.006, n=5):
        points = list(map(Vector, points))
        rows = []
        for i, p in enumerate(points):
            along = (points[min(i+1, len(points)-1)] - points[max(i-1, 0)]).normalized()
            if i == 0:
                axis = along.orthogonal()
            across = along.cross(axis).normalized()
            axis = across.cross(along).normalized()
            rows.append([p + radius * (axis*cos(tau*k/n) - across*sin(tau*k/n)) for k in range(n)])
        self.surface(rows, color, caps=True)

    def panel(self, color, path, depth):
        # Shape in the XY plane, with a curved or flat front surface.
        points = [(x, y, depth(x, y) if callable(depth) else depth) for x, y in path]
        self.polys.append(tuple(self.ring(points, color)))

    def finish(self, name, pivot=(0, 0, 0)):
        data = bpy.data.meshes.new(name)
        origin = Vector((pivot[0], -pivot[2], pivot[1]))
        data.from_pydata([Vector(p)-origin for p in self.verts], [], self.polys)
        for p in data.polygons:
            p.use_smooth = len(p.vertices) == 4
        attr = data.color_attributes.new(name="Enamel", type="BYTE_COLOR", domain="POINT")
        attr.data.foreach_set("color_srgb", self.colors)
        data.color_attributes.active_color = attr
        data.update()
        obj = bpy.data.objects.new(name, data)
        obj.location = origin
        bpy.context.scene.collection.objects.link(obj)


def band(m, color, y, w, d, h, z=0, x=0, **kwargs):
    m.profile(color, [(y, w, d, z, x), (y+h, w, d, z, x)], **kwargs)


def head(helmet):
    m = Part()
    # A very broad, nearly flat face. The two dark eyes should each occupy
    # two pixels across at the default camera density.
    m.profile(skin, [(1.19,.21,.22,.09),(1.29,.435,.395,.09),
                     (1.44,.51,.47,.062),(1.8,.525,.475,.047),(1.99,.386,.36)])
    for s in (-1,1):
        m.oval(skin,s*.5,1.48,.08,.102,.124,.102)
        m.oval("f2794e",s*.316,1.437,.436,.088,.042,.036)
        m.oval(ink,s*.21,1.576,.495,.074,.128,.05)
        m.oval("fffdf1",s*.21-.012,1.635,.535,.031,.036,.017,6)
        m.stroke(hair,[(s*.14,1.75,.523),(s*.29,1.77,.454)],.024)
    m.stroke("9c3735",[(-.068,1.39,.527),(0,1.37,.532),(.065,1.4,.53)],.016)
    if helmet:
        m.profile(dark,[(1.36,.57,.56),(1.91,.624,.606),(2.04,.49,.51)],12,arc=(1.02,tau-1.02))
        m.profile(steel,[(1.78,.632,.63),(2.00,.549,.551),(2.155,.32,.32),(2.19,.15,.15)])
        band(m,ink,1.765,.644,.648,.075)
        band(m,gold,1.837,.644,.648,.08)
        for s in (-1,1):
            m.profile(steel,[(1.325,.085,.129,.245,s*.481),(1.811,.143,.213,.25,s*.491)],8)
            m.oval(gold,s*.5,1.695,.44,.079,.075,.057)
        m.stroke(silver,[(0,1.885,.621),(0,2.11,.369),(0,2.185,-.11)],.065)
        m.oval(gold,0,1.9,.63,.136,.139,.054,6)
        m.oval(red,0,1.91,.682,.078,.095,.04,6)
        m.profile(red,[(2.14,.095,.17),(2.34,.145,.255,-.145),(2.4,.096,.198,-.33),
                       (2.42,.024,.06,-.57)],8)
    else:
        # Back cap, sideburns and swept overlapping locks share a dark root.
        m.profile(hair,[(1.22,.366,.316,-.12),(1.43,.56,.534,-.09),
                        (1.82,.61,.586,-.046),(2.024,.403,.393)],12,arc=(1.11,tau-1.11))
        m.profile(auburn,[(1.72,.592,.6,-.042),(1.976,.584,.579,-.04),
                          (2.124,.42,.422,-.053),(2.178,.218,.202,-.04)])
        for i in range(9):
            a = 1.12 + i*.505
            x,z = sin(a),cos(a)
            m.profile(auburn if i%2 else hair,[(1.335+.066*(i%3),.04,.05,z*.61,x*.586),
                (1.685,.158,.158,z*.499,x*.492),(1.918,.157,.148,z*.431,x*.458)],7)
        for i,(x,z,h,tip) in enumerate([(-.43,.305,1.612,-.515),(.394,.35,1.607,.5),
                                        (.23,.475,1.751,.409),(-.196,.48,1.719,-.39),
                                        (.009,.484,1.679,-.137)]):
            m.profile(copper if i>=2 else auburn,[(h,.024,.035,z+.113,tip),
                (1.891,.203,.132,z+.038,x),(2.05,.206,.195,z-.098,x+.029),
                (2.153,.095,.115,.078,x*.66)],8)
        m.profile(copper,[(2.046,.221,.17),(2.236,.183,.12,-.05,.076),
                          (2.298,.018,.036,-.02,.306)],8)
        m.stroke("ff9d38",[(-.174,2.073,.458),(-.092,2.053,.513),(.03,2.04,.542)],.035)
    m.finish("Hat" if helmet else "Head")


def outfit(plated):
    m = Part()
    m.profile(steel if plated else cobalt,[(.52,.391,.29),(.726,.337,.25),
              (.955,.429,.332),(1.118,.337,.28),(1.19,.196,.193)])
    m.profile(silver if plated else sky,[(.829,.386,.296),(1.057,.437,.349),
              (1.142,.319,.28)],12,arc=(-.96,.96))
    band(m,ink,.594,.389,.30,.136)
    m.oval(gold,0,.664,.312,.135,.083,.032,6)
    m.oval(leather,0,.664,.344,.069,.047,.015,6)
    m.oval(red,0,1.137,0,.475,.145,.389,12)
    m.oval(orange,0,1.211,0,.472,.098,.393,12)
    m.panel(red,[(-.28,1.162),(.267,1.162),(-.057,.871)],.362)
    m.oval(light,.268,1.121,.324,.07,.07,.051,6)
    m.finish("Vest" if plated else "TravelerBody")
    m = Part()
    m.profile(dark if plated else navy,[(.427,.453,.325),(.609,.368,.282)])
    band(m,gold if plated else sky,.436,.458,.329,.058)
    m.finish("Faulds" if plated else "Belt")


def limbs(s,side,plated):
    side += "Plated" if plated else ""
    m = Part()
    m.profile(steel if plated else cobalt,[(-.241,.133,.133),(-.115,.18,.184),
              (.025,.19,.191),(.113,.118,.129)],9)
    band(m,gold if plated else sky,-.182,.185,.183,.067,n=9)
    m.finish(side+"Arm")
    m = Part()
    band(m,dark if plated else leather,-.168,.137,.138,.194,n=8)
    band(m,silver if plated else gold,-.143,.152,.154,.059,n=8)
    m.oval(steel if plated else skin,0,-.251,.01,.141,.155,.151,9)
    m.oval(silver if plated else skin,-s*.08,-.236,.127,.067,.08,.064,7)
    m.finish(side+"Wrist")
    m = Part()
    band(m,dark if plated else ink,-.246,.161,.166,.309,n=8)
    m.finish(side+"Thigh")
    m = Part()
    band(m,steel if plated else leather,-.224,.153,.155,.248,n=8)
    band(m,gold if plated else "cc6435",-.081,.172,.175,.085,n=8)
    m.finish(side+"Shin")
    m = Part()
    m.profile(ink,[(-.15,.17,.219,.077),(-.084,.192,.255,.083)],10)
    m.profile(steel if plated else leather,[(-.09,.195,.253,.083),
               (.038,.203,.246,.075),(.101,.153,.184,.045)],10)
    m.oval(silver if plated else "d97440",0,.037,.219,.141,.066,.098)
    m.finish(side+"Foot")


def shield():
    m = Part()
    shape = [(0,-.501),(.317,-.285),(.401,.238),(0,.405),(-.401,.238),(-.317,-.285)]
    for color,w,z in [(ink,1,.055),(gold,.94,.15),(navy,.8,.177),(cobalt,.679,.194)]:
        m.surface([[(x*w,y*w,k) for x,y in shape] for k in [z-.11,z]],color,caps=True)
    for s in (-1,1):
        m.panel(light,[(-.177,s*.171),(.177,s*.171),(0,-.042*s)],.202)
    m.finish("Shield")


def weapon(axe):
    m = Part()
    band(m,leather,-.211,.056,.056,.935 if axe else .462,n=8)
    m.oval(gold,0,-.178,0,.082,.081,.081)
    if axe:
        for color,k,z in [(dark,1,.076),(silver,.957,.083),(steel,.775,.093)]:
            shape = [(-.22,.378),(.0,.556),(.33,.356),(.407,.691),(.317,.97),(-.226,.787)]
            m.surface([[(x*k,.623+(y-.623)*k,t) for x,y in shape] for t in [-z,z]],color,caps=True)
        band(m,gold,.568,.092,.121,.264,n=8)
    else:
        m.profile(silver,[(.19,.117,.055),(.986,.104,.045),(1.21,.004,.004)],4)
        for s in (-1,1):
            m.stroke(gold,[(0,.18,0),(.199*s,.18,0),(.251*s,.247,0)],.051)
            m.panel(sky,[(-.04,.27),(.04,.27),(0,.982)],lambda x,y:s*(.061-abs(x)*.4))
            m.oval(red,0,.189,.066*s,.074,.079,.062)
    m.finish("Axe" if axe else "Sword")


reset()
for plated in (False,True):
    head(plated)
    outfit(plated)
    for sign, side in [(-1,"Left"),(1,"Right")]:
        limbs(sign,side,plated)
m = Part()
m.profile(red,[(-.39,.027,.024,-.264,.28),(-.301,.132,.046,-.171,.136),
               (-.13,.145,.046,-.076,-.024),(.04,.097,.079)],8)
m.finish("Scarf")
shield()
export("traveler")
for axe in (False,True):
    reset()
    weapon(axe)
    export("axe" if axe else "sword")
