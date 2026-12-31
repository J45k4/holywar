"""Export the six Enfeil fittings over the saved infantry bodies in PuppyCAD.

These are neutral assembly models. The animated skin, fibre simulation and
textured finish remain in the game and workshop. The original source is
read-only and is never replaced with an exported project.
"""
from pathlib import Path
import json
import os
import shutil
import subprocess as sp
from tempfile import TemporaryDirectory

from infantry import Pattern, centre, tool
from kit_pose import cad
from mesh import sub, rgb
from enfeil import dress, refit, LEADER, VETERAN, RECRUIT, KESRA, RUKAN, IZEM, CUT
from enfeil import IRON, CAP, SCALE, TRIM
from import_infantry import native, placed

ROLES=('Squad leader','Veteran','Recruit','Kesra — Field medic','Rukan — Charge carrier','Izem — Scout')
FINISH={18:'Neck',21:'Plate',22:'Leaf',23:'Brass',24:'Fabric',25:'Plait',
        26:'Lock',27:'Fringe',28:'Insignia',29:'Leather',30:'Scale',31:'Rim'}


class Fittings(Pattern):
    def solid(self,verts,faces,col,mat,joint,cosine):
        # The renderer splits edges and closes swept rings with duplicate
        # vertices. A CAD triangle soup needs one shared seam instead.
        self.joint=joint
        points=[cad(p) for p in verts]
        mid=centre(points)
        unique={}
        # The native reader expects decimal mm. Four places also prevent
        # JSON exponent notation on vertices within 0.1 micron of a plane.
        remap=[unique.setdefault(tuple(round(v,4) for v in sub(p,mid)),len(unique)) for p in points]
        tri=[remap[i] for face in faces for i in face]
        node=tool('repair-mesh',vertices=list(unique),triangles=tri)
        finish='Grip' if joint==13 and mat&31==26 else FINISH[mat&31]
        self.insert(col,mat&31,mid,node,cosine,finish)
        row=self.rows[-1]
        row['id']=f'kit-{joint}-{mat}-{round(1000*cosine)}-{2000+len(self.rows)}'


def visible(role,mat):
    group,m=divmod(mat,32)
    if group==CUT+1:
        return (m!=SCALE)==(role in (LEADER,KESRA))
    if m==SCALE and role in (RECRUIT,KESRA,IZEM):
        return False
    return group==0 or group==role+1


def colour(role,mat,base):
    if mat in (18,48,50):
        return ('#916147','#865639','#985f46','#926248','#694233','#8a5843')[role]
    if mat==81:
        return '#d6cabe' if role==KESRA else '#2b2424'
    m=mat&31
    if m in (13,14) and mat<256:
        return '#534d49'
    if m==TRIM and role in (KESRA,RUKAN):
        return '#bd7645'
    if m in (IRON,CAP,SCALE) and mat<256:
        tint=(2.33 if role==LEADER and m!=IRON else
              1.22 if role==VETERAN else .89 if role in (RUKAN,IZEM) else 1)
        return '#'+bytes(min(255,round(x*tint)) for x in rgb(base)).hex()
    return base


def project(doc):
    base=next(item for item in doc['items'] if item['name']=='Assault veteran')
    fittings=Fittings()
    dress(fittings,None)
    parts={part['id']:part for part in doc['items'] if part['type']=='part'}
    for part in fittings.parts:
        part['id']='storm-'+part['id']
        parts[part['id']]=part
    for row in fittings.rows:
        row['partId']='storm-'+row['partId']
    used=set()
    items=[]
    for role,name in enumerate(ROLES):
        rows=[]
        for row in base['data']['instances']+fittings.rows:
            j,mat,smooth,index=map(int,row['id'].split('-')[1:])
            if row['partId'].startswith('storm-'):
                if not visible(role,mat):
                    continue
            elif j==12 or refit(mat,j,smooth/1000) or (mat==81 and role==RUKAN):
                continue
            part=parts[row['partId']]
            used.add(part['id'])
            c=colour(role,mat,row.get('color',part['color']))
            rows.append(dict(row,id=f'kit-{j}-{mat}-{smooth}-{10000*role+index}',color=c))
        ident=f'infantry-{role}'
        data=dict(id=ident,name=name,instances=rows,meshBudget='xl',connectors=[],mates=[],actuators=[])
        items.append(dict(id=ident,type='assembly',name=name,data=data))
    return dict(version=4,revision=0,items=items+[parts[key] for key in parts if key in used],selectedPath=[0])


def export(work,source,app):
    design=project(json.loads(source.read_text()))
    file=work/'squad.json'
    file.write_text(json.dumps(design,separators=(',',':'))+'\n')
    dst=work/'Enfeil-Squad.pcad'
    sp.run([app,'--pack',file,dst],check=True)
    return dst


if __name__=='__main__':
    os.chdir(Path(__file__).resolve().parents[1])
    default=Path('../puppycad/workdir/flexscript/puppycad')
    app=os.environ.get('PUPPYCAD') or (str(default) if default.is_file() else shutil.which('puppycad'))
    if not app:
        raise SystemExit('Set PUPPYCAD to the native PuppyCAD executable')
    Path('build').mkdir(exist_ok=True)
    with TemporaryDirectory(dir='build',prefix='enfeil-') as name:
        work=Path(name)
        source=work/'base.json'
        sp.run([app,'--unpack','cad/infantry.pcad',source],check=True)
        dst=export(work,source,app)
        native(work,dst,app)
        solids=placed(work)
        dst.replace(Path('build')/dst.name)
        print(f'Wrote build/{dst.name} with {len(ROLES)} assemblies and {len(solids)} checked solids')
