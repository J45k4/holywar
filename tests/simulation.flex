import "../game/simulation.flex";
import "../game/replay.flex";
import "effects.flex";
import "wreck.flex";
import "mud.flex";

fn walkTicks(mask,n) {
    setInput(mask);
    let i=0;while i<n {simulate();i=i+1;}
}
fn pointAt(p) {
    let x=game_x(p)-game_x(sight);let y=game_y(p)-game_y(sight);let z=game_z(p)-game_z(sight);
    let az=fixed3_atan2_mdeg(x,-z);
    let el=fixed3_atan2_mdeg(y,fixed3_root(x*x+z*z));
    game_freecam_set(sight,game_x(sight),game_y(sight),game_z(sight),az,el);
}
// Round up to the first audible sample at 24 kHz. Distances are in mm.
fn soundTravelSamples(source){return (distance(sight,source)*24+342)/343;}
fn checkCannonSound(){
    watchBurst();
    let src=load64(cannonEmitters);let voice=0;
    let firedAt=0;let hitAt=0;let heardHit=0;let heardGun=0;
    let gunDue=0;let impactDue=0;let afterJam=0;
    let impactLeft=0;let impactRight=0;let gunLeft=0;let gunRight=0;
    while tick<240 {
        burstTick();
        if !firedAt && launched {firedAt=tick;gunDue=tick+soundTravelSamples(muzzle(0))/400;}
        if !hitAt && detonations {hitAt=tick;impactDue=tick+soundTravelSamples(splashAt(0))/400;}
        if tick==37 {
            let pending=sa_pending(mixer);
            if !pending || sa_active(mixer) {return 110;}
            togglePause();
            let quiet=soundBlock(1024);
            let j=0;while j<512 {if load64(quiet+j*8) {return 111;}j=j+1;}
            if sa_pending(mixer)!=pending {return 112;}
            togglePause();
        }
        let p=soundBlock(400);
        let id=sa_emitter_voice(src);
        if id {
            if !heardGun {heardGun=tick;voice=id;}
            if id!=voice {return 113;}
            if !integrity(0) {afterJam=1;}
        }
        // This isolated volley has one gun voice plus its wet impacts.
        if !heardHit && sa_active(mixer)>1 {heardHit=tick;}
        let j=0;let l=0;let r=0;
        while j<400 {
            l=l+as_abs(sa_s16(p+j*4));r=r+as_abs(sa_s16(p+j*4+2));j=j+1;
        }
        if !id && heardHit && sa_active(mixer) {impactLeft=impactLeft+l;impactRight=impactRight+r;}
        if id && !heardHit {gunLeft=gunLeft+l;gunRight=gunRight+r;}
    }
    if firedAt!=30 || hitAt-firedAt!=burstFlight || launched!=16 || detonations!=launched {return 114;}
    if heardGun!=gunDue || heardHit!=impactDue || heardGun>=hitAt || !afterJam {return 115;}
    if impactLeft<=impactRight || gunRight<=gunLeft || sa_active(mixer) || sa_pending(mixer) {return 116;}
    resetGame(LIVE);toggleHud();
    if !sa_pending(mixer) {return 117;}
    toggleAudio();walkTicks(0,20);
    if sa_active(mixer) || sa_pending(mixer) {return 118;}
    toggleAudio();walkTicks(0,8);
    if !sa_pending(mixer) {return 119;}
    resetGame(TITLE);
    if sa_pending(mixer) || sa_active(mixer) {return 120;}
    beginPlay();return 0;
}
fn checkFlybys(){
    resetGame(LIVE);watchFlyby();
    let passes=0;let left=0;let right=0;let leftFar=0;let rightFar=0;
    while tick<294 {
        flybyTick();
        if lastLeft==tick || lastRight==tick {passes=passes+1;}
        let p=soundBlock(400);
        // Measure each of the first two passes over its opening 100 ms,
        // including the overlapping cannon and ground sounds.
        if tick<90 && (tick-lastLeft<6 || tick-lastRight<6) {
            let j=0;
            while j<400 {
                let l=as_abs(sa_s16(p+4*j));let r=as_abs(sa_s16(p+4*j+2));
                if lastLeft>lastRight {left=left+l;leftFar=leftFar+r;}
                else {right=right+r;rightFar=rightFar+l;}
                j=j+1;
            }
        }
    }
    if passes!=9 || launched!=51 || detonations!=launched || hp!=100 {return 125;}
    if left*2<leftFar*3 || right*2<rightFar*3 || left+right<15000000 {return 126;}
    if sa_active(mixer) || sa_pending(mixer) {return 127;}
    toggleHud();resetGame(LIVE);clearSalvos();
    let b=roundAt(0,0);
    gr_copy(previousEar,sight,24);
    // A round heading toward us stops short against the earth. Extending
    // this line beyond its end would make it sound like a near miss.
    game_vector(b+72,1000,1290,55000);game_vector(b,1000,0,57000);
    if passEar(b,1000000) || sa_pending(mixer) {return 128;}
    // A very fast shot crosses the entire audible radius between ticks.
    game_vector(b+72,-12000,2290,59000);game_vector(b,12000,2290,59000);
    if !passEar(b,1000000) || game_x(passPoint) || game_y(passPoint)!=2290 {return 129;}
    tick=tick+10;
    if passEar(b,1000000) || sa_pending(mixer)!=1 {return 130;}
    clearSalvos();
    game_vector(b+72,-12000,11000,59000);game_vector(b,12000,11000,59000);
    if passEar(b,1000000) || sa_pending(mixer) {return 131;}
    // Rifle ground hits use a smaller splash and leave the height field alone.
    game_freecam_set(sight,0,1290,59000,0,-41000);fire();
    if shotKind!=4 || sa_pending(mixer)!=1 || detonations {return 132;}
    resetGame(LIVE);return 0;
}
fn checkGround(){
    resetGame(LIVE);
    if terrainAt(0,59000)!=0 || terrainRows()!=1025 {return 50;}
    terrainTiles();terrainUploaded();
    if terrainRows() || terrainCount() {return 51;}
    // The first normal shells were already in the air on deployment.
    let dest=roundAt(2,0)+48;
    let x=game_x(dest);let z=game_z(dest);
    walkTicks(0,7);
    if detonations || terrainAt(x,z) {return 52;}
    walkTicks(0,1);
    if detonations!=5 || terrainAt(x,z)> -360 || terrainRows()<=0 {return 53;}
    terrainTiles();
    if terrainCount()<=0 || terrainCount()>=100 {return 54;}
    terrainUploaded();
    // The opening pass cuts a trench toward us. The old position stays
    // level until the actual tracers have walked close enough to dig it.
    walkTicks(0,144);
    if sweepGun!=2 || hp!=100 || terrainAt(0,59000) || terrainAt(0,51000)> -250 {return 55;}
    walkTicks(0,41);
    let floor=terrainAt(0,59000);
    let rim=terrainAt(1400,59000);
    if floor> -600 || rim<100 || terrainAt(2600,59000)!=0 {return 56;}
    // Freeze the feeds and walk across the trench, perpendicular to the burst.
    let i=0;
    while i<5 {store64(station(i)+120,0);store64(station(i)+128,tick);i=i+1;}
    walkTicks(0,32);
    if !game_grounded(player) || game_abs(game_y(player)-floor)>1 {return 57;}
    game_freecam_set(sight,0,floor+1290,59000,90000,-58000);
    let d=groundRay(170000);
    if d>1800 || d<800 {return 58;}
    let y=game_y(sight)+d*game_freecam_fy(sight)/1000000;
    let sx=d*game_freecam_fx(sight)/1000000;
    if game_abs(y-terrainAt(sx,59000))>3 {return 59;}
    let highest=floor;i=0;
    while i<70 {
        walkTicks(1,1);
        highest=game_max(highest,game_y(player));
        if game_y(player)<terrainAt(game_x(player),game_z(player)) {return 60;}
        i=i+1;
    }
    if highest<90 || !game_grounded(player) || game_y(player)!=0 {return 61;}
    // Overlap changes the existing geometry even after the initial shock fades.
    if terrainAt(0,59000)!=floor {return 62;}
    crater(0,59000,1350,510);
    if terrainAt(0,59000)>=floor || terrainAt(0,59000)< -2400 {return 63;}
    togglePause();let n=detonations;walkTicks(0,200);
    if n!=detonations {return 64;}
    resetGame(LIVE);terrainTiles();
    if detonations || terrainCount() || terrainAt(0,59000) || terrainAt(x,z) {return 65;}
    game_place(player,0,0,-59000);
    if clearShot(2,game_x(player),game_z(player)) {return 66;}
    resetGame(LIVE);
    return 0;
}
fn groundedShot(){
    resetGame(LIVE);clearSalvos();
    let i=0;
    while i<5 {store64(station(i)+120,0);store64(station(i)+128,0);i=i+1;}
    game_vector(muzzle(0),0,3600,0);
    game_vector(aimPoint(0),0,0,0);
    return launch(0,0);
}
fn checkTracers(){
    // The exact in-flight body rendered above this patch must become the
    // contact segment. No timer can excavate it again after retirement.
    let b=groundedShot();
    walkTicks(0,burstFlight-1);
    if detonations || terrainAt(0,0) || game_y(b)<=0 || game_y(b+72)<=game_y(b) {return 70;}
    let lastY=game_y(b);
    walkTicks(0,1);
    if load64(b+104)!= -1 || game_y(b+72)!=lastY || game_y(b) || distance(b,splashAt(0)) {return 71;}
    if terrainAt(0,0)> -390 || detonations!=1 || launched!=1 {return 72;}
    walkTicks(0,100);
    if detonations!=1 || load64(b+104) {return 73;}

    // A previous impact lowers the floor after launch. This round flies
    // through the original aim point and reaches the new floor later.
    b=groundedShot();
    walkTicks(0,7);crater(0,0,1400,450);
    let floor=terrainAt(0,0);
    walkTicks(0,burstFlight-7);
    if detonations!=1 || load64(b+104)!=1 || game_y(b) || game_y(b+48)!=0 {return 74;}
    walkTicks(0,6);
    if detonations!=2 || game_y(splashAt(0))!=floor || terrainAt(0,0)>=floor {return 75;}
    // A rim formed in flight intercepts the tracer before nominal arrival.
    b=groundedShot();
    displace(address(512,462),600,255);
    walkTicks(0,burstFlight-1);
    if detonations!=1 || game_y(splashAt(0))!=600 || load64(splashAt(0)+24)>=burstFlight {return 76;}
    // A 3 m step with both endpoints clear still crosses this 20 cm slope.
    terrainInit();displace(address(512,462),600,255);
    let a=alloc(24);let p=alloc(24);
    game_vector(a,-1500,300,0);game_vector(p,1500,300,0);
    if !groundContact(a,p) || game_abs(game_x(p)+100)>1 || game_abs(game_y(p)-300)>3 {return 77;}
    game_vector(a,1500,300,0);game_vector(p,-1500,300,0);
    if !groundContact(a,p) || game_abs(game_x(p)-100)>1 {return 78;}

    // At a quarter tick this tracer has already stopped. The player's
    // last 112 mm of travel must not turn the near miss into a body hit.
    b=groundedShot();
    game_vector(previousFeet,0,0,0);game_place(player,150,0,0);
    game_vector(b+72,450,1250,-500);game_vector(b,450,1000,0);
    if passPlayer(0,b,250000) || hp!=100 {return 84;}
    if !passPlayer(0,b,1000000) || hp!=88 {return 85;}

    // A tracer can damage the player by contact or splash, exactly once.
    b=groundedShot();game_place(player,0,0,0);walkTicks(0,burstFlight);
    if hp!=88 || !load64(b+120) || detonations!=1 || !hurtFlash || hurtFlash>=540 {return 79;}
    b=groundedShot();game_place(player,1400,0,0);walkTicks(0,burstFlight);
    if hp!=98 || load64(b+120) || hurtFlash!=90 {return 80;}
    // Jamming a gun before the pass sends no rounds. A mid-burst jam
    // leaves the front of the stream airborne, with a shorter trench.
    resetGame(LIVE);walkTicks(0,76);store64(station(2)+120,0);jamGun(2);
    walkTicks(0,91);
    if hp!=100 || terrainAt(0,59000) || load64(station(2)+144)>=78 {return 81;}
    resetGame(LIVE);walkTicks(0,132);
    if hp!=100 || sweepGun!=2 || load64(station(2)+144)!=132 {return 82;}
    store64(station(2)+120,0);jamGun(2);walkTicks(0,61);
    if hp>=100 || terrainAt(0,59000)> -300 || terrainAt(0,64000) ||
       sweepGun>=0 || dodged || load64(station(2)+144)!=132 {return 83;}
    return 0;
}

