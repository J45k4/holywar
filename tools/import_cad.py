"""Import the closed, positioned occurrences produced by PuppyCAD's 3MF writer."""
import json
import struct
import sys
import xml.etree.ElementTree as ET
import zipfile
from collections import Counter
from pathlib import Path
from mesh import Mesh, dot, cross, sub, mul, add, unit


def mm(v):
    return [round(x*1000) for x in v]


def center(points):
    return tuple((min(a)+max(a))/2 for a in zip(*points))


def build(root):
    doc=json.loads((root/'project.json').read_text())
    parts={i['id']:i for i in doc['items']}
    assembly=next(i for i in doc['items'] if i['name']=='Rain Spire')
    rows=assembly['data']['instances']
    colors={i['name']:i.get('color',parts[i['partId']]['color']) for i in rows}
    with zipfile.ZipFile(root/'spire.3mf') as f:
        model=ET.fromstring(f.read('3D/3dmodel.model'))
    assert model.get('unit')=='millimeter' and all('transform' not in e.attrib for e in model.findall('.//{*}item'))
    geo={}
    mesh=Mesh()
    solids=[]
    for obj in model.findall('.//{*}object'):
        name=obj.get('name')
        assert name in colors and name not in geo, name
        # 1:100 model millimetres -> full scale metres. Z-up to Y-up.
        vertices=[(float(v.get('x'))*.1,float(v.get('z'))*.1,-float(v.get('y'))*.1)
                  for v in obj.findall('.//{*}vertex')]
        faces=[tuple(int(t.get(k)) for k in ('v1','v2','v3')) for t in obj.findall('.//{*}triangle')]
        edges=Counter((i,j) for f in faces for i,j in zip(f,f[1:]+f[:1]))
        assert edges and all(n==1 and edges[j,i]==1 for (i,j),n in edges.items()), f'Open edge on {name}'
        volume=sum(dot(vertices[a],cross(vertices[b],vertices[c])) for a,b,c in faces)/6
        assert volume>0, (name,volume)
        geo[name]=vertices
        joint=0
        if name.startswith('M') and name[1].isdigit():
            station, label=name.split()
            number=int(station[1:])
            assert 1<=number<=5, name
            joint=number+10 if label in ('Base','Ring') else number
        if name=='Sensor': joint=16
        if name.startswith('Light '): joint=17
        if name.startswith('Band '): joint=18
        solids.append((name,faces,joint))
    assert len(geo)==len(rows)
    assert len([n for n in geo if n.endswith(' Pivot')])==5
    # Keep the intact panel IDs and band heights in the mesh format.
    # The runtime cuts fresh pieces from the radial profile at detonation.
    joins=[center(geo[f'Band {i}'])[1] for i in range(1,6)]
    assert 0<joins[0] and all(a<b for a,b in zip(joins,joins[1:]))
    for name,faces,joint in solids:
        mid=center(geo[name])[1]
        section=sum(mid>h+.001 for h in joins)
        mesh.solid(geo[name],faces,colors[name],section,joint)
    pivot=[]
    for i in range(5):
        mount='M'+str(i+1)
        p=center(geo[mount+' Pivot'])
        end=geo[mount+' Tip']
        axis=unit(sub(center(end),p))
        front=max(dot(sub(q,p),axis) for q in end)
        tip=add(p,mul(axis,front))
        assert front>0 and dot(p,axis)>0
        pivot.append(p)
        struct.pack_into('<8i',mesh.header,16+32*i,*mm(p),round(joins[i]*1000),*mm(tip),0)
    # Store real shell extents, beacon position and a radius profile for occlusion.
    skin=[v for n,g in geo.items() if n.startswith(('Keel','Crown','Mantle','Band')) for v in g]
    top=max(v[1] for v in skin)
    radius=max(v[0] for v in skin)
    assert abs(min(v[1] for v in skin))<.001 and all(0<p[1]<top for p in pivot)
    eye=center(geo['Sensor'])
    struct.pack_into('<5i',mesh.header,176,*mm(eye),round(top*1000),round(radius*1000))
    stations={}
    for x,y,z in skin:
        stations[y]=max(stations.get(y,0),(x*x+z*z)**.5)
    heights=sorted(stations)
    for i in range(28):
        y=top*i/27
        lo=max(h for h in heights if h<=y+1e-6)
        hi=min(h for h in heights if h>=y-1e-6)
        a=(y-lo)/(hi-lo) if hi!=lo else 0
        struct.pack_into('<H',mesh.header,200+i*2,round(1000*((1-a)*stations[lo]+a*stations[hi])))
    print(f'PuppyCAD: {len(geo)} closed solids, {top:g} m tall, {radius*2:.2f} m wide, 5 pivots')
    mesh.write(root/'spire.mesh')


if __name__=='__main__':
    build(Path(sys.argv[1]))
