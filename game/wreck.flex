// The hull and moving guns share a Y-up Flexscript rigid body world.
// Each body has a convex polygon mesh instead of an enclosing box.
import "fracture.flex";
import "wreck_contact.flex";
import "wreck_inertia.flex";
import "wreck_mud.flex";
import "wreck_steps.flex";

global wreckage=0;
global wreckWorld=0;
// The spire keeps IDs 0..79 for its random cuts. Aircraft occupy the
// following slots even if they fell before the charge was planted.
global rigidCount=0;
global rigidLimit=0;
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
global wreckStrikes=0;
global markLimit=96;
global wreckOrder=0;
global wreckPoints=0;
global wreckPlanes=0;
global wreckGaps=0;
global lastAxis=0;
global wreckCapacity=2048;
global quietWreck=30;
global sectionBytes=296;

fn rigidId(n){
    if n<wreckCount {return n;}
    return wreckLimit+n-wreckCount;
}
// Centre (mm), rotation (millionths), quiet ticks, first landing tick,
// last impact tick, min/max world bounds, contact and impulse, sleep group,
// support flag, accumulated ground impulse, pose at rest, work, slip,
// undisturbed flag, steps per tick and conservative sweep in mm.
fn section(i){return wreckage+i*sectionBytes;}
fn wreckBody(i){return ph_body(wreckWorld,i+1);}
fn wreckPoint(i,j){return wreckPoints+(i*cutLimit+j)*24;}
fn wreckPlane(i,j){return wreckPlanes+(i*cutLimit+j)*32;}
// Impact XYZ, tick, strength, radius, depth, XZ furrow and energy in J.
fn impactMark(i){return wreckMarks+(i%markLimit)*80;}
fn initWreck(){
    if !wreckage {
        rigidLimit=wreckLimit+shipCount*airParts;
        wreckage=alloc(rigidLimit*sectionBytes);
        wreckWorld=alloc(ph_world_bytes_raw(rigidLimit+1,0,wreckCapacity,0));
        wreckPoints=alloc(rigidLimit*cutLimit*24);
        wreckPlanes=alloc(rigidLimit*cutLimit*32);
        wreckGaps=alloc(cutLimit*8);
        lastAxis=alloc(rigidLimit*rigidLimit*8);
        wreckOrder=alloc(rigidLimit*8);
        stepQueue=alloc(rigidLimit*8);
        wreckMarks=alloc(markLimit*80);
        wreckStrikes=alloc(wreckCapacity*24);
    }
    gr_zero(lastAxis,rigidLimit*rigidLimit*8);
    gr_zero(wreckage,rigidLimit*sectionBytes);
    rigidCount=0;rigidRest=0;resetAirframes();
    let w=wreckWorld;
    ph_world_init_raw(w,rigidLimit+1,0,wreckCapacity,0);
    ph_settings_raw(w,0x3c088889,8,0x3f333333,0x3e19999a);
    ph_vset(w+128,0,0xc11cf5c3,0);
    ph_body_add_raw(w,0,0,0,0,0,0,0,0);
    gr_zero(wreckMarks,markLimit*80);
    cutReady=0;cutTarget=0;cutFault=0;hullPieces=0;
    wreckCount=0;wreckLaunched=0;wreckFaults=0;wreckRest=0;wreckPeak=0;
    wreckTouchdowns=0;wreckCollisions=0;wreckHits=0;wreckAudioTick= -10;
}
fn readWreck(i){
    let s=section(i);let b=wreckBody(i);
    game_vector(s,game_ph_mm(load64(b+8)),game_ph_mm(load64(b+16)),game_ph_mm(load64(b+24)));
    // Undo the principal frame so the original CAD vertices and collision
    // hull share the same orientation, starting at identity on detonation.
    let q=ph_scratch(wreckWorld);ph_qmul(q,b+32,cell(i)+160);
    game_vector(s+24,readQ(load64(q)),readQ(load64(q+8)),readQ(load64(q+16)));
    store64(s+48,readQ(load64(q+24)));
}
// Bulk mass assumes a hollow machine. The solid guns are much denser.
fn sectionMass(i){
    if i>=wreckLimit {return load64(airBox((i-wreckLimit)%airParts)+48);}
    if i>=hullPieces {return 568;}
    return game_max(3,load64(cell(i)+96)/100000000);
}
fn addSection(i){
    let w=wreckWorld;let p=cell(i);let centre=p+72;
    let x=game_x(centre);let y=game_y(centre);let z=game_z(centre);
    let mass=gpu_f32_from_i64(sectionMass(i));
    let m=ph_scratch(w);let q=p+160;
    if !principalAxes(p,m) {wreckFaults=wreckFaults+1;return 0;}
    let id=ph_body_add_raw(w,1,game_ph_metres(x+spireX),game_ph_metres(y+altitude),game_ph_metres(z+spireZ),mass,
        wreckMoment(m,0,mass),wreckMoment(m,8,mass),wreckMoment(m,16,mass));
    ph_body_set_quat_raw(w,id,load64(q),load64(q+8),load64(q+16),load64(q+24));
    ph_scale(q,q,0xbf800000);
    let s=section(i);
    store64(s+64,-1);store64(s+72,-100);store64(wreckOrder+i*8,i);
    store64(s+272,1);
    readWreck(i);cacheWreck(i);
}
fn ejectWreck(i){
    let p=cell(i);let centre=p+72;let kg=sectionMass(i);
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
    let r=ph_scratch(wreckWorld);let impulse=r+24;
    let reach=game_clamp(load64(p+104)/13,28,410);
    metreVector(r,fractureRand(2*reach)-reach,-fractureRand(reach),fractureRand(2*reach)-reach);
    metreVector(impulse,vx*kg,(vy+driftY*60)*kg,vz*kg);
    ph_impulse(wreckBody(i),r,impulse,0x3f800000,impulse+24);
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
    while !cutReady {prepareHull();}
    let w=wreckWorld;wreckCount=hullPieces+5;
    // Fill the reserved IDs. Keep all existing crashes, their poses
    // and their contact data alive through the spire's breakup.
    let used=load64(w+8);store64(w+8,1);
    let i=0;
    while i<wreckCount {
        if i>=hullPieces {severMount(cell(i),i-hullPieces);}
        addSection(i);i=i+1;
    }
    store64(w+8,game_max(used,load64(w+8)));
    rigidCount=wreckCount+airBodies;
    i=0;while i<rigidCount {store64(wreckOrder+i*8,rigidId(i));i=i+1;}
    // Register the landed ships as intact, supported colliders. A
    // sufficiently hard contact releases them into this same world.
    if airActive {registerLanded();}
    wreckPeak=hullTop+altitude;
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
        store64(s+184,ph_add(load64(s+184),load64(c+72)));
        let strike=wreckStrikes+i*24;
        if load64(strike) && now-load64(s+72)>23 {
            // Jn * (incoming - rebound speed) / 2 is the work dissipated.
            let work=game_ph_round(ph_mul(load64(strike),load64(c+72)));
            store64(s+248,load64(s+248)+work);
            if work>load64(s+152) {
                let k=0;
                while k<24 {store64(s+128+k,game_ph_mm(load64(c+16+k)));k=k+8;}
                store64(s+152,work);
                gr_copy(s+256,strike+8,16);
            }
        }
        i=i+1;
    }
    let index=0;
    while index<rigidCount {
        i=rigidId(index);
        let s=section(i);let work=load64(s+248);
        // Wet soil resists rolling and lateral slip in proportion to the
        // load it carried. Sum the impulses first so extra contact points
        // and shorter substeps do not make a piece stickier.
        if load64(s+184) {
            let b=wreckBody(i);
            let dv=ph_min(0x3f800000,ph_mul(load64(s+184),load64(b+112)));
            let drag=ph_rcp(ph_add(0x3f800000,ph_mul(dv,0x3da3d70a)));
            store64(b+64,ph_mul(load64(b+64),drag));
            store64(b+80,ph_mul(load64(b+80),drag));
            ph_scale(b+88,b+88,ph_rcp(ph_add(0x3f800000,ph_mul(dv,0x3e4ccccd))));
            store64(s+184,0);
        }
        if work {
            store64(s+152,0);store64(s+248,0);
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

// Rebuild contact islands each tick. A stack can sleep only as a unit,
// and any new collision wakes it. A flying shard cannot sleep at its apex.
fn wreckAwake(s){return load64(load64(s+160)+168)<quietWreck;}
fn wreckStill(s,b){
    // Measure the full half-second settling window. This tolerates tiny
    // solver oscillations, but a slowly sliding or rolling body stays live.
    if ph_lt(game_ph_metres(160),ph_vdot(b+64,b+64)) || ph_lt(game_ph_metres(90),ph_vdot(b+88,b+88)) {return 0;}
    let start=s+192;
    if !load64(s+56) || load64(s+56)==quietWreck {gr_copy(start,s,56);}
    // A given angular settling motion shifts a larger plate farther.
    // Bound the entire contact island to under 1% of the hull radius.
    let travel=36;
    if wreckCount {travel=game_clamp(hullRadius*9/1000,36,75);}
    if distance(start,s)>travel {return 0;}
    let k=24;let change=0;
    while k<56 {
        let d=load64(start+k)-load64(s+k);change=change+d*d;
        k=k+8;
    }
    return change<400000000;
}
fn mergeWreck(a,b){
    let x=load64(a+160);let y=load64(b+160);
    if x==y {return 0;}
    store64(x+168,game_min(load64(x+168),load64(y+168)));
    store64(x+176,load64(x+176)|load64(y+176));
    let i=0;
    while i<rigidCount {
        let id=rigidId(i);let s=section(id);if load64(s+160)==y {store64(s+160,x);}
        i=i+1;
    }
}
// The same contact solve handles metal against metal and metal against
// the moving height field, including friction and split position impulses.
fn wreckStep(rate,linear,angular){
    let w=wreckWorld;store64(w+24,0);
    hullPairs(rate);
    let first=load64(w+24);let i=0;
    while i<rigidCount {
        let id=rigidId(i);let s=section(id);
        if load64(s+280)==rate && !load64(s+272) && wreckAwake(s) {
            let b=wreckBody(id);
            ph_forces(w,b);
            ph_scale(b+64,b+64,linear);
            let spin=ph_vdot(b+88,b+88);let drag=angular;
            if ph_lt(0x42440000,spin) {drag=ph_mul(0x40e00000,ph_rsqrt(spin));}
            ph_scale(b+88,b+88,drag);
            wreckGround(id);
        }
        i=i+1;
    }
    let n=load64(w+24);
    if load64(w+192) {return 0;}
    i=0;while i<n {
        let c=ph_contact(w,i);
        ph_contact_prepare(w,c);
        if i>=first {prepareMud(c,wreckStrikes+i*24);}
        i=i+1;
    }
    // A large plate can be resting on a much lighter aircraft panel.
    // Converge these mixed stacks further without slowing flight or the
    // high-rate landing substeps.
    let passes=load64(w+168);
    if wreckCount && rate==2 && first && n>first {passes=passes*2;}
    let pass=0;
    while n && pass<passes {
        i=0;while i<n {ph_contact_solve(w,ph_contact(w,i));i=i+1;}
        pass=pass+1;
    }
    if n>first {wreckImpacts(first,n);}
    i=0;while i<rigidCount {
        let id=rigidId(i);let s=section(id);
        if load64(s+280)==rate && wreckAwake(s) {
            let b=wreckBody(id);
            // An adjacent moving plate can lift a section before the
            // pressure front itself arrives. Leave untouched pairs alone.
            if load64(s+272) && ph_vdot(b+64,b+64) {store64(s+272,0);}
            if !load64(s+272) {
                fieldBody(w,b);
                if !ph_integrate(w,b) {return 0;}
                ph_cache_body(b);readWreck(id);cacheWreck(id);
            }
        }
        i=i+1;
    }
    return 1;
}
fn fallWreck(){
    if !rigidCount || (rigidRest==rigidCount && !wavePeak) || wreckFaults {return 0;}
    let i=0;let fastest=2;
    while i<rigidCount {
        let id=rigidId(i);let s=section(id);
        // Keep sleeping islands linked. Hitting a support must wake the
        // pieces it carries even if they do not touch the incoming shard.
        if load64(s+56)<quietWreck {store64(s+160,s);}
        store64(s+168,load64(s+56));store64(s+176,0);
        let rate=landingRate(id,s);
        store64(s+280,rate);fastest=game_max(fastest,rate);
        i=i+1;
    }
    if wavePeak {wakeOnWave();}
    if !advanceSections(fastest) {wreckFaults=wreckFaults+1;return 0;}
    i=0;wreckPeak=0;
    while i<rigidCount {
        let id=rigidId(i);let s=section(id);let b=wreckBody(id);
        if id<wreckLimit {wreckPeak=game_max(wreckPeak,load64(s+112));}
        if wreckAwake(s) && (!load64(load64(s+160)+176) || !wreckStill(s,b)) {
            store64(load64(s+160)+168,-1);
        }
        i=i+1;
    }
    i=0;wreckRest=0;rigidRest=0;
    while i<rigidCount {
        let id=rigidId(i);let s=section(id);
        let quiet=load64(load64(s+160)+168)+1;
        store64(s+56,game_min(quiet,quietWreck));
        if quiet>=quietWreck {
            if quiet==quietWreck {gr_zero(wreckBody(id)+64,48);}
            rigidRest=rigidRest+1;
            if id<wreckLimit {wreckRest=wreckRest+1;}
        }
        i=i+1;
    }
    return 1;
}
