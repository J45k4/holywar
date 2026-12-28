// The only win condition is a planted charge. Distances are horizontal in mm.
global PLANT=8192;
global plantRadius=3000;
global plantDuration=90;
global fuseDuration=300;
global dangerRadius=14000;
global planting=0;
global charge=0;
global fuse=0;
// Time across the hover gap, then vertical travel through the hull per
// simulation tick. A zero transit time means the bomb has not fired.
global blastTicks=0;
global craterView=0;
global ruptureStep=3600;
global collapsed=0;
global caught=0;
global jamDuration=300;
global mountHealth=5;
global shake=0;
global lastJam=-1000;
global restoreAim=0;
global previousPitch=0;

fn planarDistance(a,b){
    let x=game_x(a)-game_x(b);let z=game_z(a)-game_z(b);
    return fixed3_root(x*x+z*z);
}
fn spireDistance(){
    let x=game_x(player);let z=game_z(player);
    return fixed3_root(x*x+z*z);
}
fn resetMission(){
    planting=0;fuse=0;blastTicks=0;collapsed=0;caught=0;shake=0;lastJam=-1000;restoreAim=0;
    craterView=0;
    if !charge {charge=alloc(24);}
    game_vector(charge,0,0,0);
}
fn toggleCraterView(){
    if blastTicks {craterView=!craterView;}
    return craterView;
}
fn inCraterView(){return craterView;}
fn wound(i,amount){
    if state!=LIVE {return 0;}
    if i==sweepGun {sweepHit=1;}
    hp=game_max(0,hp-amount);
    // A graze gives a small pulse. Successive hits build up the vignette.
    hurtFlash=game_min(1000,hurtFlash+amount*45);
    shake=game_max(560+amount*24,shake);
    if !hp {state=LOST;age=0;planting=0;game_input_clear(input);}
    return 1;
}
fn jamGun(i){
    store64(station(i)+128,tick);
    lastJam=tick;
    // Stop feeding the gun. All launched tracers still finish their flight.
    store64(station(i)+152,0);
    worldSound(6,gunPos(i),1100,950);
}
fn blastHeight(){
    if !blastTicks {return 0;}
    if age<blastTicks {return game_y(charge)+(altitude-game_y(charge))*age/blastTicks;}
    // Unconfined above the roof, the front spreads out and slows.
    let excess=(age-blastTicks)*ruptureStep-hullTop;
    if excess<=0 {return altitude+hullTop+excess;}
    return altitude+hullTop+72000*excess/(72000+excess);
}
fn plumeHeight(){
    if !blastTicks {return 0;}
    // The luminous gas follows the faster pressure front through the hull.
    return game_min(blastHeight()+500,game_y(charge)+1000+age*2200);
}
fn detonateCharge(){
    age=0;
    // Measure the path to the underside from the case's final position,
    // including the depth of any trench it was planted in.
    let gap=fixed3_root(dist2(game_x(charge),altitude-game_y(charge),game_z(charge)));
    blastTicks=game_max(1,(gap+2199)/2200);
    beginExcavation(game_x(charge),game_z(charge));
    disturbPieces(charge,pitRadius);
    kickGround(game_x(charge),game_z(charge),5100,5300);
    sweepGun=-1;game_input_clear(input);
    let i=0;
    while i<5 {
        store64(station(i)+120,0);store64(station(i)+128,tick);store64(station(i)+152,0);
        i=i+1;
    }
    stopMachine();worldSound(6,charge,1650,645);
    if state==LIVE {
        if planarDistance(player,charge)<dangerRadius {
            hp=0;hurtFlash=1000;caught=1;state=LOST;
        }else {state=WON;}
    }
}
fn plantView(held){
    if state!=LIVE {return 0;}
    let pitch=game_freecam_pitch(sight);
    if planting==1 {previousPitch=pitch;restoreAim=1;}
    if planting {
        game_freecam_look(sight,0,game_clamp(-49000-pitch,-2360,2360));
    }else if restoreAim {
        // Give the player control immediately on aim, fire or a new look.
        if (held&(64|128|2048|4096)) || pitch==previousPitch {restoreAim=0;return 0;}
        game_freecam_look(sight,0,game_clamp(previousPitch-pitch,-2360,2360));
    }
}
fn updateCharge(held){
    if blastTicks {
        if age<pitTicks {advanceExcavation(age);}
        return 0;
    }
    if fuse>0 {
        if !cutReady {prepareHull();}
        store64(charge+8,terrainAt(game_x(charge),game_z(charge)));
        fuse=fuse-1;
        if !fuse {detonateCharge();}
        else if fuse%60==0 || (fuse<=90 && fuse%15==0) {worldSound(7,charge,282,1720);}
        return 0;
    }
    if state!=LIVE || !(held&PLANT) || spireDistance()>plantRadius ||
       !game_grounded(player) || (held&64) {
        planting=0;return 0;
    }
    planting=planting+1;
    if planting==1 {localSound(3,530,880);}
    // Set the charge on the actual terrain just ahead of the player's boots,
    // constrained to the footprint even when looking out from the edge.
    let yaw=game_freecam_yaw(sight);
    let x=game_x(player)+fixed3_sin(yaw)*850/1000000;
    let z=game_z(player)-fixed3_cos(yaw)*850/1000000;
    let r=fixed3_root(x*x+z*z);
    if r>plantRadius {x=x*plantRadius/r;z=z*plantRadius/r;}
    game_vector(charge,x,terrainAt(x,z),z);
    if planting<plantDuration {return 0;}
    planting=0;fuse=fuseDuration;
    localSound(7,510,1440);
    return 1;
}
