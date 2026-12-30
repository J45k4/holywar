"""Original first-person exterior prop, reflex hood and fitted glove."""
from math import sin,cos,pi
from pathlib import Path
from shapes import Shapes
from armour import bracer

iron=0x32383d
metal=0x454a4e
edge=0x636463
oxide=0x282e33
black=0x171b1f
dark=0x1e2227
cloth=0x343b3c
rubber=0x202428
warning=0xd49d58


def build(out=Path('assets')):
    s=Shapes()
    box=s.box
    t=s.tube
    e=s.ell

    # Fore-end with raised heat shield, fluted guard and hooded front blade.
    t((0,0,-.644),(0,0,-.459),.012,metal,count=20,edge=.002)
    for z,r,length,c in [(-.648,.016,.005,edge),(-.643,.017,.041,iron),
                          (-.595,.013,.028,oxide),(-.567,.021,.01,metal),(-.556,.02,.031,dark)]:
        t((0,0,z),(0,0,z+length),r,c,count=18,edge=.001)
    for i in range(5):
        t((0,0,-.64+.008*i),(0,0,-.637+.008*i),.0175,black,count=18,edge=.001)
    t((0,0,-.540),(0,0,-.243),.034,oxide,count=10,r2=.041,edge=.004)
    box((0,.004,-.397),(.065,.055,.294),iron,.008)
    for side in (-1,1):
        for i in range(11):
            z=-.519+i*.024
            box((.033*side,.010,z),(.004,.012,.017),black,.0012)
            box((.027*side,.024,z),(.011,.005,.014),dark,.0014,rz=-side*.69)
            box((.036*side,-.009,z+.004),(.005,.013,.011),metal,.0016)
        for z in (-.522,-.437,-.32,-.256):
            t((.032*side,.011,z),(.039*side,.011,z),.0042,edge,1,8,edge=.001)
    for z in (-.53,-.465,-.261,-.246):
        t((0,0,z),(0,0,z+.009),.039,metal,count=12,edge=.0015)
    box((0,.034,-.518),(.027,.016,.036),dark,.003)
    for side in (-1,1):
        box((side*.01,.045,-.517),(.004,.016,.009),metal,.001,rz=-side*.26)
    box((0,.044,-.516),(.003,.012,.005),iron,.001)

    # Receiver shoulders, inset side panels, charging grip and external lugs.
    box((0,-.005,-.107),(.082,.083,.301),iron,.012)
    box((0,-.017,-.057),(.073,.092,.259),oxide,.008)
    box((0,.011,.079),(.071,.061,.14),rubber,.008)
    for side in (-1,1):
        x=.041*side
        box((x,.001,-.105),(.009,.051,.244),oxide,.004)
        box((x,.016,-.108),(.012,.017,.252),metal,.0029)
        box((x*1.08,-.003,-.117),(.005,.022,.117),dark,.0017)
        box((x*1.13,-.003,-.121),(.003,.009,.088),black,.001)
        box((x*1.15,.016,-.135),(.004,.004,.119),oxide,.001)
        for z in (-.223,-.19,-.057,.001):
            t((x,0,z),(x*1.176,0,z),.006,metal,1,10,edge=.0014)
            t((x*1.17,0,z),(x*1.185,0,z),.0034,black,1,6)
        for z in (-.199,-.043,.016):
            box((x,-.021,z),(.018,.012,.021),metal,.002)
        for k in range(6):
            box((x*1.102,.003,.006-.005*k),(.005,.012,.002),black,.0007)
    t((-.043,.006,-.086),(-.061,.012,-.085),.005,metal,1,12)
    box((-.06,.011,-.085),(.013,.015,.029),oxide,.003)
    for i in range(3):
        box((-.0663,.011,-.092+i*.007),(.003,.010,.003),metal,.0006)
    # Ribbed top strip. Chamfered individual teeth reflect the flashes.
    box((0,.036,-.205),(.036,.009,.621),dark,.002)
    for i in range(50):
        z=-.50+.012*i
        box((0,.042,z),(.037,.007,.0085),metal if i%7 else iron,.0015)
    for z in (-.231,-.059):
        for side in (-1,1):
            box((.024*side,.031,z),(.026,.004,.011),metal,.0015,rz=-side*.27)
    # Detachable power cell. Animation slides it during a reload.
    s.joint=1
    box((0,-.101,-.162),(.056,.136,.092),metal,.005,rx=.2)
    for i in range(4):
        box((-.028,-.106,-.201+.018*i),(.007,.081,.009),dark,.002,rx=.2)
    box((0,-.17,-.177),(.067,.013,.099),rubber,.003,rx=.2)
    s.joint=0

    # Open optical hood centred on the aiming axis (y = 81 mm).
    box((0,.049,-.095),(.064,.021,.088),oxide,.004)
    box((0,.054,-.082),(.061,.014,.055),iron,.003)
    s.frame((0,.081,-.09),(.067,.059),(.055,.047),.030,iron)
    s.frame((0,.081,-.105),(.064,.056),(.054,.046),.006,black)
    for side in (-1,1):
        box((.028*side,.060,-.09),(.011,.022,.043),dark,.002)
        t((side*.032,.079,-.092),(side*.037,.079,-.092),.009,metal,1,16,edge=.0013)
        t((side*.037,.079,-.092),(side*.039,.079,-.092),.006,oxide,1,12)
        t((side*.031,.048,-.118),(side*.039,.048,-.118),.0065,metal,1,8,edge=.001)
        for z in (-.067,-.123):
            box((side*.025,.049,z),(.019,.011,.009),metal,.001)
        for y in (.057,.105):
            t((side*.025,y,-.079),(side*.025,y,-.073),.0014,edge,1,8)
    box((0,.057,-.064),(.027,.003,.005),black,.001)
    box((.012,.052,-.049),(.006,.002,.001),0x6daaa4,.0002,mat=4)
    for i in range(4):
        box((-.048,.014,-.189+.0046*i),(.001,.006,.0016),warning,.00025,rx=.26)

    # Supporting forearm, rolled sleeve, cuff and layered fingers around guard.
    s.joint=2
    t((-.22,-.195,.021),(-.067,-.068,-.318),.079,cloth,2,20,.054,.009)
    for i in range(9):
        z=-.296+.025*i
        x=-.077-.011*i
        y=-.076-.009*i
        e((x,y,z),(.057+i*.002,.055+i*.002,.031),0x303536 if i%3 else 0x282e31,2,16,7,-.31,.04)
    t((-.117,-.114,-.216),(-.092,-.088,-.259),.069,rubber,2,16,.061,.005)
    t((-.106,-.105,-.229),(-.095,-.092,-.25),.069,iron,1,16,.065,.003)
    box((-.114,-.044,-.244),(.088,.022,.048),rubber,.006,rx=.26,ry=-.38,rz=.14)
    box((-.115,-.032,-.242),(.055,.008,.032),iron,.003,rx=.26,ry=-.38,rz=.14)
    box((-.113,-.028,-.241),(.041,.004,.021),black,.002,rx=.26,ry=-.38,rz=.14)
    bracer(s,(-.072,-.071,-.307),(-.22,-.195,.021),.067,.03)
    e((-.039,-.042,-.312),(.053,.046,.069),rubber,2,18)
    e((-.046,-.024,-.338),(.032,.039,.061),cloth,2,16)
    for i in range(4):
        z=-.375+i*.021
        y=-.023-i*.002
        e((-.042,y,z),(.021,.025,.013),0x363b3e,2)
        e((-.056,y+.007,z),(.014,.019,.012),rubber,2)
        e((-.064,y+.007,z),(.009,.015,.010),iron,1)
        e((-.007,-.039,z),(.046,.014,.012),rubber,2)
        e((.032,-.026,z),(.013,.019,.012),cloth,2)
    e((-.048,.001,-.318),(.015,.016,.039),rubber,2,12,7,-.52)
    e((-.042,.01,-.342),(.013,.014,.026),cloth,2)
    s.write(out/'rifle.mesh')


if __name__=='__main__':
    build()
