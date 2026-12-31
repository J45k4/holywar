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
fn strikeMud(i,mark,energy){
    let s=section(i);let x=game_x(s+128);let z=game_z(s+128);
    if !destruction_impact(battlefield,mark,tick,x,z,energy,destruction_radius(cell(i)),
                           load64(s+256),load64(s+264),wreckDents) {return 0;}
    wreckDents=wreckDents+1;waveActive=destruction_active(battlefield);
    let radius=destruction_impact_radius(mark);
    let vx=load64(s+256);let vz=load64(s+264);
    let slide=destruction_slide(radius,fixed3_root(vx*vx+vz*vz));
    disturbWreck(mark,radius*3/2+slide+220);disturbPieces(mark,radius+slide*2/3);
    return 1;
}
