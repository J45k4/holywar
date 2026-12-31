"""Pack one truly offline HTML file. Browser and native builds share all game art."""
import base64
import gzip
import json
import os
from pathlib import Path
import shutil
import subprocess as sp
import tempfile

def embedded_engine():
    """Inline the SDK canvas host and its module graph for file:// play."""
    root = Path('flexscript/libs/engine')
    def uri(text, mime='text/javascript'):
        return 'data:' + mime + ';base64,' + base64.b64encode(text.encode()).decode()

    rays = (root/'web-rays.js').read_text().replace(
        './rays.wgsl', uri((root/'rays.wgsl').read_text(), 'text/plain'))
    gpu = (root/'webgpu.js').read_text().replace('./web-rays.js', uri(rays))
    host = (root/'web.js').read_text().replace('./webgpu.js', uri(gpu))
    for module in ('web-fps.js', 'webgl.js', 'passes.js'):
        host = host.replace('./' + module, uri((root/module).read_text()))
    return uri(host)


def compile_game(output):
    # Select the SDK's Wasm entry while retaining a single canonical copy of
    # each imported game/engine module. Never overwrite the native SDK.
    with tempfile.TemporaryDirectory(dir='build',prefix='wasm-sdk-') as work:
        overlay = Path(work).resolve()
        libs = Path('flexscript/libs').resolve()
        entry = Path('flexscript/platform/wasm/libs/engine.flex').read_text()
        (overlay/'engine.flex').write_text(entry.replace('engine/web.flex',str(libs/'engine/web.flex')))
        (overlay/'ui').symlink_to(libs/'ui',target_is_directory=True)
        sp.run(['build/flexc','--target','wasm32','game/web.flex','-o',output],check=True,
               env={**os.environ,'FLEXSCRIPT_LIB':str(overlay)})


def game_binary(target):
    # Binaryen folds the many small arithmetic helpers in the contact
    # solver. The SDK alone still builds a fully playable offline file.
    local=Path('build/wasm-tools/node_modules/.bin/wasm-opt')
    optimizer=os.environ.get('WASM_OPT') or (local if local.exists() else shutil.which('wasm-opt'))
    output=target.with_suffix('.raw.wasm') if optimizer else target
    compile_game(output)
    if optimizer:
        sp.run([optimizer,output,'-O3','--enable-mutable-globals','--enable-bulk-memory',
                '--enable-nontrapping-float-to-int','-O3','-o',target],check=True)


def pack(wasm, target, overrides=None):
    """Overrides are paths to baked assets. Never modify the shared originals."""
    assets={'game.wasm':wasm}
    for path in sorted(Path('assets').glob('*')):
        if path.is_file() and (path.name=="roster.json" or path.suffix in ('.mesh','.r8','.rgba','.wav')):
            assets[path.name]=(overrides or {}).get(path.name,path)
    raw={name:base64.b64encode(gzip.compress(f.read_bytes(),compresslevel=6,mtime=0)).decode()
         for name,f in assets.items()}
    template=Path('game/browser.html').read_text()
    page=template.replace('/*ASSETS*/',json.dumps(raw)).replace('/*ENGINE*/',json.dumps(embedded_engine()))
    page=page.replace("/*LICENSE*/",Path("assets/Noto-OFL.txt").read_text())
    temp=target.with_suffix('.tmp')
    temp.write_text(page.replace('/*HOST*/',Path('game/browser.js').read_text()))
    temp.replace(target)
    print('Packed',target.resolve(),target.stat().st_size,'bytes')


def build():
    sp.run(['./tools/compiler.sh'],check=True)
    wasm=Path('build/game.wasm')
    game_binary(wasm)
    pack(wasm,Path('build/Rain-Spire.html'))


if __name__=='__main__':
    build()
