// The soldier, controls, helmet and fuse run at 60 Hz. Slow the single
// battlefield simulation seen through the membrane, including impacts.
// Accumulate fractional ticks so the two hosts see identical trajectories.
global fieldLag=0;
global battleFraction=0;
global pendingSweep=0;
global fieldLoad=0;
global innerSide=0;
global fieldLimit=200;
global ports=0;
global closingPorts=24;
global nextClosing=0;
global transits=0;
global ricochets=0;
global ricochetSlots=7;

fn localTick(){return tick+fieldLag;}
fn resetField(){
    fieldLag=0;battleFraction=0;pendingSweep=0;
    fieldLoad=0;innerSide=0;
}
fn fieldRamp(x,span){
    let t=game_clamp(x*1000/span,0,1000);
    return t*t*(3000-2*t)/1000000;
}
fn senseField(){
    fieldLoad=0;innerSide=0;
    if state!=LIVE || blastTicks || aboard || spectator || craterView {return 0;}
    let gap=spireDistance()-fieldRadius;
    fieldLoad=fieldRamp(fieldHalfWidth-game_abs(gap),480);
    innerSide=fieldRamp(-gap,fieldHalfWidth);
}
fn advanceBattleClock(){
    let rate=1000;
    if state==LIVE && !spectator && !blastTicks {
        // Time recovers partway beneath the spire. The violent part of
        // the transition is confined to the two metres of moving field.
        rate=1000-410*innerSide/1000;
        rate=rate-(rate-260)*fieldLoad/1000;
    }
    battleFraction=battleFraction+rate;
    if battleFraction<1000 {fieldLag=fieldLag+1;return 0;}
    battleFraction=battleFraction-1000;tick=tick+1;return 1;
}

// Same cylinder and ellipsoidal crown as field_vertex.flex. The local metric
// turns both into a circle in XZ plus a scaled vertical distance above the seam.
fn shieldBase(){return altitude+hullTop*78/100;}
fn shieldCap(){return hullTop*22/100+4000;}
fn fieldGap(x,y,z){
    x=x-spireX;z=z-spireZ;
    let dy=game_max(0,y-shieldBase());
    let h=shieldCap();let r2=fieldRadius*fieldRadius;
    return x*x+z*z+dy*dy*r2/(h*h)-r2;
}
fn fieldGapAt(p,v,t){
    return fieldGap(game_x(p)+game_x(v)*t/1000000,game_y(p)+game_y(v)*t/1000000,
                    game_z(p)+game_z(v)*t/1000000);
}
// Even a glancing strike may leave both endpoints outside. Check the
// minimum of each quadratic piece before bisecting the first crossing.
fn fieldCrossing(p,v){
    let x=game_x(p)-spireX;let z=game_z(p)-spireZ;let y=game_y(p)-shieldBase();
    let dx=game_x(v);let dy=game_y(v);let dz=game_z(v);
    if game_abs(x)>fieldRadius+game_abs(dx) || game_abs(z)>fieldRadius+game_abs(dz) ||
       y>shieldCap()+game_abs(dy) || fieldGapAt(p,v,0)<=0 {return 0;}
    let end=1000000;
    if fieldGapAt(p,v,end)>0 {
        let dot=x*dx+z*dz;let speed=dx*dx+dz*dz;
        end=game_clamp(-dot*1000000/game_max(1,speed),0,1000000);
        if fieldGapAt(p,v,end)>0 {
            let h=shieldCap();let r2=fieldRadius*fieldRadius;
            dot=dot+y*dy*r2/(h*h);speed=speed+dy*dy*r2/(h*h);
            end=game_clamp(-dot*1000000/game_max(1,speed),0,1000000);
            if fieldGapAt(p,v,end)>0 {return 0;}
        }
    }
    let low=0;
    while end-low>1 {
        let mid=(end+low)/2;
        if fieldGapAt(p,v,mid)<=0 {end=mid;}else {low=mid;}
    }
    return end;
}

