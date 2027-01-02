"""Enfeil shield breaker, a rigid, two-hand field projector.

All stations use the same local datum as the squad rig. U runs towards
the illuminated face and V down. The two grips and the mouth are shared
with the game via the mesh header. Only the exterior is represented.
"""
from pathlib import Path
import struct
from profiles import Prop, IRON, SOFT, CELL, LIGHT, BLACK, STEEL

SEAL=0x23252a
SLATE=0x383c3e
RIM=0x535550
COWLING=0x776b5c
BRONZE=0x8d7b65
DUST=0xa0937f
CERAMIC=0xe6d6ad
EDGE=0xc9bb9a
COPPER=0xb57744
AMBER=0xffb345
WHITE=0xffedb5

# Hand centres in (across, down, forward), in the local drawing.
LEFT=(-91,85,12)
RIGHT=(23,72,-158)
TIP=(0,0,521)


def section(s,levels,col,mat=IRON):
    """Octagonal stations with separate crown and keel chamfers."""
    rings=[]
    for u,h,t,b,cap,base in levels:
        row=[(-h+cap,t),(h-cap,t),(h,t+cap),(h,b-base),
             (h-base,b),(-h+base,b),(-h,b-base),(-h,t+cap)]
        rings.append([s.point(x,u,v) for x,v in row])
    s.loft(rings,col,mat,.945)


def shoulder(s):
    s.section_name='Shoulder pad'
    section(s,[(-460,59,-91,32,19,21),(-452,67,-100,41,20,20),
               (-429,70,-103,43,21,21),(-422,64,-99,40,19,19)],SEAL,SOFT)
    s.top(-459,-30,0,5,99,82,BLACK,2,SOFT)
    for i in range(7):
        s.top(-462,-66+12*i,0,5,6,74-abs(3-i)*5,SLATE,1.8,SOFT)
    section(s,[(-434,70,-108,44,21,19),(-425,79,-118,53,24,23),
               (-402,79,-118,53,24,23),(-398,76,-115,50,24,23)],RIM)
    section(s,[(-426,80,-119,55,26,22),(-418,82,-121,57,26,22),
               (-410,82,-121,57,26,22),(-407,78,-117,53,26,22)],DUST)
    s.section_name='Mantle'
    section(s,[(-405,76,-117,52,22,21),(-384,92,-136,64,28,21),
               (-254,92,-136,64,28,21),(-223,85,-132,34,25,16),
               (-213,77,-125,21,20,14)],COWLING)
    s.skin([(-382,-108),(-330,-108),(-280,-41),(-280,41),(-368,41),
            (-386,20),(-386,-91)],91.5,3.8,BRONZE,1.3)
    s.line((-376,-95),(-348,-95),3,95,SLATE,1)
    s.line((-367,30),(-311,30),2.5,95,SLATE,1)
    s.pin(-369,-80,95.3,5.6)
    s.pin(-369,15,95.3,5.6)
    # The ivory step folds around the crown and breaks over the cheek.
    section(s,[(-342,88,-135,61,25,22),(-336,95,-142,67,30,22),
               (-266,95,-142,67,30,22),(-261,90,-137,62,29,22)],EDGE)
    s.skin([(-335,-114),(-262,-114),(-211,-118),(-167,-99),(-168,-86),
            (-247,-87),(-247,39),(-266,48),(-335,48),(-335,-21),
            (-309,-21),(-309,-60)],91,10,CERAMIC,2.4,CELL)
    s.line((-269,-101),(-269,43),3.7,100.8,SLATE,1.4)
    s.line((-269,-100),(-191,-101),3.1,100.7,SLATE,1.3)
    s.top(-269,-141.5,0,3.4,2.6,121,SLATE)
    s.pin(-256,-74,101,4.7,RIM)
    s.pin(-318,31,101,4.7,RIM)
    # A recessed amber gauge on the back of the mantle.
    s.top(-373,-137,0,54,10,89,SLATE,2)
    s.top(-372,-142,0,42,4,73,BLACK,1)
    for j in range(4):
        s.top(-373,-144,j*15-22.5,22,2,10,AMBER,1,LIGHT)


