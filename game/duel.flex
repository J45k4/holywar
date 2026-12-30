import "body_field.flex";
global PERSONAL=6;
global personalBlocks=0;
global guardHits=0;
global hitSlots=12;
global guardHitBytes=128;
global duelScratch=0;
global duelStart=305;
// Separate the free reach from the slower travel inside the field.
// Leave room for the crossed blades between the two bodies.
global bladeSpace=1180;
global cutRange=1580;
global cutBegin=49;
global cutEnd=75;
global blockRate=113;
global reachTicks=10;
global thrustTicks=57;
global extension=0;
global quickCut=0;
global knifeMark=0;
global knifePoint=0;
global bladeTravel=0;
global bladeTarget= -1;
global bladeBounce=0;
global bladeWait=0;
global raised=0;
global counter=0;
global counterRest=0;
global counterBlocks=0;
global parriedAt=0;
global cutLanded=0;
global clash=0;
global clashTime= -10000;
global footPhase=0;
global duelistStep=0;
global sideStep=0;
global guardReady=0;
global duelView=0;
global breached=0;
global breachIndex= -1;
global cuts=0;
fn guardHit(i){return guardHits+(i%hitSlots)*guardHitBytes;}
fn resetDuel(){
    if !guardHits {
        guardHits=alloc(hitSlots*guardHitBytes);duelScratch=alloc(144);clash=alloc(24);
        knifeMark=alloc(guardHitBytes);knifePoint=alloc(24);
    }
    gr_zero(guardHits,hitSlots*guardHitBytes);
    let i=0;
    while i<hitSlots {store64(guardHit(i)+24,-10000);i=i+1;}
    personalBlocks=0;resetBodies();
    bladeTravel=0;bladeTarget= -1;bladeBounce=0;bladeWait=0;raised=0;
    extension=0;quickCut=0;sideStep=0;guardReady=0;duelView=0;
    gr_zero(knifeMark,guardHitBytes);game_vector(knifePoint,0,0,0);
    counter=0;counterRest=0;counterBlocks=0;footPhase=0;duelistStep=0;
    breached=0;breachIndex= -1;cuts=0;
    parriedAt=0;cutLanded=0;clashTime= -10000;game_vector(clash,0,0,0);
}
fn sightGuard(limit){
    return guardRay(sight,game_freecam_fx(sight),game_freecam_fy(sight),game_freecam_fz(sight),limit);
}
// Keep two coordinates. Tracers, sparks, the source of the sound and
// ricochets retain the original world hit. Only the luminous ripple
// stays attached to the moving limb. fitField(id) supplies its pivot.
fn fieldOrientation(id,limb){
    let pose=guardPoseAt(id);
    let q=axisQ(bodyScratch+32,1,load64(pose+168));
    let rig=fighterPose(id);
    let at=load64(guardAt(id)+56);
    if at {
        let hinge=fallRig+64;
        if limb>=9 {
            hinge=fallRig;
            if (limb-9)%3==0 {hinge=hinge+32;}
        }
        let angle=fixed3_atan2_mdeg(load64(hinge),load64(hinge+8));
        composeQ(q,q,axisQ(bodyScratch,0,angle));
    }
    if id<vanguard && limb<9 {composeQ(q,q,rig);}
    if limb<2 {composeQ(q,q,pose);}
    else if limb>=5 && limb<=8 {
        let arm=32+(limb-5)/2*32;
        composeQ(q,q,pose+arm);
        if id<vanguard && !(limb%2) {composeQ(q,q,rig+arm);}
    }
    else if limb>=9 {
        let leg=(limb-9)/3;let link=(limb-9)%3;
        if id<vanguard {composeQ(q,q,guardLeg(id,leg*2-1)+link*32);}
        else if !link {
            let at=pose+96+leg*16;
            composeQ(q,q,axisQ(bodyScratch,0,fixed3_atan2_mdeg(load64(at),load64(at+8))));
        }else if link==1 {composeQ(q,q,axisQ(bodyScratch,0,load64(pose+128+leg*8)/1000));}
    }
    return q;
}
fn bindRipple(m,id,limb){
    let b=fieldPart(limb);
    store64(m+96,limb);
    turnVector(m+104,fieldOrientation(id,limb),game_x(m)-game_x(b),game_y(m)-game_y(b),game_z(m)-game_z(b),-1);
}
fn ripplePoint(m,id){
    let limb=load64(m+96);let v=m+104;let p=bodyScratch+64;
    offsetPose(p,fieldPart(limb),fieldOrientation(id,limb),game_x(v),game_y(v),game_z(v));
    return p;
}
// Each entry holds the exact contact, time, emitter, owner, normal,
// impulse type, joint and local offset.
fn glance(from,at,id,kind){
    let m=guardHit(guardHitsCount());
    gr_copy(m,at,24);store64(m+24,tick);
    gr_copy(m+32,from,24);store64(m+56,id);
    let n=armourNormal(m+64,id,at);
    store64(m+88,kind);bindRipple(m,id,guardLimb);
    if kind==3 {
        flankBlocks=flankBlocks+1;
        worldSound(38,at,127,971+113*id);
        worldSound(30+id%2,at,284,754+101*id);
        return 0;
    }
    if kind==2 {
        cuts=cuts+1;worldSound(31,at,590,1251);worldSound(38,at,425,1310);
        return 0;
    }
    let b=ricochet((personalBlocks+rifleBlocks)%ricochetSlots);
    let d=game_max(1,distance(from,at));
    let vx=(game_x(at)-game_x(from))*2890/d;
    let vy=(game_y(at)-game_y(from))*2890/d;
    let vz=(game_z(at)-game_z(from))*2890/d;
    let twice=2*(game_x(n)*vx+game_y(n)*vy+game_z(n)*vz)/1000000;
    gr_copy(b,at,24);gr_copy(b+48,at,24);
    game_vector(b+24,vx-game_x(n)*twice/1000000,vy-game_y(n)*twice/1000000,vz-game_z(n)*twice/1000000);
    store64(b+72,1);
    personalBlocks=personalBlocks+1;
    worldSound(30,at,357,841+(139*personalBlocks)%498);
    worldSound(38,at,365,1213+(199*id)%386);
}
fn guardHitsCount(){return personalBlocks+cuts+flankBlocks;}
// Keep the player outside each live field. A blade can go through while
// the boots remain in front. Stop the advance at arm's length.
fn respectLine(held){
    let i=0;
    while i<guardCount {
        let a=guardAt(i);let dx=game_x(player)-game_x(a);let dz=game_z(player)-game_z(a);
        let d2=dx*dx+dz*dz;
        if !load64(a+56) && d2<bladeSpace*bladeSpace {
            // Pressing straight into a facing opponent should stop us
            // toe to toe. Strafing and oblique approaches still slide.
            if (held&15)==1 && !i && (dx*speedX+dz*speedZ)<0 &&
               game_abs(dx*speedZ-dz*speedX)<150*fixed3_root(speedX*speedX+speedZ*speedZ) {
                dx=dx-speedX;dz=dz-speedZ;d2=dx*dx+dz*dz;
                speedX=0;speedZ=0;
            }
            let d=game_max(1,fixed3_root(d2));
            store64(player,game_x(a)+dx*bladeSpace/d);store64(player+16,game_z(a)+dz*bladeSpace/d);
        }
        i=i+1;
    }
}
// Meet a head-on advance with a short lateral step. The footwork
// belongs to the swordsman. It never turns the camera or steers the blade.
fn intercept(held){
    let a=guardAt(0);let step=0;
    let yaw=game_freecam_yaw(sight);
    let s=fixed3_sin(yaw);let c=fixed3_cos(yaw);
    if !counter && !bladeTravel && (held&15)==1 {
        let x=game_x(a)-game_x(player);let z=game_z(a)-game_z(player);
        let depth=(x*s-z*c)/1000000;let lateral=(x*c+z*s)/1000000;
        if depth>1010 && depth<2510 && game_abs(lateral)<765 {
            step=game_clamp(-lateral/4,-22,22);
        }
    }
    sideStep=approach(sideStep,step,4);
    if sideStep && !counter && !bladeTravel {
        let x=game_x(a)+c*sideStep/1000000;let z=game_z(a)+s*sideStep/1000000;
        let y=terrainAt(x,z);
        if game_abs(y-game_y(a))<92 {
            game_vector(a,x,y,z);
            footPhase=footPhase+game_abs(sideStep);
        }
    }
}
// Use a horizontal projection for contact against a vertical body.
// Steel against steel uses the full three-dimensional segment.
fn swordPoint(out,base,tip,target,flat){
    let x=game_x(tip)-game_x(base);let y=game_y(tip)-game_y(base);let z=game_z(tip)-game_z(base);
    let dot=x*(game_x(target)-game_x(base))+z*(game_z(target)-game_z(base));
    if !flat {dot=dot+y*(game_y(target)-game_y(base));}
    let t=game_clamp(dot*1000/game_max(1,dist2(x,y*(!flat),z)),0,1000);
    game_vector(out,game_x(base)+x*t/1000,game_y(base)+y*t/1000,game_z(base)+z*t/1000);
}
// From the raised ivory blade in playerHand, in camera coordinates.
// Reach from the guard to the tip matters on unequal ground.
fn blockPoint(p,side,height,depth){
    let yaw=game_freecam_yaw(sight);
    let s=fixed3_sin(yaw);let c=fixed3_cos(yaw);
    let fy=game_freecam_fy(sight);let cp=fixed3_cos(game_freecam_pitch(sight));
    let forward=(depth*cp-height*fy)/1000000;
    game_vector(p,game_x(sight)+(forward*s+side*c)/1000000,
                game_y(sight)+(depth*fy+height*cp)/1000000,
                game_z(sight)+(side*s-forward*c)/1000000);
}
// Meet the cut a little higher or lower on a crater lip. The same
// displacement is applied to the first-person hand in guard.vert.
fn blockHeight(){
    if !counter {return 0;}
    let rise=game_y(guardAt(0))-game_y(player);
    let arc=easeFlight(counter-19,25)-easeFlight(counter-64,28);
    return game_clamp(rise/3,-122,85)*arc/1000;
}
fn swingContact(){
    if cutLanded || parriedAt {return 0;}
    let base=duelScratch;let tip=base+24;let contact=tip+24;let block=contact+24;
    // The guard and point of the sword in tools/wardens.py. The same
    // shoulder rotation drives the blade, the hand and its field.
    poseGuard(0);
    skinPoint(base,0,14,-414,790,170);skinPoint(tip,0,14,-875,229,430);
    if raised>700 {
        let hilt=block+24;let point=hilt+24;
        let sweep=222*easeFlight(counter-45,13)/1000;
        let height=blockHeight();
        blockPoint(hilt,93-sweep,-22+height,446);
        blockPoint(point,84-sweep,190+height,535);
        // Project onto the two crossing edges, leaving clearance for
        // their width and the distance covered between samples.
        swordPoint(contact,base,tip,hilt,0);
        swordPoint(block,hilt,point,contact,0);
        swordPoint(contact,base,tip,block,0);
        if distance(contact,block)<=62 {
            parriedAt=counter;counterBlocks=counterBlocks+1;
            game_vector(clash,(game_x(contact)+game_x(block))/2,(game_y(contact)+game_y(block))/2,
                        (game_z(contact)+game_z(block))/2);
            clashTime=tick;
            worldSound(30,clash,816,805);worldSound(38,clash,252,1172);
            worldSound(31,clash,454,954);shake=417;
            return 1;
        }
    }
    swordPoint(contact,base,tip,player,1);
    let h=game_y(contact)-game_y(player);
    if h>230 && h<1590 && planarDistance(contact,player)<219 {
        cutLanded=1;wound(-2,32);localSound(8,580,783);
        bladeWait=26;bladeTravel=0;bladeTarget= -1;
    }
}
// Do not invite a thrust the guard can interrupt. Include time to
// lower the knife and reach the field. A point already in the field
// needs only the remaining part of its feed.
fn cutThreat(){
    if cutLanded || parriedAt || counter>cutEnd {return 0;}
    if !counter && planarDistance(guardAt(0),player)>=cutRange {return 0;}
    let lower=(raised+blockRate-1)/blockRate;
    let feed=lower+reachTicks-extension+thrustTicks-bladeTravel;
    return counterRest+cutBegin-counter<=feed;
}
fn closeGuard(){
    let a=guardAt(0);let dx=game_x(player)-game_x(a);let dz=game_z(player)-game_z(a);
    let d=game_max(1,fixed3_root(dx*dx+dz*dz));
    let step=0;
    // A close approach provokes a cut immediately. If the player
    // hangs back, the guard takes the initiative after closing ranks.
    if d>1295 && d<27000 && counter<19 && !counterRest && (d<2190 || approachTicks>480) {
        step=game_min(24,(d-1280)/12);
    }
    duelistStep=approach(duelistStep,step*40,90);
    if step {
        let x=game_x(a)+dx*step/d;let z=game_z(a)+dz*step/d;
        game_vector(a,x,terrainAt(x,z),z);
        footPhase=footPhase+step;
    }
    if counterRest {counterRest=counterRest-1;}
    if !counter && !counterRest && d<cutRange && approachTicks>duelStart+20 {
        counter=1;parriedAt=0;cutLanded=0;worldSound(27,a,304,1630);
    }else if counter {
        counter=counter+1;
        if counter==47 {worldSound(29,a,375,1080);}
        if counter>=cutBegin && counter<=cutEnd {swingContact();}
        if counter>=94 {
            counter=0;counterRest=76;
            if parriedAt {counterRest=129;}
            parriedAt=0;cutLanded=0;
        }
    }
}
// The exact material point under the tip follows the joint, even if a
// different part of the armour brushes the sight on the next step.
fn rememberContact(){
    bladeTarget=guardIndex;
    fitField(bladeTarget);
    gr_copy(knifeMark,knifePoint,24);
    bindRipple(knifeMark,bladeTarget,guardLimb);
}
fn trackContact(){
    fitField(bladeTarget);
    let at=ripplePoint(knifeMark,bladeTarget);
    let x=game_x(at)-game_x(sight);let y=game_y(at)-game_y(sight);let z=game_z(at)-game_z(sight);
    let d=(game_freecam_fx(sight)*x+game_freecam_fy(sight)*y+game_freecam_fz(sight)*z)/1000000;
    // Allow a wrist's width of motion, not a change of target or reach.
    if d<240 || d>1190 || dist2(x,y,z)-d*d>124*124 {return 0;}
    gr_copy(knifePoint,at,24);
    return 1;
}
fn withdraw(){
    bladeTravel=0;bladeTarget= -1;quickCut=0;
}
fn rejectBlade(){
    if bladeTarget>=0 {
        guardLimb=load64(knifeMark+96);
        glance(sight,knifePoint,bladeTarget,2);shake=247;bladeBounce=54;
    }
    localSound(29,410,1420);
    bladeWait=27;withdraw();
}
fn pierce(id){
    breachIndex=id;breached=1;counter=0;
    let a=guardAt(id);
    // Keep his last heading when the player walks past.
    gr_copy(fallFrom,poseGuard(id),176);
    if id<vanguard {gr_copy(fallFrom+176,fighterPose(id),fighterBytes());}
    store64(a+48,load64(fallFrom+168));store64(a+56,tick);
    foldGuard();
    localSound(29,455,768);worldSound(38,knifePoint,623,677);
    worldSound(31,knifePoint,465,567);shake=354;
}
// The player first reaches for the surface, then feeds the blade.
// Releasing early finishes a quick cut. It bounces only on contact.
fn bladeTick(held,press){
    if breached {
        breached=breached+1;
        foldGuard();poseGuard(breachIndex);dropSword();
        if breached<=40 {
            fitField(breachIndex);
            gr_copy(knifePoint,ripplePoint(knifeMark,breachIndex),24);
        }
        if breached>7 {
            bladeTravel=game_max(0,bladeTravel-3);
            extension=game_max(0,extension-1);
        }
        if breached==10 {localSound(40,229,903);}
        if breached==141 {state=WON;game_input_clear(input);}
        return 0;
    }
    if bladeWait {bladeWait=bladeWait-1;}
    if bladeBounce {bladeBounce=bladeBounce-1;}
    raised=approach(raised,((held>>7)&1)*1000,blockRate);
    if approachTicks>=formedAt {intercept(held);}
    if approachTicks>=duelStart {
        let alert=approachTicks>=451 || planarDistance(guardAt(0),player)<2150;
        guardReady=approach(guardReady,alert*1000,27);
        closeGuard();
    }
    if state!=LIVE {return 0;}
    let reach=sightGuard(1140);
    if bladeWait || raised {
        extension=game_max(0,extension-1);withdraw();return 0;
    }
    if !(held&64) && ((press&64) || extension) {quickCut=1;}
    if !(held&64) && !quickCut {return 0;}
    if bladeTarget>=0 {
        if !trackContact() {withdraw();bladeWait=10;return 0;}
    }else{
        // A held knife out of reach still moves to a ready position.
        // On a tap complete the arc even between two simulation ticks.
        if reach || quickCut {
            extension=game_min(reachTicks,extension+1+2*quickCut);
        }else {extension=approach(extension,5,1);}
        let depth=guardDepth;
        if !reach {depth=1040;}
        game_vector(knifePoint,game_x(sight)+game_freecam_fx(sight)*depth/1000000,
                    game_y(sight)+game_freecam_fy(sight)*depth/1000000,
                    game_z(sight)+game_freecam_fz(sight)*depth/1000000);
        if extension<reachTicks {return 0;}
        if !reach {return rejectBlade();}
        rememberContact();
    }
    let a=guardAt(bladeTarget);let d=game_max(1,planarDistance(a,player));
    let closing=((game_x(a)-game_x(player))*speedX+(game_z(a)-game_z(player))*speedZ)/d;
    if quickCut || 8+closing+(bladeTarget==0)*duelistStep/40>29 || !game_grounded(player) {
        return rejectBlade();
    }
    bladeTravel=bladeTravel+1;
    if bladeTravel>=thrustTicks {pierce(bladeTarget);}
}
