"""Blender background pass. Face order follows portraits.md, then portraits-road."""
# skin, hair, mantle, tunic, build, distinctive silhouette
LOOKS = [
    ("f8b18a","b54422","dc2845","304164",.97,"wrap braid"),
    ("ffca98","984023","fff3cc","428599",.91,"coif braid"),
    ("d99373","fff7de","61758d","74402f",1.13,"beard swept"),
    ("995035","291c2b","56409b","d0923e",.93,"hood braid"),
    ("87452e","221726","ffae35","365274",.94,"twists"),
    ("e6a379","bbb6b3","509460","703542",.98,"bun"),
    ("dc855d","ce5021","b66b34","304359",1.24,"beard curls"),
    ("e7a577","30202c","bf3447","537065",.94,"tail"),
    ("8b4a36","544250","bc5026","643653",1.08,"turban"),
    ("e2956d","502f27","a3704b","436777",1.12,"stache swept"),
    ("b6673d","34212c","22c3ad","8f3651",.94,"wrap long"),
    ("d28d65","28212a","c87a3d","374667",1.17,"bald beard"),
    ("f4bb86","201827","288571","304161",1.02,"bun"),
    ("ffd4ac","f5b549","4285c6","533c72",.91,"long braid"),
    ("91513e","c1c7ca","94acbc","733531",1.12,"short stache"),
    ("e8a16f","553032","90427d","324568",.98,"curls"),
    ("ffc898","ffce64","274283","94744f",1.01,"cap"),
    ("e3a37c","fff6de","925137","804450",1.03,"bob fur"),
    ("90472e","b9b4ad","ed962a","4e4572",.98,"locks"),
    ("ffc49a","d74c21","21674f","a5692e",.92,"hood long"),
    ("ebaf79","251e2c","366783","9a5639",.98,"short glasses"),
    ("753c32","1d1626","cb325c","384264",1.18,"beard short"),
    ("eeab8d","502930","982744","684f7b",.89,"wrap long"),
    ("af674a","bdb5a7","ba7541","2c666b",1.08,"turban stache fur"),
    ("c9855b","2d1b25","bc772e","76404f",.95,"circlet long"),
    ("eda579","644034","5a6575","823638",1.06,"bald patch"),
    ("fdc48d","b7361b","308587","374074",1.07,"trim swept"),
    ("783a2d","271e2a","26a29b","7f3748",.96,"short"),
    ("ffba8a","201b30","3147bd","55387a",.92,"hood circlet"),
    ("ed995e","f9c165","a44424","57384c",1.14,"crest trim"),
    ("e7a172","cec8bb","f6b829","83604a",.98,"hood bob"),
    ("d48b5d","2e232b","784535","314f73",1.02,"wrap stache"),
]
INK, GOLD, BOOT = "251d36", "ffbe47", "502834"


import runpy
from pathlib import Path
parts = runpy.run_path(str(Path(__file__).with_name("character_parts.py")))
Part, band, face = parts["Part"], parts["band"], parts["face"]