// From the inside there is at most one exit from this convex envelope.
fn fieldExit(p,v){
    if fieldGapAt(p,v,0)>0 || fieldGapAt(p,v,1000000)<=0 {return 0;}
    let lo=0;let hi=1000000;
    while hi-lo>1 {
        let mid=(lo+hi)/2;
        if fieldGapAt(p,v,mid)>0 {hi=mid;}else {lo=mid;}
    }
    return hi;
}
// Velocities are relative to the moving field, in mm per 60 Hz step.
// Below 12 m/s the film flows around a body and resists its motion.
// Faster objects rebound from its core, even on an oblique strike.
fn hardImpact(x,y,z){return dist2(x,y,z)>fieldLimit*fieldLimit;}
fn inFilm(x,y,z){
    let r2=fieldGap(x,y,z)+fieldRadius*fieldRadius;
    let minR=fieldRadius-fieldHalfWidth;let maxR=fieldRadius+fieldHalfWidth;
    return r2>=minR*minR && r2<=maxR*maxR;
}
fn fieldNormal(n,p,remaining){
    let h=shieldCap();
    let x=game_x(p)-spireX+driftX*remaining/1000000;
    let z=game_z(p)-spireZ+driftZ*remaining/1000000;
    let y=game_max(0,game_y(p)-shieldBase()+driftY*remaining/1000000)*fieldRadius*fieldRadius/(h*h);
    let d=game_max(1,fixed3_root(dist2(x,y,z)));
    return game_vector(n,x*1000000/d,y*1000000/d,z*1000000/d);
}
fn rebound(v,n,keep){
    let vx=game_x(v)-driftX;let vy=game_y(v)-driftY;let vz=game_z(v)-driftZ;
    let twice=2*(game_x(n)*vx+game_y(n)*vy+game_z(n)*vz)/1000000;
    game_vector(v,driftX+(vx-game_x(n)*twice/1000000)*keep/100,
                  driftY+(vy-game_y(n)*twice/1000000)*keep/100,
                  driftZ+(vz-game_z(n)*twice/1000000)*keep/100);
}
// Sweep a moving wall in its end-of-step frame. Slow projectiles lose
// momentum in the full band and can be pushed through it without breaking.
fn movingCrossing(p,v){
    let a=missileScratch+24;let relative=a+24;
    game_vector(a,game_x(p)+driftX,game_y(p)+driftY,game_z(p)+driftZ);
    let x=game_x(v)-driftX;let y=game_y(v)-driftY;let z=game_z(v)-driftZ;
    if !hardImpact(x,y,z) {
        if inFilm(game_x(a),game_y(a),game_z(a)) {
            let d=game_max(12,fixed3_root(dist2(x,y,z)));
            game_vector(v,driftX+x*12/d,driftY+y*12/d,driftZ+z*12/d);
        }
        return 0;
    }
    game_vector(relative,x,y,z);
    if fieldGapAt(a,relative,0)< -40000 {return fieldExit(a,relative);}
    return fieldCrossing(a,relative);
}

// Each feed opens a local aperture only as its own outgoing shell crosses.
// Store that contact in the moving frame. The opening follows the hull
// while it closes, and never exempts another round from a collision test.
fn firingPort(i){return ports+32*i;}
fn placeFiringPort(i,x,y,z){
    let at=firingPort(i);
    // Consecutive shells usually use the same opening. When the mount
    // swings, even one tick can see several exits many metres apart.
    // Let the old ring seal at its own position in the moving field.
    if tick-load64(at+24)<10 && dist2(x-game_x(at),y-game_y(at),z-game_z(at))>500*500 {
        gr_copy(firingPort(5+nextClosing),at,32);
        nextClosing=(nextClosing+1)%closingPorts;
    }
    game_vector(at,x,y,z);
    store64(at+24,tick);transits=transits+1;
}
fn openFiringPort(i,from,to){
    if collapsed || fieldGap(game_x(to),game_y(to),game_z(to))<=0 {return 0;}
    let p=missileScratch;let v=p+24;
    game_vector(p,game_x(from)+driftX,game_y(from)+driftY,game_z(from)+driftZ);
    if fieldGap(game_x(p),game_y(p),game_z(p))>0 {return 0;}
    game_vector(v,game_x(to)-game_x(p),game_y(to)-game_y(p),game_z(to)-game_z(p));
    let t=fieldExit(p,v);
    if !t {return 0;}
    placeFiringPort(i,game_x(p)+game_x(v)*t/1000000-spireX,game_y(p)+game_y(v)*t/1000000-altitude,
                      game_z(p)+game_z(v)*t/1000000-spireZ);
    return 1;
}

