// Convex fracture of the revolved PuppyCAD skin. Clip both sides of each
// cut in integer millimetres. The shared cut edges close the two new faces.
// The renderer, mass integrals and rigid contacts all read these polygons.
global wreckLimit=80;
global cutLimit=384;
global cutCells=0;
global cutWork=0;
global cutScratch=0;
global cutRng=1;
global cutSeed=72941;
global hullPieces=0;
global cutTarget=0;
global cutAttempts=0;
global measuredCells=0;
global cutReady=0;
global cutFault=0;
global cutVolume=0;
global cutTotal=0;

// Interactive hosts supply a fresh seed on deployment. Replays set one
// explicitly. None of the draws here consume the gun, audio or weather RNG.
fn seedWreck(seed){cutSeed=game_max(1,seed&4294967295);return 1;}
fn fractureRand(range){
    let x=cutRng;
    x=(x^(x<<13))&4294967295;x=x^(x>>17);
    cutRng=(x^(x<<5))&4294967295;
    return cutRng%range;
}
// Header: vertex/face/index counts, bounding box, centre of mass, volume
// times six, radius, inertia per kg, inverse principal frame. Faces store
// outward normal, first index, vertex count and material (zero is skin).
fn polyBytes(){return 256+cutLimit*(24+48+32);}
fn polyPoint(p,i){return p+256+i*24;}
fn polyFace(p,i){return polyPoint(p,cutLimit)+i*48;}
fn polyIndex(p,i){return polyFace(p,cutLimit)+i*8;}
fn facePoint(p,f,i){return polyPoint(p,load64(polyIndex(p,load64(f+24)+i)));}
fn initCuts(){
    if !cutCells {
        cutCells=alloc(wreckLimit*8);
        let i=0;
        while i<wreckLimit {store64(cutCells+i*8,alloc(polyBytes()));i=i+1;}
        cutWork=alloc(polyBytes());
    }
    cutRng=cutSeed;cutFault=0;hullPieces=0;
}
fn cell(i){
    if i>=wreckLimit {return flightHull((i-wreckLimit)%airParts);}
    return load64(cutCells+i*8);
}
fn newPoint(p,x,y,z){
    let n=load64(p);
    if n>=cutLimit {cutFault=1;return 0;}
    game_vector(polyPoint(p,n),x,y,z);
    store64(p,n+1);
    return n;
}
fn weldPoint(p,x,y,z){
    let i=0;
    while i<load64(p) {
        let v=polyPoint(p,i);
        if game_x(v)==x && game_y(v)==y && game_z(v)==z {return i;}
        i=i+1;
    }
    return newPoint(p,x,y,z);
}
fn newFace(p,material){
    let i=load64(p+8);
    if i>=cutLimit {cutFault=2;return polyFace(p,0);}
    let f=polyFace(p,i);
    store64(f+24,load64(p+16));store64(f+32,0);store64(f+40,material);
    return f;
}
fn corner(p,f,id){
    let k=load64(p+16);let n=load64(f+32);
    if k>=cutLimit*4 {cutFault=3;return 0;}
    if n && load64(polyIndex(p,k-1))==id {return 0;}
    store64(polyIndex(p,k),id);store64(p+16,k+1);store64(f+32,n+1);
}
fn endFace(p,f){
    let n=load64(f+32);let first=load64(f+24);
    if n>1 && load64(polyIndex(p,first))==load64(polyIndex(p,first+n-1)) {
        n=n-1;store64(p+16,first+n);store64(f+32,n);
    }
    if n<3 {store64(p+16,first);return 0;}
    store64(p+8,load64(p+8)+1);
    return 1;
}
fn polyBounds(p){
    let i=0;
    while i<3 {
        let k=i*8;let u=load64(polyPoint(p,0)+k);let v=u;let j=1;
        while j<load64(p) {
            let t=load64(polyPoint(p,j)+k);
            u=game_min(u,t);v=game_max(v,t);j=j+1;
        }
        store64(p+24+k,u);store64(p+48+k,v);i=i+1;
    }
}
fn skinRadius(i){return sa_s16(profile+200+2*i)&65535;}
// Keep the convex outline across narrow recessed trim. Sample the same
// 28 full-scale radii used to trace bullets against the intact spire.
fn skinSolid(p){
    gr_zero(p,24);
    let rings=cutWork;let count=0;let j=0;
    while j<=27 {
        let keep=0;
        while count>1 && !keep {
            let a=load64(rings+(count-2)*8);let b=load64(rings+(count-1)*8);
            if (skinRadius(b)-skinRadius(a))*(j-b)>(skinRadius(j)-skinRadius(b))*(b-a) {keep=1;}
            else {count=count-1;}
        }
        store64(rings+count*8,j);count=count+1;j=j+1;
    }
    let sides=game_min(20,(cutLimit-4)/game_max(1,count-1));
    let offset=fractureRand(360000);let last=0;
    j=0;
    while j<count {
        let sample=load64(rings+j*8);let r=skinRadius(sample);
        let start=load64(p);let a=0;
        while a<sides {
            let angle=offset+a*360000/sides;
            newPoint(p,r*fixed3_cos(angle)/1000000,sample*hullTop/27,r*fixed3_sin(angle)/1000000);
            if !r {a=sides;}
            a=a+1;
        }
        if j {
            a=0;
            while a<sides {
                let b=(a+1)%sides;let f=newFace(p,0);
                if j==1 {corner(p,f,last);}
                else {corner(p,f,last+a);corner(p,f,last+b);}
                if j==count-1 {corner(p,f,start);}
                else {corner(p,f,start+b);corner(p,f,start+a);}
                endFace(p,f);a=a+1;
            }
        }
        last=start;j=j+1;
    }
    polyBounds(p);
}
fn cutDot(v,x,y,z){return game_x(v)*x+game_y(v)*y+game_z(v)*z;}
fn cutCoord(a,b,sa,sb){
    // Identical rounding from either direction on the shared edge.
    let value=load64(a)*sb+load64(b)*sa;
    if value<0 {return (value-(sa+sb)/2)/(sa+sb);}
    return (value+(sa+sb)/2)/(sa+sb);
}
// Each crossed polygon contributes one edge. Follow their actual endpoint
// IDs to close the loop, including nearly collinear edges at the tapered tips.
fn splitCap(p,cap,n,material){
    let f=newFace(p,material);let start=load64(cap);let id=start;let i=0;
    while i<n {
        corner(p,f,id);
        let k=i;
        while k<n && load64(cap+16*k)!=id && load64(cap+16*k+8)!=id {k=k+1;}
        if k==n {return 0;}
        let a=load64(cap+16*k);let b=load64(cap+16*k+8);
        if a==id {id=b;}else {id=a;}
        gr_copy(cap+16*k,cap+16*i,16);i=i+1;
        if id==start && i<n {return 0;}
    }
    return id==start && endFace(p,f);
}
fn clipHalf(src,dst,signed,side,material){
    gr_zero(dst,24);
    let cap=signed+cutLimit*8;let n=0;let i=0;
    while i<load64(src+8) {
        let face=polyFace(src,i);let f=newFace(dst,load64(face+40));
        let m=load64(face+32);let list=polyIndex(src,load64(face+24));
        let previous=load64(list+8*(m-1));let k=0;let edge= -1;
        while k<m {
            let id=load64(list+8*k);
            let d=load64(signed+8*previous)*side;let e=load64(signed+8*id)*side;
            let v=polyPoint(src,id);
            if (d<0)!=(e<0) {
                let u=polyPoint(src,previous);let a=game_abs(d);let b=game_abs(e);
                let j=weldPoint(dst,cutCoord(u,v,a,b),cutCoord(u+8,v+8,a,b),cutCoord(u+16,v+16,a,b));
                corner(dst,f,j);
                if edge== -1 {edge=j;}
                else {
                    if edge<0 || edge==j {return 0;}
                    store64(cap+n*16,edge);store64(cap+n*16+8,j);n=n+1;edge= -2;
                }
            }
            if e>=0 {corner(dst,f,weldPoint(dst,game_x(v),game_y(v),game_z(v)));}
            previous=id;k=k+1;
        }
        endFace(dst,f);i=i+1;
    }
    if n<3 || !splitCap(dst,cap,n,material) {return 0;}
    polyBounds(dst);
    return !cutFault;
}
fn cellWidth(p,k){return load64(p+48+k)-load64(p+24+k);}
fn divideCell(index){
    let p=cell(index);let axis=0;let k=8;
    while k<24 {
        if cellWidth(p,k)>cellWidth(p,axis) {axis=k;}
        k=k+8;
    }
    let normal=cutScratch;let signed=normal+24;
    game_vector(normal,fractureRand(1401)-700,fractureRand(1401)-700,fractureRand(1401)-700);
    store64(normal+axis,1000);
    let lo=1000000000;let hi= -1000000000;
    k=0;
    while k<load64(p) {
        let d=cutDot(polyPoint(p,k),game_x(normal),game_y(normal),game_z(normal));
        store64(signed+k*8,d);lo=game_min(lo,d);hi=game_max(hi,d);k=k+1;
    }
    if hi-lo<1100000 {return 0;}
    let ratio=300+fractureRand(401);
    if hullPieces>38 {ratio=216+fractureRand(569);}
    let plane=lo+(hi-lo)*ratio/1000;
    // Miss the existing vertices by a few millimetres to avoid sliver faces.
    k=0;while k<load64(p) {
        let d=load64(signed+k*8)-plane;
        if game_abs(d)<5000 {return 0;}
        store64(signed+k*8,d);k=k+1;
    }
    if !clipHalf(p,cutWork,signed,1,hullPieces) {return 0;}
    if !clipHalf(p,cell(hullPieces),signed,-1,hullPieces) {return 0;}
    store64(cutCells+8*index,cutWork);cutWork=p;
    hullPieces=hullPieces+1;
    return 1;
}
// The seed and hull are already known during the fuse. Cut and measure
// a few cells per tick. No bodies or impulses exist until the blast arrives.
fn prepareHull(){
    if cutReady {return 1;}
    if !cutTarget {
        initCuts();wreckVersion=wreckVersion+1;
        if !cutScratch {cutScratch=alloc(cutLimit*24+128);}
        skinSolid(cell(0));hullPieces=1;
        cutVolume=skinVolume6(cell(0));cutTotal=0;
        cutTarget=56+fractureRand(19);cutAttempts=0;measuredCells=0;
        return 0;
    }
    let budget=3;
    while hullPieces<cutTarget && !cutFault && cutAttempts<cutTarget*8 {
        if !budget {return 0;}
        // Split the largest volumes first. The last cuts scatter smaller
        // shards among broad plates instead of reducing every piece equally.
        let chosen=fractureRand(hullPieces);
        if hullPieces<38 || fractureRand(3)==0 {
            let i=0;let best=0;
            while i<hullPieces {
                let p=cell(i);
                let score=cellWidth(p,0)*cellWidth(p,8)*cellWidth(p,16)*(65+fractureRand(70));
                if score>best {best=score;chosen=i;}
                i=i+1;
            }
        }
        divideCell(chosen);cutAttempts=cutAttempts+1;budget=budget-1;
    }
    while budget && measuredCells<hullPieces {
        cutTotal=cutTotal+massProperties(cell(measuredCells));
        measuredCells=measuredCells+1;budget=budget-1;
    }
    cutReady=measuredCells==hullPieces;
    return cutReady;
}

