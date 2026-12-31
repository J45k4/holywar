"""Resample the actual PuppyCAD head hoops. Same landmark order for every face.

Work in portrait space (millimetres, facing +Z). The mesh retains the normal
RIG1 pivot, triangle format and material ID. For near faces only, RGB holds
the closed-lid displacement in eighths of a mm, biased by 128. Zero red is
reserved for the two eye surfaces. The distant crew keeps the existing LOD.
"""
import numpy as np
from armour import OPEN, FACE, BARE, HAIR

TURN = np.array([-1., 1., -1.])
PIVOT = np.array([0., 1.656, -.028])


def smooth(a, b, x):
    t = np.clip((x-a)/(b-a), 0, 1)
    return t*t*(3-2*t)


def gauss(x):
    return np.exp(-x*x)


def unit(v):
    return v / np.maximum(np.linalg.norm(v, axis=-1, keepdims=True), 1e-10)


def cubic(a, b, c, d, t):
    return b+.5*t*(c-a+t*(2*a-5*b+4*c-d+t*(3*(b-c)+d-a)))


def control_rings(vertices):
    points = (np.array(vertices)-PIVOT)*TURN*1000
    circles = []
    for height in np.unique(np.round(points[:,1], 2)):
        ring = points[abs(points[:,1]-height)<.005]
        # Sort from the nose round to the back. CAD export can reorder vertices.
        if len(ring) < 12 or (circles and len(ring) != len(circles[0])):
            raise ValueError("Head needs matching horizontal cross-sections")
        a = np.arctan2(ring[:,0], ring[:,2]-(ring[:,2].max()+ring[:,2].min())*.5)
        circles.append(ring[np.argsort((a+.0001)%(2*np.pi))])
    return np.array(circles)


def surface(hoops, x, y):
    h = hoops[:,0,1]
    k = np.clip(np.searchsorted(h,y)-1, 0, len(h)-2)
    t = ((y-h[k])/(h[k+1]-h[k]))[...,None]
    x = x*hoops.shape[1]/56
    u = np.floor(x).astype('i')

    def at(i):
        return cubic(*(hoops[i,(u+delta)%hoops.shape[1]] for delta in [-1,0,1,2]), (x-u)[...,None])

    p = cubic(at(np.maximum(0,k-1)),at(k),at(k+1),at(np.minimum(len(h)-1,k+2)),t)
    p[...,1] = y
    return p


def sculpt(p):
    x,y,z = np.moveaxis(p,-1,0)
    a = abs(x)

    def h(x0,y0,dx,dy):
        return gauss((a-x0)/dx)*gauss((y-y0)/dy)

    # Alar folds, columella, philtrum, malar pads, chin, brow and lip margins.
    dz = (1.9*h(11,-41,5,4)-3.4*h(11,-44.5,4,1.8)-1.2*h(16,-40,1.8,5)
          +1.25*h(0,-39,6,6)+2.35*h(0,-45,3.8,4)-1.4*h(0,-54,2.1,5)
          +1.05*h(3.2,-55,1.8,6)-1.1*h(17+.39*(-42-y),-56,2,13)
          +1.5*h(34,-19,18,12)+1.55*h(0,-95,17,11)-1.2*h(0,-80,11,3.4)
          +1.6*h(24,16,19,6)+1.15*h(6,16,3,7)-1.1*h(1,18,1.7,8))
    # Curve the narrow rows through the lip seam. The jaw skinning mask
    # keeps the upper lip anchored while the lower margin follows the hinge.
    lip = (1-smooth(24,33,a))*smooth(65,86,z)
    y -= 2*(a/25)**2*lip*gauss((y+68.5)/10)
    line = -68.5-2*(a/25)**2
    dz += gauss((a/23)**2)*(2.1*gauss((y-line-3.4-1.6*gauss((a-6)/5))/3.2)
          +2.75*gauss((y-line+4)/3.5)-2.5*gauss((y-line)/1.2)-3.5*gauss((y-line)/.49))
    dz -= 1.75*h(25,-70,3,3)
    p[...,2] += dz*smooth(50,74,z)
    return p


