"""Build the static, vertex-painted Broken Hours architecture kit."""
from pathlib import Path
source = Path(__file__).with_name('build_models.py')
exec(source.read_text(encoding="utf8").split("def traveler():")[0])
OUT = Path(__file__).resolve().parents[2] / 'backend' / 'content'
reset()
wood, dark, gold, iron, cream = '966147','422f36','ffbf52','53617a','ffe3ab'


def spire(m,x,y,z,r,h,c):
    m.lathe(x,y,[(z,r,r),(z+h,.06,.06)],c,8)


def tower(m,x,y,z,h,r,c):
    m.lathe(x,y,[(z,r,r),(z+h,r,r)],c,8)


def tent(m,w,h,c):
    for side in [-1,1]:
        m.face([(0,-2,h),(0,2,h),(side*w,2,0),(side*w,-2,0)][::side],c)
        for end in [-2,2]:
            m.face([(0,end,h),(0,end,0),(w*side,end,0)][::(side if end>0 else -side)],cream)
    m.box(0,0,h-.12,.2,4.8,.25,wood)


for name,wall,roof,h in [
        ('farm','ead09a','bd5338',3),('fishery','6ebcb3','305778',3.4),
        ('mine','82726b','473e49',2.6),('fort','9da1b2','384466',4.5),
        ('market','ffd58a','ae3157',4),('abbey','e5d9bb','3b8d80',5),
        ('refuge',wood,'c69664',2.7),('outlaws',wood,'83353a',3.3),
        ('ghost','7e736e','544758',2.2),('college','a39cc1','494694',4.4)]:
    m=Mesh()
    if name in ('refuge','outlaws'):
        tent(m,3,h,roof)
        for i in range(-3,4):
            if abs(i)>1:
                tower(m,i*.94,2.2,0,1.4,.18,wood)
                if name=='outlaws': spire(m,i*.94,2.2,1.4,.2,.7,cream)
    else:
        base=1 if name=='fishery' else 0
        m.box(0,0,base,5.8,4.6,h-base,wall)
        for i in (-1,1):
            for j in (-1,1):
                m.box(i*2.8,j*2.25,-.3,.28,.32,h+.5,wood)
            m.box(i*1.86,2.34,h*.5,.96,.16,1.08,dark)
            for a in [-1,1]:
                m.box(i*1.86+a*.2,2.44,h*.5+.1,.31,.08,.84,gold if name!='ghost' else iron)
        m.box(0,0,h,6.4,5.3,.3,dark)
        if name in ('fort','ghost'):
            for i in range(-2,3):
                for j in (-1,1):
                    if name=='fort' or i%2:
                        m.box(i*1.3,j*2.2,h+.25,.8,.8,1.0,wall)
            if name=='fort':
                tower(m,0,0,h,3,.1,wood)
                m.box(.78,0,h+2,1.5,.14,1,'d34942')
        elif name=='college':
            m.lathe(0,0,[(h,2.6,2.6),(h+1,2.6,2.6),(h+2.2,1.9,1.9),(h+2.8,.7,.7)],roof,12)
            spire(m,0,0,h+2.8,.48,1.8,gold)
        else:
            for i in range(5):
                m.box(0,0,h+.28+i*.36,6.6-i*.36,5.6-i, .42,roof)
            if name=='farm': m.box(1.8,0,h+.3,.85,.85,2.7,'856353')
            if name=='abbey':
                tower(m,0,0,h+1,2,1.4,wall)
                spire(m,0,0,h+3,1.8,4,roof)
            if name=='mine':
                for i in [-1,1]:
                    m.box(i*1.28,2.45,0,.5,.5,3,wood)
                m.box(0,2.45,2.66,3.6,.6,.46,wood)
            if name=='market':
                for i in range(-4,5):
                    m.box(i*.68,2.65,2.58,.68,2,.36,cream if i%2 else roof)
            if name=='fishery':
                for i in range(4): m.box(0,2.3+i*.23,0,2,.58,1-i*.24,wood)
    m.box(0,2.4,0,1.55,.2,2.42,dark)
    m.build(name)


m=Mesh()
m.box(0,0,.54,2.4,3.4,.78,wood)
for x in [-1.2,1.2]:
    for y in [-1,1]: tower(m,x,y,0,1.1,.34,dark)
for i in range(5): m.box(0,0,1.3+i*.32,2.6-i*.38,3.5,.36,'b73945' if i%2 else cream)
m.build('wagon')
m=Mesh()
tent(m,1.95,2.4,'528777')
m.build('canvas')
m=Mesh()
for i in [-1,1]:
    m.box(i*1.9,0,-.2,1.1,1.4,4.4,'767584')
    m.box(i*1.9,0,3.6,1.35,1.7,.4,gold)
m.box(0,0,4.1,5.65,1.75,.76,iron)
spire(m,0,0,4.86,.86,1.25,'71f6df')
m.build('lintel')
m=Mesh()
tower(m,0,0,.65,.3,.88,gold)
m.lathe(0,0,[(.95,.81,.81),(1.45,.54,.54),(2,.43,.43),(2.16,.1,.1)],'da8134')
tower(m,0,0,.3,.35,.19,dark)
for i in (-1,1): m.box(i,0,0,.24,.4,2.65,wood)
m.box(0,0,2.42,2.8,.42,.32,wood)
m.build('bell')
m=Mesh()
for i in range(3): tower(m,0,0,i*.32,.32,1.53-i*.25,iron)
m.gem(0,0,1.9,.73,.73,1.25,'6ae4e7')
m.build('dial')
export('hours-1')