// Split the solid into tetrahedra about an interior point. The first
// moments give the true volume centroid. Integrate the inertia tensor
// about that centroid in a second pass, using cm to keep sums in 64 bits.
fn tetraVolume6(o,a,b,c){
    let x=game_x(a)-game_x(o);let y=game_y(a)-game_y(o);let z=game_z(a)-game_z(o);
    let u=game_x(b)-game_x(o);let v=game_y(b)-game_y(o);let w=game_z(b)-game_z(o);
    let r=game_x(c)-game_x(o);let s=game_y(c)-game_y(o);let t=game_z(c)-game_z(o);
    return game_abs(x*(v*t-w*s)+y*(w*r-u*t)+z*(u*s-v*r));
}
// The intact hull needs only a reference volume. Its first moment in
// world millimetres can exceed 64 bits at this scale. Fan the convex
// skin about its keel, then integrate mass and inertia on the cuts only.
fn skinVolume6(p){
    let keel=polyPoint(p,0);let total=0;let i=0;
    while i<load64(p+8) {
        let f=polyFace(p,i);let a=facePoint(p,f,0);let j=2;
        while j<load64(f+32) {
            total=total+tetraVolume6(keel,a,facePoint(p,f,j-1),facePoint(p,f,j));
            j=j+1;
        }
        i=i+1;
    }
    return total;
}
fn tetraMoment(o,a,b,c){
    let x=(load64(a)-load64(o))/10;let y=(load64(b)-load64(o))/10;let z=(load64(c)-load64(o))/10;
    return x*x+y*y+z*z+x*y+x*z+y*z;
}
fn tetraProduct(o,a,b,c,i,j){
    let x=(load64(a+i)-load64(o+i))/10;let y=(load64(b+i)-load64(o+i))/10;let z=(load64(c+i)-load64(o+i))/10;
    let u=(load64(a+j)-load64(o+j))/10;let v=(load64(b+j)-load64(o+j))/10;let w=(load64(c+j)-load64(o+j))/10;
    return (x+y+z)*(u+v+w)+x*u+y*v+z*w;
}
fn massProperties(p){
    let o=p+72;let i=0;let x=0;let y=0;let z=0;
    while i<load64(p) {
        let v=polyPoint(p,i);x=x+game_x(v);y=y+game_y(v);z=z+game_z(v);i=i+1;
    }
    let n=load64(p);if n<4 {cutFault=4;return 0;}
    game_vector(o,x/n,y/n,z/n);x=0;y=0;z=0;
    let vol=0;i=0;
    while i<load64(p+8) {
        let f=polyFace(p,i);let a=facePoint(p,f,0);
        let nx=0;let ny=0;let nz=0;let k=2;
        while k<load64(f+32) {
            let b=facePoint(p,f,k-1);let c=facePoint(p,f,k);
            let u=game_x(b)-game_x(a);let v=game_y(b)-game_y(a);let w=game_z(b)-game_z(a);
            let r=game_x(c)-game_x(a);let s=game_y(c)-game_y(a);let t=game_z(c)-game_z(a);
            nx=nx+v*t-w*s;ny=ny+w*r-u*t;nz=nz+u*s-v*r;
            let d=tetraVolume6(o,a,b,c);vol=vol+d;
            x=x+d*(game_x(a)+game_x(b)+game_x(c));
            y=y+d*(game_y(a)+game_y(b)+game_y(c));
            z=z+d*(game_z(a)+game_z(b)+game_z(c));
            k=k+1;
        }
        if cutDot(o,nx,ny,nz)>cutDot(a,nx,ny,nz) {nx= -nx;ny= -ny;nz= -nz;}
        game_vector(f,nx,ny,nz);
        if !fixed3_normalize(f) {cutFault=5;}
        i=i+1;
    }
    if !vol {cutFault=6;return 0;}
    game_vector(o,(x/vol+game_x(o))/4,(y/vol+game_y(o))/4,(z/vol+game_z(o))/4);
    store64(p+96,vol);
    let radius=0;
    i=0;while i<n {radius=game_max(radius,distance(o,polyPoint(p,i)));i=i+1;}
    store64(p+104,radius);
    i=0;x=0;y=0;z=0;let yz=0;let zx=0;let xy=0;
    while i<load64(p+8) {
        let f=polyFace(p,i);let a=facePoint(p,f,0);let k=2;
        while k<load64(f+32) {
            let b=facePoint(p,f,k-1);let c=facePoint(p,f,k);
            let weight=tetraVolume6(o,a,b,c)/1000;
            x=x+weight*tetraMoment(o,a,b,c);
            y=y+weight*tetraMoment(o+8,a+8,b+8,c+8);
            z=z+weight*tetraMoment(o+16,a+16,b+16,c+16);
            yz=yz-weight*tetraProduct(o,a,b,c,8,16);
            zx=zx-weight*tetraProduct(o,a,b,c,16,0);
            xy=xy-weight*tetraProduct(o,a,b,c,0,8);
            k=k+1;
        }
        i=i+1;
    }
    let denom=game_max(1,vol/100);
    game_vector(p+112,(y+z)/denom,(x+z)/denom,(x+y)/denom);
    game_vector(p+136,yz/(denom*2),zx/(denom*2),xy/(denom*2));
    return vol;
}

