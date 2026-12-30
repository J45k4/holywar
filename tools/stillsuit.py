"""Fremen patrol suit. A separate outfit cut to the common infantry rig.

The flexible parts follow the spine, the upper arms or the head. Sculpt the
folds and the negative space in the cowl in 3D so the rim is visible from
behind and below. Distances are metres, facing -Z.
"""
from math import cos, sin, pi
from mesh import add, sub, mul, unit, dot, cross
from armour import (between, panel, cord, ring, tau, DESERT, HOOD, MASK,
                    SCARF, STILL, HOSE, BUCKLE, PLUG, LINER, EDGE)

suit, leather, seal, pump = 0x484644, 0x4E433A, 0x1B1F20, 0x282A29
rib, welt, shell, stud = 0x716C62, 0x5E584E, 0x615F59, 0x948674
linen, hem, shadow, sun = 0x917A5D, 0x9E8767, 0x705D4B, 0xAD9470


def torso(s):
    """Two banks of cooling ribs joined to the breast and kidney collectors."""
    s.layer=DESERT
    s.joint=0
    s.label='Breast pump'
    b,t,e=s.box,s.tube,s.ell
    e((0,1.22,-.121),(.095,.186,.051),suit,STILL,16,9)
    panel(s,[(-.048,1.37,-.177),(.048,1.37,-.177),(.028,1.274,-.182),
             (0,1.254,-.185),(-.028,1.274,-.182)],(0,0,-1),welt,STILL,.018,.004)
    b((0,1.31,-.183),(.032,.067,.013),seal,.006,HOSE)
    for k in range(5):
        b((0,1.286+.011*k,-.192),(.021,.006,.007),rib,.001,STILL)
    for side in (-1,1):
        def at(x,y,z):
            return side*x,y,z
        s.label='Vent panel'
        e(at(.105,1.319,-.111),(.102,.104,.055),pump,STILL,16,10,.03,side*-.07)
        e(at(.105,1.283,-.129),(.092,.048,.039),suit,STILL,16,9,.03,side*-.2)
        for k in range(7):
            y=1.301+.015*k
            f=k/6
            inside=.045+.024*f
            outside=.191-.038*f*f
            path=[at(inside,y,-.169+.004*f),at(.106,y+.001,-.181+.01*f*f),
                  at(outside,y-.003,-.149+.004*f)]
            cord(s,path,.0078,rib,STILL,9)
        # Type-specific curved hoses form the edge of each ribbed inset.
        path=[at(.015,1.247,-.18),at(.036,1.265,-.181),at(.046,1.321,-.181),
              at(.049,1.362,-.178),at(.083,1.408,-.159),at(.142,1.453,-.113)]
        cord(s,path,.010,seal,HOSE,9)
        for i in (0,3):
            t(between(path[i],path[i+1],.3),between(path[i],path[i+1],.6),.012,stud,BUCKLE,10)
        panel(s,[at(*p) for p in ((.046,1.3,-.175),(.123,1.294,-.18),(.197,1.31,-.139),
              (.202,1.273,-.12),(.153,1.234,-.129),(.055,1.225,-.167))],
              (side*.2,-.12,-1),suit,STILL,.022,.005,.009)
        # Stacked diagonal bellows along the flank, recessed black channels.
        s.label='Bellows'
        for k in range(3):
            y=1.211-.046*k
            z=-.158+.008*k
            panel(s,[at(*p) for p in ((.049,y-.037,z),(.125,y+.026,z+.028),
                     (.188,y+.049,-.071),(.175,y+.012,-.066),(.068,y-.072,z+.006))],
                  (side*.43,0,-1),suit,STILL,.018,.003,.004)
            cord(s,[at(.083,y-.024,z-.003),at(.126,y+.008,z+.018)],.006,seal,HOSE)
            cord(s,[at(.142,y+.022,z+.034),at(.168,y+.035,-.086)],.004,welt,STILL)
        # Hip collectors sit on the flanks so the arms clear the clips.
        s.label='Catchpocket'
        for j in range(3):
            t(at(.066+.013*j,.988,-.138),at(.152+.009*j,1.08,-.095),
              .012,pump,HOSE,8)
        e(at(.143,1.022,-.078),(.043,.061,.043),shell,STILL,12,8,.09,side*.26)
        b(at(.128,1.037,-.126),(.058,.034,.024),leather,.007,STILL,ry=-.5*side,rz=side*.58)
        b(at(.126,1.039,-.14),(.028,.017,.007),stud,.002,BUCKLE,ry=-.5*side,rz=side*.58)
        e(at(.161,.971,.016),(.037,.081,.082),leather,STILL,14,9)
        for k in range(4):
            t(at(.167,.94+k*.023,-.067),at(.176,.946+k*.023,.086),.009,pump,HOSE,8)
        cord(s,[at(.173,1.224,-.074),at(.187,1.181,-.026),at(.18,1.096,-.009),
                at(.165,1.064,-.048)],.012,seal,HOSE,9)
    s.label='Abdominal shield'
    for k in range(4):
        y=1.215-k*.046
        r=.064-.005*k
        z=-.18+k*.008
        b((0,y,z+.01),(2*r,.052,.034),pump,.012,STILL)
        b((0,y+.004,z-.007),(r*1.76,.029,.012),suit,.006,STILL)
    panel(s,[(-.046,1.033,-.157),(.046,1.033,-.157),(.104,.976,-.114),
           (.074,.896,-.108),(0,.876,-.13),(-.074,.896,-.108),(-.104,.976,-.114)],
           (0,-.12,-1),shell,STILL,.021,.005,.005)
    back(s)
    s.layer=0
    s.label=''


