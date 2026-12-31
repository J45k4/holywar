"""Rain Spire: lacquer, rain capes and the two blades. Metres, facing +Z."""
from math import cos, sin, sqrt, pi
from pathlib import Path

from mesh import add, sub, mul, cross, unit
from shapes import Shapes
from armour import bracer

# Material slots shared with guard_fragment.flex.
CLOTH, PLATE, PLEAT, TRIM, STEEL, EYE, SKIN, IVORY, HIDE, INK = range(10)
coat, lining, black = 0x242931, 0x15191D, 0x101419
iron, edge, silver = 0x323A44, 0x647078, 0xA6ACB0
bronze, brass, leather = 0x665342, 0xB08C61, 0x342E2B
tau = 2*pi


def between(a, b, t):
    return add(a, mul(sub(b, a), t))


def ribs(s, pts, r, color=edge, mat=TRIM, count=5):
    for a, b in zip(pts, pts[1:]):
        s.tube(a, b, r, color, mat, count)


def sheet(s, rows, color, mat, smooth=.56):
    # Cut cloth panels, strips of laced armour and punched eye slits.
    n = len(rows[0])
    faces = []
    for row in range(len(rows) - 1):
        for i in range(n - 1):
            k = i + row*n
            faces += [(k, k+1, k+n), (k+n, k+1, k+1+n)]
    s.solid([v for row in rows for v in row], faces, color, mat, s.joint, smooth)


def cone(s, detail):
    # The cap overhangs the collar. Alternate the raised, folded panels
    # and keep the rim slightly tilted so the eyes can read in silhouette.
    s.joint = 1
    n = 48 if detail else 14

    def pt(i, r, h):
        a = i*tau/n
        return r*sin(a), h+r*(.036*cos(a)-.038*sin(a)), .009+r*cos(a)

    def ring(r, h):
        return [pt(i, r, h) for i in range(n)]

    s.loft([ring(.012, 1.736), ring(.285, 1.725), ring(.292, 1.735),
            ring(.108, 1.841), ring(.028, 1.891), ring(.008, 1.896)], coat, PLATE, .98)
    if not detail:
        return
    s.loft([ring(.288, 1.728), ring(.294, 1.729), ring(.295, 1.736),
            ring(.291, 1.738)], edge, TRIM, .88, False)
    for i in range(0, n, 3):
        ribs(s, [pt(i,.29,1.738), pt(i,.109,1.845), pt(i,.015,1.898)], .0032)
        s.ell(pt(i,.292,1.735), (.004,.004,.004), brass, TRIM, 6, 3)
        ribs(s, [pt(i,.283,1.725), pt(i,.08,1.73)], .0028, bronze, TRIM)
    for r, h in ((.203,1.788),(.105,1.844),(.031,1.892)):
        s.loft([ring(r+.002,h-.002),ring(r,h+.002)], bronze, TRIM, .90, False)
    s.tube((0,1.886,.009), (0,1.902,.009), .015, edge, TRIM, 10, .007)


def mask(s):
    # A cowl behind the face and an angular, fluted half-mask.
    s.joint = 1
    s.ell((0,1.638,.012),(.108,.151,.117),lining,PLEAT,20,12)
    s.ell((0,1.671,.070),(.093,.069,.073),0x6E503D,SKIN,22,12)
    s.section([(0,1.436,.033,.091,.094),(0,1.49,.051,.081,.099),
               (0,1.564,.056,.081,.111),(0,1.619,.057,.091,.094)],
              black, PLEAT,18)
    for d in (-1, 1):
        def mask_pt(t, k):
            return (d*(.005+t*(.065+k*.026)), 1.514+.133*k+.049*t*t-.024*k*sin(t*pi),
                    .165-.077*t**1.5-.016*(1-k))
        rows = [[mask_pt(i/7, k/5) for i in range(8)] for k in range(6)]
        sheet(s, rows, coat, PLATE)
        ribs(s, rows[-1], .003, edge)
        ribs(s, [row[0] for row in rows], .0024, bronze)
        for k in range(1, 5):
            ribs(s, [add(p,(0,0,.001)) for p in rows[k][1:]], .0018, iron)
        ribs(s, [(d*.077,1.634,.112),(d*.083,1.686,.104),(d*.066,1.733,.119)],
             .012, lining, HIDE, 8)
        # Recessed eyes with lids, iris, brows and a pinpoint sky reflection.
        x = d*.037
        s.ell((x,1.67,.130), (.035,.014,.010), black, INK)
        s.ell((x,1.667,.137), (.021,.007,.006), 0xBBA793, SKIN)
        s.ell((x,1.667,.142), (.007,.007,.003), 0x39271C, EYE)
        s.ell((x-d*.001,1.667,.144), (.0038,.005,.002), black, INK, 8, 4)
        s.ell((x-.002,1.67,.146), (.0015,.0015,.001), 0xE2E9E7, EYE, 6, 3)
        for side in (-1, 1):
            ribs(s, [(x-d*.023,1.664,.139),(x,1.667+side*.007,.144),
                     (x+d*.023,1.669,.137)], .0025, 0x33231E, SKIN)
        ribs(s, [(d*.009,1.677,.144),(d*.049,1.69,.136),(d*.07,1.69,.122)], .008, black, INK)
    s.tube((0,1.55,.157),(0,1.654,.159),.005,bronze,TRIM,6,.002)


