"""Export the game prop as a PuppyCAD assembly and a portable glTF model."""
import json
import os
from pathlib import Path
import shutil
import struct
import subprocess as sp
from tempfile import TemporaryDirectory

from infantry import Pattern, centre, coords, tool
from import_infantry import native, placed
from kit_pose import cad
from mesh import sub
from profiles import Prop, IRON, SOFT, CELL, LIGHT


class Assembly(Prop):
    """Keep the original solids and the corresponding game index ranges."""
    def __init__(self):
        super().__init__()
        self.design=Pattern()
        self.regions={}

    def solid(self,verts,faces,col,mat,joint,cosine):
        start=len(self.indices)
        super().solid(verts,faces,col,mat,joint,cosine)
        parts=self.regions.setdefault(self.section_name,{})
        parts.setdefault(mat,[]).extend(self.indices[start:])
        points=list(map(cad,verts))
        mid=centre(points)
        node=tool('repair-mesh',vertices=[coords(sub(p,mid)) for p in points],
                  triangles=[i for face in faces for i in face])
        self.design.joint=joint
        self.design.insert(col,mat,mid,node,cosine,self.section_name)

    def project(self,key,name,views):
        data=dict(id=key,name=name,instances=self.design.rows,
                  meshBudget='xl',connectors=[],mates=[],actuators=[])
        if views:
            data.update(cameraViews=views,viewHome=views[0]['name'])
        assembly=dict(id=key,type='assembly',name=data['name'],data=data)
        return dict(version=4,revision=0,items=[assembly]+self.design.parts,selectedPath=[0])


def linear(byte):
    s=byte/255
    return s/12.92 if s<=.04045 else ((s+.055)/1.055)**2.4


def glb(prop,title,emission):
    """Preserve game normals, colours, Y-up axes and named sections."""
    finishes={IRON:('Gunmetal',.62,.36),SOFT:('Grip',.055,.65),
              CELL:('Cell',.49,.4),LIGHT:('Light',.1,.31)}
    materials=[]
    for key,(name,metal,rough) in finishes.items():
        spec=dict(metallicFactor=metal,roughnessFactor=rough)
        materials.append(dict(name=name,pbrMetallicRoughness=spec))
        if key==LIGHT:
            materials[-1]['emissiveFactor']=emission

    data=bytearray()
    for raw in prop.vertices:
        data.extend(raw[:24])
        data.extend(struct.pack('<3f',*map(linear,raw[24:27])))
    triples=struct.iter_unpack('<3f24x',data)
    axes=list(zip(*triples))
    size=len(data)
    views=[dict(buffer=0,byteLength=size,byteStride=36,target=34962),
           dict(buffer=0,byteOffset=size,byteLength=4*len(prop.indices),target=34963)]
    attrs=dict(POSITION=0,NORMAL=1,COLOR_0=2)
    access=[dict(bufferView=0,byteOffset=i*12,componentType=5126,count=len(prop.vertices),
                 type='VEC3') for i in range(3)]
    access[0].update(min=list(map(min,axes)),max=list(map(max,axes)))
    nodes=[]
    meshes=[]
    for name,groups in prop.regions.items():
        primitives=[]
        for tag,indices in groups.items():
            primitives.append(dict(attributes=attrs,indices=len(access),material=list(finishes).index(tag)))
            access.append(dict(bufferView=1,byteOffset=len(data)-size,componentType=5125,
                               count=len(indices),type='SCALAR'))
            data.extend(struct.pack(f'<{len(indices)}I',*indices))
        nodes.append(dict(name=name,mesh=len(meshes)))
        meshes.append(dict(name=name,primitives=primitives))
    doc=dict(asset=dict(version='2.0',generator='Enfeil'),scene=0,
             scenes=[dict(name=title,nodes=list(range(len(nodes))))],nodes=nodes,
             meshes=meshes,materials=materials,buffers=[dict(byteLength=len(data))],
             bufferViews=views,accessors=access)
    meta=json.dumps(doc,separators=(',',':')).encode()
    meta+=b' '*(-len(meta)%4)
    head=struct.pack('<4sIII4s',b'glTF',2,28+len(meta)+len(data),len(meta),b'JSON')
    return head+meta+struct.pack('<I4s',len(data),b'BIN\0')+data


def export_prop(work,app,model,stem,title,emission,views=None):
    prop=model(Assembly())
    prop.write(work/(stem+'.mesh'))
    if (work/(stem+'.mesh')).read_bytes()!=Path('assets',stem+'.mesh').read_bytes():
        raise ValueError(f'Rebuild the game prop with python3 tools/{stem}.py first')
    source=work/(stem+'.json')
    source.write_text(json.dumps(prop.project('infantry-'+stem,title,views),separators=(',',':'))+'\n')
    pcad=work/(title.title().replace(' ','-')+'.pcad')
    sp.run([app,'--pack',source,pcad],check=True)
    native(work,pcad,app)
    parts=placed(work)
    if len(parts)!=len(prop.design.rows):
        raise ValueError('Incomplete prop assembly')
    portable=pcad.with_suffix('.glb')
    portable.write_bytes(glb(prop,title,emission))
    print(f'{title}: {len(parts)} closed solids, {len(prop.regions)} glTF nodes')
    return pcad,portable


def run(export):
    os.chdir(Path(__file__).resolve().parents[1])
    default=Path('../puppycad/workdir/flexscript/puppycad')
    app=os.environ.get('PUPPYCAD') or (str(default) if default.is_file() else shutil.which('puppycad'))
    if not app:
        raise SystemExit('Set PUPPYCAD to the native PuppyCAD executable')
    Path('build').mkdir(exist_ok=True)
    with TemporaryDirectory(dir='build',prefix='prop-') as name:
        for path in export(Path(name),app):
            print(path.replace(Path('build')/path.name))
