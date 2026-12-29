"""Blender 5.3. Run in background with --python game/art/vesper.py.
Branch paths, knife-cut leaves and segmented creatures in local X, forward, up.
"""
from pathlib import Path
src = Path(__file__).with_name('build_models.py')
exec(src.read_text(encoding='utf8').split('def traveler():')[0])
reset()
rng.seed(7714)
ink, violet, sky, gold, bone, jade, lamp = '15102b','63438c','76efff','ffb447','fff1d2','12d6ad','b6ffeb'
wood = ['281833','493055','352440','21182e','684064','312040']
rock = ['23203c','373155','524674','666192','474067']
moss = ['155059','13716b','225063','468f76']
def pipe(m,points,radii,c,n=6):
    # Transport the frame along the stroke to avoid pinching at turns.
    a=Vector((0,1,0))
    prev=None
    for j,p in enumerate(points):
        t=(Vector(points[min(j+1,len(points)-1)])-Vector(points[max(0,j-1)])).normalized()
        if abs(a.dot(t))>.98: a=Vector((1,0,0)) if abs(t.x)<.9 else Vector((0,0,1))
        b=t.cross(a).normalized()
        a=b.cross(t)
        ring=[Vector(p)+radii[j]*(a*cos(tau*i/n)+b*sin(tau*i/n)) for i in range(n)]
        if prev:
            for i in range(n):
                m.face([prev[i-1],prev[i],ring[i],ring[i-1]],c[i%len(c)] if isinstance(c,list) else c,False)
        else: m.face(ring[::-1],ink,False)
        prev=ring
    m.face(prev,c[0] if isinstance(c,list) else c,False)

def dart(m,p,q,w,c):
    pipe(m,[p,Vector(p).lerp(Vector(q),.28),q],[w*.65,w,.002],c,5)

def leaf(m,p,v,w,c):
    p=Vector(p)
    v=Vector(v)
    a=Vector((-v.y,v.x,.06)).normalized()*w
    mid=p+v*.48
    for s in [-1,1]:
        m.face([p,mid+a*s,p+v,mid+Vector((0,0,w*.52))][::s],c,False if s==1 else True)

def spread(m,x,y,z,r,c,count):
    for _ in range(count):
        t=rand(0,tau)
        l=rand(.25,1)*r
        leaf(m,(x+rand(-.14,.14)*r,y+rand(-.14,.14)*r,z),(cos(t)*l,sin(t)*l,rand(-.28,.68)*r),rand(.052,.21)*r,pick(c))

def ring(m,x,y,z,r,w,c,n=32,start=0,span=tau):
    pts=[(x+cos(start+i*span/n)*r,y,z+sin(start+i*span/n)*r) for i in range(n+1)]
    pipe(m,pts,[w]*(n+1),c,5)

