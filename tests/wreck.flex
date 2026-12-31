// Invariants shared by the native game and the WebAssembly simulation.
// A projected edge can cut either end of a support span or lie exactly
// on a node. Compare clipping against evaluating every node directly.
fn checkSupportSpans(){
    let slope= -9;
    while slope<=9 {
        let u= -80;
        while u<=80 {
            let first=destruction_span_first(u,slope,2);let last=destruction_span_last(u,slope,17);
            let i=2;
            while i<=17 {
                if (i>=first && i<=last)!=(u+i*slope>=0) {return 241;}
                i=i+1;
            }
            u=u+1;
        }
        slope=slope+1;
    }
    return 0;
}
fn checkSplit(){
    if cutFault || wreckFaults || hullPieces<56 || hullPieces>74 || wreckCount!=hullPieces+5 {return 190;}
    if !cutVolume || game_abs(cutVolume-cutTotal)*5000>cutVolume {return 191;}
    let used=wreckCount+1;
    if airBodies {used=wreckLimit+airBodies+1;}
    if load64(wreckWorld+8)!=used || rigidCount!=wreckCount+airBodies ||
       wreckHits!=airDents || wreckTouchdowns || wreckRest {return 192;}
    let i=0;
    while i<wreckCount {
        let p=cell(i);let s=section(i);let b=wreckBody(i);
        if load64(p)<4 || load64(p+8)<4 || load64(p+96)<=0 || load64(p+104)<=0 {return 193;}
        if game_x(s)!=game_x(p+72)+spireX || game_z(s)!=game_z(p+72)+spireZ || game_y(s)!=altitude+game_y(p+72) {return 194;}
        if load64(s+48)!=1000000 || load64(s+64)!= -1 {return 195;}
        let k=112;
        while k<144 {
            if !ph_finite(load64(b+k)) || !ph_lt(0,load64(b+k)) {return 196;}
            k=k+8;
        }
        i=i+1;
    }
    return 0;
}
fn checkLandings(){
    if wreckFaults || cutFault || !wreckCollisions || wreckHits<wreckCount/2 {return 197;}
    if wreckPeak>=20000 || wreckTouchdowns<wreckCount*4/5 || !wreckRest {return 198;}
    if wreckDents!=wreckHits || wreckLaunched!=wreckCount {return 239;}
    let i=0;let holes=0;
    while i<game_min(markLimit,wreckHits) {
        let m=impactMark(i);
        if !load64(m+32) || load64(m+40)<420 || load64(m+48)<32 || load64(m+72)<500 {return 199;}
        if soilAt(game_x(m),game_z(m))<game_y(m)-15 {holes=holes+1;}
        i=i+1;
    }
    if holes<i/2 {return 240;}
    // A final landing can wake a previously stationary support.
    while age<1800 && (rigidRest<rigidCount || waveActive || stanceMoving()) && !wreckFaults {simulate();}
    if rigidRest!=rigidCount || wreckRest!=wreckCount || wreckFaults || waveActive || stanceMoving() || shake {return 200;}
    i=0;
    while i<wreckCount {
        let s=section(i);let p=cell(i);let b=wreckBody(i);
        if load64(s+56)!=DS_QUIET || ph_vdot(b+64,b+64) || ph_vdot(b+88,b+88) {return 201;}
        let j=0;
        while j<load64(p) {
            let v=wreckPoint(i,j);
            if game_y(v)+15<terrainAt(game_x(v),game_z(v)) {return 202;}
            j=j+1;
        }
        i=i+1;
    }
    return 0;
}
// Test-only accessors for independent geometry and momentum measurements.
fn trialWreck(seed){
    resetRange();seedWreck(seed);detonateCharge();
    if soilAt(0,0)>=0 {return 0;}
    while age<blastTicks {simulate();}
    if checkSplit() {return 0;}
    return wreckCount;
}
// Momentum and drop tests supply their own initial velocities.
fn isolateWreck(){
    wreckLaunched=wreckCount;
    let i=0;while i<wreckCount {store64(section(i)+272,0);i=i+1;}
}
fn trialVolume(){return cutVolume;}
fn trialWorld(){return wreckWorld;}
fn trialRest(){return wreckRest;}
fn trialHits(){return wreckHits;}
fn trialFault(){return cutFault+wreckFaults;}
