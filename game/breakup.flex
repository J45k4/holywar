// A broken suit becomes independent rigid boxes with mass, inertia and
// orientation. Keep Y up by setting the solver's gravity vector explicitly.
// One reusable arena for all suits. Body zero is the deformable surface.
global debrisWorld=0;
global debrisGroups=0;
global debrisOrder=0;
global debrisFaults=0;
global restTicks=24;

fn initDebris(){
    let n=suitCount()*kitParts;
    debrisWorld=alloc(ph_world_bytes_raw(n+1,n,n*16,0));
    debrisGroups=alloc((suitCount()+1)*32);
    debrisOrder=alloc(n*8);
}
fn resetDebris(){
    let n=suitCount()*kitParts;
    ph_world_init_raw(debrisWorld,n+1,n,n*16,0);
    // Resolve the longer stacks made by an armoured suit and its launcher.
    ph_settings_raw(debrisWorld,0x3c088889,8,0x3f333333,0x3e19999a);
    ph_vset(debrisWorld+128,0,0xc11cf5c3,0);
    ph_body_add_raw(debrisWorld,0,0,0,0,0,0,0,0);
}
// One record per released suit in body order. Actor, connected component,
// consecutive quiet ticks and first terrain contact for landing effects.
fn debrisGroup(i){return debrisGroups+i*32;}
fn bodyGroup(id){return debrisGroup((id-1)/kitParts);}
fn pieceBody(a,j){return ph_body(debrisWorld,load64(a+40)+j);}

