"""One exterior prop for the Enfeil infantry and the player's hands.

Side profiles use the supplied 512 x 256 silhouette, measured from the
upper left. Across the body X is right. The rig faces down -Z in metres.
The butt, rear grip and hand rest line up with game/arms.flex.
"""
from math import hypot
from pathlib import Path
from armour import bracer
from shapes import Shapes

UNIT=.00180
IRON, SOFT, CELL, LIGHT=1,2,3,4
BLACK=0x11161a
RUBBER=0x20262a
SLATE=0x303940
PLATE=0x434e57
LIP=0x647078
STEEL=0x899498
SILVER=0xb6bdbb
GREEN=0x283c36


def vertex(x,u,v):
    return x*UNIT,(104-v)*UNIT,(206-u)*UNIT


def turn(a,b,c):
    return (b[0]-a[0])*(c[1]-a[1])-(b[1]-a[1])*(c[0]-a[0])


def triangles(loop):
    """Clip the ears of the inset outline, including the cut in the nose."""
    ids=list(range(len(loop)))
    while len(ids)>3:
        for i,b in enumerate(ids):
            a,c=ids[i-1],ids[(i+1)%len(ids)]
            if turn(loop[a],loop[b],loop[c])<=0:
                continue
            if any(min(turn(loop[j],loop[k],loop[p]) for j,k in ((a,b),(b,c),(c,a)))>=0
                   for p in ids if p not in (a,b,c)):
                continue
            yield a,b,c
            ids.pop(i)
            break
        else:
            raise ValueError(f'Invalid bevel on {loop}')
    yield tuple(ids)


def inset(loop,edge):
    normals=[]
    for (u,v),(x,y) in zip(loop,loop[1:]+loop[:1]):
        d=hypot(x-u,y-v)
        normals.append(((v-y)/d,(x-u)/d))
    for i,(u,v) in enumerate(loop):
        (a,b),(c,d)=normals[i-1],normals[i]
        t=edge/(1+a*c+b*d)
        yield u+(a+c)*t,v+(b+d)*t


class Rifle(Shapes):
    joint=12
    section_name='Stock'

    def panel(self,loop,half,col,edge=.7,x=0,mat=IRON):
        """Extrude a side profile. Separate bevel faces catch glancing light."""
        if sum(turn((0,0),a,b) for a,b in zip(loop,loop[1:]+loop[:1]))<0:
            loop=loop[::-1]
        rim=list(inset(loop,edge)) if edge else loop
        rings=[(x-half,rim),(x+half,rim)]
        if edge:
            rings[1:1]=[(x-half+edge,loop),(x+half-edge,loop)]
        verts=[vertex(w,u,v) for w,row in rings for u,v in row]
        n=len(loop)
        last=len(verts)-n
        faces=[]
        for a,b,c in triangles(rim):
            faces.extend(((a,b,c),(c+last,b+last,a+last)))
        for start in range(0,last,n):
            for i in range(n):
                a,b=start+i,start+(i+1)%n
                faces.extend(((a,a+n,b),(b,a+n,b+n)))
        self.solid(verts,faces,col,mat,self.joint,.91)

    def skin(self,loop,base,depth,col,edge=.22,mat=IRON):
        for side in (-1,1):
            self.panel(loop,depth/2,col,min(edge,depth*.4),side*(base+depth/2),mat)

    def line(self,a,b,width,base,col,depth=.48,mat=IRON):
        u,v=a
        x,y=b
        t=width*.5/hypot(x-u,y-v)
        h,k=(v-y)*t,(x-u)*t
        self.skin([(u+h,v+k),(x+h,y+k),(x-h,y-k),(u-h,v-k)],base,depth,col,0,mat)

    def pin(self,u,v,x,r,colour=STEEL,mat=IRON):
        for side in (-1,1):
            self.tube(vertex(side*(x-.3),u,v),vertex(side*(x+.48),u,v),
                      r*UNIT,colour,mat,10,edge=.00032)
            self.tube(vertex(side*(x+.44),u,v),vertex(side*(x+.60),u,v),
                      r*.49*UNIT,BLACK,mat,6)

    def top(self,u,v,x,length,height,width,col,edge=.48,mat=IRON):
        self.box(vertex(x,u,v),tuple(d*UNIT for d in (width,height,length)),col,edge*UNIT,mat)


