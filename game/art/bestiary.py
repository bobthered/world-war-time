"""A wild bestiary. Run build_models.py -- --bestiary in Blender.
Builds eight independent static GLBs and the declarative combat book in staging.
Each column below is a body plan, each row is a habitat. Keep both orders stable.
"""
import json
import hashlib

DEST = OUT.parent / ".godot" / "bestiary"
DEST.mkdir(parents=True, exist_ok=True)
BIOMES = ["meadow", "forest", "desert", "ice", "marsh", "lava", "ruins", "rocky"]
NAMES = [
    """Honeycomb | Pasture ram | Seed thief | Skylark | Burdock mole | Straw mantis | Dew scuttler | Foxtail
       Milkweed | Barley bison | Briarback | Bell adder | Wind dancer | Haystack | Pollen mite | Cloud calf
       Buttercup | Orchard ox | Kite mouse | Wheel weevil | Cricket king | Meadow reaper | Starling | Nest guard
       Honey jar | Clover knight | Harvest moon | Rainmaker | Grass pike | Marigold | Bloom shepherd | Poppy moth""",
    """Bark borer | Stag of yew | Twig prowler | Nightjar | Root breaker | Leafcutter | Pine widow | Moss lynx
       Toadstool | Wild aurochs | Log turtle | Viperoot | Glade wisp | Oak elder | Gall wasp | Cedar calf
       Foxglove | Crown elk | Bat squirrel | Acorn wheel | Fern hopper | Woodcutter | Canopy owl | Bramble crab
       Sap pot | Briar squire | Witch ring | Hollow stump | Leaf lance | Ash imp | Dryad | Ghost silk""",
    """Sun scarab | Oryx | Salt jackal | Dust vulture | Dune driller | Sand shear | Tomb spider | Fennec
       Cactus cap | Pack bull | Oasis tortoise | Sidewinder | Mirage | Mesa giant | Sand gnat | Windsail
       Aloe maw | Longhorn | Sand bat | Tumble thorn | Locust | Sickle priest | Sand ibis | Dune scorpion
       Water urn | Brass guard | Sun dial | Glass kiln | Sawfish | Cinder mask | Dowsing rod | Mosaic moth""",
    """Rime tick | Glacier ibex | White fang | Snow petrel | Ice auger | Shard claw | Flake spinner | Aurora cat
       Frost cap | Woolly yak | Ice floe | Floe eel | Polar light | Drift giant | Hail fly | Ice narwhal
       Snowdrop | Tundra musk ox | Cave bat | Ice wheel | Glacier flea | Winter axe | Crown penguin | Fjord crab
       Snow globe | Blue lancer | Halo | Ice cannon | Frozen spear | Sleet imp | North wind | Snow silk""",
    """Mud skipper | Reed stag | Fen hound | Bog crane | Peat snout | Pond skater | Raft spider | Otterling
       Spore bell | Bog buffalo | Snapping lid | Marsh cobra | Will o dew | Silt ogre | Blood gnat | Mire ray
       Fly trap | Mangrove bull | Flying frog | Water wheel | Cane toad | Swamp hook | Reed heron | Fiddler
       Bog jar | Rust diver | Lily ring | Geyser | Needle gar | Algae mask | Bog witch | Lantern moth""",
    """Coal hopper | Furnace ram | Scoria hound | Firebird | Blast bore | Hot tongs | Magma crawler | Soot cougar
       Smoke cap | Boiler ox | Basalt shell | Lava worm | Fire sprite | Crucible | Spark fly | Coal whale
       Flare bud | Pyre horns | Ember bat | Fire wheel | Furnace flea | Iron smith | Phoenix chick | Slag claw
       Pitch jug | Kiln guard | Eclipse | Mortar | Hot poker | Cinder devil | Flame keeper | Ash moth""",
    """Clock tick | Bronze ram | Courtyard dog | Gargoyle | Bell drill | Compass | Gear walker | Sphinx
       Brass bell | War engine | Reliquary | Chain wyrm | Lost hour | Stone sentinel | Key fly | Airship
       Glass rose | Idol ox | Vault bat | Cogwheel | Watch spring | Headsman | Raven scribe | Locksmith
       Amphora | Warden pawn | Astrolabe | Siege tower | Ballista | Masquerade | Time keeper | Tapestry""",
    """Ore beetle | Crag goat | Quarry dog | Cliff hawk | Flint drill | Shale slicer | Quartz spider | Slate cat
       Geode | Boulder bison | Shieldback | Gravel snake | Lodestone | Rock troll | Copper fly | Sky boulder
       Stone flower | Flint ox | Crystal bat | Grindstone | Crag jumper | Pick bearer | Stone rook | Fault claw
       Clay flask | Onyx guard | Orbit | Quarry gun | Flint arrow | Coal sprite | Prospector | Cave moth"""
]
# Base, highlight, luminous eye, shadow, pale edge.
PALETTES = [
    "c66723 ffb915 ffeb69 401941 fff1ad", "12745f 88ce39 95ffaf 232142 fbe27b",
    "c24b2a ffab48 35fff1 542452 fff0ae", "2464b5 54daed ffe779 241a5d e4ffff",
    "4742a1 24c39b ffff79 222142 ff7bba", "4b334b e12e1f ffe445 24192d ffa32c",
    "515381 d3a348 42ffda 271835 ffe7ae", "635987 a88bc6 ff8b39 272038 ffe48c"
]
# Thirty-two attack geometries and the movements that lead into them.
MOVES = """cross horns pincer flight drill blades web hunt
           spores stampede shell coil spiral fault swarm wake
           petals antlers eclipse wheel ricochet cleave talons scissors
           burst thrust orbit mortar lance hex staff flutter""".split()
