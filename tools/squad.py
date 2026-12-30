"""One articulated infantry kit. Rest centres and colliders travel with the mesh."""
from pathlib import Path
import struct
from shapes import Shapes
import armour
import stillsuit
from kit_pose import SHOULDER, ELBOW, PALM

fabric=0x282C30
twill=0x363739
canvas=0x24282B
strap=0x22292c
dark=0x1b2024
shell=0x333b40
trim=0x41464a
boots=0x222527
steel=0x55595a
brass=0xb17b43

# Rest centre, oriented box half extents (mm), mass (g). Each joint uses
# its own centre of mass as the origin on both sides of a breakup.
RIG = [
    (0, 1206, -23, 194, 313, 151, 29800),
    (0, 1656, -28, 132, 132, 151, 5900),
    (-108, 760, 0, 98, 222, 110, 8300),
    (-108, 353, -6, 79, 205, 86, 3920),
    (-108, 84, -50, 72, 81, 137, 1720),
    (108, 760, 0, 98, 222, 110, 8300),
    (108, 353, -6, 79, 205, 86, 3920),
    (108, 84, -50, 72, 81, 137, 1720),
    (-202, 1284, -127, 77, 161, 144, 2280),
    (220, 1253, -65, 81, 182, 91, 2280),
    (-96, 1222, -350, 139, 75, 132, 1650),
    (207, 1176, -209, 79, 99, 123, 1650),
    (137, 1316, -407, 39, 78, 382, 3800),
    (0, 1254, 134, 151, 196, 53, 9250),
]


class Kit(Shapes):
    distant=False
    layer=0
    label=''

    def vertex(self, p, n, color, surface=0, joint=0):
        if surface<32:
            surface+=self.layer
        # Alternate meshes use the same weapon and pack poses. The
        # launcher's origin is the centre of its own rigid body.
        if joint == 14:
            return super().vertex(p, n, color, surface, joint)
        center = RIG[13 if joint == 15 else joint]
        local = tuple(p[i]-center[i]*.001 for i in range(3))
        return super().vertex(local, n, color, surface, joint)


def rig(factory=Kit):
    s=factory()
    for j, part in enumerate(RIG):
        struct.pack_into('<7h', s.header, 16+j*16, *part)
    struct.pack_into('<4sI', s.header, 240, b'RIG1', len(RIG))
    return s


def body(factory=Kit):
    s=rig(factory)
    e,t,b=s.ell,s.tube,s.box

    armour.torso(s)
    armour.backplate(s)
    armour.face(s)
    armour.helmet(s)
    if not s.distant:
        stillsuit.torso(s)
        stillsuit.mantle(s)
        stillsuit.head(s)

    # Jointed thighs, shins and boots. Rest pivots are at 980, 540, 100 mm.
    for side in (-1,1):
        x=.108*side
        s.joint=2 if side<0 else 5
        s.section([(x,.505,0,.062,.066),(x,.575,-.008,.07,.081),(x,.677,.003,.078,.084),
                   (x,.746,.005,.084,.094),(x,.814,.013,.092,.107),(x,.915,0,.093,.119),
                   (x,.973,0,.086,.091)],fabric,2,12)
        e((x,.891,.012),(.095,.132,.108),twill)
        for i in range(3):
            e((x,.618+.042*i,.007),(.077,.037,.087),canvas if i==0 else twill,2,10,5,.23,.09*side)
        s.joint+=1
        e((x,.528,-.015),(.073,.092,.078),fabric)
        t((x,.185,.003),(x,.515,0),.053,canvas,2,14,.071)
        e((x,.391,.019),(.069,.129,.081),fabric,2,12,7,.14)
        e((x,.524,-.072),(.06,.069,.032),strap,2)
        for n in range(4):
            h=.251+.042*n
            e((x,h,.011),(.068,.041,.073),twill,2,10,5,.17-((n%2)*.38))
        for h in (.434,.572):
            t((x,h-.017,0),(x,h+.017,0),.075,strap,2,14,edge=.004)
        t((x,.087,0),(x,.245,0),.058,boots,2,12,.062,.005)
        for j in range(3):
            t((x,.174+.024*j,0),(x,.183+.024*j,0),.066,strap,2,14)
        s.joint+=1
        # Narrow heel, slightly wider toe and a flared cuff above the instep.
        s.label='Field boot'
        s.section([(x,.008,-.052,.069,.14),(x,.028,-.053,.069,.145),
                   (x,.047,-.053,.068,.141),(x,.069,-.051,.066,.136),
                   (x,.104,-.021,.064,.098),(x,.152,.003,.059,.074)],boots,2,16)
        for j,w in enumerate((.071,.104,.123,.119,.1,.064)):
            b((x,.011,.059-j*.045),(w,.02,.034),strap,.004,2)
        b((x,.044,.061),(.101,.06,.045),dark,.011,2)
        s.label=''
        armour.greaves(s,x,side)
        if not s.distant:
            stillsuit.leg(s,x,side)

    return s


