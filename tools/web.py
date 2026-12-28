"""Pack one truly offline HTML file. Browser and native builds share all game art."""
import base64
import gzip
import json
import os
from pathlib import Path
import shutil
import subprocess as sp


def build():
    sp.run(['./tools/compiler.sh'],check=True)
    # Binaryen folds the many small arithmetic helpers in the contact
    # solver. The SDK alone still builds a fully playable offline file.
    local=Path('build/wasm-tools/node_modules/.bin/wasm-opt')
    optimizer=os.environ.get('WASM_OPT') or (local if local.exists() else shutil.which('wasm-opt'))
    output='build/game.raw.wasm' if optimizer else 'build/game.wasm'
    sp.run(['build/flexc','--target','wasm32','game/web.flex','-o',output],check=True)
    if optimizer:
        sp.run([optimizer,output,'-O3','--enable-mutable-globals','--enable-bulk-memory',
                '--enable-nontrapping-float-to-int','-O3','-o','build/game.wasm'],check=True)
    paths=[Path('build/game.wasm'),*sorted(Path('assets').glob('*'))]
    raw={f.name:base64.b64encode(gzip.compress(f.read_bytes(),compresslevel=6,mtime=0)).decode()
         for f in paths if f.is_file() and f.suffix in ('.mesh','.r8','.rgba','.wav','.wasm')}
    shaders={f.name:f.read_text() for f in sorted(Path('game/shaders').glob('*'))
             if f.suffix in ('.glsl','.vert','.frag')}
    template=Path('game/browser.html').read_text()
    page=template.replace('/*ASSETS*/',json.dumps(raw)).replace('/*SHADERS*/',json.dumps(shaders))
    page=page.replace("/*LICENSE*/",Path("assets/Noto-OFL.txt").read_text())
    target=Path('build/Rain-Spire.html')
    temp=target.with_suffix('.tmp')
    temp.write_text(page.replace('/*HOST*/',Path('game/browser.js').read_text()))
    temp.replace(target)
    print('Packed',target.resolve(),target.stat().st_size,'bytes')


if __name__=='__main__':
    build()
