// The sealed bay rides with the camera. Its deck, hatch and sill use the
// battlefield coordinates at touchdown. The battle runs on negative ticks
// until release. Only the mission clock and player input wait for the ramp.
global aboard=0;
global flight=0;
global touchdown=528;
global hatchRelease=570;
global exitTick=744;
global door=0;
global crewCount=8;
global cabinTime=0;
global hullHit=0;
global hitSide=0;
global hitZ=0;
global impactAge=0;
global surge=0;
global surgeSpeed=0;
global heave=0;
global heaveSpeed=0;
global cabinBank=0;
global cabinPitch=0;
global runOut=0;
global thrust=0;
global engineLoop=0;
global hullEmitter=0;

fn inTransport(){return aboard;}
fn bayOpen(){return door;}
fn easeFlight(t,duration){
    let u=game_clamp(t,0,duration)*1000/duration;
    return u*u*(3000-2*u)/1000000;
}
// Shared by the altimeter, moving collision frame, gun lead and audio.
// The orbital fall blends into the final 90 ticks of braking. Keep the
// physical deck in millimetres even when the display rounds up a metre.
fn approachHeight(when){
    let left=game_max(0,touchdown-exitTick-when);
    let arc=game_max(0,left-90);let burn=touchdown-90;
    return 6*left*left+(216000000-6*touchdown*touchdown)*arc*arc*arc/(burn*burn*burn);
}
fn heightAboveGround(){return (approachHeight(flight-exitTick)+999)/1000;}
fn initTransport(data,bytes){
    if !mixer {return 0;}
    let bank=sa_wav(data,bytes,-1);
    if !bank || load64(bank+16)!=24000 || load64(bank+8)!=264000 {return 0;}
    let p=load64(bank);
    store64(clips+19*8,sa_clip(p,120000,24000,0));
    let j=0;
    while j<3 {
        store64(clips+(20+j)*8,sa_clip(p+240000+96000*j,48000,24000,-1));
        j=j+1;
    }
    hullEmitter=alloc(24);initDrives();
    return 1;
}
fn transportSound(){
    if !mixer || !hullEmitter || silent || state!=LIVE {return 0;}
    updateAlarm();
    // The engine is fixed to the airframe behind the listener. Air rush
    // recedes as the brakes bite and the pressure doors expose the storm.
    let level=(235+thrust/3)*(1000-easeFlight(flight-touchdown,135))/1000;
    let rate=807+thrust*43/100;
    if !engineLoop && level {
        engineLoop=sa_play(mixer,load64(clips+19*8),0,1000,68000,level,rate,8);
        sa_radius(mixer,engineLoop,3900);
    }
    if engineLoop {sa_update(mixer,engineLoop,0,1000,68000,level,rate);}
    if flight==hatchRelease {
        game_vector(hullEmitter,0,1240,60300);
        worldSound(22,hullEmitter,830,838);
    }
    if flight>610 && flight<737 && (flight-610)%16==0 {
        localSound(4,360,1140+(flight*17)%260);
    }
}
fn cabinImpact(side,power,clip,rate){
    // One hull contact drives the pressure thud, head, loose straps,
    // power dip, and the knees and shoulders of the whole fireteam.
    impactAge=0;hullHit=power;hitSide=side;
    // Alternate conduit bays. Sound, local spill and sparks share the hit.
    hitZ=62000+1300*(flight/70%3);
    surgeSpeed=surgeSpeed-side*power*35/1000;
    heaveSpeed=heaveSpeed-power*44/1000;
    if hullEmitter {
        game_vector(hullEmitter,side*1650,2411*game_abs(side),hitZ);
        worldSound(clip,hullEmitter,power+75,rate);
    }
}
fn cabinBreach(hole,count){
    // Impacts are local to the moving pressure bay, just like the engine.
    let side=1;if game_x(hole)>0 {side= -1;}
    let kick=455;if !count {kick=950;}
    heaveSpeed=heaveSpeed-kick*27/1000;surgeSpeed=surgeSpeed-side*kick*22/1000;
    hullHit=game_max(hullHit,kick);
    if hullEmitter && !silent {
        game_vector(hullEmitter,-game_x(hole),game_y(hole),64500-game_z(hole));
        sa_emit_at(mixer,punctureClip,hullEmitter,938,889+(count*173)%350,9);
        if !count {worldSound(21,hullEmitter,858,1318);}
    }
}
fn crewMember(i){return passenger(shipCount-1,i);}
// Solve a braced leg between a moving hip and an ankle fixed on the
// non-slip floor. The knee bends forward while both soles stay planted.
fn braceLeg(a,side,hip,heading,height,stagger){
    let j=2;if side>0 {j=5;}
    let z=side*stagger;
    let span=game_min(880,fixed3_root((height-100)*(height-100)+z*z));
    let bend=fixed3_atan2_mdeg(fixed3_root(880*880-span*span),span);
    let angle=fixed3_atan2_mdeg(-z,height-100);
    let joint=poseScratch+232;let knee=joint+24;let foot=knee+24;
    let q=foot+24;let local=q+32;
    offsetPose(joint,hip,heading,108*side,0,0);
    composeQ(q,heading,axisQ(local,0,angle+bend));
    attachPiece(a,j,joint,q,side*108,980,0);
    offsetPose(knee,joint,q,0,-440,0);
    composeQ(q,heading,axisQ(local,0,angle-bend));
    attachPiece(a,j+1,knee,q,side*108,540,0);
    offsetPose(foot,joint,heading,0,100-height,z);
    composeQ(q,heading,axisQ(local,1,-side*6800));
    attachPiece(a,j+2,foot,q,side*108,100,0);
}
// The same eight stances serve the opening view and every moving deck.
// At touchdown the camera faces world -Z, the ship's local +Z exit.
fn seatSeed(i){return (i*567+641)%1000;}
fn seatX(i){return (2*(i%2)-1)*(1035+seatSeed(i)/13);}
fn seatZ(i){
    let z=2900-i/2*1300;
    if i>=6 {z= -2300;}
    return z-seatSeed(i)/4+147;
}
fn braceAt(a,i,when,impact,shift,bump,ready,deck){
    let side=2*(i%2)-1;let row=i/2;let seed=seatSeed(i);
    let beat=when*(281+seed/6)+i*119452;
    let breath=fixed3_sin(beat);
    let brace=impact*(750+seed/3)/1000;
    let lean=shift*(55+seed/15);
    let heading=poseScratch;let spine=heading+32;let swing=spine+32;let tmp=swing+32;
    let hip=tmp+32;let shoulder=hip+24;let neck=shoulder+24;
    let turn=side*(61200+seed*57);
    if !row {turn=side*(44500+seed*20);}
    turn=turn-side*ready*32;
    if i<6 {
        // The departing pairs look and turn into the aisle as the
        // ramp unlocks. The last two stay braced against the hull.
        turn=gaitMix(turn,side*6400,easeFlight(ready-544,434));
    }
    axisQ(heading,1,turn+180000*(deck!=0));
    if deck {composeQ(heading,deck+24,heading);}
    let height=943+seed/68+breath/250000-brace*54/1000-ready/50;
    offsetPose(hip,a,heading,0,height,0);
    braceLeg(a,-1,hip,heading,height,72+seed/23);
    braceLeg(a,1,hip,heading,height,72+seed/23);
    composeQ(spine,heading,axisQ(tmp,0,-4200+breath/1800+side*lean-brace*8-ready*3));
    composeQ(spine,spine,axisQ(tmp,2,bump*17+fixed3_sin(beat/2)/550));
    attachPiece(a,0,hip,spine,0,980,0);
    attachPiece(a,13,hip,spine,0,980,0);
    // Keep the neck anchored when a soldier checks the hatch or flinches.
    offsetPose(neck,hip,spine,0,549,-14);
    let glance=fixed3_sin(beat/2+14206)/82+side*(seed*24-16700)-side*ready*19;
    composeQ(swing,spine,axisQ(tmp,1,glance));
    composeQ(swing,swing,axisQ(tmp,0,-1700+breath/392-brace*9));
    attachPiece(a,1,neck,swing,0,1529,-14);
    offsetPose(shoulder,hip,spine,0,410,0);
    // Keep the long nose down in the crowded aisle. Lift into the
    // existing ready pose as the hatch opens and the pairs turn out.
    let pitch=gaitMix(-28400+seed*9,-2700+seed*6,ready);
    carryRifle(a,shoulder,spine,pitch+breath/615+ready*13-brace*3,
               13800-ready*10+lean/7,3620+bump*5,-27+ready/22,brace/48,0);
    rifleArms(a,shoulder,spine,321+brace/6);
}
fn braceCrew(){
    let i=0;
    while i<crewCount {
        let a=crewMember(i);
        game_vector(a,seatX(i),180,64500-seatZ(i));
        braceAt(a,i,cabinTime,hullHit,surge,heave,easeFlight(flight-touchdown,80),0);
        i=i+1;
    }
}
fn cabinView(){
    let t=cabinTime;
    let vibration=thrust+2*hullHit;
    let ease=1000-runOut;
    let sway=fixed3_sin(t*555)*28/1000000+fixed3_sin(t*1937)*7/1000000;
    let bounce=fixed3_sin(t*7217)*vibration/127000000+fixed3_sin(t*11157)*vibration/243000000;
    cabinBank=(sway*33+surge*38+fixed3_sin(t*5635)*vibration/5740000)*ease/1000;
    cabinPitch=(fixed3_sin(t*712)*430/1000000+heave*38+bounce*33)*ease/1000;
    let x=(sway+surge)*ease/1000;
    let y=1290+(453+heave+bounce+fixed3_cos(t*518)/73000)*ease/1000;
    if runOut {
        let pace=game_min(1000,game_min(runOut,1000-runOut)*5);
        y=y+fixed3_sin(runOut*2560)*pace/30000000;
        x=x+fixed3_sin(runOut*1280)*pace/32000000;
    }
    game_vector(sight,x,y,65700-6700*runOut/1000);
}
fn boardTransport(){
    aboard=1;flight=0;tick= -exitTick;door=0;runOut=0;cabinTime=0;
    surge=0;surgeSpeed=0;heave=0;heaveSpeed=0;thrust=230;
    hullHit=0;hitSide=0;hitZ=0;impactAge=1000;engineLoop=0;
    game_freecam_set(sight,0,1743,65700,0,-7200);
    cabinView();braceCrew();listen();
}
fn leaveTransport(){
    if !aboard || state!=LIVE {return 0;}
    if engineLoop {sa_stop(mixer,engineLoop,0);engineLoop=0;}
    if tick<0 {
        resetSound();finishApproach();
    }
    aboard=0;door=0;
    game_freecam_set(sight,0,1290,59000,0,19600);
    // Keep movement keys held across the sill. No buffered fire, jump
    // or bomb placement from handling equipment inside the cabin.
    let keys=game_input_held(input)&47;
    game_input_clear(input);game_input_sample(input,keys);
    listen();startMachine(1);
    return 1;
}
fn stepTransport(){
    cabinTime=cabinTime+1;
    if state==TITLE {cabinView();braceCrew();return 1;}
    flight=flight+1;tick=flight-exitTick;
    if flight>=exitTick {approachBattle();return leaveTransport();}
    let held=game_input_held(input);
    game_freecam_look(sight,(((held>>10)&1)-((held>>9)&1))*1400,(((held>>11)&1)-((held>>12)&1))*1180);
    thrust=game_min(1000,293+flight*2)*(1000-easeFlight(flight-touchdown+22,58))/1000;
    hullHit=hullHit*92/100;impactAge=impactAge+1;
    if flight==78 {cabinImpact(-1,624,20,971);}
    if flight==193 {cabinImpact(1,856,21,1025);}
    if flight==226 {cabinImpact(-1,453,20,1253);}
    if flight==348 {cabinImpact(-1,1000,21,895);}
    if flight==433 {cabinImpact(1,733,20,807);}
    if flight==touchdown {cabinImpact(0,979,21,738);}
    surgeSpeed=surgeSpeed*81/100-surge*14/100;
    heaveSpeed=heaveSpeed*76/100-heave*19/100;
    surge=surge+surgeSpeed;heave=heave+heaveSpeed;
    if !surgeSpeed && game_abs(surge)<8 {surge=0;}
    if !heaveSpeed && game_abs(heave)<6 {heave=0;}
    door=easeFlight(flight-hatchRelease-12,54);
    runOut=easeFlight(flight-598,exitTick-598);
    if flight>=hatchRelease {
        // Ease the view back down the aisle, then lift toward the crown
        // only after the eye clears the door frame.
        let yaw=(game_freecam_yaw(sight)+180000)%360000-180000;
        let pitch= -7200+6050*door/1000+30800*easeFlight(flight-668,37)/1000
                   -10050*easeFlight(flight-716,27)/1000;
        let weight=game_clamp(flight-hatchRelease,1,39);
        let divisor=game_min(540/weight,game_max(1,696-flight));
        game_freecam_look(sight,-yaw/divisor,(pitch-game_freecam_pitch(sight))/divisor);
    }
    cabinView();listen();
    if tick<battleStart {braceCrew();}
    approachBattle();transportSound();
    return 1;
}
