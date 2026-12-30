"""The Vale knight. Model in metres in Godot's basis (+Y up, +Z forward).

Run through build_models.py -- --traveler. Limbs point down their local Y
axes. The game places the joint origins, including the two weapon grips.
"""
from math import cos, sin, tau, pi
from mathutils import Vector
import bpy

steel = "aec3d8"
silver = "e2eff6"
iron = "566781"
ink = "182034"
mail = "30394b"
leather = "633c32"
gold = "e7aa4d"
light = "ffdf89"
blue = "19436a"
crimson = "d7223c"
wine = "801930"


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

    def profile(self, color, levels, n=20, arc=None, warp=None):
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

    def oval(self, color, x, y, z, w, h, d, n=12):
        levels = []
        for i in range(9):
            a = (i-4)*pi/8
            r = max(.03, cos(a))
            levels.append((y + h*sin(a), w*r, d*r, z, x))
        self.profile(color, levels, n)

    def stroke(self, color, points, radius=.006, n=7):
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


def hourglass(m, x, y, z, size):
    def plate(color, points, offset):
        m.panel(color, [(x+u*size, y+v*size) for u, v in points], z+offset)

    for s in (-1, 1):
        plate(gold, [(-.72, s), (.72, s), (0, -.18*s)], .001)
        plate(ink, [(-.42, .84*s), (.42, .84*s), (0, .21*s)], .003)
        plate(light, [(-.31, .68*s), (.31, .68*s), (0, .23*s)], .004)
        plate(light, [(-.79, s), (.79, s), (.72, .86*s), (-.72, .86*s)], .006)


