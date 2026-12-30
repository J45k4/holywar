// Run this both in the drill and on the old battlefield after a real
// detonation. The two nearest guides should already face down the road.
fn checkGuides(){
    if escortCount<2 {return 212;}
    let i=0;
    while i<2 {
        let a=escortSuit(i);
        if down(a) || game_abs(acrossRoad(a)-fileLane(i))>90 ||
           alongRoad(a)<1850 || game_abs(shortTurn(load64(escort(i)+8)-marchYaw))>2900 {return 213;}
        i=i+1;
    }
    return 0;
}
fn checkMarch(){
    resetGame(TITLE);beginVanguard();
    let result=checkGuides();if result {return result;}
    let a=escortSuit(0);let b=escortSuit(1);
    let at=alloc(120);let rank=guardAt(10);
    gr_copy(at,a,24);gr_copy(at+24,b,24);
    gr_copy(at+48,rank,24);gr_copy(at+72,guardAt(0),24);gr_copy(at+96,guardAt(4),24);
    walkTicks(8,57);walkTicks(0,26);
    if acrossRoad(player)<1300 || distance(at,a)>4 || distance(at+24,b)>4 || engagement {return 214;}
    walkTicks(4,57);walkTicks(0,26);
    walkTicks(1,97);walkTicks(0,92);
    if alongRoad(a)-alongRoad(at)<2200 || alongRoad(b)-alongRoad(at+24)<2200 {return 215;}
    gr_copy(at,a,24);gr_copy(at+24,b,24);
    walkTicks(2,72);walkTicks(0,36);
    if distance(at,a)>4 || distance(at+24,b)>4 || engagement {return 216;}
    // Catch up, then continue forward. Even during the engagement, the
    // rear ranks are already there and the outer pair wait their turn.
    let j=0;
    while !engagement && j<250 {
        let v=alongRoad(a);let w=alongRoad(b);
        walkTicks(1,1);j=j+1;
        if alongRoad(a)<v-3 || alongRoad(b)<w-3 ||
           game_abs(acrossRoad(a)-fileLane(0))>18 || game_abs(acrossRoad(b)-fileLane(1))>18 {return 217;}
    }
    if engagement!=1 || distance(guardAt(0),at+72) || distance(guardAt(4),at+96) {return 218;}
    walkTicks(1,49);
    if distance(guardAt(0),at+72) || distance(guardAt(4),at+96) ||
       game_abs(shortTurn(load64(escort(0)+8)-marchYaw))>6000 {return 219;}
    walkTicks(1,180);
    if fired || guardHitsCount() || !approachTicks || distance(guardAt(0),at+72) || distance(rank,at+48) {return 220;}
    walkTicks(1,65);
    if distance(guardAt(0),at+72)<192 || distance(guardAt(4),at+96) {return 221;}
    walkTicks(1,235);
    if distance(guardAt(4),at+96)<6000 || distance(rank,at+48) {return 222;}
    return 0;
}

