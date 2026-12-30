// The return to player control happens on the same map. age is always
// time since ignition, even on a later death. March time only advances
// on foot. Looking at the crater cannot start or skip the encounter.
import "escort.flex";
import "duel.flex";

global turnBegin=384;
global marchStart=552;
global drawLead=110;
global unsheatheAt=32;
global marchAge=0;
global advanceDistance=0;
global columnProgress=0;
global marchOrigin=0;
global marchYaw=0;
global turnFrom=0;
global turnPitch=0;
global roadSin=0;
global roadCos=0;
// Crossing the first mark opens the files. The enemy only moves
// once we have actually closed the distance to the second mark.
global engagement=0;
global lineDistance=28000;
global contactWalk=5270;
global challengeWalk=11300;
global guardStart=58;
global formedAt=302;
global roadPitch=0;
global approachTicks=0;
global guardCount=194;
global vanguard=5;
global ranks=0;
global lineFront=0;
global fogLift=0;

fn resetMarch(){
    if !marchOrigin {
        marchOrigin=alloc(24);ranks=alloc(guardCount*64);
    }
    marchAge=0;advanceDistance=0;columnProgress=0;engagement=0;approachTicks=0;fogLift=0;
    roadSin=0;roadCos=1000000;marchYaw=0;roadPitch=0;lineFront=0;
    resetEscort();resetDuel();
}
fn inCollapse(){return blastTicks && !marchAge;}
fn onMarch(){return marchAge && !craterView && state==LIVE;}
fn roadX(side,forward){return game_x(marchOrigin)+(side*roadCos+forward*roadSin)/1000000;}
fn roadZ(side,forward){return game_z(marchOrigin)+(side*roadSin-forward*roadCos)/1000000;}
fn alongRoad(a){
    return ((game_x(a)-game_x(marchOrigin))*roadSin-(game_z(a)-game_z(marchOrigin))*roadCos)/1000000;
}
fn acrossRoad(a){
    return ((game_x(a)-game_x(marchOrigin))*roadCos+(game_z(a)-game_z(marchOrigin))*roadSin)/1000000;
}
fn faceRoad(yaw){
    marchYaw=(yaw+360000)%360000;
    roadSin=fixed3_sin(marchYaw);roadCos=fixed3_cos(marchYaw);
}
// Score a corridor through the actual fallen sections. Check the sightline
// all the way to the waiting commander and the ground the two sides
// will cross on foot. Leave space behind him for the stationary ranks.
fn nearHull(id,x,y,z,r){
    let face=wreckPlane(id,0);let stop=face+load64(cell(id)+8)*32;
    while face<stop {
        if game_x(face)*x+game_y(face)*y+game_z(face)*z-load64(face+24)>r*1000000 {return 0;}
        face=face+32;
    }
    return 1;
}
// A large plate can still be airborne when the camera starts its turn.
// Project its centre down to the plain and leave room for the first
// bounce. This is only a route estimate. Physics keeps full control.
fn landingCost(id){
    let b=section(id);
    let height=game_y(b+80);
    if height<1100 {return 0;}
    let v=wreckBody(id)+64;
    let vy=game_ph_mm(game_y(v));
    let ms=game_clamp((vy+fixed3_root(vy*vy+19620*height))*1000/9810,0,4100);
    let dx=game_x(b)-game_x(marchOrigin)+game_ph_mm(game_x(v))*ms/1000;
    let dz=game_z(b)-game_z(marchOrigin)+game_ph_mm(game_z(v))*ms/1000;
    let along=(dx*roadSin-dz*roadCos)/1000000;
    let across=game_abs((dx*roadCos+dz*roadSin)/1000000);
    let r=load64(cell(id)+104);
    if along< -r || along>lineDistance+14000+r {return 0;}
    let gap=across-r;
    if gap<2600 && along<lineDistance+3800+r {return 155000+(2600-gap)*16;}
    return game_max(0,along/3-gap)*4;
}
fn roadCost(){
    let score=0;let j=1;let prev=game_y(marchOrigin);
    let meet=lineDistance-guardApproach(0);
    let i=0;
    while i<rigidCount {score=score+landingCost(rigidId(i));i=i+1;}
    while j<=lineDistance/1000+6 {
        let x=roadX(0,j*1000);let z=roadZ(0,j*1000);
        if game_abs(x)>75500 || z< -75500 || z>96000 {score=score+60000;}
        let floor=terrainAt(x,z);
        score=score+game_abs(floor-prev)*2;prev=floor;
        // Avoid putting the player in a shell hole looking up at
        // the commander's feet during the last few strides.
        if game_abs(j*1000-meet+2000)<=4300 {
            score=score+game_max(0,game_abs(floor)-190)*44;
        }
        if j>10 {
            score=score+game_abs(floor)*2+game_abs(terrainAt(x-2*roadCos/1000,z-2*roadSin/1000))
                +game_abs(terrainAt(x+2*roadCos/1000,z+2*roadSin/1000));
        }
        // A wide view onto the ranks matters as well as a clear central
        // path. Test the actual convex hulls before rejecting a lane.
        let width=game_max(2900,j*365);
        i=0;
        while i<rigidCount {
            let id=rigidId(i);let b=section(id);
            if x+width>game_x(b+80) && x-width<game_x(b+104) && z+width>game_z(b+80) &&
               z-width<game_z(b+104) && game_y(b+104)>floor+220 {
                if j*1000<=lineDistance && nearHull(id,x,floor+1090,z,625) {score=score+210000;}
                if j>=4 && nearHull(id,x,floor+1370,z,2570) {score=score+7200;}
                if j>7 && nearHull(id,x,floor+1540,z,width) {score=score+3180;}
            }
            i=i+1;
        }
        i=0;
        while i<airActive*shipCount {
            let p=lander(i);
            if !shipLost(i) && dist2(x-game_x(p),0,z-game_z(p))<7800*7800 {score=score+19000;}
            i=i+1;
        }
        j=j+1;
    }
    let side= -1;
    while side<=1 {
        let x=roadX(18600*side,lineDistance+21600);let z=roadZ(18600*side,lineDistance+21600);
        if game_abs(x)>101000 || z< -91200 || z>111000 {score=score+6400;}
        side=side+2;
    }
    return score;
}
fn scoutRoad(){
    gr_copy(marchOrigin,player,24);
    turnFrom=game_freecam_yaw(sight);turnPitch=game_freecam_pitch(sight);
    let centre=fixed3_atan2_mdeg(spireX-game_x(player),game_z(player)-spireZ);
    let best=999999999;let heading=0;let i=0;
    while i<73 {
        let arc=180000-4000*((i+1)/2);let side=1;if i%2 {side= -1;}
        faceRoad(centre+side*arc);
        let score=roadCost()+i*33;
        if score<best {heading=marchYaw;best=score;}
        i=i+1;
    }
    // A degree is nearly half a metre at the first rank. Refine the
    // best direction between the coarse samples to clear crater lips.
    let chosen=heading;faceRoad(chosen);best=roadCost();i= -3;
    while i<=3 {
        if i {
            faceRoad(chosen+i*1000);
            let score=roadCost();
            if score<best {heading=marchYaw;best=score;}
        }
        i=i+1;
    }
    faceRoad(heading);
}
// Sling the rifle and draw during the turn, before returning control.
// The drill skips the whole turn and begins with weapons in hand.
fn drawTime(){
    if !lineFront {return 0;}
    return game_clamp(age-marchStart+drawLead,0,drawLead);
}
fn handBlade(){return drawTime()>=unsheatheAt;}
fn knifeDraw(){return easeFlight(drawTime()-unsheatheAt,56);}
fn turnToRoad(){
    if age==turnBegin {scoutRoad();deployLine();}
    if age==marchStart-drawLead {localSound(26,720,1000);localSound(27,489,1080);}
    if age==marchStart-drawLead+unsheatheAt {localSound(28,682,1090);}
    let t=easeFlight(age-turnBegin,marchStart-turnBegin);
    let arc=(marchYaw-turnFrom+540000)%360000-180000;
    game_freecam_set(sight,game_x(sight),game_y(sight),game_z(sight),
        turnFrom+arc*t/1000,turnPitch+(roadPitch-turnPitch)*t/1000);
    if age>=marchStart {
        marchAge=1;speedX=0;speedZ=0;refill=0;recoil=0;
        keepMovement();
    }
}