def torso():
    m = Part()
    m.profile(mail, [(.82,.158,.102),(.97,.17,.12),(1.14,.144,.112),
                     (1.41,.217,.124),(1.49,.222,.112),(1.563,.095,.087)])
    band(m, ink, 1.52,.083,.081,.131)
    # Ridged cuirass, articulated waist plates and buckled leather belt.
    for i in range(3):
        y, w = 1.064 + i*.057, .164+i*.007
        m.profile(iron, [(y,w,.138),(y+.058,w-.01,.118)])
        band(m, steel, y,w+.003,.14,.013)
    m.profile(steel, [(1.203,.18,.144,.012),(1.26,.199,.153,.012),
                      (1.37,.236,.167,.012),(1.441,.232,.156,.012),
                      (1.495,.202,.133,.01),(1.535,.129,.109)])
    for s in (-1,1):
        m.stroke(silver, [(0,1.235,.166),(s*.107,1.335,.166),(s*.164,1.44,.13),
                          (s*.172,1.485,.095)], .008)
        m.stroke(iron, [(0,1.22,.165),(s*.107,1.32,.164),(s*.175,1.441,.12)],.005)
        m.stroke(gold, [(s*.177,1.49,.061),(s*.154,1.435,.137),(0,1.37,.184)],.009)
    m.oval(ink,0,1.392,.185,.047,.05,.013)
    m.oval(gold,0,1.392,.198,.038,.041,.009)
    m.oval(crimson,0,1.392,.207,.023,.027,.01)
    # Split faulds over a long blue cloth.
    m.profile(blue, [(.676,.118,.024,.204),(.773,.113,.032,.174),
                     (.982,.097,.029,.139),(1.065,.095,.025,.126)], 16,
              warp=lambda x,y,z,a: (x, y+max(0,.8-y)*abs(sin(a))*.66, z))
    for s in (-1,1):
        m.stroke(gold, [(s*.101,1,.145),(s*.112,.767,.186),(0,.682,.219)],.007)
        for i in range(3):
            y, x = .833+.063*i, s*(.176-.015*i)
            m.profile(steel if i==2 else iron, [(y,.1,.139,0,x),(y+.083,.079,.128,0,x-s*.02)],14)
            band(m, silver,y,.101,.14,.011,0,x,n=14)
    hourglass(m,0,.832,.205,.066)
    band(m, ink, .984,.202,.153,.099)
    band(m, leather, .994,.204,.155,.074)
    band(m, gold, 1.055,.205,.156,.009)
    m.oval(gold,0,1.026,.159,.062,.051,.017)
    m.oval(ink,0,1.026,.172,.045,.036,.009)
    m.oval(light,0,1.026,.181,.023,.024,.006)
    for i in range(12):
        a = tau*(i+.5)/12
        m.oval(gold,.204*sin(a),1.026,.156*cos(a),.009,.01,.009,8)
    # Scarf, gorget and closed fluted sallet.
    m.profile(wine, [(1.467,.15,.127),(1.52,.201,.145),(1.583,.122,.137)])
    m.profile(crimson, [(1.505,.176,.148),(1.554,.184,.156),(1.605,.121,.128)],
              warp=lambda x,y,z,a: (x, y-.033*cos(a)+.016*sin(2*a),z))
    m.profile(ink, [(1.58,.086,.1,.037),(1.694,.116,.132,.046),
                    (1.767,.101,.121,.034)])
    m.profile(steel, [(1.668,.122,.136,.026),(1.738,.124,.152,.04),
                      (1.798,.108,.136,.041),(1.838,.074,.096,.042),
                      (1.859,.027,.041,.04),(1.862,.008,.016,.04)], 28,
              warp=lambda x,y,z,a: (x, y-.076*max(0,-cos(a))*max(0,(1.75-y)/.082), z))
    # The brow drops away into the cheek plates, leaving a thin black eye slit.
    m.profile(ink, [(1.67,.123,.134,.048),(1.737,.124,.152,.061)],24,(-1.37,1.37))
    def brow(x,y,z,a):
        return (x,y-.034*abs(sin(a))+.01*cos(3*a),z)
    for color,y,w,d,h in [(iron,1.735,.131,.168,.028),(gold,1.735,.132,.17,.009)]:
        band(m,color,y,w,d,h,.059,arc=(-1.55,1.55),warp=brow)
    m.profile(steel, [(1.594,.06,.078,.078),(1.644,.092,.102,.084),
                      (1.708,.127,.165,.071)],24,(-1.49,1.49),
              warp=lambda x,y,z,a: (x,y-.025*abs(sin(a)),z+.016*(1-abs(sin(a)))**6))
    m.stroke(silver,[(0,1.594,.17),(0,1.644,.202),(0,1.707,.252)],.005)
    for s in (-1,1):
        m.oval(gold,s*.124,1.715,.058,.012,.022,.022)
        for j in range(3):
            x = .031+.019*j
            m.stroke(ink,[(s*x,1.652,.195-j*.011),(s*(x+.006),1.684,.224-j*.011)],.005,5)
    m.stroke(gold,[(0,1.751,.204),(0,1.812,.168),(0,1.86,.101),
                   (0,1.873,.041),(0,1.852,-.045),(0,1.79,-.1),(0,1.67,-.113)],.012)
    m.finish("TravelerBody")

    cape = Part()
    # A shoulder mantle with stitched hems and long angular folds.
    def fold(u,t):
        return (.174*u*(1+.29*t)-.11*t, 1.553-t*(.66-.076*u+.049*sin(5*u)),
                -.122-.237*t-.033*sin(pi*t)+(.013+.021*t)*cos(u*9))
    for i in range(20):
        a,b = i/10-1,(i+1)/10-1
        rows = [[fold(a,t),fold(b,t)] for t in (0,.2,.52,.79,.93,.96,1)]
        cape.surface(rows, [wine,"ac1532","dd253c","ee3742","d42036","b51735"][(i+1)%6],False)
    for u in (-1,1):
        cape.stroke(gold,[fold(u,t) for t in (0,.25,.5,.75,1)],.006)
    cape.stroke(gold,[fold(i/10-1,.94) for i in range(21)],.008)
    cape.finish("Cloak",(0,1.553,-.122))