fn metreVector(out,x,y,z){
    return ph_vset(out,game_ph_metres(x),game_ph_metres(y),game_ph_metres(z));
}
fn scaledQ(n){return ph_mul(gpu_f32_from_i64(n),0x358637bd);}
fn readQ(n){return game_ph_round(ph_mul(n,0x49742400));}
// Adjacent gait poses rotate by only a small fraction of a turn. Normalize
// the interpolated orientation at the same instant as the hit position.
fn rotationAt(out,q,t){
    let k=0;let norm=0;
    while k<32 {
        let n=axisAt(q+56+k,q+k,t);
        norm=norm+n*n;store64(out+k,n);k=k+8;
    }
    let size=game_max(1,fixed3_root(norm));
    k=0;while k<32 {store64(out+k,load64(out+k)*1000000/size);k=k+8;}
    return out;
}
fn inheritPose(w,id,p,instant){
    let b=ph_body(w,id);let q=p+24;
    let x=axisAt(p+56,p,instant);let y=axisAt(p+64,p+8,instant);let z=axisAt(p+72,p+16,instant);
    metreVector(b+8,x,y,z);
    // Surface speed and spin at release come from consecutive animated poses.
    metreVector(b+64,game_clamp((game_x(p)-game_x(p+56))*60,-11000,11000),
        game_clamp((game_y(p)-game_y(p+56))*60,-7000,7000),
        game_clamp((game_z(p)-game_z(p+56))*60,-12000,12000));
    let inv=ph_scratch(w);let dq=inv+32;
    game_vector(inv,-game_x(q+56),-game_y(q+56),-game_z(q+56));
    store64(inv+24,load64(q+80));composeQ(dq,q,inv);
    metreVector(b+88,game_x(dq)*120/1000,game_y(dq)*120/1000,game_z(dq)*120/1000);
    rotationAt(q,q,instant);
    ph_body_set_quat_raw(w,id,scaledQ(game_x(q)),scaledQ(game_y(q)),scaledQ(game_z(q)),scaledQ(load64(q+24)));
    game_vector(p,x,y,z);
    gr_copy(p+56,p,56);
}
// Breakaway connections run from the trunk to the helmet, pack, shoulders
// and thighs, then along the limbs. The rifle separates at the right hand.
fn attachment(j){
    if j==3 || j==4 || j==6 || j==7 || j==12 {return j-1;}
    if j==10 || j==11 {return j-2;}
    return 0;
}
// The release energy is fictional. Apply equal and opposite impulses at one
// shared point, preserving total linear and angular momentum. The impact
// shifts the loaded side of each connection slightly off the centre line.
fn separate(w,a,j,cannon){
    let parent=attachment(j);let p=pieceAt(a,j);let q=pieceAt(a,parent);
    let b=pieceBody(a,j);let base=pieceBody(a,parent);
    let pivot=ph_scratch(w);let k=0;
    while k<24 {
        let middle=(load64(p+k)+load64(q+k))/2;
        store64(pivot+k,middle+game_clamp((load64(hitSpot+k)-middle)/7,-36,36));
        k=k+8;
    }
    let energy=(90+cannon*125)*1450/(1000+distance(hitSpot,pivot));
    releaseJoint(pivot,b,base,energy);
}
// The release impulse acts at the same point on the two bodies. Both
// the armour joints and the transport bulkheads use this solver.
fn releaseJoint(pivot,b,base,energy){
    let r=pivot+24;let s=r+24;let axis=s+24;let velocity=axis+24;
    let temp=velocity+24;
    metreVector(pivot,game_x(pivot),game_y(pivot),game_z(pivot));
    ph_vsub(r,pivot,b+8);ph_vsub(s,pivot,base+8);
    ph_vsub(axis,b+8,base+8);
    if !ph_vdot(axis,axis) {return 0;}
    ph_normalize(axis,axis);
    let inv=ph_add(ph_mass(b,r,axis,temp),ph_mass(base,s,axis,temp));
    ph_relative(velocity,base,b,s,r,temp);
    let speed=ph_vdot(velocity,axis);
    // Solve E = J v + J² / (2 m_eff), including the current joint
    // velocity, inertia tensors and lever arms in the effective mass.
    let v2=ph_add(ph_mul(speed,speed),ph_mul(inv,gpu_f32_from_i64(2*energy)));
    let impulse=ph_div(ph_sub(ph_sqrt(v2),speed),inv);
    ph_scale(axis,axis,impulse);
    ph_impulse(b,r,axis,0x3f800000,temp);
    ph_impulse(base,s,axis,0xbf800000,temp);
}
fn transferImpact(w,a,j,from,to,cannon){
    let b=pieceBody(a,j);let p=pieceAt(a,j);
    let r=ph_scratch(w);let impulse=r+24;
    metreVector(r,game_x(hitSpot)-game_x(p),game_y(hitSpot)-game_y(p),game_z(hitSpot)-game_z(p));
    let strength=2400+5400*cannon;let d=game_max(1,distance(from,to));
    metreVector(impulse,(game_x(to)-game_x(from))*strength/d,
        (game_y(to)-game_y(from))*strength/d,(game_z(to)-game_z(from))*strength/d);
    ph_cache_body(b);ph_impulse(b,r,impulse,0x3f800000,impulse+24);
}
fn breakSuit(a,from,to,instant,cannon){
    let w=debrisWorld;
    store64(a+40,load64(w+8));
    store64(bodyGroup(load64(a+40)),a);
    store64(a+32,tick+(tick==0));store64(a+48,0);gr_copy(a+56,hitSpot,24);
    let j=0;
    while j<kitParts {
        let p=pieceAt(a,j);let r=suitBox(a,j);
        let mass=load64(r+48);
        let id=ph_box_body_raw(w,1,0,0,0,game_ph_metres(mass),game_ph_metres(game_x(r+24)),
            game_ph_metres(game_y(r+24)),game_ph_metres(game_z(r+24)));
        store64(debrisOrder+(id-1)*8,ph_shape(w,id-1));
        inheritPose(w,id,p,instant);
        j=j+1;
    }
    transferImpact(w,a,partHit,from,to,cannon);
    j=1;while j<kitParts {separate(w,a,j,cannon);j=j+1;}
    worldSound(6,hitSpot,690+240*cannon,1610);
}