// The rifle's outbound leg is hitscan. Deflection leaves a much slower
// ballistic fragment with its own swept path. Keep the final clipped
// segment for one tick, including on oblique impacts at the foot.
fn ricochet(i){return ricochets+i*80;}
fn resetDeflections(){
    if !ports {ports=alloc((5+closingPorts)*32);ricochets=alloc(ricochetSlots*80);}
    gr_zero(ricochets,ricochetSlots*80);transits=0;nextClosing=0;
    let j=0;while j<5+closingPorts {store64(firingPort(j)+24,-10000);j=j+1;}
}
fn reflectRifle(){
    let b=ricochet(rifleBlocks%ricochetSlots);let v=b+24;
    gr_copy(b,shot,24);gr_copy(b+48,shot,24);
    let n=fieldNormal(missileScratch,shot,0);
    game_vector(v,game_freecam_fx(sight)*11/1000,game_freecam_fy(sight)*11/1000,
                 game_freecam_fz(sight)*11/1000);
    rebound(v,n,23);
    store64(b+72,1);
}
fn advanceRicochet(b){
    let elapsed=load64(b+72);
    if !elapsed {return 0;}
    if elapsed<0 || elapsed>36 {store64(b+72,0);return 0;}
    let v=b+24;let prev=b+48;
    gr_copy(prev,b,24);
    store64(v+8,game_y(v)-3);
    game_vector(b,game_x(prev)+game_x(v),game_y(prev)+game_y(v),game_z(prev)+game_z(v));
    let hit=groundContact(prev,b);
    // A round fired from under the spire can meet armour or the far side.
    // End the spent fragment there rather than letting it escape the field.
    let stop=0;
    if !collapsed && fieldGap(game_x(prev),game_y(prev),game_z(prev))< -40000 {
        stop=fieldExit(prev,v);
        if stop && (!hit || stop<hit) {
            game_vector(b,game_x(prev)+game_x(v)*stop/1000000,game_y(prev)+game_y(v)*stop/1000000,
                          game_z(prev)+game_z(v)*stop/1000000);
            hit=0;
        }
        if insideSkin(game_x(b),game_y(b),game_z(b)) {stop=1;}
    }
    if hit {earthStrike(b,distance(sight,b),0);}
    if hit || stop {store64(b+72,-1);}else {store64(b+72,elapsed+1);}
}
fn stepDeflections(){
    if !rifleBlocks && !personalBlocks {return 0;}
    let j=0;while j<ricochetSlots {advanceRicochet(ricochet(j));j=j+1;}
}

// Loose armour, ejected riders and ship sections share the same medium.
// In the rigid solver velocities are metres/second and dt can change with
// the substep rate. Apply viscosity or reflect the incoming velocity before
// integration. Ignore deck-local bodies and the debris of a collapsed field.
fn fieldBody(w,b){
    if collapsed {return 0;}
    let extent=game_ph_metres(fieldRadius+fieldHalfWidth+3200);
    if ph_lt(extent,load64(b+24)&0x7fffffff) || ph_lt(extent,load64(b+8)&0x7fffffff) {return 0;}
    let x=game_ph_mm(load64(b+8));let y=game_ph_mm(load64(b+16));let z=game_ph_mm(load64(b+24));
    if !inFilm(x,y,z) {return 0;}
    let v=b+64;let dt=load64(w+120);
    let dx=game_ph_mm(game_x(v))-driftX*60;
    let dy=game_ph_mm(game_y(v))-driftY*60;
    let dz=game_ph_mm(game_z(v))-driftZ*60;
    if dist2(dx,dy,dz)<=fieldLimit*fieldLimit*3600 {
        // About one tenth of a second to lose two thirds of the impulse.
        let drag=ph_sub(0x3f800000,ph_mul(dt,0x41200000));
        ph_scale(v,v,drag);ph_scale(b+88,b+88,drag);
        return 0;
    }
    let before=fieldGap(x,y,z);
    let after=fieldGap(x+game_ph_mm(ph_mul(dt,game_x(v))),y+game_ph_mm(ph_mul(dt,game_y(v))),
                        z+game_ph_mm(ph_mul(dt,game_z(v))));
    if (before>0)==(after>0) {return 0;}
    let p=missileScratch;let n=p+24;
    game_vector(p,x,y,z);fieldNormal(n,p,0);
    let twice=2*(game_x(n)*dx+game_y(n)*dy+game_z(n)*dz)/1000000;
    ph_vset(v,game_ph_metres(driftX*60+(dx-game_x(n)*twice/1000000)*67/100),
              game_ph_metres(driftY*60+(dy-game_y(n)*twice/1000000)*67/100),
              game_ph_metres(driftZ*60+(dz-game_z(n)*twice/1000000)*67/100));
    return 1;
}
