"""Shared tailoring, Atreides plates and the Fremen assault variant.

Metres, Y up, face toward -Z. The upper three material bits select
interchangeable parts in cad/infantry.py and the two character shaders.
"""
from math import cos, sin, pi, exp
from mesh import add, sub, mul, unit, dot, cross

METAL, WEAVE, RUBBER = 1, 2, 3
CERAMIC, EDGE, LINER, FACE, HAIR, SKIN, INK, SLIT = range(13, 21)
SCARF, HOOD, STILL, HOSE, BUCKLE, PLUG, MASK = range(21, 28)
OPEN, BARE, HELM, SEALED, LIFTED, HOUSE, DESERT = (i << 5 for i in range(1, 8))
stone, shale, silver = 0x9FA19E, 0x727779, 0xBCBAB1
web, gasket, weave, dark = 0x373432, 0x14191C, 0x292D30, 0x212324
rust, hook = 0x903A2C, 0x988771
tau = 2*pi


def between(a, b, t):
    return add(a, mul(sub(b, a), t))


def panel(s, points, outward, colour=stone, mat=CERAMIC, depth=.012, bevel=.002, crown=.0015):
    """Fold a convex plate over its centre, roll the lip and close its back."""
    normal = unit(outward)
    mid = tuple(sum(axis)/len(axis) for axis in zip(*points))
    # A scalloped rim may begin at a reentrant corner. Use the projected
    # area of the complete outline to orient both skins of the plate.
    if sum(dot(cross(a,b),normal) for a,b in zip(points,points[1:]+points[:1]))<0:
        points = points[::-1]
    n = len(points)
    rim = [add(p, mul(normal, -depth)) for p in points]
    top = [add(p, mul(normal, -bevel)) for p in points]
    inset = [between(p, mid, min(.22, bevel*1.9/max(.01, dot(sub(p,mid),sub(p,mid))**.5))) for p in points]
    faces = []
    for i in range(n):
        j = (i+1) % n
        for a in (0, n):
            faces.extend(((a+i, a+j, a+n+i), (a+n+i, a+j, a+n+j)))
        faces.extend(((2*n+i, 2*n+j, 3*n), (j, i, 3*n+1)))
    verts = rim+top+inset+[add(mid,mul(normal,crown)),add(mid,mul(normal,-depth))]
    s.solid(verts, faces, colour, mat, s.joint, .994)


def cord(s, path, r, colour=web, mat=LINER, count=7):
    for a,b in zip(path,path[1:]):
        s.tube(a,b,r,colour,mat,count)


def ring(s, centre, radius, wire, colour=hook):
    if s.distant:
        return
    rings=[]
    for i in range(17):
        angle=i*tau/16
        points=[]
        for j in range(6):
            r=radius+wire*cos(j*tau/6)
            points.append(add(centre,(r*cos(angle),r*sin(angle),-wire*sin(j*tau/6))))
        rings.append(points)
    s.loft(rings, colour, EDGE, .48, False)


def hawk(s, origin, across, up):
    """Die-cut red kestrel on the laminated shoulder and hydration shell."""
    if s.distant:
        return
    pieces = (
        ((-.41,.12),(-.19,.35),(.11,.45),(.32,.31),(.16,.27),(-.07,.23)),
        ((.04,.27),(.32,.31),(.46,.19),(.46,.035),(.34,.13),(.23,.115),(.045,.012)),
        ((-.38,.14),(.09,.29),(.01,.026),(-.29,-.29),(-.26,-.04),(-.5,-.17)),
        ((-.15,.012),(.09,.12),(.02,-.089),(-.035,-.44),(-.143,-.205),(-.23,-.33)),
        ((.052,.07),(.19,.084),(.12,-.008),(.22,-.335),(.063,-.192)),
    )
    for outline in pieces:
        verts=[add(origin,add(mul(across,x),mul(up,y))) for x,y in outline]
        # The ink is thin and can sit on either side of the uniform.
        faces=[(0,j,j+1) for j in range(1,len(verts)-1)]
        if dot(cross(across,up),origin)<0:
            faces=[(a,c,b) for a,b,c in faces]
        s.solid(verts,faces,rust,INK,s.joint,.6)


def collar(s):
    # The ring sweeps down at the jaw. A dark inner seal remains visible
    # between the neck and the splayed ceramic wall at the back.
    for inner,colour,mat in ((True,gasket,LINER),(False,shale,CERAMIC)):
        sections=[]
        for width,depth,y in ((.106,.098,1.432),(.119,.112,1.469),(.133,.126,1.548),
                              (.132,.124,1.554),(.121,.115,1.554),(.119,.112,1.544),
                              (.096,.089,1.44)):
            loop=[]
            for j in range(18):
                a=tau*j/18
                x=width*cos(a)
                z=-depth*sin(a)
                dip=max(0.,sin(a))**2*min(.057,max(0.,y-1.49))
                loop.append((x*(.865 if inner else 1), y-dip+(.007 if inner else 0),
                             z*(.87 if inner else 1)-.012))
            sections.append(loop)
        s.loft(sections+[sections[0]],colour,mat,.961,False)