def eyelids(hoops, gx, gy, upper, closure):
    neutral = surface(hoops,gx,gy)
    u = (abs(neutral[...,0])-32.6)/14.15
    width = np.clip(1-u*u,0,1)**.65*smooth(45,65,neutral[...,2])
    tilt = 2.24*np.clip(u,-1,1)*smooth(0,.23,width)
    spread = width*((1-closure)*np.where(upper,4.12,-3.11)-closure*.95)
    dy = (spread+tilt)*gauss((gy-2)/np.where(upper,10.5,10))
    p = sculpt(surface(hoops,gx,gy+dy))
    x,y,z = np.moveaxis(p,-1,0)
    a = abs(x)-32.6
    # Fit the margin to the dry eye surface and keep the fold above the globe.
    eyez = 88-.22*a-.025*a*a-.037*(y-2)**2
    blend = smooth(47,64,z)*(1-smooth(.94,1.37,abs(a)/14.15))*gauss((gy-2)/8.5)
    d = abs(gy-2)
    p[...,2] += blend*(eyez-z+1.1*gauss(d/1.55)-.23*gauss((d-4.1)/1.4)+.79*gauss((d-6.2)/2.4))
    cap = 86.9-.22*a-.027*a*a-.066*(y-2)**2
    limit = (1-smooth(15.8,20,abs(a)))*(1-smooth(9.4,14.4,abs(y-2)))*smooth(40,61,z)
    p[...,2] += np.maximum(0,cap-p[...,2])*limit
    return p


def grid_norm(p, wrap, split=None):
    v = np.gradient(p,axis=0)
    u = np.roll(p,-1,axis=1)-np.roll(p,1,axis=1) if wrap else np.gradient(p,axis=1)
    if split:
        v[split-1] = p[split-1]-p[split-2]
        v[split] = p[split+1]-p[split]
    return unit(np.cross(u,v))


def grid_faces(p, wrap=False, split=None):
    ny,nx = p.shape[:2]
    y,x = np.mgrid[:ny-1,:nx if wrap else nx-1]
    if split:
        x,y = x[y!=split-1],y[y!=split-1]
    a = y*nx+x
    b = y*nx+(x+1)%nx
    return np.stack([a,b,a+nx,b,b+nx,a+nx],-1).reshape(-1,3)


def portrait(hoops):
    # Concentrate edges at the lips, eyes and nose. Pair the lid loops at
    # identical heights. Seam corners outside the eyes share a vertex.
    half = np.r_[np.arange(0,6,.35),np.arange(6.3,9,.55),np.arange(9.5,14,1.1),np.arange(14,28,2)]
    steps = np.r_[-28,-half[1:][::-1],half]
    lo = [-117,-109,-101,-94,-86,-80,-76,-73,-71,-70,-69.15,-68.86,-68.5,-68.14,-67.85,-67,-65,-62,-58,-54,
          -49,-46,-44,-42,-39,-36,-32,-27,-22,-17,-12,-8,-5,-2,0,1,2]
    hi = [2,3,4,6,8,11,14,17,21,26,32,40,49,60,70,79,89,98,106,111,114]
    split = len(lo)
    gx,gy = np.meshgrid(steps,lo+hi)
    upper = np.arange(len(lo+hi))[:,None]>=split
    p = eyelids(hoops,gx,gy,upper,0)
    pc = eyelids(hoops,gx,gy,upper,1)
    n = grid_norm(p,True,split)
    ids = np.arange(gx.size).reshape(gx.shape)
    seam = np.linalg.norm(p[split]-p[split-1],axis=1)<.0001
    ids[split,seam] = ids[split-1,seam]
    n[split-1,seam] = unit(n[split-1,seam]+n[split,seam])
    # Cap the two poles with correctly wound triangles.
    bottom = [(0,i+1,i) for i in range(1,len(steps)-1)]
    top = [(gx.size-len(steps),gx.size-len(steps)+i,gx.size-len(steps)+i+1) for i in range(1,len(steps)-1)]
    f = ids.ravel()[np.vstack([grid_faces(p,True,split),bottom,top])]
    keep,indices = np.unique(f,return_inverse=True)
    return (*(v.reshape(-1,3)[keep] for v in (p,n,pc-p)),indices.reshape(-1,3))


