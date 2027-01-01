import "motion.flex";

// Both hosts use the real controls and the same occupied volumes. A ray
// through the lowered wrist has to pass through once the sword comes up.
fn checkWrist(){
    let a=guardAt(0);let from=duelScratch;
    let x=game_x(a);let y=game_y(a);let z=game_z(a);
    game_vector(from,x,y+1100,z+2000);
    if !guardRay(from,0,0,-1000000,2800) || guardIndex || guardLimb!=2 {return 31;}
    game_vector(from,x,y+1871,z+2000);
    if !guardRay(from,0,0,-1000000,2800) || guardLimb!=1 {return 32;}
    game_vector(from,x-469,y+590,z+2000);
    if guardRay(from,0,0,-1000000,2800) {return 33;}
    game_vector(from,x-395,y+895,z+2000);
    counter=0;tick=tick+1;
    if !guardRay(from,0,0,-1000000,2800) || guardLimb!=6 {return 34;}
    // Track a hit on the wrist. Its ripple must move with the arm while
    // the actual source of the ricochet stays at the original contact.
    let m=guardHit(0);
    game_vector(m,game_x(from),game_y(from),game_z(from)-guardDepth);
    fitField(0);bindRipple(m,0,6);
    let r=distance(fieldPart(6)+32,m);
    if distance(ripplePoint(m,0),m)>4 {return 50;}
    counter=46;tick=tick+1;
    if guardRay(from,0,0,-1000000,2800) {return 35;}
    fitField(0);
    let hand=fieldPart(6)+32;
    if game_y(hand)<y+1500 {return 36;}
    let ripple=ripplePoint(m,0);
    if distance(ripple,m)<670 || game_abs(distance(hand,ripple)-r)>10 {return 51;}
    game_vector(from,game_x(hand),game_y(hand),game_z(hand)+2000);
    if !guardRay(from,0,0,-1000000,2800) || guardLimb!=6 {return 37;}
    return 0;
}
fn checkSword(){
    // Hold the same approach through the wind-up. The blade then has
    // to miss a retreat, connect if the player looks away, and kill a
    // stationary target over repeated passes. One cut can only hit once.
    let j=0;
    while j<3 {
        resetGame(TITLE);beginDrill(lineDistance-21400);
        let k=0;
        while k<1200 && counter<21 {bladeDemoTick();k=k+1;}
        if counter!=21 || hp!=100 {return 52;}
        if !j {
            walkTicks(2,74);
            if hp!=100 || counterBlocks || planarDistance(guardAt(0),player)<3000 {return 53;}
        }else if j==1 {
            // A guard on a crater lip can meet the top of the blade.
            store64(guardAt(0)+8,game_y(player)+158);
            walkTicks(128,74);
            if hp!=100 || counterBlocks!=1 {return 57;}
            walkTicks(128,49);
            if parriedAt || !counterRest || cutThreat() {return 73;}
        }else{
            look(910,0);walkTicks(128,74);
            if hp!=68 || counterBlocks || state!=LIVE {return 54;}
            walkTicks(0,600);
            if hp || state!=LOST || !marchAge {return 55;}
            if beginVanguard()!=LIVE || hp!=100 || counter || engagement || personalBlocks {return 56;}
        }
        j=j+1;
    }
    return 0;
}
// Walk straight in without the replay steering. A raised knife must
// have room to intercept the sword even with W still held on the lip.
fn checkApproach(){
    resetGame(TITLE);beginDrill(lineDistance-21700);
    let i=0;
    while i<874 && counter<30 {
        walkTicks(1,1);i=i+1;
        // Don't cue a doomed thrust just before the first wind-up.
        if approachTicks && guardIndex==0 && !cutThreat() {return 72;}
    }
    let a=guardAt(0);let yaw=game_freecam_yaw(sight);
    if counter!=30 || approachTicks<500 || yaw || guardIndex || duelView<940 ||
       game_abs(game_x(a)-game_x(player))>50 || planarDistance(a,player)<bladeSpace-1 {return 58;}
    walkTicks(129,43);
    if counterBlocks!=1 || hp!=100 || tick-clashTime>21 || cutThreat() {return 59;}
    walkTicks(1,16);walkTicks(65,reachTicks-1);
    if extension!=reachTicks-1 || bladeTravel || bladeTarget>=0 || gripVoice {return 60;}
    walkTicks(65,1);
    if bladeTravel!=1 || bladeTarget!=0 || !gripVoice || load64(knifeMark+96)!=2 || cutThreat() {return 61;}
    look(13,0);walkTicks(65,14);fitField(0);
    if bladeTravel!=15 || distance(knifePoint,ripplePoint(knifeMark,0))>3 ||
       distance(knifePoint,knifeMark)<4 {return 62;}
    // A real turn breaks contact. It cannot bank progress for a
    // different target or carry a buzzing hilt across a miss.
    look(580,0);walkTicks(65,1);
    if gripVoice || bladeTravel || bladeTarget>=0 || breached {return 63;}
    walkTicks(65,18);
    if bladeTravel || !extension || cuts || breached || game_freecam_yaw(sight)==yaw {return 64;}
    return 0;
}
// Cutting across the right-hand duel used to pass the camera
// through the soldier's pack. Let him step aside without steering us.
fn checkSquadClearance(){
    resetGame(TITLE);beginDrill(lineDistance-21700);
    let i=0;
    while i<874 && counter<30 {walkTicks(1,1);i=i+1;}
    walkTicks(8,57);
    let start=alongRoad(player);let near=9999;
    let a=escortSuit(1);i=0;
    while i<110 {
        walkTicks(1,1);
        near=game_min(near,planarDistance(player,a));i=i+1;
    }
    if near<740 || near>900 || game_freecam_yaw(sight) || alongRoad(player)-start<2700 {return 70;}
    let pass=load64(escort(1)+120);let step=load64(a+24);
    toggleCraterView();walkTicks(2,54);toggleCraterView();
    if pass!=load64(escort(1)+120) || step!=load64(a+24) {return 71;}
    return 0;
}
fn checkOpening(){
    if flankBlocks<4 || steelImpact<0 || shoulderImpact<=steelImpact ||
       steelQuiet<6 || !steelLength || gripVoice {return 65;}
    let a=steelEnd(0);let b=steelEnd(1);
    if game_abs(distance(a,b)-steelLength)>4 || game_y(a)<terrainAt(game_x(a),game_z(a)) ||
       game_y(b)<terrainAt(game_x(b),game_z(b)) {return 66;}
    let guard=guardAt(breachIndex);
    if alongRoad(guard)>=alongRoad(player) || alongRoad(escortSuit(4))<=alongRoad(guard) ||
       load64(guardPoseAt(breachIndex)+168)!=load64(guard+48) {return 67;}
    // The squad's deflections are separate from the player's cuts.
    let j=0;let contacts=0;
    while j<hitSlots {
        let m=guardHit(j);
        if load64(m+88)==3 {
            if !load64(m+56) || distance(m,m+32)>348 {return 68;}
            contacts=contacts+1;
        }
        j=j+1;
    }
    if !contacts || cuts!=1 {return 69;}
    return 0;
}
// Beyond the old scene bounds and the articulated draw-slot limit,
// the rightmost company must still stop a shot, a charge and a quick
// cut. A patient thrust engages that same guard, even off the main road.
fn checkOuterFile(){
    resetGame(TITLE);beginDrill(lineDistance-10000);
    let at=alloc(24);let i=vanguard;
    while i<guardCount {
        let b=guardAt(i);
        game_vector(at,game_x(b),game_y(b)+1160,game_z(b)+1340);
        if !guardRay(at,0,0,-1000000,1820) || guardIndex!=i || guardDepth>=1340 {return 108;}
        i=i+1;
    }
    let id=companyStart(companies-1)+companyFiles-1;
    let a=guardAt(id);let x=game_x(a);let z=game_z(a)+8400;
    game_place(player,x,terrainAt(x,z),z);store64(player+48,1);
    game_freecam_set(sight,x,game_y(player)+1290,z,0,0);
    game_vector(at,x,game_y(a)+1160,game_z(a));
    pointAt(at);fire();
    if personalBlocks!=1 || guardIndex!=id || load64(guardHit(0)+56)!=id || shotKind!=PERSONAL {return 108;}
    walkTicks(33,302);walkTicks(0,27);
    pointAt(at);
    if nearestGuard!=id || game_abs(planarDistance(player,a)-bladeSpace)>5 || !sightGuard(1140) || guardIndex!=id {return 108;}
    walkTicks(64,2);walkTicks(0,45);
    if cuts!=1 || breached || load64(guardHit(1)+56)!=id {return 109;}
    walkTicks(64,108);
    if !breached || breachIndex!=id || !load64(a+56) || !steelLength || load64(guardAt(0)+56) {return 109;}
    return 0;
}
fn checkBlades(samples,bytes){
    if initBlades(samples,bytes-1) || !initBlades(samples,bytes) {return 38;}
    let draw=checkBladeDraw();if draw {return draw;}
    let route=checkWreckRoute();if route {return route;}
    let travel=checkTravel();if travel {return travel;}
    let march=checkMarch();if march {return march;}
    let flank=checkOuterFile();if flank {return flank;}
    resetGame(TITLE);
    if beginVanguard()!=LIVE || !inDrill() || escortCount!=6 || !marchAge {return 39;}
    walkTicks(0,320);
    if engagement || approachTicks || personalBlocks || !collapsed || launched {return 40;}
    toggleCraterView();walkTicks(33,134);toggleCraterView();
    if advanceDistance || engagement || marchAge!=321 {return 41;}
    walkTicks(1,151);
    if engagement || advanceDistance<3800 {return 42;}
    walkTicks(1,69);
    if engagement || fogLift<450 || fogLift>=1000 || approachTicks || personalBlocks {return 43;}
    let v=advanceDistance;togglePause();walkTicks(1,100);togglePause();
    if advanceDistance!=v || !onMarch() {return 44;}
    resetGame(TITLE);beginRidge();
    if advanceDistance!=summit-41000 || !screened(guardAt(0),2000) || !heldLine() {return 238;}
    let i=0;
    while i<1990 && !approachTicks {walkTicks(33,1);i=i+1;}
    if !approachTicks || fired || guardHitsCount() || !bladesOut() {return 45;}
    walkTicks(0,558);
    let result=checkWrist();if result {return result;}
    result=checkSword();if result {return result;}
    result=checkApproach();if result {return result;}
    result=checkSquadClearance();if result {return result;}
    // Restart at the rally point and run through parry, tap, controlled
    // thrust and debrief without setting any attack state by hand.
    resetGame(TITLE);beginVanguard();i=0;
    let motion=gr_zero(alloc(144),144);
    while i<6200 && state==LIVE {
        bladeDemoTick();i=i+1;
        if !breached {
            result=checkFooting(motion);if result {return result;}
        }
    }
    if load64(motion+8)<300 || load64(motion+16)<1 || !load64(motion+88) {return 211;}
    if state!=WON || !breached || !cuts || !counterBlocks || hp!=100 || !flankBlocks ||
       fired || personalBlocks || !load64(guardAt(breachIndex)+56) {return 48;}
    result=checkOpening();if result {return result;}
    beginPlay();
    if marchAge || engagement || approachTicks || bladeTravel || breached || personalBlocks || cuts ||
       counter || counterBlocks || guardIndex>=0 || escortCount || collapsed || flankBlocks ||
       extension || quickCut || guardReady || duelView || steelLength || gripVoice {return 49;}
    return 0;
}