def torso(s):
    """Fitted lining shared by both cuts, then the Enfeil storm harness."""
    b,t=s.box,s.tube
    s.joint=0
    s.label='Lining'
    s.section([(0,.864,0,.139,.108),(0,.942,.002,.171,.118),(0,1.08,-.012,.135,.108),
               (0,1.238,-.016,.164,.119),(0,1.39,-.017,.19,.123),
               (0,1.448,-.014,.197,.103),(0,1.512,-.009,.114,.081)],weave,WEAVE)
    t((0,1.433,-.01),(0,1.632,-.018),.071,gasket,LINER,16)
    for i in range(5):
        h=1.469+.016*i
        t((0,h,-.013),(0,h+.011,-.013),.075,weave,WEAVE,16)
    s.layer=HOUSE
    s.label='Gorget'
    s.section([(0,.975,-.004,.16,.118),(0,1.089,-.014,.146,.11),(0,1.246,-.01,.172,.135),
               (0,1.361,-.016,.201,.132),(0,1.437,-.016,.184,.103)],gasket,LINER)
    collar(s)
    s.label='Sternum'
    # High collar, negative trapezoid and two fluted wings. The rain runs
    # off a shallow central ridge instead of collecting on a horizontal lip.
    panel(s,[(-.048,1.414,-.147),(.048,1.414,-.147),(.101,1.328,-.16),
             (0,1.312,-.173),(-.101,1.328,-.16)],(0,0,-1),0x24282B,LINER,.024,.004)
    panel(s,[(-.08,1.409,-.16),(-.071,1.465,-.115),(.071,1.465,-.115),(.08,1.409,-.16)],
          (0,.5,-1),stone,CERAMIC,.019,.002)
    for side in (-1,1):
        def at(x,y,z):
            return side*x,y,z
        def chest(points,normal,c=stone,thickness=.016):
            panel(s,[at(*p) for p in points],(side*normal[0],normal[1],-1),
                  c,CERAMIC,thickness,.0025,.003)
        chest([(.045,1.411,-.16),(.055,1.457,-.126),(.123,1.489,-.079),
               (.192,1.439,-.067),(.19,1.362,-.108),(.098,1.326,-.164)],(.3,.34))
        chest([(.001,1.303,-.182),(.091,1.323,-.167),(.188,1.371,-.11),
               (.188,1.286,-.118),(.112,1.248,-.151),(.001,1.226,-.168)],(.25,-.06),
              stone,.023)
        cord(s,[at(.045,1.408,-.159),at(.094,1.323,-.168),at(.165,1.354,-.133)],
             .0027,shale,EDGE)
        # One recessed pin secures each half to the collar. Left shoulder
        # carries a narrow braided tether with twin quick-release rings.
        t(at(.082,1.433,-.137),at(.082,1.436,-.146),.004,gasket,LINER,9)
        s.label='Fasteners'
        if side<0:
            b(at(.118,1.372,-.148),(.032,.032,.013),dark,.004,LINER,rz=.14)
            b(at(.118,1.377,-.156),(.031,.01,.006),hook,.002,EDGE,rz=.14)
            cord(s,[at(.118,1.373,-.157),at(.126,1.338,-.16),at(.12,1.294,-.167),
                    at(.112,1.282,-.166)],.0037,web)
            ring(s,at(.11,1.266,-.171),.0145,.0021)
            ring(s,at(.125,1.272,-.168),.011,.0017,silver)
        else:
            b(at(.134,1.408,-.135),(.019,.121,.013),web,.003,WEAVE,rx=.51,rz=-.17)
            for i in range(3):
                b(at(.13+.004*i,1.376+i*.022,-.159+.011*i),(.026,.005,.009),
                  hook,.001,EDGE,rz=.14)
        s.label='Flank'
        chest([(.102,1.248,-.142),(.18,1.283,-.105),(.154,1.107,-.068),
               (.106,1.014,-.122),(.084,1.029,-.141)],(.52,-.04),shale)
        # Tensioned side bands follow the taper down to the belt.
        for j in range(3):
            y=1.071+j*.062
            b(at(.144+j*.01,y,-.002),(.026,.022,.133),0x272B2D,.006,LINER,rx=.08)
            b(at(.158+j*.01,y,-.004),(.006,.021,.039),shale,.002,EDGE,rx=.08)
        s.label='Tasset'
        chest([(.084,1.018,-.133),(.146,1.048,-.077),(.182,.985,-.042),
               (.194,.919,-.05),(.121,.947,-.13)],(.49,-.13),shale,.014)
        b(at(.162,.994,.021),(.045,.109,.096),web,.009,LINER)
        b(at(.18,1.003,.021),(.018,.04,.074),shale,.005,CERAMIC)
        s.label='Sternum'
    # Fine bevels around the two dark abdominal insets preserve the paired
    # panels of the reference. Each courses inward with the waist.
    s.label='Plackart'
    for i in range(2):
        y=1.181-.098*i
        z=-.138+.013*i
        w=.135-.018*i
        def point(a,h,d):
            return a*w,y+h,z+d+.015*a*a
        panel(s,[point(a,h,d) for a,h,d in ((-1,.057,0),(-.56,.069,-.001),
              (0,.057,0),(.56,.069,-.001),(1,.057,0),(.94,-.026,0),
              (.63,-.047,-.002),(0,-.055,-.002),(-.63,-.047,-.002),(-.94,-.026,0))],
              (0,0,-1),shale,CERAMIC,.021,.003,.008)
        b((0,y,z-.003),(w*1.29,.058,.02),0x343838,.009,LINER)
        b((0,y+.001,z-.011),(w*1.16,.045,.009),0x494A46,.006,CERAMIC)
        b((0,y-.004,z-.016),(w*1.04,.031,.004),0x2F3334,.002,LINER)
        for side in (-1,1):
            t((side*w*.816,y,z+.014),(side*w*.816,y,z-.003),.003,hook,EDGE,8)
    s.label='Fauld'
    s.section([(0,.942,0,.176,.124),(0,.974,0,.179,.128),(0,1.016,0,.158,.121)],dark,LINER)
    panel(s,[(-.134,1.005,-.106),(-.088,1.025,-.133),(.088,1.025,-.133),(.134,1.005,-.106),
          (.109,.954,-.128),(.05,.927,-.138),(-.05,.927,-.138),(-.109,.954,-.128)],
          (0,0,-1),shale,CERAMIC,.015,.002,.007)
    panel(s,[(-.102,.956,-.124),(.102,.956,-.124),(.063,.899,-.119),(0,.887,-.124),
             (-.063,.899,-.119)],(0,-.12,-1),0x626461,CERAMIC,.017,.003)
    for side in (-1,1):
        for x in (.064,.077):
            t((side*x,1.005,-.129),(side*x,1.005,-.14),.0025,gasket,LINER,8)
    for side in (-1,1):
        caps(s,side)
    s.layer=0
    s.label=''


