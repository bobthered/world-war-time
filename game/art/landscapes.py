"""Original scenery. Run build_models.py with -- --landscapes."""


def cactus(m):
    for x, z, size in [(0, 0, 4.8), (-.98, 1.2, 2.2), (.94, 2.1, 1.7)]:
        if x:
            m.box(x*.5, 0, z, abs(x), .52, .55, "3d8861")
        m.lathe(x, 0, [(z,.33,.32), (z+size-.4,.42,.4), (z+size,.21,.22)], "4aaf82", 8)
        for angle in range(5):
            a = angle*tau/5
            m.lathe(x+.352*cos(a), .352*sin(a), [(z+.39,.04,.04),(z+size-.38,.07,.07)], "a7ce79", 4)
        m.gem(x,0,z+size-.07,.25,.26,.38,"ff4560",6)


def glacier(m):
    for n in range(6):
        a = tau*n/5
        x, y = (cos(a)*.74, sin(a)*.74) if n < 5 else (0,0)
        h = 1.3 + n*.8
        m.lathe(x,y,[(-.2,.62,.62), (h*.76,.48,.45,x*.36,y*.36),
                      (h,.02,.03,x*.71,y*.64)],["64d6ff","bfefff","65a2ea"][n%3],5,a)
    m.gem(0,0,0,1.47,1.51,.5,"eaf8ff",6)


def chimney(m):
    for n in range(5):
        a = tau*n/5
        x,y = cos(a)*.57,sin(a)*.57
        h = [1.8,2.6,4.3,1.2,1.5][n]
        m.lathe(x,y,[(0,.62,.62),(h,.39,.39)],"352f46",6)
        m.lathe(x,y,[(h-.52,.43,.43),(h-.36,.42,.42)],"ff6523",6,shade=False)
        m.lathe(x,y,[(h,.38,.38),(h+.09,.37,.37)],"ffbb32",6,shade=False)


def column(m):
    m.box(0,0,0,2.3,2.3,.4,"645866")
    m.box(0,0,.4,1.94,1.94,.5,"b0a283")
    for n in range(5):
        m.lathe(0,0,[(n*.72+.9,.88,.88),(n*.72+1.56,.82,.82)],"c9b69a",8,n*.09)
    m.box(.14,0,4.42,2,2,.39,"8b826e")
    m.box(.21,0,4.81,2.26,2.26,.42,"85a256")
    for n in range(6):
        m.gem(.75*cos(n),.75*sin(n),3.51+n*.17,.36,.37,.76,"538460",5)
    m.box(0,.88,2.26,.21,.07,1.09,"5f4864")
    m.box(0,.88,2.87,.69,.07,.17,"5f4864")


def crag(m):
    for n, (x, y, h) in enumerate([(-.5,.2,4.2),(.63,0,2.7),(0,-.7,1.63)]):
        m.lathe(x,y,[(-.4,.94,.91),(.55*h,.84,.82),(.93*h,.59,.61,-.28,0),
                     (h,.33,.46,-.41,0)],"827c98",6,n,.22)
        m.lathe(x,y,[(.53*h,.9,.85),(.62*h,.85,.86,-.06,0)],"ecba85",6,n)


def berries(m):
    for d in range(7):
        x,y = .32*cos(d), .32*sin(d)
        m.gem(x,y,0,.35,.26,.71,"168960",5)
        m.gem(x,y,.6,.22,.21,.4,"44ecff",6,False)
    m.gem(0,0,.65,.24,.24,.51,"9dfbff",5,False)


for seed, draw in enumerate([cactus, glacier, chimney, column, crag, berries], 201):
    rng.seed(seed)
    reset()
    mesh = Mesh()
    draw(mesh)
    mesh.build(draw.__name__)
    export(draw.__name__)
