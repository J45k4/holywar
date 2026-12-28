"""Small modelling helpers for the squad and first-person equipment.

Coordinates are metres, Y up. Supply nonintersecting ring endpoints. Flat
faces share hardened normals and rounded edges have explicit bevel geometry.
"""
from math import cos, sin, pi
from mesh import Mesh, add, sub, dot, cross, unit, mul


class Shapes(Mesh):
    joint=0
    pieces=0

    def loft(self, rings, col, mat=1, smooth=.78, cap=True):
        """Create a skin between cross sections ordered around the tangent."""
        size=len(rings[0])
        verts=[p for ring in rings for p in ring]
        n=len(verts)
        faces=[]
        for i in range(len(rings)-1):
            for j in range(size):
                a=i*size+j
                b=i*size+(j+1)%size
                faces.extend(((a,b,a+size),(a+size,b,b+size)))
        if cap:
            for j in range(1,size-1):
                faces.extend(((0,j+1,j),(n-size,n-size+j,n-size+j+1)))
        self.solid(verts,faces,col,mat,self.joint,smooth)
        self.pieces+=1

    def tube(self,a,b,r,c,mat=1,count=12,r2=None,edge=0):
        axis=sub(b,a)
        length=dot(axis,axis)**.5
        w=unit(axis)
        x=unit(cross((0,1,0) if abs(w[1])<.9 else (0,0,1),w))
        y=cross(w,x)
        if r2 is None:
            r2=r
        sections=[(0,r),(length,r2)]
        if edge:
            edge=min(edge,r*.65,r2*.65,length*.34)
            sections=[(0,r-edge),(edge,r),(length-edge,r2),(length,r2-edge)]
        directions=[add(mul(x,cos(i*2*pi/count)),mul(y,sin(i*2*pi/count))) for i in range(count)]
        rings=[[add(add(a,mul(w,h)),mul(d,rad)) for d in directions] for h,rad in sections]
        self.loft(rings,c,mat)

    def ell(self,center,radii,col,mat=2,count=12,lat=7,lean=0,tilt=0):
        x,y,z=center
        rx,ry,rz=radii
        rings=[]
        for k in range(lat+1):
            phi=(k/lat-.5)*(pi-.105)
            h=sin(phi)*ry
            w=cos(phi)
            rings.append([(x+h*tilt+rx*cos(i*2*pi/count)*w,y+h,
                           z+lean*h-rz*sin(i*2*pi/count)*w) for i in range(count)])
        self.loft(rings,col,mat,.44)

    def section(self,levels,col,mat=2,count=14,offset=0):
        # x, y, z, width radius and depth radius, from bottom to top.
        rings=[[(x+rx*cos(i*2*pi/count+offset),y,z-rz*sin(i*2*pi/count+offset))
                for i in range(count)] for x,y,z,rx,rz in levels]
        self.loft(rings,col,mat,.54)

    def box(self,center,extent,c,bevel=.002,mat=1,rx=0,ry=0,rz=0):
        w,h,d=mul(extent,.5)
        edge=min(bevel,w*.62,h*.62,d*.62)
        sx,cx=sin(rx),cos(rx)
        sy,cy=sin(ry),cos(ry)
        sz,cz=sin(rz),cos(rz)

        def transform(x,y,z):
            y,z=y*cx-z*sx,z*cx+y*sx
            x,z=x*cy+z*sy,z*cy-x*sy
            x,y=x*cz-y*sz,y*cz+x*sz
            return add(center,(x,y,z))

        # Clipped corners on all 12 edges. Small edge rolls catch the sky.
        rings=[]
        for z,shrink in ((-d,edge),(-d+edge,0.),(d-edge,0.),(d,edge)):
            X,Y=w-shrink,h-shrink
            e=edge-shrink*.75
            ring=[(-X+e,-Y),(X-e,-Y),(X,-Y+e),(X,Y-e),
                  (X-e,Y),(-X+e,Y),(-X,Y-e),(-X,-Y+e)]
            rings.append([transform(x,y,z) for x,y in ring])
        self.loft(rings,c,mat,.85)

    def frame(self,center,outer,bore,depth,col):
        # Rounded rectangular open hood and a smaller matte inner lip.
        def loop(wh,r,z):
            pts=[]
            for q in range(4):
                x=(wh[0]*.5-r)*(1 if q in (0,3) else -1)
                y=(wh[1]*.5-r)*(1 if q in (0,1) else -1)
                for t in range(6):
                    a=(q+t/5)*pi*.5
                    pts.append(add(center,(x+r*cos(a),y+r*sin(a),z)))
            return pts
        near=depth*.5
        loops=[loop(outer,.012,-near+.002),loop(outer,.012,near-.002),
               loop(sub(outer,(.004,.004)),.011,near),loop(add(bore,(.002,.002)),.009,near),
               loop(bore,.008,near-.001),loop(bore,.008,-near+.001),
               loop(add(bore,(.003,.003)),.009,-near),loop(sub(outer,(.004,.004)),.011,-near)]
        self.loft(loops+[loops[0]],col,1,.87,False)