def limbs(sign, side):
    m = Part()
    m.profile(mail,[(-.48,.068,.073),(-.4,.081,.085),(-.25,.101,.11),
                    (-.105,.113,.118),(0,.09,.085)])
    m.profile(iron,[(-.376,.086,.094),(-.34,.093,.103),(-.185,.113,.125)],
              arc=(-1.86,1.86))
    band(m,leather,-.367,.09,.102,.032)
    band(m,gold,-.342,.093,.104,.009)
    m.finish(side+"Thigh")
    m = Part()
    m.oval(ink,0,0,0,.084,.077,.081)
    m.oval(steel,0,-.001,.057,.09,.093,.063)
    m.oval(silver,0,.013,.108,.017,.068,.015)
    m.profile(leather,[(-.46,.059,.061),(-.337,.052,.056),(-.205,.08,.09,-.014),
                       (-.117,.081,.087,-.008),(-.034,.067,.067)])
    m.profile(steel,[(-.39,.057,.076,.012),(-.275,.062,.083,.006),
                     (-.138,.083,.095),(-.081,.085,.088)],16,(-1.94,1.94))
    m.stroke(silver, [(0,-.389,.088),(0,-.253,.089),(0,-.096,.095)],.006)
    band(m,iron,-.114,.088,.095,.038)
    band(m,gold,-.095,.09,.097,.012)
    band(m,ink,-.406,.067,.082,.034,.009)
    m.finish(side+"Shin")
    m = Part()
    m.profile(ink,[(-.086,.067,.136,.06),(-.057,.075,.148,.062),(-.024,.073,.143,.06)])
    m.profile(leather,[(-.06,.074,.142,.059),(-.015,.077,.14,.06),
                       (.026,.061,.095,.023),(.083,.056,.062,0)])
    for i in range(3):
        z=.14-.043*i
        m.profile(iron if i==1 else steel,[(-.05,.076,.076,z),(-.012+i*.014,.07,.074,z),
                                           (.004+i*.016,.036,.047,z)],14)
    m.finish(side+"Foot")
    m = Part()
    m.profile(mail,[(-.342,.06,.062),(-.233,.074,.085),(-.093,.085,.09),(0,.084,.08)])
    band(m,leather,-.239,.078,.086,.022)
    for i in range(3):
        x,y = sign*(.038-i*.009), -.183+.053*i
        w = .103+i*.013
        m.profile(iron if i==0 else steel,[(y,w,w,0,x),(y+.09,w*.85,w*.91,0,x*.83)])
        band(m,silver,y,w+.002,w+.002,.012,0,x)
    m.profile(steel,[(-.043,.145,.145,0,.025*sign),(.036,.133,.133,0,.02*sign),
                     (.087,.098,.101,0,.017*sign),(.111,.045,.061),(.114,.023,.035)])
    band(m,gold,-.043,.146,.146,.016,0,.025*sign)
    for i in [-1,0,1]:
        m.oval(gold,sign*(.025+.143*cos(i*.87)),-.002,.139*sin(i*.87),.012,.012,.012,8)
    m.finish(side+"Arm")
    m = Part()
    m.oval(iron,0,0,0,.077,.076,.081)
    m.profile(steel,[(-.289,.043,.051),(-.248,.051,.054),(-.106,.073,.08),(-.063,.075,.072)])
    band(m,ink,-.276,.058,.059,.038)
    band(m,gold,-.243,.058,.061,.016)
    band(m,iron,-.099,.079,.082,.037)
    m.oval(ink,0,-.316,0,.061,.081,.066)
    for i in range(4):
        m.oval(iron,0,-.286-i*.022,.027,.061,.018,.045,10)
    m.oval(leather,-sign*.042,-.301,.031,.031,.047,.035,10)
    m.finish(side+"Wrist")

    # Craftable overlays are separate meshes on the corresponding limb.
    for name, y, w, d, h, z in [("Glove",-.213,.077,.083,.091,0),
            ("Leg",-.295,.109,.122,.081,0),("Shoe",-.051,.082,.101,.047,.119)]:
        part = Part()
        band(part,blue,y,w,d,h,z)
        for t in [y,y+h-.012]:
            band(part,gold,t,w+.003,d+.003,.012,z)
        part.finish(side+name)


def upgrades():
    m = Part()
    m.stroke(gold,[(0,1.845,.012),(0,1.91,-.05)],.029)
    for i in [-1,0,1]:
        m.profile(crimson if i==0 else wine,[(1.762,.009,.013,-.294,i*.045),
                  (1.89,.027,.092,-.187,i*.034),(1.942,.025,.14,-.128,i*.017),
                  (1.988,.019,.078,-.106,i*.009),(2,.01,.033,-.117)],10)
    m.finish("Hat")
    m = Part()
    for i in range(3):
        y = 1.175+i*.061
        band(m,blue,y,.191+i*.017,.174+i*.008,.065,.008,arc=(-1.3,1.3))
        band(m,gold,y,.194+i*.017,.177+i*.008,.012,.008,arc=(-1.3,1.3))
    m.finish("Vest")


