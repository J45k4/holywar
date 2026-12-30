"""One articulated infantry kit. Rest centres and colliders travel with the mesh."""
from pathlib import Path
import struct
from shapes import Shapes,add

fabric=0x343b3c
twill=0x383c3a
canvas=0x2a3031
strap=0x22292c
flap=0x3b4141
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
    (-260, 1288, -93, 83, 169, 116, 2280),
    (260, 1288, -66, 83, 169, 97, 2280),
    (-143, 1218, -314, 179, 78, 136, 1650),
    (231, 1203, -211, 94, 85, 106, 1650),
    (137, 1316, -407, 39, 78, 382, 3800),
    (0, 1260, 222, 173, 206, 93, 9250),
]


class Kit(Shapes):
    def vertex(self, p, n, color, surface=0, joint=0):
        # Alternate meshes use the same weapon and pack poses. The
        # launcher's origin is the centre of its own rigid body.
        if joint == 14:
            return super().vertex(p, n, color, surface, joint)
        center = RIG[13 if joint == 15 else joint]
        local = tuple(p[i]-center[i]*.001 for i in range(3))
        return super().vertex(local, n, color, surface, joint)


def body(factory=Kit):
    s=factory()
    for j, part in enumerate(RIG):
        struct.pack_into('<7h', s.header, 16+j*16, *part)
    struct.pack_into('<4sI', s.header, 240, b'RIG1', len(RIG))
    e,t,b=s.ell,s.tube,s.box

    # Torso, padded carrier and high collar.
    s.section([(0,.85,0,.14,.12),(0,.93,0,.20,.134),(0,1.08,-.012,.163,.119),
               (0,1.24,-.02,.191,.132),(0,1.39,-.02,.224,.136),
               (0,1.46,-.013,.216,.127),(0,1.521,-.009,.12,.082)],fabric)
    s.section([(0,1.033,-.006,.184,.131),(0,1.083,-.005,.196,.146),
               (0,1.321,-.012,.222,.155),(0,1.415,-.018,.232,.145),
               (0,1.464,-.015,.208,.109)],canvas)
    s.section([(0,1.451,-.01,.116,.107),(0,1.487,-.012,.135,.11),
               (0,1.53,-.006,.122,.103),(0,1.542,-.006,.109,.09)],strap)
    s.section([(0,.96,0,.192,.146),(0,1.,0,.194,.15),(0,1.051,0,.187,.144)],dark)
    t((0,1.48,-.01),(0,1.619,-.017),.078,fabric,2,14)
    b((0,1.27,-.157),(.327,.30,.065),twill,.025,2)
    for i in range(-1,2):
        x=i*.108
        b((x,1.184,-.194),(.099,.171,.071),canvas,.011,2)
        b((x,1.238,-.23),(.096,.064,.023),flap,.008,2)
        b((x,1.195,-.244),(.038,.041,.013),strap,.004,2)
    # Radio pack with webbing, top loop, straps, detachable lower pouch.
    s.joint=13
    b((0,1.249,.156),(.345,.406,.144),strap,.026,2)
    b((0,1.281,.203),(.306,.339,.142),twill,.034,2)
    b((0,1.316,.269),(.265,.203,.053),canvas,.019,2)
    b((0,1.403,.27),(.298,.065,.060),fabric,.016,2)
    b((0,1.122,.226),(.301,.132,.157),canvas,.029,2)
    b((0,1.139,.304),(.283,.045,.02),flap,.007,2)
    for y in (1.216,1.248,1.283,1.32,1.353):
        b((0,y,.298),(.26,.021,.013),strap,.004,2)
    for side in (-1,1):
        x=.106*side
        t((x,1.445,.171),(x,1.471,.221),.014,strap,2,8)
        b((x,1.354,.297),(.034,.18,.025),strap,.006,2,rx=-.17)
        b((x,1.313,.313),(.043,.047,.021),trim,.005)
        b((x,1.313,.323),(.025,.023,.006),dark,.002)
        b((x,1.14,.309),(.026,.135,.021),strap,.005,2)
        b((x,1.106,.319),(.032,.035,.01),steel,.003)
        b((x,1.457,-.06),(.065,.066,.247),strap,.017,2,rx=.22)
        b((x,1.481,.097),(.059,.046,.16),twill,.012,2,rx=.31)
        b((side*.171,1.256,.19),(.063,.217,.092),canvas,.016,2)
        b((side*.174,1.321,.19),(.065,.056,.104),fabric,.009,2)
        s.joint=0
        for j in range(3):
            b((side*(.107+.044*j),1.015,.105-.071*j),(.083,.099,.063),canvas,.011,2,ry=.51*side)
        s.joint=13
    t((-.164,1.337,.213),(-.193,1.643,.239),.008,dark,1,7,.005)
    t((-.193,1.636,.238),(-.195,1.668,.242),.006,trim,1,7)
    t((-.106,1.473,.22),(.106,1.473,.22),.013,strap,2,10)

    # Balaclava, helmet with faceted rim, face shield, strap and ear cups.
    s.joint=1
    e((0,1.631,-.033),(.095,.137,.117),strap,2,16,10)
    s.section([(0,1.591,-.017,.107,.116),(0,1.609,-.023,.123,.142),
               (0,1.684,-.029,.132,.147),(0,1.729,-.02,.115,.136),
               (0,1.765,-.02,.082,.102),(0,1.784,-.02,.026,.041)],shell,1,20)
    s.section([(0,1.606,-.023,.121,.143),(0,1.614,-.023,.128,.145),
               (0,1.631,-.024,.129,.146)],dark,2,20)
    b((0,1.627,-.141),(.198,.072,.077),dark,.018,1,rx=.12)
    b((0,1.636,-.177),(.166,.042,.024),0x212f35,.01,1,rx=.16)
    b((0,1.697,-.168),(.07,.059,.02),trim,.009)
    b((0,1.668,.118),(.108,.052,.034),canvas,.01,2)
    b((0,1.677,.137),(.048,.011,.004),0x626963,.001)
    for side in (-1,1):
        t((side*.093,1.603,-.022),(side*.131,1.603,-.022),.059,dark,1,14,.051,.006)
        t((side*.126,1.603,-.022),(side*.143,1.603,-.022),.043,trim,1,12,.038,.004)
        t((side*.137,1.607,.027),(side*.112,1.699,.034),.009,dark,1,8)
        b((side*.12,1.677,-.054),(.021,.048,.111),fabric,.009,1,rx=.14)
        t((side*.114,1.629,.061),(side*.095,1.71,.075),.006,trim,1,8)
        t((side*.089,1.705,.074),(side*.075,1.719,.087),.007,brass,1,7)

    # Jointed thighs, shins and boots. Rest pivots are at 980, 540, 100 mm.
    for side in (-1,1):
        x=.108*side
        s.joint=2 if side<0 else 5
        s.section([(x,.505,0,.071,.068),(x,.575,-.008,.081,.088),(x,.677,.003,.084,.093),
                   (x,.746,.005,.102,.107),(x,.814,.013,.105,.122),(x,.915,0,.109,.127),
                   (x,.973,0,.086,.091)],fabric,2,12)
        e((x,.891,.012),(.108,.145,.12),twill)
        b((x+side*.082,.752,.011),(.082,.163,.16),canvas,.016,2,rx=.08)
        b((x+side*.121,.801,.018),(.025,.063,.17),flap,.009,2)
        b((x+side*.134,.788,.023),(.012,.065,.036),strap,.004,2)
        for i in range(3):
            e((x,.618+.042*i,.007),(.088,.043,.097),canvas if i==0 else twill,2,10,5,.23,.09*side)
        s.joint+=1
        e((x,.528,-.015),(.086,.098,.09),fabric)
        t((x,.185,.003),(x,.515,0),.067,canvas,2,12,.083)
        e((x,.391,.019),(.082,.137,.089),fabric,2,12,7,.14)
        e((x,.524,-.072),(.079,.103,.059),strap,2)
        b((x,.531,-.116),(.124,.143,.047),shell,.019,1,rx=.11)
        for n in range(4):
            h=.251+.042*n
            e((x,h,.011),(.079,.043,.081),twill,2,10,5,.17-((n%2)*.38))
        for h in (.434,.572):
            t((x,h-.017,0),(x,h+.017,0),.09,strap,2,12,edge=.005)
        t((x,.087,0),(x,.245,0),.062,boots,2,12,.079,.007)
        for j in range(3):
            t((x,.174+.024*j,0),(x,.183+.024*j,0),.079,strap,2,12)
        s.joint+=1
        b((x,.028,-.051),(.142,.046,.287),dark,.009,2)
        b((x,.068,-.044),(.139,.086,.274),boots,.023,2)
        e((x,.112,-.013),(.069,.076,.102),boots,2,12)
        for j in range(5):
            b((x,.011,.05-j*.056),(.149,.02,.025),strap,.004,2)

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