def back(s):
    s.joint=13
    s.label='Spine manifold'
    e,b,t=s.ell,s.box,s.tube
    e((0,1.279,.115),(.197,.211,.078),seal,STILL,18,10)
    panel(s,[(-.071,1.455,.171),(-.043,1.301,.21),(-.049,1.205,.195),
          (0,1.182,.192),(.049,1.205,.195),(.043,1.301,.21),(.071,1.455,.171)],
          (0,0,1),shell,STILL,.018,.003,.005)
    for k in range(6):
        x=(k-2.5)*.021
        t((x,1.048,.119),(x,1.224,.178),.01,pump if k%2 else welt,HOSE,9)
    for side in (-1,1):
        def at(x,y,z):
            return side*x,y,z
        for k in range(7):
            x=.052+k*.014
            t(at(x,1.298,.197-.006*k),at(x+.044,1.394-.011*k,.164-.006*k),.009,rib,STILL,8)
        panel(s,[at(*p) for p in ((.028,1.316,.198),(.18,1.277,.121),(.193,1.205,.082),
             (.155,1.151,.115),(.051,1.219,.194))],(side*.42,0,1),suit,STILL,.015,.003,.004)
        for k in range(2):
            cord(s,[at(.073,1.274-.036*k,.19),at(.138,1.237-.036*k,.153)],.006,seal,HOSE)
        cord(s,[at(.139,1.438,.122),at(.112,1.413,.152),at(.06,1.37,.19),
                at(.051,1.323,.199),at(.063,1.3,.192)],.009,seal,HOSE,9)
        # Twin low slung water reservoirs leave the back readable in silhouette.
        s.label='Condensate bladder'
        e(at(.127,1.054,.114),(.062,.103,.057),leather,STILL,14,9,-.08,side*.24)
        for k in range(2):
            b(at(.119,1.024+.043*k,.168),(.119,.027,.02),seal,.006,HOSE,ry=side*.55)
        b(at(.121,1.047,.186),(.034,.091,.012),welt,.003,STILL,ry=side*.55)
        hose=[at(.155,1.094,.144),at(.177,1.145,.136),at(.185,1.221,.115),at(.193,1.298,.074)]
        cord(s,hose,.011,seal,HOSE,9)
        t(hose[0],between(*hose[:2],.37),.014,stud,BUCKLE,10)
    b((0,1.03,.151),(.156,.051,.035),suit,.009,STILL)
    b((0,1.032,.171),(.094,.036,.012),pump,.004,HOSE)
    for k in range(3):
        b((.023*(k-1),1.032,.18),(.01,.027,.009),stud,.001,BUCKLE)

