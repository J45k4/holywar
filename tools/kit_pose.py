"""Neutral stance shared by the PuppyCAD templates and the game importer.

CAD uses X left, Y back, Z up in millimetres. The field rig uses X right,
Y up, Z back in metres. Arm orientations are the lowered carry at mid-step
in game/flanks.flex. All other joints are in their upright bind pose.
"""
from math import cos, sin, radians
from mesh import add, sub, mul, dot, cross, unit

# The left arm reaches along the rifle. Set the elbow under the handguard
# instead of stretching the forearm across the entire chest.
SHOULDER=.194
ELBOW = {-1:(-.185,1.173,-.258), 1:(.251,1.097,-.118)}
PALM = { -1:(.024,1.272,-.451), 1:(.166,1.251,-.302) }

def cad(p):
    x,y,z=p
    return -1000*x,1000*z,1000*y

def metres(p):
    x,y,z=p
    return -.001*x,.001*z,.001*y

def rotation(j):
    if j in (8,9):
        return (42.,0,15.) if j==8 else (16.6,0,2.)
    if j in (10,11):
        return (91.,0,46.6) if j==10 else (99.,0,-24.)
    return 0,0,0

def rotate(p,angles,reverse=False):
    x,y,z=p
    a,_,c=map(radians,angles)
    if reverse:
        y,z=y*cos(a)+z*sin(a),z*cos(a)-y*sin(a)
        return x*cos(c)+y*sin(c),y*cos(c)-x*sin(c),z
    x,y=x*cos(c)-y*sin(c),y*cos(c)+x*sin(c)
    return x,y*cos(a)-z*sin(a),z*cos(a)+y*sin(a)

def pivots(j):
    if j not in (8,9,10,11):
        return (0,0,0),(0,0,0)
    side=-1 if j%2==0 else 1
    shoulder=cad((side*SHOULDER,1.39,-.027))
    if j<10:
        return shoulder,shoulder
    elbow=cad(ELBOW[side])
    return elbow,add(shoulder,rotate(sub(elbow,shoulder),rotation(j-2)))

def placement(j,center):
    a,b=pivots(j)
    return add(b,rotate(sub(center,a),rotation(j)))

def reconstruct(j):
    a,b=pivots(j)
    turn=rotation(j)
    return lambda v: metres(add(a,rotate(sub(v,b),turn,True)))


def sleeve_fit(a,b,c,d):
    """Map a sleeve between two grip poses, preserving its cross section."""
    src,dst=sub(b,a),sub(d,c)
    u,v=unit(src),unit(dst)
    axis=cross(u,v)
    # Rodrigues' shortest rotation, then fit the length along the new bone.
    k=1/(1+dot(u,v))
    stretch=(dot(dst,dst)/dot(src,src))**.5-1
    def place(point):
        x=sub(point,a)
        t=cross(axis,x)
        rotated=add(add(x,t),mul(cross(axis,t),k))
        return add(c,add(rotated,mul(v,dot(u,x)*stretch)))
    return place