def villager(m, skin, hair, scarf, coat, width, style):
    # Match the player's hip, wrist, boot and shoulder heights in the idle pose.
    w = .5 + width*.5
    for side in [-1,1]:
        x = .22*side*w
        band(m,INK,.12,.157,.162,.445,x=x,n=8)
        band(m,BOOT,.13,.18,.186,.2,x=x,n=8)
        band(m,"a45541",.286,.182,.188,.062,x=x,n=8)
        m.profile(INK,[(0,.17,.219,.077,x),(.066,.192,.255,.083,x)],10)
        m.profile(BOOT,[(.06,.195,.253,.083,x),(.186,.203,.246,.075,x),(.25,.153,.184,.045,x)],10)
        x = .47*side*w
        m.profile(coat,[(.716,.153,.157,.09,x),(.914,.188,.19,.04,x*.94),
                        (1.057,.152,.16,.01,x*.8)],9)
        band(m,scarf,.754,.165,.171,.08,.09,x,n=9)
        m.oval(skin,x,.608,.157,.14,.15,.14,8)
        m.oval(skin,x-side*.085,.618,.262,.065,.075,.058,6)
    hem = .34 if width < 1 else .426
    m.profile(coat,[(hem,.393*w,.305),(.675,.31*w,.26),(.945,.388*w,.3),(1.185,.271,.237)])
    band(m,scarf,hem,.399*w,.308,.056)
    band(m,INK,.615,.354*w,.277,.101)
    m.panel(GOLD,[(-.063,.63),(.063,.63),(.063,.714),(-.063,.714)],.286)
    m.profile(scarf,[(.954,.29,.309),(1.104,.478*w,.396),(1.251,.437,.38),(1.28,.326,.321)])
    m.panel(scarf,[(-.287,1.104),(.29,1.104),(-.02,.842)],.404)
    m.profile(scarf,[(hem+.06,.426*w,.115,-.266),(1.147,.398*w,.197,-.17)],9)
    if "fur" in style:
        for k in range(-3,4):
            m.oval("ffe3b2",.133*k,1.052+.01*k*k,.37-.017*k*k,.123,.13,.094,6)
    m.oval(GOLD,-.242,1.062,.356,.067,.067,.035,6)
    head = len(m.verts)
    face(m,skin)
    # Dark root and a shaped fringe. Keep the central eye band clear.
    def tint(hexcode, gain):
        return "".join(f"{min(255,round(int(hexcode[j:j+2],16)*gain)):02x}" for j in (0,2,4))
    fringe, roots = tint(hair,1.25),tint(hair,.72)
    bald = "bald" in style
    hood = "hood" in style
    back = tint(scarf,.68) if hood else roots
    if not bald:
        bottom = .942 if hood or "long" in style or "locks" in style else 1.207
        m.profile(back,[(bottom,.447,.447,-.092),(1.505,.507,.495,-.067),
                        (1.77,.503,.494,-.038)],12,arc=(1.09,tau-1.09))
    m.profile(skin if bald else hair,[(1.673,.448 if bald else .49,.464,.008),
              (1.886,.464,.456),(2.034,.351,.351),(2.125,.158,.155)])
    if not bald:
        for side in [-1,1]:
            end = 1.025 if "long" in style or hood else (1.206 if "bob" in style else 1.385)
            m.profile(back,[(end,.073,.079,.219,.421*side),(1.665,.118,.187,.21,.404*side),
                            (1.895,.133,.191,.143,.367*side)],7)
        for k in range(3):
            x = (k-1)*.215
            m.profile(fringe,[(1.651+.049*(k%2),.031,.04,.482,x-.124),
                            (1.835,.19,.132,.413,x),(1.991,.145,.093,.26,x*.73)],7)
    if "swept" in style or "crest" in style:
        m.profile(fringe,[(1.874,.416,.347,.11),(2.088,.329,.29,.056,.04),
                        (2.255,.089,.103,-.142,.243)],9)
    if "bun" in style or "tail" in style:
        m.oval(hair,0,2.083,-.411,.26,.236,.224,8)
        band(m,GOLD,1.957,.253,.222,.074,-.411,n=8)
        if "tail" in style:
            m.profile(hair,[(1.083,.057,.088,-.596,.219),(1.526,.16,.159,-.58,.18),
                            (1.942,.172,.174,-.474)],8)
    if any(cut in style for cut in ["curls","twists","locks"]):
        for k in range(10):
            a = k*tau/10
            down = 1.67 if cos(a)>.46 else (.97 if "locks" in style else 1.33)
            if "twists" in style:
                down += .054*(k%3)
            m.profile(fringe if k%2 else hair,[(down,.064,.075,.502*cos(a),.492*sin(a)),
                    (1.874,.168,.162,.438*cos(a),.432*sin(a)),
                    (2.088+.071*(k%2),.087,.086,.31*cos(a),.286*sin(a))],7)
    if "braid" in style:
        for i in range(5):
            m.oval((fringe if i%2 else roots) if i<4 else GOLD,.466+.041*(-1)**i,1.535-i*.161,.249+.058*i,
                   .114,.124,.11,7)
    if any(cut in style for cut in ["beard","trim","stache"]):
        for side in [-1,1]:
            m.oval(hair,side*.135,1.305,.458,.159,.079,.073,7)
        if "stache" not in style:
            m.profile(hair,[(.924 if "beard" in style else 1.14,.086,.08,.441),
                            (1.27,.346,.176,.318),(1.345,.416,.151,.21)],9)
    if "glasses" in style or "patch" in style:
        for side in [-1,1] if "glasses" in style else [-1]:
            m.oval(INK,.181*side,1.49,.49,.156,.147,.039,9)
            if "glasses" in style:
                m.oval("86d7ea",.181*side,1.5,.521,.113,.108,.028,9)
        m.panel(INK,[(-.18,1.47),(.18,1.47),(.18,1.516),(-.18,1.516)],.491)
    if hood or any(hat in style for hat in ["turban","wrap","cap","coif"]):
        h = 2.292 if hood else 2.164
        m.profile(scarf,[(1.764,.527,.535),(1.925,.561,.537),(h-.073,.378,.413,-.03),
                        (h,.176,.209,-.05,.05)],12)
        if "turban" in style:
            m.oval(scarf,0,2.12,0,.473,.207,.464,10)
        if "cap" in style:
            m.oval(scarf,-.095,1.794,.371,.404,.068,.278,9)
        else:
            band(m,GOLD if hood else tint(scarf,.72),1.757,.544,.548,.083)
            m.oval(GOLD,-.327,1.846,.461,.079,.084,.062,7)
    if "circlet" in style:
        band(m,GOLD,1.785,.563,.552,.069)
        m.oval("4eeaff",0,1.773,.554,.098,.107,.061,7)
    # Same upward tilt as the traveler's idle face. The eye shader uses
    # this pivot in the resident material.
    for i in range(head,len(m.verts)):
        x,depth,height = m.verts[i]
        y,z = height-1.677,-depth
        m.verts[i] = (x, -(cos(.285)*z-sin(.285)*y), 1.65+cos(.285)*y+sin(.285)*z)


