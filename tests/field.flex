// The same probe either slips through or recoils based on relative speed.
// Test both directions, including a crown strike and a moving side wall.
fn checkFieldResponse(){
    quietMap();
    let m=missile(0);let v=m+24;
    game_vector(m,fieldRadius+22,5100,0);game_vector(v,-90,2,0);
    store64(m+48,1);
    let i=0;
    while i<4 {tick=tick+1;advanceMissile(m);i=i+1;}
    if shieldHits || game_x(m)>=fieldRadius || game_x(m)<fieldRadius-30 || load64(m+48)!=1 {return 1;}
    resetMissiles();
    game_vector(m,fieldRadius+125,5100,0);game_vector(v,-900,2,0);store64(m+48,1);
    advanceMissile(m);
    if shieldHits!=1 || game_x(v)<670 || game_x(m)<=fieldRadius {return 2;}
    resetMissiles();
    game_vector(m,fieldRadius-125,5100,0);game_vector(v,900,2,0);store64(m+48,1);
    advanceMissile(m);
    if shieldHits!=1 || game_x(v)> -670 || game_x(m)>=fieldRadius {return 3;}
    // 11.7 m/s in world space becomes a hard impact as the wall advances.
    driftX=12;game_vector(m,fieldRadius+100,5000,0);game_vector(v,-195,0,0);
    if !movingCrossing(m,v) {return 4;}
    driftX= -12;
    if movingCrossing(m,v) || game_x(v)!= -24 {return 5;}
    quietMap();
    let gunId=3;
    aimMount(gunId,0,32000);
    let b=launch(gunId,0);
    while !transits && tick<burstFlight {simulate();}
    let p=firingPort(gunId);let target=alloc(24);
    game_vector(target,game_x(p)+spireX,game_y(p)+altitude,game_z(p)+spireZ);
    if transits!=1 || tick!=load64(p+24) || load64(b+104)!=1 ||
       game_abs(fieldGap(game_x(target),game_y(target),game_z(target)))>65000 {return 6;}
    // Shoot directly back through that glowing ring on the same tick.
    // The port clears just the outgoing shell. The rifle fragment rebounds.
    game_freecam_set(sight,game_x(target),game_y(target),game_z(target)+9000,0,0);
    fire();
    let fragment=ricochet(0);
    if shotKind!=BLOCKED || rifleBlocks!=1 || distance(shot,target)>5 ||
       distance(shot,fragment) || game_z(fragment+24)<1300 {return 7;}
    simulate();
    if distance(fragment+48,shot) || game_z(fragment)<=game_z(shot) {return 8;}
    while tick<=burstFlight {simulate();}
    if detonations!=1 || transits!=1 || tick-load64(p+24)<10 {return 9;}
    // An angled rifle bounce loses energy and reaches real terrain.
    quietMap();game_freecam_set(sight,0,1800,fieldRadius+4500,0,-12400);
    fire();i=0;
    while load64(fragment+72)>0 && i<12 {advanceRicochet(fragment);i=i+1;}
    if !rifleBlocks || load64(fragment+72)!= -1 || game_z(fragment)<fieldRadius+2000 ||
       game_y(fragment)!=terrainAt(game_x(fragment),game_z(fragment)) || detonations {return 10;}
    // A rapid traverse can send three shells from one mount through
    // different points in one tick. Only overlapping apertures merge.
    quietMap();i=0;
    while i<4 {
        let y=5000+i*3200;if i==3 {y=11500;}
        game_vector(m,0,y,fieldRadius-900);game_vector(v,0,y,fieldRadius+900);
        if !openFiringPort(4,m,v) {return 21;}
        i=i+1;
    }
    if transits!=4 || nextClosing!=2 || game_y(firingPort(4))!=11500-altitude ||
       game_y(firingPort(5))!=5000-altitude || game_y(firingPort(6))!=8200-altitude ||
       load64(firingPort(5)+24)!=tick || load64(firingPort(6)+24)!=tick {return 22;}
    quietMap();
    if nextClosing || load64(firingPort(6)+24)> -1000 {return 23;}
    return 0;
}

fn checkHelmet(samples,bytes){
    if initHelmet(samples,bytes-1) || !initHelmet(samples,bytes) {return 11;}
    if silent {toggleAudio();}
    let response=checkFieldResponse();if response {return response;}
    quietMap();
    game_place(player,0,0,fieldRadius+10000);store64(player+48,1);
    let inhaled=0;let beats=0;let noisy=0;let held=0;let i=0;
    while i<340 && !innerSide {
        walkTicks(33,1);soundBlock(400);
        if !holdingBreath && micSample>156000 && micSample<168000 {inhaled=1;}
        if holdingBreath {
            held=held+1;
            if !pulseAge {beats=beats+1;}
            if interference>600 {noisy=noisy+1;}
            if held>28 && micSample!=micEnd {return 12;}
        }
        i=i+1;
    }
    if !inhaled || held<60 || !beats || !noisy || fieldLoad<900 || radioStage!=1 {return 13;}
    let time=localTick();let world=tick;let ear=beatSample;
    togglePause();walkTicks(33,30);
    let out=soundBlock(400);
    if beatSample!=ear || localTick()!=time || tick!=world || load64(out) {return 14;}
    togglePause();
    // Player time advances by a second, while the battle outside advances
    // by 15 or 16 frames. The charge ticks in the player's time domain.
    fuse=fuseDuration;let aim=game_freecam_yaw(sight);
    walkTicks(512,60);
    if localTick()!=time+60 || tick-world<15 || tick-world>16 ||
       fuse!=fuseDuration-60 || game_freecam_yaw(sight)==aim || !holdingBreath {return 15;}
    game_freecam_set(sight,game_x(sight),game_y(sight),game_z(sight),0,0);
    i=0;
    while i<180 && holdingBreath {walkTicks(33,1);soundBlock(400);i=i+1;}
    if holdingBreath || fieldLoad || innerSide!=1000 || micSample<180000 || micSample>=204000 {return 16;}
    // A held tone at Nyquist alternates sign every sample. Cancel all
    // centred helmet sounds by subtracting the ears and test both edges.
    clearHelmetAudio();let p=alloc(4);
    fieldLoad=1000;i=0;
    while i<2048 {
        let v=12000*(1-2*(i%2));
        as_stereo_s16(p,v,-v);helmetMix(p);i=i+1;
    }
    if game_abs(sa_s16(p)-sa_s16(p+2))>400 {return 17;}
    fieldLoad=0;i=0;
    while i<2048 {as_stereo_s16(p,12000,-12000);helmetMix(p);i=i+1;}
    if sa_s16(p)-sa_s16(p+2)<23900 {return 18;}
    radioCall(3,90000,156000);breathSound(204000,24000);
    toggleAudio();out=soundBlock(512);
    if load64(out) || radioEnd || micEnd || helmetWet {return 19;}
    toggleAudio();resetRange();
    if fieldLag || battleFraction || holdingBreath || interference || radioStage || transits ||
       load64(ricochet(0)+72) || load64(firingPort(3)+24)> -1000 {return 20;}
    return 0;
}