def stock(s):
    # Upper cheek rail and an open stock. The space inside the brace is empty.
    s.panel([(31,75),(37,75),(40,81),(40,119),(37,123),(31,123)],15,BLACK,1.8,mat=SOFT)
    s.panel([(36,76),(38,76),(40,79),(41,120),(37,122)],15.2,LIP,.45)
    s.panel([(38,79),(91,78),(162,78),(170,84),(170,104),(80,100),(38,99)],11,SLATE,1.3)
    s.panel([(38,80),(54,78),(79,78),(79,95),(41,95),(38,92)],14,RUBBER,1.5,mat=SOFT)
    s.panel([(38,96),(133,99),(167,102),(169,111),(54,103),(41,115),(38,115)],9,BLACK,1.15)
    s.line((42,98),(164,105),1.25,8.9,LIP)
    s.panel([(80,78),(161,78),(161,84),(80,84)],12.5,LIP,.65)
    s.panel([(81,80),(159,80),(159,97),(81,97)],12.9,SLATE,1)
    s.line((93,92),(152,92),1.45,12.85,BLACK)
    for u,h in ((78,18),(91,13),(149,19),(160,21)):
        s.skin([(u,101-h),(u+3.8,101-h),(u+3.8,101),(u,101)],10.8,3.8,PLATE,.56)
    s.pin(152,86,14.4,1.65)
    s.panel([(48,101),(145,143),(139,162),(41,117)],9.4,RUBBER,1.8,mat=SOFT)
    s.line((49,104.7),(138,142.1),1.3,9.3,PLATE)
    s.line((47,116.8),(133,155.4),1.35,9.3,BLACK)
    for i in range(6):
        s.line((68+i,117+2.03*i),(83+i,123.4+2.03*i),.8,9.3,BLACK)
    s.section_name='Grip'
    s.panel([(131,158),(150,116),(151,109),(169,111),(169,126),(150,166)],11.7,GREEN,2.1,mat=SOFT)
    s.skin([(138,156),(150,128),(155,126),(165,129),(148,163)],11.6,.95,BLACK,.38,SOFT)
    s.skin([(140,156),(151,130),(155,128),(162,130),(148,161)],12.5,.74,GREEN,.28,SOFT)
    s.line((135,154),(139,144),1.6,11.65,STEEL)
    s.line((143,154),(154,130),.75,13.2,0x596760)
    for i in range(6):
        s.line((152-i*1.65,132+3.6*i),(159-i*1.65,135+3.6*i),.68,13.18,0x162520)
    # Thin, open guard with a pale cast insert.
    s.panel([(164,126),(205,126),(207,130),(164,130)],5.4,RUBBER,.85)
    s.panel([(166,108),(170,110),(170,128),(166,128)],6.6,LIP,.62)
    s.panel([(172,110),(180,111),(177,115),(177,122),(181,125),(174,124)],3.3,SILVER,.64)