def backplate(s):
    """A low rain shell and a narrow, recessed equipment spine on joint 13."""
    s.joint=13
    s.layer=HOUSE
    s.label='Backplate'
    b,t=s.box,s.tube
    s.section([(0,1.042,.086,.128,.045),(0,1.164,.093,.149,.055),
               (0,1.342,.091,.169,.074),(0,1.438,.074,.131,.064)],dark,LINER)
    for side in (-1,1):
        def at(x,y,z):
            return side*x,y,z
        panel(s,[at(*p) for p in ((.009,1.442,.151),(.086,1.484,.109),(.174,1.45,.078),
               (.209,1.39,.059),(.148,1.302,.116),(.068,1.269,.161),(.012,1.275,.166))],
               (side*.43,.21,1),stone,CERAMIC,.019,.003,.005)
        panel(s,[at(*p) for p in ((.056,1.251,.158),(.155,1.302,.114),(.166,1.252,.082),
                (.127,1.115,.096),(.071,1.091,.139),(.046,1.179,.152))],
              (side*.54,0,1),shale,CERAMIC,.016,.002)
        cord(s,[at(.096,1.461,.125),at(.082,1.423,.159),at(.079,1.345,.169),
                at(.059,1.299,.17)],.005,gasket,LINER,8)
        for y in (1.384,1.396,1.408):
            b(at(.08,y,.169),(.017,.006,.008),hook,.001,EDGE)
        b(at(.098,1.058,.114),(.103,.082,.038),web,.012,LINER,ry=.42*side)
        b(at(.089,1.064,.133),(.046,.032,.012),shale,.003,CERAMIC,ry=.42*side)
        t(at(.114,1.286,.134),at(.114,1.287,.142),.0032,hook,EDGE,8)
    s.label='Spine'
    b((0,1.251,.151),(.114,.305,.036),gasket,.013,LINER)
    panel(s,[(-.078,1.43,.17),(-.065,1.317,.178),(0,1.27,.184),
         (.065,1.317,.178),(.078,1.43,.17),(0,1.461,.154)],(0,0,1),
          stone,CERAMIC,.022,.003,.004)
    hawk(s,(0,1.368,.185),(.095,0,0),(0,.088,0))
    for j in range(5):
        y=1.255-.022*j
        b((0,y,.178),(.095-j*.006,.014,.017),shale,.004,CERAMIC,rx=.34)
    b((0,1.083,.129),(.134,.101,.054),shale,.01,CERAMIC)
    b((0,1.091,.158),(.077,.024,.009),dark,.003,LINER)
    t((-.05,1.425,.173),(.05,1.425,.173),.007,web,WEAVE,9)
    s.layer=0
    s.label=''