// Compare the first live burst with and without a dodge. The landing
// coordinates of every tracer must be identical across all three runs.
fn checkPass(history,strafe){
    resetGame(LIVE);
    let count=0;let contacts=0;let first=0;let last=0;let damaged=0;
    let oldHits=0;
    while tick<193 {
        let mask=0;if tick>=114 && tick<160 {mask=strafe;}
        let health=hp;
        walkTicks(mask,1);
        let direct=0;let loss=0;let j=0;
        while j<slots {
            let b=roundAt(2,j);let status=load64(b+104);let born=load64(b+96);
            if status && born>=78 {
                if game_abs(status)!=1 || born>=78+burstTicks {return 133;}
                if born==tick {
                    if sweepGun!=2 || distance(b,muzzle(2)) || distance(b+48,aimPoint(2)) {return 134;}
                    if count && (born-last<2 || born-last>4) {return 135;}
                    last=born;count=count+1;
                }
                if load64(b+120) {
                    direct=direct|(1<<j);
                    if !(oldHits&(1<<j)) {loss=loss+12;}
                }
                if status<0 {
                    if contacts>=40 || distance(b,splashAt(2)) {return 136;}
                    let at=history+contacts*40;
                    if !strafe {
                        gr_copy(at,b,24);store64(at+24,born);store64(at+32,tick);
                    }else if distance(at,b) || load64(at+24)!=born || load64(at+32)!=tick {return 137;}
                    if !contacts {first=tick;}
                    contacts=contacts+1;
                    let d=planarDistance(b,player);
                    if d<splashRadius && !load64(b+120) {loss=loss+6-6*d/splashRadius;}
                }
            }
            j=j+1;
        }
        // Every point of lost health must correspond to a newly intersecting
        // tracer or its actual terrain contact on this exact tick.
        if health-hp!=loss {return 138;}
        if loss {damaged=damaged+1;}
        oldHits=direct;
    }
    if count!=35 || contacts!=count || first!=78+burstFlight || sweepGun>=0 {return 139;}
    if game_z(history)>48000 || game_z(history+(contacts-1)*40)<64000 {return 140;}
    if !strafe && (hp>=60 || hp<=0 || damaged<4 || dodged) {return 141;}
    if strafe && (hp!=100 || dodged!=1 || terrainAt(0,59000)> -500) {return 142;}
    return 0;
}
fn checkBursts(){
    let history=alloc(40*40);
    let result=checkPass(history,0);if result {return result;}
    result=checkPass(history,4);if result {return result;}
    result=checkPass(history,8);if result {return result;}
    // Bring just the middle mount online for its first directed pass. Each
    // launch queues one pulse. They arrive as one continuous spatial voice.
    resetGame(LIVE);clearSalvos();
    let i=0;
    while i<5 {store64(station(i)+120,0);store64(station(i)+128,0);i=i+1;}
    store64(station(2)+128,78-jamDuration);
    let voice=0;let heard=0;let due=0;
    while tick<225 {
        simulate();
        if !due && launched {due=tick+soundTravelSamples(muzzle(2))/400;}
        soundBlock(400);
        if tick<due && (sa_pending(mixer)!=launched || sa_active(mixer)) {return 144;}
        let id=sa_emitter_voice(load64(cannonEmitters+16));
        if id {
            if !voice {voice=id;heard=tick;}
            if id!=voice {return 145;}
        }
    }
    if heard!=due || heard>=114 || launched!=35 || detonations!=35 || hp>=100 {return 146;}
    resetGame(LIVE);
    while tick<456 {dodgeTick();}
    if hp!=100 || dodged!=3 || spireDistance()>plantRadius {return 143;}
    return 0;
}
fn checkMission(){
    resetGame(LIVE);
    if toggleCraterView() || plumeHeight() {return 253;}
    walkTicks(PLANT,95);
    if planting || fuse || state!=LIVE {return 90;}
    resetGame(LIVE);walkTicks(33,393);walkTicks(0,12);
    if !game_grounded(player) || spireDistance()>plantRadius || fuse {return 91;}
    walkTicks(PLANT,30);
    if planting!=30 || fuse || game_freecam_pitch(sight)> -47000 {return 92;}
    walkTicks(PLANT|16,1);
    if planting || fuse || game_grounded(player) {return 93;}
    walkTicks(0,49);
    if game_freecam_pitch(sight)!=19600 {return 106;}
    walkTicks(PLANT,25);walkTicks(0,1);
    if planting || fuse {return 94;}
    walkTicks(PLANT,plantDuration-1);
    if planting!=plantDuration-1 || fuse {return 95;}
    walkTicks(PLANT,1);
    if fuse!=fuseDuration || planting || game_y(charge)!=terrainAt(game_x(charge),game_z(charge)) {return 96;}
    togglePause();walkTicks(0,90);togglePause();
    if fuse!=fuseDuration || collapsed {return 97;}
    walkTicks(0,fuseDuration-1);
    if fuse!=1 || collapsed || state!=LIVE || !cutReady || wreckCount || blastTicks {return 98;}
    walkTicks(0,1);
    if collapsed || state!=LOST || hp || !caught || blastTicks<4 || !waveActive {return 99;}
    if blastHeight()!=game_y(charge) || wreckCount || shake {return 232;}
    while age<blastTicks {
        let last=blastHeight();
        if last>=altitude || collapsed || wreckCount {return 233;}
        simulate();
        if blastHeight()<=last {return 234;}
    }
    if !collapsed || blastHeight()!=altitude {return 235;}
    let split=checkSplit();if split {return split;}
    let up=0;let still=0;let i=0;
    while i<wreckCount {
        let velocity=wreckBody(i)+64;
        if load64(cell(i)+32)<=0 {
            if game_ph_mm(game_y(velocity))<5000 {return 236;}
            up=up+1;
        }else if !ph_vdot(velocity,velocity) {still=still+1;}
        i=i+1;
    }
    if !up || up!=wreckLaunched || still+up!=wreckCount {return 237;}
    walkTicks(0,20);
    if wreckLaunched!=wreckCount || !wreckCollisions || wreckPeak<=hullTop+altitude {return 238;}
    let roof=altitude+hullTop;
    if plumeHeight()>=roof || game_grounded(player) || !toggleCraterView() {return 254;}
    walkTicks(0,35);
    if plumeHeight()<roof+40000 || !game_grounded(player) ||
       game_y(player)!=terrainAt(game_x(player),game_z(player)) || game_y(player)> -4050 {return 255;}
    beginPlay();
    if fuse || planting || collapsed || caught || hp!=100 || detonations || wreckCount || wreckHits ||
       cutReady || blastTicks || wreckLaunched || waveActive || wreckDents || stanceMoving() ||
       inCraterView() || plumeHeight() || soilAt(0,0) {return 100;}

    // Run the full mission through real control inputs, with one invariant
    // per tick: every launch is either still moving or has made one crater.
    let armed=0;let previous=0;
    while tick<1524 {
        demoTick();
        if fuse && !armed {armed=tick;}
        if collapsed && (!armed || tick<armed+fuseDuration) {return 101;}
        if collapsed && age==blastTicks {split=checkSplit();if split {return split;}}
        let live=0;let contacts=0;let i=0;
        while i<5*slots {
            let r=roundAt(i/slots,i%slots);
            let status=load64(r+104);
            if status>0 {live=live+1;}
            if status<0 {contacts=contacts+1;}
            i=i+1;
        }
        if launched!=live+detonations || contacts!=detonations-previous {return 102;}
        previous=detonations;
    }
    if state!=WON || !collapsed || hp<1 || hits!=5 || dodged<1 || !armed {return 103;}
    if planarDistance(player,charge)<dangerRadius || launched!=detonations || launched<1000 {return 104;}
    return checkLandings();
}
fn checkPacing(){
    // Chromium quantizes the animation timestamp to tenths of a ms.
    // Expect one fresh pose per 60 Hz frame and every other 120 Hz frame.
    let hz=60;
    while hz<=120 {
        resetGame(LIVE);
        if advance(1000000) {return 242;}
        let i=1;
        while i<=hz {
            let steps=advance(1000000+(i*10000/hz)*100);
            if steps!=i*60/hz-(i-1)*60/hz {return 243;}
            i=i+1;
        }
        if tick!=60 || advance(2000000) || advance(2050000)!=3 {return 244;}
        togglePause();
        if advance(4000000) || tick!=63 {return 245;}
        togglePause();
        if advance(7000000) || advance(7016600)!=1 || tick!=64 {return 246;}
        hz=hz*2;
    }
    return 0;
}
fn checkSimulation(samples,bytes) {
    if !startEngine() || playMode()!=TITLE || collapsed {return 1;}
    if initSound(samples,bytes-1) || !initSound(samples,bytes) {return 121;}
    if sa_sound_speed(mixer)!=343000 {return 121;}
    beginPlay();
    let audio=checkCannonSound();if audio {return audio;}
    audio=checkFlybys();if audio {return audio;}
    walkTicks(1,60);let speed=59000-game_z(player);
    if speed<4800 || speed>5300 {return 2;}
    resetGame(LIVE);walkTicks(9,60);
    let diag=fixed3_root(dist2(game_x(player),0,59000-game_z(player)));
    if game_abs(diag-speed)>170 {return 3;}
    resetGame(LIVE);look(874,0);walkTicks(1,60);
    if game_x(player)<4800 || game_abs(59000-game_z(player))>50 {return 4;}
    walkTicks(16,12);if game_grounded(player) || game_y(player)<700 {return 5;}
    walkTicks(0,42);if !game_grounded(player) || game_y(player) {return 6;}
    togglePause();let before=tick;look(80,100);walkTicks(11,120);
    if tick!=before || game_freecam_pitch(sight)!=19600 {return 7;}
    togglePause();walkTicks(0,2);if state!=LIVE {return 8;}
    resetGame(LIVE);walkTicks(33,390);
    if spireDistance()>plantRadius || hp>=100 || hp<=0 {return 9;}
    // Quick tap between fixed ticks still triggers exactly one shot.
    setInput(64);setInput(0);walkTicks(0,10);
    if fired!=1 || ammo!=29 {return 10;}
    walkTicks(256,1);walkTicks(0,90);if !refill {return 11;}
    walkTicks(0,1);if ammo!=30 || refill {return 12;}
    let bursts=checkBursts();if bursts {return bursts;}
    resetGame(LIVE);walkTicks(0,300);
    if state!=LOST || hp!=0 {return 15;}
    beginPlay();if hp!=100 || state!=LIVE || ammo!=30 {return 16;}
    // A solid body blocks the target on its far side.
    game_vector(sight,-game_x(gunPos(2))*15,game_y(gunPos(2)),-game_z(gunPos(2))*15);
    pointAt(gunPos(2));trace();if focused==2 {return 17;}
    resetGame(LIVE);
    // Rifle fire can jam every gun but never wins the encounter.
    let k=0;
    while k<5 {
        let shots=fired;
        let t=0;
        while integrity(k) && t<220 {
            pointAt(gunPos(k));
            walkTicks(64|128,1);
            if hitAge==0 && shotKind==3 && jammedAt(k)!=tick {return 31;}
            t=t+1;
        }
        if integrity(k)>0 || fired-shots!=mountHealth {return 20+k;}
        if collapsed || state!=LIVE {return 30+k;}
        k=k+1;
    }
    if state!=LIVE || hits!=25 || fired!=25 || collapsed || fuse {return 40;}
    let block=soundBlock(400);
    let varied=0;
    k=0;while k<400 {if sa_s16(block+4*k)!=sa_s16(block+4*k+2) {varied=1;}k=k+1;}
    if !varied {return 41;}
    toggleAudio();block=soundBlock(400);
    k=0;while k<200 {if load64(block+k*8) {return 42;}k=k+1;}
    walkTicks(0,jammedAt(0)+jamDuration-tick);
    if integrity(0)!=mountHealth || integrity(4)!=0 || collapsed {return 44;}
    resetGame(LIVE);if fired || hits || collapsed || integrity(0)!=mountHealth {return 43;}
    let result=checkGround();if result {return result;}
    result=checkTracers();if result {return result;}
    result=checkShock();if result {return result;}
    result=checkPieces();if result {return result;}
    result=checkPile();if result {return result;}
    result=checkSupportSpans();if result {return result;}
    result=checkMud();if result {return result;}
    result=checkPacing();if result {return result;}
    return checkMission();
}
fn checkAudioFile(name,machine){
    let file=syscall(2,name,0,0,0,0,0);
    if file<0 {return 122;}
    let bytes=syscall(8,file,0,2,0,0,0);
    if bytes<44 || bytes>1048576 {return 123;}
    syscall(8,file,0,0,0,0,0);
    let samples=alloc(bytes);
    if syscall(0,file,samples,bytes,0,0,0)!=bytes {return 124;}
    syscall(3,file,0,0,0,0,0);
    if machine {return checkMachine(samples,bytes);}
    return checkSimulation(samples,bytes);
}
fn main() {
    let file=syscall(2,"assets/spire.mesh",0,0,0,0,0);
    if file<0 || syscall(0,file,spireHeader(),256,0,0,0)!=256 {return 10;}
    syscall(3,file,0,0,0,0,0);
    file=syscall(2,"assets/squad.mesh",0,0,0,0,0);
    if file<0 || syscall(0,file,squadHeader(),256,0,0,0)!=256 {return 147;}
    syscall(3,file,0,0,0,0,0);
    let result=checkAudioFile("assets/ballistics.wav",0);
    if result {return result;}
    return checkAudioFile("assets/spire.wav",1);
}