def body(s):
    s.section_name='Receiver'
    s.panel([(163,77),(232,77),(248,80),(479,80),(481,82),(481,87),(471,94),
             (471,97),(481,103),(481,109),(312,110),(252,114),(252,139),(232,124),
             (215,124),(214,132),(203,132),(196,126),(196,114),(163,111)],14.5,SLATE,1.45)
    s.panel([(193,109),(251,109),(252,138),(233,123),(215,123),(214,131),
             (202,131),(196,126),(196,116)],15.5,RUBBER,1)
    s.skin([(196,114),(247,114),(247,121),(213,121),(213,130),(202,130),(197,125)],15.4,1.5,PLATE,.5)
    s.pin(205,124,16.9,3.4,SILVER)
    s.panel([(202,128),(204,127),(215,140),(214,142)],4.6,STEEL,.34)
    s.panel([(221,126),(227,123),(231,123),(246,138),(239,144)],10.2,SLATE,.68)
    s.panel([(162,75.5),(227,77),(239,80),(242,84),(162,84)],15.6,LIP,.72)
    s.skin([(162,77),(191,78),(191,110),(162,108)],14.2,2.35,RUBBER,.68)
    s.skin([(189,79),(284,82),(284,109),(252,110),(246,115),(196,115),(189,111)],14.25,3,PLATE,.92)
    s.line((164,93),(284,93),1.5,16.5,BLACK,.98)
    s.line((166,93.9),(284,93.9),.61,17.4,LIP)
    s.line((197,89.3),(212,89.3),1.65,17.15,BLACK)
    s.line((197,88.4),(212,88.4),.62,17.2,STEEL)
    s.line((201,113),(245,113),1,17.16,SLATE)
    for v in (97,102.7):
        s.skin([(260,v+2.8),(261.8,v),(272,v),(274,v+2.8)],17.1,.64,BLACK,.21)
        s.line((262,v+3),(273,v+3),.75,17.4,STEEL)
    for u,v in ((194,98),(244,109.5),(280,96)):
        s.pin(u,v,17.12,1.2,LIP)
    # Tapered pad cradled by the front hand.
    s.panel([(252,107),(311,107),(313,112),(313,124),(255,132),(252,129)],13.5,RUBBER,1.2,mat=SOFT)
    s.skin([(256,111),(310,111),(312,115),(312,123),(256,130)],13.35,1.5,SLATE,.55)
    for v in (114,119,124):
        s.line((257,v),(266,v-.4),1.3,14.8,BLACK)
    s.panel([(251,111),(255,111),(255,134),(251,132)],15.2,LIP,.54)
    s.section_name='Shroud'
    s.panel([(284,80),(477,80),(480,83),(480,87),(470,94),(470,97),(480,103),
             (480,109),(284,109)],15.6,RUBBER,1.6)
    s.panel([(310,106),(453,104),(456,107),(454,112),(312,112)],13.4,BLACK,1.12)
    s.skin([(284.3,81),(340,81),(340,108.7),(284.3,109)],15.42,1.63,SLATE,.51)
    s.skin([(340.7,81),(454,81),(454,108.4),(340.7,108.7)],15.42,1.63,0x364048,.51)
    s.skin([(163,76),(228,79),(452,100),(455,102),(455,104),(166,80)],16.27,1.33,RUBBER,.36)
    s.line((164,76.8),(453,101.4),1.02,17.54,SILVER)
    s.line((231,78.95),(451,97.3),.75,17.04,STEEL,.82)
    s.line((342,107.9),(451,107.9),.75,17,BLACK)
    for u,v in ((174,100.8),(343,99.5)):
        s.skin([(u,v),(u+13,v+7),(u,v+6.6)],16.45,1.14,0xaab3b0,.17)
        s.line((u+.7,v+1.6),(u+9,v+6.1),.7,17.5,PLATE)
    # The ivory insert wraps over the nose and carries six engraved slots.
    s.skin([(427,81),(469,81),(469,86),(458,95.7),(427,93)],15.54,1.9,BLACK,.58)
    s.skin([(429,82),(467.4,82),(467.4,86),(457,94.3),(429,91.8)],17.36,1.1,SILVER,.34)
    for i in range(6):
        u=432.4+5.33*i
        s.skin([(u,84.6),(u+3.6,84.6),(u+3.35,87.6),(u,87.1)],18.42,.42,LIP,.14)
        s.line((u+.14,85.1),(u+3.27,85.1),.83,18.75,SLATE)
    s.line((456,103),(476,103),1.1,15.48,LIP)
    s.pin(461,105.6,15.48,1.13)
    # Recessed nickel wedge visible through both sides of the split tip.
    s.panel([(468,93),(481,85),(481,104),(468,98)],10.5,STEEL,.72)
    s.panel([(454,107),(481,107),(481,111),(454,111)],13.6,BLACK,.72)
    for u,v,half,w in ((447,80.7,9,38),(422,80.7,12,8),(475,80.7,10,7)):
        s.top(u,v,0,w,1.4,half*2,PLATE)


