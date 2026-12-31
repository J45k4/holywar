"""Build the offline Enfeil character workshop and play saved profiles."""
import argparse
import base64
import json
import os
from pathlib import Path
import shutil
import struct
import subprocess as sp
from tempfile import TemporaryDirectory
import zlib

import numpy as np
from PIL import Image

import web
from enfeil import Tailor
from shapes import Shapes
from kit_pose import SHOULDER, ELBOW, PALM, sleeve_fit

ROOT = Path(__file__).resolve().parents[1]
CAD = Path('cad/character')
BUILD = Path('build')


def extended_gloves():
    """Uncurl the gloves for the T-pose. The game keeps its weapon grips."""
    m=Shapes()
    s=Tailor(m,None)
    for sign in (-1,1):
        s.joint=10+(sign==1)
        def at(x,y,z):
            return (sign*x,1390+y,-27+z)
        rings=[]
        for x,h,w in ((750,38,43),(768,35,43),(803,29,51),(835,23,49),(852,18,44)):
            rings.append([at(x,h*np.cos(a),sign*w*np.sin(a)) for a in np.arange(14)*(np.pi/7)])
        s.loft(rings,0x262525,2,.61)
        s.box(at(807,25,1),(57,11,65),0x433F3E,4,1,rz=-sign*.128)
        for k,length in enumerate((79,86,80,66)):
            z=-33+22*k
            tip=846+length
            s.line([at(835,1,z),at(864,0,z),at(tip-27,-3,z+k-1),
                    at(tip-9,-7,z+2*k-3),at(tip,-10,z+2*k-3)],
                   lambda t:13-5.8*t*t,0x302F2D,2,9)
            s.ell(at(849,12,z),(16,7,10),0x4C4644,1,10,6)
            for x in (866,tip-24):
                s.tube(at(x,0,z),at(x+4,0,z),12,0x1C1B1B,2,9)
        s.line([at(784,0,-28),at(808,-11,-47),at(837,-19,-62),
                at(863,-21,-65),at(872,-22,-61)],lambda t:20-10*t,0x272525,2,10)
    return m