def caps(s,side):
    """Two overlapping rain scales held on the shoulder yoke, not the elbow."""
    s.label='Shoulder'
    def at(x,y,z):
        return side*x,y,z
    for i,curve in enumerate((
            ((.143,1.455),(.186,1.465),(.222,1.438),(.264,1.401),(.292,1.354)),
            ((.117,1.476),(.168,1.5),(.212,1.484),(.267,1.452),(.301,1.397)))):
        sections=[]
        for j,(x,y) in enumerate(curve):
            f=j/4
            spread=(.075+.044*sin(f*pi))*(.97+.045*i)
            z=-.025+.006*i
            line=[(1,-.059),(.955,-.04),(.667,-.008),(0,.004),(-.58,-.008),
                  (-.89,-.026),(-1,-.056-.015*(1.-f))]
            a=[at(x,y+offset,z+k*spread) for k,offset in line]
            sections.append(a+[add(p,(0,-.009,0)) for p in reversed(a)])
        if side>0:
            sections.reverse()
        s.loft(sections,stone if i else shale,CERAMIC,.936)
        # Sample the same cubic boundary as the native patch. The downward
        # flange shares its whole upper seam, even on the mirrored shoulder.
        s.label='Shoulder trim'
        for sign in (-1,1):
            controls=[sections[j][0 if sign>0 else 6] for j in (0,1,3,4)]
            def edge_at(f):
                a,b,c,d=controls
                v=1.-f
                return add(add(mul(a,v**3),mul(b,3*v*v*f)),add(mul(c,3*v*f*f),mul(d,f**3)))
            rims=[]
            for j in range(11):
                f=j/10
                x,y,z=edge_at(f)
                fall=.014+.023*sin(pi*f)**1.27
                roll=.003+.007*sin(pi*f)
                rims.append([(x,y+.001,z-sign*.001),(x,y-.003,z+sign*.003),
                             (x,y-fall,z+sign*roll),(x,y-fall-.002,z+sign*(roll-.006)),
                             (x,y-.003,z-sign*.009)])
            if sign>0:
                rims.reverse()
            s.loft(rims,stone if i else shale,CERAMIC,.928)
            if sign<0:
                for f in (.3,.7):
                    a=add(edge_at(f),(0,-.013,-.003))
                    s.tube(a,add(a,(0,0,-.004)),.0026,gasket,LINER,9)
        s.label='Shoulder'
    s.label=''


def sleeve_axes(a,b):
    v=unit(sub(b,a))
    right=unit(cross((0,0,1),v))
    return v,right,unit(cross(right,v))


def pauldron(s,side,shoulder,elbow):
    """Badged scale under the two fixed caps. It rolls with the upper arm."""
    s.layer=HOUSE
    s.label='Upper sleeve'
    def arm(f):
        return between(shoulder,elbow,f)
    for a,b,r,r2,c,m in ((.1,.27,.078,.081,shale,CERAMIC),(.25,.42,.081,.075,0x535553,CERAMIC),
                          (.4,.506,.075,.069,gasket,LINER)):
        s.tube(arm(a),arm(b),r,c,m,16,r2,.005)
    for i in range(9):
        a=.51+i*.044
        r=.069-i*.0011
        s.tube(arm(a),arm(a+.039),r,0x343637 if i%2 else 0x2C3032,LINER,14,r-.001,.0035)
    v,h,front=sleeve_axes(shoulder,elbow)
    normal=add(mul(h,.55*side),mul(front,.835))
    across=add(mul(h,.835),mul(front,-.55*side))
    up=mul(v,-1)
    origin=add(arm(.348),mul(normal,.081))
    def spot(x,y,z=0):
        return add(origin,add(add(mul(across,x),mul(up,y)),mul(normal,z)))
    s.label='Insignia'
    plate=[spot(x*side,y,z) for x,y,z in ((-.056,.079,-.014),(.044,.075,-.007),(.064,.046,-.016),
            (.055,-.036,-.018),(.021,-.067,-.01),(-.041,-.05,-.012),(-.059,-.014,-.017))]
    panel(s,plate,normal,0x93918A,CERAMIC,.015,.002,.016)
    if side<0:
        hawk(s,spot(.002,-.015,.004),mul(across,.058),mul(up,.054))
    else:
        for i in range(2):
            cord(s,[spot(-.024,-.026+.009*i,.002),spot(.022,-.011+.009*i,.002)],.0024,web,LINER)
    for x,y in ((.041,.039),(.029,-.032),(-.027,-.033)):
        s.tube(spot(x*side,y,-.015),spot(x*side,y,-.003),.003,hook,EDGE,8)
    s.layer=0
    s.label=''