def shield():
    m = Part()
    # Convex heater shield. Iron edging, gold pinstripe and a raised centre boss.
    outline = [(0,-.458),(.123,-.349),(.212,-.211),(.259,-.065),
               (.273,.193),(.16,.214),(0,.275),(-.16,.214),(-.273,.193),
               (-.259,-.065),(-.212,-.211),(-.123,-.349)]
    def ring(scale, z):
        return [(x*scale,y*scale,z-.094*(x*scale/.273)**2) for x,y in outline]
    for color, a,b in [(ink,(1,.121),(1,.165)),(silver,(1,.165),(.97,.176)),
                       (iron,(.97,.176),(.88,.18)),(gold,(.88,.18),(.848,.181)),
                       (blue,(.848,.181),(.51,.186)),("235781",(.51,.186),(.1,.19))]:
        m.surface([ring(*a),ring(*b)],color)
    p = ring(1,.121)
    for i in range(len(outline)):
        m.polys.append(tuple(m.ring([(0,0,.121),p[i],p[i-1]],leather)))
    for s in (-1,1):
        for y,z in [(.098,.116),(-.18,.116)]:
            m.stroke(ink,[(s*.09,y,z),(s*.094,0,.02),(s*.094,-.04,.024)],.022)
    for x,y,z in ring(.924,.187):
        m.oval(light,x,y,z,.009,.009,.009,8)
    hourglass(m,0,-.041,.193,.141)
    for s in (-1,1):
        m.panel(silver,[(s*.127,-.078),(s*.191,.094),(s*.12,.04),(s*.068,-.032)],
                lambda x,y:.2-.094*(x/.273)**2)
    m.oval(gold,0,-.041,.208,.034,.034,.017)
    m.oval(crimson,0,-.041,.222,.021,.021,.012)
    m.finish("Shield")


def weapon(axe):
    m = Part()
    m.profile(leather,[(-.188,.025,.025),(.169,.022,.022),
                       (.727 if axe else .19,.031,.026)],12)
    m.oval(gold,0,-.17,0,.044,.052,.037)
    for i in range(7):
        band(m,ink,i*.037-.126,.027,.028,.008,n=12)
    if axe:
        m.profile(iron,[(.555,.053,.047),(.66,.097,.057),(.743,.074,.046)],12)
        for s in (-1,1):
            m.surface([[(s*.052,.598,.032),(s*.052,.722,.036)],
                       [(s*.203,.446,.021),(s*.236,.788,.021)]],steel,False)
            m.surface([[(s*.203,.446,.021),(s*.236,.788,.021)],
                       [(s*.262,.432,0),(s*.284,.799,0)],
                       [(s*.203,.446,-.021),(s*.236,.788,-.021)],
                       [(s*.052,.598,-.032),(s*.052,.722,-.036)]],silver,False)
        band(m,gold,.516,.038,.035,.04)
    else:
        for s in (-1,1):
            m.stroke(gold,[(0,.135,0),(.081*s,.146,0),(.162*s,.116,0)],.023)
            m.oval(light,.161*s,.116,0,.022,.032,.025)
        m.profile(silver,[(.148,.063,.026),(.269,.049,.019),(.884,.034,.012),
                          (1.079,.001,.001)],4)
        for s in (-1,1):
            m.panel(iron,[(-.016,.176),(-.012,.32),(0,.885),(.012,.32),(.016,.176)],
                    lambda x,y:s*(.028-y*.014))
        m.oval(gold,0,.15,0,.062,.066,.037)
        m.oval(crimson,0,.151,0,.031,.036,.042)
    m.finish("Axe" if axe else "Sword")


reset()
torso()
limbs(-1,"Left")
limbs(1,"Right")
shield()
upgrades()
export("traveler")
for axe in (False,True):
    reset()
    weapon(axe)
    export("axe" if axe else "sword")
