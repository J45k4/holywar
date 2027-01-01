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
// Exercise the actual squad through a start, acceleration, braking and
// halt. On the level approach a drawn blade should still allow an
// upright stride with the knees tracking under the hips.
fn checkTravel(){
    resetGame(TITLE);beginVanguard();
    if escortCount!=6 {return 212;}
    let joints=alloc(48);let i=0;
    while i<240 {
        let mask=1;
        if i>=65 && i<133 {mask=33;}
        if i>=197 {mask=0;}
        walkTicks(mask,1);
        let j=0;
        while j<escortCount {
            let a=escortSuit(j);let g=suitWalk(a);
            // A change of gait must never reset either boot mid-air.
            let l=pieceAt(a,4);let r=pieceAt(a,7);
            if distance(l,l+56)>320 || distance(r,r+56)>320 {return 196;}
            if (i>=35 && i<65) || (i>=100 && i<133) {
                if (load64(g+56)== -2)!=(mask==33) {return 197;}
                l=pieceAt(a,2);r=pieceAt(a,5);
                offsetPose(joints,l,l+24,0,220,0);
                if game_y(joints)-game_y(a)<900 {return 198;}
                offsetPose(joints,l,l+24,0,-220,0);
                offsetPose(joints+24,r,r+24,0,-220,0);
                if acrossRoad(joints+24)-acrossRoad(joints)>250 {return 199;}
            }
            j=j+1;
        }
        i=i+1;
    }
    // Sample one rifle stride on level ground. At full extension the
    // shoulder opposite the leading boot should be in front.
    let runner=trooper(0);let chest=pieceAt(runner,0);let sides=0;
    i=0;
    while i<40 {
        game_vector(runner,0,0,-36100-i*56);
        runningPose(runner,0,(i*56*175)%360000);
        let split=game_z(pieceAt(runner,7))-game_z(pieceAt(runner,4));
        if game_abs(split)>650 {
            turnVector(joints,chest+24,400,0,0,1);
            if split*game_z(joints)>=0 || game_y(suitWalk(runner)+320)<900 {return 200;}
            sides=sides|(1+(split>0));
        }
        i=i+1;
    }
    if sides!=3 {return 200;}
    // Let go of both keys at speed. Once the squad has braked, nobody
    // should kick off into an extra airborne stride at a standstill.
    resetGame(TITLE);beginVanguard();
    walkTicks(33,83);walkTicks(0,30);
    i=0;
    while i<escortCount {
        if load64(suitWalk(escortSuit(i))+56)== -2 {return 197;}
        i=i+1;
    }
    return 0;
}
// Sample the terrain between the real eye and a point on a guard. This
// would fail if a timer, fog change or spawn were doing the revealing.
fn screened(a,above){
    let x=game_x(sight);let y=game_y(sight);let z=game_z(sight);
    let dx=game_x(a)-x;let dy=game_y(a)+above-y;let dz=game_z(a)-z;
    let n=game_max(2,planarDistance(a,sight)/450);
    let k=1;
    while k<n {
        if terrainAt(x+k*dx/n,z+k*dz/n)>=y+k*dy/n {return 1;}
        k=k+1;
    }
    return 0;
}
fn heldLine(){
    let i=0;
    while i<guardCount {
        let a=guardAt(i);let u=load64(a+24);let v=lineFront+load64(a+32);
        if game_x(a)!=roadX(u,v) || game_z(a)!=roadZ(u,v) ||
           game_y(a)!=terrainAt(game_x(a),game_z(a)) {return 0;}
        i=i+1;
    }
    return 1;
}
// This breakup leaves a transport section rolling across the old route
// at 24.5 m. A small deflection there carries a straight run past the
// commander's shoulder. Test the actual turn, then use no aim correction.
fn checkWreckRoute(){
    if !stageWreck(49123,demoIgnition()-bladeLead) {return 241;}
    trackCollapse=1;
    let i=0;
    while i<bladeLead+marchStart {bladeDemoTick();i=i+1;}
    if !onMarch() || !lostShips || !heldLine() {return 242;}
    setInput(33);i=0;
    while i<5600 && !counter {
        simulate();i=i+1;
        if game_abs(acrossRoad(player))>50 {return 243;}
    }
    if !counter || hp!=100 || !heldLine() || advanceDistance<lineDistance-cutRange-2 {return 244;}
    return 0;
}
// The ridge opens onto a field, including beyond the outside companies.
// Test the whole width and the rear skyline, not just the centre path.
fn openPlain(){
    if guardCount!=3125 || companyX(companies-1)-companyX(0)<300000 {return 0;}
    let v=lineDistance-74000;
    while v<=lineDistance+148000 {
        let u= -196000;
        while u<=196000 {
            let y=terrainAt(roadX(u,v),roadZ(u,v));
            if y<0 || y>1110 {return 0;}
            u=u+4000;
        }
        v=v+4000;
    }
    return 1;
}
fn checkMarch(){
    resetGame(TITLE);beginVanguard();
    let result=checkGuides();if result {return result;}
    let a=escortSuit(0);let b=escortSuit(1);
    let at=alloc(72);gr_copy(at,a,24);gr_copy(at+24,b,24);gr_copy(at+48,guardAt(0),24);
    if planarDistance(player,guardAt(0))<500000 || !heldLine() {return 218;}
    if !openPlain() {return 107;}
    walkTicks(8,57);walkTicks(0,26);
    if acrossRoad(player)<1300 || distance(at,a)>4 || distance(at+24,b)>4 || engagement {return 214;}
    walkTicks(4,57);walkTicks(0,26);
    walkTicks(1,97);walkTicks(0,92);
    if alongRoad(a)-alongRoad(at)<2200 || alongRoad(b)-alongRoad(at+24)<2200 {return 215;}
    gr_copy(at,a,24);gr_copy(at+24,b,24);
    walkTicks(2,72);walkTicks(0,36);
    if distance(at,a)>4 || distance(at+24,b)>4 || engagement {return 216;}
    // Traverse the old map edge and several rises and dips. The height
    // under the boots must track the actual ground on both slopes.
    let j=0;let climbing=0;let descent=0;
    while advanceDistance<summit-14600 && j<5000 {
        let v=alongRoad(a);let w=alongRoad(b);let y=game_y(player);
        walkTicks(33,1);j=j+1;
        if alongRoad(a)<v-3 || alongRoad(b)<w-3 ||
           game_abs(acrossRoad(a)-fileLane(0))>18 || game_abs(acrossRoad(b)-fileLane(1))>18 {return 217;}
        if !game_grounded(player) || game_y(player)!=terrainAt(game_x(player),game_z(player)) ||
           game_y(a)!=terrainAt(game_x(a),game_z(a)) || game_abs(game_y(player)-y)>75 {return 234;}
        climbing=climbing+game_max(0,game_y(player)-y);
        descent=descent+game_max(0,y-game_y(player));
    }
    walkTicks(0,20);
    if j>=5000 || climbing<15000 || descent<5000 || game_y(player)<9000 || engagement {return 235;}
    j=0;
    while j<guardCount {
        let top=2000;
        if j>=vanguard && standardBearer(j) {top=6500;}
        if !screened(guardAt(j),top) {return 236;}
        j=j+1;
    }
    walkTicks(33,185);walkTicks(0,620);
    if !heldLine() || distance(guardAt(0),at+48) || engagement || approachTicks || hp!=100 {return 219;}
    j=0;
    while j<guardCount {
        if screened(guardAt(j),1220) {return 237;}
        j=j+1;
    }
    // Cross the open plain, then halt short of sword reach. The army
    // stays in place even after the entire approach would have elapsed.
    j=0;
    while !approachTicks && j<1550 {walkTicks(33,1);j=j+1;}
    walkTicks(0,700);
    if fired || guardHitsCount() || !approachTicks || !engagement || !heldLine() || counter {return 220;}
    if distance(at+48,guardAt(0)) || planarDistance(guardAt(0),a)<9000 {return 221;}
    walkTicks(1,542);
    if !counter || !heldLine() || distance(at+48,guardAt(0)) || fired {return 222;}
    return 0;
}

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
    if !bladesOut() || planarDistance(a,player)<500000 || lineFront!=lineDistance || fogLift<300 {return 223;}
    walkTicks(128,9);
    if raised!=1000 || ADS || fired || guardHitsCount() {return 224;}
    walkTicks(0,10);walkTicks(64,15);
    if raised || extension!=5 || bladeTravel || fired || ammo!=30 {return 225;}
    walkTicks(0,16);
    if !bladeWait || extension || cuts || fired {return 226;}
    ammo=0;walkTicks(256|64,140);
    if ammo || refill || fired || distance(lead,a) || engagement || advanceDistance {return 227;}
    walkTicks(1,269);walkTicks(0,350);
    if engagement || approachTicks || distance(lead,a) || guardHitsCount() || !bladesOut() {return 228;}

    // A ballistic ray must still deflect from a personal shield even
    // though normal player controls can no longer fire in this phase.
    resetGame(TITLE);beginDrill(lineDistance-14000);
    game_vector(lead,game_x(a),game_y(a)+1140,game_z(a));pointAt(lead);fire();
    if shotKind!=PERSONAL || guardIndex || personalBlocks!=1 || engagement ||
       traceDepth<13000 || traceDepth>=14000 {return 229;}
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
    if !screened(a,2000) || fired || advanceDistance || game_y(player)!=y ||
       game_y(sight)-y>1710 || game_y(sight)-y<1400 {return 232;}
    return 0;
}

