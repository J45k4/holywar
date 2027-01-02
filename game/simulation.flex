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
import "transport.flex";
import "landing.flex";
import "passengers.flex";
import "transport_damage.flex";
import "missiles.flex";
import "field.flex";
import "march.flex";
import "hair.flex";

global TITLE=0;
global LIVE=1;
global PAUSE=2;
global WON=3;
global LOST=4;
global state=0;
global player=0;
global ground=0;
global marchBounds=0;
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
global rifleBlocks=0;
global rifleMarks=0;
global BLOCKED=2;
global hitAge=999;
global hurtFlash=0;
global shot=0;
global shotKind=0;
global gun=0;
global profile=0;
global beacon=0;
global altitude=10000;
global spireX=0;
global spireZ=0;
global driftX=0;
global driftY=0;
global driftZ=0;
global hullTop=0;
global hullRadius=0;
global fieldRadius=0;
global fieldHalfWidth=1000;
global traceDepth=0;

// Mesh header is shared with tools/import_cad.py. The simulation takes its
// local axes, ray targets, barrel lengths and hull radius from PuppyCAD.
fn assetWord(ptr) {return (sa_u32(ptr)^2147483648)-2147483648;}
fn vectorFromFile(out,p) {return game_vector(out,assetWord(p),assetWord(p+4),assetWord(p+8));}
fn dist2(x,y,z) {return x*x+y*y+z*z;}
fn distance(a,b) {return fixed3_root(dist2(game_x(a)-game_x(b),game_y(a)-game_y(b),game_z(a)-game_z(b)));}
// Mount record: rest pivot, tip offset, world pivot, tip, destination,
// feed enabled, first allowed shot, length, last launch tick and firing flag.
fn station(i) {return gun+160*i;}
fn liveFeed(i){return load64(station(i)+120) && tick>=load64(station(i)+128);}
fn stopFeed(i){store64(station(i)+120,0);store64(station(i)+152,0);}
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
    if hullTop<2000 || hullTop>120000 || hullRadius<1000 || hullRadius>20000 {return 0;}
    fieldRadius=hullRadius+5000;
    if !initSquad() || !initAirframes() {return 0;}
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
    // Keep the landing perimeter during the assault. After the blast
    // the same controller can walk out onto the highlands in any heading.
    marchBounds=game_solids(4);
    game_solid(marchBounds,-750000,base,-750000,-740000,36000,750000);
    game_solid(marchBounds,740000,base,-750000,750000,36000,750000);
    game_solid(marchBounds,-750000,base,-750000,750000,36000,-740000);
    game_solid(marchBounds,-750000,base,740000,750000,36000,750000);
    sight=game_freecam(0,1500,59000,0,19600,5200);
    shot=alloc(24);rifleMarks=alloc(4*32);input=game_input();clock60=game_clock(60,8);
    resetGame(TITLE);
    return 1;
}

