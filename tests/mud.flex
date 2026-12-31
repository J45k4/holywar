// Controlled probes use the same wave buffers, movement and rigid solver
// as a normal deployment. Keep the guns quiet to isolate ground motion.
fn quietMap(){
    resetRange();setInput(0);
    let i=0;
    while i<5 {
        store64(station(i)+120,0);store64(station(i)+128,0);store64(station(i)+152,0);
        i=i+1;
    }
}
fn checkGroundMotion(){
    quietMap();
    game_place(player,30000,0,10000);store64(player+48,1);
    game_freecam_set(sight,30000,1290,10000,35000,0);
    kickGround(0,10000,5100,5300);
    if !waveActive || groundOffset(0,10000) || stanceMoving() {return 203;}
    let revision=waveVersion();
    togglePause();walkTicks(0,8);
    if waveVersion()!=revision || groundOffset(0,10000) {return 204;}
    togglePause();
    let near=0;let far=0;let tNear=0;let tFar=0;
    let pitch=0;let roll=0;let bob=0;
    while tick<225 {
        simulate();
        let a=game_abs(groundOffset(10000,10000));
        let b=game_abs(groundOffset(30000,10000));
        if a && !tNear {tNear=tick;}
        if b && !tFar {tFar=tick;}
        near=game_max(near,a);far=game_max(far,b);
        if tick<16 && (stanceMoving() || game_y(sight)!=1290) {return 205;}
        if !game_grounded(player) || game_y(player)!=terrainAt(30000,10000) {return 206;}
        if game_y(sight)!=game_y(player)+1290+neckRise || shake || pressure {return 207;}
        pitch=game_max(pitch,game_abs(groundPitch));roll=game_max(roll,game_abs(groundRoll));
        bob=game_max(bob,game_abs(game_y(sight)-1290));
    }
    if !tNear || tFar<tNear+12 || far<2 || near<far*2 {return 208;}
    if !pitch || !roll || !bob || game_freecam_yaw(sight)!=35000 {return 209;}
    if waveActive || wavePeak || stanceMoving() || game_y(sight)!=1290 {return 210;}
    if soilAt(0,10000) || soilAt(30000,10000) || detonations || wreckDents {return 211;}
    // An airborne player still falls under gravity but receives no heave.
    quietMap();game_place(player,0,2100,10000);
    kickGround(0,10000,5100,5300);
    walkTicks(0,6);
    if !wavePeak || game_grounded(player) || stanceMoving() || game_y(player)!=1995 {return 212;}
    resetRange();
    if waveActive || wavePeak || groundOffset(0,10000) || groundVelocity(0,10000) {return 213;}
    return 0;
}
fn checkGouge(){
    quietMap();terrainTiles();terrainUploaded();
    if pressMud(0,0,1400,0,1300,0) || terrainRows() {return 214;}
    if !pressMud(0,0,1400,600,1300,0) {return 215;}
    terrainTiles();
    if !terrainRows() || !terrainCount() || terrainRows()>32 || detonations {return 216;}
    if soilAt(0,0)> -590 || soilAt(1300,0)> -410 || soilAt(-1300,0)< -150 {return 217;}
    if soilAt(2800,0)<65 || soilAt(4000,0) || soilAt(0,2500) {return 218;}
    let y=soilAt(0,0);
    kickGround(0,0,3600,2400);stepGround();
    if terrainAt(0,0)>=y || soilAt(0,0)!=y {return 219;}
    while waveActive && tick<250 {tick=tick+1;stepGround();}
    if terrainAt(0,0)!=y || waveActive {return 220;}
    return 0;
}
// Drop the same real hull fragment with scaled mass and inertia. Its
// initial impact point, velocity and shape are otherwise identical.
fn dropSection(factor,speed,slide){
    if !trialWreck(72941) {return 0;}
    isolateWreck();terrainInit();terrainTiles();terrainUploaded();resetStance();
    wreckCount=1;rigidCount=1;wreckLaunched=1;store64(wreckOrder,0);
    let b=wreckBody(0);let s=section(0);
    let k=112;
    while k<144 {
        store64(b+k,ph_div(load64(b+k),gpu_f32_from_i64(factor)));
        k=k+8;
    }
    metreVector(b+8,16000,game_y(s)-load64(s+88)+12,10000);
    metreVector(b+64,slide,-speed,0);ph_vset(b+88,0,0,0);
    ph_cache_body(b);readWreck(0);cacheWreck(0);
    let n=0;while !wreckTouchdowns && n<10 {simulate();n=n+1;}
    return wreckTouchdowns;
}
fn checkDrops(){
    if !dropSection(1,900,0) || wreckHits || wreckDents || waveActive {return 221;}
    if !dropSection(1,15000,0) || wreckDents!=1 || !terrainRows() {return 222;}
    let mark=impactMark(0);let energy=load64(mark+72);let depth=load64(mark+48);
    let radius=load64(mark+40);let strength=load64(mark+32);
    let peak=stepGround();
    if !energy || !depth || !peak || !radius || !strength {return 223;}
    if !dropSection(4,15000,0) || wreckHits!=1 || wreckDents!=1 || detonations {return 224;}
    if load64(mark+72)<energy*3 || load64(mark+48)<=depth || load64(mark+40)<=radius {return 225;}
    if load64(mark+32)<=strength || stepGround()<=peak {return 226;}
    if !dropSection(1,15000,12800) || load64(mark+56)<700 || game_abs(load64(mark+64))>25 {return 227;}
    if soilAt(game_x(mark),game_z(mark))>=game_y(mark)-15 || !waveActive {return 228;}
    while age<800 && (waveActive || !wreckRest) {simulate();}
    let count=wreckHits;
    if !wreckRest || waveActive || !count || wreckFaults {return 229;}
    walkTicks(0,60);
    if wreckHits!=count || wreckHits!=wreckDents || wavePeak || stanceMoving() {return 230;}
    // Replacing a support must wake the sleeper even without a new hit.
    let s=section(0);kickGround(game_x(s),game_z(s),4600,3500);
    simulate();
    if wreckRest || !wavePeak {return 231;}
    return 0;
}
fn checkExcavation(){
    quietMap();terrainTiles();terrainUploaded();
    // Plant off the map origin, not exactly on a 20 cm grid point.
    let x=1831;let z= -1399;
    beginExcavation(x,z);
    let t=0;let previous=0;
    while t<pitTicks {
        if t {advanceExcavation(t);}
        let floor=soilAt(x,z);
        if floor>previous || !terrainRows() || terrainRows()>96 {return 247;}
        if t==0 && (floor>=0 || floor<= -1200 || soilAt(x+5000,z)) {return 248;}
        previous=floor;terrainUploaded();t=t+1;
    }
    if previous> -4650 || previous< -4900 || detonations || wreckDents {return 249;}
    // A section through any heading sees the same bowl, bank and untouched field.
    let angle=0;
    while angle<360000 {
        let s=fixed3_sin(angle);let c=fixed3_cos(angle);
        if soilAt(x+s*2900/1000000,z+c*2900/1000000)> -4000 ||
           soilAt(x+s*5000/1000000,z+c*5000/1000000)> -900 ||
           soilAt(x+s*6520/1000000,z+c*6520/1000000)<300 ||
           soilAt(x+s*9000/1000000,z+c*9000/1000000) {return 250;}
        angle=angle+10000;
    }
    let a=alloc(24);let b=alloc(24);
    game_vector(a,x,500,z);game_vector(b,x,-5800,z);
    if !groundContact(a,b) || game_y(b)!=previous {return 251;}
    // Later ordinary cuts cannot snap the floor up to their shallower limit.
    pressMud(x,z,1350,700,0,0);crater(x,z,620,370);
    if soilAt(x,z)!=previous || detonations!=1 {return 252;}
    return 0;
}
fn checkMud(){
    // Cover every millimetre, including both sides of each grid boundary.
    // Check signed interpolation near both ends of a crossing as well.
    let mm=0;
    while mm<204800 {
        if soilIndex(mm)!=mm/200 || (soilIndex(mm)>>3)!=mm/1600 {return 67;}
        let t=mm*48271%1000000;
        if destruction_edge_step(mm,t)!=mm*t/1000000 || destruction_edge_step(-mm,t)!=(-mm)*t/1000000 ||
           destruction_edge_step(mm,1000000)!=mm || destruction_edge_step(-mm,999999)!=(-mm)*999999/1000000 {return 68;}
        mm=mm+1;
    }
    let result=checkGroundMotion();if result {return result;}
    result=checkGouge();if result {return result;}
    result=checkExcavation();if result {return result;}
    return checkDrops();
}
