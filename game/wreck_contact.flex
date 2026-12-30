// Convex contact generation for the spire. Positions and projections
// stay in mm, face normals in millionths. Only the final contact points
// are converted to binary32 metres for the SDK's sequential impulse solver.
fn cacheWreck(i){
    let s=section(i);let p=cell(i);let o=p+72;let j=0;
    while j<load64(p) {
        let v=polyPoint(p,j);let out=wreckPoint(i,j);
        turnVector(out,s+24,game_x(v)-game_x(o),game_y(v)-game_y(o),game_z(v)-game_z(o),1);
        let k=0;
        while k<24 {
            let x=load64(out+k)+load64(s+k);store64(out+k,x);
            if !j || x<load64(s+80+k) {store64(s+80+k,x);}
            if !j || x>load64(s+104+k) {store64(s+104+k,x);}
            k=k+8;
        }
        j=j+1;
    }
    j=0;
    while j<load64(p+8) {
        let f=polyFace(p,j);let plane=wreckPlane(i,j);
        turnVector(plane,s+24,game_x(f),game_y(f),game_z(f),1);
        let v=wreckPoint(i,load64(polyIndex(p,load64(f+24))));
        store64(plane+24,cutDot(v,game_x(plane),game_y(plane),game_z(plane)));
        j=j+1;
    }
}
fn planeDistance(f,v){
    return cutDot(v,game_x(f),game_y(f),game_z(f))-load64(f+24);
}
// Reject a pair as soon as one face plane separates it. Otherwise retain
// the support face with the least penetration across both sets of planes.
fn faceAxes(a,b,best){
    let f=wreckPlane(a,0);let stop=f+load64(cell(a)+8)*32;
    let end=wreckPoint(b,load64(cell(b)));
    while f<stop {
        let v=wreckPoint(b,0);let low=999999999999;
        let x=game_x(f);let y=game_y(f);let z=game_z(f);let plane=load64(f+24);
        let limit=load64(best)+plane;
        while v<end && low>limit {
            low=game_min(low,cutDot(v,x,y,z));v=v+24;
        }
        let sep=low-plane;
        if sep>1000000 {store64(best+24,f);return 0;}
        if sep>load64(best) {
            store64(best,sep);store64(best+8,a);store64(best+16,b);store64(best+24,f);
        }
        f=f+32;
    }
    return 1;
}
fn insideCell(i,v){
    let f=wreckPlane(i,0);let end=f+load64(cell(i)+8)*32;
    while f<end {
        if planeDistance(f,v)>1000000 {return 0;}
        f=f+32;
    }
    return 1;
}
fn wreckContact(best,v,depth){
    let a=load64(best+8);let b=load64(best+16);let f=load64(best+24);
    let point=best+96;let normal=point+24;
    metreVector(point,game_x(v),game_y(v),game_z(v));
    ph_vset(normal,scaledQ(game_x(f)),scaledQ(game_y(f)),scaledQ(game_z(f)));
    return ph_emit(wreckWorld,a+1,b+1,point,normal,game_ph_metres(game_max(0,depth)));
}
fn vertexContacts(best,i,other,reverse){
    let f=load64(best+24);let sep=load64(best);let n=0;
    let v=wreckPoint(i,0);let end=wreckPoint(i,load64(cell(i)));
    while v<end && n<5 {
        let depth= -planeDistance(f,v);
        if reverse {depth= -depth-sep;}
        if depth>= -1000000 && insideCell(other,v) {
            wreckContact(best,v,depth/1000000);n=n+1;
        }
        v=v+24;
    }
    return n;
}
// For an edge striking an edge, neither face normal necessarily points
// along the shortest separation. The two clipping planes define the
// supporting ridge. Project both solids on the cross axis before using it.
fn ridgeAxis(best,a,b,enter,leave){
    if !enter || !leave {return 0;}
    let ref=load64(best+8);let inc=load64(best+16);
    let edge=best+144;let ridge=edge+24;let axis=ridge+24;
    game_vector(edge,game_x(b)-game_x(a),game_y(b)-game_y(a),game_z(b)-game_z(a));
    fixed3_cross(ridge,enter,leave);
    if !fixed3_normalize(edge) || !fixed3_normalize(ridge) {return 0;}
    fixed3_cross(axis,ridge,edge);
    if !fixed3_normalize(axis) {return 0;}
    let x=game_x(axis);let y=game_y(axis);let z=game_z(axis);
    if cutDot(section(ref),x,y,z)>cutDot(section(inc),x,y,z) {
        x= -x;y= -y;z= -z;game_vector(axis,x,y,z);
    }
    let hi= -999999999999;let lo=999999999999;
    let v=wreckPoint(ref,0);let end=wreckPoint(ref,load64(cell(ref)));
    while v<end {hi=game_max(hi,cutDot(v,x,y,z));v=v+24;}
    v=wreckPoint(inc,0);end=wreckPoint(inc,load64(cell(inc)));
    while v<end {lo=game_min(lo,cutDot(v,x,y,z));v=v+24;}
    if lo-hi>load64(best) {store64(best,lo-hi);store64(best+24,axis);}
}
// Two edges may cross without either polyhedron containing a vertex.
// Clip the edge against every half space. Disjoint convex pieces never
// receive impulses merely because their axis-aligned bounds overlap.
fn clipWreckEdge(other,a,b,best){
    let lo=0;let hi=1000000;let enter=0;let leave=0;
    let f=wreckPlane(other,0);let end=f+load64(cell(other)+8)*32;
    while f<end {
        let d=planeDistance(f,a);let e=planeDistance(f,b);
        if d>0 && e>0 {return 0;}
        if d>0 {
            let t=d*1000000/(d-e);if t>lo {lo=t;enter=f;}
        }
        if e>0 {
            let t=d*1000000/(d-e);if t<hi {hi=t;leave=f;}
        }
        if lo>hi {return 0;}
        f=f+32;
    }
    ridgeAxis(best,a,b,enter,leave);
    let v=best+48;let k=0;
    while k<24 {store64(v+k,axisAt(a+k,b+k,(lo+hi)/2));k=k+8;}
    return wreckContact(best,v,-load64(best)/1000000);
}
fn edgeContacts(best,i,other){
    let p=cell(i);let plane=load64(best+24);let j=0;
    while j<load64(p+8) {
        let face=polyFace(p,j);let count=load64(face+32);
        let list=polyIndex(p,load64(face+24));
        let prev=load64(list+(count-1)*8);let k=0;
        while k<count {
            let id=load64(list+k*8);
            let a=wreckPoint(i,prev);let b=wreckPoint(i,id);
            if (planeDistance(plane,a)<=0 || planeDistance(plane,b)<=0) && clipWreckEdge(other,a,b,best) {return 1;}
            prev=id;k=k+1;
        }
        j=j+1;
    }
    return 0;
}
// Consecutive substeps tend to separate a pair on the same face.
// Retest its current plane against the other body's current vertices.
// For an overlap keep a *strict* lower bound, so the full pass can
// choose the original first face even when several projections tie.
fn previousAxis(f,a,b){
    let other=a;
    if f>=wreckPlane(a,0) && f<wreckPlane(a,cutLimit) {other=b;}
    let v=wreckPoint(other,0);let end=wreckPoint(other,load64(cell(other)));
    let low=999999999999;
    let x=game_x(f);let y=game_y(f);let z=game_z(f);
    while v<end {
        low=game_min(low,cutDot(v,x,y,z));v=v+24;
    }
    return low-load64(f+24);
}
fn touchWreck(a,b){
    let best=ph_scratch(wreckWorld);
    let slot=lastAxis+8*(rigidLimit*game_min(a,b)+game_max(a,b));
    let axis=load64(slot);
    let bound= -999999999999;
    if axis {
        let sep=previousAxis(axis,a,b);
        if sep>1000000 {return 0;}
        bound=sep-1;
    }
    store64(best,bound);
    let overlap=faceAxes(a,b,best) && faceAxes(b,a,best);
    store64(slot,load64(best+24));
    if !overlap {return 0;}
    let ref=load64(best+8);let inc=load64(best+16);
    let n=vertexContacts(best,inc,ref,0);
    if n<3 {n=n+vertexContacts(best,ref,inc,1);}
    if !n {return edgeContacts(best,inc,ref);}
    return 1;
}
fn hullPairs(rate){
    let i=1;
    while i<rigidCount {
        let id=load64(wreckOrder+i*8);let j=i;
        let lo=load64(section(id)+80);
        while j && load64(section(load64(wreckOrder+(j-1)*8))+80)>lo {
            store64(wreckOrder+j*8,load64(wreckOrder+(j-1)*8));j=j-1;
        }
        store64(wreckOrder+j*8,id);i=i+1;
    }
    i=0;
    while i<rigidCount {
        let a=load64(wreckOrder+i*8);let x=section(a);let j=i+1;
        while load64(x+280)==rate && j<rigidCount && load64(section(load64(wreckOrder+j*8))+80)<=load64(x+104) {
            let b=load64(wreckOrder+j*8);let y=section(b);
            if load64(y+280)==rate && (!load64(x+272) || !load64(y+272)) &&
               load64(x+112)>=load64(y+88) && load64(y+112)>=load64(x+88) &&
               load64(x+120)>=load64(y+96) && load64(y+120)>=load64(x+96) &&
               (wreckAwake(x) || wreckAwake(y)) && touchWreck(a,b) {
                if a>=wreckLimit || b>=wreckLimit {strikeAirframe(a,b);}
                if !attachedHull(a) && !attachedHull(b) {mergeWreck(x,y);}
                wreckCollisions=wreckCollisions+1;
            }
            j=j+1;
        }
        i=i+1;
    }
}
fn groundImpulse(i,x,y,z,d){
    let w=wreckWorld;let pt=ph_scratch(w);let normal=pt+24;
    metreVector(pt,x,y,z);
    metreVector(normal,terrainAt(x-82,z)-terrainAt(x+82,z),164,terrainAt(x,z-82)-terrainAt(x,z+82));
    ph_normalize(normal,normal);
    ph_emit(w,0,i+1,pt,normal,game_ph_metres(game_max(0,d)));
    store64(load64(section(i)+160)+176,1);
}
fn wreckOverMud(s){
    if wavePeak>2 {return 1;}
    if !detonations && !wreckDents && !blastTicks {return 0;}
    let z=game_max(0,(load64(s+96)+92400)/6400);
    let z1=game_min(31,(load64(s+120)+92400)/6400);
    let x0=game_max(0,(load64(s+80)+102400)/6400);
    let x1=game_min(31,(load64(s+104)+102400)/6400);
    while z<=z1 {
        let x=x0;while x<=x1 {
            if load8(touched+z*32+x) {return 1;}
            x=x+1;
        }
        z=z+1;
    }
    return 0;
}
// Include the far neighbour of the last cell. The triangle under an
// edge can use that vertex even if it is outside the plate's bounds.
fn supportCeiling(s){
    let z=game_max(0,(load64(s+96)+92400)/1600);
    let z1=game_min(128,(load64(s+120)+92599)/1600);
    let x0=game_max(0,(load64(s+80)+102400)/1600);
    let x1=game_min(128,(load64(s+104)+102599)/1600);
    let high=0;
    while z<=z1 {
        let p=soilPeaks+(z*129+x0)*8;
        let end=soilPeaks+(z*129+x1)*8;
        while p<=end {
            if load64(p)>high {high=load64(p);}
            p=p+8;
        }
        z=z+1;
    }
    return high+wavePeak+1;
}
fn advanceEdge(t,step,start){
    if t<start {return t+(start-t+step-1)/step*step;}
    return t;
}
// A broad panel can span two banks. A single deepest point lets the
// panel rock between the banks and eventually sleep partway through one.
// The first record is the weaker contact (the scan's rejection threshold).
// The second is the strongest. Keep their lever arms at least 75 cm apart.
fn rimSample(best,d,x,y,z){
    let high=best+32;
    let target=high;
    if load64(high)>load64(best) {
        let dx=x-load64(high+8);let dz=z-load64(high+24);
        let far=dx*dx+dz*dz>=750*750;
        if d<=load64(high) {
            if !far {return 0;}
            target=best;
        }else if far {gr_copy(best,high,32);}
    }
    store64(target,d);game_vector(target+8,x,y,z);
}
// Interpolate thousands of edge crossings per tick. Split the millionths
// divisor into 64 * 15625 and use ceil(2^44/15625) for the second factor.
// Exact through the full map width, including truncation toward zero.
fn edgeStep(delta,t){
    let d=(((game_abs(delta)*t)>>6)*1125899907)>>44;
    if delta<0 {return -d;}
    return d;
}
// Gap is linear inside each terrain triangle. Its minimum over a shard
// face lies at a shard vertex, a crossing of two edges, or a terrain node
// under the face. The last two cases let a wide plate bridge a crater.
fn rimCrossings(a,b,best,ceiling){
    let x=game_x(a);let y=game_y(a);let z=game_z(a);
    let dx=game_x(b)-x;let dy=game_y(b)-y;let dz=game_z(b)-z;
    if y>ceiling && game_y(b)>ceiling {return 0;}
    let ex=firstEdge(x,dx);let ez=firstEdge(z,dz);let ed=firstEdge(x+z,dx+dz);
    let sx=200000000/game_max(1,game_abs(dx));let sz=200000000/game_max(1,game_abs(dz));
    let sd=200000000/game_max(1,game_abs(dx+dz));
    if y>ceiling {
        let start=(y-ceiling)*1000000/(-dy);
        ex=advanceEdge(ex,sx,start);ez=advanceEdge(ez,sz,start);ed=advanceEdge(ed,sd,start);
    }
    let t=game_min(ed,game_min(ex,ez));
    while t<1000000 {
        let h=y+edgeStep(dy,t);
        if h<=ceiling {
            let u=x+edgeStep(dx,t);let v=z+edgeStep(dz,t);
            let d=soilAt(u,v)-h;
            if wavePeak && d+wavePeak>load64(best) {d=d+groundOffset(u,v);}
            if d>load64(best) {rimSample(best,d,u,h,v);}
        }else if dy>=0 {return 0;}
        if ex==t {ex=ex+sx;}
        if ez==t {ez=ez+sz;}
        if ed==t {ed=ed+sd;}
        t=game_min(ed,game_min(ex,ez));
    }
}
// Clip an inclusive row to u + du * column >= 0. No row is more
// than 1,025 nodes wide. The sentinels therefore produce an empty span.
fn spanFirst(u,du,first){
    if u+du*first>=0 {return first;}
    if du<=0 {return 1025;}
    return (du-1-u)/du;
}
fn spanLast(u,du,last){
    if u+du*last>=0 {return last;}
    if du>=0 || u<0 {return -1;}
    return u/(-du);
}
fn rimNodes(a,b,c,best,ceiling){
    let x=game_x(a);let y=game_y(a);let z=game_z(a);
    let low=game_min(y,game_min(game_y(b),game_y(c)));
    if low>ceiling {return 0;}
    let bx=game_x(b)-x;let bz=game_z(b)-z;let by=game_y(b)-y;
    let cx=game_x(c)-x;let cz=game_z(c)-z;let cy=game_y(c)-y;
    let area=bx*cz-bz*cx;
    if !area {return 0;}
    if area<0 {area= -area;bx= -bx;bz= -bz;cx= -cx;cz= -cz;}
    let x0=game_max(0,(game_min(x,game_min(game_x(b),game_x(c)))+102599)/200);
    let x1=game_min(1024,(game_max(x,game_max(game_x(b),game_x(c)))+102400)/200);
    let j=game_max(0,(game_min(z,game_min(game_z(b),game_z(c)))+92599)/200);
    let z1=game_min(1024,(game_max(z,game_max(game_z(b),game_z(c)))+92400)/200);
    // Clip each scan line to the vertical range that could reach the
    // surface before touching the fine grid. All quantities are linear
    // across a triangle, even on a steeply tilted panel.
    let du=200*cz;let dv= -200*bz;let dh=by*du+cy*dv;
    let limit=(ceiling+1-y)*area;
    let dx=x0*200-102400-x;
    let dw= -du-dv;
    while j<=z1 {
        let dz=j*200-92400-z;
        let u=dx*cz-dz*cx;let v=dz*bx-dx*bz;let h=by*u+cy*v;
        // Intersect the horizontal span with all three projected edges,
        // plus the support ceiling. Keep the same inclusive edge rule.
        let first=0;let last=x1-x0;
        if h>limit {
            if dh>=0 {last= -1;}else{first=(h-limit)/(-dh);}
        }else if dh>0 && h+last*dh>limit {last=(limit-h)/dh;}
        let w=area-u-v;
        if first<=last {
            first=spanFirst(u,du,first);
            last=spanLast(u,du,last);
        }
        if first<=last {
            first=spanFirst(v,dv,first);
            last=spanLast(v,dv,last);
        }
        if first<=last {
            first=spanFirst(w,dw,first);
            last=spanLast(w,dw,last);
        }
        if first<=last {
            let i=x0+first;let end=x0+last;
            h=h+dh*first;
            let surface=address(i,j);
            while i<=end {
                let floor=sa_s16(surface);
                let height=y+h/area;
                if floor+wavePeak-height>load64(best) {
                    let px=i*200-102400;
                    if wavePeak {floor=floor+groundOffset(px,z+dz);}
                    if floor-height>load64(best) {
                        rimSample(best,floor-height,px,height,z+dz);
                    }
                }
                surface=surface+4;h=h+dh;i=i+1;
            }
        }
        j=j+1;
    }
}
fn rimContact(i,face,best,ceiling){
    let m=load64(face+32);let list=polyIndex(cell(i),load64(face+24));
    let a=wreckPoint(i,load64(list));let b=a;let k=1;
    let cornerDepth= -2;
    let j=0;
    while j<m {
        let gap=wreckGaps+8*load64(list+8*j);
        cornerDepth=game_max(cornerDepth,load64(gap));
        j=j+1;
    }
    store64(best,cornerDepth);store64(best+32,cornerDepth);
    while k<=m {
        let c=wreckPoint(i,load64(list+(k%m)*8));
        rimCrossings(b,c,best,ceiling);
        if k>=2 && k<m {rimNodes(a,b,c,best,ceiling);}
        k=k+1;b=c;
    }
    // Corners already supplied their own impulses. The strongest point
    // can drift towards the other as the scan progresses, so check again.
    if load64(best+32)>cornerDepth {
        groundImpulse(i,load64(best+40),load64(best+48),load64(best+56),load64(best+32));
    }
    if load64(best)>cornerDepth {
        let dx=load64(best+40)-load64(best+8);let dz=load64(best+56)-load64(best+24);
        if dx*dx+dz*dz>=750*750 {
            groundImpulse(i,load64(best+8),load64(best+16),load64(best+24),load64(best));
        }
    }
}
fn wreckGround(i){
    let s=section(i);
    if load64(s+88)>terrainCeiling()+1 {return 0;}
    let ceiling=supportCeiling(s);
    if load64(s+88)>ceiling {return 0;}
    let p=cell(i);
    let v=wreckPoint(i,0);let end=wreckPoint(i,load64(p));let gap=wreckGaps;
    while v<end {
        let x=game_x(v);let y=game_y(v);let z=game_z(v);
        let d= -2;
        if y<=ceiling {
            d=terrainAt(x,z)-y;
            if d>= -1 {groundImpulse(i,x,y,z,d);}
        }
        store64(gap,d);gap=gap+8;v=v+24;
    }
    if wreckOverMud(s) {
        let j=0;
        while j<load64(p+8) {
            if game_y(wreckPlane(i,j))<0 {rimContact(i,polyFace(p,j),ph_scratch(wreckWorld)+64,ceiling);}
            j=j+1;
        }
    }
}