// A later projectile can spin a separated piece at the new contact point
// without releasing another set of bodies or registering another casualty.
fn strikePiece(a,j,from,to,cannon){
    transferImpact(debrisWorld,a,j,from,to,cannon);
    store64(a+48,0);
    worldSound(5,hitSpot,340,780+17*j);
}

// Pressure from a nearby impact and the loss of supporting ground both
// wake loose equipment. Distances are measured from each part, since the
// pieces can have travelled well outside the original suit's bounds.
fn disturbPieces(at,radius){
    wakePassengers(at,radius);
    if !unitHits {return 0;}
    let reach=radius*3/2+650;
    let i=0;
    while i<unitHits {
        let a=load64(debrisGroup(i));
        if down(a) {
            let j=0;
            while j<kitParts {
                let p=pieceAt(a,j);
                let x=game_x(p)-game_x(at);let z=game_z(p)-game_z(at);
                if game_abs(x)<reach && game_abs(z)<reach && x*x+z*z<reach*reach {
                    store64(a+48,0);
                    let y=game_y(p)-game_y(at);
                    let d=game_max(160,fixed3_root(dist2(x,y,z)));
                    if d<radius && load64(a+32)!=tick {
                        let push=(radius-d)*fixed3_root(6500000000/load64(suitBox(a,j)+48))/radius;
                        let b=pieceBody(a,j);let dv=ph_scratch(debrisWorld);
                        metreVector(dv,x*push/d,push,z*push/d);
                        ph_vadd(b+64,b+64,dv);
                    }
                }
                j=j+1;
            }
        }
        i=i+1;
    }
}