def torso(s, detail):
    s.joint = 0
    s.section([(0,.808,0,.202,.139),(0,1.017,0,.17,.12),
               (0,1.28,0,.222,.149),(0,1.425,0,.243,.132),
               (0,1.497,.01,.119,.101),(0,1.548,.02,.098,.101)],
              coat, PLEAT, 20 if detail else 8)
    s.section([(0,.933,0,.189,.151),(0,1.017,0,.179,.141)], black,HIDE,16 if detail else 8)
    if not detail:
        return
    # Lamellar cuirass. Curved lower edges are cut into a low central
    # chevron. The two sides of the chest overlap under the baldric.
    for layer in range(5):
        h = 1.005+layer*.074
        rx = .177+layer*.012
        rz = .146+layer*.007
        rows = []
        for v in (0., .13, 1.):
            band = []
            for i in range(25):
                a = (i-12)*.131
                lift = (1-abs(sin(a))) * (.069 if layer>1 else .043)
                band.append(((rx+.008*v)*sin(a), h+lift+.083*v, (rz+.009*(1-v))*cos(a)))
            rows.append(band)
        sheet(s,rows,0x2B3038 if layer%2 else coat,PLEAT)
        ribs(s,rows[0],.0032,edge if layer==3 else bronze)
        ribs(s,rows[1],.0013,iron)
        for i in (4,20):
            s.ell(rows[0][i],(.005,.005,.005),brass,TRIM,6,3)
    for d in (-1,1):
        s.tube((d*.162,1.457,0),(d*.119,1.511,.044),.069,lining,CLOTH,12,.045)
        rows = []
        for k in range(13):
            t = k/12
            x = d*(.168-.337*t)
            y = 1.48-.287*t
            z = .08+.108*sin(t*pi)**.76+(.012 if d>0 else 0)
            rows.append([(x+a*d, y-a*1.25,z) for a in (-.023,0,.023)])
        sheet(s, rows, iron if d>0 else coat,HIDE)
        for i in (0,2):
            ribs(s, [r[i] for r in rows],.003,bronze)
    # Turned collar, throat guard and a small tarnished clasp.
    for k in range(3):
        rings = []
        for dh, dr in ((0,.009),(.043,0)):
            rings.append([((.137+dr+(.018-.009*k))*sin(i*tau/28),
                           1.463+k*.026+dh-.066*cos(i*tau/28), .023+(.154+dr-.011*k)*cos(i*tau/28))
                          for i in range(28)])
        s.loft(rings,lining,PLEAT,.74,False)
        ribs(s,rings[0]+rings[0][:1],.003,bronze if k==1 else iron)
    s.box((0,.975,.155),(.102,.063,.022),bronze,.007,TRIM)
    s.box((0,.975,.166),(.074,.042,.019),black,.005,HIDE)
    s.box((0,.975,.178),(.027,.027,.008),brass,.003,TRIM,rz=.785)
    for i in range(-5,6):
        if not i:
            continue
        a=i*.269
        s.box((.185*sin(a),.971,.149*cos(a)),(.023,.084,.013),leather,.003,HIDE,ry=a)
        s.ell((.195*sin(a),.982,.158*cos(a)),(.004,.004,.004),brass,TRIM,6,3)
    for d in (-1,1):
        s.box((d*.181,.889,.095),(.064,.12,.046),leather,.006,HIDE,ry=d*.88)
        s.box((d*.191,.909,.109),(.071,.058,.025),coat,.005,HIDE,ry=d*.88)
        s.ell((d*.202,.899,.119),(.006,.006,.006),bronze,TRIM,6,4)