// The five moving emitters leave with their last aim. A tapered octagon
// follows each sleeve and bell. The visible geometry remains the CAD mesh.
fn severMount(p,index){
    gr_zero(p,24);
    let pivot=gunPos(index);let tip=muzzle(index);
    let axis=cutScratch;let side=axis+24;let up=side+24;
    game_vector(axis,game_x(tip)-game_x(pivot),game_y(tip)-game_y(pivot),game_z(tip)-game_z(pivot));
    fixed3_normalize(axis);
    game_vector(side,game_z(axis),0,-game_x(axis));
    if !fixed3_normalize(side) {game_vector(side,1000000,0,0);}
    fixed3_cross(up,axis,side);
    let end=0;
    while end<2 {
        let v=pivot;let radius=706;let back=270;
        if end {v=tip;radius=346;back=0;}
        let f=newFace(p,0);let j=0;
        while j<8 {
            let a=fixed3_sin(j*45000)*radius/1000000;
            let b=fixed3_cos(j*45000)*radius/1000000;
            let id=newPoint(p,0,0,0);let dst=polyPoint(p,id);let k=0;
            while k<24 {
                let t=(a*load64(side+k)+b*load64(up+k)-back*load64(axis+k))/1000000;
                store64(dst+k,load64(v+k)+t);k=k+8;
            }
            game_vector(dst,game_x(dst)-spireX,game_y(dst)-altitude,game_z(dst)-spireZ);corner(p,f,id);j=j+1;
        }
        endFace(p,f);end=end+1;
    }
    let i=0;
    while i<8 {
        let b=(i+1)%8;let f=newFace(p,0);
        corner(p,f,i);corner(p,f,b);corner(p,f,b+8);corner(p,f,i+8);
        endFace(p,f);i=i+1;
    }
    polyBounds(p);massProperties(p);
}
