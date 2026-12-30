"""Troop ship interior. Six 1.30 m pressure frames, a pair of bulkheads,
and the extra helmet, vest and weapon fittings for the close-up infantry.
Run from the checkout root with python3 tools/transport.py.
"""
from pathlib import Path
from math import cos, sin
from shapes import Shapes
from squad import body, Kit

# Surface numbers shared with transport.frag.
METAL, CLOTH, RUBBER, LAMP, SIGNAL, MARK, DECK, WARNING, DISPLAY, GLASS, ID, LED = range(1, 13)
graphite = 0x242b2f
black = 0x121619
rubber = 0x1e2223
primer = 0x41494b
steel = 0x686f70
silver = 0x919592
olive = 0x535748
canvas = 0x45473c
gold = 0xd89038
bone = 0xd9d4b8
rust = 0x793d28


class Distant:
    """Keep the same toolkit, skeleton and paint beyond the close-up range.
    Simplify bevels and round sections, omit sub-pixel fittings.
    """
    def loft(self, rings, col, mat=1, smooth=.78, cap=True):
        size = len(rings[0])
        step = max(1, size//6)
        if size == 8 and len(rings) == 4:
            # Use the long corners of the two outer rings of a box.
            rings = [ring[::2] for ring in (rings[1], rings[2])]
        elif step > 1:
            rings = [ring[::step] for ring in rings]
        super().loft(rings, col, mat, smooth, cap)

    def tube(self, a, b, r, c, mat=1, count=12, r2=None, edge=0):
        if r >= .024 or mat == LAMP:
            super().tube(a, b, r, c, mat, 6, r2)

    def box(self, center, extent, c, bevel=.002, mat=1, **angles):
        if max(extent) >= .142 or mat in (LAMP, LED, GLASS, SIGNAL, MARK):
            super().box(center, extent, c, min(bevel,.001), mat, **angles)

    def ell(self, center, radii, col, mat=2, count=12, lat=7, lean=0, tilt=0):
        if max(radii) >= .049:
            super().ell(center, radii, col, mat, 6, 4, lean, tilt)

    def section(self, levels, col, mat=2, count=14, offset=0):
        super().section(levels, col, mat, 7, offset)

    def write(self,path):
        super().write(path.with_stem(path.stem+'-far'))


class DistantBay(Distant, Shapes):
    pass


class DistantCrew(Distant, Kit):
    pass


def section(factory=Shapes):
    # The origin sits on the centre of one deck plate. Positive Z is aft.
    s = factory()
    b, t = s.box, s.tube
    b((0, -.078, 0), (3.85, .132, 1.31), black, .006, RUBBER)
    b((0, 2.758, 0), (3.85, .122, 1.31), graphite)
    b((0, 2.668, 0), (.76, .12, 1.25), primer, .024)
    b((0, 2.595, 0), (.56, .046, .94), black, .015)
    for i in range(-6, 7):
        b((0, 2.566, i*.063), (.51, .021, .034), primer, .004, rx=.32)
    b((0, 2.552, -.595), (2.31, .135, .111), graphite, .02)
    b((0, 2.467, -.595), (.55, .058, .139), black, .013)
    b((0, 2.43, -.595), (.422, .023, .079), bone, .009, LAMP)
    # Centre track with tread, inset latches and a painted chevron.
    b((0, -.013, 0), (1.056, .026, 1.278), primer, .005, DECK)
    for side in (-1, 1):
        def panel(x, y, z, w, h, d, col, edge=.004, mat=METAL, **angles):
            b((side*x, y, z), (w, h, d), col, edge, mat, **angles)

        panel(.34, .002, .047, .245, .004, .051, gold, .001, MARK, ry=-side*.46)
        panel(.557, -.009, 0, .046, .019, 1.296, steel)
        panel(.63, -.015, 0, .091, .022, 1.298, black)
        for k in range(10):
            panel(.628, -.006, k*.13-.59, .067, .015, .068, graphite)
        panel(1.243, -.015, 0, 1.11, .03, 1.282, graphite, .008, DECK)
        panel(.731, .001, 0, .045, .003, 1.192, gold, .001, MARK)
        for z in (-.545, .545):
            panel(.415, .002, z, .107, .005, .102, black)
            t((side*.415, .003, z), (side*.415, .011, z), .029, steel, METAL, 6)
        # Recessed liners and structural rib, lower seat stowage.
        panel(1.887, 1.32, 0, .132, 2.83, 1.32, graphite)
        panel(1.704, 2.375, 0, .126, 1.02, 1.31, primer, .019, rz=side*.7854)
        panel(1.769, 1.256, 0, .113, 1.87, 1.234, black, .018)
        panel(1.702, .986, -.591, .296, 1.998, .141, steel, .023)
        panel(1.54, 1.035, -.591, .041, 1.925, .113, primer, .008)
        panel(1.336, 2.212, -.591, .241, .971, .139, steel, .02, rz=side*.7854)
        panel(1.229, 2.117, -.591, .056, .944, .122, primer, .011, rz=side*.7854)
        for y in (.22, .39, 1.38, 1.82):
            t((side*1.52, y, -.591), (side*1.502, y, -.591), .025, silver, METAL, 6)
        panel(1.553, .215, .055, .378, .404, 1.098, olive, .026)
        panel(1.35, .218, .055, .034, .292, .97, graphite, .012)
        for z in (-.289, .376):
            panel(1.331, .274, z, .038, .103, .071, steel)
            panel(1.311, .276, z, .011, .062, .03, black)
        panel(1.308, .079, .044, .025, .049, .46, bone, .007, LAMP)
        # Folded crash seats, restraint belts, release buckles and grab handles.
        panel(1.609, 1.048, .052, .179, 1.152, .708, graphite, .05)
        for y in (.638, .871, 1.105, 1.339):
            panel(1.502, y, .052, .131, .226, .571, canvas, .035, CLOTH)
        panel(1.523, 1.615, .052, .156, .207, .422, rubber, .041, RUBBER)
        for z in (-.132, .237):
            panel(1.429, 1.06, z, .029, 1.04, .065, black, .009, CLOTH)
            panel(1.403, 1.125, z, .04, .11, .084, steel)
            panel(1.38, 1.119, z, .009, .057, .059, black)
            panel(1.39, .659, z, .058, .077, .078, rust)
        for z in (-.374, .478):
            t((side*1.604, .702, z), (side*1.604, 1.526, z), .023, gold)
            for y in (.708, 1.52):
                t((side*1.726, y, z), (side*1.596, y, z), .025, primer)
        panel(1.552, 1.865, .049, .145, .213, 1.055, graphite, .019)
        panel(1.469, 1.858, .049, .039, .135, .754, black, .012)
        panel(1.442, 1.851, .049, .025, .068, .695, 0xff5322, .008, SIGNAL)
        for z in (-.254, -.119, .052, .223, .358):
            panel(1.42, 1.854, z, .027, .131, .015, black)
        # Hydraulic lines along the shoulders of the ship's frames.
        for x, y, r, color in [(1.372, 2.061, .041, black), (1.29, 2.151, .058, rust),
                                (1.168, 2.26, .07, graphite), (1.028, 2.363, .037, silver),
                                (.564, 2.555, .052, primer), (.699, 2.56, .084, graphite)]:
            t((side*x, y, -.65), (side*x, y, .65), r, color)
            for z in (-.479, .463):
                t((side*x, y, z-.026), (side*x, y, z+.026), r+.011, steel, METAL, 10, edge=.004)
        # Hanging webbing has its own pivot at the overhead handrail.
        t((side*.893, 2.251, -.65), (side*.893, 2.251, .65), .025, silver)
        t((side*.893, 2.251, -.595), (side*1.053, 2.473, -.595), .029, graphite)
        t((side*.893, 2.251, .25), (side*.893, 2.251, .324), .044, black)
        s.joint = 3
        for direction in (-1, 1):
            panel(.893, 2.126, .286+direction*.056, .044, .262, .013, canvas, .003,
                  CLOTH, rx=-direction*.385)
        t((side*.893, 2.009, .177), (side*.893, 2.009, .398), .023, black, RUBBER)
        for z in (.176, .385):
            t((side*.893, 2.009, z), (side*.893, 2.009, z+.019), .027, gold)
        s.joint = 0
    s.write(Path("assets/bay.mesh"))


def endwall(factory=Shapes):
    s = factory()
    b, t = s.box, s.tube
    b((0, 2.497, -.081), (3.879, .69, .211), graphite, .012)
    b((0, 2.34, .048), (2.769, .352, .147), primer, .024)
    b((0, 2.34, .133), (1.405, .332, .057), black, .023)
    b((0, 2.34, .166), (1.303, .252, .018), black, .006, DISPLAY)
    for side in (-1, 1):
        x = side*1.591
        b((x, 1.076, -.114), (.826, 2.309, .243), graphite, .027)
        b((side*1.251, 1.082, .043), (.173, 2.205, .195), steel, .024)
        b((side*1.226, 1.084, .15), (.092, 2.03, .038), gold, .009, WARNING)
        b((side*1.455, 1.082, .135), (.204, 2.129, .171), black, .015)
        b((side*1.456, 1.134, .228), (.078, 1.653, .041), bone, .015, LAMP)
        b((side*.964, 2.333, .137), (.451, .155, .046), black, .007)
        for k in range(3):
            b((side*(.834+k*.131), 2.339, .163), (.112, .095, .03), gold, .012, SIGNAL)
        # Independent sliding leaves. Everything on each leaf moves together.
        s.joint = 1 if side < 0 else 2
        b((side*.605, 1.061, -.085), (1.217, 2.217, .114), primer, .006)
        # Weather face. These panels slide with the visible inner leaves.
        b((side*.607, 1.059, -.158), (1.20, 2.18, .044), 0x565d5d, .012)
        b((side*.584, 1.061, -.19), (1.031, 1.793, .036), graphite, .014)
        for y in (.39, 1.73):
            b((side*.59, y, -.213), (.998, .076, .023), steel, .008)
        for y in (.69, .918, 1.146):
            b((side*.408, y, -.217), (.288, .071, .016), gold, .003, MARK, rz=-side*.44)
        b((side*.601, 1.078, -.021), (1.042, 1.902, .03), black, .013)
        b((side*.601, 1.064, .005), (.971, 1.834, .055), olive, .021)
        b((side*.578, 1.389, .041), (.83, .808, .026), primer, .012, ID)
        for y in (.32, .594, .864, 1.878):
            b((side*.643, y, .056), (.997, .116, .06), graphite, .014)
            b((side*.628, y, .092), (.886, .042, .027), steel, .007)
        for y in (.397, 1.696):
            b((side*.117, y, .06), (.211, .361, .121), graphite, .013)
            for dy in (-.114, .114):
                t((side*.118, y+dy, .119), (side*.118, y+dy, .145), .032, silver, METAL, 6)
        b((side*.034, 1.071, .039), (.058, 2.14, .132), black, .011)
        b((side*.041, 1.056, .111), (.038, .832, .019), gold, .004, MARK)
        for y in (.801, 1.032, 1.263):
            b((side*.907, y, .084), (.193, .058, .035), gold, .004, MARK, rz=-side*.44)
        s.joint = 0
    # Short, flush sill down to the mud. The ship is 18 cm above datum.
    s.joint = 4
    b((0, -.128, -.542), (2.36, .088, 1.166), graphite, .009, DECK, rx=-.149)
    for k in range(7):
        b((0, -.094-.022*k, -.096-.148*k), (2.08, .015, .032), steel, .003, rx=-.149)
    for side in (-1, 1):
        b((side*1.1, -.081, -.546), (.063, .011, 1.16), gold, .003, MARK, rx=-.149)
    s.write(Path("assets/bulkhead.mesh"))


def infantry(factory=Kit):
    # Same anchors and animated joints as the field kit, seen at arm's length.
    s = body(factory)
    t, b = s.tube, s.box
    s.joint = 1
    s.ell((0, 1.558, -.126), (.086, .071, .061), rubber, RUBBER)
    b((0, 1.635, -.186), (.176, .051, .027), 0x212b36, .01, GLASS, rx=.16)
    for side in (-1, 1):
        t((side*.05, 1.551, -.153), (side*.073, 1.545, -.182), .036, graphite, METAL, 12, edge=.004)
        t((side*.072, 1.545, -.18), (side*.077, 1.543, -.189), .03, black, RUBBER)
        t((side*.092, 1.619, -.19), (side*.12, 1.628, -.103), .009, primer)
        b((side*.112, 1.686, -.099), (.043, .044, .078), graphite, .006, ry=side*-.507)
        b((side*.124, 1.687, -.097), (.037, .017, .045), bone, .003, MARK, ry=side*-.507)
        t((side*.13, 1.58, -.049), (side*.079, 1.538, -.201), .006, black)
    b((0, 1.695, -.179), (.052, .034, .042), black, .004)
    b((0, 1.697, -.203), (.029, .008, .009), 0x9fe5ee, .002, LED)
    for i in range(4):
        b((0, 1.544+.009*i, -.187), (.05, .005, .007), black, .001)
    s.joint = 0
    for side in (-1, 1):
        b((side*.135, 1.361, -.168), (.054, .221, .059), rubber, .009, CLOTH, rz=-side*.161)
        b((side*.144, 1.339, -.197), (.057, .066, .017), primer, .004)
        b((side*.144, 1.34, -.209), (.036, .029, .008), black, .003)
        for n in range(3):
            b((side*.109, 1.278+n*.016, -.196), (.092, .01, .018), graphite)
    b((-.054, 1.388, -.17), (.105, .055, .035), graphite, .005)
    for i in range(3):
        b((-.085+i*.024, 1.39, -.19), (.011, .007, .01), 0xffb065, .002, LED)
    carry(s)
    s.write(Path("assets/crew.mesh"))


def carry(s):
    # A two-handed, muzzle-down carry. The gun has its own local frame
    # so both hands stay on the grips when the shoulders brace.
    b, t, e = s.box, s.tube, s.ell
    pitch, yaw = -.693, .872
    def grip(x, y, z):
        y, z = y*cos(pitch)-z*sin(pitch), z*cos(pitch)+y*sin(pitch)
        x, z = x*cos(yaw)+z*sin(yaw), z*cos(yaw)-x*sin(yaw)
        return x+.203, y+1.393, z-.203

    def stock(x, y, z, w, h, d, col, bevel=.003):
        b(grip(x, y, z), (w, h, d), col, bevel, rx=pitch, ry=yaw)

    s.joint = 12
    stock(0, -.024, -.027, .063, .125, .058, rubber, .012)
    stock(0, -.003, -.116, .063, .068, .18, primer, .01)
    stock(0, -.009, -.266, .077, .093, .201, graphite, .009)
    stock(0, -.084, -.214, .041, .118, .044, rubber, .007)
    stock(0, -.102, -.324, .055, .144, .072, primer, .006)
    stock(0, -.17, -.324, .058, .015, .078, black)
    stock(0, .003, -.482, .061, .067, .263, graphite, .009)
    stock(0, .042, -.357, .041, .015, .492, black)
    for i in range(25):
        stock(0, .053, -.138-i*.019, .042, .009, .011, primer, .001)
    stock(0, .067, -.253, .046, .032, .086, primer)
    for side in (-1, 1):
        stock(side*.022, .094, -.253, .011, .044, .044, black)
        for k in range(3):
            stock(.028*side, -.109, -.303-k*.018, .008, .076, .008, graphite)
        stock(.04*side, .009, -.256, .007, .021, .162, black)
        for k in range(10):
            stock(.033*side, .007, -.372-k*.024, .006, .013, .018, black)
    stock(0, .118, -.251, .048, .009, .044, graphite)
    stock(0, .063, -.598, .015, .043, .016, black)
    t(grip(0, 0, -.608), grip(0, 0, -.797), .014, primer)
    t(grip(0, 0, -.735), grip(0, 0, -.818), .022, graphite, edge=.003)
    t(grip(0, 0, -.818), grip(0, 0, -.819), .014, black)
    for k in range(4):
        z=-.746-.017*k
        t(grip(0, 0, z), grip(0, 0, z-.008), .023, black)

    for side in (-1, 1):
        s.joint = 8 if side < 0 else 9
        shoulder=(.214*side, 1.39, -.023)
        elbow=(.299*side, 1.103, -.096 if side>0 else -.158)
        hand=grip(.021, -.087, -.213) if side>0 else grip(-.026, -.022, -.516)
        e(shoulder, (.108, .117, .123), canvas)
        t(shoulder, elbow, .095, canvas, CLOTH, 14, .077, .017)
        e((.258*side, 1.315, -.058), (.09, .113, .096), graphite)
        b((.286*side, 1.343, -.071), (.126, .168, .18), graphite, .031, rx=.25, rz=side*.248)
        b((.345*side, 1.341, -.067), (.019, .124, .149), primer, .008, rx=.25, rz=side*.248)
        b((.36*side, 1.356, -.078), (.012, .032, .117), bone, .003, MARK, rx=.25, rz=side*.248)
        for k in range(3):
            e((.284*side, 1.254-k*.042, -.091), (.091, .043, .085), canvas,
              CLOTH, 12, 6, .18, -.4*side)
        e(elbow, (.084, .087, .083), graphite)
        s.joint += 2
        t(elbow, hand, .078, canvas, CLOTH, 14, .051, .012)
        def arm(f):
            return tuple(a*(1-f)+h*f for a, h in zip(elbow, hand))
        for at, radius, length, col in [(.10, .083, .055, rubber), (.24, .08, .069, primer),
                                       (.45, .071, .158, graphite), (.65, .063, .102, black),
                                       (.73, .064, .044, steel), (.78, .063, .069, graphite)]:
            t(arm(at), arm(at+length), radius, col, METAL, 12, edge=.006)
        e(hand, (.055, .052, .063), rubber)
        # Glove fingers close around the handguard and the pistol grip.
        for k in range(4):
            if side<0:
                z=-.556+.021*k
                e(grip(-.009, -.038, z), (.043, .016, .018), rubber)
                e(grip(.026, -.019, z), (.018, .026, .016), canvas)
                e(grip(-.052, -.012, z), (.018, .025, .017), graphite)
            else:
                e(grip(-.013, -.056-k*.019, -.227), (.028, .015, .021), graphite)
        e(grip(-.037, .017, -.491) if side<0 else grip(.018, -.047, -.181),
          (.024, .024, .039), rubber)


if __name__ == "__main__":
    section()
    endwall()
    infantry()
    section(DistantBay)
    endwall(DistantBay)
    infantry(DistantCrew)
