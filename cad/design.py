"""Generate native, editable PuppyCAD v4 sketches and assembly occurrences.

All numbers are millimetres on a 1:100 display model. Z is up, -Y faces the
player. The emitter shapes are exterior game art with no functional internals.
"""
import json
from math import cos, sin, radians, sqrt
from pathlib import Path

# Keep the original meridian stations as the design grid. Scale the skin
# and its fittings in the sketches, leaving the five gun assemblies at
# their original size on the larger hull.
HEIGHT, RADIUS = 520, 41
HULL_SCALE = 2
# Vertical positions from the nose, azimuth measured from -Y toward X.
STATIONS = [(451, -43), (377, 46), (277, -19), (111, -54), (111, 54)]
SHELL = '#525963'
TRIM = '#303844'
DARK = '#191f29'
ALLOY = '#91999e'
BRONZE = '#b07c4d'
AMBER = '#ffae4e'
RED = '#ff3524'
parts, instances = [], []
planes = [dict(id='plane-'+name, type='referencePlane', name=name.title(), plane=axes)
          for name, axes in [('top','XY'), ('front','XZ'), ('right','YZ')]]


def xyz(x, y, z):
    return dict(x=round(x, 6), y=round(y, 6), z=round(z, 6))


def point(pos):
    return dict(x=round(pos[0], 5), y=round(pos[1], 5))


def turn(name, color, profile):
    """A closed radius-height outline spun around the YZ sketch's local Y."""
    key = 'part-' + name.lower().replace(' ', '-')
    sid, fid = 'native-sketch-1', 'native-revolve-1'
    nodes = planes + [dict(id=sid, type='sketch', name='Meridian', targetId='plane-right',
                            relations=[], variables=[], dimensions=[])]
    for i, a in enumerate(profile):
        b = profile[(i+1) % len(profile)]
        assert point(a) != point(b)
        nodes.append(dict(id=f'native-entity-{i+1}', type='sketchLine', sketchId=sid,
                          p0=point(a), p1=point(b)))
    nodes.append(dict(id=fid, name='Full turn', type='revolve', sketchId=sid, angle=360,
                      operation='newBody', profileId=sid+'-profile-1',
                      axis=dict(a=point((0,0)), b=point((0,1)))))
    data = dict(features=[], cad=dict(nodes=nodes,rootNodeIds=[p['id'] for p in planes]+[sid,fid]),
                tree=dict(orderedNodeIds=[sid,fid], dirtySketchIds=[]))
    parts.append(dict(id=key, type='part', name=name, color=color, data=data))
    return key


def skin(name, color, profile):
    return turn(name, color, [(r*HULL_SCALE, z*HULL_SCALE) for r,z in profile])


def place(part, name, z=0, angle=None, distance=0):
    a = radians(angle or 0)
    rot = xyz(90, angle, 0) if angle is not None else xyz(0,0,0)
    # All axial stations are on the meridian grid. Radial distances are
    # final dimensions so the gun pivots keep their 6.9 mm stand-off.
    center = xyz(distance*sin(a), -distance*cos(a), z*HULL_SCALE)
    instances.append(dict(id='occ-'+name.lower().replace(' ', '-'), partId=part, name=name,
                          transform=dict(translation=center, rotation=rot)))


def radius(z):
    # Long, convex ceramic skin with a more gradual taper at the crown.
    cap = min(z / 109, (HEIGHT-z) / 123, 1)
    return RADIUS * sqrt(max(0, cap * (2-cap))) * (1 - 0.045*((z-HEIGHT/2)/(HEIGHT/2))**2)