// Root XYZ, lateral and forward home, scale, heading at defeat and fall time.
// Five outriders stand clear of nine staggered ranks. Once deployed the
// formation stays put in world space even if the player backs away.
fn guardAt(i){return ranks+i*64;}
fn placeGuard(a,u,v){
    let x=roadX(u,lineFront+v);let z=roadZ(u,lineFront+v);
    game_vector(a,x,terrainAt(x,z),z);
}
// Set each file on stable ground. The commander keeps the clear
// corridor scouted earlier.
fn fileHeight(u,v){
    return game_abs(terrainAt(roadX(u,lineFront+v),roadZ(u,lineFront+v)));
}
fn pickFooting(id,u,v,travel){
    let a=guardAt(id);let best=99999;let j=0;
    // Keep room for the opposing fighter, his dodge and the two
    // reserves coming through. A crater must not pull a whole duel
    // into the player's path. All four guards start inside their lane.
    let margin=0;let depth=0;
    if id<vanguard {
        margin=2760;depth=1060;
        if id>2 {margin=4640;depth=2290;}
    }
    while j<17 || (j<33 && best>640 && u*u>3200*3200) {
        let arc=j*137507;
        let r=(j+3)/4*354;
        let x=u+fixed3_sin(arc)*r/1000000;
        let z=v+fixed3_cos(arc)*r/1000000;
        let end=z-travel;
        let cost=fileHeight(x,end)*4+fileHeight(x,z-travel/2)+fileHeight(x,z)+r/4;
        let clear=!margin || (game_abs(x)>=margin && end+guardApproach(0)>=depth);
        if clear && margin {
            let side=1;if x<0 {side= -1;}
            cost=cost+fileHeight(x-1190*side,end-844)+fileHeight(x-940*side,end-590);
        }
        if clear && cost<best {
            store64(a+24,x);store64(a+32,z);best=cost;
            if best<116 {return 1;}
        }
        j=j+1;
    }
}
fn guardApproach(id){
    if !id {return 7600;}
    if id<vanguard {return 7310-222*id;}
    return 0;
}
fn deployLine(){
    // Site the army once, before the first step. Neither the file nor
    // the enemy line is anchored to the player's moving viewpoint.
    lineFront=lineDistance;
    let i=0;
    while i<guardCount {
        let a=guardAt(i);let row=(i-vanguard)/21;let col=(i-vanguard)%21-10;
        let u=col*1790+(row%2)*886+((i*7537)%525)-260;
        let v=5530+row*2010+(i*3511)%810;
        let scale=935+(i*3293)%97;
        if i==0 {u= -108;v=0;scale=1025;}
        if i==1 {u=2840;v=2120;scale=1000;}
        if i==2 {u= -3040;v=2120;scale=978;}
        if i==3 {u=4680;v=4080;}
        if i==4 {u= -5360;v=3640;}
        let travel=guardApproach(i);
        if i<vanguard {v=v-guardApproach(0)+travel;}
        else {v=v-1190-(i%5)*137;}
        store64(a+24,u);store64(a+32,v);store64(a+40,scale);
        store64(a+48,0);store64(a+56,0);
        if i {pickFooting(i,u,v,travel);}
        placeGuard(a,load64(a+24),load64(a+32));
        i=i+1;
    }
    // Return the camera near level. The old downward angle aimed into
    // the ground long before the first rank. No aim correction in play.
    let eye=game_y(player)+1290+lookoutRise();
    roadPitch=fixed3_atan2_mdeg(game_y(guardAt(0))+1160-eye,lineFront);
    roadPitch=game_clamp(shortTurn(roadPitch),-1840,1840);
    fogLift=345;
}
// The five swordsmen break ranks one at a time, accelerating into
// a steady stride, then easing onto their leading foot.
fn advanceGuard(i){
    let delay=guardStart+i*11;
    let span=formedAt-delay;
    let t=game_clamp(approachTicks-delay,0,span);
    let ramp=38;
    let run=2*t-ramp;
    if t<ramp {run=t*t/ramp;}
    if t>span-ramp {run=2*(span-ramp)-(span-t)*(span-t)/ramp;}
    let d=guardApproach(i)*run/(2*(span-ramp));
    let a=guardAt(i);
    placeGuard(a,load64(a+24),load64(a+32)-d);
}
fn stepMarch(held,press){
    marchAge=marchAge+1;
    advanceDistance=alongRoad(player);
    columnProgress=game_max(columnProgress,advanceDistance);
    fogLift=345+easeFlight(columnProgress,14800)*655/1000;
    if columnProgress>=contactWalk {engagement=engagement+1;}
    if columnProgress>=challengeWalk {approachTicks=approachTicks+1;}
    if approachTicks>guardStart && approachTicks<=formedAt {
        let i=0;
        while i<vanguard {advanceGuard(i);i=i+1;}
    }
    if engagement && !breached {
        // Bring the shoulders and full sword arc into the peripheral
        // view. Ease the lens without changing aim or the hit rays.
        let near=easeFlight(2450-planarDistance(player,guardAt(0)),1170);
        duelView=approach(duelView,near*easeFlight(approachTicks-9,127)/1000,27);
    }
    if approachTicks>=formedAt {checkFiles();}
    bladeTick(held,press);bladeSound();
    // Always advance the live foot contacts once, even off camera or
    // when several physics ticks run between two rendered frames.
    let j=0;
    while j<vanguard {poseGuard(j);j=j+1;}
}

