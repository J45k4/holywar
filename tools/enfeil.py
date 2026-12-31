"""Equipment fitted over the articulated PuppyCAD infantry lining.

Dimensions here are millimetres in the field bind pose. Closed pieces are
shared by the field and the landing bay. Only the two arm chains need to
be refitted for the different grip. A role is a selection of real parts
on that rig, so turns, shadows and detached pieces all use the same cut.
"""
from math import cos, sin, pi, tau

from armour import between, panel, sleeve_axes, HOUSE, WEAVE, CERAMIC
from kit_pose import SHOULDER, ELBOW, PALM
from mesh import add, sub, mul, unit, cross
from shapes import Shapes

# The desert set is not used in the Enfeil meshes. Its upper material
# values can select the role pieces without widening the vertex record.
IRON, CAP, BRASS, CLOTH, PLAIT, LOCK, TAIL, MARK, LEATHER, SCALE, TRIM = range(21, 32)
LEADER, VETERAN, RECRUIT, KESRA, RUKAN, IZEM, CUT = range(7)
iron, graphite, slate, edge = 0x585351, 0x302E2E, 0x474444, 0x817366
hide, web, seal, brass, copper = 0x443832, 0x343032, 0x222326, 0xB28D60, 0xB57549
linen, bone, wine = 0xCFBEA2, 0xE2CFAB, 0x863439


def refit(material, joint, cosine):
    """Replace outer shells, the turned neck seals and upper sleeve scales.
    Mount tags survive renaming and moving the occurrences in PuppyCAD."""
    if joint==0:
        return not (material==WEAVE and cosine<.7)
    if joint in (2,5):
        return material==HOUSE+CERAMIC
    return joint in (8,9,13) and material>=HOUSE


