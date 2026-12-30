"""Exterior for the sealed troop bay, and an original game missile.
Metres, Y up. The nose points down local -Z. Run from the checkout root.
"""
from pathlib import Path
from math import cos, pi, sin
from shapes import Shapes
from struct import pack_into

iron, shell, panel, edge = 0x30353B, 0x565D5D, 0x787D78, 0x949283
black, orange, chalk = 0x161C23, 0xE9863C, 0xE9DFC3
STEEL, OPTIC, BEACON, LAMP, EXHAUST, SIGNAL, NOZZLE = range(1, 8)


# Centre, half extents (millimetres), mass (kg). Clearances at the
# break planes keep neighbouring rigid bodies from starting interlocked.
# Slot zero is the bay. Each side has a rail arm, two drives and a winglet.
SECTIONS = [
    (0, 1990, -955, 2190, 1880, 2840, 5100),
    (0, 2020, -5670, 1740, 1430, 1840, 1960),
    (0, 1810, 3060, 2110, 1690, 1145, 1830),
]
for sign in (-1, 1):
    SECTIONS.extend([
        (sign*3190, 2120, -405, 925, 860, 2225, 820),
        (sign*5360, 2300, -1850, 1200, 1640, 1830, 1550),
        (sign*5360, 2370, 2100, 1190, 1690, 2080, 1920),
        (sign*7470, 2930, 1360, 880, 167, 1460, 270),
    ])


class Transport(Shapes):
    def vertex(self, p, n, color, surface=0, joint=0):
        # The exposed bulkheads and engine cross-sections glow only once
        # separated. Keep their intact paint and normals on the outside.
        if abs(n[2])>.999 and min(abs(p[2]-s) for s in (-3.81,1.6,0))<.0001:
            surface=8
        return super().vertex(p,n,color,surface,joint)


