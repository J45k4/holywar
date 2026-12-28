// The same deterministic 60 Hz simulation runs on the native and WebAssembly hosts.
// Flexscript game units are millimetres, millidegrees and ticks.
import "../flexscript/libs/game.flex";
import "shock.flex";
import "sound.flex";
import "terrain.flex";
import "stance.flex";
import "wreck.flex";
import "mission.flex";
import "salvos.flex";
import "squad.flex";

global TITLE=0;
global LIVE=1;
global PAUSE=2;
global WON=3;
global LOST=4;
global state=0;
global player=0;
global ground=0;
global sight=0;
global input=0;
global clock60=0;
global tick=0;
global age=0;
global trackCollapse=1;
global missionTicks=0;
global hud=1;
global silent=0;
global ADS=0;
global sprint=0;
global recoil=0;
global speedX=0;
global speedZ=0;
global stride=0;
global moving=0;
global hp=100;
global ammo=30;
global refill=0;
global cooldown=0;
global fired=0;
global hits=0;
global hitAge=999;
global hurtFlash=0;
global shot=0;
global shotKind=0;
global focused=-1;
global gun=0;
global profile=0;
global beacon=0;
global altitude=10000;
global hullTop=0;
global hullRadius=0;
global fieldRadius=0;
global traceDepth=0;

// Mesh header is shared with tools/import_cad.py. The simulation takes its
// local axes, ray targets, barrel lengths and hull radius from PuppyCAD.
fn assetWord(ptr) {return (sa_u32(ptr)^2147483648)-2147483648;}
fn vectorFromFile(out,p) {return game_vector(out,assetWord(p),assetWord(p+4),assetWord(p+8));}
fn dist2(x,y,z) {return x*x+y*y+z*z;}
fn distance(a,b) {return fixed3_root(dist2(game_x(a)-game_x(b),game_y(a)-game_y(b),game_z(a)-game_z(b)));}
// Mount record: rest pivot, tip offset, world pivot, tip, destination,
// remaining integrity, jam tick, length, last launch tick and firing flag.
fn station(i) {return gun+160*i;}
fn integrity(i) {return load64(station(i)+120);}
fn jammedAt(i) {return load64(station(i)+128);}
fn gunPos(i) {return station(i)+48;}
fn muzzle(i) {return station(i)+72;}
fn aimPoint(i) {return station(i)+96;}
fn spireHeader() {
    if !profile {profile=alloc(256);}
    return profile;
}
fn startEngine() {
    if !profile || sa_u32(profile)!=0x4853454d || sa_u32(profile+12)!=32 {return 0;}
    hullTop=assetWord(profile+188);hullRadius=assetWord(profile+192);
    if hullTop<2000 || hullTop>100000 || hullRadius<1000 || hullRadius>20000 {return 0;}
    fieldRadius=hullRadius+5000;
    if !initSquad() {return 0;}
    gun=alloc(800);beacon=alloc(24);
    let i=0;
    while i<5 {
        let rec=station(i);let file=profile+16+i*32;
        vectorFromFile(rec,file);
        let x=assetWord(file+16)-game_x(rec);
        let y=assetWord(file+20)-game_y(rec);
        let z=assetWord(file+24)-game_z(rec);
        game_vector(rec+24,x,y,z);
        let extent=fixed3_root(dist2(x,y,z));
        if extent<100 || extent>8000 || game_y(rec)<0 || game_y(rec)>hullTop {return 0;}
        store64(rec+136,extent);
        i=i+1;
    }
    player=game_character(0,0,59000,300,1820);
    ground=game_solids(5);
    let base= -pitDepth-1200;
    game_solid(ground,-90000,base-900,-90000,90000,base,110000);
    game_solid(ground,-90000,base,-90000,-80000,9000,110000);
    game_solid(ground,80000,base,-90000,90000,9000,110000);
    game_solid(ground,-90000,base,-90000,90000,9000,-80000);
    game_solid(ground,-90000,base,101000,90000,9000,110000);
    sight=game_freecam(0,1500,59000,0,19600,5200);
    shot=alloc(24);input=game_input();clock60=game_clock(60,8);
    resetGame(TITLE);
    return 1;
}