def yoke(s):
    s.section_name='Carry arch'
    # Two clearly open spaces below the grip and its upper return.
    s.panel([(-286,-138),(-277,-181),(-256,-207),(-236,-207),(-229,-179),
             (-245,-167),(-248,-130)],33,SLATE,4)
    s.panel([(-103,-172),(-72,-172),(-46,-124),(-70,-114),(-98,-152)],32,RIM,3.6)
    s.panel([(-263,-205),(-233,-215),(-97,-199),(-62,-175),(-71,-159),
             (-114,-167),(-255,-183)],36,SEAL,4,mat=SOFT)
    s.skin([(-262,-204),(-236,-217),(-114,-203),(-78,-193),
            (-59,-177),(-72,-167),(-103,-180),(-245,-195)],34.5,6.6,BRONZE,1.8)
    s.line((-239,-204),(-104,-188),3.5,40.5,DUST,1)
    for i in range(6):
        u=-210+i*14
        s.line((u,-192+i*1.6),(u-5,-179+i*1.6),4,35.6,BLACK,1.6,SOFT)
    s.pin(-245,-201,41.1,4.3)
    s.pin(-90,-186,41.1,4.3)
    # The contact pad stays on the housing when the arch lifts away.
    s.section_name='Flank armour'
    s.top(-189,-137,0,94,12,76,SLATE,3)
    s.top(-193,-143,0,72,5,60,BLACK,2)
    for x in (-19,19):
        s.top(-195,-146,x,51,2,5,COPPER,1)


def casing(s):
    s.section_name='Flank armour'
    section(s,[(-268,82,-133,14,24,8),(-202,89,-133,10,25,10),
               (-122,89,-127,10,24,10),(56,88,-109,24,22,14),
               (152,83,-91,39,20,16),(426,72,-50,37,18,16),
               (497,56,-35,31,13,12)],SLATE)
    # A long cast side with a cut-away over the hand well.
    s.skin([(-256,-108),(-192,-109),(54,-88),(173,-60),(362,-40),
            (439,-26),(452,13),(145,29),(87,19),(37,5),
            (-191,-3),(-222,10),(-247,38),(-256,38)],64,28,COWLING,5.4)
    s.skin([(-242,-76),(-170,-87),(-125,-81),(-66,-29),(-69,-10),
            (-209,-16),(-237,24),(-242,24)],91,4.8,0x645b51,1.4)
    s.line((-210,-74),(-166,-77),4.8,95.4,RIM,1.1)
    # Carved side channel, four ceramic marks and a flush luminous inset.
    s.skin([(-147,-87),(46,-71),(92,-44),(-83,-54),(-105,-58)],91.5,2.5,SLATE,.9)
    s.line((-118,-77),(-35,-70),4,93.8,EDGE,.7)
    for u in (-28,-17,-6,5):
        s.line((u,-69+(u+28)*.08),(u+6,-59+(u+28)*.08),5,93.6,AMBER,1,LIGHT)
    s.line((74,-30),(426,-16),2,91.8,BRONZE,.7)
    s.line((103,-70),(169,-50),2.6,91.7,RIM,.96)
    s.line((169,-50),(389,-29),2.6,91.8,RIM,.7)
    # Split diamond cut into the long armour panel.
    for sign in (-1,1):
        u=305
        s.skin([(u+sign*3,-11),(u+sign*26,-.5),(u+sign*3,11),
                (u+sign*11,-.5)],91.7,1.3,EDGE,.35,CELL)
    for j in range(3):
        s.line((350+j*8,-7),(356+j*8,6),3.7,91.9,RIM,.6)
    for u,v in ((-185,-42),(-60,-23),(83,-12),(193,-5),(410,-2)):
        s.pin(u,v,92 if u!=-185 else 95.8,5.8,STEEL)
    # Inset heat sinks along the spine.
    s.panel([(-136,-120),(-99,-135),(55,-119),(114,-103),(111,-85),
             (-118,-103)],54,RIM,3.8)
    s.panel([(-92,-130),(76,-113),(77,-117),(-83,-135)],40,BLACK,1.3)
    for j in range(9):
        s.top(-76+j*16,-135+j*1.63,0,8,7.5,72,BRONZE,2.2)
    for x in (-49,49):
        s.panel([(-114,-130),(-101,-140),(55,-123),(83,-113),(71,-105),
                 (-102,-121)],4.7,DUST,1.65,x)


