// Follow every manifest through an uninterrupted landing without combat.
// No actor may leave through a closed door or follow a departing ship.
fn checkPassengers(){
    resetRange();resetFleet();
    let local=alloc(24);
    let i=0;
    while i<shipCount {
        let s=lander(i);let j=0;
        if seatsAboard(i)!=crewCount || (i<6 && gateOpen(i)) {return 65;}
        while j<crewCount {
            let a=passenger(i,j);
            deckRelative(local,s,a);
            if game_abs(game_x(local)+seatX(j))>3 || game_abs(game_y(local)-180)>3 ||
               game_abs(game_z(local)-seatZ(j))>3 {return 66;}
            deckRelative(local,s,pieceAt(a,4));
            if game_abs(game_y(local)-264)>6 {return 67;}
            j=j+1;
        }
        i=i+1;
    }
    while tick<860 {
        tick=tick+1;advanceFleet();stepPassengers();
        i=0;
        while i<shipCount {
            let s=lander(i);let j=0;
            while j<crewCount {
                let r=seat(i,j);let a=passenger(i,j);
                if load64(r)==ON_DECK {
                    deckRelative(local,s,a);
                    if game_abs(game_x(local))>1140 || game_abs(game_z(local)-load64(r+8))>4 ||
                       game_abs(game_y(local)-sillHeight(load64(r+8)))>5 {return 68;}
                }else if load64(r+16)==tick {
                    deckRelative(local,s,a);
                    if gateOpen(i)!=1000 || game_z(local)<5316 || game_z(local)>5400 ||
                       game_abs(game_x(local))>544 || j>=6 || (j>=2 && load64(seat(i,j-2))!=DEPLOYED) {return 69;}
                }
                j=j+1;
            }
            i=i+1;
        }
    }
    if thrown || disembarked!=42 || carriedFaults || game_y(lander(6))<100000 {return 70;}
    i=0;
    while i<shipCount {
        if seatsAboard(i)!=2 || game_y(passenger(i,0))>1000 {return 71;}
        i=i+1;
    }
    // The aft opening works from the ground on a rotated, remote ship.
    let s=lander(2);
    offsetPose(player,s,s+24,0,0,4890);avoidLanders();
    if walkingDeck!=2 || game_abs(deckFloor-game_y(s)-69)>2 {return 72;}
    offsetPose(player,s,s+24,0,180,-3380);avoidLanders();
    deckRelative(local,s,player);
    if walkingDeck!=2 || game_abs(game_z(local)+3100)>4 || deckFloor!=game_y(s)+180 {return 73;}
    // A real contact after deployment must only eject the two guards.
    let a=passenger(2,0);gr_copy(local,a,24);
    damageHull(2,0,s,100,2,7);
    if thrown!=2 || seatsAboard(2) || walkingDeck!= -1 || load64(seat(2,6))!=THROWN ||
       load64(seat(2,7))!=THROWN || load64(seat(2,0))!=DEPLOYED || distance(local,a) {return 74;}
    // Let a guard settle on the plain. A distant crater leaves him at
    // rest. Removing the supporting ground must restart the same bodies.
    let guard=passenger(2,7);let record=seat(2,7);let world=load64(record+88);
    i=0;
    while i<600 && load64(guard+48)<restTicks {
        i=i+1;tick=tick+1;stepThrown(2,7,guard,record);
    }
    disturbPieces(lander(3),2200);
    if carriedFaults || load64(guard+48)<restTicks {return 78;}
    let y=game_y(guard);
    game_vector(local,game_x(guard),0,game_z(guard));
    if !crater(game_x(local),game_z(local),2300,1280) {return 79;}
    disturbPieces(local,2300);
    if load64(guard+48) || world!=load64(record+88) {return 80;}
    i=0;
    while i<46 {i=i+1;tick=tick+1;stepThrown(2,7,guard,record);}
    if game_y(guard)>y-630 || carriedFaults {return 81;}
    // Trace an actual rifle shot from the rear and side of a different
    // slanted hull. A closed hatch and the side armour protect the team.
    resetRange();resetFleet();
    tick=140;placeFleet(tick);stepPassengers();
    let target=pieceAt(passenger(2,0),0);
    offsetPose(sight,s,s+24,0,1400,8000);pointAt(target);fire();
    if shotKind!=1 || unitHits || gateOpen(2) {return 75;}
    tick=188;placeFleet(tick);stepPassengers();
    offsetPose(sight,s,s+24,4200,1400,3000);pointAt(target);fire();
    if shotKind!=1 || unitHits || gateOpen(2)!=1000 {return 76;}
    offsetPose(sight,s,s+24,0,1400,8000);pointAt(target);fire();
    if shotKind!=5 || passengerHits!=1 || !down(passenger(2,0)) || seatsAboard(2)!=7 {return 77;}
    return checkCrewCapacity();
}

// Hit each vest in place so every ground and passenger suit needs its
// own 14 bodies at once. The shared arena must survive a fresh deployment.
fn checkCrewCapacity(){
    resetRange();resetFleet();
    let from=alloc(48);let to=from+24;let w=debrisWorld;let i=0;
    while i<combatants() {
        let a=trooper(i);let chest=pieceAt(a,0);
        game_vector(from,game_x(chest),game_y(chest),game_z(chest)+20);
        game_vector(to,game_x(chest),game_y(chest),game_z(chest)-20);
        if !hitTrooper(from,to,0) || !down(a) || load64(a+40)!=1+i*kitParts {return 82;}
        i=i+1;
    }
    if unitHits!=68 || passengerHits!=56 || load64(w+16)!=952 {return 83;}
    stepPieces();
    if debrisFaults || load64(w+192) {return 84;}
    resetRange();resetFleet();
    if w!=debrisWorld || unitHits || passengerHits || load64(w+16) {return 85;}
    i=0;
    while i<shipCount {
        if seatsAboard(i)!=crewCount {return 86;}
        i=i+1;
    }
    return 0;
}