// Test the actual oriented support points against the changing terrain.
// Sample the local slope for the friction cone rather than assuming a flat
// floor. Body zero has no solver shape, only the contacts emitted here.
fn mudContacts(w,id){
    let s=ph_shape(w,id-1);
    if ph_lt(game_ph_metres(700),load64(s+200)) {return 0;}
    let v=ph_scratch(w);let normal=v+24;let k=0;
    while k<8 {
        let x=load64(s+72);let y=load64(s+80);let z=load64(s+88);
        if k&1 {x=ph_neg(x);}if k&2 {y=ph_neg(y);}if k&4 {z=ph_neg(z);}
        ph_vset(v,x,y,z);ph_rotate(v,s+120,v);ph_vadd(v,v,s+96);
        x=game_ph_mm(game_x(v));y=game_ph_mm(game_y(v));z=game_ph_mm(game_z(v));
        let depth=terrainAt(x,z)-y;
        if depth>= -1 {
            metreVector(normal,terrainAt(x-55,z)-terrainAt(x+55,z),110,
                terrainAt(x,z-55)-terrainAt(x,z+55));
            ph_normalize(normal,normal);
            ph_emit(w,0,id,v,normal,game_ph_metres(game_max(0,depth)));
        }
        k=k+1;
    }
}
// Surface contacts store their total normal impulse at +72. The strongest
// hard landing in each short group makes a single wet slap and a low spray.
fn landing(a,w,start,count){
    if tick-load64(a+104)<5 || tick-load64(a+32)<3 {return 0;}
    let best=0;let strength=0x40800000; // 4 N s
    let i=start;
    while i<count {
        let c=ph_contact(w,i);
        if load64(c+176) && ph_lt(strength,load64(c+72)) {best=c;strength=load64(c+72);}
        i=i+1;
    }
    if !best {return 0;}
    let x=game_ph_mm(load64(best+16));let z=game_ph_mm(load64(best+32));
    game_vector(a+80,x,terrainAt(x,z),z);store64(a+104,tick);
    let weight=game_min(300,game_ph_mm(strength)/160);
    worldSound(8+load64(best+8)%3,a+80,95+weight,1340-weight*2);
}
// A resting pile must wake when another suit lands on it, but a hit on
// the far side of the field should leave it alone. Merge only on an actual
// box contact and rebuild these small groups at the next game tick.
fn quietTicks(g){return load64(load64(g+8)+16);}
fn joinDebris(a,b){
    let x=load64(a+8);let y=load64(b+8);
    if x==y {return 0;}
    store64(x+16,game_min(load64(x+16),load64(y+16)));
    let i=0;
    while i<unitHits {
        let g=debrisGroup(i);
        if load64(g+8)==y {store64(g+8,x);}
        i=i+1;
    }
}
// The list of leftmost box bounds is nearly sorted between substeps.
// Stop at the rightmost bound of each box. The SDK tests the other axes
// and builds a contact manifold for each overlapping pair of oriented boxes.
fn collidePieces(w){
    if unitHits==1 {return ph_collide(w);}
    let end=debrisOrder+load64(w+16)*8;
    let i=debrisOrder+8;
    while i<end {
        let s=load64(i);let j=i;
        while j>debrisOrder && ph_lt(load64(s+192),load64(load64(j-8)+192)) {
            store64(j,load64(j-8));j=j-8;
        }
        store64(j,s);i=i+8;
    }
    store64(w+24,0);
    i=debrisOrder;
    while i<end {
        let a=load64(i);let right=load64(a+216);let j=i+8;
        while j<end && !ph_lt(right,load64(load64(j)+192)) {
            let b=load64(j);let before=load64(w+24);
            ph_collide_pair(w,a,b,ph_scratch(w));
            if load64(w+192) {return 0;}
            if load64(w+24)>before {joinDebris(bodyGroup(load64(a)),bodyGroup(load64(b)));}
            j=j+8;
        }
        i=i+8;
    }
    // A chain of resting parts can be woken by the last pair visited.
    // Discard contacts still asleep only after the whole sweep.
    i=0;let keep=0;
    while i<load64(w+24) {
        let c=ph_contact(w,i);
        if quietTicks(bodyGroup(load64(c)))<restTicks {
            if keep!=i {gr_copy(ph_contact(w,keep),c,104);}
            keep=keep+1;
        }
        i=i+1;
    }
    store64(w+24,keep);
    return 1;
}
fn cacheSuit(w,a){
    let id=load64(a+40);let end=id+kitParts;
    while id<end {
        ph_cache_body(ph_body(w,id));ph_cache_shape(w,ph_shape(w,id-1));
        id=id+1;
    }
}
fn applyForces(w,a,linear,angular){
    let id=load64(a+40);let end=id+kitParts;
    while id<end {
        let b=ph_body(w,id);
        ph_forces(w,b);
        ph_scale(b+64,b+64,linear);
        // Cap excessive spin on very thin accessories before integration.
        let spin=ph_vdot(b+88,b+88);let drag=angular;
        if ph_lt(0x44440000,spin) {drag=ph_mul(0x41e00000,ph_rsqrt(spin));}
        ph_scale(b+88,b+88,drag);
        mudContacts(w,id);id=id+1;
    }
}
// Same sequential impulse stages as ph_step. Detect contact before adding
// gravity so a newly woken box gets exactly the same substep as its neighbor.
fn stepDebris(w,linear,angular){
    let i=0;
    while i<unitHits {
        let g=debrisGroup(i);
        if quietTicks(g)<restTicks {cacheSuit(w,load64(g));}
        i=i+1;
    }
    if !collidePieces(w) {return 0;}
    let pairs=load64(w+24);
    i=0;
    while i<unitHits {
        let g=debrisGroup(i);
        store64(g+24,load64(w+24));
        if quietTicks(g)<restTicks {applyForces(w,load64(g),linear,angular);}
        i=i+1;
    }
    let n=load64(w+24);
    store64(debrisGroup(unitHits)+24,n);
    i=0;
    while i<n {
        let c=ph_contact(w,i);
        // The solver corrects overlap separately from kinetic velocity.
        // A slow stack still needs those corrections before it can sleep.
        if i<pairs && ph_lt(game_ph_metres(4),load64(c+64)) {
            store64(load64(bodyGroup(load64(c))+8)+16,-1);
        }
        ph_contact_prepare(w,c);i=i+1;
    }
    let pass=0;
    while n && pass<load64(w+168) {
        i=0;while i<n {ph_contact_solve(w,ph_contact(w,i));i=i+1;}
        pass=pass+1;
    }
    i=0;
    while i<unitHits {
        let g=debrisGroup(i);let a=load64(g);
        if quietTicks(g)<restTicks {
            let first=load64(g+24);let last=load64(debrisGroup(i+1)+24);
            if last>first {landing(a,w,first,last);}
            let j=0;
            while j<kitParts {
                fieldBody(w,pieceBody(a,j));
                if !ph_integrate(w,pieceBody(a,j)) {return 0;}
                j=j+1;
            }
        }
        i=i+1;
    }
    return !load64(w+192);
}
// Report motion to the connected group. Any speed above 8.4 cm/s or
// 0.55 radians/s restarts its 400 ms quiet period.
fn copyDebris(g){
    let a=load64(g);let j=0;
    while j<kitParts {
        let b=pieceBody(a,j);let p=pieceAt(a,j);
        if ph_lt(game_ph_metres(7),ph_vdot(b+64,b+64)) ||
           ph_lt(game_ph_metres(300),ph_vdot(b+88,b+88)) {store64(load64(g+8)+16,-1);}
        gr_copy(p+56,p,56);
        game_vector(p,game_ph_mm(load64(b+8)),game_ph_mm(load64(b+16)),game_ph_mm(load64(b+24)));
        game_vector(p+24,readQ(load64(b+32)),readQ(load64(b+40)),readQ(load64(b+48)));
        store64(p+48,readQ(load64(b+56)));j=j+1;
    }
}
fn stepPieces(){
    let w=debrisWorld;let i=0;let fastest=0;let active=0;
    while i<unitHits {
        let g=debrisGroup(i);let a=load64(g);
        store64(g+8,g);store64(g+16,load64(a+48));
        if quietTicks(g)<restTicks {
            active=1;let j=0;
            while j<kitParts {
                let v=pieceBody(a,j)+64;
                fastest=ph_max(fastest,ph_vdot(v,v));j=j+1;
            }
        }
        i=i+1;
    }
    if !active {return 0;}
    // 120 Hz normally, 240 Hz above 8 m/s and 480 Hz above 16 m/s.
    // Keep fast parts within about 7 cm of travel between contacts. The
    // square roots keep drag per frame unchanged as the step is halved.
    let steps=2;let dt=0x3c088889;let linear=0x3f7f9db2;let angular=0x3f7d70a4;
    while steps<8 && ph_lt(0x42800000,fastest) {
        steps=steps*2;dt=ph_mul(dt,0x3f000000);
        fastest=ph_mul(fastest,0x3e800000);
        linear=ph_sqrt(linear);angular=ph_sqrt(angular);
    }
    store64(w+120,dt);
    while steps {
        if !stepDebris(w,linear,angular) {
            debrisFaults=debrisFaults+1;
            i=0;while i<unitHits {store64(load64(debrisGroup(i))+48,restTicks);i=i+1;}
            return 0;
        }
        steps=steps-1;
    }
    i=0;
    while i<unitHits {
        let g=debrisGroup(i);
        if quietTicks(g)<restTicks {copyDebris(g);}
        i=i+1;
    }
    i=0;
    while i<unitHits {
        let g=debrisGroup(i);let a=load64(g);let quiet=quietTicks(g)+1;
        if quiet<=restTicks {store64(a+48,quiet);}
        if quiet==restTicks {
            let j=0;while j<kitParts {
                let p=pieceAt(a,j);gr_copy(p+56,p,56);
                gr_zero(pieceBody(a,j)+64,48);j=j+1;
            }
            cacheSuit(w,a);
        }
        i=i+1;
    }
    return 1;
}
