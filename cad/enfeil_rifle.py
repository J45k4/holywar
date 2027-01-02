"""Export the Enfeil rifle from the game to PuppyCAD and glTF."""
from prop_export import export_prop, run
from rifle import model


def export(work,app):
    return export_prop(work,app,model,'rifle','Enfeil rifle',[.055,.33,.29])


if __name__=='__main__':
    run(export)
