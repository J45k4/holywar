"""Check the saved PuppyCAD assembly against the actual game asset, read-only."""
import json
import os
import shutil
import struct
import subprocess as sp
from pathlib import Path
from tempfile import TemporaryDirectory
import sys

sys.path.insert(0,str(Path(__file__).resolve().parents[1]/'tools'))
import import_infantry as infantry
from armour import DESERT, HOUSE, SCARF
from kit_pose import cad, placement, reconstruct


def check_infantry(root,app):
    source=Path('cad/infantry.pcad')
    infantry.native(root,source,app)
    outfits={a['name']:a['data']['instances'] for a in infantry.assemblies(root)}
    for names,required,absent in (
        (('Atreides','Atreides scout','Assault veteran'),HOUSE,DESERT),
        (('Fremen','Fremen filter','Fremen patrol'),DESERT,HOUSE)):
        for name in names:
            layers={int(item['id'].split('-')[2])&~31 for item in outfits[name]}
            assert required in layers and absent not in layers, f'Mixed equipment in {name}'
        # STEP exports have fixed metadata. Compare the full assembly, even
        # for the desert parts which won't be in the game mesh.
        step=names[0]+'.step'
        sp.run([app,'--export',source,root/step,'--assembly',names[0]],check=True)
        assert (root/step).read_bytes()==(source.parent/step).read_bytes(), f'Stale {step}'
    sp.run([app,'--ir',source,root/'infantry.pcad.ir'],check=True)
    assert (root/'infantry.pcad.ir').read_bytes()==Path('cad/infantry.pcad.ir').read_bytes()

    # A CAD figure carries a blade low. Round-trip a point off the pivot
    # on every joint before checking both rifle grips and the distant crew.
    point=(.157,1.072,-.238)
    for j in range(14):
        bound=reconstruct(j)(placement(j,cad(point)))
        assert max(abs(a-b) for a,b in zip(bound,point))<1e-8
    infantry.build(root)
    for name in ('squad','crew','crew-far','gauntlet','rifle'):
        mesh=(root/(name+'.mesh')).read_bytes()
        assert mesh==Path(f'assets/{name}.mesh').read_bytes(), f'Re-export {name} via cad/infantry.sh'
        if name in ('gauntlet','rifle'):
            continue
        count,_,stride=struct.unpack_from('<3I',mesh,4)
        assert stride==32
        tags=set(mesh[256+27:256+stride*count:stride])
        assert {t>>5 for t in tags}==set(range(7)) and max(t&31 for t in tags)<SCARF, name
        # Measure in metres relative to the body, including the offset
        # stored for the articulated backplate in the mesh header.
        def surface(joint,axis):
            offset=struct.unpack_from('<h',mesh,16+16*joint+2*axis)[0]/1000
            return [offset+v[axis] for v in struct.iter_unpack('<3f15xBf',mesh[256:256+stride*count])
                    if v[4]==joint and v[3]>=HOUSE]
        shoulders=surface(0,0)
        assert .54<max(shoulders)-min(shoulders)<.62, f'Shoulder span on {name}'
        assert .15<max(surface(13,2))<.2, f'Backplate on {name}'
    print('Six infantry assemblies, both STEP exports and five game meshes match the saved project')


def main():
    default=Path('../puppycad/workdir/flexscript/puppycad')
    app=os.environ.get('PUPPYCAD') or (str(default) if default.is_file() else shutil.which('puppycad'))
    if not app:
        sys.exit('Set PUPPYCAD to the native PuppyCAD executable')

    def check(*args):
        return sp.check_output([app,*args],text=True)

    source='cad/spire.pcad'
    result=json.loads(check('--project',source,'check-requirements','cad/spire.requirements.json'))
    assert result['passed'] and result['passedCount']==4
    with TemporaryDirectory() as work:
        root=Path(work)
        check('--unpack',source,root/'project.json')
        doc=json.loads((root/'project.json').read_text())
        parts=[p for p in doc['items'] if p['type']=='part']
        assert all(any(n['type']=='revolve' for n in p['data']['cad']['nodes']) for p in parts)
        check('--export',source,root/'spire.3mf','--assembly','Rain Spire')
        sp.run([sys.executable,'tools/import_cad.py',work],check=True)
        mesh=(root/'spire.mesh').read_bytes()
        assert mesh==Path('assets/spire.mesh').read_bytes(), 'Re-export the edited CAD assembly with cad/export.sh'
        height,radius=struct.unpack_from('<ii',mesh,188)
        assert height==104000 and abs(radius-8200)<=2
        for i,station in enumerate((90200,75400,55400,22200,22200)):
            x,y,z,_,tx,ty,tz,_=struct.unpack_from('<8i',mesh,16+i*32)
            assert y==ty==station
            assert abs(((tx-x)**2+(tz-z)**2)**.5-1900)<2
        assert len(json.loads(check('--step-bodies','cad/spire.step')))==len(parts)
        print('PuppyCAD reimport matches all game mesh bytes and STEP part count')
        check_infantry(root,app)


if __name__=='__main__':
    main()