fn aimMount(i,x,z) {
    let g=station(i);let p=gunPos(i);let target=aimPoint(i);
    game_vector(target,x,terrainAt(x,z),z);
    let length=game_max(distance(target,p),1);
    let barrel=load64(g+136);
    game_vector(muzzle(i),game_x(p)+(x-game_x(p))*barrel/length,
        game_y(p)+(game_y(target)-game_y(p))*barrel/length,game_z(p)+(z-game_z(p))*barrel/length);
}
// The low guns rake the approach and the upper guns cover the flanks.
// A gun can instead walk this very same burst across the player's route.
fn mountPose(i,when) {
    let g=station(i);let p=gunPos(i);
    if !collapsed && !integrity(i) && tick-jammedAt(i)>=jamDuration {
        store64(g+120,mountHealth);
    }
    game_vector(p,game_x(g),game_y(g)+altitude,game_z(g));
    let side=1;if game_x(g)<0 {side=-1;}
    let across=46000;
    let depth=20000;
    if i==0 {across=66000;depth=13500;}
    if i==1 {across=40000;depth=11000;}
    if i==2 {across=18400;depth=26400;}
    if i==3 {across=7900;depth=32800;}
    if i==4 {across=21000;depth=20400;}
    let x=side*across+fixed3_sin(when*780+87000*i)*5/1000;
    let z=depth+fixed3_cos(when*523+67000*i)*5/1000;
    if i==3 {x= -2600+fixed3_sin(when*1120-61000)*116/10000;}
    if i==4 {x=4800+fixed3_cos(when*910-31000)*186/10000;}
    let phase=burstPhase(i,when);
    let firing=integrity(i)>0 && (phase<burstTicks || when<18);
    store64(g+152,firing);
    if firing && !phase && state==LIVE && sweepGun<0 && when>=60 &&
       spireDistance()>fieldRadius && clearShot(i,game_x(player),game_z(player)) {beginSweep(i);}
    if sweepGun==i {aimSweep(i,when);}
    else {aimMount(i,x,z);}
}
fn moveSpire() {
    if blastTicks {
        // The hull is intact while the pressure front crosses open air.
        if age<blastTicks {return 0;}
        if !collapsed {
            collapsed=1;splitSpire();
        }
        if wreckLaunched<wreckCount {liftSections((age-blastTicks)*ruptureStep);}
        if age>blastTicks {fallWreck();}
        return 0;
    }
    altitude=10000+fixed3_sin(tick*365)*340/1000000;
    vectorFromFile(beacon,profile+176);
    store64(beacon+8,game_y(beacon)+altitude);
    let i=0;while i<5 {mountPose(i,tick);i=i+1;}
}
fn resetGame(mode) {
    tick=0;age=0;missionTicks=0;state=mode;hp=100;ammo=30;refill=0;trackCollapse=1;
    ADS=0;recoil=0;cooldown=0;speedX=0;speedZ=0;stride=0;moving=0;sprint=0;
    hits=0;fired=0;shotKind=0;hitAge=999;hurtFlash=0;
    focused=-1;resetMission();resetShock();resetStance();initWreck();
    game_place(player,0,0,59000);
    terrainInit();resetSquad();store64(player+48,1);
    game_freecam_set(sight,0,1290,59000,0,19600);
    game_input_clear(input);game_clock_reset(clock60);
    game_vector(shot,0,0,0);
    let i=0;
    while i<5 {
        store64(station(i)+120,mountHealth);store64(station(i)+128,-10000);
        i=i+1;
    }
    moveSpire();loadSalvos();listen();startMachine(1);
    return state;
}
fn togglePause() {
    if state==PAUSE {state=LIVE;}
    else if state==LIVE {state=PAUSE;}
    game_input_clear(input);game_clock_reset(clock60);
    return state;
}
fn beginPlay() {
    if state==PAUSE {return togglePause();}
    if state!=LIVE {resetGame(LIVE);}
    return state;
}
fn playMode() {return state;}
fn look(dx,dy) {
    if state!=LIVE {return 0;}
    if dy && !planting {restoreAim=0;}
    let scale=103-ADS*63/1000;
    game_freecam_look(sight,game_clamp(dx,-2000,2000)*scale,-game_clamp(dy,-2000,2000)*scale);
    return 1;
}
fn setInput(bits) {
    if state==LIVE {game_input_sample(input,bits);}
    return 0;
}
fn toggleHud() {hud=!hud;return hud;}
fn toggleAudio() {silent=!silent;if silent {resetSound();}else {startMachine(0);}return silent;}
fn approach(a,b,s) {return a+game_clamp(b-a,-s,s);}
fn walkPlayer(held,press) {
    // Movement uses the horizontal heading, independent of elevation.
    let f=(held&1)-((held>>1)&1);
    let r=((held>>3)&1)-((held>>2)&1);
    let turning=((held>>10)&1)-((held>>9)&1);
    let pitch=((held>>11)&1)-((held>>12)&1);
    if turning || pitch {game_freecam_look(sight,turning*(1400-ADS),pitch*(1180-ADS*85/100));}
    let running=(held&32) && f>0 && !(held&192) && !refill && !planting;
    let aim=(held&128) && !refill && !planting;
    sprint=approach(sprint,running*1000,90);
    ADS=approach(ADS,aim*1000,115);
    let speed=86+sprint*64/1000-ADS*47/1000;
    if f && r {speed=speed*707/1000;}
    let yaw=game_freecam_yaw(sight);
    let s=fixed3_sin(yaw);let c=fixed3_cos(yaw);
    let accel=18;if !game_grounded(player) {accel=4;}
    speedX=approach(speedX,(f*s+r*c)*speed/1000000,accel);
    speedZ=approach(speedZ,(-f*c+r*s)*speed/1000000,accel);
    let wasGrounded=game_grounded(player);
    let jump=0;if press&16 {jump=103;}
    game_walk(player,ground,speedX,speedZ,jump,5);
    // The energy curtain is permeable to troops on foot.
    let floor=terrainAt(game_x(player),game_z(player));
    if game_y(player)<=floor || (wasGrounded && !jump && game_y(player)-floor<210) {
        store64(player+8,floor);store64(player+40,0);store64(player+48,1);
    }
    let run=fixed3_root(speedX*speedX+speedZ*speedZ);
    moving=approach(moving,game_grounded(player)*game_min(1000,run*12),140);
    let old=stride;
    stride=(stride+run*42*game_grounded(player))%360000;
    if (stride/180000!=old/180000 && run>32) || (!wasGrounded && game_grounded(player)) {
        localSound(4,370,940+stride%111);
    }
    let bob=fixed3_sin(stride*2)*28/1000000*moving/1000;
    game_vector(sight,game_x(player),game_y(player)+1290+bob,game_z(player));
}

