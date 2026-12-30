"""Full-size Atreides and Fremen tailoring patterns for PuppyCAD.

Generate a new design with cad/infantry.sh --design. Keep edits in the
.pcad file; the normal export imports the geometry edited in PuppyCAD.
"""
import json
from collections import Counter
from math import cos, sin, hypot, pi
from pathlib import Path
import sys
sys.path.insert(0,str(Path(__file__).resolve().parents[1]/'tools'))

import squad
import armour as kit
from finishing import PORTRAIT, portrait, swords
from mesh import add, sub, mul, cross, unit, dot
from kit_pose import cad, placement, rotation

NAMES=('Cuirass','Head','L thigh','L greave','L boot','R thigh','R greave','R boot',
       'L shoulder','R shoulder','L bracer','R bracer','Equipment','Back')
MATERIALS={1:'Fitting',2:'Suit',3:'Grip',4:'Edge',5:'Fastener',7:'Ivory',12:'Lamp',13:'Plate',14:'Rim',15:'Seal',
           16:'Face',17:'Hair',18:'Ear',19:'Kestrel',20:'Sight',21:'Linen',
           22:'Hood',23:'Stillsuit',24:'Hose',25:'Buckle',26:'Cannula',27:'Mask'}
# The body and head groups here match wearKit in game/shaders/common.glsl.
# Only the house armour is issued in the Enfeil mission.
VARIANTS=(
    ('Atreides', {0,kit.HOUSE,kit.HELM,kit.SEALED},set()),
    ('Fremen', {0,kit.DESERT,kit.OPEN},{kit.MASK}),
    ('Atreides scout', {0,kit.HOUSE,kit.OPEN,kit.HELM,kit.LIFTED},set()),
    ('Fremen filter', {0,kit.DESERT,kit.OPEN},{kit.PLUG}),
    ('Fremen patrol', {0,kit.DESERT,kit.OPEN,kit.BARE},{kit.MASK,kit.HOOD}),
    ('Assault veteran', {0,kit.HOUSE,kit.OPEN,kit.BARE},set()),
)
PLANES=[dict(id='plane-'+name,type='referencePlane',name=name.title(),plane=axis)
        for name,axis in [('top','XY'),('front','XZ'),('right','YZ')]]

def coords(p):
    return [round(v,5) for v in p]

def xyz(p):
    return dict(zip('xyz',coords(p)))

def xy(p):
    return dict(zip('xy',coords(p)))

def centre(vertices):
    return tuple((min(a)+max(a))/2 for a in zip(*vertices))

def tool(kind,**args):
    return [dict(id='native-tool-1',type='solidTool',kind=kind,operation='newBody',**args)]

def sketch(nodes,loop,name,plane='top'):
    n=len(nodes)
    sk='sketch-'+str(n)
    nodes.append(dict(type='sketch',name=name,id=sk,targetId='plane-'+plane,
                      relations=[],variables=[],dimensions=[]))
    for j,(p,q) in enumerate(zip(loop,loop[1:]+loop[:1])):
        nodes.append(dict(type='sketchLine',id=f'edge-{n}-{j}',sketchId=sk,p0=xy(p),p1=xy(q)))
    return dict(sketchId=sk,profileId=sk+'-profile-1')

def ellipse(cx,cy,rx,ry,z):
    # Equal chord lengths register the same meridians on every sketch.
    # Otherwise the loft inserts small slivers at nearly coincident
    # perimeter fractions when the width-to-depth ratio changes.
    def quadrant(step):
        angles=[0.]
        for _ in range(5):
            a=angles[-1]
            lo,hi=a,a+pi/2
            for _ in range(34):
                b=(lo+hi)*.5
                if hypot(rx*(cos(b)-cos(a)),ry*(sin(b)-sin(a)))<step:
                    lo=b
                else:
                    hi=b
            angles.append((lo+hi)*.5)
        return angles
    lo,hi=0,max(rx,ry)
    for _ in range(38):
        step=(lo+hi)*.5
        a=quadrant(step)
        if a[-1]<pi/2:
            lo=step
        else:
            hi=step
    a[-1]=pi/2
    half=a[:-1]+[pi-t for t in reversed(a[1:])]
    return [(cx+rx*cos(t),cy+ry*sin(t),z) for t in half+[t+pi for t in half]]


