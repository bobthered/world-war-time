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


def villager(m, skin, hair, scarf, coat, width, style):
    w = width
    disk(m,0,.014,.04,.645,.413,"433949",12,0)
    for s in (-1, 1):
        x = s*.18*w
        m.lathe(x, 0, [(.12,.13,.15),(.48,.14,.15),(.96,.18,.2)], INK, 6)
        m.box(x,.06,.01,.29,.44,.24,BOOT)
        m.box(x,0,.26,.28,.31,.08,"b36838")
        m.lathe(s*.42*w,0,[(.85,.12,.13,0,.17),(1.12,.15,.16,s*.07,.04),
                          (1.43,.15,.19)],coat,6)
        m.gem(s*.42*w,.18,.74,.13,.14,.26,skin,6)
        m.gem(s*.425*w,.15,.93,.15,.16,.12,GOLD,6)
    hem = .43 if w < 1 else .7
    m.lathe(0,0,[(hem,.47*w,.33),(.99,.33*w,.23),(1.35,.45*w,.26),(1.5,.29,.19)],coat)
    m.lathe(0,0,[(hem,.48*w,.34),(hem+.07,.46*w,.33)],scarf)
    m.lathe(0,0,[(.92,.4*w,.28),(1.04,.37*w,.26)],BOOT)
    m.box(0,.27,.94,.15,.07,.105,GOLD)
    m.lathe(0,-.14,[(hem+.04,.52*w,.19,0,-.17),(1.43,.44*w,.24)],scarf)
    m.gem(0,0,1.25,.58*w,.35,.35,scarf,9)
    if "fur" in style:
        for k in range(-3,4):
            m.gem(.14*k,.25,1.28+.04*abs(k),.14,.13,.22,"dfbc88",5)
    m.gem(-.26,.31,1.34,.085,.045,.15,GOLD,6,False)
    head = len(m.vertices)
    m.lathe(0,.03,[(1.48,.18,.2),(1.73,.34*w,.33),(2.02,.34*w,.32),(2.17,.21,.23)],skin)
    m.gem(0,.354,1.69,.055,.064,.127,skin,5)
    for s in (-1,1):
        m.gem(s*.325*w,.03,1.67,.07,.065,.16,skin,5)
        m.gem(.139*s,.356,1.721,.055,.033,.168,INK,8,False)
        m.gem(.139*s-.009,.387,1.829,.023,.012,.036,"fff1c7",6,False)
        m.gem(.21*s,.297,1.69,.048,.027,.042,"e67854",6,False)
        m.box(.136*s,.339,1.932,.128,.043,.028,hair)
        if "glasses" in style or ("patch" in style and s<0):
            m.gem(.129*s,.36,1.744,.132,.046,.19,INK,8)
            if "glasses" in style:
                m.gem(.129*s,.38,1.763,.098,.041,.15,"8dcace",8)
        if "bald" not in style:
            m.gem(s*.284*w,0,1.72,.1,.21,.35,hair,6)
    if "bald" not in style:
        m.gem(0,-.048,1.936,.399*w,.424,.348,hair,9)
    if "swept" in style or "crest" in style:
        m.lathe(0,.13,[(2,.32,.25),(2.22,.31,.23), (2.39,.1,.12,.154,-.23)],hair)
    if "bun" in style or "tail" in style:
        m.gem(0,-.31,2.03,.25,.21,.4,hair)
        m.box(0,-.3,2.1,.42,.34,.08,GOLD)
        if "tail" in style:
            m.gem(0,-.45,1.18,.2,.18,1.07,hair)
    for k in range(12):
        a = k*tau/12
        x, y = .348*cos(a), .32*sin(a)-.07
        if "curls" in style or "twists" in style:
            m.gem(x,y,1.81+.13*sin(a),.154,.152,.35+rand(0,.15),hair,6)
        if y < .17:
            for cut,z in [("bob",1.55),("long",1.15),("locks",1.22),("hood",1.32)]:
                if cut in style:
                    m.gem(x,y,z,.14,.183,2.13-z,scarf if cut=="hood" else hair,6)
    if "braid" in style:
        for i in range(6):
            m.gem(.36+.031*(-1)**i,.12+.055*i,1.69-i*.114,.106,.105,.186,hair if i<5 else GOLD,6)
    if "trim" in style or "beard" in style or "stache" in style:
        for s in (-1,1):
            m.gem(s*.11,.35,1.592,.155,.082,.12,hair,6)
        if "stache" not in style:
            z = 1.202 if "beard" in style else 1.456
            m.lathe(0,.198,[(z,.072,.08,0,.183),(1.565,.31,.238),(1.644,.3,.157)],hair,7)
    for headwear, radius, height in [("hood",.49,.51),("turban",.51,.52),("wrap",.438,.3),("cap",.47,.36),("coif",.45,.37)]:
        if headwear in style:
            m.gem(0,-.066,1.99,radius,radius,height,scarf,9)
            m.gem(-.28,.24,2.045,.08,.068,.165,GOLD,6,False)
            if headwear=="turban":
                m.gem(0,0,2.195,.448,.451,.32,scarf,9)
    if "circlet" in style:
        m.lathe(0,0,[(1.988,.43,.41),(2.064,.42,.41)],GOLD)
        m.gem(0,.412,1.945,.09,.055,.145,"62dbff",6,False)

    # Match the short legs and wide head of the traveler. Tilt each face
    # up to the camera as a unit, including glasses, braids and hats.
    for i,(x,y,z) in enumerate(m.vertices):
        if i < head:
            m.vertices[i] = (x*1.09,y*1.16,z*.78)
        else:
            depth, height = -y, z-1.847
            m.vertices[i] = (x*1.424, -1.37*(.98*depth-.20*height),
                             1.627+1.28*(.98*height+.20*depth))


reset()
for index, look in enumerate(LOOKS):
    actor = Mesh()
    villager(actor,*look)
    actor.build(f"Face{index:02d}")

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
