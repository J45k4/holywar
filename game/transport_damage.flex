// The mesh header describes the eleven closed assemblies, in ship space.
// Per-ship state: preceding pose, damage, last contact time and XYZ, cause,
// joint, first rigid section, breakup time, impacting body and hit count.
global landerProfile=0;
global airParts=11;
global airKit=0;
global airHulls=0;
global airStates=0;
global airOwners=0;
global airScratch=0;
global smokeTracks=0;
global airBodies=0;
global airDents=0;
global airTouchdowns=0;
global lostShips=0;
global cannonHits=0;
global shardHits=0;
// One record per penetrating round, retained in the coordinate system of
// the intact ship even when its assemblies separate. The lightest impact
// costs 13 hull points, so eight records cover the entire life of a ship.
global perforations=0;
fn breachSpan(){return 8+8*96;}
fn breachBank(i){return perforations+i*breachSpan();}
fn breachCount(i){return load64(breachBank(i));}
fn breach(i,j){return breachBank(i)+8+j*96;}

fn landerHeader(){
    if !landerProfile {landerProfile=alloc(256);}
    return landerProfile;
}
fn airBox(j){return airKit+56*j;}
fn flightHull(j){return airHulls+polyBytes()*j;}
fn airframeState(i){return airStates+144*i;}
fn hullRegistered(i){return load64(airframeState(i)+112);}
fn shipLost(i){return load64(airframeState(i)+56)>=100;}
fn attachedHull(id){return id>=wreckLimit && load64(section(id)+272);}
fn airFace(p,a,b,c,d){
    let f=newFace(p,1);
    corner(p,f,a);corner(p,f,b);corner(p,f,c);corner(p,f,d);
    endFace(p,f);
}
fn initAirframes(){
    if !landerProfile || sa_u32(landerProfile)!=0x4853454d || sa_u32(landerProfile+16)!=airParts {return 0;}
    perforations=alloc(shipCount*breachSpan());
    airStates=alloc(shipCount*144);airOwners=alloc(shipCount*8);
    airKit=alloc(airParts*56);airHulls=gr_zero(alloc(polyBytes()*airParts),polyBytes()*airParts);
    airScratch=alloc(256);smokeTracks=alloc(shipCount*48*24);
    // Share one immutable collision hull per part across the fleet. Its
    // planes and edges enter the same contact generator as the CAD shards.
    let j=0;
    while j<airParts {
        let r=airBox(j);let k=0;
        while k<7 {
            let v=sa_s16(landerProfile+20+14*j+2*k);
            if k>=3 && v<=0 {return 0;}
            store64(r+8*k,v);k=k+1;
        }
        let p=flightHull(j);k=0;
        while k<8 {
            let x=game_x(r+24);let y=game_y(r+24);let z=game_z(r+24);
            if !(k&1) {x= -x;}if !(k&2) {y= -y;}if !(k&4) {z= -z;}
            newPoint(p,game_x(r)+x,game_y(r)+y,game_z(r)+z);k=k+1;
        }
        airFace(p,0,4,6,2);airFace(p,1,3,7,5);airFace(p,0,1,5,4);
        airFace(p,2,6,7,3);airFace(p,0,2,3,1);airFace(p,4,5,7,6);
        polyBounds(p);
        if !massProperties(p) || distance(p+72,r) {return 0;}
        store64(p+184,0x3f800000);
        j=j+1;
    }
    return 1;
}
fn resetAirframes(){
    thrown=0;disembarked=0;passengerHits=0;carriedFaults=0;
    airBodies=0;airDents=0;airTouchdowns=0;lostShips=0;cannonHits=0;shardHits=0;
    cabinLosses=0;gr_zero(perforations,shipCount*breachSpan());
    gr_zero(airStates,shipCount*144);
    let i=0;
    while i<shipCount {
        let a=airframeState(i);
        store64(a+64,-10000);store64(a+120,-10000);
        i=i+1;
    }
}
fn registerShip(i){
    let a=airframeState(i);let deck=lander(i);let w=wreckWorld;
    if hullRegistered(i) {return hullRegistered(i);}
    let start=wreckLimit+airBodies;
    // Keep the first wreckLimit body IDs free for the pressure front,
    // including when a transport is shot down earlier in the approach.
    store64(w+8,start+1);
    store64(a+112,start);store64(airOwners+airBodies/airParts*8,i);
    let j=0;
    while j<airParts {
        let id=start+j;let s=section(id);let box=airBox(j);
        offsetPose(s,deck,deck+24,game_x(box),game_y(box),game_z(box));
        gr_copy(s+24,deck+24,32);
        store64(s+56,quietWreck);store64(s+64,-1);store64(s+72,-10000);
        store64(s+160,s);store64(s+168,quietWreck);store64(s+272,1);store64(s+280,2);
        // Supported by the intact frame until a destructive contact.
        let body=ph_body_add_raw(w,0,game_ph_metres(game_x(s)),game_ph_metres(game_y(s)),game_ph_metres(game_z(s)),0,0,0,0);
        if body!=id+1 {wreckFaults=wreckFaults+1;return 0;}
        let q=s+24;
        ph_body_set_quat_raw(w,body,scaledQ(game_x(q)),scaledQ(game_y(q)),scaledQ(game_z(q)),scaledQ(load64(q+24)));
        cacheWreck(id);
        store64(wreckOrder+rigidCount*8,id);rigidCount=rigidCount+1;
        airBodies=airBodies+1;j=j+1;
    }
    return start;
}
fn registerLanded(){
    let i=0;
    while i<shipCount-1 {
        if landed(i) && !hullRegistered(i) {registerShip(i);}
        i=i+1;
    }
}
fn freeAirPart(i,id,j){
    let b=wreckBody(id);let s=section(id);let box=airBox(j);
    let kg=gpu_f32_from_i64(load64(box+48));
    let x=game_ph_metres(game_x(box+24));let y=game_ph_metres(game_y(box+24));let z=game_ph_metres(game_z(box+24));
    store64(b,1);store64(b+112,ph_rcp(kg));
    let k=0;
    while k<3 {
        store64(b+120+k*8,ph_rcp(ph_box_inertia_raw(kg,x,y,z,k)));k=k+1;
    }
    store64(s+56,0);store64(s+160,s);store64(s+168,0);store64(s+272,0);
    // Inherit descent and the tangential speed from banking, including
    // the greater travel at the outermost tips. Parked craft start at rest.
    if !landed(i) || i==shipCount-1 {
        let prev=airframeState(i);let old=airScratch;
        offsetPose(old,prev,prev+24,game_x(box),game_y(box),game_z(box));
        metreVector(b+64,(game_x(s)-game_x(old))*60,(game_y(s)-game_y(old))*60,(game_z(s)-game_z(old))*60);
        let q=old+24;let spin=q+32;
        game_vector(q,-game_x(prev+24),-game_y(prev+24),-game_z(prev+24));
        store64(q+24,load64(prev+48));composeQ(spin,s+24,q);
        metreVector(b+88,game_x(spin)*120/1000,game_y(spin)*120/1000,game_z(spin)*120/1000);
    }
    ph_cache_body(b);
}
fn tearShip(i){
    let a=airframeState(i);let start=registerShip(i);if !start {return 0;}
    store64(a+120,tick);store64(lander(i)+56,0);lostShips=lostShips+1;
    if drives && !silent {sa_emit_stop(load64(drives+i*8),180);}
    let j=0;
    while j<airParts {freeAirPart(i,start+j,j);j=j+1;}
    // Joint failure and propellant venting push the two sides apart.
    // The energy falls off with distance from the actual impact. The
    // incoming rigid body transfers its own impulse in the contact solve.
    j=1;
    while j<airParts {
        let parent=0;
        if j>2 {
            let offset=(j-3)%4;
            if offset>0 {parent=j-offset;}
            if offset==3 {parent=j-1;}
        }
        let p=section(start+j);let q=section(start+parent);
        let pivot=ph_scratch(wreckWorld);let k=0;
        while k<24 {
            let mid=(load64(p+k)+load64(q+k))/2;
            store64(pivot+k,mid+game_clamp((load64(a+72+k)-mid)/5,-660,660));k=k+8;
        }
        let energy=36000+320000000/(1800+distance(a+72,pivot));
        releaseJoint(pivot,wreckBody(start+j),wreckBody(start+parent),energy);
        j=j+1;
    }
    releasePassengers(i);
    rigidRest=0;
    worldSound(6,a+72,1280,803);worldSound(25,a+72,1060,762);
}
fn damageHull(i,j,at,damage,source,body){
    let a=airframeState(i);
    if shipLost(i) || damage<=0 {return 0;}
    let level=game_min(100,load64(a+56)+damage);
    store64(a+56,level);store64(a+64,tick);gr_copy(a+72,at,24);
    store64(a+96,source);store64(a+104,j);store64(a+128,body);store64(a+136,load64(a+136)+1);
    if source==1 {cannonHits=cannonHits+1;}else {shardHits=shardHits+1;}
    if level>=100 {tearShip(i);}
    else if !aboard || i!=shipCount-1 || source!=1 {worldSound(5,a+72,735,773+31*j);}
    return 1;
}
fn hullEntry(u,v,box){
    let p=airScratch+48;let q=p+24;
    game_vector(p,game_x(u)-game_x(box),game_y(u)-game_y(box),game_z(u)-game_z(box));
    game_vector(q,game_x(v)-game_x(box),game_y(v)-game_y(box),game_z(v)-game_z(box));
    let t=boxEntry(p,q,box);
    if t<0 {return 1000001;}
    return t;
}
fn bayEntry(u,v,x,y,z,hx,hy,hz){
    let box=airScratch+96;
    game_vector(box,x,y,z);game_vector(box+24,hx,hy,hz);
    return hullEntry(u,v,box);
}
// The central shell and aft assembly enclose an aisle. A ray can
// pass through the opening between the moving leaves without a hit.
fn linerEntry(i,u,v){
    let first=1000001;
    first=game_min(first,bayEntry(u,v,0,85,200,2190,95,4000));
    first=game_min(first,bayEntry(u,v,0,3250,200,2190,630,4000));
    first=game_min(first,bayEntry(u,v,0,1450,-3740,2190,1450,155));
    first=game_min(first,bayEntry(u,v,0,2850,4230,2110,480,112));
    let gap=gateOpen(i)*1180/1000;
    let side= -1;
    while side<=1 {
        first=game_min(first,bayEntry(u,v,side*1840,1430,200,350,1440,4000));
        first=game_min(first,bayEntry(u,v,side*(1055+gap/2),1260,4250,1055-gap/2,1120,126));
        side=side+2;
    }
    return first;
}
// A rifle stops at its first contact.
fn clipTransportShot(from,to){
    if !airActive {return 0;}
    let u=airScratch;let v=u+24;
    let first=1000001;let i=0;
    while i<shipCount {
        let s=lander(i);
        if !shipLost(i) {
            deckRelative(u,s,from);deckRelative(v,s,to);
            let j=1;
            while j<airParts {
                if j!=2 {first=game_min(first,hullEntry(u,v,airBox(j)));}
                j=j+1;
            }
            first=game_min(first,linerEntry(i,u,v));
        }
        i=i+1;
    }
    if first>1000000 {return 0;}
    game_vector(to,axisAt(from,to,first),axisAt(from+8,to+8,first),axisAt(from+16,to+16,first));
    traceDepth=traceDepth*first/1000000;
    return 1;
}
// Transform the terrain-clipped sweep into two successive deck frames.
fn localRound(i,b,until){
    let s=lander(i);let old=airframeState(i);
    deckRelative(airScratch,old,b+72);
    turnVector(airScratch+24,s+24,game_x(b)-axisAt(old,s,until),
        game_y(b)-axisAt(old+8,s+8,until),game_z(b)-axisAt(old+16,s+16,until),-1);
}
// Do not extend an entry ray through a moving deck. The projectile can
// reach the floor several ticks later, with a different relative slope.
fn traceDeck(b,until){
    let i=load64(b+136)-1;let at=load64(b+144);
    if !at || load64(at+88) || shipLost(i) || tick-load64(at+48)>10 {return 0;}
    localRound(i,b,until);
    let u=airScratch;let v=u+24;
    if game_y(u)<180 || game_y(v)>=180 {return 0;}
    let time=(game_y(u)-180)*1000000/(game_y(u)-game_y(v));
    let x=axisAt(u,v,time);let z=axisAt(u+16,v+16,time);
    if game_abs(x)>1710 || z< -3600 || z>4200 {return 0;}
    game_vector(at+64,x,180,z);store64(at+88,tick+exitTick+1);
    if aboard && i==shipCount-1 && hullEmitter && !silent {
        game_vector(hullEmitter,-x,180,64500-z);
        sa_emit_at(mixer,punctureClip,hullEmitter,328,789,8);
    }
    return 1;
}
fn traceAirframe(b,until){
    if load64(b+136) {traceDeck(b,until);return 0;}
    let from=b+72;let i=0;let best=1000001;let carrier= -1;let part=0;
    let u=airScratch;let v=u+24;let p=v+24;let entry=airScratch+160;
    while i<shipCount {
        let deck=lander(i);
        let dx=game_x(b)-game_x(deck);let dy=game_y(b)-game_y(deck);let dz=game_z(b)-game_z(deck);
        if !shipLost(i) && game_abs(dx)<13000 && game_abs(dz)<13000 && dy> -7200 && dy<12500 {
            localRound(i,b,until);
            let j=0;
            while j<airParts {
                let t=hullEntry(u,v,airBox(j));let piece=j;
                if t<best && (j==0 || j==2) && gateOpen(i) {
                    t=linerEntry(i,u,v);
                    piece=2*(axisAt(u+16,v+16,t)>1885);
                }
                if t<best {
                    best=t;part=piece;carrier=i;
                    let len=game_max(1,distance(u,v));
                    let k=0;
                    while k<24 {
                        store64(entry+k,axisAt(u+k,v+k,t));
                        store64(entry+24+k,(load64(v+k)-load64(u+k))*1000000/len);
                        k=k+8;
                    }
                }
                j=j+1;
            }
        }
        i=i+1;
    }
    if carrier<0 {return 0;}
    game_vector(p,axisAt(from,b,best),axisAt(from+8,b+8,best),axisAt(from+16,b+16,best));
    store64(b+136,carrier+1);
    let count=breachCount(carrier);let hole=breach(carrier,count);
    gr_copy(hole,entry,48);store64(hole+48,tick);store64(hole+56,part);
    store64(breachBank(carrier),count+1);
    store64(b+144,hole);traceDeck(b,until);
    // A round punching through the thin pressure doors transfers less
    // energy to the load-bearing frame than one striking a drive or spar.
    let damage=37;
    if part==2 && game_z(hole)>4170 && game_abs(game_x(hole))<1350 && game_y(hole)<2470 {damage=13;}
    damageHull(carrier,part,p,damage,1,load64(b+96));
    if aboard && carrier==shipCount-1 {cabinBreach(hole,count);}
    if shipLost(carrier) {
        let a=airframeState(carrier);let id=hullRegistered(carrier)+part;
        let r=ph_scratch(wreckWorld);let force=r+24;let s=section(id);
        metreVector(r,game_x(a+72)-game_x(s),game_y(a+72)-game_y(s),game_z(a+72)-game_z(s));
        let d=game_max(1,distance(b,from));
        metreVector(force,(game_x(b)-game_x(from))*4100/d,(game_y(b)-game_y(from))*4100/d,
                          (game_z(b)-game_z(from))*4100/d);
        ph_impulse(wreckBody(id),r,force,0x3f800000,force+24);
    }
    return 1;
}
// Called only for a real face or edge contact. Use closing speed at the
// contact, including spin. Static pressure under a resting plate does no
// further damage. Release the supports before the solver transfers momentum.
fn strikeAirframe(first,second){
    let ship=first;let other=second;
    if !attachedHull(ship) {ship=second;other=first;}
    if !attachedHull(ship) || attachedHull(other) {return 0;}
    let i=load64(airOwners+(ship-wreckLimit)/airParts*8);
    let a=airframeState(i);
    if tick-load64(a+64)<3 && load64(a+128)==other {return 0;}
    let c=ph_contact(wreckWorld,load64(wreckWorld+24)-1);
    let body=wreckBody(other);let r=airScratch;let v=r+24;
    ph_vsub(r,c+16,body+8);ph_point_velocity(v,body,r,v+24);
    let speed=game_ph_mm(ph_vdot(v,c+40));
    if load64(c)==ship+1 {speed= -speed;}
    if speed<850 {return 0;}
    let energy=sectionMass(other)*speed*speed/2000000;
    let damage=game_min(100,energy/185);
    game_vector(r,game_ph_mm(game_x(c+16)),game_ph_mm(game_y(c+16)),game_ph_mm(game_z(c+16)));
    return damageHull(i,(ship-wreckLimit)%airParts,r,damage,2,other);
}
// The scripted hull no longer blocks the player after it separates.
// Each low-lying piece instead obstructs its own projected footprint.
fn avoidDebris(i){
    let j=0;
    while j<airParts {
        let s=section(hullRegistered(i)+j);
        if game_y(player)+1650>load64(s+88) && game_y(player)+180<load64(s+112) &&
           game_abs(game_x(s)-game_x(player))<5000 && game_abs(game_z(s)-game_z(player))<5000 {
            let p=landingGear;
            turnVector(p,s+24,game_x(player)-game_x(s),game_y(player)+850-game_y(s),game_z(player)-game_z(s),-1);
            let r=airBox(j)+24;
            let x=game_x(r)+300-game_abs(game_x(p));let z=game_z(r)+300-game_abs(game_z(p));
            if x>0 && z>0 && game_abs(game_y(p))<game_y(r)+650 {
                if x<z {z=0;}else {x=0;}
                if game_x(p)<0 {x= -x;}if game_z(p)<0 {z= -z;}
                turnVector(p,s+24,x,0,z,1);
                store64(player,game_x(player)+game_x(p));store64(player+16,game_z(player)+game_z(p));
            }
        }
        j=j+1;
    }
}

// Sample in the simulation. The trail left by a spinning engine survives
// touchdown and follows the same path even when a render frame is skipped.
fn crashTrail(i,j,n){return smokeTracks+((i*2+j)*24+n%24)*24;}
fn burningPart(i,j){
    if !j {return 0;}
    return game_max(1,load64(airframeState(i)+104));
}
fn sampleCrashes(){
    let i=0;
    while i<shipCount {
        let elapsed=tick-load64(airframeState(i)+120);
        if shipLost(i) && elapsed<=1500 && elapsed%5==0 {
            let j=0;
            while j<2 {
                let s=section(hullRegistered(i)+burningPart(i,j));
                gr_copy(crashTrail(i,j,elapsed/5),s,24);
                j=j+1;
            }
        }
        i=i+1;
    }
}
