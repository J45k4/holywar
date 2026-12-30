global trackingPoint=0;
global bladeLead=60;
global bladeTake=1920;
global dodgeTake=648;
global demoPlant=815;
global crossingPlant=882;
global crossingLead=410;
global wreckTake=660;
global mudTake=228;
fn demoIgnition(){return demoPlant+plantDuration+fuseDuration;}
// Replays use the same keyboard and mouse controls as play.
fn steer(yaw,pitch,speed){
    let delta=(yaw-game_freecam_yaw(sight)+540000)%360000-180000;
    let rate=103-ADS*63/1000;
    look(game_clamp(delta/rate,-speed,speed),
         game_clamp((game_freecam_pitch(sight)-pitch)/rate,-speed,speed));
}
// In the recording the observer turns toward the first two impacts,
// checks the doors and then steps clear of the first incoming burst.
fn dropTick(){
    if !aboard {return assaultTick();}
    if flight<hatchRelease {
        let left=easeFlight(flight-81,59)-easeFlight(flight-180,76);
        let right=easeFlight(flight-186,83)-easeFlight(flight-285,68);
        let up=easeFlight(flight-350,47)-easeFlight(flight-430,71);
        steer(-left*32+right*29,-7200+up*11-left*2+right*3,16);
    }
    return simulate();
}
// Track the starboard transport down, check the shield, then follow the
// next burst to port. The same sidesteps keep the camera clear of the guns.
fn assaultTick(){
    let mask=0;
    if sweepGun>=0 && tick-sweepStart>=34 && tick-sweepStart<74 {
        mask=8;if dodged%2 {mask=4;}
    }
    let crash=easeFlight(tick-3,56)-easeFlight(tick-78,48);
    let low=easeFlight(tick-43,58)-easeFlight(tick-143,54);
    let high=easeFlight(tick-154,48)-easeFlight(tick-213,55);
    let right=easeFlight(tick-230,45)-easeFlight(tick-270,42);
    let port=easeFlight(tick-274,55)-easeFlight(tick-520,71);
    let wing=easeFlight(tick-297,40)-easeFlight(tick-396,48);
    let last=easeFlight(tick-585,55)-easeFlight(tick-660,47);
    let yaw=crash*12-low*4-high*9+right*21-port*34-wing*9+last*27+easeFlight(tick-726,48)*17;
    let pitch=18200-crash*4-low*17+high*23-right*16-port*12+wing*8-last*11-easeFlight(tick-703,49)*13;
    steer(yaw,pitch,16);
    setInput(mask);return simulate();
}
fn passTick(evade){
    // Let the first burst cross the view. Step into the resulting trench
    // as the next pass rakes the spot we just left.
    let mask=0;
    if tick>=75 && tick<114 {steer(0,-8100,7);}
    if evade {
        if tick>=114 && tick<155 {mask=8;}
        if tick>=135 && tick<164 {steer(-86000,-18100,32);}
        if tick>=224 && tick<260 {mask=1;}
        if tick>=265 && tick<303 {steer(0,-3000,24);}
    }
    setInput(mask);simulate();
}
// Two live deployments. Track the first runner with the rifle, then watch
// the same approach through the sights as a cannon sweep overtakes him.
fn breakupTick(index){
    if index==120 {resetGame(LIVE);}
    let mask=0;
    if index<120 {
        if tick<42 {
            let p=pieceAt(trooper(0),0);
            let x=game_x(p)-game_x(sight);let y=game_y(p)-game_y(sight);let z=game_z(p)-game_z(sight);
            steer(fixed3_atan2_mdeg(x,-z),fixed3_atan2_mdeg(y,fixed3_root(x*x+z*z)),26);
            if tick==41 {mask=64;}
        }else if tick>65 {steer(-9400,-7600,2);}
    }else{
        if tick>54 && tick<124 {steer(0,-6200,14);}
        if tick>94 && tick<115 {mask=128;}
        if tick>=114 && tick<160 {mask=mask|8;}
        if tick>=114 && tick<168 {steer(fixed3_atan2_mdeg(-game_x(player),9400),-3600,12);}
    }
    setInput(mask);simulate();
}
// A dash under the spire with three changes of direction. No overrides to
// the guns or player. Look from the incoming stream down to the moving spray.
fn dodgeTick(){
    let when=localTick();
    let mask=0;
    // Reverse the last sidestep as the gun commits, before the field
    // limits how far we can move away from the incoming burst.
    if game_z(player)>700 {mask=33;}
    if (when>=113 && when<145) || (when>=301 && when<319) {mask=mask|8;}
    if (when>=235 && when<267) || (when>=319 && when<342) {mask=mask|4;}
    if (when>=86 && when<169) || (when>=210 && when<289) || (when>=315 && when<373) {
        steer(0,-10000,7);
    }else if when>=373 && when<494 {steer(0,-18000,7);}
    else if when>=494 {steer(0,32000,7);}
    else {steer(0,19600,7);}
    setInput(mask);simulate();
}
// Observe one ordinary red round in isolation, using the normal muzzle, shot,
// terrain and movement code. No scripted crater or impact event.
fn watchTracer(){
    clearSalvos();
    if !trackingPoint {trackingPoint=alloc(24);}
    let dest=aimPoint(3);
    let x=game_x(dest);let z=game_z(dest);
    game_place(player,x+3600,0,z+3800);
    game_freecam_set(sight,x+3600,1290,z+3800,-43450,-11500);
    launch(3,0);
    let i=0;
    while i<5 {stopFeed(i);i=i+1;}
    toggleHud();
}
// Isolate a short volley from the top mount. Normal muzzle, trajectories,
// contact sounds and listener. The final reports arrive after the gun stops.
fn watchBurst(){
    clearSalvos();
    game_place(player,-70600,0,26200);store64(player+48,1);
    game_freecam_set(sight,-70600,1290,26200,55000,25400);
    let i=0;
    while i<5 {stopFeed(i);i=i+1;}
    store64(station(0)+120,1);store64(station(0)+128,30);
    toggleHud();
}
fn burstTick(){
    if tick==74 {stopFeed(0);}
    simulate();
}
// Look downrange between the two low mounts. Only the shot times and aim
// points are scripted. The same swept bodies drive sound, damage and mud.
fn watchFlyby(){
    clearSalvos();
    game_place(player,0,0,59000);store64(player+48,1);
    game_freecam_set(sight,0,1290,59000,180000,-7400);
    let i=0;
    while i<5 {stopFeed(i);i=i+1;}
    toggleHud();
}
fn rangeShot(i,x,forward){
    aimMount(i,x,game_z(player)+forward);
    launch(i,tick);
}
fn flybyTick(){
    simulate();
    // Let the rest of the two short bursts rake the distant flanks.
    if tick%2==0 {
        if tick>=2 && tick<=26 && tick!=10 {rangeShot(4,24900+tick*213,17800);}
        if tick>=30 && tick<=46 {rangeShot(3,-21500-tick*242,19100);}
        if tick>=84 && tick<=112 && tick!=86 && tick!=102 {rangeShot(3,-39300+tick*102,20800);}
    }
    if tick==10 {rangeShot(4,1830,4900);}
    if tick==28 {rangeShot(3,-2160,5500);}
    if tick==86 {rangeShot(3,-2730,7700);}
    if tick==95 {rangeShot(4,1210,7000);}
    if tick==102 {rangeShot(3,-840,4000);}
    if tick==111 {rangeShot(4,2600,5900);}
    if tick>=178 && tick<199 && tick%2==0 {
        rangeShot(3,-950-(tick-178)*92,4200+(tick-178)*375);
    }
}
fn tracerTick(){
    simulate();
    if tick>burstFlight-2 {return 0;}
    // Keep a two-frame lead, then hold the camera on the actual landing site.
    roundPosition(roundAt(3,0),tick+2,trackingPoint);
    let x=game_x(trackingPoint)-game_x(sight);
    let y=game_y(trackingPoint)-game_y(sight);
    let z=game_z(trackingPoint)-game_z(sight);
    let yaw=fixed3_atan2_mdeg(x,-z);
    let pitch=fixed3_atan2_mdeg(y,fixed3_root(x*x+z*z));
    let lead=(burstFlight-2-tick)*245;
    game_freecam_set(sight,game_x(sight),game_y(sight),game_z(sight),yaw-lead,pitch+2300-lead);
}
fn demoTick(){
    let when=localTick();
    let mask=0;
    // Follow the tracer stream up to the crown before sighting the low gun.
    if when<62 {steer(0,41900,8);}
    if when>=19 && when<64 {mask=33;}
    if when>=62 && when<111 {
        let p=gunPos(3);
        let x=game_x(p)-game_x(sight);let y=game_y(p)-game_y(sight);let z=game_z(p)-game_z(sight);
        steer(fixed3_atan2_mdeg(x,-z),fixed3_atan2_mdeg(y,fixed3_root(x*x+z*z)),18);
        if when>=68 {mask=128;}
        if when>=81 {mask=mask|64;}
    }else if when>=111 && when<212 {
        if when<158 {mask=8;}
        if when<159 {steer(0,-11000,8);}
        else if when<183 {steer(-36000,-14000,15);}
        else {steer(0,5800,15);}
    }else if when>=212 && when<demoPlant {
        if game_z(player)>700 {mask=33;}
        if when>=228 && when<266 {mask=mask|4;}
        if when>=347 && when<384 {mask=mask|8;}
        if when>=469 && when<507 {mask=mask|4;}
        let dip=easeFlight(when-453,52)-easeFlight(when-647,54);
        steer(0,5000-dip*23,8);
    }else if when>=demoPlant && !fuse && state==LIVE {
        mask=PLANT;
    }else if fuse>54 {
        mask=33;
        steer(0,-9000,12);
    }else if fuse {
        steer(180000,25700,37);
    }
    setInput(mask);return simulate();
}