def bark(m,x,y,z,h,w,d):
    pts=[(x,y,z),(x+d*.45,y+.16,h*.19),(x+d*.18,y-.06,h*.4),(x+d*1.1,y,h*.66),(x+d*.8,y,h*.78),(x+d*1.6,y,h)]
    pipe(m,pts,[w*1.48,w,.76*w,.5*w,w*.24,.015],wood,11)
    for k in range(9):
        t=k*tau/9
        q=Vector((cos(t),sin(t),0))
        foot=Vector((x,y,.03))
        l=rand(1.8,3.4)*w
        pipe(m,[foot+Vector((.25*d,0,1.8*w)),foot+q*w+Vector((0,0,.62*w)),foot+q*l*.7+Vector((.26,0,.19)),foot+q*l,foot+q*l*1.24+Vector((0,-.6,0))],[w*.4,.42*w,.23*w,.11*w,.005],wood,6)
    for k in range(10):
        s=pick([-1,1])
        j=1+k%4
        p=Vector(pts[j])
        a=rand(1.1,2.35)*w*s
        u=rand(.3,1.1)*w
        v=rand(-1,1)
        branch=[p,p+Vector((a*.55,v,u)),p+Vector((a,v,.84*u)),p+Vector((a*1.43,v,u*1.85)),p+Vector((a*1.52,v,u*3.7)),p+Vector((a*1.9,v,u*4.35))]
        pipe(m,branch,[w*.34,w*.25,w*.19,w*.12,w*.06,.01],wood,7)
        for i in (2,3,4):
            b=branch[i]
            pipe(m,[b,b+Vector((-.32*s,v*.32,.56)),b+Vector((-.18*s,v*.4,.98)),b+Vector((-.5*s,v*.68,1.28))],[.115,.08,.038,.006],wood,5)
        if k%2:
            for i in range(6):
                b=branch[2].lerp(branch[3],rand(0,1))
                L=rand(.4,2.65)
                pipe(m,[b,b+Vector((.06,.1,-L*.7)),b+Vector((-.14,0,-L))],[.095,.05,.004],pick(moss),3)
        if k%4!=0:
            for b in branch[-2:]:
                spread(m,*b,rand(.87,1.46)*w,['122539','154054','19334c','157069','2d6264','101b35'],36)
    for i in range(16):
        t=rand(0,tau)
        pipe(m,[(x+w*cos(t)*1.26,y+w*sin(t)*1.26,.3),(x+.45*d+w*cos(t),y+.16+w*sin(t),h*.19),(x+.18*d+w*cos(t)*.77,y-.06+w*sin(t)*.77,h*.4)],[.01,.08,.005],pick(['160e28','86506b','2a1638']),4)
    # Knotted hollow with lichen
    ring(m,x+.31*d,y+w+.07,1.93*w,w*.37,.11,wood,14)
    m.gem(x+.31*d,y+w+.075,1.6*w,.32*w,.06,.64*w,ink)
    spread(m,x+.31*d,y+w+.15,1.51*w,.55,moss,22)

for i in range(3):
    m=Mesh()
    bark(m,0,0,-.1,[9,14,22][i],[.85,1.12,1.54][i],[-1,1.3,-2][i])
    m.build('Yew%d'%i)
    m=Mesh()
    for j in range(4):
        x,y,r=rand(-.56,.56),rand(-.5,.5),rand(.4,.96)
        h=r*rand(.44,1.63)
        m.lathe(x,y,[(-.08,r,r*.77),(h*.55,r*.9,r*.68,.08,.06),(h,r*.64,r*.48,.19,-.11)],pick(rock),6,rand(0,1),.33)
        m.lathe(x+.19,y-.11,[(h-.04,r*.66,r*.49),(h+.05,r*.6,r*.49)],pick(moss if i!=2 else rock),7,0,.27)
    m.build('Crag%d'%i)
    m=Mesh()
    cs=[['104859','1b7062','48bb8a','258778','0d3851'],['322452','824076','ba5482','3b315a','513675'],['0e233a','11304a','177376','148989','2d465d']][i]
    spread(m,0,0,.1,1,cs,36)
    for j in range(5):
        t=rand(0,tau)
        v=Vector((cos(t),sin(t),rand(.4,1.6)))
        q=Vector((-sin(t),cos(t),.2))
        start=Vector((0,0,0))
        for k in range(7):
            p=start+v*k*.124+Vector((0,0,sin(k*.36)*.32))
            for sign in [-1,1]:
                leaf(m,p,v*.25+q*(sign*(.28-k*.022)),.074,pick(cs))
    m.build('Fern%d'%i)

m=Mesh()
for i in range(9):
    x,y,h=rand(-.55,.55),rand(-.5,.5),rand(.2,.82)
    r=.32*h
    pipe(m,[(x,y,0),(x+.07,y,h*.65),(x,y,h)],[.052,.041,.07],'4f7797',5)
    m.lathe(x,y,[(h-.08,r,r),(h,r*1.22,r*1.22),(h+r*.62,.52*r,.52*r)],jade,8,0,.15,False)
    m.gem(x,y,h+.07,.07,.07,.06,lamp,5,False)
m.build('Caps')
m=Mesh()
for i in range(18):
    x,y=rand(-.4,.4),rand(-.4,.4)
    leaf(m,(x,y,0),(rand(-.2,.2),rand(-.15,.15),rand(.18,.63)),.063,pick(moss))
m.build('Reed')
m=Mesh()
for i in range(9):
    x,y=rand(-.6,.6),rand(-.4,.4)
    m.gem(x,y,0,.22,.19,.044,pick(moss),6)
for i in range(9):
    leaf(m,(0,0,.04),(.29*cos(i*2.4),.29*sin(i*2.4),rand(.14,.35)),.112,pick(['ff678e','ffa38d','ffe4ae']))