def folds(s, profile, colour, material, count=36):
    """Sweep a folded band around the neck. Each section is closed inside."""
    n=14 if s.distant else count
    loops=[[row(i*tau/n) for i in range(n)] for row in profile]
    s.loft(loops+[loops[0]],colour,material,.69,False)


def mantle(s):
    s.joint=0
    s.layer=DESERT
    s.label='Mantle'
    # Low loop spanning both shoulders, two folds catching on the left
    # clavicle, then the narrow turn just below the jaw.
    for i,(w,d,h,drop,rise,angle,colour) in enumerate((
        (.232,.193,1.445,.114,.068,.27,shadow),
        (.217,.191,1.464,.109,.055,.34,linen),
        (.192,.179,1.487,.097,.06,-.29,hem),
        (.169,.161,1.505,.057,.055,-.11,linen),
        (.144,.154,1.525,.052,.059,.19,shadow))):
        def row(f,extra):
            def point(a):
                front=max(0.,sin(a))
                side=cos(a)
                billow=.006*cos(7*a+.78*i+f)+.0027*cos(12*a-f)+.0021*sin(a*22+i)
                x=.009*i/4+(w+extra-.033*f+billow)*side
                y=h+f*rise-drop*front**2.5+.018*cos(a*3+2.6*i+f*.42)+angle*side*.108
                z=-.007-(d+extra+.014*front-.017*f+billow)*sin(a)
                return x,y,z
            return point
        folds(s,[row(f,r) for f,r in ((0,-.011),(.05,-.005),(.26,.003),(.6,.006),
              (.89,.003),(1,-.002),(.98,-.015),(.31,-.023))],colour,SCARF)
    # A split tail with a rolled edge. Form the folds down the sloping
    # back, clear of the elbow and the loop of the slung weapon.
    s.joint=13
    s.label='Scarf tail'
    for k in range(2):
        levels=[(.761,.195,.156,.064),(.861,.162,.172,.095),(.967,.127,.168,.113),
                (1.078,.124,.188,.104),(1.188,.12,.194,.11),(1.311,.116,.216,.127),
                (1.423,.092,.183,.156),(1.502,.076,.109,.138),(1.549,.054,.084,.093)]
        sections=[]
        n=8 if s.distant else 22
        for i,(y,x,z,w) in enumerate(levels):
            path=[]
            for j in range(n):
                f=j/(n-1)
                u=f*2-1
                a=(u+.08*i)*pi
                wave=.012*sin(a*2.7+.51*k+.13*i)+.009*cos(a*4.09+.5*i)
                h=y+.022*k+.143*k*(1-i/8)+(.101*u+.027*cos(a*3))*(1-i/8)**4
                path.append((x+w*u-.029*k+.006*sin(a*.5+i*.3),h,
                         z+.016*k+wave+.028-.043*u-.048*u*u))
            sections.append(path+[add(v,(0,.001,-.009)) for v in reversed(path)])
        s.loft(sections,linen if k else shadow,SCARF,.61)
    s.layer=0
    s.label=''