def build():
    s=body()
    e,t,b=s.ell,s.tube,s.box
    # Upper arms, forearms and the weapon move together until struck.
    for side in (-1,1):
        s.joint=8 if side<0 else 9
        shoulder=(.214*side,1.39,-.027)
        elbow=(.303*side,1.156,-.113 if side>0 else -.176)
        hand=(.166,1.251,-.302) if side>0 else (.024,1.272,-.451)
        e(shoulder,(.098,.114,.11),fabric)
        t(shoulder,elbow,.092,canvas,2,12,.071,.013)
        e((.248*side,1.327,-.056),(.093,.117,.094),twill,2,12,7,.24,side*-.27)
        b((.29*side,1.327,-.045),(.073,.135,.144),canvas,.016,2,rx=.31,rz=side*.21)
        b((.328*side,1.354,-.038),(.018,.056,.113),flap,.006,2,rx=.26,rz=side*.21)
        e(elbow,(.079,.078,.084),fabric)
        s.joint+=2
        t(elbow,hand,.079,fabric,2,12,.054,.013)
        b((elbow[0]+.019*side,1.153,elbow[2]+.051),(.095,.11,.041),strap,.013,1,rx=-.43)
        e(hand,(.056,.063,.073),dark)
    s.joint=12
    b((.137,1.329,-.318),(.073,.094,.435),dark,.01)
    b((.142,1.348,-.172),(.071,.077,.251),canvas,.01)
    t((.137,1.328,-.483),(.137,1.33,-.722),.024,shell,1,10)
    t((.137,1.326,-.718),(.137,1.329,-.822),.014,dark,1,10)
    b((.137,1.226,-.34),(.053,.151,.078),strap,.006,rx=.22)
    b((.137,1.409,-.278),(.06,.069,.086),steel,.008)
    launcher(s)
    s.write(Path('assets/squad.mesh'))


if __name__=='__main__':
    build()