m.build('Lily')
m=Mesh()
for i in range(15):
    x,y=rand(-1,1),rand(-.6,.6)
    r=rand(.03,.147)
    m.gem(x,y,.014,r,r*.6,r*.39,pick(rock+['b45777','ff8d67']),5,False)
m.build('Scree')

# The clock split between two living yews. Twelve suspended gilded teeth.
m=Mesh()
for i in range(4):
    r=2.08-i*.26
    z=i*.22
    m.lathe(0,0,[(z,r,r*.63),(z+.17,r,r*.63),(z+.22,r-.12,r*.63-.09)],rock[1+i%3],10,.18,.06)
    for j in range(8):
        t=j*tau/8
        m.gem(cos(t)*r,sin(t)*r*.63,z+.03,.095,.095,.13,gold,4,False)
for s in [-1,1]:
    for k in range(3):
        x=s*(.8+k*.44)
        h=1.66+k*.8
        pipe(m,[(x,0,.27),(x+s*.47,0,1.44),(x+s*.48,0,h),(x+s*.09,0,h+1.32)],[.42,.31,.21,.006],wood,9)
        dart(m,(x+s*.4,0,1.2),(x+s*1.1,.17,h),.22,wood)
        spread(m,x,.37,.76,.61,moss,18)
    for j in range(3):
        x=s*(1.1+.38*j)
        z=[.97,1.2,1.58][j]
        pipe(m,[(x,.35,2.61),(x,.35,z)],[.019,.019],gold,4)
        dart(m,(x,.35,z+.13),(x,.35,z-.48),.094,'ff607b')
for r,w,c in [(1.81,.125,rock),(1.66,.044,gold),(1.42,.05,ink),(1.36,.027,'ffd891')]:
    ring(m,0,0,2.87,r,w,c,48)
for i in range(12):
    a=i*tau/12
    v=Vector((cos(a),0,sin(a)))
    p=Vector((0,.11,2.87))
    dart(m,p+v*1.53,p+v*(2.28 if i%3==0 else 1.95),.128,gold)
    dart(m,p+v*1.48,p+v*1.17,.068,lamp)
for s in [1,-1]:
    for d in [1,-1]:
        pipe(m,[(d*.61,0,2.87+s*.89),(0,0,2.87)],[.07,.04],gold)
    pipe(m,[(-.68,0,2.87+s*.87),(.68,0,2.87+s*.87)],[.08,.08],gold)
    dart(m,(0,0,2.87+s*.54),(0,0,2.87),.32,lamp)
m.build('Meridian')
m=Mesh()
pipe(m,[(0,0,0),(.07,0,1.8),(-.1,0,2.7),(.18,0,3.25)],[.13,.11,.084,.009],wood)
pipe(m,[(-.14,0,2.13),(.54,0,2.65),(.87,0,2.54)],[.1,.074,.02],wood)
m.lathe(.59,0,[(1.2,.01,.01),(1.52,.32,.32),(2.1,.24,.24),(2.34,.02,.02)],'ffb139',6,0,0,False)
m.gem(.59,.22,1.55,.17,.11,.4,'fff9ae',6,False)
for z in [1.39,2.04]:
    m.lathe(.59,0,[(z,.32,.32),(z+.099,.3,.3)],ink,7)
pipe(m,[(.59,0,2.22),(.59,0,2.61)],[.035,.035],gold)
m.build('Beacon')

# Adaptation of the supplied "Zagreus 2.0" turnaround. All coordinates in metres.
# Each limb is exported relative to its anatomical pivot (X, forward, height).
skin, pale, bone, dark = 'd2c2b4', 'fff1d7', 'fff5ce', '171321'
scarlet, wine, ash, brass = 'ff2326','9a142f','353345','f4bb4e'
def shape(m, rows, color):
    m.lathe(0,0,rows,color,12,0,0,False)

def detail(m, points, color, width=.006):
    pipe(m,points,[width]*len(points),color,5)

