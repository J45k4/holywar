// The boots follow the same height as loose objects. The player's upper
// body lags a moving support, pitching on heave and banking with the
// local gradient. Angles are millidegrees, positions are millimetres.
global neckRise=0;
global neckSpeed=0;
global groundPitch=0;
global pitchSpeed=0;
global groundRoll=0;
global rollSpeed=0;
fn resetStance(){
    neckRise=0;neckSpeed=0;groundPitch=0;pitchSpeed=0;groundRoll=0;rollSpeed=0;
}
fn stanceMoving(){
    return neckRise || neckSpeed || groundPitch || pitchSpeed || groundRoll || rollSpeed;
}
// Ease upright during the turn to see over the lip of a deep crater.
// Return to a normal stance as the boots climb out.
fn lookoutRise(){
    return game_clamp(-game_y(player)-820,0,420);
}
fn eyeAboveGround(){
    if !lineFront {return 1290;}
    return 1290+lookoutRise()*easeFlight(age-turnBegin,marchStart-turnBegin)/1000;
}
fn followFooting(){
    let x=game_x(player);let z=game_z(player);
    let floor=terrainAt(x,z);
    if walkingDeck>=0 {floor=deckFloor;}
    let rise=0;let pitch=0;let roll=0;
    let eyeHeight=game_y(sight);
    if inCollapse() {
        // The end camera takes over movement. Keep gravity until the
        // boots reach ground even if the player jumped during the fuse.
        let previous=game_y(player);
        // The blast can excavate the ground faster than a body can fall.
        if previous-floor>250 {store64(player+48,0);}
        // On the ignition tick walkPlayer has already integrated gravity.
        if age && !game_grounded(player) {game_walk(player,ground,0,0,0,5);}
        if game_grounded(player) || game_y(player)<=floor {
            rise=game_clamp(floor-previous,-72,72);
            store64(player+8,floor);store64(player+40,0);store64(player+48,1);
        }
        eyeHeight=game_y(player)+eyeAboveGround();
    }else if game_grounded(player) {
        // Walking already resolved the floor and gait. Only the local
        // vertical motion of that support drives the upper body.
        rise=game_clamp(groundVelocity(x,z)/60,-72,72);
    }
    if game_grounded(player) {
        let yaw=game_freecam_yaw(sight);
        let c=fixed3_cos(yaw);let s=fixed3_sin(yaw);
        let dx=groundOffset(x+600,z)-groundOffset(x-600,z);
        let dz=groundOffset(x,z+600)-groundOffset(x,z-600);
        pitch=game_clamp((s*dx-c*dz)*45/1000000+rise*113,-2700,2700);
        roll=game_clamp((c*dx+s*dz)*58/1000000,-2000,2000);
    }
    neckRise=game_clamp(neckRise-rise*3/4,-92,92);
    neckSpeed=(neckSpeed*67-neckRise*22)/100;
    neckRise=neckRise+neckSpeed;
    pitchSpeed=(pitchSpeed*60+(pitch-groundPitch)*31)/100;
    rollSpeed=(rollSpeed*62+(roll-groundRoll)*25)/100;
    groundPitch=game_clamp(groundPitch+pitchSpeed,-3300,3300);
    groundRoll=game_clamp(groundRoll+rollSpeed,-2400,2400);
    if !neckSpeed && game_abs(neckRise)<5 {neckRise=0;}
    if !pitchSpeed && game_abs(groundPitch)<4 {groundPitch=0;}
    if !rollSpeed && game_abs(groundRoll)<5 {groundRoll=0;}
    store64(sight+8,eyeHeight+neckRise);
}
