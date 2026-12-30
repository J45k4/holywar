// A ship frame contains the deck origin, a unit rotation and the thrust
// in thousandths. Both the hardpoints and the visible hull use that frame.
global ships=0;
global shipCount=7;
global airActive=0;
global landingGear=0;
global drives=0;
fn lander(i){return ships+i*72;}
fn deckRelative(out,s,point){
    return turnVector(out,s+24,game_x(point)-game_x(s),game_y(point)-game_y(s),game_z(point)-game_z(s),-1);
}
fn landed(i){return tick>=load64(lander(i)+64);}
fn exteriorVisible(){return !aboard || door || breachCount(shipCount-1);}
fn fleetSize(){if !airActive || !exteriorVisible() {return 0;}return shipCount-aboard;}

fn flyShip(i,when,arrival,fromX,high,fromZ,padX,padZ,yaw){
    if hullRegistered(i) {return 0;}
    let s=lander(i);
    let left=game_max(0,arrival-when);
    let ease=left*left*1000000/(arrival*arrival);
    let x=padX+(fromX-padX)*ease/1000000;
    let h=high*ease/1000000;
    let z=padZ+(fromZ-padZ)*ease/1000000;
    let side=2*(i%2)-1;
    let brake=easeFlight(left,130);
    let thrust=700+(1000-brake)*3/10;
    thrust=thrust*(1000-easeFlight(when-arrival,71))/1000;
    let bank=(side*5600+fixed3_sin(when*1210+i*71400)/320)*brake/1000;
    let turn=side*(13600+fixed3_cos(when*795)/180)*brake/1000;
    let pitch=5200*brake/1000-easeFlight(left-94,165)*8;
    game_vector(s,x,h+terrainAt(padX,padZ),z);
    axisQ(s+24,1,yaw+turn);
    composeQ(s+24,s+24,axisQ(poseScratch,0,pitch));
    composeQ(s+24,s+24,axisQ(poseScratch,2,bank));
    store64(s+56,thrust);store64(s+64,arrival);
    if when==arrival && hullEmitter {worldSound(21,s,460,860+i*26);}
}
fn placeFleet(when){
    // Touch down in pairs, from the far shore of the plain to the flanks.
    flyShip(0,when,329,-25800,21200,18900,-29400,2600,-55600);
    flyShip(1,when,268,27400,15400,13300,32400,-4500,73100);
    flyShip(2,when,140,-31600,8400,-26800,-24100,-36900,-102700);
    flyShip(3,when,187,37200,10500,-26900,25500,-42600,103400);
    flyShip(4,when,566,-59600,82700,38800,-49300,5700,-74600);
    flyShip(5,when,702,62400,113000,41200,46900,19500,74500);
    // The ship we just left lifts off behind us. Its inside is rendered
    // separately until the player clears the ramp, so it cannot hide the exit.
    if hullRegistered(6) {return 0;}
    let own=lander(6);let t=game_clamp(when-liftoff,0,320);
    game_vector(own,0,approachHeight(when)+t*t*2,64500+t*t/2);
    store64(own+64,touchdown-exitTick);
    axisQ(own+24,1,180000);
    composeQ(own+24,own+24,axisQ(poseScratch,0,-5800*easeFlight(t,112)/1000));
    store64(own+56,(220+780*easeFlight(when-liftoff+44,72)/1000)*(1000-easeFlight(t-185,115))/1000);
}
fn resetFleet(){
    if !ships {ships=alloc(shipCount*72);landingGear=alloc(24);}
    airActive=1;gr_zero(ships,shipCount*72);
    liftoff=140;walkingDeck= -1;
    placeFleet(0);
    saveFleet();resetPassengers();
}
fn saveFleet(){
    let i=0;
    while i<shipCount {gr_copy(airframeState(i),lander(i),56);i=i+1;}
}
fn advanceFleet(){
    if airActive {saveFleet();placeFleet(tick);}
}
fn initDrives(){
    drives=alloc(shipCount*8);
    let i=0;
    while i<shipCount {
        let drive=sa_emitter(mixer,load64(clips+19*8),lander(i),125,850+i*54,3);
        store64(drives+i*8,drive);
        i=i+1;
    }
}
fn updateDrives(){
    if !drives || silent || state!=LIVE {return 0;}
    // Renew short periods of thrust. Propagation and the tail both survive
    // touchdown without restarting the underlying loop on each update.
    if aboard && flight<touchdown {return 0;}
    let i=(tick+341)%11;
    if i<shipCount-aboard && !shipLost(i) {
        let s=lander(i);let thrust=load64(s+56);
        if thrust>50 && distance(s,sight)<123000 {
            let drive=load64(drives+i*8);
            store64(drive+24,thrust*137/1000);store64(drive+32,713+i*51+thrust/5);
            sa_emit_for(drive,240,240);
        }
    }
}
// One stepped outline for the fuselage and both pods. Testing overlapping
// boxes separately could push a player back into the seam between them.
fn stopAtHull(i,s){
    let p=landingGear;
    turnVector(p,s+24,game_x(player)-game_x(s),game_y(player)+780-game_y(s),game_z(player)-game_z(s),-1);
    let x=game_abs(game_x(p));let z=game_z(p);
    // Enter only through the opening, from the rear. Once the boots
    // cross the sill the player is constrained to the deck and aisle.
    let gap=gateOpen(i)*1180/1000-300;
    if walkingDeck==i && (z>5320 || (z>4610 && x>900)) {walkingDeck= -1;}
    if walkingDeck==i || (landed(i) && z>=4200 && z<=5320 && x<=gap && game_y(p)<=1310) {
        walkingDeck=i;
        if i==shipCount-1 {liftoff=game_max(liftoff,tick+48);}
        let width=960;
        if z>3640 {width=game_min(width,game_max(0,gap));}
        let dx=game_clamp(game_x(p),-width,width)-game_x(p);
        let dz=game_max(-3100-z,0);
        turnVector(p,s+24,dx,0,dz,1);
        store64(player,game_x(player)+game_x(p));
        store64(player+16,game_z(player)+game_z(p));
        deckFloor=game_y(s)+sillHeight(z);
        let ceiling=game_y(s)+710;
        if z>3520 {ceiling=game_y(s)+475;}
        if game_y(player)>ceiling {store64(player+8,ceiling);store64(player+40,0);}
        return 0;
    }
    let wings=game_y(s)<game_y(player)+1170;
    let width=2850;let front= -7910;let rear=4480;
    if wings && z> -4250 {width=6900;}
    if wings && x>=2850 {front= -4250;}
    if x>=width || z<=front || z>=rear {return 0;}
    let dx=width-x;let dz=0;
    if z-front<dx {dx=0;dz=front-z;}
    if rear-z<dx-dz {dx=0;dz=rear-z;}
    if wings && x<2850 && z> -4250 {
        let a=2850-x;let b= -4250-z;
        if a*a+b*b<dx*dx+dz*dz {dx=a;dz=b;}
    }
    if game_x(p)<0 {dx= -dx;}
    turnVector(p,s+24,dx,0,dz,1);
    store64(player,game_x(player)+game_x(p));
    store64(player+16,game_z(player)+game_z(p));
}
fn avoidLanders(){
    if !airActive {return 0;}
    let i=0;
    while i<shipCount {
        let s=lander(i);
        if shipLost(i) {avoidDebris(i);}
        else if game_y(s)<game_y(player)+1850 && game_abs(game_x(s)-game_x(player))<11000 &&
           game_abs(game_z(s)-game_z(player))<11000 {
            stopAtHull(i,s);
        }
        i=i+1;
    }
}
