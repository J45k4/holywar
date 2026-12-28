"""Check the saved PuppyCAD assembly against the actual game asset, read-only."""
import json
import os
import shutil
import struct
import subprocess as sp
from pathlib import Path
from tempfile import TemporaryDirectory
import sys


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
        dims=struct.unpack_from('<ii',mesh,188)
        assert 51000<=dims[0]<=53000 and 4000<=dims[1]<=4200
        assert len(json.loads(check('--step-bodies','cad/spire.step')))==len(parts)
        print('PuppyCAD reimport matches all game mesh bytes and STEP part count')


if __name__=='__main__':
    main()
