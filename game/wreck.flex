// The hull and moving guns share a Y-up Flexscript rigid body world.
// Each body has a convex polygon mesh instead of an enclosing box.
import "fracture.flex";
import "wreck_contact.flex";
import "wreck_mud.flex";
import "wreck_steps.flex";

global sectionWorld=0;
global wreckWorld=0;
// The spire keeps IDs 0..79 for its random cuts. Aircraft occupy the
// following slots even if they fell before the charge was planted.
global rigidCount=0;
global rigidRest=0;
global wreckCount=0;
global wreckLaunched=0;
global wreckVersion=0;
global wreckFaults=0;
global wreckTouchdowns=0;
global wreckCollisions=0;
global wreckRest=0;
global wreckPeak=0;
global wreckAudioTick= -10;
global wreckMarks=0;
global wreckHits=0;
global markLimit=96;
global wreckOrder=0;
global wreckCapacity=2048;

fn rigidId(n){
    if n<wreckCount {return n;}
    return wreckLimit+n-wreckCount;
}
fn section(i){return destruction_state(sectionWorld,i);}
fn wreckBody(i){return ph_body(wreckWorld,i+1);}
fn wreckPoint(i,j){return destruction_world_point(sectionWorld,i,j);}
fn wreckPlane(i,j){return destruction_world_plane(sectionWorld,i,j);}
// Impact XYZ, tick, strength, radius, depth, XZ furrow and energy in J.
fn impactMark(i){return wreckMarks+(i%markLimit)*destruction_impact_bytes();}
fn initWreck(){
    if !sectionWorld {
        sectionWorld=destruction_world(wreckLimit+shipCount*airParts,wreckCapacity,battlefield);
        wreckWorld=destruction_physics(sectionWorld);
        wreckOrder=destruction_order(sectionWorld);
        wreckMarks=alloc(markLimit*destruction_impact_bytes());
    }else {destruction_reset(sectionWorld);}
    rigidCount=0;rigidRest=0;resetAirframes();
    gr_zero(wreckMarks,markLimit*destruction_impact_bytes());
    cutReady=0;cutFault=0;hullPieces=0;
    wreckCount=0;wreckLaunched=0;wreckFaults=0;wreckRest=0;wreckPeak=0;
    wreckTouchdowns=0;wreckCollisions=0;wreckHits=0;wreckAudioTick= -10;
}
fn readWreck(i){return destruction_pose(wreckWorld,i+1,cell(i),section(i));}
// Bulk mass assumes a hollow machine. The solid guns are much denser.
fn sectionMass(i){
    if i>=wreckLimit {return load64(airBox((i-wreckLimit)%airParts)+48);}
    if i>=hullPieces {return 568;}
    return game_max(3,destruction_volume6(cell(i))/100000000);
}
fn addSection(i){
    let id=destruction_body(wreckWorld,cell(i),spireX,altitude,spireZ,sectionMass(i));
    if id!=i+1 {return 0;}
    let s=section(i);
    store64(s+64,-1);store64(s+72,-100);store64(wreckOrder+i*8,i);
    store64(s+272,1);
    return readWreck(i) && cacheWreck(i);
}
fn ejectWreck(i){
    let p=cell(i);let centre=destruction_center(p);let kg=sectionMass(i);
    // Impulse comes from below. The base takes the strongest lift and
    // an off-centre plant biases the plume away from the charge.
    let offX=game_x(charge)-spireX;let offZ=game_z(charge)-spireZ;
    let dx=game_x(centre)-offX/4;let dz=game_z(centre)-offZ/4;
    let d=game_max(700,fixed3_root(dx*dx+dz*dz));
    // Give the widening column room to vent. The larger the cross
    // section, the farther each plate travels outwards during the rise.
    let spread=1800+fractureRand(3950)+d+hullRadius/2+1700000/(450+kg);
    let tangent=fractureRand(3601)-1800;
    let vy=5000+(hullTop-game_y(centre))*6100/hullTop+fractureRand(5601);
    let gap=game_max(1,altitude-game_y(charge));
    let vx=(dx*spread+dz*tangent)/d-vy*offX/(gap*3)+driftX*60;
    let vz=(dz*spread-dx*tangent)/d-vy*offZ/(gap*3)+driftZ*60;
    let reach=game_clamp(destruction_radius(p)/13,28,410);
    destruction_impulse(wreckWorld,i+1,fractureRand(2*reach)-reach,-fractureRand(reach),fractureRand(2*reach)-reach,
        vx*kg,(vy+driftY*60)*kg,vz*kg);
    store64(section(i)+272,0);
    wreckLaunched=wreckLaunched+1;
}
// Each cut polygon receives its impulse once, as the front crosses its
// original lower edge. Contacts can transmit force into the upper stack
// before the front itself gets there.
fn liftSections(front){
    let i=0;
    while i<wreckCount {
        let low=game_max(0,load64(cell(i)+32));
        if low<=front && low>front-ruptureStep {ejectWreck(i);}
        i=i+1;
    }
}
fn splitSpire(){
    while !cutReady && !cutFault {prepareHull();}
    if cutFault {wreckFaults=wreckFaults+1;return 0;}
    let i=0;
    while i<5 {
        severMount(cell(hullPieces+i),i);
        if cutFault {wreckFaults=wreckFaults+1;return 0;}
        i=i+1;
    }
    let w=wreckWorld;
    // Fill the reserved IDs. Keep all existing crashes, their poses
    // and their contact data alive through the spire's breakup.
    let used=load64(w+8);store64(w+8,1);
    i=0;
    while i<hullPieces+5 {
        if !addSection(i) {store64(w+8,used);wreckFaults=wreckFaults+1;return 0;}
        i=i+1;
    }
    store64(w+8,game_max(used,load64(w+8)));
    wreckCount=hullPieces+5;
    rigidCount=wreckCount+airBodies;
    i=0;while i<rigidCount {store64(wreckOrder+i*8,rigidId(i));i=i+1;}
    // Register the landed ships as intact, supported colliders. A
    // sufficiently hard contact releases them into this same world.
    if airActive {registerLanded();}
    wreckPeak=hullTop+altitude;
    return 1;
}
// Combine the work done across the contact patch. The point that took
// the most energy determines the dent's origin and the direction of slip.
fn wreckImpacts(first,n){
    let loudest=0;let source=0;let i=first;
    while i<n {
        let c=ph_contact(wreckWorld,i);
        let id=load64(c+8)-1;let s=section(id);
        let now=age;if id>=wreckLimit {now=tick;}
        if load64(s+64)<0 {
            store64(s+64,now);
            if id<wreckLimit {wreckTouchdowns=wreckTouchdowns+1;}
            else {airTouchdowns=airTouchdowns+1;}
        }
        destruction_collect(sectionWorld,i,now);
        i=i+1;
    }
    let index=0;
    while index<rigidCount {
        i=rigidId(index);
        let s=section(i);let work=destruction_work(sectionWorld,i);
        if work {
            let mark=impactMark(wreckHits);
            if work>=500 && strikeMud(i,mark,work) {
                let when=age;
                if i>=wreckLimit {when=tick;airDents=airDents+1;}
                store64(s+72,when);wreckHits=wreckHits+1;
                if work>loudest {loudest=work;source=mark;}
            }
        }
        index=index+1;
    }
    if source {
        let level=load64(source+32);
        if tick-wreckAudioTick>=5 {
            wreckAudioTick=tick;
            // Let late rubble settle into the distance as the squad
            // regroups. Keep the impact and its delay intact in the
            // close-up and distant observer replays.
            let gain=level;
            if trackCollapse==1 && !caught {gain=level*(1000-easeFlight(age-273,150)*97/100)/1000;}
            worldSound(6,source,gain*49/100,863-level/5);
            worldSound(14,source,gain*37/100,1150-level/4);
        }
    }
}

fn wreckAwake(s){return destruction_awake(s);}
fn fallWreck(){
    if !rigidCount || (rigidRest==rigidCount && !wavePeak) || wreckFaults {return 0;}
    let rates=destruction_begin_step(sectionWorld,rigidCount,wreckCount,wreckLimit-wreckCount);
    if !rates || !advanceSections(rates) {wreckFaults=wreckFaults+1;return 0;}
    let travel=36;
    if wreckCount {travel=game_clamp(hullRadius*9/1000,36,75);}
    rigidRest=destruction_end_step(sectionWorld,travel);
    let i=0;wreckPeak=0;wreckRest=0;
    while i<wreckCount {
        let s=section(i);wreckPeak=game_max(wreckPeak,load64(s+112));
        if load64(s+56)>=DS_QUIET {wreckRest=wreckRest+1;}
        i=i+1;
    }
    return 1;
}
