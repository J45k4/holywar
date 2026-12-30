"""Pack the actual PuppyCAD assemblies into an offline WebGL inspection view."""
import base64
import gzip
import json
from pathlib import Path
import sys
from tempfile import TemporaryDirectory

from import_infantry import assemblies, native, placed
from mesh import Mesh


def pack(root):
    # The same fastener, glove or lining can be fitted to several outfits.
    # Pack it once. Each bit in the material byte is an assembly selection.
    kits=assemblies(root)
    if not 1<=len(kits)<=8:
        raise ValueError('The inspector supports up to eight assemblies')
    masks={}
    for i,kit in enumerate(kits):
        for row in kit['data']['instances']:
            masks[row['id']]=masks.get(row['id'],0)|(1<<i)
    names=['']
    mesh=Mesh()
    for mount,(_,name,verts,faces,col,material,_,smooth) in placed(root).items():
        # Rotate from Z-up mm to Y-up metres, with the face toward +Z.
        pts=[(x*.001,z*.001,-y*.001) for x,y,z in verts]
        part_id=32*len(names)+(material&31)
        mesh.solid(pts,faces,col,masks[mount],part_id,smooth)
        names.append(name)
    mesh.write(root/'inspect.mesh')
    buf=gzip.compress((root/'inspect.mesh').read_bytes(),compresslevel=6,mtime=0)
    data=dict(names=names,mesh=base64.b64encode(buf).decode(),
              kits=[(a['name'],len(a['data']['instances']),int(a['id'].split('-')[-1])) for a in kits])
    template=Path('cad/inspect.html').read_text()
    # User-editable occurrence names are text, even inside a script element.
    payload=json.dumps(data,separators=(',',':')).replace('<',r'\u003c')
    (root/'Infantry.html').write_text(template.replace('/*MODEL*/',payload))


if __name__=='__main__':
    if len(sys.argv)==2:
        pack(Path(sys.argv[1]))
    else:
        dest=Path('build/Infantry.html')
        dest.parent.mkdir(exist_ok=True)
        with TemporaryDirectory(dir=dest.parent) as work:
            root=Path(work)
            native(root,Path('cad/infantry.pcad'))
            pack(root)
            (root/dest.name).replace(dest)
        print(dest.resolve())