def skull(m,x,y,z,k):
    def p(a,b,c): return (x+a*k,y+b*k,z+c*k)
    m.gem(*p(0,0,-.035),k*.067,k*.076,k*.105,bone,9,False)
    pipe(m,[p(0,.025,.024),p(0,.089,-.02),p(0,.132,-.09)],[k*.054,k*.04,k*.021],[bone,bone,'dfcdad'],8)
    for s in (-1,1):
        m.gem(*p(.039*s,.077,-.018),.022*k,.022*k,.038*k,dark,7,False)
        m.gem(*p(.039*s,.097,-.01),.008*k,.007*k,.012*k,brass,6,False)
        dart(m,p(.036*s,-.01,.036),p(.068*s,-.04,.077),.022*k,bone)
        detail(m,[p(.013*s,.144,-.09),p(.011*s,.139,-.075)],dark,.005*k)

m=Mesh()
# Abdominal taper, clavicles, neck and asymmetric wrap
shape(m,[(-.074,.17,.108),(.113,.157,.113),(.238,.186,.124),(.395,.245,.144),(.477,.236,.109),(.533,.083,.089),(.619,.075,.084)],skin)
for s in (-1,1):
    m.gem(.097*s,.071,.295,.119,.083,.18,skin,9,False)
    detail(m,[(.012*s,.13,.438),(.1*s,.125,.463),(.197*s,.082,.472)],'925866',.005)
    detail(m,[(.022*s,.149,.334),(.094*s,.149,.323),(.162*s,.121,.345)],'925866',.004)
    detail(m,[(.03*s,.129,.472),(.071*s,.083,.509),(.081*s,.059,.557)],'af7a74',.005)
shape(m,[(-.158,.211,.158),(.064,.168,.137),(.154,.163,.135)],dark)
shape(m,[(-.159,.216,.164),(-.126,.213,.16)],bone)
for j in range(24):
    a=j*tau/24
    m.face([(.22*cos(a+b),.167*sin(a+b),z) for b,z in [(0,-.155),(.155,-.155),(.155,-.132),(0,-.132)]],dark,False)
for side in [-1,1]:
    # Wrap folds follow the arc of the chest to the raised shoulder.
    stripes=[(-.183,.081,.18,.056),(-.052,.164,.256,.171),(.077,.182,.382,.27),(.165,.157,.487,.42),(.232,.095,.54,.477)]
    for i,(x,y,z,l) in enumerate(stripes[:-1]):
        a,b,c,d=stripes[i+1]
        m.face([(x,y*side,z),(a,b*side,c),(a,b*side,.027),(x,y*side,.012)],dark,False)
        pipe(m,[(x,y*side,z),(a,b*side,c)],[.021,.022],bone)
        for f in (.16,.46,.76):
            xx=x+f*(a-x)
            zz=z+f*(c-z)
            yy=(y+f*(b-y)+.021)*side
            detail(m,[(xx-.012,yy,zz+.011),(xx+.01,yy,zz-.011)],'866762',.0028)
    for i in range(4):
        y=.186-.032*i
        x=.082+i*.052
        m.face([(x,y*side,.24+i*.06),(x+.076,(y-.01)*side,.304+i*.06),
                (x+.126,(y+.021)*side,.12+.018*i),(x+.031,(y+.035)*side,.082+i*.02)],scarlet if i!=2 else 'ce182a',False)
pipe(m,[(.198,0,.48),(.284,0,.475),(.349,.014,.28),(.32,.03,.15)],[.114,.12,.109,.045],scarlet)
for j in [-1,0,1]:
    skull(m,.237+j*.066,.105-abs(j)*.035,.546-abs(j)*.039,.96 if not j else .82)
for i in range(5):
    skull(m,(i-2)*.066,.125-.013*abs(i-2),.036,.47)
shape(m,[(.061,.205,.151),(.112,.19,.155)],wine)
m.gem(.165,.1,-.025,.113,.071,.156,scarlet,8,False)
m.build('ZTorso')

m=Mesh()
# Chin, cheekbones, brow, mouth and two different irises.
shape(m,[(-.012,.045,.059,0,.04),(.044,.089,.094,0,.018),(.119,.106,.112),(.188,.101,.098),(.223,.047,.048)],skin)
for s in [-1,1]:
    m.gem(s*.104,0,.057,.021,.024,.064,skin,8,False)
    pipe(m,[(.011*s,.12,.112),(.052*s,.111,.12),(.088*s,.083,.127)],[.004,.009,.002],dark)
    m.gem(.047*s,.11,.085,.035,.012,.023,dark,7,False)
    m.gem(.047*s,.12,.087,.029,.008,.016,pale,7,False)
    m.gem(.043*s,.127,.086,.013,.006,.019,'e72829' if s<0 else '22cb81',7,False)
    detail(m,[(.021*s,.116,.045),(.055*s,.094,.058),(.08*s,.072,.074)],'9f7268',.0027)
