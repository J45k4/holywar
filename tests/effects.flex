// Real contacts, aim and solver state. All distances in millimetres.
fn checkShock(){
    let side= -1;
    while side<=1 {
        let b=groundedShot();
        game_place(player,side*3000,0,0);
        while tick<burstFlight-1 {simulate();}
        if pressure || lift || tilt || detonations {return 148;}
        while tick<burstFlight {simulate();}
        if pressure<500 || pressure>600 || distance(shockPoint,b) || shockTick!=tick || hp!=100 {return 149;}
        let yaw=game_freecam_yaw(sight);let pitch=game_freecam_pitch(sight);
        walkTicks(0,1);
        if tilt*side>=0 || lift<200 || pressure>=570 {return 150;}
        let before=pressure;let kick=tilt;
        togglePause();walkTicks(0,40);
        if tilt!=kick || pressure!=before {return 151;}
        togglePause();walkTicks(0,90);
        if pressure || tilt || lift || liftRate || tiltRate || hp!=100 ||
           game_freecam_yaw(sight)!=yaw || game_freecam_pitch(sight)!=pitch {return 152;}
        side=side+2;
    }
    groundedShot();game_place(player,9000,0,0);
    while tick<burstFlight+2 {simulate();}
    if !detonations || pressure || tilt || lift || shockTick>=0 {return 153;}
    // An alternating signal loses its highs briefly. Both channels keep
    // their polarity and recover to full bandwidth after the transient.
    let p=alloc(4);let i=0;
    pressureMix(p,12000,-12000);
    if sa_s16(p)!=12000 || sa_s16(p+2)!= -12000 {return 154;}
    pressure=1000;
    while i<1400 {pressureMix(p,-12000,12000);pressureMix(p,12000,-12000);i=i+1;}
    if sa_s16(p)<2000 || sa_s16(p)>4000 || sa_s16(p)!= -sa_s16(p+2) {return 155;}
    pressure=0;i=0;
    while i<1400 {pressureMix(p,-12000,12000);pressureMix(p,12000,-12000);i=i+1;}
    if sa_s16(p)!=12000 || sa_s16(p+2)!= -12000 {return 156;}
    return 0;
}
fn pieceWorld(){return debrisWorld;}
// Total in thousandths of N s, sampled before and after the same rifle
// shot. Each component of the rigid body velocity is rounded to mm/s.
fn suitMomentum(out,a){
    let k=0;
    while k<24 {
        let sum=0;let j=0;
        while j<kitParts {
            let p=pieceAt(a,j)+k;
            let speed=(load64(p)-load64(p+56))*60;
            if down(a) {speed=game_ph_mm(load64(pieceBody(a,j)+64+k));}
            sum=sum+speed*load64(kit(j)+48);j=j+1;
        }
        store64(out+k,sum/1000);k=k+8;
    }
}
fn checkImpulse(a){
    let expected=alloc(24);let actual=alloc(24);
    suitMomentum(expected,a);
    game_vector(expected,game_x(expected)+game_freecam_fx(sight)*2400/1000000,
                         game_y(expected)+game_freecam_fy(sight)*2400/1000000,
                         game_z(expected)+game_freecam_fz(sight)*2400/1000000);
    fire();
    suitMomentum(actual,a);
    return shotKind==5 && distance(expected,actual)<50;
}
fn checkPieces(){
    resetGame(LIVE);walkTicks(0,125);
    let a=trooper(0);
    // The two earlier crossings catch other runners. The opening
    // strafe must still hit the leader on its own contact tick.
    if unitHits!=2 || passengerHits || down(a) || !down(trooper(4)) || !down(trooper(10)) {return 157;}
    walkTicks(0,1);
    if unitHits!=3 || unitHit!=0 || !down(a) || rifleBreaks || down(trooper(1)) {return 158;}
    let w=debrisWorld;
    if load64(w+8)!=3*kitParts+1 || load64(w+16)!=3*kitParts {return 159;}
    // The release point must lie on a real passing tracer. It continues
    // through the suit to the mud, with no synthetic impact underneath.
    let j=0;let hit=0;let point=a+56;
    while j<slots {
        let b=roundAt(2,j);
        if load64(b+104) && distance(b+72,point)+distance(point,b)<=distance(b+72,b)+2 {hit=b;}
        j=j+1;
    }
    if !hit || distance(point,pieceAt(a,partHit))>310 {return 160;}
    let helmet=pieceAt(a,1);let before=alloc(56);gr_copy(before,helmet,56);
    let headBody=pieceBody(a,1);let vy=game_ph_mm(load64(headBody+72));
    let when=load64(hit+96);
    walkTicks(0,8);
    if load64(hit+96)==when && load64(hit+104)>0 {return 161;}
    // The steeper trajectory sends the helmet over a low arc. It has
    // turned past its apex eight ticks later, with gravity acting throughout.
    let falling=game_ph_mm(load64(headBody+72));
    if vy<=0 || falling>=0 || game_abs(vy-falling-1308)>100 ||
       game_y(helmet)<=game_y(before) || distance(helmet+24,before+24)<70000 {return 162;}
    togglePause();gr_copy(before,helmet,56);walkTicks(0,12);
    if distance(helmet,before) || distance(helmet+24,before+24) {return 163;}
    // Measure separation before the pieces tumble back into the trench.
    togglePause();walkTicks(0,4);
    if unitHits!=3 || passengerHits || debrisFaults || distance(pieceAt(a,0),pieceAt(a,12))<1200 {return 164;}

    // Reset restores the running pose, reuses the arena and clears debris.
    // Isolate a rifle hit between two simulation ticks on pristine ground.
    groundedShot();clearSalvos();walkTicks(0,10);
    if unitHits || down(a) || distance(helmet,pieceAt(a,0))>500 {return 165;}
    // The total momentum change must be the rifle impulse. All thirteen
    // separating connections have equal and opposite reactions.
    pointAt(pieceAt(a,0));
    if !checkImpulse(a) || rifleBreaks!=1 || unitHits!=1 || unitHit || debrisWorld!=w ||
       distance(shot,a+56) || rifleBlocks || detonations {return 166;}
    walkTicks(0,220);
    if load64(a+48)!=restTicks || debrisFaults || detonations || load64(a+104)<=10 ||
       load64(a+104)>=tick-restTicks || game_y(a+80) {return 167;}
    j=0;
    while j<kitParts {
        let p=pieceAt(a,j);let r=kit(j)+24;
        let size=fixed3_root(dist2(game_x(p+24),game_y(p+24),game_z(p+24))+load64(p+48)*load64(p+48));
        if game_abs(size-1000000)>20 {return 168;}
        // Lowest support vertex is on the plane, within solver tolerance.
        let k=0;let low=2000;
        while k<8 {
            let x=game_x(r);let y=game_y(r);let z=game_z(r);
            if k&1 {x= -x;}if k&2 {y= -y;}if k&4 {z= -z;}
            turnVector(before,p+24,x,y,z,1);
            low=game_min(low,game_y(p)+game_y(before));k=k+1;
        }
        if low< -5 || low>5 {return 169;}
        j=j+1;
    }
    // A round strikes the mud beside a settled boot. Terrain contact wakes
    // the group and the boot is lifted, then pulled into the new cavity.
    let boot=pieceAt(a,4);gr_copy(before,boot,56);
    let x=game_x(boot)+500;let z=game_z(boot);
    game_vector(muzzle(0),x,3600,z);game_vector(aimPoint(0),x,0,z);
    launch(0,tick);walkTicks(0,burstFlight-1);
    if distance(boot,before) || load64(a+48)!=restTicks {return 170;}
    walkTicks(0,5);
    if !detonations || load64(a+48)==restTicks || distance(boot,before)<20 || debrisFaults {return 171;}
    // One of the separated parts can intercept this shot in front of the
    // torso. Measure the same net impulse before the next friction solve.
    pointAt(pieceAt(a,0));
    if !checkImpulse(a) || unitHits!=1 || rifleBreaks!=1 {return 172;}
    resetGame(LIVE);
    return 0;
}
// Drop a plate from one suit onto another, leaving a third well clear.
// The two plates must stack, transmit a normal impulse and go back to
// sleep. A broad-phase overlap alone must not wake the distant suit.
fn checkPile(){
    groundedShot();clearSalvos();
    let top=trooper(0);let base=trooper(5);let remote=trooper(11);
    let i=0;
    while i<3 {
        let a=top;if i==1 {a=base;}else if i==2 {a=remote;}
        walkTicks(0,6);pointAt(pieceAt(a,0));fire();
        if !down(a) {return 188;}
        i=i+1;
    }
    // The launcher on the third suit can roll for longer than a rifle.
    while tick<320 && (load64(top+48)<restTicks || load64(base+48)<restTicks ||
                      load64(remote+48)<restTicks) {walkTicks(0,1);}
    if load64(top+48)!=restTicks || load64(base+48)!=restTicks || load64(remote+48)!=restTicks {return 189;}
    let w=debrisWorld;let p=pieceAt(base,0);
    // Match the resting plate's orientation as well as its centre.
    // The animation at release can leave the other plate on an edge.
    let rotation=pieceBody(base,0)+32;
    ph_body_set_quat_raw(w,load64(top+40),game_x(rotation),game_y(rotation),game_z(rotation),load64(rotation+24));
    metreVector(pieceBody(top,0)+8,game_x(p)+5,1300,game_z(p));
    store64(top+48,0);
    let first=0;let contact=0;
    i=0;
    while i<320 && load64(top+48)<restTicks {
        stepPieces();i=i+1;
        if load64(remote+48)!=restTicks || debrisFaults {return 190;}
        if !first && load64(base+48)<restTicks {first=i;}
        let j=0;
        while j<load64(w+24) {
            let c=ph_contact(w,j);let a=load64(c);let b=load64(c+8);
            if a && bodyGroup(a)!=bodyGroup(b) && ph_lt(0x3f000000,load64(c+72)) {contact=1;}
            j=j+1;
        }
    }
    if first<20 || first>30 || !contact || load64(base+48)!=restTicks || load64(top+48)!=restTicks {return 191;}
    let q=pieceAt(top,0);
    if game_y(q)-game_y(p)<290 || planarDistance(p,q)>120 {return 192;}
    resetGame(LIVE);
    return 0;
}
fn checkMachine(samples,bytes){
    resetGame(TITLE);
    if silent {toggleAudio();}
    if initMachine(samples,bytes-1) || !initMachine(samples,bytes) || powered {return 173;}
    resetRange();startMachine(1);
    if !powered || sa_pending(mixer)!=2 || sa_emitter_voice(motor) {return 174;}
    // Both effects must arrive at the core's three-dimensional distance.
    let travel=soundTravelSamples(core);
    while travel>0 {
        let count=game_min(4096,travel);
        soundBlock(count);travel=travel-count;
    }
    if sa_active(mixer) {return 175;}
    soundBlock(1);
    let id=sa_emitter_voice(motor);
    let roar=sa_emitter_voice(bellow);
    if !id || !roar || sa_active(mixer)!=2 || sa_pending(mixer) {return 176;}
    spireX=941;spireZ=389;altitude=10400;pressure=900;runMachine();
    if load64(sa_voice(mixer,roar)+SA_GAIN)>180 {return 186;}
    pressure=0;runMachine();
    if load64(sa_voice(mixer,roar)+SA_GAIN)!=1150 {return 187;}
    if game_y(sa_voice(mixer,id))!=12700 || game_x(sa_voice(mixer,id))!=spireX || game_z(sa_voice(mixer,id))!=spireZ {return 177;}
    turnMachine(2);if sa_pending(mixer)!=1 {return 178;}
    let n=0;while n<285 {soundBlock(400);n=n+1;}
    if sa_emitter_voice(motor)!=id || sa_active(mixer)!=1 {return 179;}
    game_place(player,0,0,0);game_freecam_set(sight,0,1290,0,0,0);listen();
    runMachine();runMachine();
    if !crossed || sa_pending(mixer)!=1 {return 180;}
    toggleAudio();
    if sa_pending(mixer) || sa_active(mixer) || powered {return 181;}
    toggleAudio();soundBlock(4096);soundBlock(4096);
    if !sa_emitter_voice(motor) {return 182;}
    detonateCharge();
    if powered || !sa_emitter_voice(motor) || !blastTicks || collapsed {return 183;}
    n=0;while n<40 {soundBlock(400);n=n+1;}
    if sa_emitter_voice(motor) || !sa_active(mixer) {return 184;}
    resetGame(TITLE);
    if sa_active(mixer) || sa_pending(mixer) || powered {return 185;}
    return 0;
}
