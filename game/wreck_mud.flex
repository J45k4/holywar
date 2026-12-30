// Sample relative speed at the contact, including the rotating fragment
// and the vertical velocity of the ground, before the solver changes it.
fn prepareMud(c,strike){
    store64(strike,0);
    if !wavePeak && !ph_lt(0x3eb33333,load64(c+176)) {return 0;}
    let v=ph_scratch(wreckWorld);let b=ph_body(wreckWorld,load64(c+8));
    ph_point_velocity(v,b,c+128,v+24);
    let floorSpeed=game_ph_metres(groundVelocity(game_ph_mm(load64(c+16)),game_ph_mm(load64(c+32))));
    store64(v+8,ph_sub(load64(v+8),floorSpeed));
    let approach=ph_neg(ph_vdot(v,c+40));
    let bounce=0;
    if ph_lt(0x3f000000,approach) {bounce=ph_mul(approach,load64(wreckWorld+160));}
    store64(c+176,ph_add(bounce,ph_mul(floorSpeed,load64(c+48))));
    // Static support, rolling and the small rocking of a pile do no work
    // on the permanent surface. A fresh hard bounce can make another dent.
    if !ph_lt(0x4019999a,approach) {return 0;}
    store64(strike,ph_mul(0x3f000000,ph_sub(approach,bounce)));
    ph_mad(v,v,c+40,approach);
    store64(strike+8,game_ph_mm(game_x(v)));
    store64(strike+16,game_ph_mm(game_z(v)));
}
// Removing a support or lifting a rim wakes the whole affected stack.
fn disturbWreck(at,reach){
    let x=game_x(at);let z=game_z(at);let i=0;
    while i<rigidCount {
        let id=rigidId(i);let s=section(id);
        if !attachedHull(id) && load64(s+80)<=x+reach && load64(s+104)>=x-reach &&
           load64(s+96)<=z+reach && load64(s+120)>=z-reach {
            let island=load64(s+160);
            store64(island+168,0);
            // Craters from projectiles also arrive between solver ticks.
            // Carry that wake-up through the next island rebuild.
            store64(island+56,0);rigidRest=0;
        }
        i=i+1;
    }
}
// A broad plate can bridge a hole. Check the coarse nodes spanning its
// whole footprint, including those just beyond the supported corners.
fn movingSupport(s){
    let left=game_max(0,(load64(s+80)+102400)/1600);
    let right=game_min(128,(load64(s+104)+103999)/1600);
    let row=game_max(0,(load64(s+96)+92400)/1600);
    let last=game_min(128,(load64(s+120)+93999)/1600);
    while row<=last {
        let p=wavePixels+4*(129*row+left);
        let end=wavePixels+4*(129*row+right);
        while p<=end {
            if game_abs(sa_s16(p+2))>45 || game_abs(sa_s16(p))>20 {return 1;}
            p=p+4;
        }
        row=row+1;
    }
    return 0;
}
fn wakeOnWave(){
    let i=0;
    while i<rigidCount {
        let id=rigidId(i);let s=section(id);
        if !attachedHull(id) && load64(s+56) && load64(s+88)<=terrainCeiling()+1 && movingSupport(s) {
            store64(load64(s+160)+168,0);
        }
        i=i+1;
    }
}
fn strikeMud(i,mark,energy){
    let s=section(i);let x=game_x(s+128);let z=game_z(s+128);
    let surface=terrainAt(x,z);
    // Radius grows roughly with the fourth root of work. Broad plates
    // spread their energy farther, while a corner cuts more deeply.
    let scale=fixed3_root(fixed3_root(energy*1000000000));
    let width=game_min(load64(cell(i)+104)/10,scale/6);
    let radius=game_clamp(scale*42/100+width,420,3400);
    let vx=load64(s+256);let vz=load64(s+264);
    let speed=game_max(1,fixed3_root(vx*vx+vz*vz));
    let slide=game_min(radius*6/5,speed*85/1000);
    let dx=vx*slide/speed;let dz=vz*slide/speed;
    let area=radius*radius+radius*slide/2;
    let depth=game_clamp(energy*12000/area,32,1340);
    if !pressMud(x,z,radius,depth,dx,dz) {return 0;}
    wreckDents=wreckDents+1;
    // Preserve the launch height, even after overlapping landings alter
    // the site. Sheets and clods fall back onto the new moving surface.
    game_vector(mark,x,surface,z);
    store64(mark+24,tick);store64(mark+32,game_clamp(scale*33/100,260,1800));
    store64(mark+40,radius);store64(mark+48,depth);
    store64(mark+56,dx);store64(mark+64,dz);store64(mark+72,energy);
    disturbWreck(mark,radius*3/2+slide+220);disturbPieces(mark,radius+slide*2/3);
    kickGround(x,z,2150+radius,game_min(4900,fixed3_root(energy*24)));
    return 1;
}