def eyes():
    for side in (-1,1):
        x,y = np.meshgrid(np.linspace(-16,16,15),np.linspace(-8.2,9.4,9))
        z = 86.6-.22*x*side-.027*x*x-.066*y*y
        globe = np.stack([x+32.6*side,y+2,z],-1)
        yield globe.reshape(-1,3),grid_norm(globe,False).reshape(-1,3),grid_faces(globe)


def emit_face(s,vertices):
    def emit(p,n,dye,tri):
        ids = np.array([s.vertex(x,y,tuple(c),OPEN+FACE,1)
                        for x,y,c in zip(p*TURN*.001+PIVOT,n*TURN,dye)])
        s.indices.extend(ids[tri].ravel().tolist())

    p,n,blink,tri = portrait(control_rings(vertices))
    packed = np.rint(blink*8)+128
    if np.min(packed)<1 or np.max(packed)>255:
        raise ValueError("Lid morph exceeds the game mesh format")
    emit(p,n,packed.astype('u1'),tri)
    for p,n,tri in eyes():
        emit(p,n,np.zeros(p.shape,dtype='u1'),tri)


def hair_axis(vertices,faces):
    """Recover the two ring centres of a tapered PuppyCAD hair guide."""
    p = np.asarray(vertices)
    for tri in faces:
        a,b,c = p[list(tri)]
        n = unit(np.cross(b-a,c-a))
        t = (p-a)@n
        is_cap = abs(t)<2e-6
        if is_cap.sum()*2==len(p) and np.ptp(t[~is_cap])<2e-6:
            return p[is_cap].mean(axis=0),p[~is_cap].mean(axis=0)
    return None


def fibre_tags(tangent,group,primary=False):
    """Keep the original 32-byte vertex stride. The 3 dye bytes carry a
    lock ID, the sample number, an 11-bit tangent and the primary flag."""
    t = unit(tangent)
    azimuth = np.rint(np.arctan2(t[:,2],t[:,0])*(32/np.pi)).astype(int)&63
    polar = np.rint(np.arccos(np.clip(-t[:,1],-1,1))*(31/np.pi)).astype(int)
    direction = azimuth+64*polar
    return [(group,i+16*(code&15),(code>>4)+128*primary) for i,code in enumerate(direction)]


