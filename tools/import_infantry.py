"""Import the positioned PuppyCAD solids into both close-range game rigs.

The source of the shape, colour and placement is the saved assembly. Mount IDs
bind each occurrence to an existing limb. Shared hardware is emitted only once.
"""
import json
import os
import shutil
import subprocess as sp
import sys
import xml.etree.ElementTree as ET
import zipfile
from collections import Counter
from pathlib import Path
from tempfile import TemporaryDirectory

from kit_pose import reconstruct
from mesh import dot, cross
from armour import DESERT, HOUSE, OPEN, FACE
import enfeil
from heads import emit_ears, emit_face, wet_hair


def native(root, source, app=None):
    if not app:
        default=Path('../puppycad/workdir/flexscript/puppycad')
        app=os.environ.get('PUPPYCAD') or (str(default) if default.is_file() else shutil.which('puppycad'))
    if not app:
        sys.exit('Set PUPPYCAD to the native PuppyCAD executable')
    sp.run([app,'--unpack',source,root/'project.json'],check=True)
    for i,assembly in enumerate(assemblies(root)):
        output=root/f'infantry-{i}.3mf'
        sp.run([app,'--export',source,output,'--assembly',assembly['name']],check=True)
        if not output.is_file():
            raise ValueError(f'No 3MF for {assembly["name"]}')


def assemblies(root):
    doc=json.loads((root/'project.json').read_text())
    return [a for a in doc['items'] if a['type']=='assembly' and a['id'].startswith('infantry-')]


def read_part(obj):
    name=obj.get('name')
    verts=[tuple(float(v.get(k)) for k in 'xyz') for v in obj.findall('.//{*}vertex')]
    faces=[tuple(int(t.get(k)) for k in ('v1','v2','v3')) for t in obj.findall('.//{*}triangle')]
    edges=Counter((i,j) for f in faces for i,j in zip(f,f[1:]+f[:1]))
    if not edges or any(n!=1 or edges[j,i]!=1 for (i,j),n in edges.items()):
        raise ValueError(f'Open edge on {name}')
    volume=sum(dot(verts[a],cross(verts[b],verts[c])) for a,b,c in faces)/6
    if volume<=0:
        raise ValueError(f'Inside-out part {name}, volume {volume}')
    return verts,faces


def placed(root):
    """All mounted solids in CAD space, shared across every configuration."""
    doc=json.loads((root/'project.json').read_text())
    parts={i['id']:i for i in doc['items'] if i['type']=='part'}
    mounts={}
    hardware={}
    for i,assembly in enumerate(assemblies(root)):
        rows=assembly['data']['instances']
        by_name={r['name']:r for r in rows}
        if len(by_name)!=len(rows):
            raise ValueError(f'Duplicate occurrence name in {assembly["name"]}')
        with zipfile.ZipFile(root/f'infantry-{i}.3mf') as f:
            model=ET.fromstring(f.read('3D/3dmodel.model'))
        if model.get('unit')!='millimeter' or any('transform' in item.attrib for item in model.findall('.//{*}item')):
            raise ValueError('Expected placed assembly in millimetres')
        for obj in model.findall('.//{*}object'):
            name=obj.get('name')
            row=by_name.pop(name)
            mount=row['id']
            if mount in mounts:
                if row!=mounts[mount]:
                    raise ValueError(f'Inconsistent shared mounting {mount} in {assembly["name"]}')
                continue
            mounts[mount]=row
            tag,j,mat,smooth,index=mount.split('-')
            j,mat=int(j),int(mat)
            if tag!='kit' or not 0<=j<14:
                raise ValueError(f'Invalid mount {mount}')
            vertices,faces=read_part(obj)
            colour=row.get('color',parts[row['partId']]['color'])
            hardware[mount]=(int(index),name,vertices,faces,colour,mat,j,int(smooth)/1000)
        if by_name:
            raise ValueError(f'Missing solids {list(by_name)[:3]}')
    return hardware


def read(root):
    hardware=placed(root)
    pieces=[]
    for index,name,vertices,faces,colour,mat,j,smooth in hardware.values():
        # The close rig resamples the head loft and adds split eyelids.
        # The right palm holds a separate articulated weapon in the game.
        # The rain landing uses the Atreides harness on every ship.
        # Keep the desert patrol cut in CAD, out of the mission buffers.
        if mat>=DESERT or j==12:
            continue
        verts=list(map(reconstruct(j),vertices))
        pieces.append((index,name,verts,faces,colour,mat,j,smooth))
    if {j for *_,j,_ in pieces}!=set(range(14))-{12} or {m>>5 for *_,m,j,s in pieces}!=set(range(7)):
        raise ValueError('Incomplete gear selection or missing joint')
    print(f'PuppyCAD infantry: {len(hardware)} closed solids, {len(pieces)} shared equipment mounts')
    return sorted(pieces)


def gear():
    with TemporaryDirectory() as work:
        root=Path(work)
        native(root,Path('cad/infantry.pcad'))
        return read(root)


def dress(s,pieces,sleeves=None):
    guides=wet_hair(s,pieces) | emit_ears(s,pieces)
    for index,name,vertices,faces,colour,material,joint,cosine in pieces:
        if index in guides or enfeil.refit(material,joint,cosine):
            continue
        if joint==1 and material==OPEN+FACE:
            emit_face(s,vertices)
            continue
        if sleeves and joint in sleeves:
            if material<HOUSE:
                # The cabin grip and undersleeve are shaped around the rifle.
                continue
            vertices=[sleeves[joint](p) for p in vertices]
        try:
            s.solid(vertices,faces,colour,material,joint,cosine)
        except ValueError as exc:
            raise ValueError(f'{name} - {exc}') from exc
    enfeil.dress(s,sleeves)
    return s


def build(root):
    import squad, transport, wardens, rifle
    pieces=read(root)
    squad.build(pieces,root)
    transport.infantry(pieces=pieces,out=root)
    transport.infantry(transport.DistantCrew,out=root)
    wardens.gauntlet(root)
    rifle.build(root)


if __name__=='__main__':
    root=Path(sys.argv[1])
    if len(sys.argv)>2:
        native(root,sys.argv[2],sys.argv[3])
    build(root)