fn pointBarrel(i) {
    let g=station(i);let p=gunPos(i);let target=aimPoint(i);
    let x=game_x(target);let z=game_z(target);
    let length=game_max(distance(target,p),1);
    let barrel=load64(g+136);
    game_vector(muzzle(i),game_x(p)+(x-game_x(p))*barrel/length,
        game_y(p)+(game_y(target)-game_y(p))*barrel/length,game_z(p)+(z-game_z(p))*barrel/length);
}
fn aimMount(i,x,z) {
    game_vector(aimPoint(i),x,terrainAt(x,z),z);
    pointBarrel(i);
}
// The low guns rake the approach and the upper guns cover the flanks.
// A gun can instead walk this very same burst across the player's route.
fn mountPose(i,when) {
    let g=station(i);let p=gunPos(i);
    game_vector(p,game_x(g)+spireX,game_y(g)+altitude,game_z(g)+spireZ);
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
    // The approach is under fire before the doors open. Sweep the flanks
    // of the landing zone until the guns traverse toward the incoming squad.
    if when< -28 {
        let arc=fixed3_sin(when*1274+i*73900);
        x=side*(13600+4600*i)+arc/235;
        z=43900-5200*i+fixed3_cos(when*914+i*83600)/231;
    }
    let phase=burstPhase(i,when);
    let firing=liveFeed(i) && (phase<burstTicks || (when>= -28 && when<18));
    store64(g+152,firing);
    if firing && !phase && state==LIVE && sweepGun<0 && when>=60 &&
       spireDistance()>fieldRadius && clearShot(i,game_x(player),game_z(player)) {beginSweep(i);}
    if sweepGun==i {aimSweep(i,when);}
    else if airActive && i==0 && when>= -298 && when<= -288 {aimDescent(i,when);}
    else if airActive && i==1 && when>= -28 && when<= -24 && !shipLost(1) {aimDrive(i,1,9,22);}
    else if airActive && i==0 && when>=288 && when<=292 && !shipLost(4) {aimDrive(i,4,4,25);}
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
    // Slow translation with overlapping periods. The whole CAD assembly,
    // projectile contacts, emitter positions and shield share this motion.
    let x=fixed3_sin(tick*497)*1140/1000000+fixed3_sin(tick*223)/5000;
    let y=10000+fixed3_sin(tick*631)*630/1000000+fixed3_sin(tick*253)*170/1000000;
    let z=fixed3_sin(tick*319)*470/1000000;
    driftX=x-spireX;driftY=y-altitude;driftZ=z-spireZ;
    spireX=x;altitude=y;spireZ=z;
    vectorFromFile(beacon,profile+176);
    game_vector(beacon,game_x(beacon)+x,game_y(beacon)+y,game_z(beacon)+z);
    let i=0;while i<5 {mountPose(i,tick);i=i+1;}
}
// An empty range for single-projectile replays and physics probes.
fn resetRange() {
    resetHair();
    aboard=0;door=0;walkingDeck= -1;
    tick=0;age=0;missionTicks=0;state=LIVE;hp=100;ammo=30;refill=0;trackCollapse=1;
    ADS=0;recoil=0;cooldown=0;speedX=0;speedZ=0;stride=0;moving=0;sprint=0;
    rifleBlocks=0;fired=0;shotKind=0;hitAge=999;hurtFlash=0;
    spireX=0;spireZ=0;altitude=10000;
    resetMission();resetShock();resetField();resetHelmet();resetStance();
    game_place(player,0,0,59000);
    terrainInit();initWreck();resetSquad();store64(player+48,1);
    game_freecam_set(sight,0,1290,59000,0,19600);
    game_input_clear(input);game_clock_reset(clock60);
    game_vector(shot,0,0,0);
    let i=0;
    while i<4 {store64(rifleMarks+i*32+24,-10000);i=i+1;}
    i=0;
    while i<5 {
        store64(station(i)+120,1);store64(station(i)+128,-1000);
        i=i+1;
    }
    clearSalvos();moveSpire();listen();
}
fn resetGame(mode){
    resetRange();
    resetFleet();
    state=mode;
    if mode==TITLE {boardTransport();}
    else {
        tick=battleStart-1;
        finishApproach();
        startMachine(1);
    }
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
    if state==TITLE {
        state=LIVE;game_clock_reset(clock60);transportSound();
        return state;
    }
    if state!=LIVE {resetGame(LIVE);}
    return state;
}
fn playMode() {return state;}
fn look(dx,dy) {
    if state!=LIVE {return 0;}
    if (aboard && runOut>800) || inCollapse() || craterView {return 0;}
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
fn toggleAudio() {
    silent=!silent;
    if silent {resetSound();}
    else if !aboard {startMachine(0);}
    return silent;
}
fn approach(a,b,s) {return a+game_clamp(b-a,-s,s);}
fn fieldOffset(){return game_abs(spireDistance()-fieldRadius);}
// Catch momentum carried in from a sprint or jump, in either direction.
fn fieldDrag(gap,limit) {
    if gap>fieldHalfWidth+game_abs(speedX)+game_abs(speedZ) {return 0;}
    let step=fixed3_root(speedX*speedX+speedZ*speedZ);
    if step<=limit {return 0;}
    if gap>fieldHalfWidth {
        // Only slow the portion of the step that crosses the boundary.
        let x=game_x(player)+speedX-spireX;
        let z=game_z(player)+speedZ-spireZ;
        let after=game_abs(fixed3_root(x*x+z*z)-fieldRadius);
        if after>=fieldHalfWidth {return 0;}
        limit=limit+(step-limit)*(gap-fieldHalfWidth)/(gap-after);
    }
    speedX=speedX*limit/step;speedZ=speedZ*limit/step;
}
fn walkPlayer(held,press) {
    // Movement uses the horizontal heading, independent of elevation.
    let f=(held&1)-((held>>1)&1);
    let r=((held>>3)&1)-((held>>2)&1);
    let turning=((held>>10)&1)-((held>>9)&1);
    let pitch=((held>>11)&1)-((held>>12)&1);
    if turning || pitch {game_freecam_look(sight,turning*(1400-ADS),pitch*(1180-ADS*85/100));}
    let running=(held&32) && f>0 && !(held&192) && !refill && !planting;
    let aim=(held&128) && !refill && !planting;
    if marchAge {aim=0;}
    sprint=approach(sprint,running*1000,90);
    ADS=approach(ADS,aim*1000,115);
    let speed=86+sprint*64/1000-ADS*47/1000;
    if marchAge {
        // Run across the open ground, then ease down to a measured
        // fighting step over the last few metres of the approach.
        nearestGuard=findNearestGuard();
        let a=guardAt(nearestGuard);let range=planarDistance(player,a);
        let travel=easeFlight(range-16800,13200);
        speed=29+(10+sprint*65/1000)*travel/1000;
        if range<16800 && !breached && (held&15)==1 {
            let dx=game_x(a)-game_x(player);let dz=game_z(a)-game_z(player);
            let dir=game_freecam_yaw(sight);
            let depth=(dx*fixed3_sin(dir)-dz*fixed3_cos(dir))/1000000;
            let side=(dx*fixed3_cos(dir)+dz*fixed3_sin(dir))/1000000;
            if depth>0 && game_abs(side)<180 {
                speed=game_min(speed,game_max(0,(depth-bladeSpace)/5));
            }
        }
        if range<16800 && !breached && (held&64) && !(held&32) &&
           (bladeTravel || guardIndex>=0 || range<cutRange) {speed=game_min(speed,10);}
        if breached {speed=speed*easeFlight(breached-18,24)/1000;}
    }
    // Slow the target velocity before rotating it so oblique headings
    // and strafing still follow the player's aim inside the shield.
    let gap=fieldOffset();
    let limit=10+sprint*2/1000-ADS*2/1000;
    if !collapsed && gap<=fieldHalfWidth+200 {limit=limit+breakerRelief();}
    if !collapsed && gap<=fieldHalfWidth {speed=limit;}
    if f && r {speed=speed*707/1000;}
    let yaw=game_freecam_yaw(sight);
    let s=fixed3_sin(yaw);let c=fixed3_cos(yaw);
    let accel=18;if !game_grounded(player) {accel=4;}
    let vx=(f*s+r*c)*speed;let vz=(-f*c+r*s)*speed;
    if marchAge {
        // A fraction of a millimetre per tick would drift metres on a
        // half-kilometre walk. Preserve it without steering at the line.
        vx=vx+marchRemainderX;vz=vz+marchRemainderZ;
        marchRemainderX=vx%1000000;marchRemainderZ=vz%1000000;
    }
    speedX=approach(speedX,vx/1000000,accel);
    speedZ=approach(speedZ,vz/1000000,accel);
    if !collapsed {fieldDrag(gap,limit);}
    let wasGrounded=game_grounded(player);
    let jump=0;if press&16 {jump=103;}
    let gravity=5;
    if !collapsed && gap<=fieldHalfWidth {
        gravity=1;jump=game_min(12,jump);
        store64(player+40,game_clamp(load64(player+40),-11,13));
    }
    let bounds=ground;
    if marchAge {bounds=marchBounds;}
    game_walk(player,bounds,speedX,speedZ,jump,gravity);
    avoidLanders();
    if marchAge && advanceDistance>lineFront-5000 {respectLine(held);}
    let floor=terrainAt(game_x(player),game_z(player));
    if walkingDeck>=0 {floor=deckFloor;}
    if game_y(player)<=floor || (wasGrounded && !jump && game_y(player)-floor<210) {
        store64(player+8,floor);store64(player+40,0);store64(player+48,1);
    }
    let run=fixed3_root(speedX*speedX+speedZ*speedZ);
    let gaitScale=12;
    if marchAge && !approachTicks {gaitScale=27;}
    moving=approach(moving,game_grounded(player)*game_min(1000,run*gaitScale),140);
    let old=stride;
    let gait=42;if marchAge {gait=253-game_clamp((run-30)*2,0,140);}
    stride=(stride+run*gait*game_grounded(player))%360000;
    if marchAge && stride/180000!=old/180000 && run>6 {
        localSound(4,95,763+stride%84);
        localSound(32+(marchAge/24)%6,253,854+stride%165);
    }else if (stride/180000!=old/180000 && run>32) || (!wasGrounded && game_grounded(player)) {
        localSound(4,370,940+stride%111);
    }
    let bob=fixed3_sin(stride*2)*28/1000000*moving/1000;
    // In the quiet advance let the eye follow the loaded leg. Keep
    // the heading steady and ease back over the boots as the files open.
    let sway=0;
    if marchAge && !approachTicks {
        sway=fixed3_sin(stride)*moving/50000000;
        sway=sway*(1000-easeFlight(engagement-80,80))/1000;
    }
    game_vector(sight,game_x(player)+sway*c/1000000,game_y(player)+eyeAboveGround()+bob,game_z(player)+sway*s/1000000);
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
    let h=y-altitude;x=x-spireX;z=z-spireZ;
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
        let u=x-spireX;let v=z-spireZ;
        if u*u+v*v>hullRadius*hullRadius && dx*u+dz*v>=0 {return 1;}
        if insideSkin(x,game_y(p)+dy*k/512,z) {return 0;}
        k=k+1;
    }
    return 1;
}
fn rayShell(limit) {
    // Intersect the sampled surface of revolution only inside the cylinder's
    // horizontal projection. This also handles firing up from the base.
    let x=game_x(sight)-spireX;let z=game_z(sight)-spireZ;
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
        if insideSkin(spireX+x+dx*step/1000000,y,spireZ+z+dz*step/1000000) {return step;}
        step=step+90;
    }
    return limit;
}
// Cut the rifle ray at the first contact. From inside, armour can
// stop a shot before it reaches the opposite side of the field.
fn trace(){
    let limit=groundRay(170000);
    traceDepth=limit;
    if !collapsed {
        let v=missileScratch;
        game_vector(v,game_freecam_fx(sight)*limit/1000000,
                      game_freecam_fy(sight)*limit/1000000,game_freecam_fz(sight)*limit/1000000);
        let part=fieldCrossing(sight,v);
        if part {
            traceDepth=part*limit/1000000;
            return BLOCKED;
        }
        if fieldGapAt(sight,v,0)<=0 {
            let exit=fieldExit(sight,v);
            if exit {traceDepth=limit*exit/1000000;}
            let wall=traceDepth;
            traceDepth=rayShell(wall);
            let i=0;
            while i<5 {
                let a=gunPos(i);let b=muzzle(i);
                let d=rayBall(game_x(a),game_y(a),game_z(a),1180);
                d=game_min(d,rayBall((game_x(a)+game_x(b))/2,(game_y(a)+game_y(b))/2,(game_z(a)+game_z(b))/2,885));
                d=game_min(d,rayBall(game_x(b),game_y(b),game_z(b),730));
                traceDepth=game_min(d,traceDepth);i=i+1;
            }
            if traceDepth<wall {return 1;}
            if wall<limit {return BLOCKED;}
        }
    }
    if onMarch() && sightGuard(limit) {traceDepth=guardDepth;return PERSONAL;}
    if limit<170000 {return 4;}
    return 0;
}
fn reload() {
    if ammo<30 && !refill {
        refill=91;localSound(3,570,980);
    }
}
fn fire() {
    fired=fired+1;ammo=ammo-1;cooldown=6;
    shotKind=trace();
    game_vector(shot, game_x(sight)+game_freecam_fx(sight)*traceDepth/1000000,
                      game_y(sight)+game_freecam_fy(sight)*traceDepth/1000000,
                      game_z(sight)+game_freecam_fz(sight)*traceDepth/1000000);
    if clipTransportShot(sight,shot) {shotKind=1;}
    recoil=1000;hitAge=0;
    localSound(1,770,954+fired*31%100);
    if hitTrooper(sight,shot,0) {
        gr_copy(shot,hitSpot,24);shotKind=5;
        return 0;
    }
    if shotKind==PERSONAL {glance(sight,shot,guardIndex,0);return 0;}
    if shotKind==4 {earthStrike(shot,traceDepth,0);}
    if shotKind==BLOCKED {
        // Keep the small ripples attached to the drifting field. The sound
        // still travels from the actual impact position at the instant of fire.
        reflectRifle();
        let mark=rifleMarks+(rifleBlocks%4)*32;
        game_vector(mark,game_x(shot)-spireX,game_y(shot)-altitude,game_z(shot)-spireZ);
        store64(mark+24,tick);rifleBlocks=rifleBlocks+1;
        worldSound(24,shot,303,1570+(fired*89)%173);
    }else if shotKind==1 {worldSound(5,shot,405,940);}
    return 0;
}
fn endCamera() {
    ADS=approach(ADS,0,66);sprint=approach(sprint,0,66);
    moving=approach(moving,0,85);
    if inCollapse() && state==LIVE && trackCollapse==1 && age>=turnBegin {return turnToRoad();}
    if collapsed && trackCollapse {
        let x=game_x(sight)-spireX;let z=game_z(sight)-spireZ;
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
    if aboard {let result=stepTransport();stepHair();return result;}
    let step=advanceBattleClock();
    age=age+1;hitAge=hitAge+1;hurtFlash=hurtFlash*95/100;
    recoil=approach(recoil,0,150);shake=shake*81/100;advanceShock();if step {stepGround();}
    let held=0;let press=0;
    if state==LIVE && !inCollapse() && !craterView {
        missionTicks=missionTicks+1;
        held=game_input_held(input);press=game_input_pressed(input);
        // Preserve the entire player sweep between two projectile samples.
        if !pendingSweep {
            gr_copy(previousFeet,player,24);gr_copy(previousEar,sight,24);
        }
        walkPlayer(held,press);
        if waveActive || stanceMoving() {followFooting();}
        listen();
        if refill {
            refill=refill-1;
            if refill==28 {localSound(3,610,1370);}
            if !refill {ammo=30;}
        }
        if (press&256) && !marchAge {reload();}
        if cooldown {cooldown=cooldown-1;}
    }
    updateCharge(held);plantView(held);
    let march=onMarch();
    if inCollapse() || (state==LOST && !blastTicks) {endCamera();}
    if step || blastTicks {stepBattle();}
    // Resolve blade contacts against this tick's animated poses.
    if march {stepMarch(held,press);}
    pendingSweep=!step && !blastTicks;
    if inCollapse() {followFooting();listen();}
    if state==LIVE && !blastTicks && !craterView {
        if ((held|press)&64) && !cooldown && !refill && !planting {
            if ammo>0 {fire();}
            else {reload();}
        }
        if hitAge>=4 && !ammo && state==LIVE {reload();}
    }
    senseField();helmetTick();
    if step || blastTicks {runMachine();balanceCannons();stepHair();}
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