class Tailor(Shapes):
    def __init__(self, model, sleeves):
        self.model = model
        self.sleeves = sleeves or {}
        self.role = None

    def solid(self, verts, faces, col, mat, joint, cosine):
        verts = [mul(p, .001) for p in verts]
        if joint in self.sleeves:
            verts = [self.sleeves[joint](p) for p in verts]
        if self.role is not None:
            mat += 32*(self.role+1)
        if cosine==.994:
            cosine=.84  # smooth the broad faces, retain the folded edges
        self.model.solid(verts, faces, col, mat, joint, cosine)

    def pin(self, p, normal, radius=3, colour=brass):
        axis = mul(unit(normal), radius)
        self.tube(sub(p, axis), add(p, mul(axis,.36)), radius, colour, BRASS, 7, radius*.85)

    def sheet(self, points, normal, colour=iron, mat=IRON, depth=9, bevel=1.6, crown=3):
        panel(self, points, normal, colour, mat, depth, bevel, crown)

    def folded(self, rings, colour, mat, smooth):
        """Stitch bent sheets across their thickness, including the two ends.

        Each ring goes out on the top surface and returns on the underside.
        A triangle fan at either end would cut across the hollow underneath.
        """
        n=len(rings[0])
        points=[p for ring in rings for p in ring]
        end=len(points)-n
        faces=[]
        for i in range(end):
            j=i-i%n+(i+1)%n
            faces.extend(((i,j,i+n),(j,j+n,i+n)))
        for i in range(n//2-1):
            j=n-1-i
            faces.extend(((i,j,i+1),(j,j-1,i+1)))
            a,b=i+end,j+end
            faces.extend(((a,a+1,b),(b,a+1,b-1)))
        self.solid(points,faces,colour,mat,self.joint,smooth)

    def line(self, path, radius, colour, mat, count=6):
        """Continuous rounded piping, tapered locks and braided cords."""
        rings = []
        prev = (1,0,0) if abs(unit(sub(path[1],path[0]))[0])<.9 else (0,0,1)
        for i,p in enumerate(path):
            z = unit(sub(path[min(i+1,len(path)-1)],path[max(i-1,0)]))
            y = unit(cross(z,prev))
            x = prev = cross(y,z)
            r = radius(i/(len(path)-1)) if callable(radius) else radius
            rings.append([add(p, add(mul(x,r*cos(tau*j/count)),mul(y,r*sin(tau*j/count))))
                          for j in range(count)])
        self.loft(rings, colour, mat, .42)

    def panel_band(self, path, width, colour=web, mat=LEATHER, thick=5, outward=-1):
        """Bent strap following the armour. The broad face follows the path."""
        rings = []
        n = (0,0,outward)
        for i,p in enumerate(path):
            z = unit(sub(path[min(i+1,len(path)-1)],path[max(i-1,0)]))
            x = unit(cross(n,z))
            y = cross(z,x)
            rings.append([add(p, add(mul(x,a*width*.5), mul(y,b*thick*.5)))
                          for a,b in ((-1,-1),(1,-1),(1,1),(-1,1))])
        self.loft(rings, colour, mat, .84)


def gorget(s):
    # The front of the doubled collar dips to clear an open jaw.
    s.joint = 0
    # Neck narrows into the jaw. Keep it with the spine below the ears.
    s.section([(0,1470,-6,77,69),(0,1520,-11,68,67),(0,1548,-15,62,69),
               (0,1576,-13,57,68),(0,1605,-14,61,65),(0,1632,-13,60,65)],
              0x704835,18,32)
    for radius,high,c,m in ((87,1564,seal,CLOTH),(96,1553,slate,IRON),(98,1553,edge,TRIM)):
        base = high-6 if m==TRIM else 1441
        rings = []
        for r,y in ((radius-5,base),(radius,base+2),(radius+1,high-2),(radius-1,high),
                    (radius-5,high),(radius-8,high-3),(radius-10,base)):
            rings.append([(r*cos(i*tau/28),y-max(0,sin(i*tau/28))**2*min(28,(y-1441)*.34),
                           -13-r*.98*sin(i*tau/28)) for i in range(28)])
        s.loft(rings+[rings[0]], c, m, .76, False)
    for sign in (-1,1):
        s.pin((sign*32,1511,-105),(sign*.3,0,-1),3.7)
        s.line([(sign*10,1524,-110),(sign*10,1483,-113),(sign*12,1466,-111)],1.9,hide,LEATHER)


def breast(s):
    s.joint = 0
    # Taper the flexible liner towards the middle of the waist. Each of
    # the three lames has a shadow gap, raised outer lip and side rivets.
    s.section([(0,960,1,166,117),(0,1074,-20,139,112),(0,1232,-25,163,119),
               (0,1378,-31,185,118),(0,1451,-14,182,109),(0,1494,-8,127,86)],seal,CLOTH,22)
    for side in (-1,1):
        s.sheet([(side*x,y,z) for x,y,z in [(88,1481,-76),(165,1471,-46),(201,1394,-54),
                (197,1285,-47),(160,1220,-54),(114,1235,-134),(131,1406,-136)]],
                (side*.72,0,-1),slate,IRON,14,2,9)
        for k in range(3):
            y=1070+k*71
            x=149+k*12
            s.sheet([(side*u,y+v,z) for u,v,z in [(68,6,-124-k*10),(x,0,-45),(x+6,53,-53),
                     (91,72,-116-k*10),(74,62,-117-k*10)]],(side*.6,0,-1),slate,IRON,10,2,6)
            s.pin((side*(x-13),y+46,-81),(side*.7,0,-1),3)
            s.box((side*(x+3),y+19,-2),(14,29,79),hide,4,LEATHER,rz=-side*.12)
    s.role=CUT
    for k in range(3):
        y=1054+65*k
        w=74+k*14
        z=-141-11*k
        rim=[(-w+11,y+4,z+12),(0,y,z),(w-11,y+4,z+12)]
        s.sheet(rim+[(w+4,y+62,z+15),(w-8,y+68,z+10),(0,y+65,z+2),
                (8-w,y+68,z+10),(-w-4,y+62,z+15)],(0,0,-1),iron,IRON,12,2,7)
        s.line(rim,1.66,edge,TRIM)
        for side in (-1,1):
            s.pin((side*(w-13),y+15,z+7),(side*.18,0,-1))
    # One faceted central breast with two narrow wings. The front is
    # sufficiently flat for the commander's die-cut device.
    s.sheet([(-75,1240,-166),(0,1235,-176),(75,1240,-166),(141,1313,-140),
             (117,1407,-146),(72,1419,-157),(0,1416,-164),(-72,1419,-157),
             (-117,1407,-146),(-141,1313,-140)],(0,0,-1),iron,IRON,22,2.1,25)
    for side in (-1,1):
        s.line([(side*3,1236,-176),(side*74,1241,-166),(side*139,1312,-141),
                (side*116,1406,-146),(side*67,1418,-157),(side*2,1415,-164)],1.8,edge,TRIM)
    # The other cut has interleaved chevrons, folded along the centre.
    for side in (-1,1):
        s.sheet([(side*x,y,z) for x,y,z in [(0,1036,-141),(57,1040,-135),
                (97,1118,-121),(72,1146,-131),(0,1158,-147)]],
                (side*.2,0,-1),slate,SCALE,11,1.9,6)
        s.tube((side*45,1052,-134),(side*46,1052,-141),3.7,brass,SCALE,7,3)
        for k in range(3):
            y=1070+k*102
            z=-143-k*16
            w=107+17*k
            s.sheet([(side*x,y+h,z+d) for x,h,d in [(1,24,0),(w*.63,4,11),(w,-26,42),
                     (w+8,40,44),(w*.73,83,19),(1,131,-4)]],(side*.27,.06,-1),iron,SCALE,14,2,12)
        s.sheet([(side*x,y,z) for x,y,z in [(1,1355,-182),(81,1322,-169),(158,1357,-121),
                (109,1412,-144),(0,1427,-164)]],(side*.26,.16,-1),iron,SCALE,12,2,6)
    s.role=None
    for side in (-1,1):
        s.sheet([(side*x,y,z) for x,y,z in [(0,1415,-164),(113,1400,-145),(142,1445,-96),
                (88,1490,-85),(47,1469,-119),(0,1460,-131)]],(0,.68,-1),slate,IRON,12,2,7)
        s.sheet([(side*x,y,z) for x,y,z in [(77,1240,-165),(139,1315,-144),(173,1296,-108),
                (176,1229,-76),(154,1202,-97)]],(side*.5,0,-1),iron,IRON,10,1.6,5)
        for x,y,z in ((84,1264,-164),(110,1384,-154),(143,1236,-123)):
            s.pin((side*x,y,z),(side*.44,0,-1),3.4)
        strap=[(side*141,1487,-36),(side*128,1466,-96),(side*114,1427,-142),(side*100,1386,-164)]
        s.panel_band(strap,27,hide,LEATHER,9)
        s.box((side*114,1426,-148),(34,22,10),brass,2,BRASS,rx=.65,rz=-side*.27)
        s.box((side*114,1427,-154),(23,11,8),web,1,LEATHER,rx=.65,rz=-side*.27)
        s.pin((side*101,1395,-169),(side*.2,.36,-1),3.5)


def back(s):
    s.joint=13
    s.section([(0,1020,32,115,74),(0,1192,16,146,78),(0,1341,18,152,80),
               (0,1423,11,154,75),(0,1482,11,122,68)],seal,CLOTH,18)
    for j in range(3):
        h=1058+60*j
        x=126+j*9
        s.sheet([(-x,h+5,95),(0,h,147),(x,h+5,95),(x+6,h+56,90),
                 (0,h+66,149),(-x-6,h+56,90)],(0,0,1),slate,IRON,12,2,22)
    s.sheet([(-111,1232,128),(-172,1302,77),(-158,1411,83),(-104,1460,97),(0,1464,114),
             (104,1460,97),(158,1411,83),(172,1302,77),(111,1232,128),(0,1221,158)],
            (0,.12,1),iron,IRON,20,2,53)
    for side in (-1,1):
        s.line([(0,1221,158),(side*111,1232,128),(side*172,1302,77),
                (side*158,1411,83),(side*104,1460,97),(0,1464,114)],2,edge,TRIM)
        s.panel_band([(side*139,1490,8),(side*124,1460,82),(side*102,1406,128),
                      (side*88,1375,146)],25,hide,LEATHER,8,1)
        s.pin((side*91,1384,148),(side*.3,.4,1),4)


def shoulders(s):
    # Three overlapping shoulder leaves. Each cross-section runs from
    # front lip to rear lip over the clavicle. Taper toward the arm.
    s.joint=0
    for side in (-1,1):
        for j,(x0,x1,y0,y1,d) in enumerate(((198,306,1464,1345,103),
                                            (159,299,1482,1401,116),
                                            (115,278,1496,1445,120))):
            m=SCALE if j==0 else CAP
            def spot(u,v,lift=0):
                # v goes from -1 at the front to 1 at the back.
                x=x0+(x1-x0)*u-v*v*(5+14*u)+11*sin(pi*u)
                y=y0+(y1-y0)*u+(22,19,22)[j]*sin(pi*u)
                y-=v*v*(89-53*u+13*j)+10*(1-u)*abs(v)**6
                z=-23+d*v*(1-.06*u+.13*sin(pi*u))
                return (side*(x+lift*(.22+.60*u)),y+lift,z+lift*v)
            # A rolled edge, then the underside of the scale.
            rings=[]
            for u in (0,.025,.21,.45,.72,.968,1):
                lip=-1.9 if u in (0,1) else 0
                vs=(-1,-.98,-.84,-.63,-.34,0,.34,.63,.84,.98,1)
                ring=[spot(u,v,lip-(2 if abs(v)==1 else 0)) for v in vs]
                ring.extend(spot(u,v,lip-8) for v in reversed(vs))
                rings.append(ring if side>0 else ring[::-1])
            s.folded(rings,(0x494642,0x53504C,0x615B56)[j],m,.77)
            if j:
                for v in (-1,1):
                    s.line([spot(k/10,v,-1) for k in range(11)],2.3,edge,TRIM)
                    for u in (.11,.83):
                        s.pin(spot(u,v*.978,.3),(.22*side,.25,v),3.7)
                s.line([spot(.986,k/10,0) for k in range(-10,11)],2.2,edge,TRIM)
            if j==2 and side==1:
                s.role=VETERAN
                s.line([spot(.28+.38*k/8,-.96+.96*k/8,1) for k in range(9)],2.5,seal,LEATHER)
                for k in range(6):
                    a=.32+.057*k;b=-.82+.136*k
                    s.line([spot(a-.065,b+.023,2),spot(a,b,4),spot(a+.065,b-.023,2)],2.4,brass,BRASS)
                s.role=None


def belt(s):
    s.joint=0
    s.section([(0,974,0,168,132),(0,981,0,174,136),(0,1023,0,171,136),
               (0,1032,0,163,130)],hide,LEATHER,26)
    for y in (980,1025):
        s.section([(0,y,0,174,137),(0,y+3,0,174,137)],edge,TRIM,26)
    s.box((0,1004,-142),(87,55,17),edge,4,BRASS)
    s.box((0,1004,-149),(68,41,12),web,3,LEATHER)
    s.box((0,1004,-158),(23,33,7),slate,1.2,IRON)
    for side in (-1,1):
        s.box((side*64,1001,-130),(21,68,16),web,2,LEATHER,ry=-side*.31)
        s.pin((side*64,1011,-140),(side*.36,0,-1),3.6)
        for k in range(2):
            a=side*(1.04+.48*k)
            def pocket(y,r):
                return (r*sin(a),y,-.84*r*cos(a))
            s.box(pocket(974,183),(76,110,54),hide,7,LEATHER,ry=-a)
            s.box(pocket(997,209),(74,45,19),slate,5,LEATHER,ry=-a)
            s.box(pocket(973,218),(14,59,9),web,2,LEATHER,ry=-a)
            s.pin(pocket(961,224),(sin(a),0,-cos(a)),4)
        # Each thigh carries its own set of articulated skirt panels.
        s.joint=2 if side<0 else 5
        for k in range(2):
            h=666+76*k
            s.sheet([(side*x,h+dy,z) for x,dy,z in [(126,25,-113),(207,0,-51),(213,22,44),
                    (215,92,55),(157,115,-97),(100,87,-117)]],(side*.78,0,-.55),slate,IRON,9,2,9)
            s.pin((side*149,h+23,-101),(side*.7,0,-.67))
            s.sheet([(side*x,h+dy,z) for x,dy,z in [(207,0,13),(205,13,72),(151,22,109),
                    (85,34,120),(102,105,130),(188,111,101),(214,91,36)]],
                    (side*.61,0,.79),slate,IRON,9,2,8)
        for coords,n,c in [([(3,964,-118),(58,963,-116),(108,776,-118),
                             (63,742,-125),(49,746,-128),(8,879,-128)],(.12,0,-1),slate),
                           ([(68,951,-126),(137,933,-109),(209,797,-51),
                             (133,759,-118),(113,762,-131)],(.29,0,-1),iron),
                           ([(168,928,-109),(218,936,74),(219,821,102),
                             (228,785,-31),(201,794,-90)],(1,0,-.17),slate),
                           ([(6,958,136),(177,940,116),(201,793,118),
                             (97,759,146),(40,773,150),(5,807,138)],(.1,0,1),iron)]:
            v=[(side*x,y,z) for x,y,z in coords]
            axis=(side*n[0],n[1],n[2])
            s.sheet(v,axis,c,IRON,9,2,6)
            for i in (0,2):
                s.pin(add(between(v[i],v[(i+2)%len(v)],.093),mul(axis,2)),axis,3.8)
        s.joint=0


def scabbards(s):
    """Local U runs from the mouth of the sheath towards the tip.
    The scout and recruit draw upwards. The others have a cross-draw.
    Material 26 on the pack joint marks only the removable bone handle.
    """
    s.joint=13
    for role,x,y,z,angle,length,bend in (
            (LEADER,-61,962,161,-.55,246,53),
            (VETERAN,-49,959,162,-.88,214,44),
            (RECRUIT,111,973,149,-1.69,193,16),
            (KESRA,-74,924,164,-.39,242,40),
            (RUKAN,-50,951,160,-.69,239,37),
            (IZEM,104,973,157,-1.54,175,12)):
        s.role=role
        vertical=role in (RECRUIT,IZEM)
        def at(u,v=0,w=0):
            v+=bend*(max(0,u)/length)**2
            a=x+cos(angle)*u-sin(angle)*v
            depth=z+(6 if vertical else 17)*(1-(a/117)**2)
            return (a,y+sin(angle)*u+cos(angle)*v,depth+w)
        blade=[at(length*i/7) for i in range(8)]
        s.line(blade,lambda f:24-19*f*f,hide,LEATHER,10)
        for side in (-1,1):
            s.line([at(length*t,side*(15-13*t*t),18-14*t*t) for t in (0,.2,.4,.6,.8,1)],
                   1.65,brass,TRIM)
        s.line(blade[-3:],lambda f:16-12*f,edge,BRASS,8)
        for u in (-6,51):
            s.tube(at(u-9),at(u+9),27,web,LEATHER,12,26,2)
            s.pin(at(u,0,27),(0,0,1),3.5)
        s.tube(at(-16),at(-10),28,copper,BRASS,12)
        # A hooked pommel, wider than the throat of the scabbard.
        s.line([at(-113,-14),at(-106,-6),at(-95,0),at(-72,2),at(-37,1),at(-13)],
               lambda f:17-4*f,bone,LOCK,10)
        for u in (-94,-68,-42):
            s.tube(at(u,1,10),at(u,1,18),3.6,web,LOCK,7,3)
    s.role=None


def gaiters(s):
    # Each knee and ankle bends independently. Keep the strap fasteners
    # on the joint which carries their strap, even on a separated suit.
    for side in (-1,1):
        x=108*side
        s.joint=3 if side<0 else 6
        def at(u,y,z):
            return (x+side*u,y,z)
        s.sheet([at(*p) for p in [(-46,553,-120),(-26,580,-123),(11,587,-126),
                (47,553,-118),(40,508,-126),(4,478,-127),(-36,499,-126)]],
                (0,0,-1),iron,IRON,9,2,9)
        for u in (-1,1):
            s.pin(at(u*38,544,-130),(u*.29,0,-1),3.9)
        for k in range(3):
            y=248+57*k
            w=48+k*6
            s.sheet([at(u,y+h,z) for u,h,z in [(-w,12,-57),(1,0,-87),(w,18,-51),
                    (w+7,81,-54),(0,74,-97),(-w-5,83,-64)]],(0,0,-1),
                    (slate,iron,slate)[k],IRON,10,2,9)
            s.pin(at(w-8,y+26,-71),(side*.6,0,-1),3.3)
        # Wrap the greave around the shin. Leave the tendons above and
        # below exposed so a crouch doesn't drive steel through the boot.
        for sign in (-1,1):
            outer=[at(sign*u,y,z) for u,y,z in [(39,241,-82),(74,226,-22),(73,239,53),
                   (48,268,74),(55,418,89),(80,424,46),(83,426,-37),(57,407,-79)]]
            s.sheet(outer,(side*sign,0,0),slate,IRON,8,2,10)
            s.line([outer[j] for j in (0,1,2,3)],1.9,edge,TRIM)
            s.pin(at(sign*88,394,-28),(side*sign,0,0),4.3)
        s.sheet([at(u,y,z) for u,y,z in [(-54,271,70),(0,241,88),(52,270,69),
                (53,420,93),(0,442,109),(-56,422,92)]],(0,0,1),iron,IRON,9,2,12)
        for k,y in enumerate((215,413)):
            r=78+10*k
            s.section([(x,y,3,r,90+16*k),(x,y+3,3,r+2,92+16*k),
                       (x,y+23,3,r+2,92+16*k),(x,y+26,3,r,90+16*k)],hide,LEATHER,18)
            s.box(at(r-9,y+13,-49),(35,31,11),edge,2,BRASS,ry=-side*.89)
            s.box(at(r-5,y+13,-52),(23,19,9),web,2,LEATHER,ry=-side*.89)
        s.joint+=1
        # A stitched welt above the tread, a hardened toe and two rolled
        # instep straps. No part goes below the existing contact sole.
        s.section([(x,21,-53,70,145),(x,24,-53,72,147),(x,32,-53,71,146),
                   (x,35,-52,68,142)],0x433B36,LEATHER,18)
        s.sheet([at(*p) for p in [(-47,51,-159),(-31,45,-187),(0,42,-196),
                (34,48,-186),(51,53,-149),(40,86,-136),(0,91,-144),(-38,84,-136)]],
                (0,.58,-1),slate,IRON,9,1.7,4.6)
        for i in range(2):
            y=108+30*i
            z=-111+35*i
            path=[at(-60,y-39,z+58),at(-49,y-14,z+17),at(-23,y,z+1),
                  at(12,y,z),at(44,y-9,z+11),at(61,y-32,z+61)]
            s.panel_band(path,19,hide,LEATHER,8)
            s.box(at(45,y-12,z+8),(25,23,9),edge,2,BRASS,ry=-side*.74)
            s.pin(at(48,y-12,z+4),(side*.7,.2,-1),4.4,graphite)


def palm(s):
    # A true raised frond motif. The inlays follow the two sloping faces
    # of the breastplate rather than floating on a rectangular decal.
    s.role=LEADER
    for sign in (-1,1):
        s.joint=0 if sign<0 else 13
        def spot(x,y):
            if sign<0:
                z=186-.195*abs(x)-max(0,y)*.17-max(0,-y)*.079
                return (x,1321+y,-z)
            return (x,1334+y,163-.181*abs(x)-max(0,y)*.31)
        ivory=0xEAD3A7
        for side in (-1,1):
            s.line([spot(side*3,-48),spot(side*2,-20),spot(side*2,8)],2.55,ivory,MARK)
            for k,outline in enumerate((
                [(0,2),(4,24),(12,42),(26,48),(43,46),(54,39),(36,41),(23,36),(9,20)],
                [(2,0),(15,23),(33,33),(48,31),(61,20),(64,11),(51,21),(35,22),(17,16)],
                [(2,-3),(20,13),(38,14),(51,9),(58,-2),(59,-15),(49,-4),(39,3),(20,5)],
                [(4,-8),(14,0),(27,0),(37,-6),(39,-18),(35,-25),(32,-15),(26,-10),(17,-8)])):
                # Lay each leaf along its span, with a tapered free tip.
                points=[spot(x*side,y) for x,y in outline]
                s.sheet(points,(side*.2,.12,sign),ivory,MARK,2,.42,.58)
        s.sheet([spot(0,49),spot(-7,35),spot(0,12),spot(7,35)],(0,0,sign),ivory,MARK,2,.45,.5)
    s.role=None


def sleeves_for_kit(s):
    # Irregular oblique folds around the moving arm, rather than a stack of
    # rigid cylinders. Both wraps follow the same sleeve in the cabin pose.
    for side in (-1,1):
        a=(side*SHOULDER*1000,1390,-27)
        b=mul(ELBOW[side],1000)
        c=mul(PALM[side],1000)
        for start,end,upper in ((a,b,True),(b,c,False)):
            s.joint=(8 if upper else 10)+(side>0)
            v,h,front=sleeve_axes(start,end)
            def loop(t,r,skew=0,wave=0,n=16):
                ring=[]
                for k in range(n):
                    angle=k*tau/n
                    normal=sub(mul(h,cos(angle)),mul(front,sin(angle)))
                    offset=skew*sin(angle+.47)+wave*sin(3*angle+17*t)*.003
                    radius=r+wave*(cos(4*angle+5*t)+sin(6*angle-17*t)*.44)
                    ring.append(add(between(start,end,t+offset),mul(normal,radius)))
                return ring
            if upper:
                rings=[loop(.04,71),loop(.13,74,.012,1.3),loop(.28,74,-.023,1.8),
                       loop(.39,73,.019,1.6),loop(.48,71,.013,1.4)]
                for k in range(6):
                    f=.51+.079*k
                    r=71-1.42*k
                    angle=.039*sin(k*1.16)
                    rings.extend([loop(f,r-2,angle,2.1),loop(f+.016,r+1,angle,2.4),
                                  loop(f+.04,r,angle,2.1)])
                rings.append(loop(1.02,55,.021,1.5))
                s.loft(rings,0x353336,CLOTH,.52)
                s.role=RECRUIT
                for f in (.365,.487):
                    s.loft([loop(f,74,.022),loop(f+.004,77,.022,.7),
                            loop(f+.062,75,.022,.8),loop(f+.067,72,.022)],0xDEA348,MARK)
                s.role=VETERAN
                if side==1:
                    n=add(mul(h,.58),mul(front,.81))
                    across=unit(sub(mul(h,.81),mul(front,.58)))
                    mid=add(between(a,b,.411),mul(n,78))
                    def crest(x,y,z):
                        return add(mid,add(mul(across,x),add(mul(v,-y),mul(n,z))))
                    s.sheet([crest(*p) for p in [(-55,64,-14),(34,80,-13),(65,21,-24),
                            (55,-40,-20),(-21,-47,-3),(-60,-32,-22)]],n,iron,IRON,9,2,18)
                    for outline in [[(-29,4),(-16,17),(5,25),(20,21),(26,16),(5,15),(-4,8)],
                                    [(-21,6),(3,16),(-1,4),(-23,-19),(-19,-3),(-30,-11)],
                                    [(-6,7),(9,9),(20,-12),(6,-8),(1,-25),(-5,-16)],
                                    [(9,13),(23,19),(30,14),(33,3),(20,10)]]:
                        s.sheet([crest(x,y-5,6-abs(x)*.114) for x,y in outline],n,0x943D2F,MARK,1,.2,.3)
                s.role=None
            else:
                for role,base,count,length in ((KESRA,.09,9,.087),(IZEM,.641,4,.065)):
                    s.role=role
                    for k in range(count):
                        f=base+k*length
                        r=74-23*f
                        skew=.032*sin(k*1.5+side)
                        col=(linen,0xBCAB92,0xE2D2BB)[k%3] if role==KESRA else (wine,0x622932)[k%2]
                        s.loft([loop(f-.017,r-6,skew),loop(f,r+2,skew,.91),
                                loop(f+length,r,skew,1.08),loop(f+length+.024,r-6,skew)],col,CLOTH,.66)
                s.role=None


def ring(s,centre,radius,wire,tilt=0):
    rings=[]
    for i in range(21):
        a=i*tau/20
        loop=[]
        for j in range(6):
            r=radius+wire*cos(j*tau/6)
            x=r*cos(a)
            z=-wire*sin(j*tau/6)
            loop.append(add(centre,(x*cos(tilt)-z*sin(tilt),r*sin(a),x*sin(tilt)+z*cos(tilt))))
        rings.append(loop)
    s.loft(rings,brass,BRASS,.44,False)


def webbing(s):
    s.role=VETERAN
    s.joint=13
    for side in (-1,1):
        s.line([(122+side*5,1480,58),(112+side*5,1450,110),(116+side*6,1417,133),
                (111+side*5,1364,149),(112,1312,157)],4,wine,CLOTH)
    for i in range(4):
        h=1315+i*11
        s.tube((111,h,154),(112,h+7,154),10,0x9D4133,CLOTH,8)
    ring(s,(112,1292,159),26,5,.2)
    ring(s,(112,1249,160),25,5,-.51)
    for side in (-1,1):
        s.joint=0
        s.role=RECRUIT
        delta=side*5
        strap=[(side*125,1476,-99),(side*112,1421,-156),(side*85,1340,-185),
               (side*46,1243,-191),(side*5,1126,-167+delta),(side*-37,1020,-143)]
        s.panel_band(strap,34,web,LEATHER,10)
        for i in (-1,1):
            s.line([(x+i*13,y,z-6) for x,y,z in strap],1.2,0x625756,LEATHER,4)
        for x,y,z in ((84,1342,-192),(37,1217,-195)):
            s.box((side*x,y,z),(46,31,9),edge,3,BRASS,rz=-side*.36)
            s.box((side*x,y,z-5),(33,18,8),web,1,LEATHER,rz=-side*.36)
        s.joint=13
        s.panel_band([(side*131,1480,61),(side*102,1400,143),(side*53,1271,168),
                      (side*15,1132,157+delta),(-side*13,1014,132)],34,web,LEATHER,9,1)

    s.role=KESRA
    s.joint=0
    s.line([(76,1544,-90),(66,1490,-117),(28,1457,-144),(0,1451,-148),
            (-26,1462,-142),(-81,1524,-85)],2.8,brass,BRASS)
    for i in range(3):
        ring(s,(-20-i*4,1458-16*i,-147-11*i),8,2.3,i*.61)
    s.joint=2
    s.box((-163,870,-128),(142,141,66),web,10,LEATHER,ry=.42,rz=.14)
    for i in range(2):
        x=-186+i*59
        z=-155-i*25
        s.box((x,875,z),(55,124,39),0xAF9877,6,CLOTH,ry=.42,rz=.1)
        s.box((x-6,903,z-16),(55,63,23),linen,6,CLOTH,ry=.42,rz=.1)
        s.pin((x-13,889,z-28),(-.39,0,-1),5)
    ring(s,(-102,864,-198),16,3.8,.15)
    s.joint=13
    s.tube((-154,1056,177),(154,1056,177),44,linen,CLOTH,18,44,7)
    for side in (-1,1):
        s.tube((62*side,1056,177),(94*side,1056,177),47,web,LEATHER,18,47,3)
        s.line([(side*154,1056+(4+32*j/49)*sin(.34*j),177+(4+32*j/49)*cos(.34*j))
                for j in range(50)],4,0xA89884,CLOTH,5)
    s.role=None


def charge(s):
    s.role=RUKAN
    s.joint=0
    s.line([(0,1419,-173),(0,1350,-184),(0,1278,-182),(0,1201,-167),(0,1100,-149)],2,hide,LEATHER)
    for y,z in ((1395,-179),(1332,-188),(1234,-178)):
        s.box((0,y,z),(83,21,10),copper,3,BRASS)
        for side in (-1,1):
            s.pin((side*29,y,z-5),(0,0,-1),5,brass)
        s.box((0,y,z-6),(12,22,6),brass,1.6,BRASS)
    for side in (-1,1):
        s.panel_band([(side*132,1493,-58),(side*117,1451,-138),(side*122,1384,-166),
                      (side*149,1281,-148),(side*167,1216,-83)],38,seal,LEATHER,11)
        s.box((side*126,1371,-173),(52,41,12),brass,4,BRASS,rz=side*.19)
        s.box((side*126,1371,-179),(37,26,8),web,2,LEATHER,rz=side*.19)
    s.joint=13
    for side in (-1,1):
        s.panel_band([(side*135,1498,24),(side*122,1462,98),(side*93,1401,147),
                      (side*71,1353,179)],38,seal,LEATHER,12,1)
    s.box((0,1292,163),(243,224,112),seal,14,LEATHER)
    s.box((0,1296,203),(232,210,61),slate,11,IRON)
    s.box((0,1292,231),(212,182,14),0x494442,7,IRON)
    s.box((0,1296,239),(172,13,3),copper,1,MARK,rz=.754)
    for side in (-1,1):
        s.box((side*66,1390,218),(40,51,28),copper,4,BRASS)
        s.box((side*66,1395,234),(31,12,10),brass,2,BRASS)
        s.pin((side*66,1382,233),(0,0,1),4)
        for y in (1216,1369):
            s.pin((side*94,y,239),(0,0,1),4)
    s.role=None


def scout(s):
    s.role=IZEM
    s.joint=0
    # A single gathered piece with a folded selvedge. The knot pins
    # the ripples at the nape, the wide fold dips beneath the chin.
    loops=[]
    for j in range(35):
        t=j/34
        loop=[]
        for k in range(42):
            a=k*tau/42
            f=max(0,sin(a))
            u=t+.043*sin(2*a+t*7.4)+.036*cos(3*a-t*8)
            fold=sin(u*tau*4+.6*sin(2*a))
            w=133-44*t+4.4*fold+2*sin(4*a+6*t)+10*sin(t*pi)
            z=-15-w*sin(a)*(1+.088*(1-t))
            y=1482+104*t-f*f*(47-19*t)+10*cos(a+t*4)+3.6*fold
            if j in (0,34):
                w-=11
                z*=.93
            loop.append((w*cos(a),y,z))
        loops.append(loop)
    s.loft(loops,0x762E36,CLOTH,.52)
    s.joint=13
    s.ell((21,1537,88),(45,32,28),wine,CLOTH,12,7,.4)
    for k in range(2):
        def tail(t,a):
            x=22+73*t+(k*15+4*sin(8*t+k))*t+a*32
            y=1546-t*(151+42*k)+10*a
            z=87+92*sin(t*1.59)+9*sin(a*5+t*4)+13*k
            return x,y,z
        loops=[]
        for i in range(11):
            front=[tail(i/10,k/4) for k in range(-4,5)]
            loops.append([add(p,(0,0,-6)) for p in front]+front[::-1])
        s.folded(loops,wine if k==1 else 0x692831,TAIL,.59)
        for i in range(-4,5):
            p=tail(1,i*.25)
            s.line([p,add(p,(3,-8,3)),add(p,(7,-21-7*sin(4*i),3))],2.65,wine,TAIL,5)
    s.joint=3
    s.line([(-122,245,-91),(-124,304,-98),(-125,418,-98)],4.6,linen,MARK)
    s.role=None


def braid(s):
    s.role=LEADER
    # The top of the plait joins the head at the nape. Its length stays
    # with the backplate as the head turns, so it cannot swing through
    # either shoulder. The two-frequency crossing braids three locks.
    s.joint=1
    s.ell((0,1629,69),(56,55,35),0x241F21,LOCK,14,9,-.35)
    s.joint=13
    for i in range(3):
        path=[]
        for j in range(113):
            u=j/112
            a=i*tau/3+u*tau*5.25
            radius=1-.49*u
            x=25*radius*cos(a)+6*sin(8*u)
            z=72+126*sin(min(1,u*2.35)*pi/2)+11*radius*sin(2*a)+9*sin(6.7*u)
            path.append((x,1650-582*u,z))
        s.line(path,lambda t: 17-8*t,(0x332D2A,0x241F21,0x272326)[i],PLAIT,8)
        # Follow the same crossing with smaller, uneven bundles. Keep a
        # few loose fibres clear of the main rope along its silhouette.
        for j in range(5):
            fine=[]
            for k,(x,y,z) in enumerate(path):
                t=k/112
                a=tau*j/5+.54*sin(t*21+2*j+i)+.45*i
                r=(16.7-8*t)*(1+.18*sin(28*t+i+4*j)**4)
                fine.append((x+r*cos(a),y,z+r*sin(a)))
            s.line(fine,lambda t:1.55-.86*t,(0x53463F,0x362925,0x463733)[j%3],PLAIT,4)
    s.tube((0,1064,202),(0,1085,202),20,hide,PLAIT,12,22,2)
    s.tube((0,1066,202),(0,1070,202),21,copper,PLAIT,12)
    for j in range(7):
        a=j*tau/7
        s.line([(9*cos(a),1065,202+9*sin(a)),(15*cos(a),1041,206+15*sin(a)),
                (22*cos(a)+8,1006+6*cos(3*a),210+17*sin(a))],lambda u:9-8.6*u,0x292427,PLAIT)
    s.joint=1
    # Loose wet temple curls. Vary length and curvature on the two sides.
    for side in (-1,1):
        for j in range(9):
            a=side*1.44+j*2.11
            path=[]
            for k in range(28):
                t=k/27
                x=side*(50+22*t+4*cos(11*t+a)+6*sin(13*t+side)+3.01*j)
                y=1744-t*(146+39*sin(a))
                z=-112+6.6*j+15*t+6*cos(13*t+a)
                path.append((x,y,z))
            s.line(path,lambda t:(1.83-.095*j)*(1-.88*t*t),0x302724,LOCK,5)
    s.role=None


def knot(s):
    s.joint=1
    s.role=IZEM
    s.ell((0,1788,59),(35,30,31),0x1B191B,LOCK,16,11,.16)
    for k in range(16):
        a=k*tau/16
        path=[]
        for j in range(24):
            t=pi*(j/23-.5)
            r=(34+4*sin(5*t+3*a))*cos(t)
            turn=a+1.15*t+.24*sin(2*a+3*t)
            path.append((cos(turn)*r,1788+30*sin(t)+3*sin(5*a),59+r*sin(turn)+9*sin(t)))
        s.line(path,lambda t:2+3.4*sin(t*pi),(0x382F2C,0x483A32,0x282222)[k%3],LOCK,6)
    for k in range(5):
        a=k*tau/5
        path=[]
        for j in range(23):
            t=j*pi/22
            r=43*sin(t)
            path.append((r*cos(a+t),1788-32*cos(t),59+r*sin(a+t)-11*cos(t)))
        s.line(path,.79,0x332D29,LOCK,4)
    s.tube((0,1743,22),(0,1773,53),28,hide,LOCK,15,24,2)
    s.tube((0,1758,37),(0,1762,42),27,brass,BRASS,15)
    s.role=None


def dress(squad, sleeves):
    s=Tailor(squad,sleeves)
    for make,label in ((gorget,'Gorget'),(breast,'Breastplate'),(back,'Backplate'),
                       (shoulders,'Pauldron'),(belt,'Belt and tassets'),(scabbards,'Sheath'),
                       (gaiters,'Gaiters'),(palm,'Palm'),
                       (sleeves_for_kit,'Sleeve'),(webbing,'Webbing'),(charge,'Charge kit'),
                       (scout,'Scarf'),(braid,'Braid'),(knot,'Topknot')):
        squad.label=label
        make(s)
    squad.label=''
