// Rain Spire supplies the PuppyCAD profile, fuse budget and five moving
// cannon shapes. The SDK owns the independent, seedable fracture job.
import "../flexscript/libs/game/destruction.flex";
global wreckLimit=80;
global cutJob=0;
global cutRadii=0;
global mountHulls=0;
global mountScratch=0;
global cutSeed=72941;
global hullPieces=0;
global cutReady=0;
global cutFault=0;
global cutVolume=0;
global cutTotal=0;

fn seedWreck(seed){cutSeed=game_max(1,seed&4294967295);return 1;}
fn fractureRand(range){return destruction_random(cutJob,range);}
fn cell(i){
    if i<0 || i>=wreckLimit+shipCount*airParts {return 0;}
    if i>=wreckLimit {return flightHull((i-wreckLimit)%airParts);}
    if i>=hullPieces+5 {return 0;}
    if i>=hullPieces {return mountHulls+(i-hullPieces)*destruction_solid_bytes();}
    return destruction_piece(cutJob,i);
}
fn prepareHull(){
    if cutReady || cutFault {return cutReady;}
    if !hullPieces {
        if !cutJob {
            cutJob=destruction_create(wreckLimit-5);
            cutRadii=alloc(28*8);mountHulls=alloc(5*destruction_solid_bytes());mountScratch=alloc(72);
        }
        let i=0;
        while i<28 {store64(cutRadii+i*8,sa_s16(profile+200+2*i)&65535);i=i+1;}
        if !destruction_begin_profile(cutJob,cutRadii,28,hullTop,20,56,74,cutSeed) {cutFault=1;return 0;}
        wreckVersion=wreckVersion+1;hullPieces=1;
        cutVolume=destruction_source_volume6(cutJob);cutTotal=0;
        return 0;
    }
    let status=destruction_prepare(cutJob,3);
    if status<0 {cutFault=1;return 0;}
    hullPieces=destruction_count(cutJob);
    cutTotal=destruction_total_volume6(cutJob);
    cutReady=status;return status;
}

// The five moving emitters leave with their last aim. A tapered octagon
// follows each sleeve and bell. The visible geometry remains the CAD mesh.
fn severMount(p,index){
    destruction_solid_reset(p);
    let pivot=gunPos(index);let tip=muzzle(index);
    let axis=mountScratch;let side=axis+24;let up=side+24;
    game_vector(axis,game_x(tip)-game_x(pivot),game_y(tip)-game_y(pivot),game_z(tip)-game_z(pivot));
    fixed3_normalize(axis);
    game_vector(side,game_z(axis),0,-game_x(axis));
    if !fixed3_normalize(side) {game_vector(side,1000000,0,0);}
    fixed3_cross(up,axis,side);
    let end=0;
    while end<2 {
        let v=pivot;let radius=706;let back=270;
        if end {v=tip;radius=346;back=0;}
        let f=destruction_begin_face(p,0);let j=0;
        while j<8 {
            let a=fixed3_sin(j*45000)*radius/1000000;
            let b=fixed3_cos(j*45000)*radius/1000000;
            let id=destruction_vertex(p,0,0,0);let dst=destruction_point(p,id);let k=0;
            while k<24 {
                let t=(a*load64(side+k)+b*load64(up+k)-back*load64(axis+k))/1000000;
                store64(dst+k,load64(v+k)+t);k=k+8;
            }
            game_vector(dst,game_x(dst)-spireX,game_y(dst)-altitude,game_z(dst)-spireZ);destruction_corner(p,f,id);j=j+1;
        }
        destruction_end_face(p,f);end=end+1;
    }
    let i=0;
    while i<8 {
        let b=(i+1)%8;let f=destruction_begin_face(p,0);
        destruction_corner(p,f,i);destruction_corner(p,f,b);destruction_corner(p,f,b+8);destruction_corner(p,f,i+8);
        destruction_end_face(p,f);i=i+1;
    }
    if !destruction_finish(p) {cutFault=1;}
}
