// Shared solver per ship, allocated with the other passenger arenas.
// Empty decks have no active world. Each casualty adds a torso, two
// legs and two hips, sharing contacts with the other occupants.
global deckFalls=0;
fn deckStride(){return ph_world_bytes_raw(1+crewCount*3,crewCount*4,crewCount*40,crewCount*2);}
fn deckWorld(i){return deckFalls+i*deckStride();}
fn initDeckFalls(){deckFalls=alloc(shipCount*deckStride());}
fn resetDeckFalls(){
    let i=0;
    while i<shipCount {store64(deckWorld(i)+8,0);i=i+1;}
}
fn wakeDeck(i){
    let j=0;
    while j<crewCount {
        if load64(seat(i,j))==FALLEN {store64(passenger(i,j)+48,0);}
        j=j+1;
    }
}
fn stepDeckFalls(i){
    let w=deckWorld(i);
    if !load64(w+8) {return 0;}
    let awake=0;let j=0;
    while j<crewCount && !awake {
        if load64(seat(i,j))==FALLEN && load64(passenger(i,j)+48)<restTicks {awake=1;}
        j=j+1;
    }
    if !awake {return 0;}
    let inside= !shipLost(i);let dynamic=load64(w+16);
    // Braced neighbors support a falling suit. Temporarily append their
    // fixed shapes after the moving links, leaving the body IDs intact.
    if inside {
        j=0;
        while j<crewCount {
            let r=seat(i,j);
            if load64(r)==ON_DECK && load64(r+8)==seatZ(j) && !down(passenger(i,j)) {
                let idx=ph_shape_add_raw(w,0,1,game_ph_metres(-seatX(j)),game_ph_metres(921),game_ph_metres(seatZ(j)),
                    game_ph_metres(203),game_ph_metres(739),game_ph_metres(233));
                ph_cache_shape(w,ph_shape(w,idx));
            }
            j=j+1;
        }
    }
    if !stepFallingBodies(w,inside) || !stepFallingBodies(w,inside) {carriedFaults=carriedFaults+1;}
    store64(w+16,dynamic);
}
fn stepFallen(i,j,a,r){
    poseRider(i,j,a,load64(r+88),load64(r+24),!shipLost(i));
}
// A direct hit in the pressure bay takes a soldier out of the manifest.
// Solve the same hinged bodies used for ejections, in the accelerating
// frame of the deck. A translating or banking ship carries the remains.
fn fellRider(i,j,from,to,part){
    let a=passenger(i,j);let r=seat(i,j);let s=lander(i);
    let w=deckWorld(i);let at=fallScratch;let v=at+24;
    if !load64(w+8) {
        ph_world_init_raw(w,1+crewCount*3,crewCount*4,crewCount*40,crewCount*2);
        ph_settings_raw(w,0x3c088889,7,0x3f333333,0x3d4ccccd);
        ph_vset(w+128,0,0xc11cf5c3,0);
        ph_body_add_raw(w,0,0,0,0,0,0,0,0);
    }
    let first=load64(w+8);
    // Release the brace against the side bench into the aisle. Body
    // velocities here are deck-relative, separate from the shell impulse.
    game_vector(v,seatX(j)*450/1000,0,0);
    hingeRider(w,a,v,game_ph_metres(1050));bindRider(i,j,a,w,first);
    let inv=at+64;
    game_vector(inv,-game_x(s+24),-game_y(s+24),-game_z(s+24));
    store64(inv+24,load64(s+48));
    let id=first;
    while id<first+3 {
        let b=ph_body(w,id);bodyPose(at,b);
        deckRelative(at,s,at);composeQ(at+24,inv,at+24);
        metreVector(b+8,game_x(at),game_y(at),game_z(at));
        ph_body_set_quat_raw(w,id,scaledQ(game_x(at+24)),scaledQ(game_y(at+24)),
            scaledQ(game_z(at+24)),scaledQ(load64(at+48)));
        ph_cache_body(b);id=id+1;
    }
    // Local lever arm and incoming velocity set the direction of the fall.
    let struck=ph_body(w,first-1+looseBody(part));
    let delta=at+96;let arm=delta+24;let impulse=arm+24;
    deckRelative(at,s,hitSpot);
    metreVector(arm,game_x(at),game_y(at),game_z(at));ph_vsub(arm,arm,struck+8);
    deckRelative(at,airframeState(i),from);deckRelative(delta,s,to);
    let len=game_max(1,distance(at,delta));
    // A hit on an extended arm transfers only a fraction of its torque
    // through the shoulder to the rigid vest. A solid chest hit couples
    // directly. Use the actual crossing speed for the impulse.
    let kick=game_clamp(len*42,54000,116000);
    if part>=8 && part<=12 {ph_scale(arm,arm,game_ph_metres(450));}
    if looseBody(part)!=1 {kick=kick*2/5;}
    metreVector(impulse,(game_x(delta)-game_x(at))*kick/len,
        (game_y(delta)-game_y(at))*kick/len,(game_z(delta)-game_z(at))*kick/len);
    ph_impulse(struck,arm,impulse,0x3f800000,ph_scratch(w));
    store64(r,FALLEN);store64(r+16,tick);store64(r+88,w);
    store64(r+24,first);store64(r+80,part);gr_copy(a+56,hitSpot,24);
    cabinLosses=cabinLosses+1;
    return 1;
}
fn carrierPose(p,s){
    offsetPose(p,s,s+24,game_x(p),game_y(p),game_z(p));
    composeQ(p+24,s+24,p+24);
}
// If the shell itself breaks apart, carry position, spin and the moving
// deck's velocity into the world. The casualty never joins the fireteam.
fn releaseFallen(i,j,r){
    let w=load64(r+88);let at=fallScratch;let prev=at+56;
    let s=lander(i);let old=airframeState(i);
    let first=load64(r+24);let id=first;
    while id<first+3 {
        let b=ph_body(w,id);bodyPose(at,b);
        offsetPose(prev,old,old+24,game_x(at),game_y(at),game_z(at));
        carrierPose(at,s);
        metreVector(b+8,game_x(at),game_y(at),game_z(at));
        ph_body_set_quat_raw(w,id,scaledQ(game_x(at+24)),scaledQ(game_y(at+24)),
            scaledQ(game_z(at+24)),scaledQ(load64(at+48)));
        let v=b+64;let k=0;
        while k<2 {
            turnVector(prev+24,s+24,game_ph_mm(game_x(v)),game_ph_mm(game_y(v)),game_ph_mm(game_z(v)),1);
            let d=0;
            while d<24 {
                let speed=load64(prev+24+d);
                if !k {speed=speed+60*(load64(at+d)-load64(prev+d));}
                store64(v+d,game_ph_metres(speed));d=d+8;
            }
            k=k+1;v=v+24;
        }
        ph_cache_body(b);id=id+1;
    }
    store64(passenger(i,j)+48,0);
}
// Generate contacts at the corners of each oriented box, using the same
// friction, joint constraints and 120 Hz solver as airborne passengers.
fn deckContacts(w,id){
    let s=ph_shape(w,id-1);let v=ph_scratch(w);let normal=v+24;
    let k=0;
    while k<8 {
        let x=load64(s+72);let y=load64(s+80);let z=load64(s+88);
        if k&1 {x=ph_neg(x);}if k&2 {y=ph_neg(y);}if k&4 {z=ph_neg(z);}
        ph_vset(v,x,y,z);ph_rotate(v,s+120,v);ph_vadd(v,v,s+96);
        x=game_ph_mm(game_x(v));y=game_ph_mm(game_y(v));z=game_ph_mm(game_z(v));
        if y<=181 || y>=2569 {
            let sign=1;let depth=180-y;
            if y>=2569 {sign= -1;depth=y-2570;}
            metreVector(normal,0,sign*1000,0);
            ph_emit(w,0,id,v,normal,game_ph_metres(game_max(0,depth)));
        }
        if game_abs(x)>=1399 {
            metreVector(normal,(1-2*(x>0))*1000,0,0);
            ph_emit(w,0,id,v,normal,game_ph_metres(game_max(0,game_abs(x)-1400)));
        }
        if z<= -3499 || z>=4079 {
            let sign=1;let depth= -3500-z;
            if z>=4079 {sign= -1;depth=z-4080;}
            metreVector(normal,0,0,sign*1000);
            ph_emit(w,0,id,v,normal,game_ph_metres(game_max(0,depth)));
        }
        k=k+1;
    }
}
