// Two infantry projectors overlap on the low, near face of the curtain.
// The bind points come from the same closed solids as the rendered prop.
global firstBreaker=6;
global breakerProfile=0;
global breakerKit=0;
global breakers=0;

fn breakerHeader(){
    if !breakerProfile {breakerProfile=alloc(256);}
    return breakerProfile;
}
fn breaker(i){return breakers+(i-firstBreaker)*88;}
fn initBreakers(){
    if !breakerProfile || sa_u32(breakerProfile+16)!=0x314b5242 {return 0;}
    breakerKit=gr_zero(alloc(128),128);
    // Half box, mass, support palm, rear palm and emitting face.
    let j=0;
    while j<13 {
        let v=sa_s16(breakerProfile+20+2*j);
        if j<4 && v<=0 {return 0;}
        store64(breakerKit+24+j*8,v);
        j=j+1;
    }
    breakers=alloc((firstGunner-firstBreaker)*88);
    return 1;
}
fn resetBreakers(){
    gr_zero(breakers,(firstGunner-firstBreaker)*88);
    let i=firstBreaker;
    while i<firstGunner {
        store64(breaker(i)+64,-10000);store64(breaker(i)+72,-10000);
        i=i+1;
    }
}
// The second carrier finishes winding up as the first makes contact.
fn breakerPhase(i){return (tick+1920+16-(i-firstBreaker)*26)%192;}
fn onBreaker(out,origin,q,point){
    offsetPose(out,origin,q,game_x(point),game_y(point),game_z(point));
    return out;
}
fn poseBreaker(i,a){
    let x= -5140;let z=48000;let side= -1;
    if i!=firstBreaker {x=6410;z=47350;side=1;}
    game_vector(a,x,terrainAt(x,z),z);store64(a+24,0);
    let phase=breakerPhase(i);
    let lower=easeFlight(phase-48,39)-easeFlight(phase-112,52);
    let kick=easeFlight(phase,5)-easeFlight(phase-5,24);
    let sweep=easeFlight(phase,45)-easeFlight(phase-74,65);
    if fuse || blastTicks {
        lower=game_max(lower,easeFlight(fuseDuration-fuse,34));
        kick=0;
    }
    let heading=poseScratch;let spine=heading+32;let swing=spine+32;let temp=swing+32;
    let hip=temp+32;let shoulder=hip+24;let neck=shoulder+24;
    // Keep both boots planted. The left foot and shoulder lead, leaving
    // room to reach the side handle and absorb the initial recoil.
    let stance=fixed3_atan2_mdeg(x,z)-13400;
    let lean= -9240+kick*3+lower*3;
    let height=910+fixed3_sin(tick*571+i*71000)/132000-kick/49-lower/45;
    axisQ(heading,1,stance);
    offsetPose(hip,a,heading,0,height,0);
    braceLeg(a,-1,hip,heading,height,207);
    braceLeg(a,1,hip,heading,height,207);
    composeQ(spine,heading,axisQ(temp,0,lean));
    attachPiece(a,0,hip,spine,0,980,0);
    attachPiece(a,13,hip,spine,0,980,0);
    offsetPose(shoulder,hip,spine,0,410,0);
    let dx=game_x(shoulder)-spireX-side*(3200-sweep*2);
    let dz=game_z(shoulder)-spireZ-fieldRadius;
    // The right-hand beam descends from higher up the wall to meet
    // the left-hand one just above the advance route.
    let dy=altitude-6170+(1000-sweep)*(5+side*2)-game_y(shoulder);
    let yaw=fixed3_atan2_mdeg(dx,dz);
    let pitch=fixed3_atan2_mdeg(dy,fixed3_root(dx*dx+dz*dz));
    offsetPose(neck,hip,spine,-22,548,-19);
    composeQ(swing,axisQ(heading,1,yaw-4200),axisQ(temp,0,pitch/2-lower*7));
    attachPiece(a,1,neck,swing,0,1529,-14);

    // Remove the lean before tracking the moving curtain in world space.
    // Spin around the shoulder pad and solve both palms on the rigid prop.
    let centre=ikScratch;let rot=centre+24;let palm=centre+88;
    axisQ(rot,0,-lean);
    composeQ(rot,rot,axisQ(temp,1,yaw-stance+lower*11));
    composeQ(rot,rot,axisQ(temp,0,pitch+kick-lower*26));
    composeQ(rot,rot,axisQ(temp,2,lower*7));
    turnVector(centre,rot,0,0,-460,1);
    game_vector(centre,190+game_x(centre),-58+game_y(centre)-lower/13,
                -142+game_z(centre)+kick/39);
    mountWeapon(a,shoulder,spine,centre,rot);
    fitSleeve(a,shoulder,spine,-1,onBreaker(palm,centre,rot,breakerKit+56),370);
    fitSleeve(a,shoulder,spine,1,onBreaker(palm,centre,rot,breakerKit+80),500);
}

