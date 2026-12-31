// Triangulate once per fracture. Both graphics hosts upload this same
// immutable buffer. Subsequent frames need only the rigid transforms.
// Layout matches the 32-byte PuppyCAD mesh vertex record.
global fractureVertices=0;
global fractureSize=0;
global fractureCapacity=0;
global meshVersion=0;
global meshedCells=0;
global mudBuffer=0;
global mudCount=0;
fn wreckRevision(){return collapsed*wreckVersion;}
fn wreckBodyCount(){return wreckCount;}
fn wreckMeshCount(){return fractureSize;}
fn mudBytes(){return markLimit*32;}
fn mudPacket(){return mudBuffer;}
fn clodVertices(){return 24*(28*80+48*mudCount);}
fn splashVertices(){return 6*(96*81+144*mudCount);}
// Keep airborne mud for longer than the short-lived flashes. Compact the
// live events only. Particle seeds come from world coordinates, not slots.
fn drawMud(){
    if !mudBuffer {mudBuffer=gr_zero(alloc(mudBytes()),mudBytes());}
    mudCount=0;let i=wreckHits;
    // Let the charge eject its own crown of soil without counting a
    // fictitious wreck contact or displacing an entry in the impact log.
    if blastTicks && age<=114 {
        render_float(mudBuffer,game_x(charge),1000);
        render_float(mudBuffer+4,game_y(charge),1000);
        render_float(mudBuffer+8,game_z(charge),1000);
        render_float(mudBuffer+12,age,60);
        render_float(mudBuffer+16,0,1);render_float(mudBuffer+20,0,1);
        render_float(mudBuffer+24,pitRadius,1000);render_float(mudBuffer+28,pitDepth,1000);
        mudCount=1;
    }
    // The same material leaves a missile crater as a heavy wreck landing.
    // Use the contact height before excavation, even for overlapping holes.
    let j=0;
    while airActive && j<missileSlots && mudCount<markLimit {
        let m=missile(j);let t=load64(m+72);
        if load64(m+48)==3 && tick-t<=114 {
            let dst=mudBuffer+32*mudCount;
            airVector(dst,m,(tick-t)*1000/60,1000);
            render_float(dst+16,0,1);render_float(dst+20,0,1);
            render_float(dst+24,missileRadius(t),1000);render_float(dst+28,missileDepth(t),1000);
            mudCount=mudCount+1;
        }
        j=j+1;
    }
    while i && mudCount<markLimit {
        i=i-1;let mark=impactMark(i);
        let elapsed=tick-load64(mark+24);
        if elapsed>114 {return 0;}
        let dst=mudBuffer+32*mudCount;
        render_float(dst,game_x(mark),1000);render_float(dst+4,game_y(mark),1000);
        render_float(dst+8,game_z(mark),1000);render_float(dst+12,elapsed,60);
        render_float(dst+16,load64(mark+56),1000);render_float(dst+20,load64(mark+64),1000);
        render_float(dst+24,load64(mark+40),1000);render_float(dst+28,load64(mark+48),1000);
        mudCount=mudCount+1;
    }
}
// Distances to the three true tear edges, packed in the color bytes.
// Ignore triangulation diagonals and edges between uncut skin polygons.
fn tornEdge(p,f,a,b){
    if load64(f+40) {return 1;}
    let j=0;
    while j<load64(p+8) {
        let face=destruction_face(p,j);
        if load64(face+40) {
            let prev=destruction_face_point(p,face,load64(face+32)-1);let k=0;
            while k<load64(face+32) {
                let next=destruction_face_point(p,face,k);
                if (prev==a && next==b) || (prev==b && next==a) {return 1;}
                prev=next;k=k+1;
            }
        }
        j=j+1;
    }
    return 0;
}
fn edgeHeight(p,f,a,b,v){
    if !tornEdge(p,f,a,b) {return -1;}
    let x=game_x(a)-game_x(v);let y=game_y(a)-game_y(v);let z=game_z(a)-game_z(v);
    let u=game_x(b)-game_x(v);let r=game_y(b)-game_y(v);let s=game_z(b)-game_z(v);
    let area=fixed3_root(dist2(y*s-z*r,z*u-x*s,x*r-y*u));
    return game_clamp((area/game_max(1,distance(a,b))+20)/40,1,255);
}
fn edgeByte(d,opposite){
    if d<0 {return 255;}
    return d*opposite;
}
fn fractureVertex(dst,v,f,id,index,ab,bc,ca){
    let k=0;
    while k<3 {
        render_float(dst+4*k,load64(v+8*k),1000);
        render_float(dst+12+4*k,load64(f+8*k),1000000);
        k=k+1;
    }
    let cut=load64(f+40);
    store8(dst+24,edgeByte(bc,index==0));
    store8(dst+25,edgeByte(ca,index==1));
    store8(dst+26,edgeByte(ab,index==2));
    store8(dst+27,id);
    if cut {cut=cut+20;}
    render_float(dst+28,cut,1);
}
fn buildWreckMesh(budget){
    if meshVersion!=wreckVersion {
        let i=0;let triangles=0;
        while i<hullPieces {
            let p=cell(i);
            triangles=triangles+load64(p+16)-2*load64(p+8);
            i=i+1;
        }
        if triangles*96>fractureCapacity {
            fractureCapacity=game_max(4096,triangles)*96;
            fractureVertices=alloc(fractureCapacity);
        }
        meshVersion=wreckVersion;meshedCells=0;fractureSize=0;
    }
    let dst=fractureVertices+fractureSize*32;
    let i=meshedCells;
    while i<hullPieces && budget {
        let p=cell(i);let j=0;
        while j<load64(p+8) {
            let f=destruction_face(p,j);let a=destruction_face_point(p,f,0);let k=2;
            while k<load64(f+32) {
                let b=destruction_face_point(p,f,k-1);let c=destruction_face_point(p,f,k);
                let ab= -1;let ca= -1;let bc=edgeHeight(p,f,b,c,a);
                if k==2 {ab=edgeHeight(p,f,a,b,c);}
                if k==load64(f+32)-1 {ca=edgeHeight(p,f,c,a,b);}
                fractureVertex(dst,a,f,i,0,ab,bc,ca);
                fractureVertex(dst+32,b,f,i,1,ab,bc,ca);
                fractureVertex(dst+64,c,f,i,2,ab,bc,ca);
                dst=dst+96;k=k+1;
            }
            j=j+1;
        }
        i=i+1;budget=budget-1;
    }
    fractureSize=(dst-fractureVertices)/32;meshedCells=i;
}
fn wreckMesh(){
    buildWreckMesh(wreckLimit);
    return fractureVertices;
}
fn drawWreckFrame(){
    vertex4(360,hullPieces,wreckCount,wreckPeak/1000,wreckTouchdowns,1);
    let i=0;
    while i<wreckCount {
        let s=section(i);let p=cell(i);let slot=732+3*i;
        xyz4(slot,s,load64(p+104));
        vertex4(slot+1,game_x(s+24),game_y(s+24),game_z(s+24),load64(s+48),1000000);
        xyz4(slot+2,p+72,load64(s+88)-terrainAt(game_x(s),game_z(s)));
        i=i+1;
    }
    i=0;while i<24 {
        let mark=impactMark(i+game_max(0,(wreckHits-1-i)/24)*24);
        xyz4(972+i,mark,(tick-load64(mark+24))*1000/60);
        render_float(frame+(361+i/4)*16+(i%4)*4,load64(mark+32),1000);
        i=i+1;
    }
}