def scalp_depth(vertices, tri, rays):
    """Distance to the outermost hit, even on a closed loft with a backing."""
    triangles = vertices[tri].transpose(0,2,1)
    inv = np.linalg.inv(triangles[abs(np.linalg.det(triangles))>1.e-6])
    depth = []
    for batch in np.array_split(rays.reshape(-1,3),len(rays)//2):
        weights = np.einsum('fij,nj->fni',inv,batch)
        # A ray in this triangle is a positive combination of its corners.
        # Normalising the barycentric weights gives its surface distance.
        active = (weights>=-1.e-9).all(axis=2)
        total = np.where(active,weights.sum(axis=2),np.inf).min(axis=0)
        depth.extend(1/np.maximum(total,1.e-6))
    depth = np.array(depth).reshape(rays.shape[:2])
    # Just beyond the hairline, continue the last valid radius. Never pull
    # the loose ends into the head through an opening in the CAD shell.
    for row in depth:
        valid = np.flatnonzero(row>36)
        if not len(valid):
            raise ValueError('Hair path misses the CAD scalp')
        row[:] = np.interp(np.arange(len(row)),valid,row[valid])
    return depth[...,None]


def tuft_tags(normal, tangent, guide, lift):
    """Two ribbon edges, 64 guides, 16 samples, lift and a tangent in RGB.

    The tangent is perpendicular to the normal, so encode one angle instead
    of two. Store the choice of reference axis to survive normal quantisation
    when the workshop packs the mesh. See poseLock in shaders/groom.flex.
    """
    vertical = abs(normal[...,1])>.86
    ref = np.where(vertical[...,None],[1.,0.,0.],[0.,1.,0.])
    u = unit(np.cross(ref,normal))
    v = np.cross(normal,u)
    angle = np.arctan2(np.sum(v*tangent,axis=-1),np.sum(u*tangent,axis=-1))
    tags = np.empty(normal.shape,dtype='u1')
    tags[...,0] = guide+np.array([64,128])
    tags[...,1] = np.arange(16)[:,None]+16*np.rint(lift/2.5).clip(0,15).astype('u1')
    tags[...,2] = (np.rint(angle*(64/np.pi)).astype(int)&127)+128*vertical
    return tags


def crown(s, shell, paths):
    """Layer swept tufts, finer separated locks and flyaways over the loft."""
    _,_,vertices,faces,colour,material,joint,cosine = shell
    p = (np.array(vertices)-PIVOT)*1000
    # Ease the straight slope of the top two loft sections into a dome.
    r = np.hypot(p[:,0],(p[:,2]-13)*.91)
    p[:,1] += smooth(73,98,p[:,1])*(1-smooth(24,73,r))*(4.8*smooth(0,23,r)-1)
    # Tuck the downward-facing return at the hairline behind the loose
    # strands. A flat ledge here reads as a hard helmet rim in profile.
    tri = np.asarray(faces)
    a,b,c = p[tri].transpose(1,0,2)
    normals = unit(np.cross(b-a,c-a))
    edge = np.unique(tri[(normals[:,1]<-.63) & ((a+b+c)[:,1]<228)])
    radial = unit(p[edge]*[1.,0.,1.])
    p[edge] -= radial*3.1
    p[edge,1] += 1.9+1.6*np.sin(p[edge,0]*.63+p[edge,2]*.49)
    fringe = smooth(33,81,-p[:,2])*(1-smooth(68,93,p[:,1]))
    p[:,2] += fringe*(5.1+1.6*np.sin(.39*p[:,0]))
    s.solid(p*.001+PIVOT,faces,colour,material,joint,cosine)

    # Parameterise the scalp from the off-centre whorl to the CAD hairline.
    # Stagger the roots so the crown has overlapping waves instead of one
    # parting with all the hair growing from the same point.
    origin = np.array([0.,23.,8.])
    whorl = unit(np.array([-.17,1.,.235]))
    hairline = (np.array([line[2] for line in paths])-PIVOT)*1000
    # start, end, height, half-width (mm at the widest part of the curl).
    layers = np.array([[-.25,.64,.98,7.3],[-.16,.83,.76,9.3],
                       [.04,.86,.97,5.4],[.10,1.02,.64,10.4],
                       [.32,1.04,.89,7.1],[.49,1.11,.77,5.2]])
    guide = np.repeat(np.arange(len(paths)),len(layers))[:,None,None]
    begin,end,height,radius = np.tile(layers,(len(paths),1)).T[:,:,None,None]
    t = np.linspace(0.,1.,16)[None,:,None]
    f = np.arange(len(guide))[:,None,None]+.73
    seed = 7.391*f+1.7*np.sin(f*19.82)
    target = unit(hairline[guide[...,0]]-origin)
    angle = np.arccos(np.clip(target@whorl,-1,1))[...,None]
    start = begin+.087*np.sin(seed*1.7)
    q = start+(end+.084*np.cos(seed*2.7)-start)*t
    a = (1-q)*(.57+.14*np.sin(seed))+.06*np.cos(8*t+seed)+.053*np.sin(5.3*seed)
    rays = whorl*np.sin((1-q)*angle)+target*np.sin(q*angle)
    x,y,z = np.split(rays,3,axis=-1)
    rays = unit(np.concatenate((x*np.cos(a)+z*np.sin(a),y,z*np.cos(a)-x*np.sin(a)),axis=-1))
    depth = scalp_depth(p-origin,tri,rays)
    # Broad curl through the crown, shorter hair above the ears and nape.
    # Start inside the base and let small tufts diverge along the curve.
    base = origin+rays*depth
    across = unit(np.cross(np.gradient(base,axis=1),rays))
    root = smooth(0,.27,t)
    arc = np.sin(t*np.pi)**.88
    wave = np.sin(8.7*t+seed)+.48*np.cos(14*t+seed*3.1)
    length = (8.+19.*smooth(9,113,base[...,1:2]))*height
    rise = length*(.99+.125*np.sin(1.71*seed))*(arc+.33*t*t)
    rise += (2.65*wave+1.1*np.sin(seed*6.2))*root-3.3*(1-root)
    sweep = (4.1*np.sin(t*7.7+seed*1.45)+2.3*np.sin(t*14.5+seed))*root
    widths = radius*(.87+.22*np.cos(1.27*seed))*(.36+.64*root)*(1.-.99*t**2.6)
    triangles = grid_faces(np.empty((16,2)))
    for layer in range(3):
        # The small strands share the parent curl but peel away at different
        # rates. The outermost fibres are thin enough to catch rim light.
        phase = seed*1.47+layer*2.67
        curl = np.sin(10.3*t+phase)
        lift = rise+root*layer*(1.9+1.2*curl+1.55*np.sin(phase*3.7))
        fan = sweep+layer*root*(3.25*np.cos(phase*1.9)+2.9*np.sin(phase+t*6.3))
        center = base+rays*lift+across*fan
        tangent = unit(np.gradient(center,axis=1))
        side = unit(np.cross(tangent,rays))
        up = unit(np.cross(side,tangent))
        roll = .43*np.sin(6.6*t+phase)+.18*curl+layer*.34*np.sin(phase*2)
        wing = np.cos(roll)*side+np.sin(roll)*up
        crest = np.cos(roll)*up-np.sin(roll)*side
        w = widths*(1.,.32,.057)[layer]
        strips = np.stack((center-wing*w,center+wing*w),axis=2)
        normals = unit(np.stack((crest-.39*wing,crest+.39*wing),axis=2))
        tags = tuft_tags(normals,tangent[:,:,None,:],guide,lift)
        for strip,n,tag in zip(strips,normals,tags):
            ids = np.array([s.vertex(v*.001+PIVOT,d,tuple(c),material,joint)
                            for v,d,c in zip(strip.reshape(-1,3),n.reshape(-1,3),tag.reshape(-1,3))])
            s.indices.extend(ids[triangles].ravel().tolist())


def wet_hair(s,pieces):
    """Use the CAD lock centre lines as guides for tapering wet strands."""
    graph = {}
    keep = set()
    for index,name,vertices,faces,colour,material,joint,cosine in pieces:
        if material!=BARE+HAIR or len(vertices)>12:
            continue
        ends = hair_axis(vertices,faces)
        if ends is None:
            continue
        a,b = [tuple(x.round(6)) for x in ends]
        graph.setdefault(a,[]).append(b)
        graph.setdefault(b,[]).append(a)
        keep.add(index)
    if not graph or any(len(other)>2 for other in graph.values()):
        return set()
    seen = set()
    paths = []
    for key in graph:
        if len(graph[key])!=1 or key in seen:
            continue
        line = []
        while key is not None:
            line.append(key)
            seen.add(key)
            key = next((p for p in graph[key] if p not in seen),None)
        if len(line)<3:
            return set()
        if line[0][1]<line[-1][1]:
            line.reverse()
        paths.append(np.array(line))
    if len(seen)!=len(graph):
        return set()

    if len(paths)>64:
        raise ValueError("A close-up groom supports up to 64 guide curves")
    shells = [piece for piece in pieces if piece[5]==BARE+HAIR and len(piece[2])>12]
    if len(shells)==1 and paths:
        crown(s,shells[0],paths)
        keep.add(shells[0][0])
    for i,line in enumerate(paths):
        # Five physical points with two intermediate rings between them.
        # RGB holds guide, ring and tangent. The thickest lock carries the
        # reference centre line, so the game needs no separate physics file.
        stride = np.linspace(0,len(line)-1,13)
        k = np.minimum(stride.astype(int),len(line)-2)
        spine = cubic(line[np.maximum(0,k-1)],line[k],line[k+1],line[np.minimum(len(line)-1,k+2)],
                      (stride-k)[:,None])
        t = (stride/stride[-1])[:,None]
        outward = unit((spine-PIVOT)*[1,.53,1])
        tangent = unit(np.gradient(spine,axis=0))
        side = unit(np.cross(tangent,outward))
        up = unit(np.cross(side,tangent))
        for strand in range(3 if line[-1,2]>-.065 else 6):
            seed = 7.3*i+strand*2.7
            root = smooth(0,.18,t)
            path = spine+up*(.0017+.0013*np.sin(seed+t*5)-.0037*(1-root))
            path += outward*(.0033+.00096*np.sin(seed+6*t))*np.sin(t*np.pi)**2
            path += side*(.0016*np.cos(seed*2+t*7)+strand*.00191*np.sin(seed+t))
            path[:,1] -= .0045*np.cos(seed)*t[:,0]**3
            width = (.0026 if strand==0 else .00131-.00014*strand)*(1.02-t**1.8)*(.12+.88*root)
            rings = np.stack((path+width*up*.51,path+width*side,path-width*up*.18,path-width*side),1)
            normals = grid_norm(rings,True)
            tags = fibre_tags(np.gradient(path,axis=0),192+i,strand==0)
            ids = np.array([s.vertex(p,n,tags[k],BARE+HAIR,1)
                            for k,ring in enumerate(rings) for p,n in zip(ring,normals[k])])
            s.indices.extend(ids[grid_faces(rings,True)].ravel().tolist())
    return keep


def emit_ears(s, pieces):
    """Fit the cartilage surface to each CAD ear and its six helix guides."""
    from armour import SKIN
    used = set()
    for side in (-1,1):
        parts = []
        for index,_,vertices,_,_,material,joint,_ in pieces:
            if joint==1 and material==OPEN+SKIN:
                p = (np.asarray(vertices)-PIVOT)*TURN*1000
                if side*p[0,0]>0:
                    parts.append((index,p))
        if not parts:
            continue
        base = max(parts,key=lambda row:np.ptp(row[1][:,1]))[1]
        center = base.mean(axis=0)
        w,h,d = np.ptp(base,axis=0)*.5
        guides = np.array([points.mean(axis=0) for _,points in parts if len(points)==14])
        if len(guides)<4 or min(w,h,d)<1:
            continue
        used.update(index for index,_ in parts)
        # A rounded, inclined shell with a rolled helix, conchal bowl,
        # branching antihelix, tragus and a fleshy lobe. Concentrate sample
        # rings on the visible surface and smooth the rear into the skull.
        theta = np.linspace(0,2*np.pi,38,endpoint=False)
        phi = np.r_[np.linspace(-1.54,-.16,6),np.linspace(0,1.545,23)]
        t,f = np.meshgrid(theta,phi)
        u = np.cos(f)*np.sin(t)
        v = -np.cos(f)*np.cos(t)
        r = np.cos(f)
        y = u*h*1.10
        z = d*.88*v*(1+.24*u)-.19*y+2.25*gauss((u+.83)/.18)
        rim = gauss((r-.855)/.104)*smooth(-.95,-.47,u)
        bowl = gauss((v-.12)/.41)*gauss((u+.082)/.49)
        fold = gauss((v+.31-.13*gauss((u-.38)/.18))/.14)*gauss((u-.025)/.59)
        fork = gauss((v+.23-.90*(u-.21))/.14)*gauss((u-.41)/.21)
        tragus = gauss((v-.56)/.18)*gauss((u+.16)/.19)
        groove = gauss((r-.65)/.115)*smooth(-.85,-.37,u)
        surface = smooth(-.15,.42,f)
        relief = 4.25*rim-5.8*bowl+2.2*fold+2*fork+3.1*tragus-1.6*groove
        x = w*np.sin(f)*.81-.285*z+.073*y+surface*relief
        # The guide centroid controls the set of the outer rim.
        x += surface*rim*(abs(guides[:,0].mean())-abs(center[0])-9.35)
        p = center+np.stack([side*x,y,z],-1)
        n = side*grid_norm(p,True)
        tri = grid_faces(p,True)
        if side<0:
            tri = tri[:,::-1]
        shade = 1+surface*(.084*rim-.45*bowl-.24*groove-.14*gauss((u+.42)/.14))
        rgb = np.rint(np.array([142,88,66])*shade[...,None]).astype('u1')
        ids = np.array([s.vertex(p0*TURN*.001+PIVOT,n0*TURN,tuple(c),OPEN+SKIN,1)
                        for p0,n0,c in zip(p.reshape(-1,3),n.reshape(-1,3),rgb.reshape(-1,3))])
        s.indices.extend(ids[tri].ravel().tolist())
    return used