def loft(rings):
    nodes=[]
    refs=[]
    for i,ring in enumerate(rings):
        ref=sketch(nodes,ring,'Section '+str(i+1))
        refs.append(dict(**ref,offset=round(ring[0][2],5),startVertex=0))
    nodes.append(dict(id='native-loft-1',type='loft',operation='newBody',profiles=refs,interpolation='ruled'))
    return nodes

def revolve(profile):
    nodes=[]
    ref=sketch(nodes,profile,'Axial section','right')
    nodes.append(dict(id='native-revolve-1',type='revolve',operation='newBody',angle=360,
                      axis=dict(a=xy((0,0)),b=xy((0,1))),**ref))
    return nodes

def pauldron(rings):
    # Fit the shoulder over a 4 by 4 Bézier control net. The two
    # interior rows sit above the finished surface to hold the arch.
    net=[]
    for i in (0,1,3,4):
        row=rings[i]
        a,b=row[0],row[6]
        z=row[3][2]
        rise=(2*z-a[2]-b[2])/6
        one,two=kit.between(a,b,.28),kit.between(a,b,.72)
        net.append([coords(a),coords((*one[:2],z+rise)),coords((*two[:2],z+rise)),coords(b)])
    return tool('bezier-patch',controls=net,thickness=9,uSegments=12,vSegments=10)