def compact(source):
    """Reuse the actual soldier. Separate the editable cage from its attachments."""
    nv, ni, stride = struct.unpack_from('<3I', source, 4)
    if source[:4] != b'MESH' or stride != 32 or len(source) != 256+nv*stride+ni*4:
        raise ValueError('Expected the infantry mesh format')
    pivots = np.frombuffer(source, '<i2', 14*8, 16).reshape((-1,8))[:,:3].astype(float)
    vertices = np.frombuffer(source, '<f4', nv*8, 256).reshape((-1,8))
    colours = np.frombuffer(source, 'u1', nv*32, 256).reshape((-1,32))[:,24:28]
    triangles = np.frombuffer(source, '<u4', ni, 256+nv*32).reshape((-1,3))
    j = vertices[:,7].astype(int)
    pos = (vertices[:,:3].astype(float)*1000+pivots[np.minimum(j,13)]-pivots[1])*[-1,1,-1]
    normal = vertices[:,3:6].astype(float)*[-1,1,-1]
    # Unfold the carry into a reference T-pose around the very same
    # shoulder/elbow pivots. Use the inverse transpose for the normals.
    for side in (-1,1):
        a,b,c = (side*SHOULDER,1.39,-.027),ELBOW[side],PALM[side]
        elbow, palm = (side*.494,1.39,-.027),(side*.826,1.39,-.027)
        for bone, fit in [(8,sleeve_fit(a,b,a,elbow)),(10,sleeve_fit(b,c,elbow,palm))]:
            mask = j==bone+(side==1)
            offset = np.asarray(fit((0,0,0)))
            matrix = np.array([fit(v) for v in np.eye(3)])-offset
            world=vertices[mask,:3]+pivots[j[mask]]*.001
            pos[mask] = ((world@matrix+offset)*1000-pivots[1])*[-1,1,-1]
            n = vertices[mask,3:6]@np.linalg.inv(matrix.T)
            normal[mask]=n*[-1,1,-1]/np.linalg.norm(n,axis=1)[:,None]
    # An open palm is a preview-only alternative at the same wrist.
    # Its vertices are already in world space with the arms unfolded.
    gloves=extended_gloves()
    extra=b''.join(gloves.vertices)
    vg=np.frombuffer(extra,'<f4').reshape((-1,8))
    pos=np.vstack([pos,(vg[:,:3]*1000-pivots[1])*[-1,1,-1]])
    normal=np.vstack([normal,vg[:,3:6]*[-1,1,-1]])
    j=np.r_[j,vg[:,7].astype(int)]
    colours=np.vstack([colours,np.frombuffer(extra,'u1').reshape((-1,32))[:,24:28]])
    triangles=np.vstack([triangles,np.asarray(gloves.indices).reshape((-1,3))+nv])
    material = colours[:,3]%32
    layer = colours[:,3]//32
    skin = (j==1) & (colours[:,3]==48)
    parts, rows, indices = {}, [], []

    def take(name, mask):
        ids, inv = np.unique(triangles[mask[triangles].all(axis=1)], return_inverse=True)
        # The extended fingers are already in the unfolded frame. Only
        # the moving weapon grips need the preview's arm transform.
        mounted=name in ('coat','grip')
        units = 16 if mounted else 32
        if not len(ids) or abs(pos[ids]).max()*units >= 32767:
            raise ValueError(f'Invalid geometry for {name}')
        v = np.zeros((len(ids),24), dtype='u1')
        v[:,:6] = np.rint(pos[ids]*units).astype('<i2').view('u1').reshape((-1,6))
        v[:,6] = 32 if name=='eyes' else np.where(material[ids]>=21,colours[ids,3],material[ids])
        if mounted:
            v[:,22] = j[ids]+1
        v[:,7:10] = np.rint(normal[ids]*127).astype('i1').view('u1')
        v[:,10:13] = colours[ids,:3]
        v[:,13:16] = v[:,7:10]
        if name=='tufts':
            # Ribbon edges come in pairs. Reuse two unused eyelid bytes to
            # drive the close-up instanced fibres without storing copies.
            pair = ids.reshape(-1,2)
            if not np.all(colours[pair[:,1],0]==colours[pair[:,0],0]+64):
                raise ValueError('Unpaired crown vertices')
            span = np.linalg.norm(pos[pair[:,0]]-pos[pair[:,1]],axis=1)
            v[:,16] = np.repeat(np.minimum(127,np.rint(span*4)),2)
            v[:,17] = (np.arange(len(ids))//32)%127
        if name=='face':
            v[:,16:19] = colours[ids,:3]-128
            return struct.pack('<II',len(ids),inv.size//3)+v.tobytes()+inv.astype('<u2').tobytes()
        parts[name] = [sum(i.size for i in indices),inv.size]
        indices.append(inv.ravel()+sum(len(row) for row in rows))
        rows.append(v)

    extended=np.arange(len(j))>=nv
    grip=np.isin(j,[10,11]) & np.isin(colours[:,3],[14,15])
    take('coat', (j!=1) & (j!=12) & (j<14) & ~grip & ~extended)
    take('grip',grip)
    take('extended',extended)
    take('trim', (j==1) & (material>=21))
    take('ears', (j==1) & (material==18))
    hair = (j==1) & (colours[:,3]==81)
    tufts = hair & (colours[:,0]>=64) & (colours[:,0]<192)
    take('hair', hair & ~tufts)
    take('tufts', tufts)
    take('helmet', (j==1) & np.isin(layer,[3,5]) & (material<21))
    take('eyes', skin & (colours[:,0]==0))
    face = take('face', skin & (colours[:,0]!=0))
    body = np.vstack(rows)
    if len(body)>200000:
        raise ValueError('Portrait accessories exceed the preview index range')
    raw = body.tobytes()+np.concatenate(indices).astype('<u4').tobytes()
    return {'parts':parts,'size':len(raw),'n':len(body)},raw,face


def compile_workshop(work):
    if not Path('flexscript/libs/cad/groom.flex').exists():
        raise SystemExit('This editor requires the Flexscript CAD character and guide modules.')
    env = dict(os.environ, FLEXSCRIPT_LIB=str(ROOT/'flexscript/libs'))
    sp.run(['build/flexc','--target','wasm32','--wasm-max-pages','3072',
            CAD/'workshop.flex','-o',work/'workshop.wasm'],env=env,check=True)
    for name, ext in [('vertex','vert'), ('fragment','frag')]:
        sp.run(['build/flexc','--target','glsl-es',CAD/(name+'.seta'),'-o',work/('view.'+ext)],
               env=env, check=True)
    if shutil.which('glslangValidator'):
        sp.run(['glslangValidator','-l',work/'view.vert',work/'view.frag'],check=True,stdout=sp.PIPE)
    info, body, face = compact(Path('assets/squad.mesh').read_bytes())
    (work/'face.raw').write_bytes(face)
    (work/'body.raw').write_bytes(body[:24*info['n']])
    return info, body+face


def game_template():
    """Include the game as inert data in the optional portable workshop."""
    web.build()
    html = (BUILD/'Rain-Spire.html').read_text()
    prefix, data = html.split('const data = ',1)
    assets,end = json.JSONDecoder().raw_decode(data)
    return json.dumps([prefix+'const data = ',assets,data[end:]],separators=(',',':')).replace('<',r'\u003c')


def publish(path,text):
    tmp=path.with_suffix('.tmp')
    tmp.write_text(text)
    tmp.replace(path)
    print(f'Wrote {path.resolve()} ({path.stat().st_size:,} bytes)')


def build(work, bundle=False, play=None):
    info, model = compile_workshop(work)
    if play:
        sp.run(['node',CAD/'bake.mjs',work,play],check=True)
        web.game_binary(work/'game.wasm')
        web.pack(work/'game.wasm',BUILD/'Enfeil-custom.html',
                 {name:work/name for name in ('roster.json','squad.mesh','crew.mesh','fremen.rgba')})
        return
    atlas = Path('concept/enfeil-six.png')
    if Image.open(atlas).convert('RGBA').tobytes()!=Path('assets/fremen.rgba').read_bytes():
        raise ValueError('The portrait atlas and the game texture differ')
    def encode(data):
        return base64.b64encode(data).decode('ascii')
    values = {
        'VS': (work/'view.vert').read_text(), 'FS': (work/'view.frag').read_text(),
        'META': json.dumps(info), 'MODEL': encode(zlib.compress(model,9)),
        'ATLAS': encode(atlas.read_bytes()), 'WASM':encode(zlib.compress((work/'workshop.wasm').read_bytes(),9)),
        'ROSTER': json.dumps(json.loads(Path('assets/roster.json').read_text())).replace('<',r'\u003c'),
        'ADAPTER': (CAD/'adapter.mjs').read_text().replace('export ',''),
        'VIEWER': (CAD/'viewer.js').read_text()
    }
    page = (CAD/'workshop.html').read_text()
    for name,value in values.items():
        page=page.replace('__'+name+'__',value)
    light = page.replace('__MISSION__','null')
    publish(BUILD/'Character-Workshop.html',light.replace('__TOOL__','shape'))
    publish(BUILD/'Enfeil-Hair.html',light.replace('__TOOL__','hair'))
    publish(BUILD/'Enfeil-Squad.html',light.replace('__TOOL__','uniform'))
    if bundle:
        publish(BUILD/'Enfeil-Studio.html',page.replace('__TOOL__','shape').replace('__MISSION__',game_template()))


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    mode=parser.add_mutually_exclusive_group()
    mode.add_argument('--bundle',action='store_true',help='Also embed an exportable offline mission')
    mode.add_argument('--play',type=Path,help='Bake a saved profile into build/Enfeil-custom.html')
    args=parser.parse_args()
    play=args.play.resolve() if args.play else None
    os.chdir(ROOT)
    sp.run(['./tools/compiler.sh'],check=True)
    with TemporaryDirectory(dir=BUILD,prefix='character-') as folder:
        build(Path(folder),args.bundle,play)
