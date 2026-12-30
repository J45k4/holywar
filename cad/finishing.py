"""Model-space details for the full-size PuppyCAD figures.

In the game the face is textured and the hand carries a separate animated
weapon. In CAD the eyes, lips, nose and blades are actual coloured solids.
"""
from kit_pose import PALM, placement, cad, metres
from mesh import add, mul, unit, cross
from armour import between, cord, EDGE, LINER, HOUSE, DESERT
from wardens import edged, IVORY, STEEL, leather, bronze, iron, black

PORTRAIT=256


def portrait(s,rings):
    """Fit the relief to the mesh so edits to the cheekbones carry through."""
    def face(x,y,raise_by=0):
        def z(ring):
            for a,b in zip(ring,ring[1:]):
                if a[0]>=x>=b[0]:
                    return between(a,b,(x-a[0])/(b[0]-a[0]))[2]
            raise ValueError(f'Outside face section {x},{y}')
        for lo,hi in zip(rings,rings[1:]):
            if lo[0][1]<=y<=hi[0][1]:
                f=(y-lo[0][1])/(hi[0][1]-lo[0][1])
                return x,y,z(lo)*(1-f)+z(hi)*f-raise_by
        raise ValueError(f'Outside face {x},{y}')

    s.layer=PORTRAIT
    e,t=s.ell,s.tube
    for side in (-1,1):
        s.label='Eye'
        cx=.0324*side
        cy=1.659
        p=face(cx,cy,.0011)
        e(p,(.016,.0056,.0049),0x46668D,EDGE,16,7)
        e(add(p,(0,0,-.0048)),(.0059,.0054,.0019),0x164981,EDGE,18,8)
        e(add(p,(0,0,-.0064)),(.0027,.003,.001),0x0B1825,LINER,12,6)
        e(add(p,(.0012,.0014,-.0073)),(.0008,.00081,.0006),0xBBDAEF,EDGE,9,5)
        for up in (-1,1):
            lid=[]
            for j in range(9):
                f=j/4-1
                x=cx+side*.0175*f
                y=cy+.0017*f+up*.005*(1-f*f)
                lid.append(face(x,y,.0027+.0024*(1-f*f)))
            cord(s,lid,.0011 if up==1 else .00096,0x382C24 if up==1 else 0x97644A,LINER)
        s.label='Brow'
        brow=[face(side*x,h,.0015) for x,h in ((.01,1.671),(.021,1.674),(.035,1.679),
                                            (.045,1.68),(.056,1.676),(.063,1.67))]
        for j,(a,b) in enumerate(zip(brow,brow[1:])):
            t(a,b,.004-j*.0005,0x322921,LINER,9,.0035-j*.0005)
        s.label='Nostril'
        e(face(side*.009,1.612,.0014),(.0045,.0018,.0015),0x452F27,LINER,10,6)
        s.label='Lip'
        mouth=[(.0001,1.59),(.007,1.591),(.015,1.59),(.022,1.589),(.027,1.586)]
        for h,c,r in [(.0021,0x815042,.0026),(-.0022,0xA56D53,.0028),(0,0x5C372D,.0008)]:
            row=[face(side*x,y+h,.0024 if h else .004) for x,y in mouth]
            for j,(a,b) in enumerate(zip(row,row[1:])):
                t(a,b,r*(1-.18*j),c,LINER,8,r*(.82-.18*j))
    s.layer=0
    s.label=''


def swords(s):
    """Put a dark short sword and an ivory field knife through the right palm."""
    s.joint=12
    origin=metres(placement(11,cad(PALM[1])))
    axis=unit((.346,-.58,-.735))
    span=unit(cross((0,0,1),axis))
    def along(h):
        return add(origin,mul(axis,h))
    for group in (HOUSE,DESERT):
        s.layer=group
        s.label='Sword' if group==HOUSE else 'Knife'
        t=s.tube
        t(along(-.118),along(.088),.018,black,LINER,16,.019)
        for i in range(-10,9):
            t(along(i*.01),along(i*.01+.0062),.019,leather,LINER,14,.0195,.001)
        t(along(-.129),along(-.108),.024,iron,EDGE,16,.02,.003)
        t(along(-.13),along(-.123),.021,bronze,EDGE,16,.023,.001)
        t(along(.07),along(.092),.03,bronze,EDGE,16,.036,.002)
        t(along(.076),along(.085),.036,iron,EDGE,16,.038,.001)
        if group==HOUSE:
            t(add(along(.084),mul(span,-.063)),add(along(.084),mul(span,.063)),
                .012,iron,EDGE,10,.012,.002)
            edged(s,along(.089),axis,.038,.468,0x515960,STEEL)
        else:
            edged(s,along(.089),axis,.028,.245,0xF5E3BC,IVORY,.043)
    s.layer=0
    s.label=''