def well(s):
    s.section_name='Hand well'
    # Rear hand sits in the open arch, its fingers clear of the armour.
    s.panel([(-244,2),(-123,0),(-122,14),(-187,16),(-207,44),(-209,93),
             (-125,103),(-118,125),(-219,118),(-250,83)],48,SLATE,4)
    s.panel([(-164,-12),(-118,-8),(-148,114),(-195,108)],22,SEAL,6,mat=SOFT)
    s.skin([(-155,18),(-134,17),(-154,98),(-181,97)],21,4,BLACK,1,SOFT)
    for i in range(5):
        s.line((-174+i*3,87-12*i),(-154+i*3,90-12*i),3,24.5,RIM,1.5,SOFT)
    s.panel([(-158,102),(-46,104),(-23,78),(-25,7),(27,9),(31,96),
             (-39,132),(-155,125)],39,RIM,4.5)
    s.skin([(-149,107),(-44,109),(-16,77),(-17,5),(21,8),(20,79),
            (-31,127),(-143,121)],38,6,DUST,2)
    s.pin(-4,70,44,6.3)
    s.panel([(-132,9),(-91,10),(-102,26),(-111,44),(-112,68),(-123,51),
             (-122,29)],12,BLACK,2.8)
    s.section_name='Support grip'
    # A separate left-hand grip hangs from the side of the shroud.
    s.panel([(8,-1),(106,-10),(123,62),(93,102),(46,106),(9,81)],59,SEAL,5)
    s.skin([(25,7),(103,9),(119,64),(84,103),(60,101),(35,73)],58,9,RIM,2.6)
    s.top(12,21,-68,82,33,66,RIM,5.5)
    s.top(12,18,-98,61,23,14,BRONZE,4)
    s.tube(s.point(-86,12,29),s.point(-88,12,136),.022,SEAL,SOFT,12,.024,.004)
    for v in range(44,131,12):
        s.tube(s.point(-86-v*.014,12,v),s.point(-86-v*.014,12,v+4),
               .0248,BLACK,SOFT,12,edge=.0012)
    s.top(12,136,-88,59,13,54,RIM,4)
    s.top(13,141,-88,50,9,47,BLACK,2.5,SOFT)


def vanes(s):
    s.section_name='Split crown'
    # Two tapered fins separated by an open channel, with a triangular
    # slit under each fin. The outer facets pick up the sky in the rain.
    section(s,[(53,74,-108,0,19,18),(91,76,-132,4,27,17),
               (187,74,-124,8,24,16),(228,66,-81,14,18,14)],RIM)
    for x in (-52,52):
        s.panel([(67,-101),(87,-134),(185,-131),(296,-108),(481,-63),
                 (519,-39),(501,-25),(423,-34),(371,-68),(178,-103),
                 (119,-94)],26,BRONZE,5,x)
        s.panel([(84,-129),(94,-140),(182,-137),(297,-113),
                 (484,-68),(509,-50),(466,-58),(179,-123)],18,DUST,2.4,x)
        s.panel([(116,-98),(176,-97),(307,-69),(411,-44),(420,-31),
                 (395,-14),(204,-29),(144,-69)],16,BLACK,2.2,x)
        s.panel([(187,-87),(353,-51),(401,-27),(269,-47),(203,-61)],
                18,SLATE,1.8,x)
        s.panel([(166,-99),(317,-65),(352,-54),(204,-77)],
                17,COPPER,1.4,x)
        s.panel([(194,-92),(277,-73),(284,-67),(207,-82)],19,AMBER,1.2,x,LIGHT)
        for i in range(5):
            u=171+19*i
            s.panel([(u,-99+i*4),(u+6,-98+i*4),(u+22,-58+i*3),
                     (u+13,-59+i*3)],22,RIM,2,x)
    s.skin([(81,-119),(101,-124),(158,-119),(177,-110),
            (103,-111),(86,-103)],77.4,3.8,SLATE,1)
    s.pin(115,-116,81.2,4.2)
    s.pin(401,-75,78,4.6,RIM)
    s.section_name='Keel'
    section(s,[(70,50,12,80,10,12),(140,71,7,128,16,19),
               (265,72,5,138,20,20),(448,69,5,116,14,18),
               (506,54,-8,99,10,11)],SEAL)
    s.panel([(65,26),(147,6),(441,14),(496,44),(505,88),(449,108),
             (299,123),(150,111),(102,78)],76,SLATE,5)
    s.skin([(80,6),(363,12),(438,3),(469,20),(482,48),(328,54),
            (293,73),(122,67)],72,17,0x645e54,3.8)
    s.skin([(114,67),(288,74),(328,56),(470,53),(477,93),(319,112),
            (264,129),(145,115)],71,12,RIM,3.2)
    s.line((94,32),(411,34),7,88.6,BLACK,1)
    s.line((111,32),(306,33),1.9,89.3,EDGE,1)
    s.line((305,105),(456,87),4,82.5,SEAL,1.2)
    s.skin([(129,75),(246,82),(223,105),(155,99)],81,5,BLACK,1.4)
    for i in range(5):
        u=146+i*16
        s.line((u,80+i),(u+10,99+i),6,85.6,STEEL,1.8)
    s.pin(142,53,89,5)
    s.pin(426,44,89,5)
    s.panel([(122,101),(251,125),(305,123),(363,111),(483,95),(502,88),
             (496,105),(273,145),(163,140)],53,BLACK,3.8)
    for x in (-41,41):
        s.panel([(143,127),(251,135),(363,119),(452,105),(450,116),
                 (267,148),(168,142)],9,COWLING,2.1,x)
    # The recessed copper rails lift out with the two upper fins.
    s.section_name='Split crown'
    for x in (-17,0,17):
        s.panel([(219,-76),(399,-49),(470,-31),(467,-21),(206,-43)],
                6,COPPER,1.6,x)