def hand(s,centre,side):
    # A closed grip, built around the exact palm used by the weapon rig.
    x,y,z=centre
    s.ell(centre,(.05,.053,.058),dark,LINER)
    if s.distant:
        return
    for i in range(4):
        y1=y+.033-i*.022
        z1=z-.023+i*.0022
        s.ell((x-side*.014,y1,z1),(.043,.016,.034),weave,LINER,9,6)
        s.ell((x+side*.019,y1,z1-.017),(.025,.013,.022),dark,LINER,9,5)
        s.ell((x+side*.031,y1,z1-.013),(.016,.01,.021),0x444541,EDGE,8,5)
        s.ell((x-side*.036,y1,z1+.016),(.017,.014,.025),dark,LINER,8,5)
    s.tube((x-side*.013,y+.04,z+.033),(x-side*.047,y+.022,z-.025),.021,dark,LINER,9,.017)
    s.ell((x-side*.045,y+.015,z-.033),(.019,.024,.021),weave,LINER,9,6)


def vambrace(s,elbow,hand,side):
    """A tapered outer shell over a ribbed, flexible elbow and glove seal."""
    s.layer=HOUSE
    s.label='Forearm'
    def arm(f):
        return between(elbow,hand,f)
    for start,end,r,r2,col,m in [
        (.057,.132,.065,.063,web,LINER),(.123,.507,.064,.057,dark,LINER),
        (.496,.59,.058,.055,shale,CERAMIC),(.58,.71,.055,.05,gasket,LINER),
        (.691,.801,.054,.05,shale,CERAMIC),(.81,.879,.05,.047,web,LINER)]:
        s.tube(arm(start),arm(end),r,col,m,16,r2,.003)
    # Oblique nested rain scales. Their lips sweep across the arm so
    # neither wrist needs a projecting plate or an exposed hinge.
    v,h,front=sleeve_axes(elbow,hand)
    count=9 if s.distant else 22
    s.label='Bracer shell'
    for k,(start,end,r0,r1,c) in enumerate(((.128,.554,.067,.058,shale),(.595,.799,.059,.053,stone))):
        rings=[]
        for f,extra in ((0,-.004),(.031,0),(.16,.001),(.86,.0006),(.965,0),(1,-.002)):
            loop=[]
            for i in range(count):
                a=tau*i/count
                # h and -front form a right-handed frame along v.
                axis=add(mul(h,cos(a)),mul(front,-sin(a)))
                offset=(.043*f-.058*(1.-f))*side*cos(a)+.016*sin(a)
                mid=arm(start+(end-start)*f+offset*(1.-k*.42))
                r=(1.-f)*r0+f*r1+extra+.0025*abs(cos(a))**10
                loop.append(add(mid,mul(axis,r)))
            rings.append(loop)
        s.loft(rings,c,CERAMIC,.788)
    for k in range(2):
        a=.553+.023*k
        s.tube(arm(a),arm(a+.014),.057-.001*k,web,LINER,16,.056-.001*k,.001)
    for u in (-1,1):
        axis=add(mul(h,side*.85),mul(front,u*.527))
        a=add(arm(.193),mul(axis,.064))
        s.tube(a,add(a,mul(axis,.006)),.003,gasket,LINER,8)
    s.layer=0
    s.label=''


def bracer(s, wrist, elbow, r, slope, mat=CERAMIC):
    """Close first-person cuff. Keep the glove and grip inside the seal."""
    for start,end,col in ((.116,.152,0x444140),(.166,.35,0x625C56),(.39,.429,0x484441),(.464,.604,0x595450)):
        a=between(wrist,elbow,start)
        b=between(wrist,elbow,end)
        s.tube(a,b,r+slope*start-.002,col,mat,24,r+slope*end-.002,.002)
        s.tube(b,between(wrist,elbow,end+.008),r+slope*end-.0025,gasket,LINER,24)
    if wrist[0]>0:
        return
    # Red cord and a small brass ring on the support wrist, visible over
    # the handguard and clear of the sight as the rifle comes up.
    z=unit(sub(elbow,wrist))
    y=unit(cross(z,(0,1,0)))
    x=cross(y,z)
    root=between(wrist,elbow,.101)
    radius=r+.002
    for strand,c in enumerate((0x903B35,0x67252A,0x783332)):
        rings=[]
        for i in range(129):
            a=tau*i/128
            n=add(mul(x,cos(a)),mul(y,sin(a)))
            twist=14*a+strand*tau/3
            p=add(root,add(mul(n,radius+.0028*sin(twist)),mul(z,.004*cos(twist))))
            rings.append([add(p,add(mul(n,.0031*cos(j*tau/6)),mul(z,-.0031*sin(j*tau/6)))) for j in range(6)])
        s.loft(rings,c,WEAVE,.32,False)
    n=unit(add(x,mul(y,-.55)))
    u=cross(z,n)
    p=add(root,mul(n,radius+.006))
    rings=[]
    for i in range(25):
        a=i*tau/24
        axis=add(mul(z,cos(a)),mul(u,sin(a)))
        rings.append([add(p,add(mul(axis,.012+.0024*cos(j*tau/8)),mul(n,.0024*sin(j*tau/8)))) for j in range(8)])
    s.loft(rings,0xC39355,METAL,.44,False)
    for sign in (-1,1):
        q=add(p,mul(u,.012*sign))
        s.tube(add(q,mul(z,-.005)),add(q,mul(z,.005)),.0045,0x792F2E,WEAVE,9)