# Full cue sequences use the species' body plan plus a habitat cadence.
# Distinct non-signature move orders even if the signature is ignored.
OPENERS = ["rush", "snap", "step", "fan", "jump", "burrow", "dive", "retreat"]
FOLLOW = ["snap", "fan", "rush", "jump"]
CADENCE = ["jump", "step", "burrow", "fan", "snap", "rush", "retreat", "dive"]
EFFECT = ["rebloom", "snare", "gust", "chill", "siphon", "ignition", "gravity", "rupture"]
SIDE = (-1, 1)


def rod(m, a, b, r, color, tip=None, n=5):
    """Tapered sections oriented along an arbitrary spine, including horizontal horns."""
    a, b = Vector(a), Vector(b)
    axis = (b-a).normalized()
    u = axis.orthogonal().normalized()
    v = axis.cross(u)
    rays = [u*cos(tau*i/n) + v*sin(tau*i/n) for i in range(n)]
    lo = [tuple(a+r*d) for d in rays]
    hi = [tuple(b+(r if tip is None else tip)*d) for d in rays]
    m.face(lo[::-1], color)
    m.face(hi, color)
    for i in range(n):
        m.face([lo[i-1], lo[i], hi[i], hi[i-1]], color)


def dart(m, a, b, r, color):
    rod(m, a, b, r, color, .018, 4)


def ring(m, x, y, z, radius, width, color, horizontal=False, n=10):
    def point(a, r):
        return (x+cos(a)*r, y+sin(a)*r, z) if horizontal else (x+cos(a)*r, y, z+sin(a)*r)
    for i in range(n):
        a, b = tau*i/n, tau*(i+1)/n
        m.face([point(a, radius-width), point(a, radius), point(b, radius),
                point(b, radius-width)], color, False)


