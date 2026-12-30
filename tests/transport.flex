// Same flight, controls and mixer in the desktop and WebAssembly builds.
fn matchingBytes(a,b,bytes){
    let j=0;
    while j<bytes {
        if load64(a+j)!=load64(b+j) {return 0;}
        j=j+8;
    }
    return 1;
}
fn checkTransport(samples,bytes){
    resetGame(LIVE);let startSounds=sa_pending(mixer);
    let size=5*slots*roundBytes;
    let initial=alloc(size);gr_copy(initial,rounds,size);
    let airSize=missileBytes*missileSlots;
    let flights=alloc(airSize);gr_copy(flights,missiles,airSize);
    let hull=alloc(144);gr_copy(hull,airframeState(1),144);
    let bytesAboard=suitBytes()*crewCount*shipCount;
    let team=alloc(bytesAboard);gr_copy(team,passenger(0,0),bytesAboard);
    let records=crewCount*shipCount*manifestBytes();
    let seats=alloc(records);gr_copy(seats,manifests,records);
    let holes=alloc(breachSpan()*shipCount);gr_copy(holes,perforations,breachSpan()*shipCount);
    if thrown!=8 || seatsAboard(1) || seatsAboard(6)!=6 || cabinLosses!=2 || disembarked {return 60;}
    if breachCount(6)!=5 || breachCount(1)!=3 || load64(airframeState(6)+56)!=65 {return 87;}
    let debris=alloc(airParts*56);
    let part=0;
    while part<airParts {gr_copy(debris+part*56,section(hullRegistered(1)+part),56);part=part+1;}
    if !shipLost(1) || lostShips!=1 || cannonHits!=8 || load64(hull+96)!=1 {return 45;}
    let n=0;
    while n<5 {
        let hole=breach(6,n);
        let exitTime=load64(hole+88)-exitTick-1;
        if game_y(hole+64)!=180 || exitTime<=load64(hole+48) || exitTime>load64(hole+48)+3 {return 99;}
        n=n+1;
    }
    let shots=launched;let craters=detonations;let firedAir=firedMissiles;
    let reflected=shieldHits;let rockets=footShots;let exploded=missileHits;
    if shots<=craters || craters<300 || firedAir<=exploded || !reflected || !rockets || !exploded {return 41;}
    resetGame(TITLE);
    if initTransport(samples,bytes-1) || !initTransport(samples,bytes) {return 14;}
    walkTicks(33,50);
    if !inTransport() || flight || bayOpen() || tick!= -exitTick || launched || sa_active(mixer) {return 18;}
    if beginPlay()!=LIVE || !engineLoop || powered || sa_active(mixer)!=1 {return 19;}
    look(108,20);
    if !game_freecam_yaw(sight) || game_freecam_pitch(sight)>= -7200 {return 20;}
    look(-108,-20);
    let height=heightAboveGround();let low=0;
    let booms=0;let doors=0;let peak=0;let idle=0;
    let left=0;let right=0;let contacts=0;let warning=0;
    let i=0;
    while i<exitTick-1 {
        if i==80 {
            let time=cabinTime;let liftBefore=heave;
            togglePause();walkTicks(1,37);look(230,33);
            if leaveTransport() || flight!=i || heave!=liftBefore || cabinTime!=time {return 21;}
            if load64(soundBlock(400)) || beginPlay()!=LIVE || !inTransport() {return 22;}
        }
        // Try firing, planting, aiming and jumping in the bay.
        setInput(8192|64|128|16);
        simulate();i=i+1;
        if tick!=i-exitTick || missionTicks || !aboard || ammo!=30 || fired || ADS || hp!=100 || planting ||
           powered || game_z(player)!=59000 {return 23;}
        if tick<battleStart && (launched || firedMissiles) {return 38;}
        // Both sides are fighting below the sealed ship during descent.
        if i==touchdown-1 && (!launched || !detonations || !firedMissiles || !shieldHits || bayOpen()) {return 42;}
        if i==hatchRelease+38 && (!footShots || !missileHits || !waveActive) {return 43;}
        let h=heightAboveGround();
        if h>height || (i<touchdown && !h) || (i>=touchdown && h) {return 24;}
        height=h;
        if door<doors || (door && i<=touchdown) || (runOut>500 && door<1000) {return 25;}
        doors=door;
        let deck=game_y(lander(6));let j=0;
        while j<crewCount {
            let a=crewMember(j);
            if load64(seat(6,j))==FALLEN {
                if j>=2 || down(a) || load64(seat(6,j)+16)>tick {return 88;}
                if i>=hatchRelease && game_y(pieceAt(a,1))-deck>830 {return 89;}
            }else if game_abs(game_y(pieceAt(a,4))-264-deck)>3 || game_abs(game_y(pieceAt(a,7))-264-deck)>3 ||
               game_y(pieceAt(a,1))-deck<1600 {return 26;}
            j=j+1;
        }
        // Every hole must coincide with the swept contact of an airborne
        // upper-gun projectile. Lives and hull cannot change before that.
        if breachCount(6)>contacts {
            let at=breach(6,contacts);let b=0;j=0;
            while j<slots {
                let r=roundAt(0,j);
                if load64(r+136)==7 && load64(r+96)==load64(airframeState(6)+128) {b=r;}
                j=j+1;
            }
            if !b || game_z(b)<60295 || game_z(b+72)>60295 || load64(at+48)!=tick ||
               load64(at+56)!=2 || game_abs(game_z(at)-4205)>2 || !deck || i>=touchdown {return 90;}
            contacts=contacts+1;
        }
        if !contacts && (alarmLoop || cabinLosses || seatsAboard(6)!=8) {return 91;}
        if alarmLoop {
            let voice=sa_voice(mixer,alarmLoop);
            if !voice || load64(voice+SA_CLIP)!=alarmClip || i>=hatchRelease {return 92;}
            warning=warning+1;
        }
        if i==touchdown && (!alarmLoop || cabinLosses!=2 || seatsAboard(6)!=6) {return 93;}
        if !impactAge {
            booms=booms+1;left=0;right=0;
            if !sa_pending(mixer) || !hullHit {return 27;}
        }
        low=game_min(low,heave);
        let p=soundBlock(400);let l=0;let r=0;
        j=0;while j<400 {
            l=l+game_abs(sa_s16(p+j*4));r=r+game_abs(sa_s16(p+j*4+2));j=j+1;
        }
        // Looking forward, the first quarter second of each hit must
        // be louder on the side of the conduit that is throwing sparks.
        if hitSide && impactAge<15 {
            left=left+l;right=right+r;
            if impactAge==14 && (right-left)*hitSide<=(right+left)/20 {return 31;}
        }
        let level=l+r;
        if i<=60 {idle=idle+level;}
        peak=game_max(peak,level);
        // Even when looking back at landing, turn smoothly toward the exit.
        if i==touchdown {look(1730,136);}
    }
    if game_freecam_yaw(sight) || game_freecam_pitch(sight)!=19600 {return 40;}
    simulate();
    if contacts!=5 || warning<90 || alarmLoop || carriedFaults || !matchingBytes(holes,perforations,breachSpan()*shipCount) {return 94;}
    if doors!=1000 || booms!=6 || low> -45 || !idle || peak<idle/30 {return 28;}
    if aboard || flight!=exitTick || tick || missionTicks || door || engineLoop || !powered ||
       !launched || game_z(sight)!=59000 || game_freecam_yaw(sight) || game_freecam_pitch(sight)!=19600 {return 29;}
    if !matchingBytes(initial,rounds,size) || !matchingBytes(flights,missiles,airSize) ||
       launched!=shots || detonations!=craters || firedMissiles!=firedAir ||
       shieldHits!=reflected || footShots!=rockets || missileHits!=exploded {return 39;}
    if !matchingBytes(hull,airframeState(1),144) || cannonHits!=8 {return 46;}
    if !matchingBytes(team,passenger(0,0),bytesAboard) || !matchingBytes(seats,manifests,records) {return 61;}
    part=0;
    while part<airParts {
        if !matchingBytes(debris+part*56,section(hullRegistered(1)+part),56) {return 46;}
        part=part+1;
    }
    simulate();
    if fired || planting || !game_grounded(player) || tick!=1 || missionTicks!=1 {return 30;}
    walkTicks(0,7);if detonations!=craters+17 {return 32;}
    // A skip after the door starts moving carries the in-flight projectiles
    // through the remaining ramp time with no duplicate shots.
    resetGame(TITLE);beginPlay();walkTicks(0,exitTick-96);
    if !door || !shieldHits || !missileHits || !leaveTransport() || tick ||
       !matchingBytes(initial,rounds,size) || !matchingBytes(flights,missiles,airSize) ||
       !matchingBytes(hull,airframeState(1),144) {return 44;}
    if !matchingBytes(team,passenger(0,0),bytesAboard) || !matchingBytes(seats,manifests,records) {return 62;}
    // A skip in the middle of the warning preserves the hull and the
    // fallen soldiers. Muting releases the horn and resuming tracks its age.
    resetGame(TITLE);beginPlay();walkTicks(0,480);
    if !alarmLoop || !cabinLosses || breachCount(6)>=5 {return 95;}
    toggleAudio();walkTicks(0,2);
    if alarmLoop || sa_active(mixer) || sa_pending(mixer) {return 96;}
    toggleAudio();simulate();
    if !alarmLoop || !leaveTransport() || alarmLoop || cabinLosses!=2 ||
       !matchingBytes(holes,perforations,breachSpan()*shipCount) ||
       !matchingBytes(team,passenger(0,0),bytesAboard) || !matchingBytes(seats,manifests,records) {return 97;}
    // With no upper feed the same descent cannot tear this bay or
    // trigger a siren. The other four guns keep firing.
    resetGame(TITLE);beginPlay();store64(station(0)+120,0);walkTicks(0,touchdown);
    if !launched || breachCount(6) || alarmLoop || cabinLosses || seatsAboard(6)!=crewCount {return 98;}
    // A skip during a boom discards queued sounds. Mute and resume
    // restore only the bed, never a missed strike or the spire motor.
    resetGame(TITLE);beginPlay();walkTicks(0,78);
    toggleAudio();walkTicks(33,20);
    if sa_active(mixer) || sa_pending(mixer) || load64(soundBlock(400)) {return 33;}
    toggleAudio();simulate();
    if !engineLoop || powered || sa_pending(mixer) {return 34;}
    if !leaveTransport() || leaveTransport() || inTransport() || !powered || engineLoop ||
       sa_pending(mixer)!=startSounds || sa_active(mixer) {return 35;}
    simulate();if game_z(player)>=59000 {return 36;}
    // Even the first step off the ramp shifts the path of later sweeps.
    walkTicks(0,420);
    if state!=LOST || beginPlay()!=LIVE || inTransport() || hp!=100 {return 37;}
    return 0;
}
