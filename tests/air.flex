// Isolate each sound. Check that the actual contact distance, in mm,
// determines the first sample, even when the missile has since moved on.
fn airArrival(at){
    let remaining=soundTravelSamples(at);
    if !remaining || sa_active(mixer) || sa_pending(mixer)!=1 {return 0;}
    while remaining {
        let n=game_min(remaining,4000);
        soundBlock(n);remaining=remaining-n;
    }
    if sa_active(mixer) || sa_pending(mixer)!=1 {return 0;}
    soundBlock(1);
    return sa_active(mixer)==1 && !sa_pending(mixer);
}
fn checkShield(){
    resetRange();resetFleet();
    let m=missile(0);let v=m+24;
    // Both endpoints are clear. A swept test must catch both a full
    // crossing and a short chord almost tangent to the side wall.
    game_vector(m,-22000,18000,0);game_vector(v,44000,0,0);
    let part=fieldCrossing(m,v);
    if game_abs(part-(22000-fieldRadius)*1000000/44000)>25 {return 1;}
    store64(m+16,fieldRadius-2);
    if !fieldCrossing(m,v) {return 2;}
    store64(m+16,fieldRadius+2);
    if fieldCrossing(m,v) {return 3;}
    let top=shieldBase()+shieldCap();
    game_vector(m,-22000,top+2,0);
    if fieldCrossing(m,v) {return 4;}
    game_vector(m,0,top+200,0);game_vector(v,0,-998,0);store64(m+48,1);
    advanceMissile(m);
    if load64(m+48)!=2 || game_y(m+80)!=top || game_y(v)!=10*load64(m+1272) ||
       game_y(m)<=top || game_y(m+104)!=1000000 {return 5;}
    // Cut the motor after a vertical rebound. An unpowered round must
    // keep climbing under its own momentum with roll and thrust off.
    let spin=load64(m+1216);store64(m+1232,1);
    let i=0;
    while i<12 {
        let vy=game_y(v);
        tick=tick+1;advanceMissile(m);
        if load64(m+1264) || load64(m+1216)!=spin || game_x(v) || game_z(v) ||
           game_y(v)>=vy || game_y(v)<600 || shieldHits!=1 {return 57;}
        i=i+1;
    }
    // The mud wins if a low shot crosses both surfaces in a single step.
    resetMissiles();game_vector(m,fieldRadius+770,140,0);
    game_vector(v,-1000,-410,0);store64(m+48,1);
    advanceMissile(m);
    if shieldHits || missileHits!=1 || game_x(m)<=fieldRadius || game_y(m) {return 6;}
    return 0;
}
// Transform the rest palms from the sleeve and the grip marks from the
// prop independently. Both hands should stay on through the whole cycle.
fn breakerHands(a,at){
    let p=pieceAt(a,12);let k=0;
    while k<2 {
        let arm=pieceAt(a,10+k);let rest=kit(10+k);
        let x=24;let y=1272;let z= -451;
        if k {x=166;y=1251;z= -302;}
        offsetPose(at,arm,arm+24,x-game_x(rest),y-game_y(rest),z-game_z(rest));
        onBreaker(at+24,p,p+24,breakerKit+56+k*24);
        if distance(at,at+24)>9 {return 0;}
        k=k+1;
    }
    return 1;
}
// Arrive in time for the third ground volley. Keep the same input,
// projectors, battlefield clock and shell trajectories in the control run.
fn crossingTime(assisted){
    resetGame(LIVE);walkTicks(0,62);
    let steps=0;
    while state==LIVE && localTick()<630 {
        if !assisted {
            store64(breaker(6)+80,0);store64(breaker(7)+80,0);
        }
        if fieldOffset()<=fieldHalfWidth {steps=steps+1;}
        else if steps && spireDistance()<fieldRadius && hp==100 {return steps;}
        dodgeTick();
    }
    return 0;
}
fn checkBreakers(){
    resetRange();
    let left=breaker(6);let right=breaker(7);
    let a=trooper(6);
    if suitBox(a,12)!=breakerKit || suitBox(trooper(7),12)!=breakerKit ||
       suitBox(trooper(8),12)!=launchKit || suitBox(trooper(5),12)!=kit(12) {return 107;}
    // The charge starts at the emitter. The report and its more distant
    // impact should then arrive as two spatially distinct sounds.
    tick= -52;poseBreaker(6,a);pressField(6);
    if !airArrival(left) || load64(left+56) {return 108;}
    resetSound();tick= -16;poseBreaker(6,a);pressField(6);
    let near=soundTravelSamples(left);let far=soundTravelSamples(left+24);
    if near>=far || sa_pending(mixer)!=2 || far>4000 {return 109;}
    soundBlock(near);if sa_active(mixer) {return 110;}
    soundBlock(far-near);
    if sa_active(mixer)!=1 || sa_pending(mixer)!=1 {return 111;}
    soundBlock(1);if sa_active(mixer)!=2 || sa_pending(mixer) {return 112;}

    resetRange();
    let peak=0;let both=0;let tip=alloc(24);let axis=alloc(24);let palms=alloc(48);
    // Include the lowered carry, charge and recoil, not just the shot.
    while tick<192 {
        moveSpire();stepSquad();
        if !breakerHands(trooper(6),palms) || !breakerHands(trooper(7),palms) {return 123;}
        tick=tick+1;
    }
    resetRange();
    while tick<56 {
        moveSpire();stepSquad();
        let i=firstBreaker;
        while i<firstGunner {
            let b=breaker(i);let hit=b+24;let p=pieceAt(trooper(i),12);
            pressField(i);
            if load64(b+56) {
                offsetPose(tip,p,p+24,0,0,-521);
                if distance(tip,b) || game_abs(fieldGap(game_x(hit),game_y(hit),game_z(hit)))>55000 {return 113;}
                // In weapon space the contact must lie directly beyond the face.
                turnVector(axis,p+24,game_x(hit)-game_x(tip),game_y(hit)-game_y(tip),
                           game_z(hit)-game_z(tip),-1);
                if game_abs(game_x(axis))+game_abs(game_y(axis))>9 || game_z(axis)> -30000 {return 114;}
            }
            i=i+1;
        }
        if load64(left+56) && load64(right+56) {both=both+1;}
        game_freecam_set(sight,spireX,1300,spireZ+fieldRadius,0,0);
        let relief=breakerRelief();
        if relief>peak {
            peak=relief;
            // Exercise the movement controller itself in the loaded cells.
            let z=spireZ+fieldRadius;
            game_place(player,spireX,0,z);store64(player+48,1);
            walkPlayer(1,0);
            if z-game_z(player)!=10+relief {return 124;}
        }
        game_freecam_set(sight,spireX,1300,spireZ-fieldRadius,0,0);
        if breakerRelief() {return 115;}
        tick=tick+1;
    }
    if peak<2 || peak>4 || both!=22 || firedMissiles || shieldHits || transits || collapsed {return 116;}
    game_freecam_set(sight,spireX,1300,spireZ+fieldRadius+1000,0,0);
    fire();if shotKind!=BLOCKED || rifleBlocks!=1 {return 117;}
    // Losing a carrier extinguishes its stream. Its final imprint fades
    // with the moving shield. An armed charge stops the next volley.
    store64(trooper(7)+32,tick);
    pressField(7);
    if load64(right+48) || load64(right+56) || !load64(right+80) {return 118;}
    fuse=fuseDuration;
    while tick<213 {tick=tick+1;moveSpire();pressField(6);pressField(7);}
    if load64(left+56) || load64(left+80) || load64(right+80) {return 119;}
    let z=spireZ+fieldRadius;
    game_place(player,spireX,0,z);store64(player+48,1);
    game_freecam_set(sight,spireX,1300,z,0,0);
    walkPlayer(1,0);if z-game_z(player)!=10 {return 125;}
    // Drop a transport across a clear beam. Both the intact bulkhead
    // and its free rigid panels block the shot without moving the mark.
    resetRange();resetFleet();
    let q=axisQ(alloc(32),1,0);let target=alloc(24);
    game_vector(tip,0,1900,42000);
    if !breakerTarget(tip,q,target) {return 120;}
    let contact=game_z(target);let deck=lander(0);
    game_vector(deck,0,0,29000);axisQ(deck+24,1,0);
    if breakerTarget(tip,q,target) || game_z(target)!=contact {return 121;}
    damageHull(0,0,deck,100,2,7);
    if !shipLost(0) || breakerTarget(tip,q,target) || game_z(target)!=contact {return 122;}
    let unaided=crossingTime(0);let aided=crossingTime(1);
    if aided<125 || unaided-aided<12 || unaided-aided>40 {return 126;}
    resetRange();
    return 0;
}
fn checkRicochet(){
    resetRange();resetFleet();
    let m=releaseMissile(0,1,1600,20600,1840,39);
    let start=missileScratch;
    offsetPose(start,lander(0),lander(0)+24,2980,1520,-2930);
    if !m || distance(m,start) || !airArrival(start) || poweredTicks(39)!=22 {return 7;}
    resetSound();let v=m+24;let n=m+104;let into=0;
    while load64(m+48)==1 && tick<80 {
        let dx=game_x(v);let dy=game_y(v)-2;let dz=game_z(v);
        tick=tick+1;advanceMissile(m);
        if load64(m+48)==2 {into=dx*game_x(n)+dy*game_y(n)+dz*game_z(n);}
    }
    if shieldHits!=1 || missileHits || into>=0 || !airArrival(m+80) {return 8;}
    let out=game_x(v)*game_x(n)+game_y(v)*game_y(n)+game_z(v)*game_z(n);
    let keep=load64(m+1272);
    if tick>20 || keep<76 || keep>90 || out<=0 || game_abs(out+into*keep/100)>2300000 {return 9;}
    // The deflected round cannot enter the shield or create an early
    // crater. The same projectile must stay alive until terrain contact.
    let bounce=tick;let spin=load64(m+1216);let life=load64(m+1232);
    let low=1000;let high=0;let sideways=0;let dx=game_x(v);let dz=game_z(v);
    while load64(m+48)==2 && tick<400 {
        if missileHits || fieldGapAt(m,v,0)< -40000 {return 10;}
        resetSound();tick=tick+1;advanceMissile(m);
        let burn=load64(m+1264);
        if tick==bounce+5 && !sa_pending(mixer) {return 11;}
        low=game_min(low,burn);high=game_max(high,burn);
        sideways=game_max(sideways,game_abs(dx*game_z(v)-dz*game_x(v)));
    }
    // A hit 21 m up the field must turn into a fast powered dive. It
    // reaches the mud within a second with at least 36 m/s downward.
    if high-low<600 || sideways<100000 || spin==load64(m+1216) ||
       tick-bounce>60 || game_y(v)> -600 || tick>=bounce+life {return 11;}
    if load64(m+48)!=3 || shieldHits!=1 || missileHits!=1 || !airArrival(m) {return 12;}
    if !waveActive || soilAt(game_x(m),game_z(m))> -800 || detonations || airFaults {return 13;}
    // A close impact uses that same site for pressure, damage and soil.
    resetMissiles();game_vector(m,900,130,59000);game_vector(v,0,-180,0);
    store64(m+48,1);advanceMissile(m);
    if hp>=100 || !pressure || shockTick!=tick || distance(m,shockPoint) {return 14;}
    let health=hp;advanceMissile(m);
    if hp!=health || missileHits!=1 {return 15;}
    // A hit at the runner's boots sends the same breakaway suit airborne.
    let runner=trooper(0);
    resetMissiles();game_vector(m,game_x(runner),200,game_z(runner));
    game_vector(v,0,-300,0);store64(m+48,1);advanceMissile(m);
    if !down(runner) || unitHits!=1 || rifleBreaks || load64(debrisWorld+16)!=kitParts {return 26;}
    return 0;
}
fn checkHulls(){
    // Back up through the open leaves and stop at the actual forward
    // bulkhead. Check the raised deck and the opening in both directions.
    resetGame(LIVE);walkTicks(2,34);
    if walkingDeck!=6 || game_z(player)<61500 || game_y(player)!=180 {return 27;}
    walkTicks(2,73);
    if game_abs(game_z(player)-67600)>4 || game_y(player)!=180 || !game_grounded(player) ||
       liftoff<tick+48 || gateOpen(6)!=1000 {return 28;}
    resetGame(LIVE);walkTicks(2,22);walkTicks(1,36);
    if walkingDeck!= -1 || game_z(player)>59000 || game_abs(game_y(player))>5 {return 58;}
    // A rotated pod must block from the side. The gap forward of the
    // wing is clear, and walking into the nose stops at the hull.
    placeFleet(760);
    let s=lander(0);
    offsetPose(player,s,s+24,6500,0,0);avoidLanders();
    if game_abs(planarDistance(player,s)-6900)>6 {return 29;}
    offsetPose(player,s,s+24,4500,0,-5900);gr_copy(shot,player,24);avoidLanders();
    if distance(player,shot) {return 30;}
    offsetPose(player,s,s+24,0,0,-7700);avoidLanders();
    if game_abs(planarDistance(player,s)-7910)>6 {return 31;}
    return 0;
}
// Check the central hull and both drive pods in local space. An angled
// launch from the wrong rail can send the tip through its own ship's nose.
fn crossesShip(m){
    let s=lander(load64(m+136));
    let p=landingGear;
    turnVector(p,s+24,game_x(m)-game_x(s),game_y(m)-game_y(s),game_z(m)-game_z(s),-1);
    let x=game_abs(game_x(p));let y=game_y(p);let z=game_z(p);
    if y<150 || y>3500 {return 0;}
    let width=2100;if z< -4800 {width=1680;}
    return (x<width && z> -6050 && z<4100) ||
           (game_abs(x-5360)<900 && y>780 && z> -3500 && z<3680);
}
// Trace across a banked transport in deck space. The empty air ahead of
// the wing is clear. One shell can cross several pieces but counts once.
fn checkShipFire(){
    resetRange();resetFleet();
    tick=69;placeFleet(tick);stepPassengers();tick=tick+1;advanceFleet();stepPassengers();
    let deck=lander(0);let a=airframeState(0);
    let b=roundAt(0,0);
    offsetPose(b+72,a,a+24,7300,2300,-5900);
    offsetPose(b,deck,deck+24,3900,2300,-5900);
    if traceAirframe(b,1000000) || cannonHits {return 47;}
    let i=0;
    while i<3 {
        b=roundAt(0,i);store64(b+96,tick);
        offsetPose(b+72,a,a+24,7100,2300,-1850);
        offsetPose(b,deck,deck+24,3900,2300,-1850);
        if !traceAirframe(b,1000000) || traceAirframe(b,1000000) || cannonHits!=i+1 ||
           load64(b+136)!=1 || load64(a+96)!=1 || load64(a+128)!=tick {return 48;}
        let hole=breach(0,i);
        if breachCount(0)!=i+1 || load64(hole+56)!=8 || game_x(hole+24)> -998000 ||
           game_abs(game_y(hole)-2300)>4 || game_abs(game_z(hole)+1850)>5 {return 100;}
        if i<2 {
            if shipLost(0) || airBodies || load64(a+56)!=37*(i+1) {return 49;}
            tick=tick+1;advanceFleet();stepPassengers();
        }
        i=i+1;
    }
    let start=hullRegistered(0);
    if !shipLost(0) || lostShips!=1 || !start || airBodies!=airParts || rigidCount!=airParts ||
       load64(deck+56) || releaseMissile(0,1,1600,20600,1840,39) {return 50;}
    if thrown!=8 || seatsAboard(0) || !load64(seat(0,6)+88) {return 63;}
    let nose=section(start+1);let tail=section(start+2);
    let span=distance(nose,tail);
    i=0;
    // One of the ejected riders falls into the moving field. Check the
    // delayed descent, then require a real mud contact from every rider.
    while i<250 {
        tick=tick+1;stepGround();fallWreck();advanceFleet();stepPassengers();
        i=i+1;
        if i==35 && distance(nose,tail)<=span+1400 {return 51;}
        if i==210 {
            let rider=passenger(0,6);
            if !inFilm(game_x(rider),game_y(rider),game_z(rider)) ||
               game_y(rider)<600 || load64(rider+104)>=0 {return 64;}
        }
    }
    i=0;
    while i<crewCount {
        let a=passenger(0,i);
        if load64(seat(0,i))!=THROWN || game_y(a)>1340 || load64(a+104)<0 ||
           planarDistance(a,deck)<1300 || carriedFaults {return 64;}
        i=i+1;
    }
    if wreckFaults || !airDents || airDents!=wreckHits || airTouchdowns<8 || wreckTouchdowns ||
       firedMissiles || shardHits || cannonHits!=3 || lostShips!=1 {return 52;}
    return 0;
}
// Drop a real section of the fractured spire onto
// a parked transport with cannon feeds silent. Only contact releases it.
fn checkShipContact(){
    if !trialWreck(72941) {return 53;}
    isolateWreck();terrainInit();resetFleet();
    tick=760;placeFleet(tick);saveFleet();
    rigidCount=1;wreckCount=1;wreckLaunched=1;store64(wreckOrder,0);
    let deck=lander(0);let a=airframeState(0);let start=registerShip(0);
    let b=wreckBody(0);let s=section(0);
    metreVector(b+8,game_x(deck),game_y(s)-load64(s+88)+8200,game_z(deck));
    metreVector(b+64,0,-22000,0);ph_vset(b+88,0,0,0);
    ph_cache_body(b);readWreck(0);cacheWreck(0);
    let i=0;
    while !shipLost(0) && i<40 {
        tick=tick+1;age=age+1;stepGround();fallWreck();
        i=i+1;
    }
    if i<9 || !shipLost(0) || shardHits!=1 || lostShips!=1 || cannonHits || wreckFaults ||
       load64(a+96)!=2 || load64(a+128)!=0 || load64(a+120)!=tick {return 54;}
    let j=0;
    while j<airParts {
        let body=wreckBody(start+j);
        if attachedHull(start+j) || !ph_lt(0,load64(body+112)) || !ph_vdot(body+64,body+64) {return 55;}
        j=j+1;
    }
    while i<120 {tick=tick+1;age=age+1;stepGround();fallWreck();i=i+1;}
    // The plate can settle on the wreck instead of touching the soil.
    if !airDents || airTouchdowns<8 || lostShips!=1 || wreckFaults || shardHits!=1 {return 56;}
    return 0;
}
// Trace across a second, banking ship. The occupied bay has the same
// hit testing and floor as the ship carrying the camera. Losing the ship
// must release the casualty once, without standing it back up.
fn checkBayDamage(){
    resetRange();resetFleet();
    tick=70;placeFleet(tick);stepPassengers();tick=tick+1;advanceFleet();stepPassengers();
    let b=roundAt(0,0);let s=lander(0);let a=passenger(0,0);let r=seat(0,0);
    offsetPose(b+72,airframeState(0),airframeState(0)+24,-seatX(0),1350,5660);
    offsetPose(b,s,s+24,-seatX(0),1350,2620);
    if !traceAirframe(b,1000000) || !hitTrooper(b+72,b,1000000) ||
       breachCount(0)!=1 || load64(r)!=FALLEN || seatsAboard(0)!=7 || cabinLosses!=1 {return 101;}
    let n=0;
    while n<105 {tick=tick+1;advanceFleet();stepPassengers();n=n+1;}
    let at=alloc(24);deckRelative(at,s,pieceAt(a,0));
    if game_abs(game_x(at))>1420 || game_y(at)<180 || game_y(at)>1450 ||
       load64(r+88)!=deckWorld(0) || carriedFaults {return 102;}
    gr_copy(at,a,24);
    damageHull(0,0,s,100,2,7);
    if !shipLost(0) || thrown!=7 || load64(r)!=FALLEN || distance(a,at) {return 103;}
    n=0;
    while n<190 {tick=tick+1;advanceFleet();stepPassengers();n=n+1;}
    if game_y(a)>1300 || distance(a,at)<3100 || seatsAboard(0) || carriedFaults {return 104;}
    // An open aisle has no invisible panel. The identical segment through
    // the closed hatch of the same transport hits the aft assembly.
    resetRange();resetFleet();s=lander(2);
    tick=197;placeFleet(tick);saveFleet();
    offsetPose(b+72,s,s+24,0,1240,5370);offsetPose(b,s,s+24,0,1240,2210);
    if gateOpen(2)!=1000 || traceAirframe(b,1000000) || breachCount(2) {return 105;}
    tick=142;
    if gateOpen(2) || !traceAirframe(b,1000000) || breachCount(2)!=1 ||
       load64(breach(2,0)+56)!=2 || load64(airframeState(2)+56)!=13 {return 106;}
    return 0;
}
fn checkAir(){
    let result=checkShield();if result {return result;}
    result=checkBreakers();if result {return result;}
    result=checkRicochet();if result {return result;}
    result=checkHulls();if result {return result;}
    result=checkPassengers();if result {return result;}
    result=checkShipFire();if result {return result;}
    result=checkShipContact();if result {return result;}
    result=checkBayDamage();if result {return result;}
    resetGame(TITLE);
    if fleetSize() || firedMissiles || shieldHits || missileHits {return 16;}
    beginPlay();leaveTransport();walkTicks(0,7);
    if fleetSize()!=7 || firedMissiles<18 || footShots!=3 || !missileHits {return 17;}
    let height=game_y(lander(0));let x=game_x(missile(0));
    togglePause();walkTicks(0,50);
    if game_y(lander(0))!=height || game_x(missile(0))!=x || tick!=7 {return 18;}
    togglePause();toggleAudio();
    // Run the entire landing with no cannon fire. Spot premature reuse of
    // live slots, a missed crown, phantom blasts or accidental hull damage.
    resetRange();resetFleet();
    let last=0;let landings=0;let crown=0;let sources=0;let afterLanding=0;
    while tick<1400 {
        tick=tick+1;moveSpire();stepSquad();advanceFleet();stepFleet();
        let i=0;let active=0;
        while i<missileSlots {
            let m=missile(i);let phase=load64(m+48);
            if phase==1 || phase==2 {active=active+1;}
            let source=load64(m+136);
            if phase==1 && source<6 && crossesShip(m) {return 32;}
            if phase && load64(m+56)==tick {
                sources=sources|(1<<source);
                if source<6 {
                    if landed(source) || game_y(lander(source))<700 {return 33;}
                }else{
                    if source<firstGunner || source>=unitCount || down(trooper(source)) {return 34;}
                    let tube=pieceAt(trooper(source),12);
                    offsetPose(shot,tube,tube+24,0,0,-game_z(launchKit+24));
                    if distance(m,shot) || distance(shot,m+1168) {return 35;}
                    turnVector(shot,tube+24,0,0,-load64(launcher(source)+8),1);
                    if distance(m+24,shot) || game_z(shot)>=0 || game_y(shot)<=0 {return 36;}
                    if last==6 {afterLanding=afterLanding+1;}
                }
            }
            if phase==2 && game_y(m+104)>0 {crown=1;}
            i=i+1;
        }
        if firedMissiles!=active+missileHits || airFaults || detonations || blastTicks {return 19;}
        i=0;let grounded=0;
        while i<6 {
            if landed(i) {
                grounded=grounded+1;
                if releaseMissile(i,1,1600,20600,1840,39) {return 37;}
            }
            i=i+1;
        }
        if grounded>last {landings=landings+1;last=grounded;}
    }
    if !crown || sources!=(63|3840) || !afterLanding || last!=6 || landings!=6 || game_y(lander(6))<100000 {return 20;}
    if firedMissiles<36 || shieldHits<20 || shieldHits>=missileHits || state!=LIVE {return 21;}
    let i=0;while i<5 {if !liveFeed(i) {return 22;}i=i+1;}
    if sa_active(mixer) || sa_pending(mixer) {return 23;}
    // Arming ceases launches. Already airborne missiles still land once.
    let fired=firedMissiles;fuse=fuseDuration;
    while tick<1800 {tick=tick+1;stepFleet();}
    if fired!=firedMissiles || missileHits!=fired || airFaults {return 24;}
    toggleAudio();resetRange();resetFleet();
    if firedMissiles || missileHits || shieldHits || waveActive {return 25;}
    return 0;
}