// One continuous backpedal, keeping the approaching barrage in view.
fn crossingTick(){
    let t=localTick();
    if t<495 {return demoTick();}
    let mask=0;
    if t<crossingPlant {
        let turn=easeFlight(t-508,65)-easeFlight(t-740,60);
        let rise=easeFlight(t-508,64)-easeFlight(t-724,60);
        steer(turn*178,-13900+rise*19+easeFlight(t-780,49)*20,53);
        let yaw=game_freecam_yaw(sight);
        // Choose the nearest of eight movement directions as we turn.
        let s=fixed3_sin(yaw);let c=fixed3_cos(yaw);
        if game_z(player)>720 {
            if c>384000 {mask=33;}
            if c< -384000 {mask=2;}
            if s>384000 {mask=mask|4;}
            if s< -384000 {mask=mask|8;}
            if t<507 {mask=mask|4;}
        }
    }else if !fuse && state==LIVE {mask=PLANT;}
    else if fuse>54 {
        mask=33;
        steer(0,-5000,12);
    }else if fuse {steer(180000,25700,37);}
    setInput(mask);return simulate();
}

// Play through planting. Keep the terrain, live rounds and sounds already
// in flight when moving the observer to the recording position.
fn stageWreck(seed,when){
    resetGame(LIVE);hud= -1;
    seedWreck(seed);
    while localTick()<when {demoTick();if mixer {soundBlock(400);}}
    trackCollapse=2;
    return state==LIVE && fuse>0;
}
// Two views of the last 1.2 s of the fuse with different fracture seeds.
fn watchWreck(second){
    let seed=72941;if second {seed=360746;}
    if !stageWreck(seed,demoIgnition()-72) || fuse!=72 {return 0;}
    let z=43500;let y=terrainAt(0,z);
    game_place(player,0,y,z);store64(player+48,1);
    game_freecam_set(sight,0,y+1290,z,0,32200);
    speedX=0;speedZ=0;setInput(0);listen();
    return 1;
}
// Start on the right flank before the next gun picks a lane. A left
// sidestep brings the observer and listener to 100 m from the spire.
fn watchDistant(){
    if !stageWreck(72941,demoIgnition()-190) || fuse!=190 {return 0;}
    let x=37305;let z=92916;let y=terrainAt(x,z);
    game_place(player,x,y,z);store64(player+48,1);
    game_freecam_set(sight,x,y+1290,z,fixed3_atan2_mdeg(-30500,95100),25500);
    // The observer didn't cross the field. Leave the soldier's held breath
    // and unfinished collision sweep behind when switching listeners.
    resetHelmet();pendingSweep=0;senseField();
    speedX=0;speedZ=0;setInput(0);listen();
    while fuse>180 {simulate();if mixer {soundBlock(400);}}
    return 1;
}
fn distantTick(){
    // Let the cannon lock before the observer steps left.
    let mask=0;if fuse<=161 && fuse>77 {mask=4;}
    setInput(mask);simulate();
}
fn wreckFinished(){
    return collapsed && state==LIVE && !wreckFaults && !cutFault && wreckTouchdowns>wreckCount*4/5;
}
// Allow roughly a second of lead-in for each actual contact.
fn mudStart(panel){
    if panel==1 {return 359;}
    if panel==2 {return 216;}
    return 305;
}
// Three ground-level views of the second breakup. Disable automatic tracking
// so the moving ground, boots and upper body drive the entire camera motion.
fn watchMud(panel){
    if !watchWreck(1) {return 0;}
    while fuse || age<54 {simulate();if mixer {soundBlock(400);}}
    if state!=LIVE || !collapsed {return 0;}
    trackCollapse=0;
    let x= -64154;let z=50740;let yaw=120000;let pitch= -11500;
    // Frame the 24,125 kg plate's first contact at (-69.073, -52.452) m.
    if panel==1 {x= -69073;z= -59802;yaw=180000;pitch= -10100;}
    // A cut section reaches the sixth transport.
    if panel==2 {x=39200;z=35900;yaw=0;pitch=11000;}
    let y=terrainAt(x,z);
    game_place(player,x,y,z);store64(player+48,1);
    game_freecam_set(sight,x,y+1290,z,yaw,pitch);
    resetStance();listen();
    while age<mudStart(panel) {simulate();if mixer {soundBlock(400);}}
    return 1;
}

