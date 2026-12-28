global trackingPoint=0;
global wreckTake=516;
global mudTake=228;
// Replays use the same keyboard and mouse controls as play.
fn steer(yaw,pitch,speed){
    let delta=(yaw-game_freecam_yaw(sight)+540000)%360000-180000;
    let rate=103-ADS*63/1000;
    look(game_clamp(delta/rate,-speed,speed),
         game_clamp((game_freecam_pitch(sight)-pitch)/rate,-speed,speed));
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
    let mask=0;
    if tick<429 {mask=33;}
    if (tick>=113 && tick<145) || (tick>=327 && tick<357) {mask=mask|8;}
    if (tick>=235 && tick<267) || (tick>=370 && tick<400) {mask=mask|4;}
    if (tick>=86 && tick<169) || (tick>=210 && tick<289) || (tick>=315 && tick<373) {
        steer(0,-10000,7);
    }else if tick>=373 {steer(0,32000,7);}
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
    while i<5 {store64(station(i)+120,0);store64(station(i)+128,-170);i=i+1;}
    toggleHud();
}
// Isolate a short volley from the top mount. Normal muzzle, trajectories,
// contact sounds and listener. The final reports arrive after the gun stops.
fn watchBurst(){
    clearSalvos();
    game_place(player,-70600,0,26200);store64(player+48,1);
    game_freecam_set(sight,-70600,1290,26200,55000,15800);
    let i=0;
    while i<5 {store64(station(i)+120,0);store64(station(i)+128,-40);i=i+1;}
    store64(station(0)+128,30-jamDuration);
    toggleHud();
}
fn burstTick(){
    if tick==74 {store64(station(0)+120,0);store64(station(0)+128,0);}
    simulate();
}
// Look downrange between the two low mounts. Only the shot times and aim
// points are scripted. The same swept bodies drive sound, damage and mud.
fn watchFlyby(){
    clearSalvos();
    game_place(player,0,0,59000);store64(player+48,1);
    game_freecam_set(sight,0,1290,59000,180000,-7400);
    let i=0;
    while i<5 {store64(station(i)+120,0);store64(station(i)+128,0);i=i+1;}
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
    let mask=0;
    if tick>=19 && tick<64 {mask=33;}
    if tick>=62 && tick<111 {
        let p=gunPos(3);
        let x=game_x(p)-game_x(sight);let y=game_y(p)-game_y(sight);let z=game_z(p)-game_z(sight);
        steer(fixed3_atan2_mdeg(x,-z),fixed3_atan2_mdeg(y,fixed3_root(x*x+z*z)),18);
        if tick>=68 {mask=128;}
        if tick>=81 && integrity(3) {mask=mask|64;}
    }else if tick>=111 && tick<212 {
        if tick<158 {mask=8;}
        if tick<159 {steer(0,-11000,8);}
        else if tick<183 {steer(-36000,-14000,15);}
        else {steer(0,5800,15);}
    }else if tick>=212 && tick<620 {
        if tick<602 {mask=33;}
        if tick>=253 && tick<291 {mask=mask|4;}
        if tick>=392 && tick<429 {mask=mask|8;}
        if tick>=476 && tick<514 {mask=mask|4;}
        steer(0,5000,8);
    }else if tick>=620 && tick<745 {
        mask=PLANT;
    }else if tick>=745 && tick<934 {
        mask=33;
        steer(0,0,12);
    }else if tick>=934 && state==LIVE {
        steer(180000,25700,25);
    }
    setInput(mask);return simulate();
}

// Play through planting. Keep the terrain, live rounds and sounds already
// in flight when moving the observer to the recording position.
fn stageWreck(seed,when){
    resetGame(LIVE);hud= -1;
    seedWreck(seed);
    while tick<when {demoTick();if mixer {soundBlock(400);}}
    return state==LIVE && fuse>0;
}
// Two views of the last 1.2 s of the fuse with different fracture seeds.
fn watchWreck(second){
    let seed=72941;if second {seed=360746;}
    if !stageWreck(seed,938) || fuse!=72 {return 0;}
    let z=43500;let y=terrainAt(0,z);
    game_place(player,0,y,z);store64(player+48,1);
    game_freecam_set(sight,0,y+1290,z,0,23100);
    speedX=0;speedZ=0;setInput(0);listen();
    return 1;
}
// Start on the right flank before the next gun picks a lane. A left
// sidestep brings the observer and listener to 100 m from the spire.
fn watchDistant(){
    if !stageWreck(72941,820) || fuse!=190 {return 0;}
    let x=37305;let z=92916;let y=terrainAt(x,z);
    game_place(player,x,y,z);store64(player+48,1);
    game_freecam_set(sight,x,y+1290,z,fixed3_atan2_mdeg(-30500,95100),17400);
    speedX=0;speedZ=0;setInput(0);listen();
    while fuse>180 {simulate();if mixer {soundBlock(400);}}
    return 1;
}
fn distantTick(){
    let mask=0;if fuse>96 {mask=4;}
    setInput(mask);simulate();
}
fn wreckFinished(){
    return collapsed && state==WON && !wreckFaults && !cutFault && wreckTouchdowns>wreckCount*4/5;
}
// Two ground-level views of the second breakup. Disable automatic tracking
// so the moving ground, boots and upper body drive the entire camera motion.
fn watchMud(panel){
    if !watchWreck(1) {return 0;}
    while fuse || age<54 {simulate();if mixer {soundBlock(400);}}
    if state!=WON || !collapsed {return 0;}
    trackCollapse=0;
    let x= -34000;let z=48800;let yaw= -13445;let pitch= -8100;
    if panel {x=20600;z=37700;yaw=37804;pitch= -10500;}
    let y=terrainAt(x,z);
    game_place(player,x,y,z);store64(player+48,1);
    game_freecam_set(sight,x,y+1290,z,yaw,pitch);
    resetStance();listen();
    while age<210 {simulate();if mixer {soundBlock(400);}}
    return 1;
}