// Do not sustain a link through a transport or one of its fallen panels.
// Test against the current pose, preserving the previous contact on a miss.
fn breakerTarget(origin,q,hit){
    let v=turnVector(poseScratch,q,0,0,-80000,1);
    let t=fieldCrossing(origin,v);
    if !t {return 0;}
    let target=poseScratch+128;
    game_vector(target,game_x(origin)+game_x(v)*t/1000000,game_y(origin)+game_y(v)*t/1000000,
                 game_z(origin)+game_z(v)*t/1000000);
    if airActive {
        if transportEntry(origin,target)<=1000000 {return 0;}
        let ship=0;
        while ship<shipCount {
            if shipLost(ship) {
                let id=hullRegistered(ship);let j=0;
                while j<airParts {
                    if partEntry(section(id+j),airBox(j),origin,target,0)>=0 {return 0;}
                    j=j+1;
                }
            }
            ship=ship+1;
        }
    }
    gr_copy(hit,target,24);
    return 1;
}

// Tip XYZ, contact XYZ, charge, beam power, last and first contact ticks,
// stored pressure. A fallen carrier loses the beam on the hit tick. The
// loaded cells continue to move with the tower until the stress dissipates.
fn pressField(i){
    let a=trooper(i);let b=breaker(i);let hit=b+24;
    let phase=breakerPhase(i);let power=0;let glow=0;
    let strain=load64(b+80);
    if state==LIVE && !fuse && !blastTicks && !down(a) {
        let p=pieceAt(a,12);
        onBreaker(b,p,p+24,breakerKit+104);
        if phase>=156 {
            glow=easeFlight(phase-156,36)*7/10;
            if phase==156 {worldSound(42,b,152,1000);}
        }
        if phase<48 && breakerTarget(b,p+24,hit) {
            if load64(b+64)!=tick-1 {
                store64(b+72,tick);
                // Sustained fire sits behind the warning from an incoming burst.
                worldSound(43,b,130,1000);
                worldSound(24,hit,139,634);
            }
            store64(b+64,tick);
            power=(878+fixed3_sin(phase*63410)/8600)*(1000-easeFlight(phase-40,9))/1000;
            glow=power;
        }
    }
    if power {
        strain=game_min(1000,strain+power/19);
    }else{
        if strain {
            game_vector(hit,game_x(hit)+driftX,game_y(hit)+driftY,game_z(hit)+driftZ);
            strain=game_max(0,strain-15);
        }
        if blastTicks {strain=0;}
    }
    store64(b+48,glow);store64(b+56,power);store64(b+80,strain);
}
// Only overlapping loads ease the drag, by at most 4 mm per step. The
// fast-impact threshold and the closed surface remain intact throughout.
fn pressureAtSuit(b){
    let strain=load64(b+80);
    if !strain {return 0;}
    return strain*easeFlight(6300-distance(sight,b+24),2800)/1000;
}
fn breakerRelief(){
    return game_min(pressureAtSuit(breaker(firstBreaker)),pressureAtSuit(breaker(firstBreaker+1)))/250;
}