def crown(s):
    s.section_name='Spine'
    # A shallow centre channel flanked by polished returns on the two sides.
    for u,v,length in ((119,78.9,76),(266,80.34,66),(320,80.34,40),
                       (379,80.34,76),(445,80.34,52)):
        s.top(u,v,0,length,1.34,19,BLACK)
        s.top(u,v-.46,0,length-2,1.28,12.6,SLATE)
        for side in (-1,1):
            s.top(u,v-.12,side*10.4,length,1.85,3,PLATE)
            s.top(u,v-.86,side*10.4,length-1.6,.6,.97,STEEL,.13)
    # Short, inlaid cap under the eye. Interrupt the long polished channels
    # with a stepped plate, two recessed heads and a fine centre witness.
    s.top(143,77.97,0,29,1.34,17.4,BLACK)
    s.top(143,77.58,0,26,1.03,14.4,PLATE)
    s.top(143,76.98,0,21,.58,5.5,RUBBER,.18)
    for side in (-1,1):
        x=side*5.31
        s.tube(vertex(x,152,77.5),vertex(x,152,76.84),1.53*UNIT,STEEL,count=12,edge=.00032)
        s.tube(vertex(x,152,76.93),vertex(x,152,76.7),1.1*UNIT,BLACK,count=8)
        s.top(152,76.63,x,.41,.27,1.54,LIP,.08)
        s.top(168,75.58,side*10,10,.88,2.2,PLATE)
    for u in (141,144,147,150):
        s.top(u,76.65,0,1.3,.38,4.6,SLATE,.14)
    for u in (241,296,305,335,347,412,425,465):
        for side in (-1,1):
            s.tube(vertex(side*4,u,79.7),vertex(side*4,u,78.99),1.27*UNIT,LIP,count=8)
            s.tube(vertex(side*4,u,79.09),vertex(side*4,u,78.88),.69*UNIT,BLACK,count=6)
    for u in (283,288,293,392,397,402,407):
        s.top(u,79.16,0,1.48,.5,9,RUBBER,.12)

    s.section_name='Sights'
    s.top(203,77.4,0,40,2.4,27,LIP,.72)
    s.top(203,76.1,0,24,2.1,23,RUBBER,.44)
    for side in (-1,1):
        s.panel([(192,76.6),(196,71),(207,71),(215,76.6)],3.7,GREEN,.56,side*7.9)
        s.panel([(193,76.4),(196.4,71.9),(198,71.9),(195,76.4)],3.45,BLACK,.28,side*7.9)
        s.top(195.1,73.5,side*6.8,1.68,1.36,2.85,0x68b5ad,.26,LIGHT)
    s.top(445,78.5,0,13,2.4,11,RUBBER)
    s.top(446,75.6,0,5.6,4.7,2.6,BLACK)
    s.top(444,73.95,0,1.8,1.8,2.34,SILVER,.2)


def magazine(s):
    # The cell and its collar share joint 12 with the rest of the rifle.
    # Only the viewmodel separates the CELL finish during a reload.
    s.section_name='Cell'
    s.panel([(185,165),(225,124),(245,143),(205,183)],10.7,RUBBER,1.24,mat=CELL)
    s.skin([(188,165),(214,138),(233,155),(206,181)],10.56,1.25,SLATE,.46,CELL)
    s.line((190,165),(213.5,141),1.14,11.76,LIP,mat=CELL)
    s.line((199,170),(208,178.5),1.56,11.76,BLACK,mat=CELL)
    s.panel([(185,164.5),(188,161.5),(208.5,181),(205,184)],11.7,BLACK,.67,mat=CELL)
    s.panel([(209,140),(217,132),(237,151),(229,159)],13,STEEL,.8,mat=CELL)
    s.panel([(216,133),(221,128),(241,146),(236,152)],12.3,SLATE,.65,mat=CELL)
    s.line((218,132),(236.7,149),1,12.23,SILVER,mat=CELL)
    s.line((210,140),(229,158),1.25,12.94,PLATE,mat=CELL)
    s.pin(224,132,11.9,1.3,BLACK,CELL)
    s.pin(236,143,11.9,1.3,BLACK,CELL)