def model(m, h, k):
    base, trim, glow, ink, ivory = PALETTES[h].split()
    # The hue, body proportions and ornament change with species. Silhouettes
    # remain legible from the high camera, even at 12 pixels to the metre.
    if (k+h) % 3 == 1:
        trim, ivory = ivory, trim
    if (k*3 + h) % 5 == 0:
        base, ink = ink, base
    def gem(p, size, c, lit=True):
        x,y,z = p
        w,d,r = size
        m.gem(x,y,z-r,w,d,2*r,c,6,lit)
    def legs(count, hip, span, height, radius, bend):
        for i in range(count):
            y = (i - (count-1)/2)*span
            for s in SIDE:
                x = s*hip
                foot = x+s*bend*.58
                knee = (x+s*bend,y-.14,height*(1.25 if bend>.6 else .54))
                rod(m,(x*.65,y,height),knee,radius,base,radius*.85)
                rod(m,knee,(foot,y+.14,.09),radius*.82,ink,radius*.5)
                gem((foot,y+.19,.105),(radius*.98,radius*1.55,.11),trim)
    def head(p, r, beak=False):
        x,y,z = p
        gem(p,(r,r*.87,r*.88),base)
        gem((x,y+.6*r,z+.05*r),(.91*r,.48*r,.52*r),ink)
        for d in SIDE:
            gem((x+d*r*.43,y+.98*r,z+.21*r),(.15*r,.135*r,.23*r),glow,False)
        if beak:
            dart(m,(x,y+r*.85,z-.15*r),(x,y+r*1.74,z-.5*r),.39*r,ivory)
        return (x,y,z+.69*r)
    def wing(s, length, y, z, rise, broad):
        root = (s*.23,y,z)
        end = (s*length,y-.46,z+rise)
        rod(m,root,end,.145,trim,.065)
        for j in range(4):
            t = .2+j*.2
            start = (s*length*t,y-.46*t,z+rise*t)
            tip = (s*length*(t+.31),y-broad*(1.5-.14*j),z+rise*(t+.1)-.23)
            dart(m,start,tip,broad*.32,ivory if j==3 else (base if j%2 else trim))
    def tusks(y, z, width, height):
        for s in SIDE:
            knee = (s*width,y+.03,z+.16)
            rod(m,(s*.24,y,z),knee,.20,trim,.13)
            dart(m,knee,(s*width*1.16,y-.26,z+height),.14,ivory)
    if k == 0:  # Six-legged shield beetle
        legs(3,.49,.41,.53,.135,.49)
        gem((0,-.24,.78),(.83,.96,.65),trim)
        rod(m,(0,.39,.97),(0,-1.06,1.19),.12,ink,.07)
        top = head((0,.65,.61),.49)
        for s in SIDE:
            dart(m,(s*.35,.84,.45),(s*.25,1.55,.85),.16,ivory)
    elif k == 1:  # Compact curling ram
        legs(2,.42,1.04,.87,.2,.13)
        gem((0,-.3,1),(.7,.94,.64),ivory)
        top = head((0,.63,1.23),.6)
        for s in SIDE:
            ring(m,s*.7,.62,1.46,.48,.19,trim)
            dart(m,(s*.62,.59,1.23),(s*.97,.98,1.42),.16,ink)
    elif k == 2:  # Hunting canine
        legs(2,.36,1.27,.84,.16,.17)
        gem((0,-.1,.9),(.52,1.15,.44),base)
        top = head((0,.87,1.08),.48)
        gem((0,1.34,.92),(.26,.42,.19),ivory)
        dart(m,(0,-.9,.93),(.34,-1.91,1.46),.25,trim)
        for s in SIDE:
            dart(m,(s*.31,.79,1.31),(s*.49,.6,1.92),.2,ink)
    elif k == 3:  # Long-winged hunter
        gem((0,0,1.28),(.41,.9,.48),base)
        top = head((0,.69,1.56),.39,True)
        for s in SIDE:
            wing(s,1.95,.26,1.34,.56,.68)
            dart(m,(0,-.48,1.2),(s*.48,-1.72,1.03),.24,trim)
            dart(m,(s*.15,.1,1.06),(s*.25,.27,.5),.09,ivory)
    elif k == 4:  # Mole with a spiral drill nose
        gem((0,-.22,.61),(.82,.93,.61),base)
        top = head((0,.56,.7),.55)
        for n in range(4):
            rod(m,(0,1+n*.21,.6),(0,1.29+n*.21,.6),.37-.085*n,ivory if n%2 else trim,.28-.085*n)
        for s in SIDE:
            gem((s*.8,.23,.45),(.38,.56,.41),trim)
            for i in range(3):
                dart(m,(s*(.55+.21*i),.54,.45),(s*(.64+.23*i),1.15,.14),.115,ivory)
    elif k == 5:  # Praying mantis
        legs(2,.43,.7,.67,.103,.74)
        rod(m,(0,-1.36,.8),(0,0,.65),.31,trim,.21)
        rod(m,(0,0,.65),(0,.43,1.66),.26,base,.16)
        top = head((0,.48,1.73),.43)
        for s in SIDE:
            rod(m,(s*.17,.27,1.18),(s*1.06,.82,1.67),.11,trim,.16)
            dart(m,(s*1.06,.82,1.67),(s*.72,1.48,.48),.22,ivory)
    elif k == 6:  # High, splayed spider
        legs(4,.46,.39,.68,.102,1.03)
        gem((0,-.42,.9),(.66,.73,.68),trim)
        top = head((0,.44,.71),.46)
        for s in SIDE:
            dart(m,(s*.28,.81,.59),(s*.16,1.07,.24),.13,ivory)
    elif k == 7:  # Stalking cat with two raised tails
        legs(2,.35,1.05,.67,.17,.12)
        gem((0,-.2,.79),(.46,1,.46),trim)
        top = head((0,.67,.9),.54)
        for s in SIDE:
            rod(m,(s*.1,-.79,.78),(s*.67,-1.18,1.43),.13,base,.1)
            dart(m,(s*.67,-1.18,1.43),(s*.49,-.76,2),.17,trim)
            dart(m,(s*.21,.64,1.13),(s*.65,.54,1.67),.22,ivory)
    elif k == 8:  # Fungal colony
        for x,y,r in [(0,0,1),(-.81,.26,.48),(.74,-.23,.61)]:
            rod(m,(x,y,.03),(x,y,r*1.31),.39*r,ivory,.24*r)
            m.lathe(x,y,[(1.16*r,.94*r,.9*r),(1.29*r,1.01*r,.96*r),(1.83*r,.44*r,.42*r)],trim,8)
            for s in SIDE:
                gem((x+s*.29*r,y+.73*r,1.44*r),(.13*r,.14*r,.14*r),glow,False)
        top = head((0,.17,.76),.42)
        top = (0,0,1.8)
    elif k == 9:  # Humped bison
        legs(2,.58,1.32,1,.26,.09)
        gem((0,-.14,1.23),(.83,1.32,.88),base)
        gem((0,.39,1.42),(.92,.78,.8),trim)
        top = head((0,1,.84),.63)
        tusks(.88,1.07,1.31,.61)
        top = (0,.08,2)
    elif k == 10:  # Low plated turtle
        legs(2,.68,1.1,.36,.21,.28)
        gem((0,0,.66),(1.02,1.19,.68),base)
        for i in range(6):
            a = i*tau/6
            gem((.63*cos(a),.7*sin(a),.95),(.37,.39,.22),trim)
        head((0,1.11,.4),.36)
        top = (0,0,1.31)
    elif k == 11:  # Reared serpent
        pts = [(cos(i*.71)*(.8-i*.052),sin(i*.71)*.65,i*.135+.2) for i in range(13)]
        for i,p in enumerate(pts[1:]):
            rod(m,pts[i],p,.27,base if i%2 else trim,.25)
        top = head(pts[-1],.5)
        for s in SIDE:
            dart(m,(s*.43,.09,1.67),(s*1.06,-.19,1.11),.26,ivory)
    elif k == 12:  # Wisp with broken orbit
        ring(m,0,0,1.39,.97,.07,trim)
        for n in range(3):
            a = n*tau/3
            gem((cos(a)*.98,0,1.39+sin(a)*.98),(.22,.2,.26),ivory)
        top = head((0,0,1.34),.51)
        dart(m,(0,0,1.1),(0,-.76,.19),.34,glow)
    elif k == 13:  # Heavy knuckle walker
        legs(1,.46,0,.97,.28,.21)
        gem((0,0,1.38),(.78,.6,.79),base)
        top = head((0,.29,1.98),.45)
        for s in SIDE:
            rod(m,(s*.53,0,1.59),(s*1.15,.27,.69),.37,trim,.24)
            gem((s*1.17,.33,.45),(.43,.48,.46),ink)
            m.box(s*1.19,.7,.38,.54,.14,.22,ivory)
    elif k == 14:  # Needle insect
        gem((0,.04,1.27),(.48,.88,.47),trim)
        top = head((0,.76,1.28),.41)
        dart(m,(0,.96,1.14),(0,1.86,.65),.11,ink)
        for s in SIDE:
            for y in [-.56,.21]:
                dart(m,(s*.21,y,1.46),(s*1.34,y-.59,2.03),.29,ivory)
                dart(m,(s*.26,y,1.18),(s*.68,y+.09,.41),.077,base)
    elif k == 15:  # Flying whale
        gem((0,0,1.29),(.89,1.41,.74),base)
        gem((0,.24,1.04),(.81,1.24,.45),ivory)
        top = head((0,.75,1.38),.54)
        for s in SIDE:
            dart(m,(s*.56,.44,1.24),(s*1.79,-.56,1.04),.43,trim)
            dart(m,(0,-1.01,1.4),(s*.84,-1.91,1.86),.33,ivory)
    elif k == 16:  # Walking carnivorous flower
        for i in range(7):
            a = tau*i/7
            dart(m,(0,0,.32),(cos(a)*1.2,sin(a)*1.2,.03),.28,base)
            dart(m,(0,0,1.41),(cos(a)*1.05,sin(a)*1.05,1.86+.31*sin(a)),.33,trim)
        rod(m,(0,0,.16),(0,0,1.46),.26,ink,.17)
        top = head((0,.2,1.49),.51)
    elif k == 17:  # Tall, split-antlered ungulate
        legs(2,.43,1.21,1.17,.144,.16)
        gem((0,-.13,1.26),(.57,1.04,.56),base)
        rod(m,(0,.5,1.14),(0,.71,1.96),.43,trim,.31)
        top = head((0,.91,1.96),.45)
        for s in SIDE:
            rod(m,(s*.21,.78,2.1),(s*1.16,.47,2.52),.136,ivory,.09)
            for n in range(3):
                x = .58+n*.29
                dart(m,(s*x,.72-.13*n,2+.44*x),(s*(x+.14),.36,3-.09*n),.105,ivory)
    elif k == 18:  # Hook-tipped bat
        top = head((0,.23,1.2),.5)
        for s in SIDE:
            dart(m,(s*.3,.15,1.36),(s*.57,.26,2.18),.21,trim)
            joint = (s*1.09,.14,1.91)
            rod(m,(0,0,1.12),joint,.13,ivory,.094)
            for i in range(3):
                def rib(j):
                    return (s*(.34+j*.56),-.91+j*.27,.56+j*.16)
                m.face([joint,rib(i),rib(i+1)],base if i%2 else trim)
                dart(m,joint,rib(i+1),.08,ink)
            dart(m,joint,(s*1.41,.36,2.17),.14,ivory)
    elif k == 19:  # Spiked wheel with a free central eye
        for y in [-.26,.26]:
            ring(m,0,y,1.12,1.05,.24,base,n=12)
        for n in range(12):
            a = tau*n/12
            x,z = cos(a),sin(a)
            rod(m,(x,-.27,1.12+z),(x,.27,1.12+z),.12,trim,n=4)
            if z>-.8:
                dart(m,(x,0,1.12+z),(x*1.34,0,1.12+z*1.34),.16,ivory)
        top = head((0,0,1.12),.59)
        top = (0,0,2.23)
    elif k == 20:  # Crook-legged jumper
        gem((0,0,.66),(.61,.69,.51),base)
        top = head((0,.48,.77),.55)
        for s in SIDE:
            knee = (s*.9,-.74,1.3)
            rod(m,(s*.34,-.11,.53),knee,.27,trim,.13)
            rod(m,knee,(s*.94,-.52,.12),.14,ink,.095)
            dart(m,(s*.94,-.52,.12),(s*1.04,.67,.08),.15,ivory)
            rod(m,(s*.33,.45,.53),(s*.44,.94,.08),.107,base)
    elif k == 21:  # Executioner with great axe
        legs(1,.36,0,.77,.2,.16)
        gem((0,0,1.16),(.64,.48,.71),base)
        top = head((0,.05,1.8),.48)
        rod(m,(-.91,.51,2.12),(1.59,.51,.39),.091,ink)
        for s in SIDE:
            rod(m,(s*.46,0,1.44),(s*.56,.53,1.48-s*.39),.18,trim)
        for s in SIDE:
            dart(m,(-.86,.5,2.08),(-.86+s*.54,.5,2.08+s*.66),.37,ivory)
    elif k == 22:  # Round flightless owl
        for s in SIDE:
            gem((s*.34,.17,.16),(.23,.38,.15),ivory)
            dart(m,(s*.57,0,1.29),(s*.94,-.47,.27),.32,trim)
        gem((0,0,.91),(.78,.61,.89),base)
        top = head((0,.18,1.61),.65,True)
        for s in SIDE:
            ring(m,s*.29,.79,1.74,.24,.065,ivory)
    elif k == 23:  # Crab with one huge crusher, one stabber
        legs(3,.72,.41,.46,.126,.51)
        gem((0,-.1,.62),(.93,.75,.57),base)
        top = head((0,.46,.78),.4)
        for s in SIDE:
            rod(m,(s*.71,0,.52),(s*1.12,.6,.91),.16,ink)
            r = .57 if s>0 else .29
            gem((s*1.11,.83,1),(r,r,r*.8),trim)
            for t in SIDE:
                dart(m,(s*1.11,.95,1+t*r*.51),(s*.86,1.68,1+t*.15),r*.46,ivory)
    elif k == 24:  # Pot with handles and cork
        m.lathe(0,0,[(0,.46,.46),(.72,.86,.86),(1.34,.65,.65),
                     (1.58,.34,.34),(1.72,.56,.56)],base)
        for s in SIDE:
            ring(m,s*.76,.01,1.05,.42,.11,trim)
        rod(m,(0,0,1.66),(0,0,1.88),.39,ivory,.45)
        head((0,.61,.93),.43)
        top = (0,0,1.86)
    elif k == 25:  # Sword and tower shield
        legs(1,.36,0,.87,.23,.11)
        m.box(0,0,.63,1,.78,1,base)
        top = head((0,.07,1.78),.53)
        m.box(-.61,.63,.34,.98,.26,1.53,trim)
        m.box(-.61,.77,.51,.74,.07,1.21,ink)
        gem((-.61,.83,1.11),(.29,.16,.32),glow)
        rod(m,(.44,0,1.36),(.86,.5,1),.19,base)
        m.box(.95,.56,1,.69,.15,.13,trim)
        dart(m,(.94,.55,1),(1.31,1.21,2.76),.21,ivory)
    elif k == 26:  # Floating gyroscope
        ring(m,0,0,1.23,1.12,.16,base)
        ring(m,0,0,1.24,1.29,.24,trim,True)
        for s in SIDE:
            dart(m,(s*.88,0,1.21),(s*1.65,0,1.21),.25,ivory)
            dart(m,(0,0,1.21),(0,0,1.21+s*1.19),.27,glow)
        top = head((0,0,1.29),.53)
    elif k == 27:  # Walking cannon
        legs(2,.54,.81,.57,.225,.22)
        m.box(0,0,.46,1.43,1.52,.81,base)
        rod(m,(0,-.36,1.32),(0,.94,1.88),.52,trim,.45,8)
        rod(m,(0,.87,1.85),(0,1.2,2),.54,ivory,.54,8)
        rod(m,(0,1.2,2),(0,1.24,2.02),.39,ink,n=8)
        head((0,.65,.86),.41)
        top = (0,-.52,1.43)
    elif k == 28:  # Lancing fish with forked tail
        gem((0,-.07,1.07),(.5,1.33,.58),base)
        top = head((0,.73,1.11),.46)
        dart(m,(0,1.09,1.1),(0,2.23,1.12),.17,ivory)
        for s in SIDE:
            dart(m,(0,-1.04,1.1),(0,-1.81,1.17+s*.84),.33,trim)
            dart(m,(s*.35,.11,1.09),(s*1.07,-.65,.93),.24,trim)
    elif k == 29:  # Mask with detached hands
        gem((0,0,1.36),(.82,.48,.91),trim)
        for s in SIDE:
            dart(m,(s*.48,0,1.82),(s*.97,-.23,2.56),.23,ivory)
            gem((s*1.06,.26,.83),(.27,.29,.36),ink)
            for n in range(3):
                dart(m,(s*(.88+.17*n),.36,.84),(s*(.81+.23*n),.64,1.26),.1,glow)
        top = head((0,.18,1.34),.63)
        top = (0,0,2.12)
    elif k == 30:  # Sorcerer and lantern staff
        m.lathe(0,0,[(.06,.83,.72),(1.31,.39,.34),(1.59,.6,.52)],base)
        top = head((0,.11,1.83),.47)
        for s in SIDE:
            sleeve = (s*.87,.46,1.22)
            rod(m,(s*.36,0,1.49),sleeve,.21,trim,.31)
            gem(sleeve,(.18,.26,.17),ink)
        rod(m,(.83,.4,.05),(1,.49,2.46),.078,ivory)
        ring(m,1,.49,2.41,.37,.088,trim)
        gem((1,.49,2.41),(.2,.16,.24),glow,False)
    else:  # Moth with large eye spots
        gem((0,0,1.13),(.29,.76,.37),ink)
        top = head((0,.46,1.43),.33)
        for s in SIDE:
            for j in [0,1]:
                x,y,z = s*(1.15-.29*j), .01-.81*j, 1.81-.73*j
                rod(m,(s*.19,0,1.21),(x,y,z),.16,base,.63-.16*j)
                gem((x,y,z),(.68-.19*j,.41,.71-.23*j),trim if j else base)
                gem((x,y+.33,z+.34),(.28,.2,.24),ivory)
                gem((x,y+.46,z+.39),(.16,.11,.15),ink)
    crown(m,h,k,top,base,trim,glow,ivory,ink)
    # Vary the chassis as well as the habitat organs.
    sx = [.94,.88,1.05,1.12,.96,1,1.03,1.14][h]
    sy = [1,1.12,1.08,.94,1.15,.9,1.04,.98][h]
    sz = [1,1.08,.94,1.03,.88,1.12,1.04,.96][h]
    m.vertices = [(a*sx,b*sy,c*sz) for a,b,c in m.vertices]