class Pattern(squad.Kit):
    portrait=portrait

    def __init__(self):
        super().__init__()
        self.parts=[]
        self.rows=[]
        self.count=Counter()
        self.shapes={}

    def insert(self,c,mat,center,nodes,cosine,tag=''):
        if mat<32:
            mat+=self.layer
        prefix={kit.HOUSE:'Atreides ',kit.DESERT:'Fremen '}.get(mat&~31,'')
        label=prefix+' '.join(q for q in (NAMES[self.joint],self.label,tag or MATERIALS[mat&31]) if q)
        self.count[label]+=1
        name=label+' '+str(self.count[label]).zfill(2)
        # Repeated fittings reference one editable part per finish.
        key=(mat,c,json.dumps(nodes,sort_keys=True))
        number=len(self.rows)
        color=f'#{c:06x}'
        if key not in self.shapes:
            ident=f'part-{len(self.parts):03}'
            self.shapes[key]=ident
            nodes[-1]['name']=name
            history=[n['id'] for n in nodes if n['type']!='sketchLine']
            roots=[n['id'] for n in PLANES]+history
            data=dict(features=[],cad=dict(nodes=PLANES+nodes,rootNodeIds=roots),
                      tree=dict(orderedNodeIds=history,dirtySketchIds=[]))
            self.parts.append(dict(id=ident,type='part',name=name,color=color,data=data))
        # Bind the occurrence, not the part. A reused fastener may be on
        # either side of the rig. The label is free to change in the editor.
        pos=placement(self.joint,center)
        ident=f'kit-{self.joint}-{mat}-{round(1000*cosine)}-{number}'
        self.rows.append(dict(id=ident,partId=self.shapes[key],name=name,
            transform=dict(translation=xyz(pos),rotation=xyz(rotation(self.joint)))))

    def section(self,levels,col,mat=2,count=14,offset=0):
        centers=[cad(p[:3]) for p in levels]
        origin=centre(centers)
        loops=[ellipse(*sub(c,origin)[:2],r[3]*1000,r[4]*1000,c[2]-origin[2])
               for c,r in zip(centers,levels)]
        self.insert(col,mat,origin,loft(loops),.54,'Contour')

    def tube(self,a,b,r,c,mat=1,count=12,r2=None,edge=0):
        # Cuffs, ankle seals and neck rings are editable turned sections.
        if a[:1]==b[:1] and a[2]==b[2] and a[1]<b[1] and self.joint in (0,3,6):
            end=r if r2 is None else r2
            h=(b[1]-a[1])*1000
            x,y=r*1000,end*1000
            profile=[(0,0),(x,0),(y,h),(0,h)]
            if edge:
                e=min(edge*1000,x*.65,y*.65,h*.34)
                profile=[(0,0),(x-e,0),(x,e),(y,h-e),(y-e,h),(0,h)]
            self.insert(c,mat,cad(a),revolve(profile),.78,'Turned seal')
            return
        super().tube(a,b,r,c,mat,count,r2,edge)

    def loft(self,rings,col,mat=1,smooth=.78,cap=True):
        if self.label=='Shoulder' and len(rings[0])==14 and len(rings)==5:
            origin=centre([cad(p) for ring in rings for p in ring])
            levels=[[sub(cad(p),origin) for p in ring] for ring in rings]
            self.insert(col,mat,origin,pauldron(levels),.91,'Pauldron')
        elif not cap and rings[0]==rings[-1]:
            # Closed swept rings and the hollow collar have a continuous
            # inner lip. Reuse the first vertices along the closing seam.
            n=len(rings[0])
            verts=[p for ring in rings[:-1] for p in ring]
            origin=centre([cad(p) for p in verts])
            vertices=[coords(sub(cad(p),origin)) for p in verts]
            tri=[]
            for a in range(len(verts)):
                b=a-a%n+(a+1)%n
                c,d=(a+n)%len(verts),(b+n)%len(verts)
                tri.extend([a,b,c,c,b,d])
            self.insert(col,mat,origin,tool('repair-mesh',vertices=vertices,triangles=tri),smooth,'Rolled lip')
        elif mat==kit.SCARF:
            # Join each pair of pleats at the hem. A fan across this
            # corrugated section would put triangles outside the cloth.
            n=len(rings[0])
            vertices=[p for ring in rings for p in ring]
            faces=[]
            for i in range(len(vertices)-n):
                j=i-i%n+(i+1)%n
                faces.extend([(i,j,i+n),(j,j+n,i+n)])
            for i in range(n//2-1):
                j=n-1-i
                faces.extend([(i,j,i+1),(j,j-1,i+1)])
                a,b=i+len(vertices)-n,j+len(vertices)-n
                faces.extend([(a,a+1,b),(b,a+1,b-1)])
            self.solid(vertices,faces,col,mat,self.joint,smooth)
        else:
            super().loft(rings,col,mat,smooth,cap)

    def solid(self,verts,faces,col,mat=0,joint=0,cosine=.8):
        pts=[cad(p) for p in verts]
        origin=centre(pts)
        rel=[sub(p,origin) for p in pts]
        if mat==kit.INK:
            # Raise each stamp 0.6 mm from the plate.
            axis=mul(unit(cross(sub(rel[1],rel[0]),sub(rel[2],rel[0]))),.6)
            rel+=[add(p,axis) for p in rel]
        if (mat in (kit.OPEN+kit.FACE,kit.SCARF) or self.joint==12 and mat==7 or
                self.label=='Shoulder trim' and cosine==.928 or
                self.label=='Bracer shell' and cosine==.788 or
                cosine==.994 and self.label not in ('Sternum','Hip','Fauld')):
            # Preserve the sculpted sockets and pleats on non-convex skins.
            spec=tool('repair-mesh',vertices=list(map(coords,rel)),triangles=[i for f in faces for i in f])
        else:
            spec=tool('point-hull',points=list(map(coords,rel)))
        self.insert(col,mat,origin,spec,cosine)

    def document(self):
        items=[]
        for i,(name,layers,omit) in enumerate(VARIANTS):
            idx='infantry-'+str(i)
            instances=[]
            for r in self.rows:
                mat=int(r['id'].split('-')[2])
                layer=kit.OPEN if mat&~31==PORTRAIT else mat&~31
                if layer in layers and mat&31 not in omit:
                    instances.append(r)
            data=dict(id=idx,name=name,instances=instances,meshBudget='xl',connectors=[],mates=[],actuators=[])
            items.append(dict(id=idx,type='assembly',name=name,data=data))
        return dict(version=4,revision=0,items=items+self.parts,selectedPath=[0])

def main():
    s=squad.body(Pattern)
    squad.arms(s)
    swords(s)
    doc=s.document()
    Path(sys.argv[1]).write_text(json.dumps(doc,separators=(',',':'))+'\n')
    print(f'{len(s.parts)} editable parts, {len(s.rows)} mounting points, {len(VARIANTS)} configurations')

if __name__=='__main__':
    main()