def face(s):
    s.section_name='Emitter'
    section(s,[(426,72,-42,94,16,14),(449,84,-50,106,23,20),
               (475,84,-50,106,23,20),(485,76,-47,98,19,18)],COWLING)
    section(s,[(469,81,-47,103,23,18),(475,85,-51,107,23,18),
               (483,85,-51,107,23,18),(487,80,-46,102,22,18)],DUST)
    section(s,[(480,77,-47,102,22,17),(489,80,-48,102,22,17),
               (507,80,-48,102,22,17),(513,74,-42,96,18,15)],RIM)
    section(s,[(509,70,-38,90,18,14),(515,66,-34,86,17,14)],BLACK,SOFT)
    s.skin([(452,-21),(464,-14),(475,26),(470,78),(448,85),
            (443,46)],82,10,BRONZE,2)
    s.pin(459,57,92,5.4)
    # A single luminous seam crosses both cheeks and the emitter face.
    s.line((464,0),(505,0),12,78.5,BLACK,3.2)
    s.line((480,0),(504,0),4,81,AMBER,1.6,LIGHT)
    for side in (-1,1):
        s.top(509,0,side*70,11,7,14,COPPER,2)
        s.top(516,1,side*59,8,14,13,BRONZE,2)
    s.top(514,0,0,8,37,110,RIM,3.5)
    s.top(517,0,0,4,27,102,COPPER,1.5)
    s.top(519,0,0,3,18,97,AMBER,1,LIGHT)
    s.top(520,0,0,2,7,92,WHITE,.6,LIGHT)
    # Hexagonal sunk cells. All luminous surfaces share one shader tag.
    for j in range(3):
        for i in range(5-j%2):
            x=23*(i-2)+11.5*(j%2)
            v=32+j*19
            for u,r,col,mat in ((516,11.1,BRONZE,IRON),(517.7,9.4,SEAL,SOFT),
                                (518.2,6.8,AMBER if j==1 else COPPER,LIGHT if j==1 else CELL)):
                s.tube(s.point(x,u-2.2,v),s.point(x,u,v),r*.001,col,mat,6)
    for x in (-37,37):
        s.top(515,-25,x,5,6,26,EDGE,1.4)


def model(s=None):
    if s is None:
        s=Prop()
    shoulder(s)
    casing(s)
    yoke(s)
    well(s)
    vanes(s)
    face(s)
    # Store signed offsets and a symmetric half box around the rig origin.
    points=(struct.unpack_from('<3f',v) for v in s.vertices)
    extents=[max(map(abs,column)) for column in zip(*points)]
    struct.pack_into('<4s13h',s.header,16,b'BRK1',*(round(x*1000)+1 for x in extents),9200,
                     *(v for x,down,u in (LEFT,RIGHT,TIP) for v in (x,-down,-u)))
    return s


if __name__=='__main__':
    model().write(Path('assets/breaker.mesh'))