def head(s):
    s.layer=DESERT
    s.joint=1
    s.label='Headscarf'
    # The opening runs up from behind the ears to the forehead. The
    # fabric returns below the brow to leave a hollow hood with a lip.
    def band(t,extra):
        def point(a):
            f=max(0.,sin(a))
            u=cos(a)
            ripple=(.0037*sin(6*a+.32*t)+.0026*cos(14*a+.9*t)+.0021*cos(9*a+3*t))*(1.-t)
            fade=cos(pi*.4999*t)**.478
            radial=fade*(1.-.042*t+.083*sin(3*t))
            y0=1.485+.233*f**.81+.034*abs(u)+.014*u
            y=y0+(1.796-y0)*t+.005*sin(4*a+2*t)*(1-t)
            x=(.121+.007*(1.-t)+ripple+extra)*radial*u
            z=(.138+.026*max(0.,-sin(a))+.013*(1.-t)+extra+ripple)*(-sin(a))*radial-.024+.009*t
            z+=.051*f*t*(1.-t)+.015*f
            return x,y,z
        return point
    folds(s,[band(t,r) for t,r in ((0,-.008),(.008,-.003),(.022,.003),
          (.072,.005),(.127,.003),(.19,-.003),(.33,.002),(.47,.004),
          (.65,.001),(.78,0),(.9,0),(.97,0),(1,0),(1,-.012),(.85,-.016),
          (.4,-.014),(.14,-.013),(.03,-.014))],linen,HOOD,44)
    s.ell((0,1.793,-.015),(.017,.004,.018),linen,HOOD,14,5)
    if not s.distant:
        for i in (0,1):
            t=.044 if not i else .296
            path=[band(t,.0055-.002*i)(pi*j/20) for j in range(21)]
            cord(s,path,.0024,hem if not i else shadow,HOOD,6)
    # A short raised nasal seal and an asymmetrical return line. The line
    # follows the cheek to the ear, where the head meets the high collar.
    s.label='Nasal return'
    path=[(.003,1.61,-.147),(-.009,1.61,-.148),(-.022,1.614,-.14),
          (-.035,1.62,-.13),(-.056,1.62,-.114),(-.077,1.617,-.09),
          (-.088,1.605,-.071),(-.092,1.58,-.06),(-.091,1.544,-.045)]
    cord(s,path,.0031,seal,PLUG,9)
    s.tube((-.004,1.608,-.147),(.013,1.612,-.141),.0042,seal,PLUG,10,.003)
    s.tube((.01,1.611,-.142),(.012,1.619,-.143),.003,stud,PLUG,8)
    s.tube(path[5],between(path[5],path[6],.45),.0044,stud,PLUG,9)
    # The other head option wears a filter. The open eye line remains visible.
    s.label='Sand filter'
    s.ell((0,1.59,-.094),(.081,.068,.065),seal,MASK,18,10)
    for side in (-1,1):
        def at(x,y,z):
            return side*x,y,z
        panel(s,[at(*p) for p in ((0,1.647,-.15),(.028,1.627,-.148),(.077,1.632,-.114),
             (.086,1.579,-.077),(.059,1.541,-.094),(.006,1.524,-.142))],
             (.4*side,-.14,-1),shell,MASK,.013,.003,.012)
        for k in range(3):
            y=1.608-.012*k
            cord(s,[at(.014,y,-.161),at(.049,y-.012,-.139)],.0035,seal,MASK)
        s.tube(at(.06,1.576,-.116),at(.081,1.574,-.131),.02,pump,MASK,12,edge=.003)
        s.tube(at(.08,1.574,-.13),at(.085,1.573,-.134),.014,welt,MASK,12)
    s.layer=0
    s.label=''

def sleeve(s,shoulder,elbow,side):
    s.layer=DESERT
    s.label='Shoulder seal'
    def arm(f):
        return between(shoulder,elbow,f)
    t=s.tube
    s.ell(add(shoulder,(.011*side,.003,0)),(.087,.084,.085),suit,STILL,16,10)
    for start,end,r,r2,c in ((.07,.154,.089,.086,seal),(.122,.321,.089,.08,shell),
                           (.297,.362,.082,.08,pump),(.354,.582,.08,.07,suit)):
        t(arm(start),arm(end),r,c,STILL,14,r2,.006)
    s.label='Upper arm'
    for k in range(5):
        h=.59+k*.058
        t(arm(h),arm(h+.044),.07-.0014*k,welt if k%2 else pump,STILL,14,.068-.0014*k,.003)
    # A low-profile inset covers the upper arm along its long axis.
    for sign in (-1,1):
        a,b=add(arm(.229),(side*.072,.005,sign*.024)),add(arm(.567),(side*.063,.01,sign*.021))
        t(a,b,.017,seal,HOSE,9,.013,.004)
        t(between(a,b,.14),between(a,b,.85),.018,welt,STILL,9,.015,.002)
    s.label=''
    s.layer=0