reset()
for index, look in enumerate(LOOKS):
    actor = Part()
    villager(actor,*look)
    actor.finish(f"Face{index:02d}")

desk = Mesh()
desk.box(0,.85,.02,1.75,.56,.84,"64343b")
desk.box(0,.85,.79,1.89,.69,.136,"c07341")
desk.box(0,1.15,.54,1.32,.044,.313,"23535c")
for x in [-.48,0,.51]:
    desk.gem(x,.85,.91,.172,.16,.225,GOLD if x==0 else "ea663c",6)
desk.build("Counter")

# Fitted to traveler() in build_models.py. Leg pieces pivot at each boot.
for part in ["Hat","Vest","Gloves","Leg","Shoe"]:
    m = Mesh()
    steel, leather = "65afb5", "834030"
    if part=="Hat":
        m.lathe(0,0,[(2.14,.83,.79),(2.24,.87,.8),(2.33,.65,.59),(2.59,.46,.44),(2.68,.19,.25)],leather)
        m.lathe(0,0,[(2.29,.715,.65),(2.39,.65,.6)],GOLD)
        m.lathe(-.48,0,[(2.33,.044,.05),(2.77,.13,.08,-.18,-.05),(3.03,.01,.01,-.33,-.16)],steel)
    elif part=="Vest":
        m.lathe(0,0,[(.954,.51,.36),(1.24,.602,.413),(1.35,.55,.39)],steel)
        for s in (-1,1):
            m.gem(s*.56,0,1.155,.309,.39,.323,steel)
    elif part=="Gloves":
        for s in (-1,1):
            m.gem(s*.55,.13,.63,.223,.239,.376,leather)
            m.box(s*.55,.13,.91,.392,.432,.114,steel)
    elif part=="Leg":
        m.box(0,0,-.41,.357,.37,.33,steel)
    else:
        m.box(0,.09,-.714,.38,.55,.29,leather)
        m.box(0,.09,-.617,.387,.562,.074,GOLD)
    m.build(part)
export("villagers")