def launcher(s):
    # Alternative for joint 12. Half extents and mass share the last
    # eight bytes of the rig header. Local -Z is the launch axis.
    struct.pack_into('<4h',s.header,248,112,112,780,8600)
    s.joint=14
    b,t=s.box,s.tube
    olive=0x5D6346
    gold=0xF1A62F
    graphite=0x171C20

    def collar(a,z,r,color,end=None,edge=.004):
        t((0,0,a),(0,0,z),r,color,1,16,end,edge)

    # Insulated centre, bell, open-looking bore, warning bands and latches.
    collar(-.755,.583,.078,olive)
    collar(-.43,.234,.088,shell)
    collar(-.78,-.697,.102,graphite)
    collar(-.782,-.78,.081,0x080B0D,edge=0)
    collar(.56,.735,.084,trim,.109)
    collar(.704,.774,.112,graphite)
    collar(.759,.779,.098,steel)
    collar(.779,.782,.088,0x090B0E,edge=0)
    collar(.782,.783,.064,0x252A28,edge=0)
    collar(.783,.784,.057,0x07090A,edge=0)
    for z in (-.697,-.63,.377,.49):
        collar(z,z+.037,.082,gold)
    for z in (-.502,-.451,.242,.315):
        collar(z,z+.026,.092,graphite)
    for i in range(8):
        collar(-.361+i*.072,-.344+i*.072,.092,trim)
    b((-.048,-.126,-.246),(.055,.122,.054),dark,.006,rx=.12)
    b((-.109,-.052,-.267),(.197,.052,.082),canvas,.011)
    b((-.126,.062,-.278),(.095,.12,.19),shell,.013)
    b((-.139,.076,-.178),(.061,.053,.019),0x357894,.005)
    b((0,.094,-.387),(.047,.03,.24),dark,.004)
    b((0,.115,-.447),(.016,.043,.018),brass,.002)
    for x in (-.084,.084):
        b((x,0,.286),(.042,.083,.162),steel,.007)
        b((x,.012,.286),(.049,.031,.083),graphite,.006)
    # A sealed spare on the left side of the pack follows its own joint.
    s.joint=15
    a=(-.242,.924,.226)
    t(a,(-.242,1.746,.226),.076,olive,1,14,edge=.007)
    for y,c in [(.937,dark),(1.151,strap),(1.389,strap),(1.586,gold),(1.644,gold),(1.714,dark)]:
        t((-.242,y,.226),(-.242,y+.038,.226),.082,c,1,14,edge=.002)
    b((-.148,1.3,.214),(.119,.328,.092),strap,.012)


def arms(s):
    e,t,b=s.ell,s.tube,s.box
    # Upper arms, forearms and the weapon move together until struck.
    for side in (-1,1):
        s.joint=8 if side<0 else 9
        shoulder=(SHOULDER*side,1.39,-.027)
        elbow=ELBOW[side]
        hand=PALM[side]
        e(shoulder,(.076,.077,.079),fabric)
        armour.pauldron(s,side,shoulder,elbow)
        stillsuit.sleeve(s,shoulder,elbow,side)
        t(shoulder,elbow,.075,canvas,2,14,.054,.009)
        mid=armour.between(shoulder,elbow,.35)
        e(mid,(.069,.093,.069),twill,2,12,7,.42,side*-.19)
        e(elbow,(.062,.061,.063),fabric)
        s.joint+=2
        t(elbow,hand,.061,fabric,2,14,.044,.009)
        armour.vambrace(s,elbow,hand,side)
        stillsuit.cuff(s,elbow,hand,side)
        b((elbow[0]+.019*side,elbow[1]-.003,elbow[2]+.051),(.075,.082,.021),strap,.01,1,rx=-.43)
        armour.hand(s,hand,side)


def build(pieces=None,out=Path('assets')):
    from import_infantry import dress, gear
    s=dress(rig(),gear() if pieces is None else pieces)
    t,b=s.tube,s.box
    s.joint=12
    b((.137,1.329,-.318),(.073,.094,.435),dark,.01)
    b((.142,1.348,-.172),(.071,.077,.251),canvas,.01)
    t((.137,1.328,-.483),(.137,1.33,-.722),.024,shell,1,10)
    t((.137,1.326,-.718),(.137,1.329,-.822),.014,dark,1,10)
    b((.137,1.226,-.34),(.053,.151,.078),strap,.006,rx=.22)
    b((.137,1.409,-.278),(.06,.069,.086),steel,.008)
    launcher(s)
    s.write(out/'squad.mesh')


if __name__=='__main__':
    build()