def cuff(s,elbow,hand,side):
    s.layer=DESERT
    s.label='Forearm'
    def arm(f):
        return between(elbow,hand,f)
    t=s.tube
    for start,end,r,r2,c in ((.076,.164,.067,.065,seal),(.145,.461,.066,.059,shell),
                              (.425,.687,.061,.055,suit),(.66,.799,.054,.051,leather),
                              (.812,.912,.05,.046,pump)):
        t(arm(start),arm(end),r,c,STILL,14,r2,.007)
    for k in range(4):
        h=.668+.051*k
        t(arm(h),arm(h+.03),.056-.002*k,welt,STILL,14,.055-.002*k,.003)
    axis=unit(sub(hand,elbow))
    up=unit(cross(axis,(side,0,0)))
    out=unit(cross(up,axis))
    for k in (-1,0,1):
        p=add(arm(.19),add(mul(out,.06-.004*abs(k)),mul(up,.019*k)))
        q=add(arm(.597),add(mul(out,.053-.004*abs(k)),mul(up,.019*k)))
        t(p,q,.009,seal if k else rib,HOSE,9,.008,.003)
    s.label=''
    s.layer=0


def leg(s,x,side):
    s.layer=DESERT
    s.joint=2 if side<0 else 5
    def at(j,y,z):
        return x+side*j,y,z
    b,t,e=s.box,s.tube,s.ell
    s.label='Thigh'
    for i in range(6):
        a=at(-.079,.889-.019*i,-.083+.003*i)
        m=at(-.023,.848-.018*i,-.124+.005*i)
        end=at(.032,.834-.016*i,-.117+.005*i)
        cord(s,[a,m,end],.009,welt if i%2 else seal,STILL,9)
    panel(s,[at(*p) for p in ((.011,.86,-.136),(.072,.882,-.103),(.101,.81,-.062),
            (.084,.686,-.063),(.047,.614,-.078),(-.019,.65,-.097))],
          (side*.2,0,-1),suit,STILL,.018,.006,.007)
    e(at(.079,.78,-.016),(.032,.122,.061),shell,STILL,14,9,.06,side*.1)
    for i in range(3):
        cord(s,[at(.099,.841-.023*i,-.071),at(.106,.829-.023*i,-.02)],.007,seal,HOSE)
    for k in range(2):
        t(at(.021+.018*k,.681,-.111),at(.031+.018*k,.785,-.128),.009,
          seal if k==0 else welt,HOSE,9,.011,.003)
    s.joint+=1
    s.label='Knee'
    e(at(0,.524,-.091),(.066,.088,.037),welt,STILL,16,9)
    e(at(0,.524,-.106),(.055,.078,.032),pump,STILL,16,9)
    t(at(.069,.52,-.008),at(.095,.52,-.008),.047,shell,STILL,14,edge=.005)
    t(at(.094,.52,-.008),at(.092,.52,-.008),.031,seal,HOSE,12)
    s.label='Heel pump'
    for j in range(3):
        y=.374-.077*j
        sign=(-1)**j
        def strip(u,v):
            return at(u,y+v+sign*.49*u,-.102+.032*abs(u)/.079)
        pts=[strip(a,b) for a,b in ((-.074,.056),(.073,.048),(.067,-.048),
                                    (.025,-.068),(-.069,-.051))]
        panel(s,pts,(0,0,-1),suit if j%2 else shell,STILL,.019,.005,.009)
        cord(s,[strip(.07,.045),strip(0,.05),strip(-.074,.056)],.004,seal,HOSE)
    for side2 in (-1,1):
        pipe=[at(side2*.032,.16,.069),at(side2*.037,.27,.078),
              at(side2*.036,.393,.097),at(side2*.027,.445,.087)]
        cord(s,pipe,.01,seal,HOSE,9)
        t(pipe[1],between(pipe[1],pipe[2],.22),.013,welt,STILL,10,edge=.003)
    for h in (.138,.18,.259,.367):
        t(at(0,h,0),at(0,h+.016,0),.064 if h<.2 else .073,leather,STILL,12,edge=.004)
    s.joint+=1
    s.label='Spat'
    for k in range(4):
        b(at(0,.133-.011*k,-.054-.031*k),(.124-.012*k,.028,.046),suit,.011,STILL,rx=-.26)
    b(at(0,.067,.068),(.111,.062,.047),shell,.013,STILL)
    b(at(0,.069,.091),(.073,.037,.014),pump,.005,HOSE)
    s.layer=0
    s.label=''
