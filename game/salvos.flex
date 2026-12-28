// Each luminous streak has one ballistic body. The renderer reads the same
// previous and current endpoints that the terrain and player sweeps use.
// Head, launch point, aim at launch, previous head, tick, status, arc, body hit,
// passed listener. A body hit excludes splash damage from the same tracer.
// A negative status retains the clipped final segment for one impact frame.
global rounds=0;
global roundBytes=136;
global previousFeet=0;
global previousEar=0;
global passPoint=0;
global strikes=0;
global splashInfo=0;
global launched=0;
global slots=24;
global burstFlight=36;
global burstTicks=78;
global sweepLength=18000;
global splashRadius=1800;
global sweepGun=-1;
global sweepStart=0;
global sweepHit=0;
global dodged=0;
global laneX=0;
global laneZ=0;
global alongX=0;
global alongZ=0;

// Stagger the five feeds by half a second. Only the aim changes for a
// directed pass. Cadence, muzzle, flight, impacts and sound are shared.
fn burstPhase(i,when){return (when+i*30+12)%150;}
fn beginSweep(i){
    // Take one lead estimate for the entire belt. Walk the impacts outward
    // from the spire so strafing, even after the first splash, beats the pass.
    let x=game_x(player)+speedX*60;
    let z=game_z(player)+speedZ*60;
    let d=game_max(1,fixed3_root(x*x+z*z));
    alongX=x*1000000/d;alongZ=z*1000000/d;
    let start=game_max(fieldRadius,d-11500);
    laneX=alongX*start/1000000;laneZ=alongZ*start/1000000;
    if !clearShot(i,laneX,laneZ) {return 0;}
    sweepGun=i;sweepStart=tick;sweepHit=0;
    turnMachine(i);
    return 1;
}
fn aimSweep(i,when){
    let t=game_clamp(when-sweepStart,0,burstTicks-1);
    let run=t*sweepLength/(burstTicks-1);
    let drift=fixed3_sin(t*81230+i*61800)*280/1000000;
    let x=laneX+(alongX*run+alongZ*drift)/1000000;
    let z=laneZ+(alongZ*run-alongX*drift)/1000000;
    aimMount(i,game_clamp(x,-96000,96000),game_clamp(z,-87000,106000));
}
fn roundAt(i,j){return rounds+(i*slots+j)*roundBytes;}
fn splashAt(i){return strikes+i*32;}
fn splashHistory(i,j){return strikes+(5+16*i+j)*32;}
fn roundPosition(b,t,out){
    let a=b+24;let p=b+48;
    let n=burstFlight;
    let arch=4*load64(b+112)*t*(n-t)/(n*n);
    game_vector(out,game_x(a)+(game_x(p)-game_x(a))*t/n,
        game_y(a)+(game_y(p)-game_y(a))*t/n+arch,
        game_z(a)+(game_z(p)-game_z(a))*t/n);
}
fn launch(i,t){
    let j=0;
    while j<slots && load64(roundAt(i,j)+104) {j=j+1;}
    if j==slots {return 0;}
    let b=roundAt(i,j);
    gr_copy(b+24,muzzle(i),24);gr_copy(b+48,aimPoint(i),24);
    store64(b+96,t);store64(b+104,1);
    store64(b+112,game_min(3000,distance(b+24,b+48)*33/1000));
    store64(b+120,0);store64(b+128,0);
    roundPosition(b,tick-t,b);
    roundPosition(b,game_max(0,tick-t-1),b+72);
    store64(station(i)+144,t);
    if t>=0 {cannonShot(i);}
    launched=launched+1;
    return b;
}
fn clearSalvos(){
    resetSound();
    if !rounds {
        rounds=alloc(5*slots*roundBytes);strikes=alloc(85*32);splashInfo=alloc(5*8);
        previousFeet=alloc(24);previousEar=alloc(24);passPoint=alloc(24);
    }
    gr_zero(rounds,5*slots*roundBytes);gr_zero(strikes,85*32);gr_zero(splashInfo,5*8);
    let j=0;
    while j<85 {store64(strikes+j*32+24,-1000);j=j+1;}
    j=0;while j<5 {store64(station(j)+144,-1000);j=j+1;}
    launched=0;sweepGun=-1;sweepStart=0;sweepHit=0;dodged=0;
}
fn loadSalvos(){
    clearSalvos();
    let i=0;
    while i<5 {
        // Deploy into an ongoing barrage. The first volley hits on tick 8.
        let t=8-burstFlight;
        while t<=0 {
            mountPose(i,t);
            launch(i,t);
            t=t+2;
        }
        i=i+1;
    }
}
// Stop the player's motion at the same instant a tracer meets the terrain.
// The remainder of a sidestep cannot run into an already spent round.
fn axisAt(from,to,until){
    if until==1000000 {return load64(to);}
    return load64(from)+(load64(to)-load64(from))*until/1000000;
}
// Test the clipped segment in the moving player's frame, including a strafe
// or jump that crosses the tracer between two simulation ticks.
// A near miss can shake the camera, but only a real hit takes health.
fn passPlayer(i,b,until){
    if state!=LIVE || load64(b+120) {return 0;}
    let p=b+72;
    let x=game_x(p)-game_x(previousFeet);
    let y=game_y(p)-game_y(previousFeet);
    let z=game_z(p)-game_z(previousFeet);
    if y>8200 {return 0;}
    let dx=game_x(b)-axisAt(previousFeet,player,until)-x;
    let dy=game_y(b)-axisAt(previousFeet+8,player+8,until)-y;
    let dz=game_z(b)-axisAt(previousFeet+16,player+16,until)-z;
    let t=game_clamp(-(x*dx+z*dz)*10000/game_max(1,dx*dx+dz*dz),0,10000);
    // If closest horizontal approach is above or below the body, use the
    // closest point to that end cap, including nearly vertical shots.
    let h=y+t*dy/10000;
    let tip=game_clamp(h,300,1520);
    if tip!=h {
        t=game_clamp(-(x*dx+(y-tip)*dy+z*dz)*10000/game_max(1,dist2(dx,dy,dz)),0,10000);
    }
    h=y+t*dy/10000;
    let d=fixed3_root(dist2(x+t*dx/10000,h-game_clamp(h,300,1520),z+t*dz/10000));
    if d<2400 {shake=game_max(shake,(2400-d)/5);}
    if d>340 {return 0;}
    store64(b+120,1);
    wound(i,12);
    return 1;
}
// Minimize distance in the moving listener's frame. Only a closest point
// on the actual, soil-clipped segment can whistle past. Never extrapolate
// through the ground or trigger a second time on the way out.
fn passEar(b,until) {
    if state!=LIVE || load64(b+120) || load64(b+128) || !mixer || silent {return 0;}
    let from=b+72;
    let x=game_x(from)-game_x(previousEar);
    let y=game_y(from)-game_y(previousEar);
    let z=game_z(from)-game_z(previousEar);
    let dx=game_x(b)-axisAt(previousEar,sight,until)-x;
    let dy=game_y(b)-axisAt(previousEar+8,sight+8,until)-y;
    let dz=game_z(b)-axisAt(previousEar+16,sight+16,until)-z;
    let span=dist2(dx,dy,dz);
    let along=-(x*dx+y*dy+z*dz);
    if !span || along<0 || along>span {return 0;}
    store64(b+128,1);
    let t=along*10000/span;
    let d=fixed3_root(dist2(x+dx*t/10000,y+dy*t/10000,z+dz*t/10000));
    if d>=9000 {return 0;}
    game_vector(passPoint,game_x(from)+(game_x(b)-game_x(from))*t/10000,
        game_y(from)+(game_y(b)-game_y(from))*t/10000,
        game_z(from)+(game_z(b)-game_z(from))*t/10000);
    return flybySound(passPoint,d);
}
fn strikeGround(i,b,until){
    let x=game_x(b);let z=game_z(b);
    let radius=1050+(i*193+tick*139)%390;
    let depth=397+(i*73+tick*91)%121;
    if crater(x,z,radius,depth) {disturbPieces(b,radius);}
    let spot=splashAt(i);
    gr_copy(spot,b,24);store64(spot+24,tick);
    let info=splashInfo+i*8;
    let at=load64(info);
    gr_copy(splashHistory(i,at),spot,32);
    store64(info,(at+1)%16);
    if state!=LIVE {return 0;}
    let dx=x-axisAt(previousFeet,player,until);
    let dz=z-axisAt(previousFeet+16,player+16,until);
    let d=fixed3_root(dx*dx+dz*dz);
    if d<23100 {
        // Count each tracer once. A direct hit cannot also hurt the player
        // with its splash, even when it flies on for several more ticks.
        if d<splashRadius && !load64(b+120) {wound(i,6-6*d/splashRadius);}
        shockAt(b,dx,dz,d);
        earthStrike(b,d,1);
    }
}
fn advanceRound(i,b){
    if load64(b+104)<=0 {store64(b+104,0);return 0;}
    gr_copy(b+72,b,24);
    // Never retarget a round in flight. If the floor has fallen away, the
    // same trajectory continues past its original aim until it meets soil.
    roundPosition(b,tick-load64(b+96),b);
    let hit=groundContact(b+72,b);
    let until=hit;if !hit {until=1000000;}
    // Autocannon rounds penetrate the kit and continue to their own crater.
    hitTrooper(b+72,b,until);
    passPlayer(i,b,until);
    passEar(b,until);
    if hit {
        store64(b+104,-1);
        strikeGround(i,b,until);
    }
    return hit;
}
fn rollSalvos(){
    let i=0;
    while i<5 {
        let flying=0;let j=0;
        while j<slots {
            let b=roundAt(i,j);
            if load64(b+104) {
                advanceRound(i,b);
                if load64(b+104)>0 {flying=1;}
            }
            j=j+1;
        }
        let g=station(i);
        if load64(g+152) {
            // Short gaps in each burst keep the stream moving at 30 fps.
            if tick%2==0 && (tick/2+3*i)%9!=8 {launch(i,tick);}
        }else if i==sweepGun && !flying {
            // A jam can shorten a pass. Score it only once all its actual
            // rounds have met the ground, including any delayed by craters.
            if state==LIVE && !sweepHit && load64(g+144)>=sweepStart {dodged=dodged+1;}
            sweepGun=-1;
        }
        i=i+1;
    }
}