// Both mouse buttons belong to the blade from the first controllable
// frame. Neither a tap nor an empty magazine should wake the rifle.
fn bladesOut(){
    if !handBlade() || knifeDraw()!=1000 || !escortCount {return 0;}
    let i=0;
    while i<escortCount {
        if !down(escortSuit(i)) && load64(escort(i)+88)!=1000 {return 0;}
        i=i+1;
    }
    return 1;
}
fn checkBladeDraw(){
    resetGame(TITLE);beginVanguard();
    let a=guardAt(0);let lead=alloc(24);gr_copy(lead,a,24);
    if !bladesOut() || planarDistance(a,player)<27000 || lineFront!=lineDistance || fogLift<300 {return 223;}
    walkTicks(128,9);
    if raised!=1000 || ADS || fired || guardHitsCount() {return 224;}
    walkTicks(0,10);walkTicks(64,15);
    if raised || extension!=5 || bladeTravel || fired || ammo!=30 {return 225;}
    walkTicks(0,16);
    if !bladeWait || extension || cuts || fired {return 226;}
    ammo=0;walkTicks(256|64,140);
    if ammo || refill || fired || distance(lead,a) || engagement || advanceDistance {return 227;}
    walkTicks(1,269);walkTicks(0,350);
    if !engagement || approachTicks || distance(lead,a) || guardHitsCount() || !bladesOut() {return 228;}

    // A ballistic ray must still deflect from a personal shield even
    // though normal player controls can no longer fire in this phase.
    resetGame(TITLE);beginVanguard();fire();
    if shotKind!=PERSONAL || guardIndex || personalBlocks!=1 || engagement ||
       traceDepth<27000 || traceDepth>=lineDistance {return 229;}
    let b=ricochet(0);let m=guardHit(0);
    if distance(m,b) || load64(b+72)!=1 ||
       game_x(b+24)*game_x(m+64)+game_y(b+24)*game_y(m+64)+game_z(b+24)*game_z(m+64)<=0 {return 46;}
    walkTicks(0,1);
    if !distance(m,b) {return 47;}
    // A wide impact pit at the rally point buries the normal low
    // stance. Standing should clear the rim without moving the feet.
    resetGame(TITLE);beginVanguard();
    let x=game_x(player);let z=game_z(player);
    if !digCrater(x,z,4550,1280,56) {return 230;}
    let y=terrainAt(x,z);
    store64(player+8,y);deployLine();
    game_freecam_set(sight,x,y+1290,z,marchYaw,roadPitch);
    if groundRay(lineDistance)>=lineDistance {return 231;}
    walkTicks(64,1);
    if !sightGuard(lineDistance) || guardIndex || fired || advanceDistance || game_y(player)!=y ||
       game_y(sight)-y>1710 || guardDepth<27000 {return 232;}
    return 0;
}

// Follow the real march and sparring replay at 60 Hz. Measure the
// world-space boot from the rendered rigid piece, not the IK target.
fn checkFooting(track){
    let a=escortSuit(0);let g=suitWalk(a);
    let at=track+96;let prev=track+24;
    let side= -load64(g+32);let joint=4;
    if side>0 {joint=7;}
    let foot=pieceAt(a,joint);let sole=boot(g,side);
    offsetPose(at,foot,foot+24,0,-84,50);
    if distance(at,sole)>9 || game_abs(game_y(at)-terrainAt(game_x(at),game_z(at)))>6 {return 201;}
    if distance(pieceAt(a,4),pieceAt(a,7))<140 {return 202;}
    if load64(track)==side && distance(at,prev)>9 {return 203;}
    store64(track,side);gr_copy(prev,at,24);
    if load64(g+152)==tick {
        if load64(a+104)!=tick || planarDistance(a+80,g+128)>1 {return 204;}
        store64(track+8,load64(track+8)+1);
    }
    // Follow the knife in the right palm from the low carry to guard.
    let f=escort(0);let arm=pieceAt(a,11);
    offsetPose(at,arm,arm+24,166-game_x(kit(11)),1251-game_y(kit(11)),-302-game_z(kit(11)));
    if distance(at,f+32)>3 || load64(f+88)!=1000 {return 205;}
    if !engagement {
        offsetPose(at+24,f+32,f+56,-194,-12,-279);
        if acrossRoad(at+24)<acrossRoad(at)+70 || game_y(at+24)>game_y(at)-108 {return 206;}
    }
    if breached {return 0;}
    // An on-demand shield fit or repeated draw in one tick must not
    // cause an extra step or move the weapon during the contact check.
    g=guardWalk(0);let clock=load64(g+40);let stamp=load64(g+152);
    poseGuard(0);fitField(0);
    if clock!=load64(g+40) || stamp!=load64(g+152) {return 207;}
    side= -load64(g+32);sole=boot(g,side);
    skinPoint(at,0,4+(side>0),side*169,0,-side*55);
    if distance(at,sole)>10 {return 208;}
    if load64(track+48)==side && distance(at,track+56)>10 {return 209;}
    store64(track+48,side);gr_copy(track+56,at,24);
    if stamp==tick {store64(track+16,load64(track+16)+1);}
    // The leg shells follow the moving knee and cover the boot.
    let first=9+(side>0)*3;
    if distance(fieldPart(first)+32,fieldPart(first+1))>10 ||
       distance(at,fieldPart(first+2))>load64(fieldPart(first+2)+24) {return 210;}
    if counter==32 {store64(track+80,game_z(g+320));}
    if counter==58 && game_z(g+320)-load64(track+80)>88 {store64(track+88,1);}
    return 0;
}
