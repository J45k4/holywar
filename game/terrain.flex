import "ground_motion.flex";
import "excavation.flex";
// Each four-byte node holds a permanent height (mm), churned soil and compaction.
// 1024 x 1024 cells, 20 cm per cell. The XZ origin is node (512, 462).
// Flat 6.4 m tiles use one quad at rest or a 4 x 4 grid during a wave.
// Only dented tiles need the full 32 x 32 grid until the next deployment.
global terrain=0;
global soilPeaks=0;
global tiles=0;
global touched=0;
global detailed=0;
global dirtyLo=0;
global dirtyHi=0;
global tileChange=0;
global detonations=0;
global wreckDents=0;

fn address(gx,gz) {return terrain+4*(gx+1025*gz);}
fn terrainInit(){
    if !terrain {
        terrain=alloc(1025*1025*4);
        soilPeaks=alloc(129*129*8);
        touched=alloc(1024);
        tiles=alloc(3072);
    }
    gr_zero(terrain,1025*1025*4);gr_zero(touched,1024);gr_zero(soilPeaks,129*129*8);
    dirtyLo=0;dirtyHi=1024;tileChange=1;detailed=0;detonations=0;wreckDents=0;
    pitEnd=pitNodes;
    resetGroundMotion();
}
fn terrainStart(){return dirtyLo;}
fn terrainRows(){return game_max(0,dirtyHi-dirtyLo+1);}
fn terrainData(){return terrain+dirtyLo*4100;}
fn terrainUploaded(){dirtyLo=1025;dirtyHi=-1;}
fn terrainCount(){return detailed;}
fn terrainTiles(){
    if tileChange {
        let i=0;let start=0;let end=1023;
        while i<1024 {
            let at=end;let unit=32;
            if load8(touched+i) {at=start;start=start+1;unit=1;}
            else {end=end-1;}
            store8(tiles+at*3,i%32);store8(tiles+at*3+1,i/32);store8(tiles+at*3+2,unit);
            i=i+1;
        }
        detailed=start;tileChange=0;
    }
    return tiles;
}
// Floor(mm/200) for in-bounds coordinates. The reciprocal is ceil(2^32/200).
// Its rounding error over the 204,800 mm map is below 1/200 of a cell.
// Reuse the index for the remainder in both the soil and wave grids.
fn soilIndex(mm){return (mm*21474837)>>32;}
// Match terrain.vert's diagonal exactly, including cells with a tilted rim.
fn soilAt(x,z) {
    let a=x+102400;let b=z+92400;
    if a<0 || b<0 || a>=204800 || b>=204800 {return 0;}
    let i=soilIndex(a);let j=soilIndex(b);
    let c=address(i,j);
    let s=a-200*i;let t=b-200*j;
    if s+t<=200 {
        return (sa_s16(c)*(200-s-t)+sa_s16(c+4)*s+sa_s16(c+4100)*t)/200;
    }
    return (sa_s16(c+4104)*(s+t-200)+sa_s16(c+4100)*(200-s)+sa_s16(c+4)*(200-t))/200;
}
fn terrainAt(x,z){
    let h=soilAt(x,z);
    if wavePeak {h=h+groundOffset(x,z);}
    return h;
}
fn terrainCeiling(){return 680+wavePeak;}
// Trace a fast projectile across the actual triangles. Terrain is linear until
// the segment crosses an X edge, a Z edge or an X+Z diagonal. Checking those
// boundaries also catches a raised rim between two clear endpoints.
fn firstEdge(origin,delta){
    if !delta {return 1000001;}
    let r=(origin%200+200)%200;
    if delta>0 {return (200-r)*1000000/delta;}
    if !r {r=200;}
    return r*1000000/(-delta);
}
// Clip 'to' to the first contact. Return its fraction of the tick in
// millionths (at least 1), or zero if the whole segment is clear.
fn groundContact(from,to){
    let x=game_x(from);let y=game_y(from);let z=game_z(from);
    if y>terrainCeiling() && game_y(to)>terrainCeiling() {return 0;}
    let dx=game_x(to)-x;let dy=game_y(to)-y;let dz=game_z(to)-z;
    let ex=firstEdge(x,dx);let ez=firstEdge(z,dz);let ed=firstEdge(x+z,dx+dz);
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
fn writeSoil(node,height,soil){
    game_short(node,height);
    // Conservative high-water marks per 8x8 block of permanent nodes.
    // A cut may lower an old peak, never invalidate this upper bound.
    if height>0 {
        let n=(node-terrain)/4;
        let peak=soilPeaks+8*((n%1025)/8+129*(n/8200));
        if height>load64(peak) {store64(peak,height);}
    }
    store8(node+2,game_max(load8(node+2),soil));
    store8(node+3,game_min(255,load8(node+3)+soil/4));
}
fn displace(node,height,soil){
    // Shells and skids compact at 2.4 m. Don't lift a deeper bomb cut
    // back to that limit when a piece of the hull lands inside it.
    writeSoil(node,game_clamp(height,game_min(-2400,sa_s16(node)),680),soil);
}
fn terrainChanged(x0,z0,x1,z1){
    let tz=(z0-1)/32;
    while tz<=(z1+1)/32 {
        let tx=(x0-1)/32;
        while tx<=(x1+1)/32 {
            let mark=touched+tz*32+tx;
            if !load8(mark) {store8(mark,1);tileChange=1;}
            tx=tx+1;
        }
        tz=tz+1;
    }
    dirtyLo=game_min(dirtyLo,z0);dirtyHi=game_max(dirtyHi,z1);
}
fn crater(x,z,radius,depth) {
    let hit=digCrater(x,z,radius,depth,detonations+1);
    detonations=detonations+hit;
    return hit;
}
// Missiles and tracers deform the same grid. Independent serial numbers
// keep the shot accounting and the noise on each tracer lip reproducible.
fn digCrater(x,z,radius,depth,serial) {
    if !terrain || radius<400 || radius>6000 || depth<=0 {return 0;}
    let cx=x+102400;let cz=z+92400;
    let extent=radius*3/2+300;
    let x0=game_max(2,(cx-extent)/200);let x1=game_min(1022,(cx+extent)/200);
    let z0=game_max(2,(cz-extent)/200);let z1=game_min(1022,(cz+extent)/200);
    if x0>=x1 || z0>=z1 {return 0;}
    terrainChanged(x0,z0,x1,z1);
    let j=z0;
    while j<=z1 {
        let i=x0;let dz=j*200-cz;
        while i<=x1 {
            let dx=i*200-cx;
            let seed=(i*3301+j*7349+serial*19)*1103515245;
            let grit=(((seed^(seed>>13))>>7)&127)-64;
            let r=fixed3_root(dx*dx+dz*dz)*1000/radius;
            // Small irregularities affect the lip more than the centre.
            r=r+r*grit/2730;
            if r<1410 {
                let node=address(i,j);
                let old=sa_s16(node);
                let bowl=game_max(0,1000-r*r/1000);
                let cut=depth*bowl/1000*(1110-r/4)/1000;
                let lip=game_max(0,355-game_abs(r-1055));
                let spoil=depth*lip*lip/425000*(512+grit)/512;
                // Repeated strikes deepen a hole with diminishing returns.
                // Displaced soil can fill an older crater where rims overlap.
                if old<0 {cut=cut*game_max(0,2*depth+old)/(2*depth);}
                if old>0 {spoil=spoil*game_max(0,depth-old*2)/depth;}
                let stain=game_clamp((1410-r)*255/445,0,255);
                displace(node,old-cut+spoil,stain);
            }
            i=i+1;
        }
        j=j+1;
    }
    return 1;
}

// A sliding edge ploughs a trough. Its rounded footprint is swept from
// the actual strike along the tangential motion. The disturbed rim is
// highest at the far end, where the edge pushes soil ahead of itself.
fn pressMud(x,z,radius,depth,dx,dz){
    if !terrain || depth<=0 || radius<300 {return 0;}
    let a=x+102400;let b=z+92400;
    let extent=radius*3/2+220;
    let x0=game_max(2,(a+game_min(dx,0)-extent)/200);
    let x1=game_min(1022,(a+game_max(dx,0)+extent)/200);
    let z0=game_max(2,(b+game_min(dz,0)-extent)/200);
    let z1=game_min(1022,(b+game_max(dz,0)+extent)/200);
    if x0>=x1 || z0>=z1 {return 0;}
    let span=game_max(1,dx*dx+dz*dz);
    let j=z0;let changed=0;
    while j<=z1 {
        let i=x0;let v=j*200-b;
        while i<=x1 {
            let u=i*200-a;
            let along=game_clamp((u*dx+v*dz)*1000/span,0,1000);
            let q=u-dx*along/1000;let w=v-dz*along/1000;
            let seed=(i*3301+j*7349+wreckDents*191)*1103515245;
            let grit=(((seed^(seed>>13))>>7)&127)-64;
            let r=fixed3_root(q*q+w*w)*1000/radius;
            r=r+r*grit/2100;
            if r<1440 {
                let node=address(i,j);let old=sa_s16(node);
                let bowl=game_max(0,1000-r*r/1000);
                let lip=game_max(0,372-game_abs(r-1068));
                // Compaction reduces subsequent penetration. At the ends
                // of a skid the gouge tapers and the displaced bank grows.
                let cut=depth*bowl/1000*(1000-along/4)/1000;
                cut=cut*(1024-load8(node+3)*2)/1024;
                let bank=depth*lip*lip/510000*(870+along/3+grit*2)/1000;
                if old>0 {bank=bank*(680-old)/680;}
                let stain=game_clamp((1440-r)*255/450,0,255);
                displace(node,old-cut+bank,stain);
                changed=1;
            }
            i=i+1;
        }
        j=j+1;
    }
    if changed {terrainChanged(x0,z0,x1,z1);}
    return changed;
}

// March only where the sight ray could meet the changing ground. Refine the
// last interval to a millimetre so hit flashes sit on the current surface.
fn groundRay(limit){
    let x=game_x(sight);let y=game_y(sight);let z=game_z(sight);
    let fx=game_freecam_fx(sight);let fy=game_freecam_fy(sight);let fz=game_freecam_fz(sight);
    if fy>=0 && y>terrainCeiling() {return limit;}
    let d=0;
    if fy<0 && y>terrainCeiling() {d=(y-terrainCeiling())*1000000/(-fy);}
    while d<limit {
        let h=y+d*fy/1000000;
        if h>terrainCeiling() && fy>0 {return limit;}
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