def cape(s, detail):
    # Split the hem into separate weighted cloth panels. The boots and
    # plated shins remain visible through the long vents on the front.
    n = 16 if detail else 8
    for j in range(n):
        a = (j+.5)*tau/n
        s.joint = 6+j%6
        depth = .34 if cos(a)>.83 else .23
        length = depth+.063*sin(a*7)+.043*cos(a*3)
        rows = []
        steps = 7 if detail else 3
        for k in (range(6) if detail else (0,3,5)):
            t=k/5
            row=[]
            for i in range(steps):
                f = i/(steps-1)
                b = a+(f-.5)*(1.07-.113*t)*tau/n+.043*sin(1.7*a+4*t)
                pleat = t*(.011*cos(2*pi*f)+.008*sin(b*45+t*2))
                rad = .189+t*.13+pleat
                drag = -.117*t*t+.06*t*sin(a)
                z = (.159+.151*t+pleat)*cos(b)+drag
                if cos(a)>.82:
                    z += .083*t
                hem=length+.028*cos(7*f+j)+.011*sin(49*f+j)
                row.append((rad*sin(b),.964-t*(.964-hem),z))
            rows.append(row)
        sheet(s, rows, [lining,coat,0x1C2127,0x2C3033][j%4], PLEAT)
        if detail:
            ribs(s,[r[0] for r in rows],.002,0x41434A,HIDE)
            if j%3==0:
                x,y,z=rows[-1][-1]
                s.tube((x,y,z),(x+.002,y-.076,z-.023),.004,coat,PLEAT,5,.001)
    if not detail:
        return
    s.joint=6
    for j in range(3):
        h=.875-j*.08
        rows=[[(.126*i,h+abs(i)*.089+dy,.183+j*.022-.03*i*i+(.017 if dy==0 else 0))
               for i in (-1,-.5,0,.5,1)] for dy in (0,.091)]
        sheet(s,rows,iron if j==0 else coat,PLATE)
        ribs(s,rows[0],.0035,edge if j==0 else bronze)
    for j in range(6):
        x=(j-2.5)*.032
        s.box((x,.68,.197),(.027,.43+.082*sin(j*4),.012),lining,.002,PLEAT,rx=-.17,rz=-x*.22)


def leg(s,d,detail):
    s.joint=4 if d<0 else 5
    x=.169*d
    z=.055 if d<0 else -.054
    s.section([(x,.10,z,.066,.082),(x,.29,z,.072,.089),(x,.512,z,.085,.081),
               (x*.74,.70,0,.096,.095),(x*.59,.941,0,.129,.117)],lining,CLOTH,12 if detail else 6)
    s.section([(x,.012,z+.046,.086,.16),(x,.094,z+.055,.079,.151),
               (x,.157,z,.071,.091)],black,HIDE,12 if detail else 6)
    if not detail:
        return
    s.section([(x,0,z+.045,.089,.16),(x,.034,z+.045,.087,.164)],0x181B20,HIDE,16)
    s.ell((x,.084,z+.121),(.076,.053,.089),iron,PLATE)
    s.ell((x,.52,z+.052),(.087,.117,.052),iron,PLATE)
    for i in range(6):
        h=.132+i*.054
        r=.07+i*.003
        s.tube((x,h,z),(x,h+.07,z),r,iron if i%2==0 else coat,PLATE,12,r+.007,.004)
        s.tube((x,h,z),(x,h+.007,z),r+.004,bronze,TRIM,12)
        s.ell((x,h+.013,z+r+.005),(.005,.005,.005),edge,TRIM,6,3)