def main():
    joins = [0, 76, 158, 247, 328, 416, HEIGHT]
    labels = ['Keel', 'Mantle 1', 'Mantle 2', 'Mantle 3', 'Mantle 4', 'Crown']
    for i, name in enumerate(labels):
        a,b = joins[i],joins[i+1]
        lower, upper = [], []
        if a:
            lower = [(0,a+.55),(radius(a)-.7,a+.55),(radius(a+1.1),a+1.1)]
        else:
            lower = [(0,0)]
        if b != HEIGHT:
            upper = [(radius(b-1.1),b-1.1),(radius(b)-.7,b-.55),(0,b-.55)]
        else:
            upper = [(0,HEIGHT)]
        zs = [z for z in [0.65,2.4,5,9,15,23,33,45,59,75,91,104,121,204,290,
                           368,397,444,458,470,481,491,499,506,511,515,518,519.5]
              if a+1.1 < z < b-1.1 or (not a and z == .65) or (b==HEIGHT and z==519.5)]
        outline = lower + [(radius(z),z) for z in zs] + upper
        place(skin(name+' shell', SHELL if i%2 else '#4c535d', outline), name)
        if a:
            r = radius(a) - .8
            place(skin('Band '+str(i),DARK,[(0,0),(r,0),(r,1.1),(0,1.1)]), 'Band '+str(i),a-.55)
    socket = turn('Mount flange', TRIM, [(0,-4),(9.8,-4),(9.8,1),(9.0,1.7),(8,1.7),
                                          (8,2.7),(6.1,3.8),(0,3.8)])
    ring = turn('Retaining ring',BRONZE,[(8.05,1.75),(8.85,1.75),(8.85,2.25),(8.05,2.25)])
    swivel = turn('Swivel',ALLOY,[(0,-6.2),(3.9,-4.8),(5.4,-3),(6.2,0),(5.4,3),
                                   (3.9,4.8),(0,6.2)])
    housing = turn('Sleeve',DARK,[(0,3.8),(4.9,3.8),(5.4,4.4),(5.4,7),(4.2,8),
                                   (4.2,13),(3.9,13.4),(2.8,13.4),(2.8,18.4),(0,18.4)])
    cuff = turn('Thermal cuff', ALLOY, [(4.25,8.5),(4.75,8.5),(4.75,9.3),(4.45,9.3),
                (4.45,11.3),(4.75,11.3),(4.75,12.1),(4.25,12.1)])
    end = turn('Emitter rim',BRONZE,[(2.82,16.3),(3.7,16.3),(3.7,18.7),
                                       (3.1,19.3),(2.5,19.3),(2.5,18.45),(2.82,18.45)])
    tip = turn('Emitter lens',AMBER,[(0,18.5),(2.37,18.5),(2.37,19.0),(0,19.0)])
    for i,(z,az) in enumerate(STATIONS, 1):
        for part, label, off in [(socket,'Base',0),(ring,'Ring',0),(swivel,'Pivot',6.9),
                                (housing,'Sleeve',6.9),(cuff,'Cuff',6.9),(end,'Rim',6.9),(tip,'Tip',6.9)]:
            place(part, f'M{i} {label}', z, az, HULL_SCALE*radius(z)+off)
    eye = skin('Optic bezel',DARK,[(0,-6),(5,-6),(5,.5),(4,1.3),(2.6,1.3),(2.6,.6),(0,.6)])
    lens = skin('Beacon lens',RED,[(0,.6),(2.55,.6),(2.55,1.3),(1.6,2.25),(0,2.5)])
    for p,n in [(eye,'Optic'),(lens,'Sensor')]:
        place(p, n, HEIGHT-24,0,HULL_SCALE*radius(HEIGHT-24))
    lights = skin('Status lens',AMBER,[(0,-.8),(.65,-.8),(.65,.22),(0,.22)])
    for i,z in enumerate(joins[1:-1],1):
        for a,label in [(-2,'A'),(2,'B')]:
            place(lights, f'Light {i}{label}',z,a,HULL_SCALE*(radius(z)-.7))

    assembly = dict(id='rain-spire',type='assembly',name='Rain Spire',
                    data=dict(id='rain-spire',name='Rain Spire',instances=instances,meshBudget='large',
                              connectors=[],mates=[],actuators=[]))
    doc = dict(version=4,revision=0,items=[assembly]+parts,selectedPath=[0])
    path = Path(__file__).resolve().parents[1]/'build/spire.json'
    path.parent.mkdir(exist_ok=True)
    path.write_text(json.dumps(doc, indent=2)+'\n')
    print(f'{len(parts)} sketches / {len(instances)} instances, 1:100 scale')


if __name__ == '__main__':
    main()
