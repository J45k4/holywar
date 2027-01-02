// The last four infantry carry shoulder launchers. They use the squad's
// articulated armour and a separate, heavier box in place of the rifle.
global firstGunner=8;
global launchKit=0;
global launchers=0;
global footShots=0;
fn launcher(i){return launchers+(i-firstGunner)*16;}
fn initLaunchers(){
    launchKit=gr_zero(alloc(56),56);
    let i=0;
    while i<4 {
        let v=sa_s16(squadProfile+248+i*2);
        if v<=0 {return 0;}
        store64(launchKit+24+i*8,v);i=i+1;
    }
    launchers=alloc((unitCount-firstGunner)*16);
    return 1;
}
fn suitBox(a,j){
    if j==12 && a>=trooper(firstBreaker) && a<trooper(unitCount) {
        if a<trooper(firstGunner) {return breakerKit;}
        return launchKit;
    }
    return kit(j);
}
fn firstRocket(i){
    if i==8 {return -36;}
    if i==9 {return 25;}
    if i==10 {return -155;}
    return -95;
}
fn readyToFire(i){
    return tick>=firstRocket(i) && (tick-firstRocket(i))%252==0;
}
fn poseLauncher(i,a){
    // Stagger the firing lines. The two nearest teams bracket the ramp.
    let x= -5370;let z=50400;let duration=65;let target=18600;
    if i==9 {x=5270;z=51200;duration=67;target=22000;}
    if i==10 {x= -8600;z=32700;duration=50;target=16200;}
    if i==11 {x=10100;z=38300;duration=57;target=18400;}
    game_vector(a,x,terrainAt(x,z),z);
    store64(a+24,0);
    let weapon=launcher(i);
    let elapsed=tick-load64(weapon);
    let kick=0;
    if elapsed>=0 && elapsed<26 {kick=easeFlight(elapsed,4)-easeFlight(elapsed-4,22);}
    let lower=easeFlight(elapsed-35,65)-easeFlight(elapsed-147,66);
    if fuse || blastTicks {lower=game_max(lower,easeFlight(fuseDuration-fuse,54));}
    let breath=fixed3_sin(tick*449+71400*i);
    let heading=poseScratch;let spine=heading+32;let swing=spine+32;let tmp=swing+32;
    let hip=tmp+32;let shoulder=hip+24;let neck=shoulder+24;
    let aimX=spireX+fixed3_sin(tick*347+i*67000)/474;
    let aimY=altitude+target-10000+fixed3_cos(tick*614+i*45300)/422;
    let yaw=fixed3_atan2_mdeg(x-aimX,z-spireZ);
    axisQ(heading,1,yaw);
    let height=918+breath/141000-kick/38-lower/19;
    offsetPose(hip,a,heading,0,height,0);
    braceLeg(a,-1,hip,heading,height,165);
    braceLeg(a,1,hip,heading,height,165);
    composeQ(spine,heading,axisQ(tmp,0,-7400+kick*4-lower*6));
    attachPiece(a,0,hip,spine,0,980,0);
    attachPiece(a,13,hip,spine,0,980,0);
    offsetPose(shoulder,hip,spine,0,410,0);
    // Raise the tube to account for the drop during the powered leg.
    // Once fired there is no tracking. The weapon's actual rotation and
    // muzzle point, including its lateral shoulder offset, drive the shot.
    duration=poweredTicks(duration);
    let dx=aimX-game_x(shoulder);let dz=spireZ-game_z(shoulder);
    let dy=aimY-game_y(shoulder)-166+duration*(duration+1);
    let horizontal=fixed3_root(dx*dx+dz*dz);
    let pitch=fixed3_atan2_mdeg(dy,horizontal)+kick*6-lower*29;
    store64(weapon+8,fixed3_root(dist2(dx,dy,dz))/duration);
    composeQ(swing,heading,axisQ(tmp,0,pitch));
    attachPiece(a,12,shoulder,swing,-220,-166,74);
    composeQ(swing,heading,axisQ(tmp,0,pitch+29000));
    let j=8;while j<12 {attachPiece(a,j,shoulder,swing,0,1390,0);j=j+1;}
    offsetPose(neck,hip,spine,-16,550,-10);
    composeQ(swing,heading,axisQ(tmp,0,pitch*61/100-3800));
    attachPiece(a,1,neck,swing,0,1529,-14);
}
fn releaseRocket(i){
    if i<firstGunner || i>=unitCount || down(trooper(i)) {return 0;}
    let m=takeMissile();if !m {return 0;}
    let tube=pieceAt(trooper(i),12);
    let weapon=launcher(i);
    offsetPose(m,tube,tube+24,0,0,-game_z(launchKit+24));
    turnVector(m+24,tube+24,0,0,-load64(weapon+8),1);
    store64(weapon,tick);footShots=footShots+1;
    return igniteMissile(m,i);
}
fn infantrySupport(){
    let b=firstBreaker;
    while b<firstGunner {pressField(b);b=b+1;}
    if state!=LIVE || blastTicks || fuse {return 0;}
    let i=firstGunner;
    while i<unitCount {
        if readyToFire(i) {releaseRocket(i);}
        i=i+1;
    }
}
