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
// The scouted lane only has to clear the wreck. The shield line
// waits on the far side of the ridge, 520 m from the rally point.
global scoutRange=76000;
global lineDistance=520000;
global engagement=0;
global marchRemainderX=0;
global marchRemainderZ=0;
global roadPitch=0;
global approachTicks=0;
// One continuous line of companies facing the approach. Reserve
// rows have a wider interval halfway back for the second standards.
global companies=15;
global companyFiles=13;
global companyRows=16;
global companyPitch=22400;
global filePitch=1460;
global rowPitch=2260;
global rankAisle=4300;
global guardCount=0;
global nearestGuard=0;
global vanguard=5;
global ranks=0;
global lineFront=0;
global fogLift=0;

fn resetMarch(){
    if !marchOrigin {
        guardCount=vanguard+companies*companyFiles*companyRows;
        marchOrigin=alloc(24);ranks=alloc(guardCount*64);
    }
    marchAge=0;advanceDistance=0;columnProgress=0;engagement=0;approachTicks=0;fogLift=0;
    roadSin=0;roadCos=1000000;marchYaw=0;roadPitch=0;lineFront=0;nearestGuard=0;
    marchRemainderX=0;marchRemainderZ=0;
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
// Score a corridor through the fallen sections for the player and guides.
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
fn timeToPlain(id){
    let height=game_max(0,game_y(section(id)+80));
    let vy=game_ph_mm(game_y(wreckBody(id)+64));
    return game_clamp((vy+fixed3_root(vy*vy+19620*height))*1000/9810,0,4100);
}
fn landingCost(id){
    let b=section(id);
    let low=game_y(b+80)<1100;
    // A detached pod can roll into an otherwise clear lane after its
    // first ground contact. Allow for the skid until the body sleeps.
    if low && (id<wreckLimit || attachedHull(id) || !wreckAwake(b)) {return 0;}
    let v=wreckBody(id)+64;
    let ms=timeToPlain(id);
    if low {ms=ms+750;}
    let dx=game_x(b)-game_x(marchOrigin)+game_ph_mm(game_x(v))*ms/1000;
    let dz=game_z(b)-game_z(marchOrigin)+game_ph_mm(game_z(v))*ms/1000;
    let along=(dx*roadSin-dz*roadCos)/1000000;
    let across=game_abs((dx*roadCos+dz*roadSin)/1000000);
    let r=load64(cell(id)+104);
    if along< -r || along>scoutRange+14000+r {return 0;}
    let gap=across-r;
    if low {return game_max(0,1200-gap)*250;}
    if gap<2600 && along<scoutRange+3800+r {return 155000+(2600-gap)*16;}
    return game_max(0,along/3-gap)*4;
}
fn roadCost(){
    let score=0;let j=1;let prev=game_y(marchOrigin);
    let i=0;
    while i<rigidCount {score=score+landingCost(rigidId(i));i=i+1;}
    while j<=scoutRange/1000 {
        let x=roadX(0,j*1000);let z=roadZ(0,j*1000);
        let floor=terrainAt(x,z);
        score=score+game_abs(floor-prev)*2;prev=floor;
        if j>10 {
            score=score+game_abs(floor)*2+game_abs(terrainAt(x-2*roadCos/1000,z-2*roadSin/1000))
                +game_abs(terrainAt(x+2*roadCos/1000,z+2*roadSin/1000));
        }
        let width=game_clamp(j*365,2900,6600);
        i=0;
        while i<rigidCount {
            let id=rigidId(i);let b=section(id);
            if x+width>game_x(b+80) && x-width<game_x(b+104) && z+width>game_z(b+80) &&
               z-width<game_z(b+104) && game_y(b+104)>floor+220 {
                if nearHull(id,x,floor+1090,z,625) {score=score+210000;}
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
    // Refine the heading between coarse samples to clear crater lips.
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
    if age==turnBegin {scoutRoad();}
    let row=(age-turnBegin)*32;
    if row<=1024 {buildHighlands(row,game_min(row+32,1025));}
    if row==1024 {deployLine();}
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
// The five swordsmen and the companies behind them have world positions
// before the turn ends. Nothing advances them as the player comes closer.
fn guardAt(i){return ranks+i*64;}
fn companySize(){return companyRows*companyFiles;}
fn companyStart(k){return vanguard+k*companySize();}
fn frontStandard(){return companyFiles+2;}
fn standardBearer(i){
    let n=(i-vanguard)%companySize();
    return n==frontStandard() || n==(companyRows/2+2)*companyFiles+companyFiles-3;
}
fn companyX(k){return (k-companies/2)*companyPitch;}
fn companyZ(k){
    let wing=game_abs(k-companies/2);
    return 7320+wing*435+(wing%3)*1290;
}
// Skip whole companies on short sword and body sweeps. Their middle
// file bounds the entire rectangle, including stagger and shield radius.
fn outsideCompany(i,p,r){
    let mid=guardAt(i+(companyRows/2)*companyFiles+companyFiles/2);
    let extent=companyRows*rowPitch/2+rankAisle+companyFiles*filePitch/2+2400+r;
    return dist2(game_x(mid)-game_x(p),0,game_z(mid)-game_z(p))>extent*extent;
}
// Anyone in the line can be the player's point of contact. The squad
// still takes its assigned lane towards the five officers in the centre.
fn findNearestGuard(){
    let u=acrossRoad(player);let v=alongRoad(player)-lineFront;
    let best=0;let limit=dist2(u,0,v);
    let i=1;
    while i<guardCount {
        let end=vanguard;
        if i>=vanguard {
            let k=(i-vanguard)/companySize();let z=companyZ(k);
            let side=game_max(0,game_abs(u-companyX(k))-companyFiles*filePitch/2-150);
            let past=v-game_clamp(v,z-150,z+companyRows*rowPitch+rankAisle);
            end=i+companySize();
            if side*side+past*past>=limit {i=end;}
        }
        while i<end {
            let a=guardAt(i);
            let d=dist2(load64(a+24)-u,0,load64(a+32)-v);
            if d<limit {best=i;limit=d;}
            i=i+1;
        }
    }
    return best;
}
fn placeGuard(i,u,v,scale){
    let a=guardAt(i);
    let x=roadX(u,lineFront+v);let z=roadZ(u,lineFront+v);
    game_vector(a,x,terrainAt(x,z),z);
    store64(a+24,u);store64(a+32,v);store64(a+40,scale);
    store64(a+48,0);store64(a+56,0);
}
fn guardScale(i){return 935+(i*3293)%97;}
fn deployLine(){
    clearDebrisField();lineFront=lineDistance;
    placeGuard(0,0,0,1025);
    placeGuard(1,2840,2120,1000);placeGuard(2,-3040,2120,978);
    placeGuard(3,4680,4080,guardScale(3));placeGuard(4,-5360,3640,guardScale(4));
    let i=vanguard;
    while i<guardCount {
        let k=(i-vanguard)/companySize();
        let row=(i-companyStart(k))/companyFiles;
        let file=(i-companyStart(k))%companyFiles;
        let u=companyX(k)+(file-companyFiles/2)*filePitch+(row%2)*filePitch/2;
        let v=companyZ(k)+row*rowPitch;
        if row>=companyRows/2 {v=v+rankAisle;}
        // Small irregularities in each stance break the grid. The same
        // offsets are used for their contact shadows in terrain_fragment.flex.
        u=u+(i*751)%197-98;v=v+(i*433)%271-135;
        placeGuard(i,u,v,guardScale(i));
        i=i+1;
    }
    roadPitch=0;fogLift=345;
}
fn stepMarch(held,press){
    marchAge=marchAge+1;
    advanceDistance=alongRoad(player);
    columnProgress=game_max(columnProgress,game_min(advanceDistance,lineFront-5500));
    fogLift=345+easeFlight(columnProgress,14800)*655/1000;
    // The squad opens its lane on the final stretch. Looking over the
    // ridge or passing wide cannot start the duel with the commander.
    let gap=planarDistance(player,guardAt(0));
    if engagement || gap<26500 {engagement=engagement+1;}
    // Pace the flanking manoeuvre by actual ground gained at a
    // fighting walk. Halting on the plain keeps the squad with you.
    if gap<16800 {approachTicks=game_max(approachTicks,1+(16800-gap)/29);}
    if engagement && !breached {
        // Bring the shoulders and full sword arc into the peripheral
        // view. Ease the lens without changing aim or the hit rays.
        let near=easeFlight(2450-gap,1170);
        duelView=approach(duelView,near*easeFlight(approachTicks-9,127)/1000,27);
    }
    if approachTicks {checkFiles();}
    bladeTick(held,press);bladeSound();
    // Always advance the live foot contacts once, even off camera or
    // when several physics ticks run between two rendered frames.
    let j=0;
    while j<vanguard {poseGuard(j);j=j+1;}
}

// A drill available from the title and debrief. It starts with a
// clean range and a squad at the rally point, then uses normal inputs,
// visibility, timing and contact logic. No completed mission is required.
fn inDrill(){return collapsed && !wreckCount;}
fn beginVanguard(){return beginDrill(0);}
fn beginRidge(){return beginDrill(summit-41000);}
fn beginDrill(start){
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
    rallySquad();buildHighlands(0,1025);deployLine();
    // Optional practice at the foot of the final climb. Move only the
    // squad and player. The terrain and the entire army stay put.
    advanceDistance=start;columnProgress=start;
    let x=roadX(0,start);let z=roadZ(0,start);let y=terrainAt(x,z);
    game_place(player,x,y,z);store64(player+48,1);
    game_freecam_set(sight,x,y+1290,z,marchYaw,roadPitch);
    j=0;
    while j<escortCount {
        let a=escortSuit(j);
        let u=roadX(fileLane(j),start+fileLead(j));let v=roadZ(fileLane(j),start+fileLead(j));
        game_vector(a,u,terrainAt(u,v),v);
        store64(escort(j)+8,marchYaw);store64(escort(j)+24,9);
        marchEscort(load64(escort(j)),a);syncPoseHistory(a);
        j=j+1;
    }
    listen();localSound(26,720,1000);return state;
}
