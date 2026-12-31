import "../flexscript/libs/game/destruction.flex";
import "ground_motion.flex";
import "excavation.flex";
import "highlands.flex";

// The near battlefield and distant highlands share a boundary. Only the
// near field needs the dense, permanent 20 cm deformation grid.
global battlefield=0;
global terrain=0;
global tiles=0;
global touched=0;
global detailed=0;
global tileVersion=0;
global detonations=0;
global wreckDents=0;

fn address(gx,gz){return destruction_node(battlefield,gx,gz);}
fn terrainInit(){
    if !battlefield {
        battlefield=destruction_ground(1024,-102400,-92400);
        terrain=destruction_heights(battlefield);
        highlands=gr_zero(alloc(1025*4100),1025*4100);
        touched=destruction_tiles(battlefield);
        tiles=alloc(3072);chargePit=destruction_pit(pitRadius,pitDepth);
        pitTicks=destruction_pit_ticks();
    }else {destruction_ground_reset(battlefield);}
    detailed=0;detonations=0;wreckDents=0;
    wavePixels=destruction_waves(battlefield);waveActive=0;wavePeak=0;
}
fn terrainStart(){return destruction_first_row(battlefield);}
fn terrainRows(){return destruction_rows(battlefield);}
fn terrainData(){return terrain+terrainStart()*4100;}
fn terrainUploaded(){destruction_uploaded(battlefield);}
fn terrainCount(){return detailed;}
fn terrainTiles(){
    if tileVersion!=destruction_tile_version(battlefield) {
        let i=0;let start=0;let end=1023;
        while i<1024 {
            let at=end;let unit=32;
            if load8(touched+i) {at=start;start=start+1;unit=1;}
            else {end=end-1;}
            store8(tiles+at*3,i%32);store8(tiles+at*3+1,i/32);store8(tiles+at*3+2,unit);
            i=i+1;
        }
        detailed=start;tileVersion=destruction_tile_version(battlefield);
    }
    return tiles;
}
fn soilIndex(mm){return destruction_index_mm(mm);}
fn soilAt(x,z){return destruction_soil(battlefield,x,z);}
fn terrainAt(x,z){
    if lineFront && (game_abs(x)>102400 || game_abs(z-10000)>102400) {return hillHeight(x,z);}
    let h=soilAt(x,z);
    if wavePeak {h=h+groundOffset(x,z);}
    return h;
}
fn terrainCeiling(){return 680+wavePeak;}
// Trace a fast projectile across the actual triangles. Terrain is linear until
// the segment crosses an X edge, a Z edge or an X+Z diagonal. Checking those
// boundaries also catches a raised rim between two clear endpoints.
// Clip 'to' to the first contact. Return its fraction of the tick in
// millionths (at least 1), or zero if the whole segment is clear.
fn groundContact(from,to){
    let x=game_x(from);let y=game_y(from);let z=game_z(from);
    if !lineFront && y>terrainCeiling() && game_y(to)>terrainCeiling() {return 0;}
    let dx=game_x(to)-x;let dy=game_y(to)-y;let dz=game_z(to)-z;
    let ex=destruction_first_edge(x,dx);let ez=destruction_first_edge(z,dz);let ed=destruction_first_edge(x+z,dx+dz);
    let prev=0;let gap=y-terrainAt(x,z);
    while prev<1000000 && gap>0 {
        let t=game_min(1000000,game_min(ed,game_min(ex,ez)));
        let floor=terrainAt(x+dx*t/1000000,z+dz*t/1000000);
        let next=y+dy*t/1000000-floor;
        if next<=0 {
            prev=prev+(t-prev)*gap/(gap-next);
        }else{
            prev=t;
        }
        gap=next;
        if ex==t {ex=ex+200000000/game_abs(dx);}
        if ez==t {ez=ez+200000000/game_abs(dz);}
        if ed==t {ed=ed+200000000/game_abs(dx+dz);}
    }
    if gap>0 {return 0;}
    x=x+dx*prev/1000000;z=z+dz*prev/1000000;
    game_vector(to,x,terrainAt(x,z),z);
    return game_max(1,prev);
}
fn crater(x,z,radius,depth) {
    let hit=digCrater(x,z,radius,depth,detonations+1);
    detonations=detonations+hit;
    return hit;
}
fn digCrater(x,z,radius,depth,serial){
    return destruction_crater(battlefield,x,z,radius,depth,serial);
}
fn pressMud(x,z,radius,depth,dx,dz){
    return destruction_gouge(battlefield,x,z,radius,depth,dx,dz,wreckDents);
}

// March only where the sight ray could meet the changing ground. Refine the
// last interval to a millimetre so hit flashes sit on the current surface.
fn groundRay(limit){
    let x=game_x(sight);let y=game_y(sight);let z=game_z(sight);
    let fx=game_freecam_fx(sight);let fy=game_freecam_fy(sight);let fz=game_freecam_fz(sight);
    let ceiling=terrainCeiling();if lineFront {ceiling=30400;}
    if fy>=0 && y>ceiling {return limit;}
    let d=0;
    if fy<0 && y>ceiling {d=(y-ceiling)*1000000/(-fy);}
    while d<limit {
        let h=y+d*fy/1000000;
        if h>ceiling && fy>0 {return limit;}
        if h<=terrainAt(x+d*fx/1000000,z+d*fz/1000000) {
            let back=game_max(0,d-100);
            while d-back>1 {
                let t=(d+back)/2;
                if y+t*fy/1000000<=terrainAt(x+t*fx/1000000,z+t*fz/1000000) {d=t;}
                else {back=t;}
            }
            return d;
        }
        d=d+100;
    }
    return limit;
}
