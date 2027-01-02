"""Closed bevelled profiles shared by the Enfeil handheld props."""
from math import hypot
from shapes import Shapes

IRON, SOFT, CELL, LIGHT=1,2,3,4
BLACK=0x11161a
STEEL=0x899498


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


class Prop(Shapes):
    # Local X goes across the shell. U increases towards -Z and V down.
    unit=.001
    origin=(0,0)
    joint=12
    section_name='Shell'

    def point(self,x,u,v):
        return x*self.unit,(self.origin[1]-v)*self.unit,(self.origin[0]-u)*self.unit

    def panel(self,loop,half,col,edge=.7,x=0,mat=IRON):
        """Extrude a side profile. Separate bevel faces catch glancing light."""
        if sum(turn((0,0),a,b) for a,b in zip(loop,loop[1:]+loop[:1]))<0:
            loop=loop[::-1]
        rim=list(inset(loop,edge)) if edge else loop
        rings=[(x-half,rim),(x+half,rim)]
        if edge:
            rings[1:1]=[(x-half+edge,loop),(x+half-edge,loop)]
        verts=[self.point(w,u,v) for w,row in rings for u,v in row]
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
            self.tube(self.point(side*(x-.3),u,v),self.point(side*(x+.48),u,v),
                      r*self.unit,colour,mat,10,edge=.00032)
            self.tube(self.point(side*(x+.44),u,v),self.point(side*(x+.60),u,v),
                      r*.49*self.unit,BLACK,mat,6)

    def top(self,u,v,x,length,height,width,col,edge=.48,mat=IRON):
        self.box(self.point(x,u,v),tuple(d*self.unit for d in (width,height,length)),col,edge*self.unit,mat)