def face(s):
    # The projected portrait supplies the albedo. Eyebrows, orbital
    # hollows, lips, cheekbones, jaw and nose have their own profile.
    s.joint=1
    rings=[]
    profile=[(-.117,.02,-.054,-.082,-.016),(-.109,.04,-.048,-.095,-.003),
      (-.094,.06,-.031,-.102,.018),(-.082,.065,-.022,-.097,.031),
      (-.067,.07,-.012,-.1,.052),(-.052,.074,-.005,-.098,.072),
      (-.044,.076,0,-.097,.084),(-.035,.078,0,-.095,.092),
      (-.025,.081,.001,-.094,.099),(-.014,.082,.002,-.092,.104),
      (-.001,.082,.003,-.092,.107),(.009,.082,.004,-.094,.108),
      (.017,.082,.004,-.099,.106),(.029,.083,.006,-.098,.104),
      (.048,.083,.006,-.095,.101),(.069,.079,.009,-.086,.092),
      (.089,.067,.012,-.067,.079),(.104,.048,.014,-.044,.064),
      (.114,.025,.015,-.017,.04)]
    count=12 if s.distant else 56
    if s.distant:
        profile=profile[::3]
    for y,w,mid,front,back in profile:
        loop=[]
        for j in range(count):
            angle=tau*j/count
            x=w*cos(angle)
            z=mid+(front-mid)*max(0,sin(angle))**.61+(back-mid)*max(0,-sin(angle))
            if sin(angle)>.1:
                def spot(x0,y0,dx,dy):
                    return exp(-((abs(x)-x0)/dx)**2-((y-y0)/dy)**2)
                z-=.023*spot(0,-.036,.014,.017)+.013*spot(0,-.007,.011,.036)
                z-=.01*spot(.013,-.043,.009,.009)+.006*spot(.041,-.021,.021,.015)
                z+=.005*spot(.033,.003,.021,.011)-.003*spot(.029,.016,.028,.007)
                z-=.006*spot(0,-.069,.023,.009)
            loop.append((x,1.656+y,z-.028))
        rings.append(loop)
    s.loft(rings,0x956F54,OPEN+FACE,.47)
    if hasattr(s,'portrait'):
        s.portrait(rings)
    # Ear cartilage follows the side of the skull. The hairline dips
    # behind the ear, then curls back to reveal the temples.
    for side in (-1,1):
        s.ell((side*.082,1.643,-.025),(.0115,.029,.021),0x92644E,OPEN+SKIN,10,7,.21)
        s.ell((side*.092,1.645,-.026),(.002,.016,.009),0x6A4230,OPEN+SKIN,8,6,.22)
        ear=[(side*x,1.656+y,z) for x,y,z in ((.09,-.004,-.043),(.092,.012,-.038),
             (.091,.015,-.026),(.092,.01,-.015),(.093,-.009,-.012),(.093,-.024,-.023),
             (.089,-.035,-.028))]
        cord(s,ear,.003,0xA1745B,OPEN+SKIN)
    # Use the same skull sections for the lower edge of the hair.
    def scalp(a,t):
        front=max(0.,sin(a))
        back=max(0.,-sin(a))
        # A higher crown at the temples and small uneven wet locks at the fringe.
        start=.012+.058*front-.075*back**.68+.005*sin(a*7)+.003*cos(a*13)
        start-=.011*max(0.,cos((a-1.42)*4.))*front**4
        h=start+(.122-start)*t
        x,z=0.,0.
        for bottom,top in zip(profile,profile[1:]):
            if bottom[0]<=min(.111,h)<=top[0]:
                f=(min(h,.111)-bottom[0])/(top[0]-bottom[0])
                _,w,m,l,r=between(bottom,top,f)
                pad=.004+.005*sin(pi*t)+.0023*cos(18*a+4*t)+.0021*sin(9*a-2*t)
                if h<.036:
                    m=.002
                    w=max(w,.08)
                    r=max(r,.094+h*.18)
                x=(w+pad)*cos(a)
                z=m+(l-m-pad)*front**.61+(r-m+pad)*back
                break
        if h>.111:
            k=1.-.91*(h-.111)/.011
            x*=k
            z=.013+(z-.013)*k
        return (x,1.656+h,-.028+z)
    n=10 if s.distant else 58
    surface=[[scalp(i*tau/n,t) for i in range(n)] for t in (0,.12,.32,.49,.63,.77,.89,.957,1)]
    # Back the hair with its own inner scalp. The hairline dips around
    # the ears and turns under the narrow nape without a convex bridge.
    back=[[(x*.91,y-.002,z*.91-.002) for x,y,z in row] for row in reversed(surface)]
    s.loft(surface+back+[surface[0]],0x302924,BARE+HAIR,.48,False)
    if not s.distant:
        for i in range(52):
            a=tau*(i+.22)/52
            front=max(0.,sin(a))
            u=.18+.067*sin(i*1.72)
            p=scalp(a,.01)
            q=scalp(a+u,.23)
            r=scalp(a+u+.106,.56)
            j=.5+.5*sin(i*7.219)
            length=.006+j*.012+.016*front**4*j**3
            top=add(p,(.002*cos(a),.002,-.002*sin(a)))
            drop=add(p,(-.004*cos(a)+.002*sin(i),-.56*length,-.007*front))
            end=add(drop,(-.004*cos(a)-.004*j,-.44*length,-.002*front))
            s.tube(r,q,.0024,0x3B322C,BARE+HAIR,5,.0048)
            s.tube(q,top,.0049,0x332D28,BARE+HAIR,6,.0036)
            s.tube(top,drop,.0035,0x302721,BARE+HAIR,6,.0023)
            if front>.4:
                s.tube(drop,end,.0023,0x282320,BARE+HAIR,5,.00034)