def edged(s, a, direction, width, length, color, mat, curve=0, detail=True):
    # A double bevel runs along the entire blade with independent edge,
    # spine and flat faces. The ivory blade curves towards the point.
    w=unit(direction)
    u=unit(cross((0,0,1) if abs(w[2])<.7 else (1,0,0),w))
    v=cross(w,u)
    def pt(t,x,y):
        center=add(a,mul(w,t*length))
        return add(center,add(mul(u,x*width-curve*t*t),mul(v,y*width)))
    levels = [(0,.79),(.065,1),(.34,.85),(.6,.58),(.85,.28),(1,.013)] if curve else [(0,1),(.91,.83),(1,.026)]
    sides = [(1,0),(.71,.21),(0,.31),(-.74,.19),(-1,0),(-.73,-.17),(0,-.32),(.68,-.21)]
    rings=[[pt(t,x*r,y*r) for x,y in sides] for t,r in levels]
    s.loft(rings,color,mat,.997)
    if detail:
        for i in (0,4):
            ribs(s,[row[i] for row in rings], .0015,0xE2DFD3 if curve else 0xD5DFE6,STEEL,4)
        if curve:
            for t in (.037,.055,.116,.127,.134):
                w1=.82+.17*t
                belt=[pt(t,x*w1,y*1.08) for x,y in sides]
                ribs(s,belt+[belt[0]],.00042,0x9E815F,TRIM,4)
        else:
            ribs(s,[pt(.03,0,.327),pt(.89,0,.278)], .00135,edge,TRIM,5)


def arm(s,d,detail):
    upper=2 if d<0 else 3
    forearm=12 if d<0 else 13
    s.joint=upper
    shoulder=(d*.212,1.399,0)
    elbow=(d*.288,1.124,.016)
    fist=(d*.34,.881,.128 if d<0 else .081)
    n=12 if detail else 6
    s.tube(shoulder,elbow,.092,coat,CLOTH,n,.071)
    s.joint=forearm
    s.tube(elbow,fist,.079,lining,HIDE,n,.051)
    s.ell(fist,(.058,.083,.061),black,HIDE,n,6 if detail else 3)
    s.joint=upper
    s.ell(shoulder,(.111,.107,.116),iron,PLATE,n,7 if detail else 3)
    if detail:
        s.ell(elbow,(.079,.077,.081),lining,CLOTH)
        for i in range(5):
            # One curved plate rides over the lip of the next one.
            cx=d*(.248+.011*i)
            cy=1.392-i*.046
            rows=[]
            for k in range(3):
                row=[]
                for j in range(13):
                    a=(j-6)*.297
                    r=.115+.01*(2-k)-.004*i
                    row.append((cx+d*r*cos(a),cy+.032*k-.046*cos(a),r*sin(a)))
                rows.append(row)
            sheet(s,rows,0x3B434D if i==0 else iron,PLATE)
            ribs(s,rows[0],.0036,edge)
            for j in (3,9):
                s.ell(rows[0][j],(.005,.005,.005),brass,TRIM,6,3)
        s.joint=forearm
        for i in range(6):
            a=between(fist,elbow,.13+i*.129)
            b=between(fist,elbow,.269+i*.129)
            r=.059+i*.0048
            s.tube(a,b,r,coat if i%2 else iron,PLATE,12,r+.006,.003)
            s.tube(a,between(a,b,.12),r+.002,bronze,TRIM,12)
        for i in range(4):
            x,y,z=fist
            s.ell((x-d*.014,y+.032-i*.023,z+.042),(.049,.016,.026),coat,HIDE,9,5,0,-.2)
        s.ell(add(fist,(-d*.034,.04,.034)),(.022,.044,.024),leather,HIDE,9,5,.23)
    if d>0:
        return
    s.joint=14  # Sword pivots in the closed hand.
    aim=unit((-.605,-.737,.342))
    base=add(fist,mul(aim,.123))
    end=add(fist,mul(aim,-.199))
    s.tube(end,base,.018,black,HIDE,n)
    s.tube(add(base,mul(aim,-.014)),base,.061,bronze,TRIM,n,.053)
    if detail:
        for i in range(13):
            p=between(end,base,i/13)
            s.tube(p,add(p,mul(aim,.007)),.02,iron,TRIM,10)
        s.tube(end,add(end,mul(aim,.03)),.024,brass,TRIM,12,.022,.005)
        s.tube(base,add(base,mul(aim,.046)),.024,edge,TRIM,10,.017)
    edged(s,base,aim,.021,.762,silver,STEEL,detail=detail)