def lander():
    s = Transport()
    pack_into('<I', s.header, 16, len(SECTIONS))
    for j, spec in enumerate(SECTIONS):
        pack_into('<7h', s.header, 20+14*j, *spec)
    b, t = s.box, s.tube

    def body(x, levels, color, mat=STEEL, joints=()):
        # Angular, chamfered stations. Narrow shoulders above a broad cargo deck.
        rings = []
        for z, low, high, width in levels:
            h = high-low
            rings.append([(x+k*width, low+y*h, z) for k,y in
                          [(-.72,0),(.72,0),(1,.19),(1,.74),(.70,1),(-.70,1),(-1,.74),(-1,.19)]])
        # Each span is a closed solid with matching end caps. No gap
        # between sections until an impact breaks their connection.
        start=0
        for end,joint in joints:
            s.joint=joint
            s.loft(rings[start:end+1],color,mat,.98)
            start=end
        if not joints:
            s.loft(rings,color,mat,.98)

    body(0,[(-7.59,1.42,1.96,.79),(-6.82,.88,2.38,1.37),(-4.64,.42,3.54,1.94),
            (-3.81,.028,3.75,2.17)],shell,joints=((3,1),))
    # Build tubes around the actual 7.8 m aisle. Both cut planes and
    # the tail surround a clear opening. Never cap the passenger space.
    def skin(z,top,w):
        return [(x,y,z) for x,y in [(-1.914,.028),(1.914,.028),(w,.44),(w,2.73),
                                    (1.51,top),(-1.51,top),(-w,2.73),(-w,.44)]]
    def lining(z):
        return [(x,y,z) for x,y in [(-1.81,.124),(1.81,.124),(1.951,.49),(1.951,2.55),
                                    (1.435,3.068),(-1.435,3.068),(-1.951,2.55),(-1.951,.49)]]
    for joint,profiles in [(0,[(-3.81,3.75,2.17),(1.6,3.59,2.17)]),
                           (2,[(1.6,3.59,2.17),(2.93,3.56,2.17),(4.20,3.30,2.115)])]:
        s.joint=joint
        rings=[skin(*spec) for spec in profiles]
        a,z=profiles[0][0],profiles[-1][0]
        s.loft(rings+[lining(z),lining(a),rings[0]],shell,STEEL,.98,cap=False)
    s.joint=1
    body(0,[(-7.63,1.44,1.74,.81),(-6.38,1.48,1.93,1.58),(-4.72,1.98,2.51,1.96),
            (-4.35,2.2,2.59,1.89)],iron)
    body(0,[(-6.94,2.12,2.34,1.37),(-6.18,2.33,2.95,1.62),
            (-4.62,2.82,3.74,1.72),(-3.85,3.21,3.79,1.46)],black,OPTIC)
    body(0,[(-5.3,3.49,3.57,1.41),(-4.24,3.51,3.89,1.81),(-3.81,3.45,3.91,1.79),
            (-2.31,3.24,3.98,1.73),(1.6,3.29,3.86,1.19),(2.12,3.29,3.85,1.17),
            (3.8,3.12,3.42,1.02)],iron,joints=((2,1),(4,0),(6,2)))
    s.joint=1
    # The armoured sensor bar is separate from the windowless cabin.
    b((0,1.78,-7.59),(1.68,.56,.27),iron,.08)
    for x in (-.43,-.23,-.03,.17,.37):
        b((x,1.79,-7.738),(.142,.116,.029),chalk,.007,LAMP)
    t((0,1.04,-6.56),(0,.68,-6.56),.48,iron,edge=.048)
    b((0,.63,-6.64),(.73,.41,.76),black,.064)
    b((0,.62,-7.04),(.43,.18,.055),chalk,.013,LAMP)
    s.joint=0
    b((0,3.92,-.87),(1.17,.23,3.7),panel,.091)
    for i in range(10):
        b((0,4.049,-1.92+i*.22),(.94,.045,.112),black,.006)
    t((0,3.77,1.42),(0,4.46,1.56),.064,iron,count=6)
    b((0,4.5,1.56),(.15,.16,.15),orange,.02,BEACON)
    # The moving leaves and ramp belong to the bay's aft bulkhead.
    s.joint=2
    b((0,3.035,4.198),(3.23,.368,.176),iron,.04)
    b((0,2.969,4.294),(1.98,.116,.037),black,.013)
    for x in (-.81,-.64,.64,.81):
        b((x,2.969,4.319),(.112,.064,.022),orange,.006,LAMP)
    for side in (-1,1):
        arm=3 if side<0 else 7
        s.joint=2
        def box(x,y,z,w,h,d,c,bevel=.024,mat=STEEL,**angles):
            b((side*x,y,z),(w,h,d),c,bevel,mat,**angles)

        box(1.56,1.41,4.351,.748,2.67,.142,iron)
        box(1.54,1.464,4.434,.56,2.42,.056,shell)
        box(1.293,1.34,4.471,.066,1.985,.03,chalk,.01,SIGNAL)
        box(1.817,1.43,4.421,.262,1.89,.127,black)
        box(1.823,2.068,4.501,.163,.114,.037,orange,.004,BEACON)
        for z in (-3.52,-2.36,-1.16,.04,1.24,2.44,3.4):
            s.joint=0 if z<1.9 else 2
            box(2.139,1.663,z,.139,1.87,1.008,iron,.068)
            box(2.222,1.383,z,.078,1.16,.896,panel,.027)
            box(2.263,1.55,z,.034,.32,.685,shell,.013)
            box(2.292,1.548,z,.046,.09,.43,black)
        for z in (-3.79,-2.25,1.64,3.35):
            s.joint=0 if z<1.6 else 2
            box(2.065,1.564,z,.321,2.16,.137,edge)
        for joint,front,rear in ((0,-3.81,1.6),(2,1.6,3.8)):
            s.joint=joint
            box(1.962,.544,(front+rear)/2,.57,.45,rear-front,iron,.107)
            box(2.28,.593,(front+rear)/2,.08,.134,rear-front,orange)
            box(1.03,.166,(front+rear)/2,.354,.17,rear-front,iron,.073)
        for z in (-3.3,2.88):
            s.joint=0 if z<0 else 2
            # Paired landing skids and struts.
            box(2.479,.092,z,.486,.176,1.46,black,.058)
            box(2.446,.196,z,.316,.17,1.16,iron)
            for k in (-1,1):
                t((side*2.452,.17,z+.37*k),(side*1.713,1.393,z+.527*k),.117,edge,count=7)
        # Swept arms, two big lift nacelles and outboard stabilisers.
        s.joint=arm
        box(3.57,2.376,-.07,3.926,.894,3.44,iron,.147,ry=-side*.13,rz=side*.128)
        box(3.54,2.826,-.21,3.906,.19,2.86,panel,.074,ry=-side*.13,rz=side*.128)
        box(3.76,2.018,-1.708,2.438,.188,.19,orange,ry=-side*.13,rz=side*.128)
        for z in (-1.104,-.819,.91,1.118):
            box(3.863,1.989,z,2.874,.119,.122,edge,rz=side*.128)
        body(side*5.36,[(-3.628,1.653,2.988,.626),(-2.948,1.174,3.92,1.067),
                        (-1.76,1.024,4.062,1.224),(0,1.025,4.024,1.2),
                        (2.586,1.026,3.97,1.167),(3.716,1.489,3.697,.955)],
             shell,joints=((3,arm+1),(5,arm+2)))
        s.joint=arm+1
        box(5.36,2.518,-3.652,1.253,.726,.129,black,.059)
        for k in range(5):
            box(5.36,2.266+k*.117,-3.721,1.042,.059,.084,panel,.01)
        box(5.36,1.786,-3.645,.78,.132,.096,chalk,.017,LAMP)
        box(5.36,4.016,-1.025,1.011,.126,2.05,iron,.048)
        s.joint=arm+2
        box(5.36,4.016,1.39,1.011,.126,2.78,iron,.048)
        for z in (-2.23,-1.91,2.444):
            s.joint=arm+1+(z>0)
            box(6.512,2.498,z,.142,1.527,.209,orange)
            box(5.366,4.024,z,1.68,.096,.212,orange)
        for z in (-1.98,1.971):
            s.joint=arm+1+(z>0)
            x=side*5.36
            t((x,1.68,z),(x,1.034,z),1.122,iron,count=12,r2=1.046,edge=.083)
            t((x,1.136,z),(x,.692,z),.947,black,count=12,r2=1.009,edge=.059)
            t((x,.836,z),(x,.72,z),1.019,panel,count=12)
            t((x,.714,z),(x,.662,z),.767,0xCFF6FF,EXHAUST,count=12)
            for k in (-1,1):
                box(6.52,2.114,z+.26*k,.124,1.014,.27,iron,.041)
        # Hot aft drive and two vertical swept tail fins.
        t((side*5.36,2.663,3.373),(side*5.36,2.663,4.256),1.012,iron,count=12,r2=.79,edge=.071)
        t((side*5.36,2.663,4.227),(side*5.36,2.663,4.28),.632,0xCEE7FF,EXHAUST)
        box(5.437,4.661,2.918,.195,2.794,1.544,iron,.06,rx=.48,rz=-side*.199)
        box(5.661,5.725,3.449,.234,.368,1.547,orange,.042,rx=.48,rz=-side*.199)
        s.joint=arm+3
        box(7.079,2.897,1.224,2.682,.244,1.605,iron,.085,ry=-side*.34,rz=side*.135)
        box(8.193,3.05,1.649,.32,.46,1.949,panel,.115)
        box(8.193,3.051,.66,.2,.125,.129,orange,.024,BEACON)
        box(8.193,3.048,2.641,.158,.176,.144,orange,.025,BEACON)
        # Twin rails. Release points agree with the simulated launch transforms.
        s.joint=arm
        box(3.326,1.65,-.787,1.504,.771,3.544,iron,.142)
        for k in (-1,1):
            t((side*(3.32+k*.34),1.52,-2.29),(side*(3.32+k*.34),1.52,-2.93),
               .274,black,count=9,r2=.318,edge=.045)
        box(3.324,1.257,-1.765,1.393,.087,.134,orange)
    s.write(Path('assets/lander.mesh'))


def missile():
    # The origin is the contact tip. The motor and trail follow it.
    s = Shapes()
    s.tube((0,0,0),(0,0,.395),.008,iron,count=10,r2=.117)
    s.tube((0,0,.365),(0,0,1.614),.117,chalk,count=10)
    s.tube((0,0,1.405),(0,0,1.751),.133,iron,count=10,r2=.107)
    s.tube((0,0,1.649),(0,0,1.768),.112,orange,NOZZLE,count=10)
    for z in (.431,1.266):
        s.tube((0,0,z),(0,0,z+.086),.122,orange,count=10)
    for i in range(4):
        a = i*pi/2
        # Sweep each fin aft from its own root on the casing.
        s.loft([[(x*cos(a)-y*sin(a),x*sin(a)+y*cos(a),z)
                 for x,z in ((.108,1.035),(.108,1.427),(.282,1.535),(.282,1.388))]
                for y in (-.014,.014)],iron)
    s.write(Path('assets/missile.mesh'))


if __name__ == '__main__':
    lander()
    missile()
