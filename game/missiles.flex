// Fixed 60 Hz. Tip coordinates in mm, velocity in mm/tick. Each launch
// owns one continuous flight, a moving shield sweep and one ground hit.
// 0 tip, 24 velocity, 48 phase, 56 launch tick, 64 field tick, 72 ground
// tick, 80 reflection point, 104 normal, 128 sample count, 136 source (0..5 ship, 8..11 soldier),
// 144..1167 circular history of the last 32 actual trajectory samples.
// 1168 original tip, 1192 original velocity for fixed exhaust and backblast.
global missiles=0;
global missileSlots=24;
// 1216 roll phase, spin per tick, remaining motor lifetime at impact,
// 1240 instantaneous nose, 1264 throttle, 1272 speed retention percent.
global missileBytes=1280;
global missileScratch=0;
global firedMissiles=0;
global shieldHits=0;
global missileHits=0;
global airFaults=0;
fn missile(i){return missiles+i*missileBytes;}
// Preserve the launch windows and aim points. Both types of motor now
// cover a given path in roughly 57 percent of the original flight time.
fn poweredTicks(n){return game_max(1,(n*4+3)/7);}
fn resetMissiles(){
    if !missiles {missiles=alloc(missileSlots*missileBytes);missileScratch=alloc(72);}
    gr_zero(missiles,missileSlots*missileBytes);
    firedMissiles=0;footShots=0;shieldHits=0;missileHits=0;airFaults=0;
}
fn smokeSample(m){
    let count=load64(m+128);
    let p=m+144+(count%32)*32;
    gr_copy(p,m,24);store64(p+24,tick);
    store64(m+128,count+1);
}
fn takeMissile(){
    let j=0;
    while j<missileSlots && load64(missile(j)+48) {j=j+1;}
    if j==missileSlots {airFaults=airFaults+1;return 0;}
    return missile(j);
}
fn igniteMissile(m,i){
    gr_copy(m+1168,m,48);gr_zero(m+1216,64);
    store64(m+48,1);store64(m+56,tick);store64(m+64,-10000);store64(m+72,-10000);
    gr_zero(m+80,56);store64(m+136,i);
    firedMissiles=firedMissiles+1;smokeSample(m);
    if i>=firstGunner {
        worldSound(23,m,610,1270+37*(i-firstGunner));
        worldSound(1,m,345,680);
    }else {worldSound(23,m,498,929+(game_abs(tick)*139)%170);}
    return m;
}
fn releaseMissile(i,rail,x,y,z,duration){
    if i<0 || i>=shipCount-1 || shipLost(i) || landed(i) {return 0;}
    let s=lander(i);
    if game_y(s)-terrainAt(game_x(s),game_z(s))<700 {return 0;}
    let m=takeMissile();if !m {return 0;}
    offsetPose(m,s,s+24,rail*2980,1520,-2930);
    duration=poweredTicks(duration);
    // Compensate for the powered leg's two mm/tick gravity increment.
    game_vector(m+24,(x-game_x(m))/duration,(y-game_y(m))/duration+duration+1,(z-game_z(m))/duration);
    return igniteMissile(m,i);
}
fn bounceMissile(m,part){
    let v=m+24;let p=m+80;let n=m+104;
    game_vector(p,game_x(m)+game_x(v)*part/1000000,game_y(m)+game_y(v)*part/1000000,
               game_z(m)+game_z(v)*part/1000000);
    fieldNormal(n,p,1000000-part);
    // A hard rebound damages the nozzle. Contact point and launch time
    // determine the roll direction and residual thrust for this projectile.
    // Replays, skips and the two hosts see exactly the same misfire.
    let key=game_abs(fixed3_sin(game_x(p)*347+game_y(p)*821-game_z(p)*149+tick*19783));
    let spin=7020+key%6683;
    if key&32 {spin= -spin;}
    let keep=76+key%15;
    store64(m+1216,key%360000);store64(m+1224,spin);
    store64(m+1232,48+(key/31)%37);store64(m+1272,keep);
    rebound(v,n,keep);
    gr_copy(m+1240,v,24);fixed3_normalize(m+1240);store64(m+1264,1000);
    gr_copy(m,p,24);smokeSample(m);
    store64(m+48,2);store64(m+64,tick);shieldHits=shieldHits+1;
    worldSound(24,p,724,898+game_abs(tick)*67%245);
}
// The damaged motor rolls around the contact normal. Its pulses bend
// the flight path and turn the visible body and exhaust with it.
fn tumbleRocket(m,age){
    let n=m+104;let v=m+24;let nose=m+1240;
    let spin=load64(m+1224);let phase=load64(m+1216);
    let fuel=load64(m+1232)-age;
    let thrust=0;
    if fuel>0 {
        let wobble=fixed3_sin(spin*age/2+load64(m+56)*9180);
        phase=phase+spin+spin*wobble/2600000;
        store64(m+1216,phase);
        let pulse=game_clamp(610+fixed3_cos(phase*3/2+age*6630)/1620,48,1000);
        thrust=pulse*game_min(fuel,21)/21;
    }
    store64(m+1264,thrust);
    // Drag eases off when the motor cuts and the casing lines up with
    // the flight path. Apply gravity separately in advanceMissile.
    let speed=fixed3_root(dist2(game_x(v),game_y(v),game_z(v)));
    let drag=game_max(825,999-speed/85);
    if fuel<=0 {drag=game_max(825,1000-speed/240);}
    let vx=game_x(v)*drag/1000;let vy=game_y(v)*drag/1000;let vz=game_z(v)*drag/1000;
    game_vector(nose,vx,vy,vz);fixed3_normalize(nose);
    if thrust {
        let tx=game_z(n);let tz= -game_x(n);
        let size=fixed3_root(tx*tx+tz*tz);
        if !size {tx=1000000;size=1000000;}
        tx=tx*1000000/size;tz=tz*1000000/size;
        let c=fixed3_cos(phase);let s=fixed3_sin(phase);
        let x=(tx*c+tz*game_y(n)/1000000*s)/1000000;
        let z=(tz*c-tx*game_y(n)/1000000*s)/1000000;
        // The damaged fins gradually pitch the rocket down. Roll can
        // still kick it up or sideways, especially just after contact.
        let cant=75000+(game_abs(spin)-7020)*25;
        let y=game_min(1000000,size)*s/1250000-cant-game_min(age,40)*25000;
        game_vector(nose,game_x(nose)/2+x,game_y(nose)/2+y,game_z(nose)/2+z);
        fixed3_normalize(nose);
        // Steering only changes direction. Rescale to the speed left
        // after drag plus the forward component of the sputtering motor.
        let turn=35+thrust*80/1000;
        vx=vx+x*turn/1000000;vy=vy+y*turn/1000000;vz=vz+z*turn/1000000;
        let length=game_max(1,fixed3_root(dist2(vx,vy,vz)));
        let forward=speed*drag/1000+thrust/70;
        vx=vx*forward/length;vy=vy*forward/length;vz=vz*forward/length;
        if age==5 || age==29 {worldSound(23,m,285,1590+game_abs(spin)/49);}
    }
    game_vector(v,vx,vy,vz);
}
fn missileRadius(when){return 2340+(game_abs(when)*379)%560;}
fn missileDepth(when){return 875+game_abs(when)*23%235;}
// Release an intact suit caught over the collapsing bowl. Apply the
// impulse away from this impact through its torso, using the current pose.
fn blastSquad(at,radius){
    if state!=LIVE {return 0;}
    let i=0;
    let count=combatants();
    while i<count {
        let a=trooper(i);
        // The hull protects passengers from ground splashes.
        let exposed=i<unitCount || load64(manifests+(i-unitCount)*96)!=ON_DECK;
        if exposed && !down(a) && distance(a,at)<radius {
            if i>=unitCount {passengerHits=passengerHits+1;}
            unitHit=i;partHit=0;unitHits=unitHits+1;
            gr_copy(hitSpot,pieceAt(a,0),24);
            breakSuit(a,at,hitSpot,1000000,1);
        }
        i=i+1;
    }
}
fn missileImpact(m){
    store64(m+48,3);store64(m+72,tick);
    missileHits=missileHits+1;smokeSample(m);
    let x=game_x(m);let z=game_z(m);
    let r=missileRadius(tick);
    if !digCrater(x,z,r,missileDepth(tick),missileHits+10000) {airFaults=airFaults+1;return 0;}
    disturbPieces(m,r);blastSquad(m,r);
    if rigidCount {disturbWreck(m,r*3/2);}
    kickGround(x,z,3650,1650);
    worldSound(25,m,745,861+game_abs(tick)*107%230);
    if state==LIVE && tick>0 {
        let d=planarDistance(player,m);
        shockAt(m,x-game_x(player),z-game_z(player),d);
        if d<3600 {wound(-2,1+(3600-d)*29/3600);}
    }
}
fn advanceMissile(m){
    let phase=load64(m+48);
    if !phase {return 0;}
    if phase==3 {
        if tick-load64(m+72)>116 {store64(m+48,0);}
        return 0;
    }
    let v=m+24;let end=missileScratch;
    let g=2;
    if phase==2 {
        // Free fall at the same 9.81 m/s² as the wreckage. Distribute
        // 109 mm/tick of velocity change over 40 steps without drift.
        let age=tick-load64(m+64);
        tumbleRocket(m,age);
        g=(age*109+20)/40-((age-1)*109+20)/40;
    }
    store64(v+8,game_y(v)-g);
    let part=0;
    if !collapsed {part=movingCrossing(m,v);}
    game_vector(end,game_x(m)+game_x(v),game_y(m)+game_y(v),game_z(m)+game_z(v));
    let hit=groundContact(m,end);
    // A ridge at the foot of the curtain may be closer than the shield.
    if part && (!hit || part<hit) {
        bounceMissile(m,part);
        let remain=1000000-part;
        game_vector(end,game_x(m)+game_x(v)*remain/1000000,
                    game_y(m)+game_y(v)*remain/1000000,game_z(m)+game_z(v)*remain/1000000);
        hit=groundContact(m,end);
    }
    gr_copy(m,end,24);
    if hit {missileImpact(m);}
    else if !part && (tick-load64(m+56))%2==0 {smokeSample(m);}
}
// The leading pair opens fire first. Each shot uses a rail on the clear
// side of the nose, especially when firing across the approach path.
fn airSupport(){
    if state!=LIVE || blastTicks || fuse {return 0;}
    // Approach fire starts high above the plain. The shield throws
    // rounds back into the mud while the player is still on the ramp.
    if tick<0 {
        if tick== -315 {releaseMissile(0,-1,700,32700,1600,88);}
        if tick== -282 {releaseMissile(1,-1,25600,0,18000,82);}
        if tick== -248 {releaseMissile(2,-1,-800,16600,800,72);}
        if tick== -217 {releaseMissile(1,1,-1900,12400,1000,75);}
        if tick== -197 {releaseMissile(0,1,-20700,0,25800,68);}
        if tick== -174 {releaseMissile(3,-1,900,11700,2700,70);}
        if tick== -152 {releaseMissile(1,-1,17700,0,28500,62);}
        if tick== -132 {releaseMissile(0,1,2400,8200,2400,58);}
        if tick== -111 {releaseMissile(2,1,-17500,0,31900,58);}
        if tick== -91 {releaseMissile(1,1,-1800,6800,3000,54);}
        if tick== -75 {releaseMissile(0,-1,650,21000,1700,43);}
        if tick== -56 {releaseMissile(3,-1,15900,0,21700,61);}
        if tick== -31 {releaseMissile(2,1,1450,12800,3100,56);}
        if tick== -18 {releaseMissile(1,-1,16400,0,19700,43);}
        return 0;
    }
    if tick==3 {releaseMissile(0,1,1600,20600,1840,39);}
    if tick==13 {releaseMissile(1,-1,-1900,11900,3200,39);}
    if tick==17 {releaseMissile(2,1,-15700,0,20800,58);}
    if tick==34 {releaseMissile(0,-1,-2900,15700,4320,44);}
    if tick==52 {releaseMissile(1,-1,15800,0,24100,40);}
    if tick==71 {releaseMissile(3,-1,1650,13800,3010,59);}
    if tick==92 {releaseMissile(0,1,2200,19100,3650,41);}
    if tick==121 {releaseMissile(1,-1,-2700,10500,2270,43);}
    // The high port transport reaches for the rounded crown.
    if tick==135 {releaseMissile(4,1,-1440,altitude+hullTop*9/10,2370,74);}
    if tick==190 {releaseMissile(5,1,-2050,33800,2840,77);}
    if tick==213 {releaseMissile(4,1,-15900,0,19400,60);}
    if tick==237 {releaseMissile(4,1,-1120,26100,3910,63);}
    if tick==263 {releaseMissile(5,1,15200,0,32100,58);}
    if tick==335 {releaseMissile(5,1,1690,29200,3190,74);}
    if tick==352 {releaseMissile(4,1,-1220,13600,-3670,66);}
    // A final pair crosses above the ground teams. A landed ship
    // never renews its fire, even if an impact later disturbs its pad.
    if tick==427 {releaseMissile(5,-1,19400,0,26000,52);}
    if tick==496 {releaseMissile(4,-1,-2150,15400,3480,64);}
    if tick==628 {releaseMissile(5,-1,1820,23100,1390,75);}
}
fn stepFleet(){
    if !airActive {return 0;}
    updateDrives();
    let i=0;
    while i<missileSlots {advanceMissile(missile(i));i=i+1;}
    airSupport();infantrySupport();
}