// A short drill available from the title and debrief. It starts with a
// clean range and a squad at the rally point, then uses normal inputs,
// visibility, timing and contact logic. No completed mission is required.
fn inDrill(){return collapsed && !wreckCount;}
fn beginVanguard(){
    if state==LIVE || state==PAUSE {return state;}
    resetRange();
    tick=1900;age=marchStart+1;marchAge=1;collapsed=1;blastTicks=5;
    let j=0;
    while j<5 {stopFeed(j);j=j+1;}
    game_place(player,0,0,-30500);store64(player+48,1);
    game_freecam_set(sight,0,1290,-30500,0,0);
    game_vector(charge,0,0,0);
    beginExcavation(0,0);
    j=0;while j<pitTicks {advanceExcavation(j);j=j+1;}
    rallySquad();deployLine();
    game_freecam_set(sight,0,1290,-30500,marchYaw,roadPitch);
    j=0;
    while j<escortCount {
        let a=escortSuit(j);
        game_vector(a,roadX(fileLane(j),fileLead(j)),0,roadZ(fileLane(j),fileLead(j)));
        store64(escort(j)+8,marchYaw);store64(escort(j)+24,9);
        marchEscort(load64(escort(j)),a);syncPoseHistory(a);
        j=j+1;
    }
    listen();localSound(26,720,1000);return state;
}
