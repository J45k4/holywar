// Eight suit records per transport, after the twelve infantry already on the
// ground. A soldier keeps the same joints, hit boxes and identity from the
// pressure bay, across the ramp and onto the battlefield.
import "ejection.flex";
global manifests=0;
global liftoff=140;
global walkingDeck= -1;
global deckFloor=0;
global disembarked=0;
global thrown=0;
global passengerHits=0;
global carriedFaults=0;
global ON_DECK=0;
global DEPLOYED=1;
global THROWN=2;
global FALLEN=4;
global cabinLosses=0;
fn suitCount(){return unitCount+shipCount*crewCount;}
fn combatants(){return unitCount+airActive*shipCount*crewCount;}
fn passenger(i,j){return trooper(unitCount+i*crewCount+j);}
// Per seat: phase, local depth, departure tick, fixed landing pose (56),
// previous heading and either the stationary stance height or the ejected
// body's physics handle. A casualty uses the pose slot for its first
// rigid body, the heading for the struck part and the handle for the
// shared deck world. A deployed team never follows its empty ship.
fn manifestBytes(){return 96;}
fn manifestAt(id){return manifests+id*manifestBytes();}
fn seat(i,j){return manifestAt(i*crewCount+j);}
fn seatsAboard(i){
    let j=0;let count=0;
    while j<crewCount {
        if load64(seat(i,j))==ON_DECK && !down(passenger(i,j)) {count=count+1;}
        j=j+1;
    }
    return count;
}
fn gateOpen(i){
    let t=tick;
    // Freeze the mechanism to its last real position on loss of power.
    if shipLost(i) {t=load64(airframeState(i)+120);}
    if i==shipCount-1 {
        if t<0 {return easeFlight(t+exitTick-hatchRelease-12,54);}
        return 1000-easeFlight(t-liftoff+34,30);
    }
    return easeFlight(t-load64(lander(i)+64)-9,39);
}
fn sillHeight(z){return game_clamp(5320-z,0,1120)*180/1120;}
fn syncPoseHistory(a){
    let k=0;
    while k<kitParts {
        let p=pieceAt(a,k);gr_copy(p+56,p,56);k=k+1;
    }
}
fn resetPassengers(){
    let n=shipCount*crewCount;
    if !manifests {manifests=alloc(n*manifestBytes());initEjection();}
    resetDeckFalls();
    gr_zero(manifests,n*manifestBytes());gr_zero(trooper(unitCount),suitBytes()*n);
    let i=0;
    while i<shipCount {
        let j=0;
        while j<crewCount {
            let a=passenger(i,j);
            store64(a+104,-1000);
            store64(seat(i,j)+8,seatZ(j));
            let s=lander(i);
            offsetPose(a,s,s+24,-seatX(j),180,seatZ(j));
            braceAt(a,j,0,0,0,0,0,s);
            syncPoseHistory(a);
            j=j+1;
        }
        i=i+1;
    }
}
// Blend from the actual previous deck or running pose during a change
// of gait. Translate it by the same root travel to keep up with the ship.
fn changeGait(a,dx,dy,dz,age){
    let t=game_min(1000,118+age*102);
    let j=0;
    while j<kitParts {
        let p=pieceAt(a,j);let prev=p+56;
        game_vector(p,gaitMix(game_x(prev)-dx,game_x(p),t),
                    gaitMix(game_y(prev)-dy,game_y(p),t),gaitMix(game_z(prev)-dz,game_z(p),t));
        loosen(p+24,prev+24,t);j=j+1;
    }
}
// The last few metres at the pad are a walk. Step through the turn
// into overwatch instead of freezing mid-run and snapping both boots.
fn coverPad(a,j,angle,turn,height){
    let g=suitWalk(a);
    let contact=strideFeet(g,a,angle,j,1000,-1,167,159);
    let balance=load64(g+168);
    let pace=game_min(1000,load64(g+160)*48);
    let hip=poseScratch+128;let shoulder=hip+24;let neck=shoulder+24;
    let h=poseScratch;let spine=h+32;let head=spine+32;let tmp=head+32;
    axisQ(h,1,angle);
    let pelvis=placePelvis(g,-1,balance/28,height+pace*load64(g+344)/41000,0);
    offsetPose(hip,a,h,game_x(pelvis),game_y(pelvis),game_z(pelvis));
    composeQ(spine,h,axisQ(tmp,0,-6820-pace*3));
    composeQ(spine,spine,axisQ(tmp,1,turn/6-load64(g+184)*pace*5/1000));
    attachPiece(a,0,hip,spine,0,980,0);attachPiece(a,13,hip,spine,0,980,0);
    offsetPose(neck,hip,spine,0,549,-14);
    composeQ(head,h,axisQ(tmp,1,turn/3));
    attachPiece(a,1,neck,head,0,1529,-14);
    offsetPose(shoulder,hip,spine,0,410,0);
    carryRifle(a,shoulder,spine,8950-pace*26,pace*13,pace*5,42-pace/19,0,0);
    rifleArms(a,shoulder,spine,416);
    walkLeg(a,g,-1,hip,h);walkLeg(a,g,1,hip,h);
    if contact {wetStep(a,g+128);}
}
// The rear pair hold the bay. The other three pairs turn into two lanes,
// accelerate down the central track and split beyond the end of the ramp.
fn marchPassenger(i,j,a,r,elapsed){
    let s=lander(i);let side=1-2*(j%2);let row=j/2;
    let step=68+(i*7+j*3)%6;
    let distanceRun=step*elapsed;
    let z=seatZ(j)+distanceRun;
    let dx=game_x(a);let dy=game_y(a);let dz=game_z(a);
    if load64(r)==ON_DECK {
        let join=easeFlight(distanceRun,1080);
        let x= -seatX(j)+(side*539+seatX(j))*join/1000;
        store64(r+8,z);
        offsetPose(a,s,s+24,x,sillHeight(z),z);
        if z>=5320 {
            store64(r,DEPLOYED);store64(r+16,tick);gr_copy(r+24,s,56);
            disembarked=disembarked+1;
        }
    }else{
        // Split into cover lanes to the sides of each landing pad. Ease
        // into the turn so nobody cuts through the engines or the ramp.
        let run=z-5320;
        let across=game_min(10300+row*2560,game_max(0,run-1800));
        if run<3600 {across=run*run/7200;}
        let along=game_min(run,3600)+game_clamp(run-3600,0,15000)/3;
        if i==shipCount-1 {
            across=game_min(across,6440+row*2740);
            along=game_min(run,25800+row*4550);
        }
        let x=side*(539+across);
        offsetPose(a,r+24,r+48,x,0,5320+along);
        store64(a+8,terrainAt(game_x(a),game_z(a)));
    }
    dx=dx-game_x(a);dz=dz-game_z(a);
    let strideLength=fixed3_root(dx*dx+dz*dz);
    let facing=load64(r+80);
    let aim=fixed3_atan2_mdeg(game_x(a)-spireX,game_z(a)-spireZ);
    if strideLength>2 {aim=fixed3_atan2_mdeg(dx,dz);}
    if elapsed==1 {facing=aim;}
    let turn=shortTurn(aim-facing);
    if strideLength>2 || game_abs(turn)>1700 {
        facing=facing+game_clamp(turn,-4650,4650);
    }
    if strideLength>39 || load64(r)==ON_DECK {
        let before=load64(a+24);
        if elapsed==1 {before=j%2*180000+j*3720;}
        let phase=(before+strideLength*175)%360000;
        store64(a+24,phase);runningPose(a,facing,phase);
        store64(r+88,0);
        if elapsed<9 {changeGait(a,dx,dy-game_y(a),dz,elapsed);}
    }else{
        let height=913+fixed3_sin(tick*391+j*46108)/135000;
        let previous=load64(r+88);let g=suitWalk(a);
        // Keep the solver awake through the final transfer of weight.
        if !dx && !dz && dy==game_y(a) && facing==load64(r+80) && game_abs(previous)==height &&
           !load64(g+40) && !load64(g+160) && tick-load64(g+152)>12 {
            if previous>0 {syncPoseHistory(a);store64(r+88,-height);}
            return 0;
        }
        let settle=game_abs(previous);
        if settle<9 {store64(r+88,settle+1);}else {store64(r+88,height);}
        coverPad(a,j,facing,game_clamp(turn,-41000,41000),height);
        if settle<9 {changeGait(a,dx,dy-game_y(a),dz,settle+1);}
    }
    if load64(a+104)==tick && load64(r)==DEPLOYED && distance(listenerPoint(),a)<14000 {
        worldSound(4,a+80,114,887+(j*73+i*19)%215);
    }
    store64(r+80,(facing+360000)%360000);
}
fn stepPassengers(){
    if !airActive {return 0;}
    let i=0;
    while i<shipCount {
        let s=lander(i);let frameState=airframeState(i);
        let own=i==shipCount-1;
        let time=tick-load64(s+64);
        let signal=easeFlight(time+24,68);
        let hit=game_max(0,1000-(tick-load64(frameState+64))*59);
        if time>=0 {hit=game_max(hit,1000-time*48);}
        // The locking motor travels with the actual aft door.
        if hullEmitter && !shipLost(i) && ((!own && time==9) || (own && tick==liftoff-34)) {
            offsetPose(hullEmitter,s,s+24,0,1240,4200);
            worldSound(22,hullEmitter,594,1110+i*22);
        }
        if cabinLosses {stepDeckFalls(i);}
        let clock=tick+exitTick+i*57;
        if own {
            time=tick+48;clock=tick+exitTick;signal=easeFlight(clock-touchdown,80);
            if clock>=433 && clock<touchdown {hit=game_max(hit,733-(clock-433)*45);}
        }
        let j=0;
        while j<crewCount {
            let a=passenger(i,j);let r=seat(i,j);let status=load64(r);
            let elapsed=time-48-5*j;
            if !down(a) {
                if status==FALLEN {stepFallen(i,j,a,r);}
                else if status==THROWN {stepThrown(i,j,a,r);}
                else if status==DEPLOYED || (elapsed>0 && j<6) {
                    if elapsed==1 && cabinLosses {wakeDeck(i);}
                    if !marchEscort(unitCount+i*crewCount+j,a) {marchPassenger(i,j,a,r,elapsed);}
                }else{
                    offsetPose(a,s,s+24,-seatX(j),180,seatZ(j));
                    braceAt(a,j,clock,hit,0,-hit/24,signal,s);
                    // The preceding pose can come from the local cabin or
                    // a skipped flight. Start the same world sweep either way.
                    if own && !tick {syncPoseHistory(a);}
                }
            }
            j=j+1;
        }
        i=i+1;
    }
}