def helmet(s):
    """One helmet on joint 1 with a sealed visor or raised brow and jaw guard."""
    s.joint=1
    # Pressure liner and rigid rear crown leave the entire face opening clear.
    s.ell((0,1.661,.012),(.099,.126,.082),gasket,HELM+LINER,18,10)
    s.section([(0,1.564,.035,.092,.057),(0,1.628,.024,.113,.083),
               (0,1.692,.016,.112,.091),(0,1.743,.011,.098,.082),
               (0,1.779,.004,.064,.064),(0,1.791,-.011,.036,.04)],shale,HELM+CERAMIC,18)
    s.section([(0,1.715,-.021,.116,.135),(0,1.75,-.015,.104,.121),
               (0,1.779,-.009,.078,.093),(0,1.798,-.018,.04,.055),
               (0,1.8,-.028,.018,.026)],stone,HELM+CERAMIC,20)
    s.box((0,1.659,.099),(.084,.036,.021),dark,.006,HELM+LINER)
    for i in (-1,0,1):
        s.box((i*.019,1.657,.112),(.011,.013,.008),shale,.002,HELM+EDGE)
    # A recessed dark slit sits between the overlapping jaw and brow.
    s.ell((0,1.642,-.056),(.108,.129,.121),dark,SEALED+SLIT,20,12)
    s.ell((0,1.603,-.077),(.104,.092,.097),shale,SEALED+CERAMIC,18,9)
    for side in (-1,1):
        def at(x,y,z):
            return side*x,y,z
        # The temple rails, front gasket, hinges and two short blue pilot lights.
        panel(s,[at(*p) for p in ((.075,1.738,-.113),(.091,1.718,-.128),(.114,1.651,-.089),
                  (.11,1.621,-.02),(.11,1.645,.042),(.104,1.698,.04),(.092,1.728,-.042))],
              (side,.06,-.2),stone,HELM+CERAMIC)
        s.tube(at(.099,1.642,-.022),at(.113,1.642,-.022),.031,gasket,HELM+LINER,12)
        s.tube(at(.112,1.642,-.022),at(.118,1.642,-.022),.024,shale,HELM+CERAMIC,10,edge=.003)
        s.tube(at(.118,1.642,-.022),at(.12,1.642,-.022),.011,web,HELM+EDGE,10)
        panel(s,[at(*p) for p in ((.114,1.663,-.075),(.111,1.634,-.006),(.1,1.557,.012),
                 (.078,1.528,-.091),(.068,1.544,-.125),(.096,1.591,-.108))],
                 (side,-.17,-.26),shale,HELM+CERAMIC)
        panel(s,[at(*p) for p in ((.096,1.583,-.106),(.108,1.598,-.033),
                 (.07,1.523,-.046),(.029,1.51,-.14),(.037,1.546,-.145))],
                 (side,-.17,-.42),stone,HELM+CERAMIC)
        s.box(at(.091,1.713,-.12),(.036,.017,.03),dark,.004,HELM+LINER,ry=-side*.62)
        s.box(at(.102,1.714,-.133),(.017,.004,.009),0x92DAFF,.002,HELM+12,ry=-side*.62)
        # Cheek plates taper into a fluted central respirator.
        panel(s,[at(*p) for p in ((.109,1.636,-.094),(.082,1.65,-.148),
             (.054,1.622,-.173),(.036,1.557,-.172),(.072,1.548,-.135),(.101,1.59,-.094))],
             (.66*side,-.23,-1),stone,SEALED+CERAMIC,.017,.002,.006)
        panel(s,[at(*p) for p in ((.001,1.665,-.184),(.032,1.659,-.177),(.07,1.62,-.166),
             (.044,1.542,-.166),(.001,1.522,-.177))],(.25*side,-.14,-1),
             shale,SEALED+CERAMIC,.016,.002,.01)
        for i in range(2):
            x=.014+i*.012
            cord(s,[at(x,1.653-i*.009,-.183),at(x+.006,1.614,-.189+i*.003),
                 at(x+.003,1.548,-.179+i*.004)],.0021,gasket,SEALED+LINER)
    s.box((0,1.536,-.127),(.131,.048,.045),shale,.013,HELM+CERAMIC,rx=.2)
    s.box((0,1.545,-.142),(.085,.012,.02),dark,.005,HELM+LINER)
    # Both brow positions share the same curved shell profile. The
    # lifted one rides higher on the crown and exposes the eye sockets.
    for style in (SEALED,LIFTED):
        lift=.036 if style==LIFTED else 0
        rings=[]
        for j in range(15):
            f=(j-7)/7
            a=f*1.22
            x=.119*sin(a)
            z=-.04-.145*cos(a)+lift*.12
            y=1.686-.035*f**4+.004*cos(f*6)+lift*1.22
            rings.append([(x,y,z),(x*.955,y+.036,z+.011),(x*.753,1.776+.48*lift,z+.071),
                (x*.611,1.79+.51*lift,z+.124),(x*.594,1.772+.51*lift,z+.118),
                (x*.879,y+.018,z+.035),(x*.944,y-.003,z+.012)])
        s.loft(rings,stone,style+CERAMIC,.953)
        lip=[add(points[0],(0,-.004,0)) for points in rings]
        cord(s,lip,.006,gasket,style+LINER)
        for idx in (3,11):
            a=rings[idx]
            cord(s,[add(p,(0,.001,-.001)) for p in a[:4]],.0022,web,style+LINER)
    # Rear seam, helmet ridge and short identification bars.
    cord(s,[(0,1.795,-.065),(0,1.799,-.02),(0,1.773,.065),(0,1.723,.096)],.004,web,HELM+LINER)
    for x in (-.042,.042):
        s.box((x,1.693,.1),(.029,.008,.01),0xABC6D1,.002,HELM+EDGE)