def model(s=None):
    if s is None:
        s=Rifle()
    stock(s)
    body(s)
    crown(s)
    magazine(s)
    return s


def hands():
    """Only these sleeves are camera-local. The field suits use arm IK."""
    s=Shapes()
    e,t=s.ell,s.tube
    cloth=0x343b3c
    cuff=(-.071,-.065,-.076)
    elbow=(-.226,-.229,.234)
    s.joint=3
    t(elbow,cuff,.081,cloth,SOFT,18,.049,.008)
    for i in range(8):
        e((-.089-.0125*i,-.084-.013*i,-.041+.025*i),
          (.056+i*.0022,.052+i*.0024,.031),0x303536 if i%3 else RUBBER,SOFT,14,7,-.31,.04)
    t((-.115,-.112,.012),(-.088,-.084,-.041),.068,RUBBER,SOFT,16,.061,.005)
    t((-.107,-.104,-.005),(-.095,-.091,-.029),.069,PLATE,IRON,16,.065,.003)
    bracer(s,cuff,elbow,.063,.03)
    # Index to little finger, curled beneath the sloping hand rest.
    s.joint=2
    e(cuff,(.041,.039,.043),RUBBER,SOFT)
    e((-.047,-.045,-.099),(.036,.037,.06),RUBBER,SOFT,16)
    e((-.047,-.03,-.112),(.022,.035,.057),cloth,SOFT,16)
    for i in range(4):
        z=-.152+i*.021
        y=-.043-i*.0024
        e((-.045,y,z),(.021,.025,.013),0x363b3e,SOFT)
        e((-.058,y+.007,z),(.014,.019,.012),RUBBER,SOFT)
        e((-.067,y+.007,z),(.009,.015,.010),PLATE,IRON)
        e((-.007,y-.009,z),(.042,.014,.012),RUBBER,SOFT)
        e((.032,y+.005,z),(.013,.022,.012),cloth,SOFT)
        e((.034,y+.019,z-.003),(.012,.012,.011),RUBBER,SOFT)
    t((-.052,-.026,-.074),(-.041,.006,-.119),.018,RUBBER,SOFT,12,.014,.003)
    e((-.052,-.026,-.074),(.019,.019,.018),RUBBER,SOFT)
    e((-.041,.007,-.131),(.014,.015,.03),cloth,SOFT)
    e((-.052,.009,-.13),(.006,.011,.019),RUBBER,SOFT)
    # The rear hand stays on the grip while the support hand reaches down.
    s.joint=0
    t((.129,-.202,.383),(.047,-.074,.133),.076,cloth,SOFT,16,.046,.006)
    e((.034,-.062,.111),(.035,.047,.046),RUBBER,SOFT,16)
    t((.038,-.039,.137),(-.026,-.034,.122),.018,cloth,SOFT,12,.016)
    e((-.026,-.034,.122),(.018,.017,.024),cloth,SOFT)
    e((-.027,-.03,.102),(.014,.014,.024),RUBBER,SOFT)
    for i in range(4):
        y=-.032-i*.019
        z=.072+i*.009
        e((.009,y,z),(.039,.013,.018),RUBBER,SOFT)
        e((-.02,y,z+.008),(.014,.012,.019),cloth,SOFT)
        e((.041,y,z+.009),(.014,.012,.017),PLATE,IRON)
    return s


def build(out=Path('assets')):
    model().write(out/'rifle.mesh')
    hands().write(out/'sleeve.mesh')


if __name__=='__main__':
    build()