def build_guard(detail):
    s=Shapes()
    cone(s,detail)
    if detail:
        mask(s)
    else:
        s.section([(0,1.445,0,.092,.084),(0,1.602,.015,.1,.132),
                   (0,1.741,0,.11,.115)],lining,PLEAT,8)
    torso(s,detail)
    cape(s,detail)
    for side in (-1,1):
        leg(s,side,detail)
        arm(s,side,detail)
    s.write(Path('assets/warden.mesh' if detail else 'assets/rank.mesh'))

def distant_guard():
    """Low-cost, closed silhouettes for guards beyond 47.5 m."""
    s=Shapes()
    # Broad iron brim, pitched crown, hood and the angular plate at
    # either shoulder. Keep the same pivots as the closer meshes.
    s.joint=1
    s.section([(0,1.708,.009,.303,.303),(0,1.746,.009,.305,.305),
               (0,1.903,.009,.018,.018)],edge,PLATE,8)
    s.tube((0,1.431,0),(0,1.733,.024),.122,black,PLEAT,5,.138)
    s.joint=0
    s.section([(0,.79,0,.218,.14),(0,1.39,0,.282,.15),
               (0,1.52,0,.153,.102)],coat,PLEAT,6)
    s.joint=6
    s.section([(0,.274,0,.308,.21),(0,.96,0,.212,.147)],lining,CLOTH,6)
    for d in (-1,1):
        s.joint=4 if d<0 else 5
        s.tube((.169*d,.012,-d*.055),(.12*d,.61,0),.09,black,HIDE,4,.101)
        s.joint=2 if d<0 else 3
        s.section([(.34*d,.835,.115,.069,.061),(.243*d,1.374,.012,.116,.107),
                   (.204*d,1.498,0,.093,.092)],iron,PLATE,5)
    s.joint=14
    s.tube((-.312,.92,.116),(-.89,.215,.425),.022,silver,STEEL,3,.007)
    s.write(Path("assets/host.mesh"))


def standard():
    """A split silk banner lashed to a shouldered bronze-tipped pole."""
    s=Shapes()
    pole=(.244,0,-.196)
    def at(x,y,z=0):
        return add(pole,(x,y,z))
    s.tube(at(0,.66),at(0,5.83),.032,iron,PLATE,8,.026)
    s.tube(at(-.76,5.67),at(.76,5.67),.024,bronze,TRIM,8)
    for side in (-1,1):
        s.tube(at(.67*side,5.67),at(.82*side,5.67),.055,brass,TRIM,8,.008)
        s.tube(at(0,5.8),at(.109*side,6.001),.032,brass,TRIM,6)
        s.tube(at(.109*side,6.001),at(0,6.30),.032,brass,TRIM,6,.007)
    for y in (1.07,1.43,5.54,5.78):
        s.tube(at(0,y),at(0,y+.078),.05,brass,TRIM,8)
    # Each tail has its own centre seam, so the bottom slit opens
    # under wind load. The top vertices never leave the crossbar.
    for side in (-1,1):
        s.joint=1 if side<0 else 2
        rows=[]
        for j in range(25):
            t=j/24
            row=[]
            for i in range(9):
                f=i/8
                hem=.48*(1-f)**2+.13*sin(i*1.35)**4
                row.append(at(side*(.636*f+.066*t**7),5.65-3.20*t+hem*t**7,.039))
            rows.append(row)
        sheet(s,rows,0x852D25,CLOTH)
        s.joint=3
        rows=[[at(side*(.613+.086*q),5.67-2.27*j/27,-.015) for q in (0,1)] for j in range(28)]
        sheet(s,rows,0x29232A,CLOTH)
    s.write(Path("assets/standard.mesh"))