dart(m,(0,.115,.096),(0,.14,.057),.013,pale)
detail(m,[(-.021,.119,.032),(.002,.121,.03),(.018,.119,.035)],'744353',.003)
shape(m,[(.123,.124,.121,0,-.009),(.218,.13,.13,0,-.021),(.256,.056,.088,0,-.03)],ash)
for i in range(14):
    a=tau*i/14
    x,y=cos(a),sin(a)
    z=.198+rand(-.021,.014)
    tip=(.183*x-.042,.22*y-.11,.314-rand(0,.07)) if y<.3 else (.175*x-.065,.132*y,.126+rand(-.024,.075))
    pipe(m,[(x*.048,y*.061,z),(.104*x,.083*y,z+.01),tip],[.059,.066,.001],[ash,'454356',dark,ash])
for s in [-1,1]:
    dart(m,(.099*s,.039,.166),(.122*s,.032,.028),.036,ash)
    for j in range(8):
        a=-1.47+j*.356
        x,y=.155*s*cos(a),.145*sin(a)
        z=.097+j*.013
        col=['ac1123','e31928','fe1e13','f73116','ff611c','ff9220','ffbf26','ffd243'][j]
        dart(m,(x,y,z),(x*1.22-s*.035*sin(a),y+.043*cos(a),z+.071),.028,col)
        dart(m,(x,y,z),(x*1.26+s*.039*sin(a),y-.048*cos(a),z+.029),.025,col)
m.build('ZHead')

for side in [-1,1]:
    m=Mesh()
    shape(m,[(-.33,.052,.056),(-.234,.076,.082,0,-.016),(-.119,.086,.083),(-.024,.094,.093),(.048,.06,.062)],skin)
    if side==-1: shape(m,[(-.229,.08,.084,0,-.015),(-.21,.081,.085,0,-.015)],brass)
    m.build('ZUpper%d'%int(side>0))
    m=Mesh()
    shape(m,[(-.284,.043,.042),(-.157,.063,.063),(-.076,.074,.071),(0,.056,.055),(.035,.043,.043)],skin)
    if side>0:
        for i in range(3):
            a=-.247+i*.071
            pipe(m,[((.058+i*.006)*cos(t),(.058+i*.006)*sin(t),a+.032*cos(t)) for t in [j*tau/12 for j in range(13)]],[.017]*13,scarlet)
    else:
        for z in [-.253,-.19]:
            shape(m,[(z,.061,.062),(z+.012,.061,.062)],brass)
    m.gem(0,.009,-.373,.058,.062,.124,skin,9,False)
    for i in range(4):
        m.gem(side*.034,.04-.024*i,-.365,.023,.016,.059,skin,6,False)
    m.build('ZFore%d'%int(side>0))

m=Mesh()
shape(m,[(-.476,.071,.069),(-.334,.09,.098),(-.189,.105,.122),(-.07,.111,.127),(.037,.09,.093)],wine)
detail(m,[(-.08,.062,-.128),(-.064,.069,-.255),(-.033,.066,-.397)],'e23132',.009)
m.build('ZThigh')
m=Mesh()
shape(m,[(-.448,.051,.054),(-.301,.058,.061),(-.131,.094,.099,0,-.017),(-.033,.077,.085),(.05,.07,.074)],'485266')
shape(m,[(-.247,.079,.089),(-.217,.086,.091)],'79829a')
skull(m,0,.059,-.034,1.05)
shape(m,[(-.459,.048,.048),(-.383,.053,.06)],'ff8420')
pipe(m,[(0,-.04,-.461),(0,.027,-.446),(0,.132,-.473),(0,.195,-.48)],[.039,.065,.047,.012],['ff6d0e','ffac1c','fff456','ffc331'],9)
for i in range(5): m.gem(-.046+.022*i,.156,-.502,.013,.036,.042,'ffda36',6,False)
m.build('ZShin')
m=Mesh()
for s in [-1,1]:
    pipe(m,[(0,0,0),(.087*s,-.111,-.041),(.157*s,-.231,-.225),(.1*s,-.276,-.396),(.236*s,-.338,-.457)],[.068,.097,.078,.047,.002],[wine,scarlet,'e91623',scarlet],6)