def crown(m,h,k,top,base,trim,glow,ivory,ink):
    """Silhouette organs. Roots, tusks and sails also extend below the head."""
    x,y,z = top
    mode = (k*3+k//4+h)%4
    if h == 0:
        if mode == 0:  # Daisies
            for i in range(8):
                a = i*tau/8
                dart(m,top,(x+.73*cos(a),y+.6*sin(a),z+.27+.16*sin(a)),.23,ivory)
            m.gem(x,y,z,.31,.31,.34,trim)
        elif mode == 1:  # Wheat ears
            for s in SIDE:
                rod(m,top,(s*.35,y-.2,z+.91),.05,ink)
                for n in range(4):
                    dart(m,(s*.08*n,y-.06*n,z+.21*n),(s*(.35+.09*n),y-.11,z+.36+.19*n),.14,trim)
        elif mode == 2:  # Long folded hare ears
            for s in SIDE:
                rod(m,top,(s*.38,y-.48,z+.93),.13,base,.21)
                dart(m,(s*.38,y-.48,z+.93),(s*.51,y-.71,z+1.18),.22,ivory)
        else:  # Split swallow tail
            for s in SIDE:
                dart(m,(0,-.38,.99),(s*1.17,-1.87,1.18),.34,trim)
                rod(m,top,(s*.49,y+.05,z+.52),.053,ink)
                m.gem(s*.49,y+.05,z+.48,.12,.12,.21,glow)
    elif h == 1:
        for s in SIDE:
            if mode in [0,2]:  # Branching thorns or leaf canopy
                branch = (s*.73,y-.2,z+.55)
                rod(m,top,branch,.13,ink,.08)
                for i in range(3):
                    dart(m,branch,(s*(.54+.31*i),y-.34*i,z+1.11-.23*i),
                         .08 if not mode else .26,ivory if i==0 else trim)
            elif mode == 1:  # Broad bark shoulder shields with root fingers
                m.gem(s*.66,-.11,.62,.43,.57,1.15,ink,5)
                for i in range(3):
                    dart(m,(s*.73,-.41*i,1.49),(s*1.17,-.62*i,.21),.17,trim)
            else:
                for i in range(3):
                    dart(m,top,(s*(.45+.16*i),y-.51*i,z+.86-.27*i),.27,trim if i!=1 else base)
                rod(m,(0,0,.87),(s*.81,-1.51,.31),.18,ink,.07)
    elif h == 2:
        if mode == 0:  # Scorpion stinger
            rod(m,(0,-.39,.9),(0,-1.51,1.08),.24,base)
            rod(m,(0,-1.51,1.08),(0,-1.12,2.35),.24,trim,.19)
            dart(m,(0,-1.12,2.35),(0,-.27,2.09),.29,ink)
        elif mode == 1:
            for i in range(4):
                dart(m,(0,y-.32*i,z-.06*i),(0,y-.42*i,z+1.03-.29*i),.31,ivory if i%2 else base)
        elif mode == 2:
            for s in SIDE:
                for i in [0,1]:
                    dart(m,(s*.36,.24,1+i*.16),(s*1.19,1.27,1.49-i*.66),.19,ivory)
        else:
            for s in SIDE:
                rod(m,top,(s*.92,y-.22,z+.38),.19,trim,.36)
                dart(m,(s*.92,y-.22,z+.38),(s*1.18,y+.1,z+1.01),.37,base)
    elif h == 3:
        for s in SIDE:
            if mode == 0:  # Icicle beard
                for i in range(3):
                    dart(m,(s*(.17+i*.21),y+.24,z-.18),(s*(.16+i*.28),y+.56,max(.1,z-1.25+.18*i)),.18,ivory)
            elif mode == 1:  # Tusk
                rod(m,(s*.31,.36,.96),(s*.89,1.03,.53),.18,trim,.12)
                dart(m,(s*.89,1.03,.53),(s*1.07,1.58,1.22),.14,ivory)
            else:
                for i in range(3):
                    dart(m,(0,y-.35*i,z-.18*i),(s*(.44+i*.21),y-.61*i,z+1.11-.31*i),.2,ivory if i==0 else trim)
        if mode == 3:
            ring(m,0,0,1.14,1.47,.16,glow,True,6)
    elif h == 4:
        for s in SIDE:
            if mode == 0:
                for i in range(3):
                    rod(m,(s*.51,-.24*i,.96),(s*1.19,-.41*i,.81),.14,trim,.105)
                    dart(m,(s*1.19,-.41*i,.81),(s*.99,-.54*i,.08),.11,base)
            elif mode == 1:  # Lure
                tip = (s*.71,y+.41,z+.71)
                rod(m,top,tip,.07,ink)
                m.gem(*tip,.21,.22,.43,glow,6,False)
            elif mode == 2:
                for i in range(4):
                    dart(m,(0,-.1,.81),(s*(.61+.17*i),-.48*i,1.32+.26*i),.24,trim if i%2 else ivory)
            else:  # Toad sacs
                m.gem(s*.71,.36,.71,.43,.49,.82,trim)
                for i in range(3):
                    m.gem(s*(.56+i*.17),.49,1.36,.11,.14,.22,glow)
    elif h == 5:
        if mode == 0:
            for s in SIDE:
                rod(m,(s*.33,-.31,.88),(s*.61,-.61,2.17),.28,ink,.36)
                m.gem(s*.61,-.61,2.09,.29,.29,.28,glow,5,False)
        elif mode == 1:
            for s in SIDE:
                dart(m,top,(s*1.17,y-.56,z+.32),.27,trim)
                dart(m,(s*.91,y-.46,z+.28),(s*1.12,y-.13,z+.93),.16,ivory)
        else:
            for i in range(-2,3):
                dart(m,top,(.31*i,y-.47,z+1.1-.31*abs(i)),.26,ivory if not i else trim)
            if mode == 3:
                ring(m,0,0,1.03,1.29,.19,glow,True)
    elif h == 6:
        if mode == 0:
            ring(m,x,y,z+.51,.52,.14,trim,False,8)
            for s in SIDE:
                m.box(s*.27,y,z+.83,.19,.16,.52,ivory)
        elif mode == 1:
            for s in SIDE:
                for i in range(3):
                    m.box(s*(.71+.23*i),-.46,.94,.24,.54,1.21-i*.36,ivory if i==0 else trim)
        elif mode == 2:
            m.box(x,y,z,1.06,.29,.45,trim)
            for i in range(3):
                m.box(x+(i-1)*.4,y,z+.43,.24,.29,.41,ivory)
        else:
            for s in SIDE:
                ring(m,s*.93,0,1.33,.54,.18,trim,False,8)
                rod(m,(0,0,1.33),(s*1.54,0,1.33),.1,ink)
    else:
        if mode == 0:
            for i in range(3):
                m.lathe((i-1)*.38,y,[(z-.13,.26,.26),(z+.48,.31,.28),(z+.98-.23*abs(i-1),.04,.04)],trim if i else glow,5)
        elif mode == 1:
            for s in SIDE:
                for i in range(2):
                    m.gem(s*(.79+.19*i),-.14-.46*i,.53,.52,.56,1.17-i*.33,base if i else trim,5)
        elif mode == 2:
            m.lathe(0,y,[(z-.07,.26,.25),(z+.31,1.12,.72),(z+.59,.84,.59)],ink,6)
            m.gem(0,y,z+.53,.46,.49,.3,glow,5)
        else:
            for s in SIDE:
                dart(m,(s*.37,0,.96),(s*1.51,-1.04,1.89),.34,trim)
                dart(m,(s*.39,.23,.9),(s*1.39,1.11,.49),.29,ivory)


def book():
    listing = {}
    for h, habitat in enumerate(BIOMES):
        reset()
        rows = []
        names = [name.strip() for line in NAMES[h].splitlines() for name in line.split("|")]
        assert len(names) == 32
        for k, name in enumerate(names):
            rng.seed(h*32+k)
            identifier = habitat + "-" + MOVES[k]
            body = Mesh()
            model(body,h,k)
            body.build(identifier)
            # 8 x 4 distinct follow-ups and one biome-specific counterstep.
            # The signature is always second, so it can never be cut by a leash
            # after a long sequence of movement.
            sequence = [OPENERS[k%8], MOVES[k], CADENCE[h], FOLLOW[k//8]]
            rows.append(dict(model=identifier, name=name, sequence=sequence, effect=EFFECT[h],
                hp=54+(k*13+h*7)%44, attack=31+(k*7+h*11)%19,
                speed=round(3.1+.17*((k+h*5)%10),2), notice=12+(k+h)%3,
                windup=round(.48+.04*((k+h)%6),2), recovery=round(.8+.07*((3*k+h)%6),2),
                fanged=k in [1,2,7,9,11,17,18,20,23,28], color=PALETTES[h].split()[1]))
        listing[habitat] = rows
        path = DEST / ("fauna-"+habitat+"-1.glb")
        bpy.ops.export_scene.gltf(filepath=str(path), export_format="GLB", export_vertex_color="ACTIVE",
            export_materials="NONE", export_yup=True, export_normals=False, export_texcoords=False)
        print(habitat, path.stat().st_size, hashlib.sha256(path.read_bytes()).hexdigest())
    assert len({row["name"] for rows in listing.values() for row in rows}) == 256
    (DEST / "bestiary-1.json").write_bytes((json.dumps(listing,indent=2)+"\n").encode())


book()
