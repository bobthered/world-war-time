"""The Vale traveler and optional armor. Model in metres in Godot's basis (+Y up, +Z forward).

Run through build_models.py -- --traveler. Limbs point down their local Y
axes. The game places the joint origins, including the two weapon grips.
"""
from math import cos, sin, tau, pi
from mathutils import Vector
import bpy

steel, silver, dark = "6d9fcc", "edfcff", "354278"
ink, leather, gold, light = "221b3b", "543350", "ffce77", "fff396"
sky, cobalt, navy = "3986a8", "265b89", "193960"
red, orange, skin = "ed2553", "ff3b61", "ffcc9e"
hair, auburn, copper = "542347", "9e3841", "dc513a"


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
    # Square cheeks under a low brow. Flat eye bars stay readable after
    # sampling the on-screen silhouette at approximately 11 dots/metre.
    m.profile(skin,[(1.22,.26,.27,.06),(1.31,.413,.367,.065),
                    (1.51,.437,.389,.071),(1.83,.446,.39,.063),(1.94,.364,.345)])
    for s in (-1,1):
        x = s*.18
        m.panel(ink,[(x-.056,1.395),(x+.056,1.395),(x+.056,1.58),(x-.056,1.58)],
                lambda a,b: .481-.39*(abs(a)-.12))
    if helmet:
        m.profile(dark,[(1.31,.451,.44),(1.8,.512,.495),(1.91,.49,.46)],12,arc=(.99,tau-.99))
        m.profile(steel,[(1.722,.509,.497),(1.952,.482,.461),(2.088,.343,.334),(2.14,.126,.123)])
        band(m,ink,1.674,.52,.508,.047)
        band(m,gold,1.72,.531,.521,.061)
        for s in (-1,1):
            m.profile(steel,[(1.328,.062,.117,.239,s*.4),(1.724,.1,.173,.215,s*.405)],8)
        m.stroke(silver,[(0,1.78,.501),(0,1.95,.466),(0,2.14,.119)],.053)
        m.profile(red,[(2.077,.079,.145),(2.22,.132,.208,-.034),
                       (2.45,.134,.182,-.132),(2.478,.097,.138,-.155)],8)
    else:
        face_end = len(m.verts)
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
        m.verts[face_end:] = [(x*.79,z*.81,1.24+(y-1.24)*.91) for x,z,y in m.verts[face_end:]]
    m.finish("Hat" if helmet else "Head")


def outfit(plated):
    m = Part()
    m.profile(navy if plated else cobalt,[(.54,.347,.254),(.736,.321,.248),
              (.96,.385,.301),(1.124,.32,.268),(1.251,.192,.183)])
    band(m,ink,.613,.359,.28,.114)
    m.panel(gold,[(-.066,.625),(.066,.625),(.066,.725),(-.066,.725)],.29)
    m.profile(red,[(.976,.324,.318),(1.12,.477,.391),(1.242,.448,.385),
                   (1.283,.304,.321)],12)
    m.profile(orange,[(1.158,.482,.399),(1.225,.476,.393)],12)
    m.panel(red,[(-.302,1.122),(.314,1.122),(-.037,.852)],.385)
    m.finish("Vest" if plated else "TravelerBody")
    m = Part()
    m.profile(dark if plated else navy,[(.42,.38,.295),(.624,.338,.259)])
    band(m,cobalt if plated else sky,.429,.386,.298,.057)
    m.finish("Faulds" if plated else "Belt")


def limbs(s,side,plated):
    side += "Plated" if plated else ""
    m = Part()
    m.profile(steel if plated else cobalt,[(-.241,.133,.133),(-.115,.18,.184),
              (.025,.19,.191),(.113,.118,.129)],9)
    band(m,navy if plated else sky,-.182,.185,.183,.067,n=9)
    m.finish(side+"Arm")
    m = Part()
    band(m,dark if plated else leather,-.168,.137,.138,.194,n=8)
    band(m,cobalt if plated else ink,-.143,.152,.154,.059,n=8)
    m.oval(steel if plated else skin,0,-.251,.01,.141,.155,.151,9)
    m.oval(silver if plated else skin,-s*.08,-.236,.127,.067,.08,.064,7)
    m.finish(side+"Wrist")
    m = Part()
    band(m,dark if plated else ink,-.246,.161,.166,.309,n=8)
    m.finish(side+"Thigh")
    m = Part()
    band(m,dark if plated else leather,-.224,.153,.155,.248,n=8)
    band(m,steel if plated else "994351",-.081,.172,.175,.085,n=8)
    m.finish(side+"Shin")
    m = Part()
    m.profile(ink,[(-.15,.17,.219,.077),(-.084,.192,.255,.083)],10)
    m.profile(navy if plated else leather,[(-.09,.195,.253,.083),
               (.038,.203,.246,.075),(.101,.153,.184,.045)],10)
    m.oval(cobalt if plated else "844457",0,.037,.219,.141,.046,.098)
    m.finish(side+"Foot")


def shield():
    m = Part()
    shape = [(0,-.501),(.317,-.285),(.401,.238),(0,.405),(-.401,.238),(-.317,-.285)]
    for color,w,z in [(ink,.844,.055),(steel,.76,.122),("145078",.64,.143)]:
        m.surface([[(x*w,y*w,k) for x,y in shape] for k in [z-.11,z]],color,caps=True)
    m.panel(gold,[(0,.136),(.102,0),(0,-.19),(-.102,0)],.168)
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
# A single folded streamer travels sideways past the shoulder.
m.surface([[(x,y-h,z-d),(x,y-h,z+d),(x,y+h,z+d),(x,y+h,z-d)]
           for x,y,z,h,d in [(.02,.006,.01,.087,.062),(.32,.036,-.069,.138,.077),
                              (.63,-.046,-.13,.135,.061),(.913,.04,-.2,.106,.064),
                              (1.166,.053,-.295,.031,.02)]],red,caps=True)
m.finish("Scarf")
shield()
export("traveler")
for axe in (False,True):
    reset()
    weapon(axe)
    export("axe" if axe else "sword")