m.build('ZSash')
for kind in ['Sabre','Cleaver']:
    m=Mesh()
    pipe(m,[(0,0,-.32),(0,0,1.55)],[.06,.045],gold)
    if kind=='Sabre':
        pipe(m,[(0,0,.18),(0,0,1.3),(.12,0,2.14),(.35,0,2.57)],[.11,.154,.12,.002],[sky,'fafcfa','3786b6',lamp],4)
        for s in [-1,1]: dart(m,(0,0,.17),(s*.46,0,.43),.103,gold)
    else:
        for s in [-1,1]:
            pipe(m,[(0,0,1.34),(.45*s,0,1.35),(.64*s,0,1.66),(.71*s,0,2.12)],[.15,.34,.26,.003],['ff615b','ffb153','ffebba','bd436b'],5)
    m.build(kind)

# Moth, armoured tusker, wraith, antlered guardian.
for k in range(4):
    m=Mesh()
    body=['4148ac','98234e','212143','133146'][k]
    shell=['66f1e0','ff6039','ae68eb','387986'][k]
    face=['fffccf','ffce84','f2ccff','ffecca'][k]
    eye=['ff3a7b','faff52','ff3899','ff3976'][k]
    m.gem(0,0,.43,.55,.56,.92,body,9)
    if k==0:
        m.gem(0,-.14,.19,.32,.32,.78,'85ffcb',7,False)
        m.gem(0,.22,.87,.49,.43,.63,face,8)
        for s in [-1,1]:
            pipe(m,[(.2*s,.21,1.3),(.52*s,.1,1.69),(.86*s,0,1.88)],[.062,.048,.012],gold)
            for j in range(3):
                dart(m,(.29*s,0,.84),(.82*s,-.7,.17-j*.31),.138,shell)
            m.gem(.23*s,.55,.98,.153,.092,.27,ink)
            m.gem(.23*s,.618,1,.086,.06,.17,eye,6,False)
        wing=Mesh()
        for j in range(4):
            a=(1.75-j*.21,-.59,1.1-.61*j)
            points=[(0,0,0),(a[0]*.6,-.23,a[2]*.69+.21),a,(a[0]*.62,-.37,a[2]*.64-.23)]
            wing.face(points,ink,False)
            center=sum(map(Vector,points),Vector())/4
            wing.face([center.lerp(Vector(q),.86)+Vector((0,.024,.01)) for q in points],['29ebb7','328ed0','a487ff','375895'][j],False)
            for offset in [-.06,.06]:
                v=Vector((0,offset,.016))
                detail(wing,[Vector(points[0])+v,center+v,Vector(a)+v],ink,.026)
                for f in [.32,.54,.77]:
                    b=Vector(a).lerp(Vector(points[1]),f)+v
                    detail(wing,[b,b.lerp(center+v,.39)],bone,.019)
            wing.gem(center.x+.19,center.y+.09,center.z-.124,.119,.07,.248,face,6,False)
        wing.build('Wing')
    if k==1:
        m.gem(0,-.29,.33,.84,1.09,1.05,ink,9)
        for j in range(4):
            m.gem(0,.23-.35*j,.64,.91-.08*j,.54,1.1-.12*j,shell if j%2==0 else body,9)
            dart(m,(0,-.3*j,1.1),(0,-.3*j-.65,1.96-.13*j),.198,gold)
        for s in [-1,1]:
            pipe(m,[(.31*s,.35,.59),(.59*s,.96,.43),(.66*s,1.47,.63),(.49*s,1.67,1.19)],[.22,.24,.15,.006],face,7)
            m.gem(.31*s,.54,.88,.125,.115,.178,eye,6,False)
    if k in [2,3]:
        m.lathe(0,0,[(.48,.52,.48),(.83,.31,.22),(1.31,.74,.38),(1.52,.45,.31)],body,9,0,.11)
        m.gem(0,.017,1.27,.53,.42,.62,shell,8)
        for s in [-1,1]:
            for j in range(4):
                dart(m,(.36*s,0,1.25-j*.19),(s*(1.36-j*.14),-.35,1.91-j*.33),.204,shell if j%2==0 else body)
                dart(m,(.29*s,0,.75),(.42*s,-.34-j*.21,-.13+rand(-.24,.19)),.17,body if j%2 else shell)
            if k==3:
                p=[(.25*s,.01,1.61),(.74*s,0,2.02),(1.26*s,-.24,2.31),(1.29*s,-.32,2.76),(1.18*s,-.28,3.1)]
                pipe(m,p,[.17,.168,.118,.061,.006],[gold,face,'bc6370'],8)
                for j in range(1,4):
                    q=Vector(p[j])
                    pipe(m,[q,q+Vector((.4*s,.01,.11)),q+Vector((.53*s,.06,.52))],[.09,.072,.004],gold)
                dart(m,(.71*s,0,1.96),(.58*s,0,2.68),.081,face)
                for j in range(3):
                    x=(.92+.19*j)*s
                    pipe(m,[(x,-.15,2.12),(x,-.15,1.55-.22*j)],[.018,.018],gold,4)
                    m.gem(x,-.15,1.52-.22*j,.071,.071,.125,eye,5,False)
            else:
                dart(m,(.32*s,0,1.48),(.59*s,-.45,2.53),.151,face)
            m.gem(.54*s,0,1.12,.42,.46,.41,gold if k==3 else shell)
        m.lathe(0,.52,[(1.1,.12,.13),(1.56,.396,.25),(1.92,.32,.16)],face,8,0,0,False)
        for s in [-1,1]:
            pipe(m,[(.045*s,.779,1.44),(.2*s,.765,1.52),(.35*s,.687,1.64)],[.052,.112,.018],ink,6)
            m.gem(.176*s,.861,1.476,.068,.05,.083,eye,5,False)
        dart(m,(0,.64,1.85),(0,.87,1.56),.074,gold)
        m.gem(0,.54,.78,.173,.13,.33,eye,5,False)
        arm=Mesh()
        pipe(arm,[(0,0,0),(0,-.28,-.48),(.07,.17,-.9),(.04,.59,-.94)],[.185,.12,.24,.15],[body,shell,body],7)
        for i in range(3):
            dart(arm,(.12*i-.1,.46,-.94),(.19*i-.12,1,-1.25),.102,face)
        arm.build('Arm%d'%k)
    if k in [2,3]:
        for s in [-1,1]:
            for j in range(3):
                pipe(m,[(s*.57,.35,1.42-j*.131),(s*.38,.49,1.22-j*.121),(0,.58,1.09-j*.129)],[.028,.031,.015],gold if k==3 else jade,4)
            for j in range(4):
                dart(m,(s*.51,0,1.26),((.94+j*.14)*s,-.37-j*.08,1.93-j*.39),.132,shell if j%2 else gold)
        dart(m,(0,.3,1.65),(0,.26,2.51),.11,gold if k==3 else jade)
        ring(m,0,-.36,1.7,.72,.037,shell if k==2 else gold,22)
    if k==1:
        for s in [-1,1]:
            for j in range(4):
                x=s*(.8-.067*j)
                dart(m,(x,.32-.33*j,1.02),(x*1.46,-.08-.33*j,1.37),.13,'911548')
                m.gem(x,.25-.35*j,1.08,.115,.105,.13,gold,5,False)
        m.gem(0,.68,.48,.47,.47,.61,'351531')
        m.gem(0,1,.51,.37,.32,.32,'641337')
        for s in [-1,1]:
            m.gem(s*.13,1.26,.58,.08,.064,.114,ink)
            dart(m,(s*.19,.94,.78),(s*.24,.93,1.28),.11,'fff139')
            pipe(m,[(s*.29,.89,1.0),(s*.57,.62,1.22),(s*.85,.36,1.25)],[.083,.11,.004],body)
    if k==1:
        for j in range(4):
            for s in [-1,1]:
                pts=[(s*x,.34-.35*j,z-.105*j) for x,z in [(.04,1.73),(.62,1.55),(.86,1.18),(.95,1.03)]]
                detail(m,pts,ink,.052)
                detail(m,[(x,y-.05,z+.036) for x,y,z in pts],'ffaf48',.025)
                for i in range(4):
                    dart(m,(s*(.34+.1*i),.28-.35*j,1.57-.105*j-i*.073),
                         (s*(.5+.1*i),.01-.35*j,1.61-.105*j-i*.103),.028,wine)
    if k in [2,3]:
        for s in [-1,1]:
            # Long ink-edged pinions, gold filaments, notched quills.
            for j in range(6):
                x=.53+.067*j
                a=(x*s,-.24,1.38-.092*j)
                b=((x+.59)*s,-.49,1.05-.157*j)
                c=((x+.83-.08*j)*s,-.94,.69-.192*j)
                pipe(m,[a,b,c],[.114,.169,.002],[ink,body,shell,body,ink],5)
                detail(m,[(u,v+.08,z+.014) for u,v,z in [a,b,c]],gold if j%2==0 else '81becc',.019)
            detail(m,[(.06*s,.687,1.1),(.26*s,.804,1.37),(.4*s,.675,1.71)],ink,.027)
            for j in range(4):
                detail(m,[(.14*s,.819,1.4-j*.05),(.29*s,.771,1.46-j*.05)],'a9836e',.011)
    m.build('Spirit%d'%k)
    if k in [1,3]:
        leg=Mesh()
        pipe(leg,[(0,0,0),(.083,.21,-.34),(0,-.085,-.61),(0,.013,-.82)],[.21,.18,.09,.139],[body,ink,shell],6)
        leg.gem(0,.14,-.82,.18,.26,.157,ink)
        leg.build('Leg%d'%k)