// Nearest intersection of the centre ray with a sphere, in millimetres.
fn rayBall(x,y,z,radius) {
    let dx=x-game_x(sight);let dy=y-game_y(sight);let dz=z-game_z(sight);
    let along=(dx*game_freecam_fx(sight)+dy*game_freecam_fy(sight)+dz*game_freecam_fz(sight))/1000000;
    if along<0 {return 1000000;}
    let discriminant=radius*radius-dist2(dx,dy,dz)+along*along;
    if discriminant<0 {return 1000000;}
    return along-fixed3_root(discriminant);
}
fn radiusAt(index) {
    let p=profile+200+index*2;
    return load8(p)+256*load8(p+1);
}
fn insideSkin(x,y,z) {
    let h=y-altitude;
    if h<0 || h>=hullTop {return 0;}
    let at=h*27/hullTop;let rem=(h*27)%hullTop;
    let r=radiusAt(at)+(radiusAt(at+1)-radiusAt(at))*rem/hullTop;
    return x*x+z*z<=r*r;
}
fn clearShot(i,targetX,targetZ) {
    let p=gunPos(i);
    let dx=targetX-game_x(p);
    let dy=terrainAt(targetX,targetZ)-game_y(p);
    let dz=targetZ-game_z(p);
    let k=1;
    while k<512 {
        let x=game_x(p)+dx*k/512;let z=game_z(p)+dz*k/512;
        if x*x+z*z>hullRadius*hullRadius && dx*x+dz*z>=0 {return 1;}
        if insideSkin(x,game_y(p)+dy*k/512,z) {return 0;}
        k=k+1;
    }
    return 1;
}
fn rayShell(limit) {
    // Intersect the sampled surface of revolution only inside the cylinder's
    // horizontal projection. This also handles firing up from the base.
    let x=game_x(sight);let z=game_z(sight);
    let dx=game_freecam_fx(sight);let dz=game_freecam_fz(sight);
    let speed=fixed3_root(dx*dx+dz*dz);
    if speed<1 {return limit;}
    let across=game_abs(x*dz-z*dx)/speed;
    if across>hullRadius {return limit;}
    let mid=-(x*dx+z*dz)/speed;
    let half=fixed3_root(hullRadius*hullRadius-across*across);
    let step=game_max(0,(mid-half)*1000000/speed);
    let far=game_min(limit,(mid+half)*1000000/speed);
    while step<far {
        let y=game_y(sight)+game_freecam_fy(sight)*step/1000000;
        if insideSkin(x+dx*step/1000000,y,z+dz*step/1000000) {return step;}
        step=step+90;
    }
    return limit;
}
fn trace() {
    let limit=groundRay(170000);
    let solid=rayShell(limit);
    traceDepth=solid;focused=-1;
    let i=0;
    while i<5 {
        let a=gunPos(i);let b=muzzle(i);
        // A short capsule over the active swivel, plus the luminous tip.
        let d=rayBall(game_x(a),game_y(a),game_z(a),1180);
        d=game_min(d,rayBall((game_x(a)+game_x(b))/2,(game_y(a)+game_y(b))/2,(game_z(a)+game_z(b))/2,885));
        d=game_min(d,rayBall(game_x(b),game_y(b),game_z(b),730));
        if d<traceDepth {
            traceDepth=d;focused=i;
        }
        i=i+1;
    }
    if focused>=0 && !integrity(focused) {focused=-1;}
    return solid<limit || traceDepth<limit;
}
fn reload() {
    if ammo<30 && !refill {
        refill=91;localSound(3,570,980);
    }
}
fn fire() {
    fired=fired+1;ammo=ammo-1;cooldown=6;
    let solid=trace();
    game_vector(shot, game_x(sight)+game_freecam_fx(sight)*traceDepth/1000000,
                      game_y(sight)+game_freecam_fy(sight)*traceDepth/1000000,
                      game_z(sight)+game_freecam_fz(sight)*traceDepth/1000000);
    shotKind=0;if solid {shotKind=1;}else if traceDepth<170000 {shotKind=4;}
    recoil=1000;hitAge=0;
    localSound(1,770,954+fired*31%100);
    if hitTrooper(sight,shot,0) {
        gr_copy(shot,hitSpot,24);shotKind=5;focused=-1;
        return 0;
    }
    if shotKind==4 {earthStrike(shot,traceDepth,0);}
    if focused<0 {return 0;}
    let i=focused;
    shotKind=2;hits=hits+1;
    store64(station(i)+120,integrity(i)-1);
    localSound(5,380,1000+i*55);
    if integrity(i)>0 {return 1;}
    shotKind=3;jamGun(i);
    return 1;
}
fn endCamera() {
    ADS=approach(ADS,0,66);sprint=approach(sprint,0,66);
    moving=approach(moving,0,85);
    if collapsed && trackCollapse {
        let x=game_x(sight);let z=game_z(sight);
        let horizontal=fixed3_root(x*x+z*z);
        let heading=fixed3_atan2_mdeg(-x,z);
        let plume=game_max(0,plumeHeight()-wreckPeak);
        let peak=wreckPeak+plume*game_clamp(148-age,0,48)/48;
        let elevation=fixed3_atan2_mdeg(peak-game_y(sight),game_max(horizontal,1000))*54/100;
        let dx=(heading-game_freecam_yaw(sight)+540000)%360000-180000;
        let response=16;
        if age<60 {response=9;}
        game_freecam_look(sight,dx/12,(elevation-game_freecam_pitch(sight))/response);
    }
}
fn simulate() {
    if state==PAUSE {return 0;}
    tick=tick+1;age=age+1;hitAge=hitAge+1;hurtFlash=hurtFlash*95/100;
    recoil=approach(recoil,0,150);shake=shake*81/100;advanceShock();stepGround();
    let held=0;let press=0;
    if state==LIVE {
        missionTicks=missionTicks+1;
        held=game_input_held(input);press=game_input_pressed(input);
        gr_copy(previousFeet,player,24);
        gr_copy(previousEar,sight,24);
        walkPlayer(held,press);
        if waveActive || stanceMoving() {followFooting();}
        listen();
        if refill {
            refill=refill-1;
            if refill==28 {localSound(3,610,1370);}
            if !refill {ammo=30;}
        }
        if press&256 {reload();}
        if cooldown {cooldown=cooldown-1;}
    }
    updateCharge(held);plantView(held);
    if state==WON || state==LOST {endCamera();}
    moveSpire();stepSquad();
    rollSalvos();
    if blastTicks {followFooting();}
    if state==WON || state==LOST {listen();}
    if state==LIVE {
        trace();
        if ((held|press)&64) && !cooldown && !refill && !planting {
            if ammo>0 {fire();}
            else {reload();}
        }
        if hitAge>=4 && !ammo && state==LIVE {reload();}
    }
    runMachine();balanceCannons();
    return 1;
}
fn advance(now) {
    if state==PAUSE {game_clock_reset(clock60);return 0;}
    let first=load64(clock60+16)<0;
    let count=game_advance(clock60,now);
    // Display timestamps can round a 60 Hz interval down to 16.6 ms.
    // Leave 1 ms of tolerance when starting the clock, once per run.
    // All subsequent frames still accumulate their exact elapsed time.
    if first {game_clock_set_alpha(clock60,60000);}
    let j=0;while j<count {simulate();j=j+1;}
    return count;
}