def knife():
    # The origin sits in the palm. Both the squad's articulated hand and
    # the player's viewmodel carry this blade, with separate animations.
    s=Shapes()
    axis=unit((-.575,.092,-.813))
    base=mul(axis,.092)
    s.tube(mul(axis,-.112),base,.017,black,HIDE,16,.019)
    for i in range(-10,9):
        s.tube(mul(axis,i*.01),mul(axis,i*.01+.006),.019,leather,HIDE,14,.0195,.001)
    s.tube(mul(axis,-.124),mul(axis,-.103),.024,iron,PLATE,16,.022,.003)
    s.tube(mul(axis,.07),base,.031,bronze,TRIM,16,.037,.002)
    s.tube(mul(axis,.076),mul(axis,.083),.039,iron,PLATE,16,.039,.001)
    edged(s,base,axis,.028,.245,0xF5E3BC,IVORY,.043)
    s.write(Path('assets/knife.mesh'))


def gauntlet(out=Path('assets')):
    s=Shapes()
    # Wet layered field glove. The heel of the palm wraps behind the
    # handle. Construct each curl between the guard and the pommel.
    wrist=(.066,-.013,.022)
    cuff=(.122,-.04,.086)
    elbow=(.331,-.182,.295)
    s.tube(wrist,cuff,.056,coat,HIDE,22,.074,.009)
    s.tube(cuff,elbow,.078,lining,CLOTH,22,.11,.015)
    s.ell((.025,.002,-.009),(.066,.06,.073),black,HIDE,22,12,tilt=.28)
    s.ell((.034,.029,-.006),(.06,.046,.069),coat,HIDE,18,11,lean=.055)
    for i in range(4):
        p=(-.022+i*.016,.021-i*.005,-.032+i*.03)
        q=add(p,(-.025,.004,.014))
        r=add(q,(-.002,-.037,.005))
        t=add(r,(.025,-.019,-.008))
        s.ell(p,(.031,.026,.025),coat,HIDE,13,9,.17)
        for a,b in ((p,q),(q,r),(r,t)):
            s.tube(a,b,.016,black,HIDE,12,.015,.003)
            s.ell(b,(.016,.016,.018),lining,HIDE,10,6)
        for j in range(3):
            s.ell(add(q,(-.008,-.006*j,.005)),(.011,.002,.013),iron,HIDE,8,4)
        s.ell(add(p,(.009,.019,.001)),(.021,.013,.018),iron,PLATE,12,7,.14)
        ribs(s,[add(p,(.002,.021,-.014)),add(p,(.012,.025,-.011)),
                add(p,(.031,.026,-.008))], .00135,edge,HIDE)
    s.ell((.017,-.012,-.037),(.044,.045,.045),coat,HIDE,16,8)
    s.tube((.015,-.029,-.013),(-.04,-.032,.022),.025,coat,HIDE,14,.019,.007)
    s.ell((-.038,-.029,.025),(.022,.02,.025),lining,HIDE,12,8)
    ribs(s,[(-.051,-.039,.021),(-.033,-.048,.035),(-.018,-.042,.029)],.0018,leather,HIDE)
    s.box((.034,.068,.001),(.066,.012,.072),iron,.009,HIDE,ry=-.5,rz=-.2)
    for i in range(4):
        s.box((.024+i*.007,.075-i*.001,-.017+i*.013),(.055,.007,.008),lining,.002,PLATE,ry=-.5,rz=-.2)
    for j in range(12):
        t=j/12
        a=between(wrist,elbow,t)
        b=between(wrist,elbow,t+.129)
        r=.064+.047*t+.004*sin(j*9)
        s.tube(a,b,r,coat if j%2 else 0x1B212A,CLOTH,18,r+.009,.01)
    for t in (.04,.105,.27,.39):
        r=.073+t*.04
        s.tube(between(wrist,elbow,t),between(wrist,elbow,t+.065),r,black,HIDE,22,r+.003,.005)
        s.tube(between(wrist,elbow,t+.013),between(wrist,elbow,t+.019),r+.002,iron,TRIM,22)
    bracer(s,wrist,elbow,.077,.045)
    s.box((.104,.035,.086),(.085,.044,.077),lining,.01,PLATE,ry=-.71,rz=-.35)
    s.box((.106,.054,.084),(.061,.015,.061),iron,.005,PLATE,ry=-.71,rz=-.35)
    s.write(out/'gauntlet.mesh')


if __name__ == '__main__':
    build_guard(True)
    build_guard(False)
    distant_guard()
    standard()
    knife()
    gauntlet()
