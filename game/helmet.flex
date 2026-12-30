// Helmet events follow the soldier, even when the fight outside has slowed.
// The receiver, mic and pulse bypass the external pressure and field filters.
global helmetBank=0;
global heartbeat=0;
global beatSample=0;
global pulseAge=90;
global pulseLevel=0;
global fieldPulse=0;
global interference=0;
global holdingBreath=0;
global inhaledAt=-90;
global lastEdge=0;
global releaseTicks=0;
global contactTicks=0;
global radioStage=0;
global radioSample=0;
global radioEnd=0;
global micSample=0;
global micEnd=0;
global helmetWet=0;
global receiverGate=0;
global receiverSeed=41;
global squelch=0;
global earLowL=0;
global earLowR=0;
global earBassL=0;
global earBassR=0;

fn initHelmet(data,bytes){
    if !mixer {return 0;}
    let bank=sa_wav(data,bytes,-1);
    if !bank || load64(bank+16)!=24000 || load64(bank+8)!=228000 {return 0;}
    helmetBank=load64(bank);
    // Two valve closures, a little turbulence and a soft chest resonance.
    // The second lands seven simulation ticks after the first.
    heartbeat=alloc(7600*2);
    let i=0;let phase=0;let bass=0;let seed=17;
    while i<7600 {
        let t=i;let hz=52;let level=940;let span=2650;
        if t>=2800 {t=t-2800;hz=67;level=650;span=3380;}
        seed=seed*6364136223846793005+1442695040888963407;
        bass=bass+((seed>>48)-bass)/17;
        phase=phase+as_step(hz+as_decay(t,1220)/20);
        let swing=as_sin(phase)+as_sin(phase*2)*2/5+as_sin(phase*3)/7+bass;
        let env=game_min(1000,t*6)*as_decay(t,span);
        game_short(heartbeat+i*2,as_limit(swing*env*level/2360000000));
        i=i+1;
    }
    return 1;
}
fn clearHelmetAudio(){
    radioSample=0;radioEnd=0;micSample=0;micEnd=0;beatSample=7600;
    receiverSeed=41;receiverGate=0;squelch=0;helmetWet=0;
    earLowL=0;earLowR=0;earBassL=0;earBassR=0;
}
fn resetHelmet(){
    holdingBreath=0;inhaledAt= -90;lastEdge=0;contactTicks=0;releaseTicks=0;
    pulseAge=90;fieldPulse=0;pulseLevel=0;interference=0;radioStage=0;
    clearHelmetAudio();
}
fn radioCall(stage,first,end){
    radioStage=stage;
    if helmetBank && !silent {radioSample=first;radioEnd=end;}
}
fn breathSound(first,count){
    if helmetBank && !silent {micSample=first;micEnd=first+count;}
}
fn helmetTick(){
    if state!=LIVE || blastTicks || aboard || spectator || craterView {
        resetHelmet();return 0;
    }
    let signed=spireDistance()-fieldRadius;
    let edge=game_abs(signed)-fieldHalfWidth;
    let closing=lastEdge-edge;lastEdge=edge;
    if !radioStage && signed>0 && edge<=8320 && closing>0 {radioCall(1,0,54000);}
    if fuse==fuseDuration {radioCall(3,90000,156000);}
    // Anticipate contact from actual approach speed. A sidestep or a
    // change of mind doesn't commit the player to a timed crossing.
    if !holdingBreath && localTick()-inhaledAt>60 &&
       ((closing>0 && edge<=closing*26) || edge<=0) {
        inhaledAt=localTick();
        if signed>0 {breathSound(156000,12000);}else {breathSound(168000,12000);}
    }
    if edge<=0 {
        holdingBreath=1;contactTicks=contactTicks+1;releaseTicks=0;
    }else if holdingBreath {
        // Debounce the moving surface so it cannot retrigger the gasp
        // every time the hull changes direction at the player's boots.
        releaseTicks=releaseTicks+1;
        if edge>65 || releaseTicks>=6 {
            holdingBreath=0;inhaledAt=localTick();
            if contactTicks>=9 {
                if signed<0 {breathSound(180000,24000);}else {breathSound(204000,24000);}
            }
            contactTicks=0;
        }
    }else if signed<0 && radioStage==1 && !fuse {
        releaseTicks=releaseTicks+1;
        if releaseTicks==42 {radioCall(2,54000,90000);}
    }
    pulseLevel=approach(pulseLevel,fieldLoad,32);
    pulseAge=pulseAge+1;
    if pulseLevel>80 && pulseAge>=34-game_min(9,contactTicks/17) {
        pulseAge=0;if heartbeat && !silent {beatSample=0;}
    }
    let thump=game_max(0,1000-pulseAge*188);
    if pulseAge>=7 {thump=game_max(0,700-(pulseAge-7)*126);}
    fieldPulse=thump*pulseLevel/1000;
    // The same irregular dropout reaches the radio, optic and display.
    let key=game_abs(fixed3_sin((localTick()/3)*59683));
    interference=fieldLoad*game_clamp((key-708000)/267,0,1000)/1000;
}

