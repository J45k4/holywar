import "cabin_damage.flex";
// A whole passenger thrown by a hull failure has a vested upper body and
// two independently hinged legs. Keep the 14 mesh transforms relative to
// these three bodies. A direct tracer can still split the kit at any time.
global falls=0;
global bindPoses=0;
global fallScratch=0;
fn fallBytes(){return ph_world_bytes_raw(4,3,32,2);}
fn initEjection(){
    let n=shipCount*crewCount;
    falls=alloc(fallBytes()*n);
    bindPoses=alloc(n*kitParts*56);
    fallScratch=alloc(384);initDeckFalls();
}
fn looseBody(k){
    if k>=2 && k<=4 {return 2;}
    if k>=5 && k<=7 {return 3;}
    return 1;
}
fn riderMass(a,id){
    let k=0;let grams=0;
    while k<kitParts {
        if looseBody(k)==id {grams=grams+load64(suitBox(a,k)+48);}
        k=k+1;
    }
    return grams;
}
fn bindPose(i,j,k){return bindPoses+((i*crewCount+j)*kitParts+k)*56;}
fn bodyPose(out,b){
    game_vector(out,game_ph_mm(load64(b+8)),game_ph_mm(load64(b+16)),game_ph_mm(load64(b+24)));
    game_vector(out+24,readQ(load64(b+32)),readQ(load64(b+40)),readQ(load64(b+48)));
    store64(out+48,readQ(load64(b+56)));
}
fn riderBody(w,at,q,mass,hx,hy,hz,v){
    let id=ph_box_body_raw(w,1,game_ph_metres(game_x(at)),game_ph_metres(game_y(at)),game_ph_metres(game_z(at)),
        game_ph_metres(mass),game_ph_metres(hx),game_ph_metres(hy),game_ph_metres(hz));
    ph_body_set_quat_raw(w,id,scaledQ(game_x(q)),scaledQ(game_y(q)),scaledQ(game_z(q)),scaledQ(load64(q+24)));
    let b=ph_body(w,id);
    metreVector(b+64,game_x(v),game_y(v),game_z(v));ph_cache_body(b);
}
fn beginFall(i,j){
    let w=falls+(i*crewCount+j)*fallBytes();
    ph_world_init_raw(w,4,3,32,2);
    ph_settings_raw(w,0x3c088889,5,0x3f333333,0x3e19999a);
    ph_vset(w+128,0,0xc11cf5c3,0);
    ph_body_add_raw(w,0,0,0,0,0,0,0,0);
    return w;
}
fn hingeRider(w,a,v,flexion){
    let p=pieceAt(a,0);let q=p+24;let at=fallScratch;
    let first=load64(w+8);
    offsetPose(at,p,q,0,90,23);
    // The folded arms and rain plate form a 600 mm shoulder span.
    // Keep the back just outside the fitted pack (187 mm aft of centre).
    riderBody(w,at,q,riderMass(a,1),300,413,192,v);
    let leg=0;
    while leg<2 {
        let offset=216*leg-108;
        offsetPose(at,p,q,offset,-684,23);
        riderBody(w,at,q,riderMass(a,2+leg),102,459,139,v);
        // Rotate the hinge frame so the free axis crosses the hips.
        let h=0x3f3504f3;
        let link=ph_joint_6dof_add_raw(w,first,first+1+leg,31,1,game_ph_metres(offset),game_ph_metres(-316),0,
            0,game_ph_metres(458),0,0,h,0,h,0,h,0,h);
        ph_joint_set_limits_raw(w,link,1,0xbf19999a,flexion);
        leg=leg+1;
    }
}
fn bindRider(i,j,a,w,first){
    let at=fallScratch;let inv=at+96;let q=pieceAt(a,0)+24;
    game_vector(inv,-game_x(q),-game_y(q),-game_z(q));store64(inv+24,load64(q+24));
    let k=0;
    while k<kitParts {
        let bone=pieceAt(a,k);let bind=bindPose(i,j,k);
        bodyPose(at,ph_body(w,first-1+looseBody(k)));
        turnVector(bind,inv,game_x(bone)-game_x(at),game_y(bone)-game_y(at),game_z(bone)-game_z(at),1);
        composeQ(bind+24,inv,bone+24);
        k=k+1;
    }
}
fn throwRider(i,j,a,r){
    let w=beginFall(i,j);
    let at=fallScratch;let v=at+24;let lever=v+24;let impulse=lever+24;
    let p=pieceAt(a,0);let q=p+24;
    let s=lander(i);let contact=airframeState(i)+72;
    let side=1-2*(j%2);let end=1;
    if load64(r+8)<640 {end= -1;}
    // Start with the actual velocity of the soldier's chest, including
    // bank, descent and any steps already taken down the ramp. Vent along
    // the two open ends of the torn cabin, away from the contact.
    let kick=4400+41000000/(distance(contact,p)+2800);
    turnVector(v,s+24,side*(1750+(j*317)%2110),2200+kick/4,end*kick,1);
    let k=0;
    while k<24 {
        let travel=load64(p+k)-load64(p+56+k);
        store64(v+k,load64(v+k)+60*game_clamp(travel,-550,550));k=k+8;
    }
    hingeRider(w,a,v,0x3fc00000);
    // An eccentric kick gives the torso spin and lets the hips fold.
    turnVector(at,q,side*217,272,95,1);
    metreVector(lever,game_x(at),game_y(at),game_z(at));
    turnVector(at,s+24,side*27000,52000,end*(118000+6100*j),1);
    metreVector(impulse,game_x(at),game_y(at),game_z(at));
    ph_impulse(ph_body(w,1),lever,impulse,0x3f800000,ph_scratch(w));
    bindRider(i,j,a,w,1);
    store64(r,THROWN);store64(r+16,tick);store64(r+88,w);thrown=thrown+1;
}
fn releasePassengers(i){
    let j=0;
    while j<crewCount {
        let r=seat(i,j);let a=passenger(i,j);
        if load64(r)==ON_DECK && !down(a) {throwRider(i,j,a,r);}
        else if load64(r)==FALLEN {releaseFallen(i,j,r);}
        j=j+1;
    }
    if walkingDeck==i {walkingDeck= -1;}
}
// A crater or a furrow can remove the support under an already settled
// body. Include the reach from the torso to the extended boots.
fn wakePassengers(at,radius){
    if !airActive || (!thrown && !cabinLosses) {return 0;}
    let reach=radius*3/2+1580;
    let k=0;
    while k<shipCount*crewCount {
        let a=trooper(unitCount+k);
        let phase=load64(manifestAt(k));
        if (phase==THROWN || (phase==FALLEN && shipLost(k/crewCount))) && !down(a) && load64(a+48) {
            let x=game_x(a)-game_x(at);let z=game_z(a)-game_z(at);
            if x*x+z*z<reach*reach {store64(a+48,0);}
        }
        k=k+1;
    }
}
fn stepFallingBodies(w,inside){
    let id=1;store64(w+24,0);
    let bodies=load64(w+8);
    while id<bodies {
        let b=ph_body(w,id);
        ph_cache_body(b);ph_cache_shape(w,ph_shape(w,id-1));ph_forces(w,b);
        ph_scale(b+88,b+88,0x3f7ba5e3);
        if inside {
            deckContacts(w,id);
            let fixed=bodies-1;
            while fixed<load64(w+16) {
                ph_collide_pair(w,ph_shape(w,fixed),ph_shape(w,id-1),ph_scratch(w));
                fixed=fixed+1;
            }
        }else {mudContacts(w,id);}
        // Separate suits can collide in a shared bay. Links within one
        // suit are already constrained by the hips.
        let other=0;
        while other<(id-1)/3*3 {
            ph_collide_pair(w,ph_shape(w,other),ph_shape(w,id-1),ph_scratch(w));
            other=other+1;
        }
        id=id+1;
    }
    let count=load64(w+24);let j=0;
    while j<count {ph_contact_prepare(w,ph_contact(w,j));j=j+1;}
    let pass=0;
    while pass<load64(w+168) {
        j=0;while j<count {ph_contact_solve(w,ph_contact(w,j));j=j+1;}
        j=0;
        while j<load64(w+32) {
            let joint=ph_joint(w,j);
            if !pass {ph_joint_reset_at(w,joint);}
            ph_joint_6dof_solve_at(w,joint,ph_scratch(w)+2048);j=j+1;
        }
        pass=pass+1;
    }
    id=1;
    while id<bodies {
        if !inside {fieldBody(w,ph_body(w,id));}
        if !ph_integrate(w,ph_body(w,id)) {return 0;}
        id=id+1;
    }
    return !load64(w+192);
}
fn stepThrown(i,j,a,r){
    let w=load64(r+88);
    if tick<=load64(r+16) {return 0;}
    if load64(a+48)>=restTicks {
        if load64(a+48)==restTicks {syncPoseHistory(a);store64(a+48,restTicks+1);}
        return 0;
    }
    let n=0;
    while n<2 {
        if !stepFallingBodies(w,0) {carriedFaults=carriedFaults+1;return 0;}
        if load64(w+24) {landing(a,w,0,load64(w+24));}
        n=n+1;
    }
    poseRider(i,j,a,w,1,0);
}
fn poseRider(i,j,a,w,first,inside){
    let at=fallScratch;let id=1;let quiet=1;
    while id<=3 {
        let b=ph_body(w,first+id-1);
        let bone=at+(id-1)*56;
        bodyPose(bone,b);
        if inside {carrierPose(bone,lander(i));}
        if ph_lt(0x3c23d70a,ph_vdot(b+64,b+64)) || ph_lt(0x3e99999a,ph_vdot(b+88,b+88)) {quiet=0;}
        id=id+1;
    }
    store64(a+48,quiet*game_min(restTicks,load64(a+48)+1));gr_copy(a,at,24);
    let k=0;
    while k<kitParts {
        let bind=bindPose(i,j,k);let p=pieceAt(a,k);let body=at+(looseBody(k)-1)*56;
        gr_copy(p+56,p,56);
        offsetPose(p,body,body+24,game_x(bind),game_y(bind),game_z(bind));
        composeQ(p+24,body+24,bind+24);
        k=k+1;
    }
}