def greaves(s,x,side):
    s.layer=HOUSE
    s.joint=2 if side<0 else 5
    def at(j,y,z):
        return x+side*j,y,z
    s.label='Cuisses'
    panel(s,[at(*p) for p in ((-.042,.908,-.123),(.037,.933,-.124),(.092,.855,-.056),
           (.069,.706,-.063),(.033,.655,-.093),(-.02,.681,-.099))],
          (side*.2,0,-1),shale,CERAMIC,.013,.003,.012)
    panel(s,[at(*p) for p in ((.09,.881,-.043),(.101,.856,.03),(.083,.685,.032),
           (.063,.659,-.04),(.078,.741,-.063))],(side,0,-.12),0x686D6A,CERAMIC,.01,.002)
    for k in range(4):
        h=.574+.021*k
        s.tube(at(0,h,0),at(0,h+.016,0),.078+k*.001,weave,LINER,14,.079+k*.001,.003)
    for k in range(2):
        u=.023*k-.011
        s.tube(at(u,.693,-.09),at(u,.693,-.103),.0035,gasket,LINER,8)
    s.joint+=1
    s.label='Knee'
    panel(s,[at(*p) for p in ((-.062,.58,-.108),(-.005,.602,-.123),(.068,.561,-.103),
          (.056,.495,-.112),(.006,.462,-.118),(-.051,.486,-.115))],
          (0,0,-1),stone,CERAMIC,.014,.003,.01)
    s.tube(at(.062,.523,-.012),at(.078,.523,-.012),.029,shale,CERAMIC,14,edge=.003)
    s.tube(at(.077,.523,-.012),at(.081,.523,-.012),.018,web,LINER,14)
    s.label='Gaiter'
    panel(s,[at(*p) for p in ((-.05,.456,-.075),(.007,.427,-.092),(.059,.447,-.062),
           (.049,.239,-.052),(.005,.183,-.074),(-.041,.234,-.057))],
          (0,0,-1),shale,CERAMIC,.011,.002,.006)
    for h in (.245,.398,.454):
        s.tube(at(0,h,0),at(0,h+.017,0),.074,web,LINER,14,.076,.003)
    s.joint+=1
    s.label='Sabatons'
    panel(s,[at(*p) for p in ((-.03,.076,-.175),(.03,.076,-.175),(.051,.092,-.128),(.05,.119,-.075),
           (0,.146,-.05),(-.05,.119,-.075),(-.051,.092,-.128))],(0,1,-.28),shale,CERAMIC,.017,.002,.003)
    for k in range(2):
        s.box(at(0,.141+k*.018,-.054+k*.014),(.107,.013,.039),web,.003,LINER,rx=-.53)
    s.layer=0
    s.label=''