# Broken sundial paving with gold inlays. Group the rubble into arcs.
for i in range(3):
    m=Mesh()
    r=rand(.36,.66)
    m.lathe(0,0,[(.0,r,r*.74),(.046,r,r*.74),(.09,r*.87,r*.68)],['453f64','5c5074','473e60'][i],7,.24,.24,False)
    for j in range(4):
        a=rand(0,tau)
        leaf(m,(0,0,.095),(.32*r*cos(a),.36*r*sin(a),.002),.027,pick(['946780','77668b','413358']))
    m.build('Shard%d'%i)
m=Mesh()
for j in range(3):
    for i in range(7):
        a=-.48+i*.16
        r=3.5+j*.3
        w=.09 if j==1 else .025
        if j==1 and i%3==2: continue
        c='b98961' if j!=1 else '73506a'
        m.face([((r+d)*cos(a+u),(r+d)*sin(a+u),.059) for d,u in [(-w,0),(-w,.149),(w,.149),(w,0)]],c,False)
m.build('Hourline')
m=Mesh()
pipe(m,[(0,0,0),(-.2,0,2.75),(-.54,0,4.5)],[.1,.086,.017],wood)
pipe(m,[(-.61,0,3.82),(1.14,0,3.96)],[.052,.052],gold)
for j in range(7):
    x=j*.161-.19
    h=rand(.7,1.51)
    for sign in [1]:
        c=pick(['9c174d','aa2047','862149','c92e52','741e48'])
        last=None
        for k in range(6):
            z=3.85+.1*x-(3.9-h)*k/5
            y=sin(z*2+x)*.16
            cur=[(x+k*k*.022,y,z),(x+.167+k*k*.022,y+.016,z)]
            if last:
                m.face(last+cur[::-1],gold if k==1 else c,False)
            last=cur
        dart(m,(x+.6,y,h),(x+.85,y,h-.46),.061,c)
ring(m,.48,.24,2.81,.323,.048,gold,15)
for s in [1,-1]:
    dart(m,(.48,.24,2.82+s*.23),(.48,.24,2.82),.13,'ffe29c')
m.build('Pennon')
m=Mesh()
for j in range(14):
    t=rand(0,tau)
    h=rand(.1,.39)
    x,y=.51*cos(t),.51*sin(t)
    pipe(m,[(0,0,0),(x,y,h)],[.019,.009],moss,3)
    for i in range(4):
        leaf(m,(x,y,h),(.13*cos(i*1.57),.13*sin(i*1.57),.093),.053,pick(['f36083','ff7c71','d64176']))
    m.gem(x,y,h,.047,.049,.069,gold,5,False)
m.build('Briar')
export('vesper')