// Follow the real march and sparring replay at 60 Hz. Measure the
// world-space boot from the rendered rigid piece, not the IK target.
fn checkFooting(track){
    let a=escortSuit(0);let g=suitWalk(a);
    let at=track+96;let prev=track+24;
    let side= -load64(g+32);let joint=4;
    let running=load64(g+56)== -2;let phase=load64(g+40);
    if running {side= -1;if phase>=180000 {side=1;}}
    if side>0 {joint=7;}
    let foot=pieceAt(a,joint);let sole=boot(g,side);
    if running && phase%180000>=86000 {
        // Both soles leave the ground during the flight part of a run.
        store64(track,0);
    }else{
        // During the roll at least one end, heel or toe, is in contact
        // with the slope. The planted footprint cannot slide in XZ.
        offsetPose(at,foot,foot+24,0,-84,132);
        let heel=game_y(at)-terrainAt(game_x(at),game_z(at));
        offsetPose(at,foot,foot+24,0,-84,-123);
        let toe=game_y(at)-terrainAt(game_x(at),game_z(at));
        if game_abs(game_min(heel,toe))>10 {return 201;}
        if load64(track)==side && planarDistance(sole,prev)>9 {return 203;}
        store64(track,side);gr_copy(prev,sole,24);
    }
    if distance(pieceAt(a,4),pieceAt(a,7))<140 {return 202;}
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
