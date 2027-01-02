"""Export the Enfeil shield breaker from the game to PuppyCAD and glTF."""
from prop_export import export_prop, run
from breaker import model


# PuppyCAD looks along -Y toward the emitter, with Z up. The overview
# is also the starting camera when opening the assembly in View mode.
VIEWS=[
    dict(name='Overview',eyeMm=[-524,-596,205],targetMm=[0,-181,-3]),
    dict(name='Profile',eyeMm=[-730,-30,32],targetMm=[0,-30,32]),
    dict(name='Emitter',eyeMm=[-115,-755,35],targetMm=[0,-474,-5]),
    dict(name='Grip',eyeMm=[393,57,-156],targetMm=[57,-23,-58]),
    dict(name='Crown',eyeMm=[-293,-28,855],targetMm=[0,-28,31]),
    dict(name='Handle',eyeMm=[-470,533,340],targetMm=[0,118,56]),
]


def export(work,app):
    return export_prop(work,app,model,'breaker','Enfeil shield breaker',[1,.39,.066],VIEWS)


if __name__=='__main__':
    run(export)