// A two-pole filter for each ear. Wet/dry and receiver gates ramp between
// samples so irregular host buffer sizes cannot produce zipper noise.
fn helmetMix(p){
    let target=fieldLoad*256;
    if !target && helmetWet<160 && !pulseLevel && radioSample>=radioEnd && micSample>=micEnd {return 0;}
    helmetWet=helmetWet+(target-helmetWet)/144;
    let wet=helmetWet/256;
    let left=sa_s16(p);let right=sa_s16(p+2);
    earLowL=earLowL+(left-earLowL)/9;earLowR=earLowR+(right-earLowR)/9;
    earBassL=earBassL+(earLowL-earBassL)/10;earBassR=earBassR+(earLowR-earBassR)/10;
    left=left+(earBassL*26/100-left)*wet/1000;
    right=right+(earBassR*26/100-right)*wet/1000;
    let local=0;
    if beatSample<7600 {
        local=sa_s16(heartbeat+2*beatSample)*pulseLevel/1000;
        beatSample=beatSample+1;
    }
    if micSample<micEnd {
        let level=720;
        if micSample<180000 {level=level*(1000-wet)/1000;}
        // Duck the bed under the close mic without affecting spatial delays.
        let distanceToEnd=micEnd-micSample;
        let size=24000;if micSample<180000 {size=12000;}
        let dip=game_clamp(game_min(distanceToEnd,size-distanceToEnd)/5,0,424);
        left=left*(1000-dip)/1000;right=right*(1000-dip)/1000;
        local=local+sa_s16(helmetBank+2*micSample)*level/1000;
        micSample=micSample+1;
    }
    receiverSeed=receiverSeed*6364136223846793005+1442695040888963407;
    let hiss=receiverSeed>>48;
    squelch=squelch+(hiss-squelch)/4;
    let transmission=0;
    let gain=game_max(0,1000-wet*13/10-interference*2);
    receiverGate=receiverGate+(gain*128-receiverGate)/72;
    // A burst of squelch on each shoulder of the field. The carrier
    // almost disappears in the core, exposing the close heartbeat.
    let fringe=wet*(1000-wet)/250;
    let amount=wet/100+interference/112+fringe*(38+interference/21)/1000;
    if radioSample<radioEnd {
        transmission=sa_s16(helmetBank+2*radioSample)*receiverGate/256000;
        amount=amount+9;
        if radioEnd-radioSample<1100 {amount=amount+32;}
        radioSample=radioSample+1;
    }
    let static=(hiss+squelch)*amount/1450;
    local=local+static+transmission;
    as_stereo_s16(p,as_limit(left+local),as_limit(right+local-transmission/6));
}