// One continuous take from the last second of the fuse. No enemy,
// weapon switch, impact or successful thrust is injected by the replay.
fn startLineReplay(){
    // Keep falling hull plates clear of the draw in this recording.
    if !stageWreck(187801,demoIgnition()-bladeLead) || fuse!=bladeLead {return 0;}
    trackCollapse=1;
    return 1;
}
fn bladeDemoTick(){
    if !blastTicks {return demoTick();}
    if !marchAge {return simulate();}
    let mask=0;
    let yaw=marchYaw;
    let pitch=roadPitch;
    // Take in the waiting ranks, then walk in with the blade low.
    let stop=lineFront-guardApproach(0)-2400;
    if marchAge>50 && advanceDistance<stop {mask=1;}
    if engagement {
        let a=guardAt(0);
        let x=game_x(a)-game_x(player);let z=game_z(a)-game_z(player);
        let aim=fixed3_atan2_mdeg(x,-z);
        let target=(aim-yaw+540000)%360000-180000;
        let look=easeFlight(engagement,54)-easeFlight(approachTicks-100,51)+easeFlight(approachTicks-414,46);
        let glanceLeft=easeFlight(approachTicks-86,70)-easeFlight(approachTicks-212,88);
        yaw=yaw+target*look/1000-12*glanceLeft+4*easeFlight(approachTicks-296,56)-4*easeFlight(approachTicks-414,46);
        pitch=gaitMix(roadPitch,-4600,easeFlight(approachTicks-72,225));
        if approachTicks>472 && planarDistance(a,player)>1310 && !breached {mask=1;}
        // React to the actual wind-up, contact and recovery. Footing
        // and approach speed affect the time at which they happen.
        pitch=pitch+7*(easeFlight(approachTicks-477,39)-easeFlight(approachTicks-549,34));
        if counter>=14 && counter<19 && !cuts {mask=64;}
        if counter>=39 && (!counterBlocks || tick-clashTime<17) {mask=128;}
        if counterBlocks && tick-clashTime>=27 && !breached {mask=64;}
        if breached {
            yaw=marchYaw+target*(1000-easeFlight(breached-9,37))/1000;
            pitch=pitch-easeFlight(breached-6,49)*14+easeFlight(breached-59,64)*15;
            if breached>41 {mask=1;}
        }
    }
    steer(yaw,pitch,19);
    setInput(mask);return simulate();
}
